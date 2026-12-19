--!strict
--[[
	Activities — 직접 몸으로 하는 놀거리 (클라이언트에서 처리, 캐릭터 물리는 클라이언트 소유).

	  스케이트 : 1F 아이스링크 위에서는 관성이 생겨 미끄러진다 (LinearVelocity로 속도를 천천히 따라감)
	  범퍼카   : 내가 범퍼카(Park_Bumper)일 때 다른 범퍼카·벽에 부딪히면 튕겨 나감 + 화면 흔들림
	  귀신의 집: "ScareZone"에 들어가면 미라가 튀어나옴 (내 화면에서만) + 붉은 번쩍임 + 흔들림
	  횃불     : Park_Flicker 빛 깜빡임
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Config = require(ReplicatedStorage.Game.Config)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local Activities = {}

local me = Players.LocalPlayer
local MAP = Config.Game.Map

local shakeUntil = 0
local shakePower = 0

local function shake(power: number, seconds: number)
	shakePower = math.max(shakePower, power)
	shakeUntil = math.max(shakeUntil, os.clock() + seconds)
end

local function rootAndHumanoid(): (BasePart?, Humanoid?)
	local character = me.Character
	if not character then
		return nil, nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid then
		return root, humanoid
	end
	return nil, nil
end

------------------------------------------------------------------------
-- 스케이트
------------------------------------------------------------------------

local skate: LinearVelocity? = nil
local skateVel = Vector3.zero
local skating = false

local function onRink(root: BasePart): boolean
	local p = root.Position
	-- v11: 높이는 1층 바닥(B1 + 24) 바로 아래까지만 본다 (+22). 링크 위는 뻥 뚫린 구덩이라 그 사이엔 다른 바닥이 없다.
	--      예전 +16은 트리플 악셀 꼭대기(~얼음 위 17)에서 "링크 밖" → 착지하면 "새로 입장"으로 잡히던 버그
	return math.abs(p.X) < MAP.Rink.HalfX - 1 and math.abs(p.Z) < MAP.Rink.HalfZ - 1 and p.Y < MAP.Dome.B1Y + 22
end

-- v13i: 개인 기록 도전. 다음 표식은 본인에게만 보이고 충돌하지 않는다.
local course = {Vector2.new(0,24),Vector2.new(-34,19),Vector2.new(-48,0),Vector2.new(-30,-19),Vector2.new(0,-24),Vector2.new(34,-19),Vector2.new(48,0),Vector2.new(32,19),Vector2.new(0,24)}
local bestLap = math.huge
local racing = false
local function lap()
	if racing then return end
	racing = true
	local gui = Ui.ScreenGui("IceTime",8,true)
	local status = Ui.Text(gui,"",UDim2.fromScale(0.42,0.055),UDim2.fromScale(0.29,0.18),{Color=Ui.Colors.White,Stroke=Color3.new()})
	local marker = Instance.new("Part")
	marker.Name = "LapMarker"
	marker.Anchored = true
	marker.CanCollide,marker.CanTouch,marker.CanQuery = false,false,false
	marker.Shape = Enum.PartType.Cylinder
	marker.Material = Enum.Material.Neon
	marker.Transparency = 0.36
	marker.Color = Color3.fromRGB(17,161,194)
	marker.Size = Vector3.new(0.09,10,10)
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(60,44)
	sign.StudsOffset = Vector3.new(0,4,0)
	sign.Parent = marker
	local number = Ui.Text(sign,"",UDim2.fromScale(1,1),UDim2.new(),{Color=Ui.Colors.White,Stroke=Color3.new()})
	local start = os.clock()
	local index = 1
	while os.clock()-start < 90 do
		local root = rootAndHumanoid()
		if not root or (index>1 and not onRink(root)) then break end
		local at = course[index]
		local pos = root.Position
		if math.abs(pos.Y-MAP.Dome.B1Y)>21 or math.abs(pos.Z)>43 or math.abs(pos.X)>62 then break end
		marker.CFrame = CFrame.new(at.X,MAP.Dome.B1Y+0.65,at.Y)*CFrame.Angles(0,0,math.pi/2)
		marker.Parent = workspace
		number.Text = "◆ " .. index
		status.Text = Text.Format("IceClock",{n=index,t=string.format("%.1f",os.clock()-start)})
		if skating and (Vector2.new(pos.X,pos.Z)-at).Magnitude<5 then
			if index==1 then start=os.clock() end
			index += 1
			if index>#course then
				local seconds = os.clock()-start
				bestLap = math.min(bestLap,seconds)
				Ui.Toast(Text.Format("IceResult",{t=string.format("%.2f",seconds),best=string.format("%.2f",bestLap)}))
				break
			end
		end
		task.wait(0.045)
	end
	marker:Destroy()
	gui:Destroy()
	racing = false
end

local function updateSkate(dt: number, root: BasePart, humanoid: Humanoid)
	-- v11: 얼음 재질만 보지 않는다 — 링크 위 선·원 마크(다른 재질)에 착지해도 스케이트로 인정
	local want = onRink(root) and not root.Anchored and humanoid.FloorMaterial ~= Enum.Material.Air
	if want and not skating then
		skating = true
		skateVel = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
		local att = root:FindFirstChild("SkateAttachment") :: Attachment?
		if not att then
			local a = Instance.new("Attachment")
			a.Name = "SkateAttachment"
			a.Parent = root
			att = a
		end
		local lv = Instance.new("LinearVelocity")
		lv.Attachment0 = att
		lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
		lv.MaxAxesForce = Vector3.new(40000, 0, 40000)
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.Parent = root
		skate = lv
		Ui.Toast(Text.Format("Skate_On"), Ui.Colors.Sky)
		Store.Send("Skate", true) -- v10: 발에 스케이트 신기 (서버가 용접, 모두에게 보임)
	elseif not want and skating and not onRink(root) and humanoid.FloorMaterial ~= Enum.Material.Air then
		-- 공중에서는 절대 벗기지 않는다 (점프·악셀 중 링크 가장자리 넘어도 착지한 뒤 판단)
		-- v10: 점프(공중)·기술 중에는 얼음에서 잠깐 떨어져도 스케이트 유지. 링크를 벗어나면 벗음
		skating = false
		Store.Send("Skate", false)
		if skate then
			skate:Destroy()
			skate = nil
		end
	end
	if skating and skate then
		local target = humanoid.MoveDirection * 30
		-- 밀 때는 천천히 빨라지고, 손을 떼면 아주 천천히 멈춤 (얼음 느낌)
		local rate = if target.Magnitude > 0.1 then 1.6 else 0.35
		skateVel = skateVel:Lerp(target, 1 - math.exp(-rate * dt))
		skate.VectorVelocity = skateVel
	end
end

------------------------------------------------------------------------
-- 범퍼카
------------------------------------------------------------------------

-- v13d: 예전엔 차만 몸에 붙이고 캐릭터는 그대로 걸어 다녀서 "걸어서 타는" 모양이었음
--   → 앉은 자세(Action 애니) + 차처럼 핸들 돌리듯 천천히 방향 전환 + 가속·관성 + 부딪히면 튕김
local lastBump = 0
local bumpVel = Vector3.zero
local carSpeed = 0
local carHeading = 0
local carLV: LinearVelocity? = nil
local carAO: AlignOrientation? = nil
local sitTrack: AnimationTrack? = nil
local MAX_SPEED = 30
local TURN_RATE = 2.6 -- 초당 라디안

local function sitAnimation(character: Model): Animation?
	local animate = character:FindFirstChild("Animate")
	local holder = animate and animate:FindFirstChild("sit")
	if holder then
		for _, d in holder:GetChildren() do
			if d:IsA("Animation") then
				return d
			end
		end
	end
	return nil
end

local function stopCar()
	if carLV then
		carLV:Destroy()
		carLV = nil
	end
	if carAO then
		carAO:Destroy()
		carAO = nil
	end
	if sitTrack then
		sitTrack:Stop(0.2)
		sitTrack = nil
	end
	local _, humanoid = rootAndHumanoid()
	if humanoid then
		humanoid.AutoRotate = true
		humanoid.JumpHeight = 7.2
	end
	carSpeed = 0
	bumpVel = Vector3.zero
end

local function startCar(root: BasePart, humanoid: Humanoid)
	local att = root:FindFirstChild("CarAttachment") :: Attachment?
	if not att then
		local a = Instance.new("Attachment")
		a.Name = "CarAttachment"
		a.Parent = root
		att = a
	end
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	lv.MaxAxesForce = Vector3.new(60000, 0, 60000)
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VectorVelocity = Vector3.zero
	lv.Parent = root
	carLV = lv
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.RigidityEnabled = true
	ao.Parent = root
	carAO = ao
	local look = root.CFrame.LookVector
	carHeading = math.atan2(-look.X, -look.Z)
	ao.CFrame = CFrame.Angles(0, carHeading, 0)
	humanoid.AutoRotate = false
	humanoid.JumpHeight = 0
	local character = me.Character
	local animator = humanoid:FindFirstChildOfClass("Animator")
	local anim = character and sitAnimation(character)
	if animator and anim then
		local track = animator:LoadAnimation(anim)
		track.Priority = Enum.AnimationPriority.Action4
		track.Looped = true
		track:Play(0.2)
		sitTrack = track
	end
end

local function updateBumper(dt: number, root: BasePart, humanoid: Humanoid)
	local on = me:GetAttribute("Park_Bumper") ~= nil
	if not on then
		if carLV then
			stopCar()
		end
		return
	end
	if not carLV or carLV.Parent ~= root then
		stopCar()
		startCar(root, humanoid)
	end
	humanoid.JumpHeight = 0
	-- 핸들: 조이스틱/WASD 방향 쪽으로 차 머리를 천천히 돌림, 그 방향으로 가속
	local want = humanoid.MoveDirection
	if want.Magnitude > 0.1 then
		local target = math.atan2(-want.X, -want.Z)
		local diff = (target - carHeading + math.pi) % (2 * math.pi) - math.pi
		local step = math.clamp(diff, -TURN_RATE * dt, TURN_RATE * dt)
		carHeading += step
		-- 거의 반대쪽이면 후진하듯 느리게
		local align = math.cos(diff)
		carSpeed += (MAX_SPEED * math.max(align, 0.25) - carSpeed) * (1 - math.exp(-2.2 * dt))
	else
		carSpeed *= math.exp(-1.6 * dt)
	end
	bumpVel *= math.exp(-3 * dt)
	local fwd = Vector3.new(-math.sin(carHeading), 0, -math.cos(carHeading))
	local lv = carLV :: LinearVelocity
	lv.VectorVelocity = fwd * carSpeed + bumpVel
	if carAO then
		carAO.CFrame = CFrame.Angles(0, carHeading, 0)
	end

	local now = os.clock()
	if now - lastBump < 0.45 then
		return
	end
	local pos = root.Position
	local push: Vector3? = nil
	for _, other in Players:GetPlayers() do
		if other ~= me and other:GetAttribute("Park_Bumper") then
			local oc = other.Character
			local oroot = oc and oc:FindFirstChild("HumanoidRootPart")
			if oroot and oroot:IsA("BasePart") then
				local d = Vector3.new(pos.X - oroot.Position.X, 0, pos.Z - oroot.Position.Z)
				if d.Magnitude < 6.6 and d.Magnitude > 0.01 then
					push = d.Unit * 38
				end
			end
		end
	end
	local b = MAP.Bumper
	if pos.X < b.X1 + 12 then -- 서쪽 벽엔 빈 범퍼카 주차 칸
		push = Vector3.new(30, 0, 0)
	elseif pos.X > b.X2 - 4 then
		push = Vector3.new(-30, 0, 0)
	elseif pos.Z < b.Z1 + 4 then
		push = Vector3.new(0, 0, 30)
	elseif pos.Z > b.Z2 - 4 and math.abs(pos.X - (b.X1 + b.X2) / 2) > 6.5 then -- 입구(폭 12)는 통과
		push = Vector3.new(0, 0, -30)
	end
	if push then
		lastBump = now
		bumpVel = push
		carSpeed *= -0.3 -- 쾅 하고 살짝 뒤로
		shake(0.35, 0.25)
	end
end

local wasBumper = false
local function bumperToast()
	local on = me:GetAttribute("Park_Bumper") ~= nil
	if on and not wasBumper then
		Ui.Toast(Text.Format("Bumper_On"), Color3.fromRGB(255, 200, 40))
	elseif not on and wasBumper then
		stopCar()
	end
	wasBumper = on
end

------------------------------------------------------------------------
-- 귀신의 집
------------------------------------------------------------------------

local zones: { BasePart } = {}
local zoneCooldown: { [BasePart]: number } = {}
local flickers: { PointLight } = {}
local scareGui: ScreenGui = nil :: any
local scareFlash: Frame = nil :: any

local function makeMummy(at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Mummy"
	local wrap = Color3.fromRGB(226, 216, 186)
	local function piece(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material?,
		shape: Enum.PartType?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material or Enum.Material.Fabric
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		if shape then
			p.Shape = shape
		end
		p.CFrame = at * offset
		p.Parent = m
	end
	piece("Torso", Vector3.new(2.4, 3, 1.4), CFrame.new(0, 3.6, 0), wrap)
	piece("Head", Vector3.new(1.7, 1.8, 1.6), CFrame.new(0, 5.9, 0), wrap)
	piece("LegL", Vector3.new(1, 2.4, 1), CFrame.new(-0.6, 1.2, 0), wrap)
	piece("LegR", Vector3.new(1, 2.4, 1), CFrame.new(0.6, 1.2, 0), wrap)
	-- 팔을 앞으로 뻗음
	piece("ArmL", Vector3.new(0.9, 0.9, 3), CFrame.new(-1.6, 4.6, -1.4), wrap)
	piece("ArmR", Vector3.new(0.9, 0.9, 3), CFrame.new(1.6, 4.6, -1.4), wrap)
	for i = 0, 4 do
		piece(
			"Bandage",
			Vector3.new(2.5, 0.2, 1.5),
			CFrame.new(0, 2.4 + i * 0.6, 0) * CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 8 else -8)),
			Color3.fromRGB(180, 168, 136)
		)
	end
	for _, x in { -0.4, 0.4 } do
		piece(
			"Eye",
			Vector3.new(0.35, 0.35, 0.2),
			CFrame.new(x, 6.1, -0.82),
			Color3.fromRGB(255, 40, 40),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
	end
	m.WorldPivot = at
	m.Parent = workspace
	return m
end

-- v13i: 봉인은 개인 도전이다. 중도 퇴장과 재도전을 막지 않는다.
local collected: {[number]: boolean} = {}
local total = 0
local cryptHint: TextLabel
local nextScare = 0
local function inCrypt(pos: Vector3): boolean
	local b = MAP.Mummy
	return pos.Y>b.Y and pos.Y<b.Y+18 and pos.X>b.X1 and pos.X<b.X2 and pos.Z>b.Z1 and pos.Z<b.Z2
end

local function scare(zone: BasePart, root: BasePart)
	if os.clock() < nextScare then return end
	nextScare = os.clock()+6
	local nextPoint = zone:GetAttribute("Park_Next")
	if typeof(nextPoint) == "Vector3" and (zone:GetAttribute("Park_Scare") :: number) % 2 == 0 then
		local start = CFrame.lookAt(nextPoint,Vector3.new(root.Position.X,nextPoint.Y,root.Position.Z))
		local shadow = makeMummy(start)
		local pivot = Instance.new("CFrameValue")
		pivot.Value = start
		pivot.Changed:Connect(function(value: CFrame) shadow:PivotTo(value) end)
		TweenService:Create(pivot,TweenInfo.new(1.65,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{Value=start*CFrame.new(0,0,-8)}):Play()
		task.delay(1.8,function() shadow:Destroy() pivot:Destroy() end)
		return
	end
	-- 미라: 구역 너머 벽 쪽에서 플레이어를 향해 덮침
	local toPlayer = Vector3.new(root.Position.X - zone.Position.X, 0, root.Position.Z - zone.Position.Z)
	local dir = if toPlayer.Magnitude > 0.1 then toPlayer.Unit else Vector3.new(0, 0, 1)
	local floorY = zone.Position.Y - 3
	local startPos = Vector3.new(zone.Position.X, floorY - 7, zone.Position.Z) - dir * 2.5
	local endPos = Vector3.new(root.Position.X, floorY, root.Position.Z) - dir * 3
	local mummy = makeMummy(CFrame.lookAt(startPos, startPos + dir))
	local holder = Instance.new("CFrameValue")
	holder.Value = CFrame.lookAt(startPos, startPos + dir)
	holder.Changed:Connect(function(v: CFrame)
		mummy:PivotTo(v)
	end)
	local up = TweenService:Create(
		holder,
		TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Value = CFrame.lookAt(endPos, endPos + dir) }
	)
	up:Play()
	shake(0.9, 0.6)
	scareFlash.BackgroundTransparency = 0.76
	TweenService:Create(scareFlash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxasset://sounds/swoosh.wav"
	sound.Volume = 0.42
	sound.PlaybackSpeed = 0.6
	sound.Parent = root
	sound:Play()
	task.delay(1.6, function()
		mummy:Destroy()
		holder:Destroy()
		sound:Destroy()
	end)
end

local function updateHaunted(root: BasePart)
	cryptHint.Visible = inCrypt(root.Position)
	if not cryptHint.Visible then return end
	local now = os.clock()
	for _, zone in zones do
		if zone.Parent then
			local rel = zone.CFrame:PointToObjectSpace(root.Position)
			local half = zone.Size / 2
			if math.abs(rel.X) < half.X and math.abs(rel.Y) < half.Y + 2 and math.abs(rel.Z) < half.Z then
				if now >= (zoneCooldown[zone] or 0) then
					zoneCooldown[zone] = now + 8
					scare(zone, root)
				end
			end
		end
	end
end

local function watch(d: Instance)
	if d:IsA("BasePart") and d.Name == "ScareZone" then
		table.insert(zones, d)
	elseif d:IsA("PointLight") and d.Parent and d.Parent:GetAttribute("Park_Flicker") then
		table.insert(flickers, d)
	end
end

function Activities.IsSkating(): boolean
	return skating
end

function Activities.Start()
	scareGui = Ui.ScreenGui("ParkScare", 40)
	scareGui.IgnoreGuiInset = true
	cryptHint = Ui.Text(scareGui,Text.Format("CryptHint",{n=0}),UDim2.fromScale(0.48,0.047),UDim2.fromScale(0.26,0.17),{Color=Color3.fromRGB(255,218,145),Stroke=Color3.new()})
	cryptHint.Visible = false
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(use: ProximityPrompt)
		local kind = use:GetAttribute("Park_Prompt")
		if kind == "IceLap" then task.spawn(lap) return end
		if kind ~= "Relic" and kind ~= "Escape" then return end
		local root = rootAndHumanoid()
		if not root or not inCrypt(root.Position) then return end
		if kind == "Relic" then
			local id = use:GetAttribute("Park_Relic")
			if type(id) ~= "number" or collected[id] then return end
			collected[id] = true
			total += 1
			Ui.Toast(Text.Format("CryptHint",{n=total}))
		elseif total == 3 then
			Ui.Toast(Text.Format("CryptWin"))
			total = 0
			table.clear(collected)
		else
			Ui.Toast(Text.Format("CryptMissing",{n=3-total}))
		end
		cryptHint.Text = Text.Format("CryptHint",{n=total})
	end)
	scareFlash = Ui.Frame(scareGui, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.fromRGB(120, 0, 0), 1)
	for _, d in workspace:GetDescendants() do
		watch(d)
	end
	workspace.DescendantAdded:Connect(watch)
	me:GetAttributeChangedSignal("Park_Bumper"):Connect(bumperToast)

	local camera = workspace.CurrentCamera
	local flickerT = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local root, humanoid = rootAndHumanoid()
		if root and humanoid then
			updateSkate(dt, root, humanoid)
			updateBumper(dt, root, humanoid)
			updateHaunted(root)
		end
		flickerT += dt
		if flickerT > 0.08 then
			flickerT = 0
			for _, l in flickers do
				l.Brightness = 1.15 + 0.18*math.sin(os.clock()*4 + l.Range)
			end
		end
		-- 화면 흔들림
		local now = os.clock()
		if now < shakeUntil then
			local p = shakePower * (shakeUntil - now)
			camera.CFrame = camera.CFrame
				* CFrame.Angles(math.rad((math.random() - 0.5) * 1.5 * p), math.rad((math.random() - 0.5) * 1.5 * p), 0) -- v13: 덜 흔들리게
		else
			shakePower = 0
		end
	end)
end

return Activities
