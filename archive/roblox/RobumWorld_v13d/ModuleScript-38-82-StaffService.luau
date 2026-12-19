--!strict
--[[
	StaffService — 다람쥐 크루 NPC 세우기 (Shared/Staff).
	R15 모형(Players:CreateHumanoidModelFromDescription) + 다람쥐 귀·꼬리 + 크루 유니폼(Looks) + 머리,
	고정(Anchored) 후 기본 대기 애니메이션. [말 걸기] 프롬프트(Park_Prompt "Staff", Park_Staff = Id)를 누르면
	누른 사람을 보며 손 흔들기. 말풍선 글은 클라이언트(StaffClient)가 띄운다.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Looks = require(ReplicatedStorage.Game.Looks)
local Staff = require(ReplicatedStorage.Game.Staff)

local StaffService = {}

local TAG = "Staff"
local IDLE_ANIM = "rbxassetid://507766388" -- 로블록스 기본 R15 대기
local WAVE_ANIM = "rbxassetid://507770239" -- 로블록스 기본 R15 손 흔들기

type Npc = { model: Model, root: BasePart, base: CFrame, wave: AnimationTrack?, busyUntil: number }
local npcs: { [string]: Npc } = {}

local function desc(crew: Staff.Crew): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	for _, k in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
		(d :: any)[k] = Staff.Skin
	end
	local u = Looks.GetUniform(crew.Uniform)
	if u then
		d.Shirt = u.Shirt
		d.Pants = u.Pants
	end
	d.HairAccessory = tostring(crew.Hair)
	d.HatAccessory = tostring(Staff.Ears)
	d.BackAccessory = tostring(Staff.Tail)
	d.HeightScale = 0.92
	d.HeadScale = 1.08
	return d
end

-- 교복 대여점 입구 옆 자리 (Dome이 만든 Park_Special = "Wardrobe" 상점의 입구 프롬프트 기준)
local function nearSpot(mapRoot: Instance, special: string): CFrame?
	for _, d in mapRoot:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Park_Special") == special then
			local best: BasePart? = nil
			for _, a in d:GetChildren() do
				if a:IsA("BasePart") and a.Name == "PromptAnchor" then
					-- 입구 앞(가게 바깥쪽) 앵커 = 가게 기준점에서 더 먼 쪽
					if
						not best
						or (a.Position - d:GetPivot().Position).Magnitude
							> (best.Position - d:GetPivot().Position).Magnitude
					then
						best = a
					end
				end
			end
			if best then
				local out = (best.Position - d:GetPivot().Position) * Vector3.new(1, 0, 1)
				local dir = if out.Magnitude > 0.1 then out.Unit else Vector3.new(0, 0, 1)
				local side = Vector3.new(-dir.Z, 0, dir.X)
				local p = best.Position + side * 6
				return CFrame.lookAt(p, p + dir)
			end
		end
	end
	return nil
end

local function floorAt(p: Vector3, ignore: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(p + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), params) -- 위 차양·간판에 안 걸리게 낮게
	return if hit then hit.Position.Y else p.Y
end

local function spawnCrew(folder: Instance, crew: Staff.Crew, spot: CFrame)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc(crew), Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		Log.Warn(TAG, "Crew %s failed: %s", crew.Id, tostring(model))
		return
	end
	model.Name = "Crew_" .. crew.Id
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = crew.Ko
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- 이름표는 클라이언트 말풍선 위에
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = d == root
			d.CanTouch = false
			d.CanQuery = d == root
		end
	end
	root.Anchored = true
	model:SetAttribute("Park_Staff", crew.Id)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = folder
	local y = floorAt(spot.Position, { model })
	local base = CFrame.new(spot.Position.X, y + humanoid.HipHeight + root.Size.Y / 2, spot.Position.Z) * spot.Rotation
	model:PivotTo(base)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local idle = Instance.new("Animation")
	idle.AnimationId = IDLE_ANIM
	local wave = Instance.new("Animation")
	wave.AnimationId = WAVE_ANIM
	local npc: Npc = { model = model, root = root, base = base, busyUntil = 0 }
	pcall(function()
		local t = animator:LoadAnimation(idle)
		t.Looped = true
		t:Play()
		npc.wave = animator:LoadAnimation(wave)
	end)
	npcs[crew.Id] = npc
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Talk"
	p.ObjectText = crew.Ko
	p.HoldDuration = 0
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.F
	p:SetAttribute("Park_Prompt", "Staff")
	p:SetAttribute("Park_Staff", crew.Id)
	p.Parent = root
end

function StaffService.OnPrompt(prompt: ProximityPrompt, player: Player)
	if prompt:GetAttribute("Park_Prompt") ~= "Staff" then
		return
	end
	local npc = npcs[tostring(prompt:GetAttribute("Park_Staff"))]
	local character = player.Character
	local proot = character and character:FindFirstChild("HumanoidRootPart")
	if not npc or not proot or not proot:IsA("BasePart") then
		return
	end
	local now = os.clock()
	if now < npc.busyUntil then
		return
	end
	npc.busyUntil = now + 2.5
	-- 누른 사람 쪽으로 돌아보고 손 흔들기, 4초 뒤 원래 방향
	local pos = npc.base.Position
	local target = Vector3.new(proot.Position.X, pos.Y, proot.Position.Z)
	if (target - pos).Magnitude > 0.5 then
		npc.root.CFrame = CFrame.lookAt(pos, target)
	end
	if npc.wave then
		npc.wave:Play()
	end
	task.delay(4, function()
		if os.clock() >= npc.busyUntil then
			npc.root.CFrame = npc.base
		end
	end)
end

function StaffService.Build(mapRoot: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "ParkCrew"
	folder.Parent = workspace
	for _, crew in Staff.List do
		local spot: CFrame? = if crew.Near then nearSpot(mapRoot, crew.Near :: string) else nil
		if not spot then
			spot = CFrame.lookAt(crew.Pos, crew.Pos + crew.Facing)
		end
		task.spawn(spawnCrew, folder, crew, spot :: CFrame)
	end
end

function StaffService.Init()
	ProximityPromptService.PromptTriggered:Connect(StaffService.OnPrompt)
end

return StaffService
