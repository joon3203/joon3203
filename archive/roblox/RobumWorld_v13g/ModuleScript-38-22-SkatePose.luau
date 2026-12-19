--!strict
--[[
	SkatePose — 진짜 피겨/스피드 스케이팅처럼 보이는 몸짓 (v11, 2026-12-05). 모든 클라이언트가 모든 스케이터를 그린다.
	대상: Player Attribute Park_Skating = true (SkateService가 스케이트를 신길 때 켬)

	  밀기(빨라지는 중): 다리를 번갈아 옆-뒤로 길게 밀어 냄(스트라이드), 지탱하는 다리는 무릎을 굽힘,
	                    팔은 다리와 반대로 크게 흔듦, 상체는 앞으로 숙임 (속도가 빠를수록 더)
	  활주(손 뗌)     : 두 발 모으고 무릎 살짝, 팔은 옆으로 벌려 균형
	  커브            : 도는 방향 안쪽으로 몸을 기울임 (회전 속도만큼)
	  멈춤            : 무릎 굽히고 상체 세움
	걸음 박자는 실제로 미끄러진 거리로 맞춘다 (스트라이드 한 번 = 8스터드).
	기본 걷기 애니메이션 위에 PreSimulation에서 관절 Transform을 덮어쓴다 (Poses는 그다음에 팔 기술 자세를 얹음).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SkatePose = {}

local STRIDE = 8

type J = {
	rh: Joint?,
	lh: Joint?,
	rk: Joint?,
	lk: Joint?,
	rs: Joint?,
	ls: Joint?,
	waist: Joint?,
	neck: Joint?,
	r6: boolean,
}
type St = { phase: number, last: Vector3?, speed: number, push: number, lean: number, yaw: number? }

local states: { [Player]: St } = {}

-- v13: Motor6D(예전 리그) 또는 AnimationConstraint(새 아바타 관절 업그레이드). 둘 다 Transform이 있음
type Joint = any
local function motor(parent: Instance?, name: string): Joint?
	local m = parent and parent:FindFirstChild(name)
	if m and (m:IsA("Motor6D") or m:IsA("AnimationConstraint")) then
		return m :: any
	end
	-- v13: 새 아바타 관절(AnimationConstraint)은 다른 곳에 들어 있을 수 있음 → 캐릭터 전체에서 이름으로
	local character = parent and parent.Parent
	if character then
		for _, d in character:GetDescendants() do
			if d.Name == name and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
				return d :: any
			end
		end
	end
	return nil
end

local function joints(c: Model): J
	local torso = c:FindFirstChild("Torso")
	if torso then
		return {
			rh = motor(torso, "Right Hip"),
			lh = motor(torso, "Left Hip"),
			rs = motor(torso, "Right Shoulder"),
			ls = motor(torso, "Left Shoulder"),
			waist = motor(c:FindFirstChild("HumanoidRootPart"), "RootJoint"),
			neck = motor(torso, "Neck"),
			r6 = true,
		}
	end
	return {
		rh = motor(c:FindFirstChild("RightUpperLeg"), "RightHip"),
		lh = motor(c:FindFirstChild("LeftUpperLeg"), "LeftHip"),
		rk = motor(c:FindFirstChild("RightLowerLeg"), "RightKnee"),
		lk = motor(c:FindFirstChild("LeftLowerLeg"), "LeftKnee"),
		rs = motor(c:FindFirstChild("RightUpperArm"), "RightShoulder"),
		ls = motor(c:FindFirstChild("LeftUpperArm"), "LeftShoulder"),
		waist = motor(c:FindFirstChild("UpperTorso"), "Waist"),
		neck = motor(c:FindFirstChild("Head"), "Neck"),
		r6 = false,
	}
end

local R = math.rad

local function step(dt: number)
	if dt <= 0 then
		return
	end
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if player:GetAttribute("Park_Skating") ~= true or not c or not root or not root:IsA("BasePart") then
			states[player] = nil
			continue
		end
		local st = states[player]
		if not st then
			st = { phase = 0, last = nil, speed = 0, push = 0, lean = 0, yaw = nil }
			states[player] = st
		end
		local pos = root.Position
		local flat = Vector3.new(pos.X, 0, pos.Z)
		local moved = if st.last then (flat - (st.last :: Vector3)).Magnitude else 0
		st.last = flat
		if moved > 20 then -- 순간이동 프레임
			moved = 0
		end
		local speed = moved / dt
		local accel = (speed - st.speed) / dt
		st.speed += (speed - st.speed) * math.min(1, dt * 8)
		-- 미는 중인지: 내 캐릭터는 입력으로, 다른 사람은 가속으로
		local pushing = if player == Players.LocalPlayer
			then (function()
				local h = c:FindFirstChildOfClass("Humanoid")
				return h ~= nil and h.MoveDirection.Magnitude > 0.1
			end)()
			else accel > 1.5 or st.speed > 4 and accel > -0.5 and st.push > 0.5
		st.push += ((if pushing then 1 else 0) - st.push) * math.min(1, dt * 4)
		st.phase += moved / STRIDE
		-- 도는 속도 → 안쪽으로 기울기
		local look = root.CFrame.LookVector
		local yaw = math.atan2(-look.X, -look.Z)
		local yawRate = 0
		if st.yaw then
			local d = yaw - (st.yaw :: number)
			d = (d + math.pi) % (2 * math.pi) - math.pi
			yawRate = d / dt
		end
		st.yaw = yaw
		local wantLean = math.clamp(yawRate * 0.12 * math.clamp(st.speed / 20, 0, 1), -0.35, 0.35)
		st.lean += (wantLean - st.lean) * math.min(1, dt * 6)

		local j = joints(c)
		local move = math.clamp(st.speed / 8, 0, 1) -- 거의 서 있으면 약하게
		local s = math.sin(st.phase * math.pi * 2)
		local rPush = math.max(s, 0) * st.push -- 오른발이 뒤로 밀어 내는 정도
		local lPush = math.max(-s, 0) * st.push
		local glide = (1 - st.push) * move
		local forward = R(10 + 14 * move * st.push + 6 * glide)
		if j.r6 then
			-- R6: 다리·팔은 Z축으로 앞뒤 (오른쪽 -Z = 뒤, 왼쪽 +Z = 뒤)
			if j.rh then
				j.rh.Transform = CFrame.Angles(0, 0, R(-38) * rPush * move + R(8) * lPush)
			end
			if j.lh then
				j.lh.Transform = CFrame.Angles(0, 0, R(38) * lPush * move - R(8) * rPush)
			end
			if j.rs then
				j.rs.Transform = CFrame.Angles(0, 0, R(30) * (lPush - rPush) * move + R(70) * glide)
			end
			if j.ls then
				j.ls.Transform = CFrame.Angles(0, 0, R(30) * (lPush - rPush) * move - R(70) * glide)
			end
			if j.waist then
				j.waist.Transform = CFrame.Angles(forward, st.lean, 0)
			end
		else
			-- R15: 엉덩이 X- = 다리 뒤로, Z = 옆으로 벌림. 무릎 X- = 굽힘
			local bendSupportR = R(28) * lPush + R(16) * glide + R(10) * (1 - move)
			local bendSupportL = R(28) * rPush + R(16) * glide + R(10) * (1 - move)
			if j.rh then
				j.rh.Transform = CFrame.Angles(R(-40) * rPush * move + bendSupportR * 0.9, 0, R(-18) * rPush * move)
			end
			if j.lh then
				j.lh.Transform = CFrame.Angles(R(-40) * lPush * move + bendSupportL * 0.9, 0, R(18) * lPush * move)
			end
			if j.rk then
				j.rk.Transform = CFrame.Angles(-bendSupportR - R(6) * rPush, 0, 0)
			end
			if j.lk then
				j.lk.Transform = CFrame.Angles(-bendSupportL - R(6) * lPush, 0, 0)
			end
			-- 팔: 다리와 반대로 앞뒤 + 활주할 때는 옆으로 벌림
			local swing = R(42) * (lPush - rPush) * move
			if j.rs then
				j.rs.Transform = CFrame.Angles(swing, 0, R(70) * glide + R(10))
			end
			if j.ls then
				j.ls.Transform = CFrame.Angles(-swing, 0, -R(70) * glide - R(10))
			end
			if j.waist then
				j.waist.Transform = CFrame.Angles(-forward, R(10) * (rPush - lPush) * move, -st.lean)
			end
			if j.neck then
				j.neck.Transform = CFrame.Angles(forward * 0.6, 0, st.lean * 0.5)
			end
		end
	end
end

function SkatePose.Start()
	RunService.PreSimulation:Connect(step)
	Players.PlayerRemoving:Connect(function(p: Player)
		states[p] = nil
	end)
end

return SkatePose
