--!strict
--[[
	BumperService — 범퍼카. 경기장 입구 프롬프트(Park_Prompt = "Bumper")를 누르면
	캐릭터에 범퍼카 모형을 용접하고(다리가 차체 안에 숨음) 속도를 올린다.
	다시 누르거나 경기장 밖으로 나가면 차를 뗀다.
	부딪힘 튕김은 클라이언트(BumperClient)가 처리한다 (캐릭터 물리는 클라이언트 소유).
	Player Attribute Park_Bumper = 차 색 번호 (탑승 중 표시)
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ServerScriptService = game:GetService("ServerScriptService")

local RideMap = require(ServerScriptService.Game.Map.RideMap)

local BumperService = {}

local ATTR = "Park_Bumper"
local SPEED = 32 -- v12: 26 → 32 (모든 놀이기구 빠르게)
local COLORS = {
	Color3.fromRGB(255, 70, 90),
	Color3.fromRGB(60, 150, 255),
	Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(80, 210, 120),
	Color3.fromRGB(190, 110, 255),
	Color3.fromRGB(255, 140, 50),
}
local cars: { [Player]: Model } = {}
local oldHip: { [Player]: number } = {}
-- v13d: 앉은 자세로 차 안에 들어가게 R15는 엉덩이 높이를 낮춤 (바닥 위 엉덩이 ≈ 1.5)
local SIT_HIP = 1.6
local colorIndex = 0

local function part(
	model: Model,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	root: BasePart,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	if shape then
		p.Shape = shape
	end
	p.CFrame = root.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = model
	return p
end

local function attach(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return
	end
	colorIndex += 1
	local color = COLORS[(colorIndex % #COLORS) + 1]
	local model = Instance.new("Model")
	model.Name = "BumperCar"
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		oldHip[player] = humanoid.HipHeight
		humanoid.HipHeight = SIT_HIP
	end
	-- HRP 중심은 바닥 위 (HipHeight + 몸통 반). 차체 바닥이 바닥 위 0.3에 오게
	local floorY = -(humanoid.HipHeight + root.Size.Y / 2)
	local base = CFrame.new(0, floorY, 0)
	part(
		model,
		"Body",
		Vector3.new(5, 1.9, 6.4),
		base * CFrame.new(0, 1.3, 0.2),
		color,
		Enum.Material.SmoothPlastic,
		root
	)
	part(
		model,
		"Hood",
		Vector3.new(4.6, 0.8, 2.2),
		base * CFrame.new(0, 2.5, -2.1),
		color,
		Enum.Material.SmoothPlastic,
		root
	)
	part(
		model,
		"Bumper",
		Vector3.new(5.8, 0.9, 7.2),
		base * CFrame.new(0, 0.75, 0.2),
		Color3.fromRGB(30, 30, 36),
		Enum.Material.Rubber,
		root
	)
	part(
		model,
		"SeatBack",
		Vector3.new(3.6, 2.4, 0.6),
		base * CFrame.new(0, 3, 2.4),
		Color3.fromRGB(240, 240, 245),
		Enum.Material.SmoothPlastic,
		root
	)
	part(
		model,
		"Wheel",
		Vector3.new(0.3, 1.6, 1.6),
		base * CFrame.new(0, 3.3, -1.2) * CFrame.Angles(math.rad(-30), 0, math.rad(90)),
		Color3.fromRGB(40, 40, 46),
		Enum.Material.SmoothPlastic,
		root,
		Enum.PartType.Cylinder
	)
	part(
		model,
		"Pole",
		Vector3.new(0.25, 7, 0.25),
		base * CFrame.new(0, 5.6, 3.1),
		Color3.fromRGB(200, 200, 210),
		Enum.Material.Metal,
		root
	)
	local spark = part(
		model,
		"Spark",
		Vector3.new(0.6, 0.6, 0.6),
		base * CFrame.new(0, 9.2, 3.1),
		Color3.fromRGB(150, 220, 255),
		Enum.Material.Neon,
		root,
		Enum.PartType.Ball
	)
	local light = Instance.new("PointLight")
	light.Range = 8
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(150, 220, 255)
	light.Parent = spark
	part(
		model,
		"Stripe",
		Vector3.new(5.1, 0.3, 6.5),
		base * CFrame.new(0, 1.8, 0.2),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic,
		root
	)
	model.Parent = character
	cars[player] = model
	humanoid.WalkSpeed = SPEED
	humanoid.JumpHeight = 0
	player:SetAttribute(ATTR, colorIndex)
end

local function detach(player: Player)
	local model = cars[player]
	if model then
		model:Destroy()
		cars[player] = nil
	end
	player:SetAttribute(ATTR, nil)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 16
		humanoid.JumpHeight = 7.2
		local hip = oldHip[player]
		if hip and humanoid.RigType == Enum.HumanoidRigType.R15 then
			humanoid.HipHeight = hip
		end
	end
	oldHip[player] = nil
end

local function inside(pos: Vector3): boolean
	local b = RideMap.Bumper
	return pos.X > b.X1 - 1
		and pos.X < b.X2 + 1
		and pos.Z > b.Z1 - 1
		and pos.Z < b.Z2 + 1
		and math.abs(pos.Y - b.Y - 3) < 6
end

-- 프롬프트 처리 (Studio 테스트 훅도 이 함수를 부른다)
function BumperService.OnPrompt(prompt: ProximityPrompt, player: Player)
	if prompt:GetAttribute("Park_Prompt") ~= "Bumper" then
		return
	end
	if cars[player] then
		detach(player)
		return
	end
	if player:GetAttribute("Park_Ride") then
		return
	end
	attach(player)
	-- 경기장 안쪽으로 한 걸음 들여보냄
	local character = player.Character
	if character and cars[player] then
		local b = RideMap.Bumper
		-- 경기장 안쪽(북쪽)을 보고 출발
		character:PivotTo(CFrame.new((b.X1 + b.X2) / 2, b.Y + 3.2, b.Z2 - 7))
	end
end

function BumperService.Init()
	ProximityPromptService.PromptTriggered:Connect(BumperService.OnPrompt)
	Players.PlayerRemoving:Connect(function(player: Player)
		cars[player] = nil
		oldHip[player] = nil
	end)
	task.spawn(function()
		while true do
			for player, model in cars do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not model.Parent or not root or not root:IsA("BasePart") or not inside(root.Position) then
					detach(player)
				end
			end
			task.wait(0.5)
		end
	end)
end

return BumperService
