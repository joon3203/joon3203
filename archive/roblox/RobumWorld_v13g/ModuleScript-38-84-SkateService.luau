--!strict
--[[
	SkateService — 아이스링크 스케이트 신발 + 기술 (v10, 2026-12-05).

	  Net.Request "Skate", bool  → 링크 위면 두 발에 스케이트(흰 부츠 + 은색 날)를 용접 / 벗기기 (모두에게 보임)
	  Net.Request "Trick", name  → Player Attribute Park_Trick = "이름:번호" (모든 클라이언트 Poses가 팔 자세를 그림)
	  회전·점프 자체는 캐릭터 주인 클라이언트(Skate.luau)가 하고, 위치는 로블록스가 자동으로 복제한다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Game.Config)

local SkateService = {}

local TRICKS = { Axel = true, Spin = true, Arabesque = true }
local lastTrick: { [Player]: number } = {}

local function onRink(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local p = root.Position
	local rink = Config.Game.Map.Rink
	return math.abs(p.X) < rink.HalfX + 6 and math.abs(p.Z) < rink.HalfZ + 6 and p.Y < Config.Game.Map.Dome.B1Y + 23
end

local function piece(
	parent: Instance,
	foot: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
)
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
	p.CFrame = foot.CFrame * offset
	p.Parent = parent
	local w = Instance.new("WeldConstraint")
	w.Part0 = foot
	w.Part1 = p
	w.Parent = p
end

local function wear(player: Player)
	local character = player.Character
	if not character or character:FindFirstChild("ParkSkates") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "ParkSkates"
	local feet: { BasePart } = {}
	for _, n in { "LeftFoot", "RightFoot" } do
		local f = character:FindFirstChild(n)
		if f and f:IsA("BasePart") then
			table.insert(feet, f)
		end
	end
	local r6 = #feet == 0
	if r6 then
		for _, n in { "Left Leg", "Right Leg" } do
			local f = character:FindFirstChild(n)
			if f and f:IsA("BasePart") then
				table.insert(feet, f)
			end
		end
	end
	for _, foot in feet do
		-- 발 밑면 기준: R15 발은 높이 ~0.3, R6 다리는 2
		local bottom = -foot.Size.Y / 2
		local bootH = if r6 then 0.9 else 0.75
		piece(
			folder,
			foot,
			"Boot",
			Vector3.new(foot.Size.X + 0.12, bootH, math.max(foot.Size.Z + 0.25, 1.1)),
			CFrame.new(0, bottom + bootH / 2 - 0.02, -0.08),
			Color3.fromRGB(250, 248, 252),
			Enum.Material.SmoothPlastic
		)
		piece(
			folder,
			foot,
			"Lace",
			Vector3.new(foot.Size.X * 0.5, bootH * 0.7, 0.06),
			CFrame.new(0, bottom + bootH * 0.5, -math.max(foot.Size.Z + 0.25, 1.1) / 2 - 0.08),
			Color3.fromRGB(255, 150, 190),
			Enum.Material.Fabric
		)
		piece(
			folder,
			foot,
			"Blade",
			Vector3.new(0.1, 0.32, math.max(foot.Size.Z + 0.5, 1.4)),
			CFrame.new(0, bottom - 0.2, -0.08),
			Color3.fromRGB(210, 220, 235),
			Enum.Material.Metal
		)
	end
	folder.Parent = character
end

local function remove(player: Player)
	local character = player.Character
	local f = character and character:FindFirstChild("ParkSkates")
	if f then
		f:Destroy()
	end
end

function SkateService.Skate(player: Player, on: any)
	if on == true and onRink(player) then
		wear(player)
		player:SetAttribute("Park_Skating", true) -- v11: 모든 클라이언트가 스케이트 자세·날 자국을 그림
	elseif on == false then
		remove(player)
		player:SetAttribute("Park_Skating", nil)
	end
end

function SkateService.Trick(player: Player, name: any)
	if type(name) ~= "string" or not TRICKS[name] or not onRink(player) then
		return
	end
	local t = os.clock()
	if t - (lastTrick[player] or 0) < 1 then
		return
	end
	lastTrick[player] = t
	player:SetAttribute("Park_Trick", string.format("%s:%d", name, math.floor(t * 10) % 100000))
end

function SkateService.Init()
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		lastTrick[player] = nil
	end)
end

return SkateService
