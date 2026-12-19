--!strict
--[[
	SnackService — 먹거리 받기 (v7).
	맵의 "SnackCounter"(Attribute Park_Snack)마다 메뉴(Shared/Foods)를 붙인다.
	  메뉴가 하나뿐(풍선)이면 프롬프트를 누르면 바로 지급, 여러 개면 클라이언트 메뉴 창(SnackMenu)에서 골라
	  Net.Request "Snack" → Order(그 메뉴를 파는 계산대 근처인지 확인) → 손에 드는 Tool 지급 (무료, 같은 것은 하나만, 최대 4개).
	모양: ServerStorage.ParkAssets의 실제 음식 메시(츄러스·팝콘·핫도그·아이스크림·마카롱·컵케이크·케이크·팬케이크·버블티),
	에셋이 없는 솜사탕·탕후루·풍선은 Part로 만든다. 클릭하면 하트가 톡톡.
]]

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Players = game:GetService("Players")

local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Foods = require(ReplicatedStorage.Game.Foods)
local Net = require(ReplicatedStorage.Game.Net)

local SnackService = {}

local MAX = 4
local NEAR = 16 -- 메뉴 주문은 그 메뉴를 파는 계산대 근처에서만
-- v10: 무한으로 못 먹게 — 음식마다 한 입 수(Foods.Bites), 다 먹으면 사라짐.
--      다 먹을 때마다 배부름 +1, 60초마다 -1. 배부름 FULL 이상이면 새로 못 받음 ("배불러요")
local BITE_COOLDOWN = 0.9
local FULL = 3 -- v11: 이 이상에서 먹으면 랜덤으로 토함
local OVERFULL = 4 -- 이 이상이면 새로 못 받음
local FULL_DECAY = 60
local fullness: { [Player]: { n: number, at: number } } = {}
Players.PlayerRemoving:Connect(function(player: Player)
	fullness[player] = nil
end)

local function fullOf(player: Player): number
	local f = fullness[player]
	if not f then
		return 0
	end
	local decayed = math.floor((os.clock() - f.at) / FULL_DECAY)
	if decayed > 0 then
		f.n = math.max(0, f.n - decayed)
		f.at += decayed * FULL_DECAY
	end
	return f.n
end

local function addFull(player: Player)
	local n = fullOf(player)
	local f = fullness[player]
	if f then
		f.n = n + 1
	else
		fullness[player] = { n = 1, at = os.clock() }
	end
end

local notifyRemote: RemoteEvent = nil :: any

-- v11: 우웩 (모든 클라이언트의 Poses가 Park_Vomit 값이 바뀌면 그림). 배부름은 0으로
local lastVomit: { [Player]: number } = {}
function SnackService.Vomit(player: Player, key: string)
	if lastVomit[player] and os.clock() - (lastVomit[player] :: number) < 20 then
		return
	end
	lastVomit[player] = os.clock()
	fullness[player] = nil
	player:SetAttribute("Park_Vomit", tostring(math.floor(os.clock() * 10) % 100000))
	if notifyRemote then
		notifyRemote:FireClient(player, key)
	end
end

function SnackService.Fullness(player: Player): number
	return fullOf(player)
end

type Counter = { part: BasePart, menu: Foods.Menu }
local counters: { Counter } = {}

local BALLOON_COLORS = {
	Color3.fromRGB(255, 120, 160),
	Color3.fromRGB(150, 200, 255),
	Color3.fromRGB(255, 220, 120),
	Color3.fromRGB(200, 160, 255),
	Color3.fromRGB(160, 230, 200),
}

local function bit(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- 에셋이 없는 음식: Part로 (기준 = 손잡이 아래 끝, 위로 자람)
local function procedural(id: string, root: CFrame, folder: Instance)
	-- v13h: 종이컵, 초콜릿 표면, 마시멜로와 눈사람 장식을 따로 만든다.
	if id == "Cocoa" then
		local white, red, brown = Color3.fromRGB(255, 244, 218), Color3.fromRGB(182, 40, 64), Color3.fromRGB(75, 36, 28)
		local function layer(y: number, h: number, r: number, col: Color3)
			bit(folder, "Cup", Vector3.new(h, r, r), root * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2), col, nil, Enum.PartType.Cylinder)
		end
		layer(-0.1, 0.92, 0.83, red)
		layer(-0.16, 0.32, 0.86, white)
		layer(0.36, 0.08, 0.93, white)
		layer(0.4, 0.035, 0.82, brown)
		bit(folder, "Marshmallow", Vector3.one * 0.46, root * CFrame.new(0, 0.58, 0), white, nil, Enum.PartType.Ball)
		for _, x in {-0.08, 0.08} do
			bit(folder, "Chip", Vector3.one * 0.056, root * CFrame.new(x, 0.62, -0.211), brown, nil, Enum.PartType.Ball)
		end
		bit(folder, "Carrot", Vector3.new(0.06, 0.06, 0.12), root * CFrame.new(0, 0.55, -0.245), Color3.fromRGB(255, 136, 49))
		for k = 1, 6 do
			local a = k * math.pi / 3
			bit(folder, "Cream", Vector3.one * 0.16, root * CFrame.new(0.3 * math.sin(a), 0.45, 0.3 * math.cos(a)), white, nil, Enum.PartType.Ball)
		end
	elseif id == "Churros" then
		-- 별모양 츄러스: 가운데 기둥 + 홈 8줄 + 설탕(모래 재질) + 빨강·흰 줄무늬 종이
		local tilt = root * CFrame.Angles(0, 0, math.rad(6))
		local dough = Color3.fromRGB(196, 128, 60)
		bit(folder, "Core", Vector3.new(0.34, 1.9, 0.34), tilt * CFrame.new(0, 0.95, 0), dough, Enum.Material.Sand)
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			bit(
				folder,
				"Ridge" .. k,
				Vector3.new(0.12, 1.86, 0.12),
				tilt * CFrame.new(math.cos(a) * 0.17, 0.95, math.sin(a) * 0.17) * CFrame.Angles(0, -a, 0),
				if k % 2 == 0 then dough else Color3.fromRGB(226, 170, 100),
				Enum.Material.Sand
			)
		end
		bit(
			folder,
			"SugarTip",
			Vector3.new(0.36, 0.2, 0.36),
			tilt * CFrame.new(0, 1.9, 0),
			Color3.fromRGB(236, 200, 150),
			Enum.Material.Sand,
			Enum.PartType.Ball
		)
		for k = 0, 2 do
			bit(
				folder,
				"Sleeve" .. k,
				Vector3.new(0.5, 0.18, 0.5),
				root * CFrame.new(0, 0.12 + k * 0.18, 0),
				if k % 2 == 0 then Color3.fromRGB(230, 50, 70) else Color3.fromRGB(255, 255, 255)
			)
		end
	elseif id == "CottonCandy" then
		bit(folder, "Stick", Vector3.new(0.14, 1.6, 0.14), root * CFrame.new(0, 0.8, 0), Color3.fromRGB(245, 236, 220))
		local puffs: { { any } } = {
			{ Vector3.new(0, 2.1, 0), 1.5, Color3.fromRGB(255, 182, 218) },
			{ Vector3.new(0.45, 2.5, 0.2), 1.1, Color3.fromRGB(255, 196, 228) },
			{ Vector3.new(-0.4, 2.45, -0.25), 1.1, Color3.fromRGB(214, 196, 255) },
			{ Vector3.new(0.1, 2.85, -0.1), 1.0, Color3.fromRGB(226, 206, 255) },
			{ Vector3.new(-0.2, 1.75, 0.35), 0.9, Color3.fromRGB(255, 206, 232) },
			{ Vector3.new(0.35, 1.8, -0.35), 0.9, Color3.fromRGB(220, 200, 255) },
			{ Vector3.new(-0.5, 2.0, 0.3), 0.8, Color3.fromRGB(255, 220, 238) },
		}
		for i, q in puffs do
			local p = bit(
				folder,
				"Puff" .. i,
				Vector3.one * (q[2] :: number),
				root * CFrame.new(q[1] :: Vector3),
				q[3] :: Color3,
				Enum.Material.Fabric,
				Enum.PartType.Ball
			)
			p.Transparency = 0.08
		end
	elseif id == "Tanghulu" then
		bit(
			folder,
			"Skewer",
			Vector3.new(0.08, 2.2, 0.08),
			root * CFrame.new(0, 1.1, 0),
			Color3.fromRGB(220, 190, 140),
			Enum.Material.Wood
		)
		for k = 0, 3 do
			local y = 0.75 + k * 0.42
			local berry = bit(
				folder,
				"Berry" .. k,
				Vector3.new(0.42, 0.5, 0.42),
				root * CFrame.new(0, y, 0) * CFrame.Angles(0, k * 1.3, 0),
				Color3.fromRGB(220, 30, 50),
				Enum.Material.SmoothPlastic,
				Enum.PartType.Ball
			)
			berry.Reflectance = 0.35 -- 설탕 코팅 반짝임
			local glaze = bit(
				folder,
				"Glaze" .. k,
				Vector3.new(0.47, 0.55, 0.47),
				berry.CFrame,
				Color3.fromRGB(255, 230, 220),
				Enum.Material.Glass,
				Enum.PartType.Ball
			)
			glaze.Transparency = 0.7
			bit(
				folder,
				"Leaf" .. k,
				Vector3.new(0.2, 0.04, 0.2),
				root * CFrame.new(0, y + 0.24, 0) * CFrame.Angles(0, k, 0),
				Color3.fromRGB(80, 170, 70)
			)
		end
	else -- Balloon: 하트 모양 (공 두 개 + 아래 뾰족)
		local c = BALLOON_COLORS[math.random(1, #BALLOON_COLORS)]
		bit(folder, "String", Vector3.new(0.05, 4.6, 0.05), root * CFrame.new(0, 2.3, 0), Color3.fromRGB(255, 255, 255))
		for _, x in { -0.55, 0.55 } do
			local b = bit(
				folder,
				"Lobe",
				Vector3.new(1.6, 1.6, 1.2),
				root * CFrame.new(x, 5.6, 0),
				c,
				Enum.Material.SmoothPlastic,
				Enum.PartType.Ball
			)
			b.Reflectance = 0.15
		end
		local tip = bit(
			folder,
			"Tip",
			Vector3.new(1.2, 1.2, 1.0),
			root * CFrame.new(0, 5.0, 0) * CFrame.Angles(0, 0, math.rad(45)),
			c
		)
		tip.Reflectance = 0.15
	end
end

-- 계산대 위 진열용 (VenueService·맵에서도 씀): 음식 모델을 크기 size로 바닥점 ground에
function SnackService.DisplayModel(id: string, size: number?): Model?
	local food = Foods.Get(id)
	if not food then
		return nil
	end
	local folder = Instance.new("Model")
	folder.Name = "Food_" .. id
	local assets = ServerStorage:FindFirstChild("ParkAssets")
	local src = food.Asset and assets and assets:FindFirstChild(food.Asset :: string)
	if src and src:IsA("Model") then
		local m = src:Clone()
		local _, s = m:GetBoundingBox()
		local longest = math.max(s.X, s.Y, s.Z)
		if longest > 0 then
			m:ScaleTo(m:GetScale() * (size or food.Hold) / longest)
		end
		m:PivotTo(CFrame.new())
		for _, c in m:GetChildren() do
			c.Parent = folder
		end
		m:Destroy()
	else
		procedural(id, CFrame.new(), folder)
		if size then
			folder:ScaleTo(size / food.Hold)
		end
	end
	folder.WorldPivot = CFrame.new()
	return folder
end

local function makeTool(id: string): Tool?
	local food = Foods.Get(id)
	local model = SnackService.DisplayModel(id)
	if not food or not model then
		return nil
	end
	local tool = Instance.new("Tool")
	tool.Name = id
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ToolTip = food.Ko
	tool:SetAttribute("Park_SnackTool", true)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.4, 0.4)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.Massless = true
	handle.CFrame = CFrame.new()
	handle.Parent = tool
	model:PivotTo(CFrame.new(0, -0.3, 0))
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = d
			weld.Parent = d
		end
	end
	model.Parent = tool
	-- 한 입 먹기 (클릭): 하트 몇 개
	local hearts = Instance.new("ParticleEmitter")
	hearts.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	hearts.Color = ColorSequence.new(Color3.fromRGB(255, 140, 190), Color3.fromRGB(255, 220, 240))
	hearts.LightEmission = 0.6
	hearts.Size = NumberSequence.new(0.35, 0)
	hearts.Lifetime = NumberRange.new(0.6, 1)
	hearts.Speed = NumberRange.new(2, 4)
	hearts.SpreadAngle = Vector2.new(60, 60)
	hearts.Rate = 0
	hearts.Parent = handle
	local bites = food.Bites or 5
	tool:SetAttribute("Park_Bites", bites)
	tool:SetAttribute("Park_BitesMax", bites)
	local last = 0
	tool.Activated:Connect(function()
		local character = tool.Parent
		local player = if character then Players:GetPlayerFromCharacter(character) else nil
		if not player or food.Bites == 0 or os.clock() - last < BITE_COOLDOWN then
			if food.Bites == 0 then
				hearts:Emit(8) -- 풍선: 먹는 게 아니라 하트만
			end
			return
		end
		last = os.clock()
		local left = (tool:GetAttribute("Park_Bites") :: number) - 1
		tool:SetAttribute("Park_Bites", left)
		-- 먹는 모션·소리는 모든 클라이언트(Social)가 이 Attribute를 보고 그린다
		player:SetAttribute(
			"Park_Eat",
			string.format("%s:%d", food.Sound or "Crunch", math.floor(os.clock() * 10) % 100000)
		)
		hearts:Emit(5)
		-- v11: 배부른데 더 먹으면 가끔 우웩
		if fullOf(player) >= FULL and math.random() < 0.18 then
			task.delay(0.6, function()
				SnackService.Vomit(player, "Snack_Sick")
			end)
		end
		if left <= 0 then
			addFull(player)
			notifyRemote:FireClient(player, "Snack_Done", { food = food.Ko, foodEn = food.En })
			task.delay(0.5, function()
				tool:Destroy()
			end)
		else
			-- 먹은 만큼 작아짐
			local max = tool:GetAttribute("Park_BitesMax") :: number
			pcall(function()
				model:ScaleTo(0.45 + 0.55 * left / max)
			end)
		end
	end)
	tool.Grip = CFrame.new(0, -0.1, 0.1)
	return tool
end

local function count(player: Player): (number, { [string]: boolean })
	local have: { [string]: boolean } = {}
	local n = 0
	local function scan(container: Instance?)
		if not container then
			return
		end
		for _, t in container:GetChildren() do
			if t:IsA("Tool") and t:GetAttribute("Park_SnackTool") then
				have[t.Name] = true
				n += 1
			end
		end
	end
	scan(player:FindFirstChildOfClass("Backpack"))
	scan(player.Character)
	return n, have
end

local function give(player: Player, id: string)
	if not Foods.Get(id) then
		return
	end
	local n, have = count(player)
	if have[id] or n >= MAX then
		return
	end
	local food = Foods.Get(id) :: Foods.Food
	if food.Bites ~= 0 and fullOf(player) >= OVERFULL then
		notifyRemote:FireClient(player, "Snack_Full")
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local tool = makeTool(id)
	if not tool then
		return
	end
	tool.Parent = backpack
	-- 바로 손에 쥐어 줌
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:EquipTool(tool)
	end
end

-- 계산대 위에 메뉴 음식 진열 (계산대 앵커 아래 높이 drop에 나란히)
local function display(counter: BasePart, menu: Foods.Menu)
	local n = #menu.Items
	for i, id in menu.Items do
		local m = SnackService.DisplayModel(id, 1.3)
		if m then
			local x = (i - (n + 1) / 2) * 1.7
			-- 계산대 윗면 높이는 아래로 쏴서 찾음 (못 찾으면 앵커 0.5 아래)
			local top = counter.CFrame * CFrame.new(x, 0, 1.0)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { counter }
			local hit = workspace:Raycast(top.Position, Vector3.new(0, -3, 0), params)
			local y = if hit then hit.Position.Y - top.Position.Y else -0.5
			local box, bounds = m:GetBoundingBox()
			local lift = bounds.Y / 2 - box.Position.Y
			m:PivotTo(top * CFrame.new(0, y + lift + 0.025, 0) * CFrame.Angles(0, math.rad(180 + (i % 2) * 20 - 10), 0))
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
				end
			end
			m.Parent = counter.Parent
		end
	end
end

function SnackService.Setup(mapRoot: Instance)
	for _, d in mapRoot:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "SnackCounter" then
			local id = d:GetAttribute("Park_Snack")
			local menu = if type(id) == "string" then Foods.MenuForCounter(id) else nil
			if menu then
				table.insert(counters, { part = d, menu = menu })
				local p = Instance.new("ProximityPrompt")
				p.ActionText = "Snack"
				p.ObjectText = menu.Ko
				p.HoldDuration = 0
				p.MaxActivationDistance = 10
				p.RequiresLineOfSight = false
				p:SetAttribute("Park_Prompt", "Snack")
				p:SetAttribute("Park_SnackId", id)
				p:SetAttribute("Park_Menu", menu.Id)
				p.Parent = d
				if menu.Id ~= "Balloon" then
					display(d, menu)
				end
			end
		end
	end
end

-- 프롬프트: 메뉴가 하나뿐이면 바로 지급 (여러 개면 클라이언트가 메뉴 창을 연다)
function SnackService.OnPrompt(prompt: ProximityPrompt, player: Player)
	if prompt:GetAttribute("Park_Prompt") ~= "Snack" then
		return
	end
	local menu = Foods.GetMenu(tostring(prompt:GetAttribute("Park_Menu")))
	if menu and #menu.Items == 1 then
		give(player, menu.Items[1])
	end
end

-- 메뉴 창에서 고른 음식: 그 음식을 파는 계산대 근처인지 확인 후 지급
function SnackService.Order(player: Player, foodId: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	for _, c in counters do
		if Foods.MenuHas(c.menu, foodId) and (c.part.Position - root.Position).Magnitude <= NEAR then
			give(player, foodId)
			return
		end
	end
end

function SnackService.Init()
	notifyRemote = Remotes.Event(Net.Notify)
	ProximityPromptService.PromptTriggered:Connect(SnackService.OnPrompt)
end

return SnackService
