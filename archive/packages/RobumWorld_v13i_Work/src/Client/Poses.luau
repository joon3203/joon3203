--!strict
--[[
	Poses — 다른 사람에게도 보이는 몸짓 (v10, 2026-12-05). 모든 클라이언트가 Player Attribute를 보고 똑같이 그린다.

	  Park_HandsUp (bool)       놀이기구에서 두 손 번쩍 (탄 동안만)
	  Park_Scream  (string)     값이 바뀔 때마다 그 사람 머리에서 비명 소리 (3D)
	  Park_Eat     ("Slurp:n" | "Crunch:n")  값이 바뀔 때마다 손을 입으로 가져가는 모션 + 냠냠 소리
	  Park_Trick   ("Axel:n" | "Spin:n" | "Arabesque:n")  스케이트 기술 팔·다리 자세
	Park_Vomit   (string)     v11: 값이 바뀔 때마다 허리 숙여 우웩 + 초록 물줄기 + 바닥 자국(10초 뒤 사라짐)
	v11 먹기 모션: Crunch = 앞으로 한 입 깨물고 오물오물, Slurp = 고개 옆으로 기울여 핥기, Sip = 빨대로 쭉 (고개 살짝 뒤로)

	방법: 애니메이션이 관절(Motor6D.Transform)을 정한 뒤인 RunService.PreSimulation에서 어깨·목 Transform을 덮어쓴다.
	R15(RightShoulder/LeftShoulder/Neck)과 R6(Right Shoulder/Left Shoulder/Neck) 둘 다.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Game.Config)

local Poses = {}

local SFX = Config.Game.Sfx
local EAT_TIME = 0.75

-- v13: Motor6D 또는 AnimationConstraint (새 아바타 관절 업그레이드 — 예전엔 이걸 못 찾아서 손들기·먹기 자세가 전부 안 됐음)
type Joint = any
type Joints = { rs: Joint?, ls: Joint?, neck: Joint?, rh: Joint?, waist: Joint?, r6: boolean }
type State = {
	lastEat: string?,
	eatKind: string,
	lastScream: string?,
	eatAt: number,
	lastTrick: string?,
	trick: string,
	trickAt: number,
	lastVomit: string?,
	vomitAt: number,
}
local VOMIT_TIME = 1.8

local TRICK_TIME: { [string]: number } = { Axel = 1.05, Spin = 3.2, Arabesque = 2.6 }

local states: { [Player]: State } = {}

local function joints(character: Model): Joints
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
	local torso = character:FindFirstChild("Torso")
	if torso then
		return {
			rs = motor(torso, "Right Shoulder"),
			ls = motor(torso, "Left Shoulder"),
			neck = motor(torso, "Neck"),
			rh = motor(torso, "Right Hip"),
			waist = motor(character:FindFirstChild("HumanoidRootPart"), "RootJoint"),
			r6 = true,
		}
	end
	return {
		rs = motor(character:FindFirstChild("RightUpperArm"), "RightShoulder"),
		ls = motor(character:FindFirstChild("LeftUpperArm"), "LeftShoulder"),
		neck = motor(character:FindFirstChild("Head"), "Neck"),
		rh = motor(character:FindFirstChild("RightUpperLeg"), "RightHip"),
		waist = motor(character:FindFirstChild("UpperTorso"), "Waist"),
		r6 = false,
	}
end

local function playAt(character: Model, id: number, volume: number, speed: number?)
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume
	s.PlaybackSpeed = speed or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = 120
	s.Parent = head
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(8, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

local function pick(list: { number }): number
	return list[math.random(1, #list)]
end

local function watch(player: Player)
	local st: State = {
		lastEat = nil,
		eatKind = "Crunch",
		lastScream = nil,
		eatAt = -10,
		lastTrick = nil,
		trick = "",
		trickAt = -10,
		lastVomit = nil,
		vomitAt = -10,
	}
	states[player] = st
	player:GetAttributeChangedSignal("Park_Eat"):Connect(function()
		local v = player:GetAttribute("Park_Eat")
		if type(v) ~= "string" or v == st.lastEat then
			return
		end
		st.lastEat = v
		st.eatAt = os.clock()
		st.eatKind = string.split(v, ":")[1]
		local character = player.Character
		if character then
			local kind = st.eatKind
			task.delay(0.25, function()
				if kind == "Slurp" then
					playAt(character, pick(SFX.Slurp), 0.9, 0.95 + math.random() * 0.2)
				elseif kind == "Sip" then
					playAt(character, pick(SFX.Slurp), 0.8, 1.25 + math.random() * 0.15)
				else
					playAt(character, SFX.Crunch, 0.8, 1.1 + math.random() * 0.25)
					-- 오물오물 (한 번 더 작게)
					task.delay(0.35, function()
						playAt(character, SFX.Crunch, 0.4, 1.35 + math.random() * 0.2)
					end)
				end
			end)
		end
	end)
	player:GetAttributeChangedSignal("Park_Trick"):Connect(function()
		local v = player:GetAttribute("Park_Trick")
		if type(v) ~= "string" or v == st.lastTrick then
			return
		end
		st.lastTrick = v
		st.trick = string.split(v, ":")[1]
		st.trickAt = os.clock()
	end)
	player:GetAttributeChangedSignal("Park_Vomit"):Connect(function()
		local v = player:GetAttribute("Park_Vomit")
		if type(v) ~= "string" or v == st.lastVomit then
			return
		end
		st.lastVomit = v
		st.vomitAt = os.clock()
		local character = player.Character
		if character then
			Poses.VomitFx(character)
		end
	end)
	player:GetAttributeChangedSignal("Park_Scream"):Connect(function()
		local v = player:GetAttribute("Park_Scream")
		if type(v) ~= "string" or v == st.lastScream then
			return
		end
		st.lastScream = v
		local character = player.Character
		if character then
			playAt(character, pick(SFX.Scream), 1.6, 0.95 + math.random() * 0.15)
		end
	end)
end

-- 0→1→0 부드러운 곡선
local function bump(t: number): number
	if t <= 0 or t >= 1 then
		return 0
	end
	return math.sin(t * math.pi)
end

local function stepOne(player: Player, st: State, now: number)
	repeat
		local character = player.Character
		if not character then
			continue
		end
		local hands = player:GetAttribute("Park_HandsUp") == true and player:GetAttribute("Park_Ride") ~= nil
		local eat = bump((now - st.eatAt) / EAT_TIME)
		local va = (now - st.vomitAt) / VOMIT_TIME
		local vomit = if va > 0 and va < 1 then math.min(1, math.min(va, 1 - va) * 5) else 0
		local trickLen = TRICK_TIME[st.trick] or 0
		local ta = (now - st.trickAt) / math.max(trickLen, 0.01)
		local trick = if ta > 0 and ta < 1 then math.min(1, math.min(ta, 1 - ta) * 6) else 0
		if not hands and eat <= 0 and trick <= 0 and vomit <= 0 then
			continue
		end
		local j = joints(character)
		if trick > 0 then
			-- 기술 자세: 악셀 = 팔 모아 가슴 앞, 스핀 = 두 팔 머리 위, 아라베스크 = 팔 옆으로 + 오른다리 뒤로
			local rsA, lsA, hipA: CFrame?
			if st.trick == "Axel" then
				rsA = if j.r6 then CFrame.Angles(0, 0, math.rad(80)) else CFrame.Angles(math.rad(80), 0, math.rad(-50))
				lsA = if j.r6 then CFrame.Angles(0, 0, math.rad(-80)) else CFrame.Angles(math.rad(80), 0, math.rad(50))
			elseif st.trick == "Spin" then
				rsA = if j.r6 then CFrame.Angles(0, 0, math.pi - 0.3) else CFrame.Angles(math.pi - 0.3, 0, -0.15)
				lsA = if j.r6 then CFrame.Angles(0, 0, -math.pi + 0.3) else CFrame.Angles(math.pi - 0.3, 0, 0.15)
			else
				rsA = if j.r6 then CFrame.Angles(-math.rad(85), 0, 0) else CFrame.Angles(0, 0, math.rad(85))
				lsA = if j.r6 then CFrame.Angles(math.rad(85), 0, 0) else CFrame.Angles(0, 0, math.rad(-85))
				hipA = if j.r6 then CFrame.Angles(0, 0, math.rad(-70)) else CFrame.Angles(math.rad(-70), 0, 0)
			end
			if j.rs and rsA then
				j.rs.Transform = j.rs.Transform:Lerp(rsA, trick)
			end
			if j.ls and lsA then
				j.ls.Transform = j.ls.Transform:Lerp(lsA, trick)
			end
			if j.rh and hipA then
				j.rh.Transform = j.rh.Transform:Lerp(hipA, trick)
			end
			continue
		end
		if hands then
			local wave = math.sin(now * 6) * 0.12
			if j.r6 then
				if j.rs then
					j.rs.Transform = CFrame.Angles(0, 0, math.pi - 0.15 + wave)
				end
				if j.ls then
					j.ls.Transform = CFrame.Angles(0, 0, -math.pi + 0.15 - wave)
				end
			else
				if j.rs then
					j.rs.Transform = CFrame.Angles(math.pi - 0.2 + wave, 0, -0.25)
				end
				if j.ls then
					j.ls.Transform = CFrame.Angles(math.pi - 0.2 - wave, 0, 0.25)
				end
			end
		end
		if vomit > 0 then
			-- 허리 숙이고 고개 푹 + 한 손은 배
			local shake = math.sin(now * 30) * 0.05 * vomit
			if j.waist then
				j.waist.Transform = j.waist.Transform:Lerp(
					if j.r6 then CFrame.Angles(math.rad(35), 0, 0) else CFrame.Angles(math.rad(-38), 0, 0),
					vomit
				)
			end
			if j.neck then
				j.neck.Transform = j.neck.Transform:Lerp(CFrame.Angles(math.rad(-28) + shake, 0, 0), vomit)
			end
			if j.ls then
				j.ls.Transform = j.ls.Transform:Lerp(
					if j.r6 then CFrame.Angles(0, 0, math.rad(-40)) else CFrame.Angles(math.rad(40), 0, math.rad(20)),
					vomit
				)
			end
			continue
		end
		if eat > 0 and not hands then
			local kind = st.eatKind
			local armUp = if kind == "Sip" then 115 else 128
			local headX, headZ = -14, 0
			if kind == "Slurp" then
				-- 핥기: 고개를 옆으로 기울이며 위아래로 날름
				headX = -6 + math.sin((now - st.eatAt) * 18) * 8
				headZ = 16
			elseif kind == "Sip" then
				headX = 8 -- 빨대: 고개 살짝 뒤로
			else
				-- 깨물기 후 오물오물
				local t = now - st.eatAt
				headX = -16 + (if t > 0.35 then math.sin(t * 22) * 4 else 0)
			end
			if j.rs then
				j.rs.Transform = j.rs.Transform:Lerp(
					if j.r6
						then CFrame.Angles(-0.3, 0, math.rad(armUp))
						else CFrame.Angles(math.rad(armUp - 3), 0, math.rad(35)),
					eat
				)
			end
			if j.neck then
				j.neck.Transform = j.neck.Transform:Lerp(CFrame.Angles(math.rad(headX), 0, math.rad(headZ)), eat)
			end
		end
	until true
end

-- v12: 한 사람 처리 중 오류가 나도(캐릭터 교체 중 등) 다른 사람·내 손들기 자세는 계속 그린다
local function step()
	local now = os.clock()
	for player, st in states do
		local ok, err: any = pcall(function()
			stepOne(player, st, now)
		end)
		if not ok then
			warn("[Poses] " .. tostring(err))
		end
	end
end

-- 우웩: 입에서 초록 물줄기 + 발 앞 바닥 자국 (각 클라이언트가 그리는 장식)
function Poses.VomitFx(character: Model)
	local head = character:FindFirstChild("Head")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not head or not head:IsA("BasePart") or not root or not root:IsA("BasePart") then
		return
	end
	playAt(character, pick(SFX.Slurp), 1.2, 0.55)
	task.delay(0.35, function()
		playAt(character, pick(SFX.Slurp), 1.0, 0.45)
	end)
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, -0.3, -0.6)
	att.Parent = head
	local fx = Instance.new("ParticleEmitter")
	fx.Texture = "rbxasset://textures/particles/smoke_main.dds"
	fx.Color = ColorSequence.new(Color3.fromRGB(170, 210, 90), Color3.fromRGB(205, 190, 80))
	fx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.7) })
	fx.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.9) })
	fx.Lifetime = NumberRange.new(0.5, 0.8)
	fx.Speed = NumberRange.new(9, 13)
	fx.SpreadAngle = Vector2.new(12, 12)
	fx.Acceleration = Vector3.new(0, -50, 0)
	fx.Rate = 90
	fx.EmissionDirection = Enum.NormalId.Front
	fx.Enabled = false
	fx.Parent = att
	task.delay(0.5, function()
		fx.Enabled = true
	end)
	task.delay(1.5, function()
		fx.Enabled = false
	end)
	task.delay(3, function()
		att:Destroy()
	end)
	task.delay(0.9, function()
		local origin = root.Position + root.CFrame.LookVector * 2.2
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { character }
		local hit = workspace:Raycast(origin, Vector3.new(0, -8, 0), params)
		if not hit then
			return
		end
		local puddle = Instance.new("Part")
		puddle.Name = "ParkVomitPuddle"
		puddle.Shape = Enum.PartType.Cylinder
		puddle.Size = Vector3.new(0.06, 2.6, 2.6)
		puddle.CFrame = CFrame.new(hit.Position + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		puddle.Color = Color3.fromRGB(176, 196, 84)
		puddle.Material = Enum.Material.Glass
		puddle.Transparency = 0.15
		puddle.Anchored = true
		puddle.CanCollide = false
		puddle.CanQuery = false
		puddle.CanTouch = false
		puddle.CastShadow = false
		puddle.Parent = workspace
		task.delay(8, function()
			for i = 1, 20 do
				puddle.Transparency = 0.15 + i * 0.0425
				task.wait(0.1)
			end
			puddle:Destroy()
		end)
	end)
end

function Poses.Start()
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p: Player)
		states[p] = nil
	end)
	RunService.PreSimulation:Connect(step)
end

return Poses
