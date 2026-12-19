--!strict
--[[
	Christmas — 공원 전체 크리스마스 테마 (v11, 2026-12-05).

	  Christmas.Tree(parent, ground, height)   층층 원뿔 트리 + 장식 공 + 나선 전구 + 금색 별 + 선물 더미
	  Christmas.CandyCane(parent, ground, h)   빨강·하양 줄무늬 지팡이
	  Christmas.Wreath(parent, cf, r)          초록 리스 + 빨간 리본 + 전구
	  Christmas.Apply(root)                    맵을 다 지은 뒤 한 번:
	      - 정문 광장 큰 트리 2그루, 돔 안 정문 쪽 트리
	      - 놀이기구 대기줄 입구마다 지팡이 2개
	      - 교복·머리띠 가게 정면에 리스
	      - 바깥 잔디 바닥 → 눈 (얇고 넓은 바닥만, 나무 잎은 그대로)
	전부 충돌 없음(장식) — 길을 막지 않는다. 눈 내리는 효과는 클라이언트(Snow).
]]

local ServerStorage = game:GetService("ServerStorage")

local Kit = require(script.Parent.Kit)

local Christmas = {}

-- v11: 고퀄 모델 (Studio에서 ServerStorage.ParkAssets에 넣어 둠, 스크립트·소리 제거, 높이 16 기준, 피벗 = 바닥 가운데)
--   XmasTreeHD = Creator Store 무료 모델 "Christmas tree" (8348481002), SnowmanHD = "cute snowman" (11960475174)
--   없으면(빈 플레이스 등) 예전처럼 부품으로 직접 짓는다
function Christmas.PlaceHD(parent: Instance, name: string, cf: CFrame, height: number): Model?
	local lib = ServerStorage:FindFirstChild("ParkAssets")
	local tpl = lib and lib:FindFirstChild(name)
	if not tpl or not tpl:IsA("Model") then
		return nil
	end
	local m = tpl:Clone()
	local base = tpl:GetAttribute("Park_Height")
	m:ScaleTo(m:GetScale() * height / (if type(base) == "number" then base else 16))
	m:PivotTo(cf)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m.Parent = parent
	return m
end

local RED = Color3.fromRGB(200, 28, 44)
local GREEN = Color3.fromRGB(26, 104, 58)
local GOLD = Color3.fromRGB(255, 206, 86)
local WHITE = Color3.fromRGB(255, 252, 246)

local function ball(parent: Instance, name: string, d: number, pos: Vector3, color: Color3, mat: Enum.Material?)
	local b = Kit.Shape(Kit.Deco(parent, name, Vector3.one * d, CFrame.new(pos), color, mat), Enum.PartType.Ball)
	b.CastShadow = false
	return b
end

local function gift(parent: Instance, cf: CFrame, size: Vector3, color: Color3, ribbon: Color3)
	Kit.Deco(parent, "Gift", size, cf * CFrame.new(0, size.Y / 2, 0), color, Enum.Material.SmoothPlastic)
	Kit.Deco(
		parent,
		"GiftRibbon",
		Vector3.new(size.X + 0.05, size.Y + 0.05, size.Z * 0.18),
		cf * CFrame.new(0, size.Y / 2, 0),
		ribbon,
		Enum.Material.Fabric
	)
	Kit.Deco(
		parent,
		"GiftRibbon",
		Vector3.new(size.X * 0.18, size.Y + 0.05, size.Z + 0.05),
		cf * CFrame.new(0, size.Y / 2, 0),
		ribbon,
		Enum.Material.Fabric
	)
	ball(
		parent,
		"GiftBow",
		math.min(size.X, size.Z) * 0.35,
		(cf * CFrame.new(0, size.Y + 0.1, 0)).Position,
		ribbon,
		Enum.Material.Fabric
	)
end

local treeCount = 0
function Christmas.Tree(parent: Instance, ground: Vector3, height: number): Model
	treeCount += 1
	local hd = Christmas.PlaceHD(
		parent,
		"XmasTreeHD",
		CFrame.new(ground) * CFrame.Angles(0, treeCount * 2.4, 0),
		height * 1.05
	)
	if hd then
		hd.Name = "ChristmasTree"
		local glow = Kit.Invisible(hd, "TreeGlow", Vector3.one, CFrame.new(ground + Vector3.new(0, height * 0.5, 0)))
		glow.CanCollide = false
		Kit.Light(glow, height * 0.9, 1.2, Color3.fromRGB(255, 214, 150))
		return hd
	end
	local m = Kit.Model(parent, "ChristmasTree", true)
	local h = height
	local baseR = h * 0.36
	-- 줄기 + 화분
	Kit.Deco(
		m,
		"TreeTrunk",
		Vector3.new(h * 0.07, h * 0.12, h * 0.07),
		CFrame.new(ground + Vector3.new(0, h * 0.06, 0)),
		Color3.fromRGB(110, 70, 40),
		Enum.Material.Wood
	)
	-- 층층 원뿔 4단 (아래가 넓게)
	local tiers = 4
	for k = 0, tiers - 1 do
		local t = k / tiers
		local r = baseR * (1 - t * 0.68)
		local y = h * (0.1 + t * 0.2)
		local ch = h * 0.34
		Kit.Cone(
			m,
			ground + Vector3.new(0, y, 0),
			r,
			ch,
			14,
			if k % 2 == 0 then GREEN else Color3.fromRGB(32, 120, 66),
			Enum.Material.Grass
		)
	end
	-- 나선 전구 + 장식 공
	local turns = 4.5
	local n = math.floor(h * 4.2)
	local colors = { RED, GOLD, Color3.fromRGB(80, 160, 255), WHITE }
	for i = 0, n - 1 do
		local t = i / n
		local a = t * turns * math.pi * 2
		local y = h * (0.14 + t * 0.78)
		local r = baseR * (1 - t * 0.92) * 0.98 + 0.25
		local p = ground + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
		ball(m, "TreeBulb", math.max(0.3, h * 0.022), p, if i % 3 == 0 then GOLD else WHITE, Enum.Material.Neon)
		if i % 4 == 2 then
			local a2 = a + 1.7
			local r2 = r * 0.92
			ball(
				m,
				"Ornament",
				math.max(0.6, h * 0.05),
				ground + Vector3.new(math.cos(a2) * r2, y - h * 0.03, math.sin(a2) * r2),
				colors[(i % #colors) + 1],
				Enum.Material.Glass
			).Reflectance =
				0.25
		end
	end
	-- 꼭대기 별
	local top = ground + Vector3.new(0, h * 1.03, 0)
	ball(m, "TreeStar", h * 0.07, top, GOLD, Enum.Material.Neon)
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		Kit.Rod(
			m,
			"TreeStarRay",
			top,
			top + Vector3.new(math.sin(a), math.cos(a), 0) * h * 0.09,
			h * 0.018,
			GOLD,
			Enum.Material.Neon
		)
	end
	local glow = Kit.Invisible(m, "TreeGlow", Vector3.one, CFrame.new(ground + Vector3.new(0, h * 0.5, 0)))
	glow.CanCollide = false
	Kit.Light(glow, h * 0.9, 1.2, Color3.fromRGB(255, 214, 150))
	-- 선물 더미
	local s = h / 20
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + 0.3
		local d = baseR * 0.9 + s * 1.2
		local cf = CFrame.new(ground + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)) * CFrame.Angles(0, a, 0)
		gift(
			m,
			cf,
			Vector3.new(1.6, 1.3 + (k % 3) * 0.4, 1.6) * s,
			if k % 2 == 0 then RED else Color3.fromRGB(60, 120, 210),
			if k % 2 == 0 then GOLD else WHITE
		)
	end
	return m
end

function Christmas.CandyCane(parent: Instance, ground: Vector3, h: number, facing: Vector3?)
	local m = Kit.Model(parent, "CandyCane", true)
	local seg = 0.7
	local n = math.floor(h / seg)
	for i = 0, n - 1 do
		Kit.Shape(
			Kit.Deco(
				m,
				"CaneStripe",
				Vector3.new(seg, 0.6, 0.6),
				CFrame.new(ground + Vector3.new(0, (i + 0.5) * seg, 0)) * CFrame.Angles(0, 0, math.pi / 2),
				if i % 2 == 0 then RED else WHITE,
				Enum.Material.SmoothPlastic
			),
			Enum.PartType.Cylinder
		)
	end
	-- 갈고리 (반원)
	local dir = facing or Vector3.new(1, 0, 0)
	local topY = ground + Vector3.new(0, n * seg, 0)
	local r = 0.9
	for k = 0, 6 do
		local a = k / 6 * math.pi
		local p = topY + Vector3.new(0, math.sin(a) * r, 0) + dir * (r - math.cos(a) * r)
		ball(m, "CaneHook", 0.64, p, if k % 2 == 0 then RED else WHITE, Enum.Material.SmoothPlastic)
	end
	return m
end

function Christmas.Wreath(parent: Instance, cf: CFrame, r: number)
	local m = Kit.Model(parent, "Wreath", true)
	local n = 22
	for k = 0, n - 1 do
		local a = k / n * math.pi * 2
		local p = (cf * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0)).Position
		ball(m, "WreathLeaf", r * 0.42, p, GREEN, Enum.Material.Grass)
		if k % 3 == 0 then
			ball(
				m,
				"WreathBerry",
				r * 0.14,
				(cf * CFrame.new(math.cos(a) * r, math.sin(a) * r, -r * 0.18)).Position,
				RED,
				Enum.Material.SmoothPlastic
			)
		end
		if k % 2 == 1 then
			ball(
				m,
				"WreathBulb",
				r * 0.1,
				(cf * CFrame.new(math.cos(a) * r * 1.1, math.sin(a) * r * 1.1, -r * 0.16)).Position,
				GOLD,
				Enum.Material.Neon
			)
		end
	end
	-- 아래 리본
	ball(m, "WreathBow", r * 0.45, (cf * CFrame.new(0, -r, -r * 0.2)).Position, RED, Enum.Material.Fabric)
	return m
end

-- 바깥 잔디 바닥 → 눈
local function snowGround(root: Instance)
	for _, folderName in { "Outdoor", "Island", "EntrancePlaza" } do
		for _, f in root:GetDescendants() do
			if f.Name ~= folderName then
				continue
			end
			for _, d in f:GetDescendants() do
				if
					d:IsA("BasePart") and (d.Material == Enum.Material.Grass or d.Material == Enum.Material.LeafyGrass)
				then
					local s = d.Size
					local foot = math.max(s.X, s.Z)
					if s.Y < 3 and foot > 8 then
						d.Material = Enum.Material.Snow
						d.Color = Color3.fromRGB(242, 246, 252)
					end
				end
			end
		end
	end
end

function Christmas.Apply(root: Instance, domeHalfZ: number)
	local folder = Kit.Folder(root, "Christmas")
	-- 정문 광장 큰 트리 2그루 (분수 양옆, 길 바깥)
	for _, x in { -78, 78 } do
		Christmas.Tree(folder, Vector3.new(x, 0.15, domeHalfZ + 120), 34)
		-- v11: 큰 트리 옆 눈사람 가족 (큰 것 + 작은 것, 분수 쪽을 봄) — 모델은 앞이 +Z
		for k, off in { { 0.8, 16, 9 }, { 0.62, 12, 5.5 } } do
			local g = Vector3.new(x - math.sign(x) * off[2], 0.15, domeHalfZ + 120 + (if k == 1 then 10 else 15))
			local face = (Vector3.new(0, 0.15, domeHalfZ + 120) - g).Unit
			Christmas.PlaceHD(folder, "SnowmanHD", CFrame.lookAt(g, g - face), off[3])
		end
	end
	-- 돔 안 정문 들어서자마자 양옆 (가게 앞 길 피해서)
	for _, x in { -34, 34 } do
		Christmas.Tree(folder, Vector3.new(x, 0, domeHalfZ - 34), 16)
	end
	-- 정문 광장 포토존 2곳 (큰 트리 앞, 분수 쪽을 바라봄)
	local PhotoSpots = (require :: any)(script.Parent.PhotoSpots)
	for k, x in { -78, 78 } do
		local ground = Vector3.new(x * 0.62, 0.15, domeHalfZ + 130) -- 가로등(±40, +116/+140) 사이로 카메라가 보이게
		PhotoSpots.Build(folder, Kit.Face(ground, Vector3.new(-x, 0, 0)), if k == 1 then "Sleigh" else "Snowman")
	end
	-- 대기줄 입구마다 지팡이 2개
	local rides = root:FindFirstChild("QueueLanes", true)
	if rides then
		for _, lane in rides:GetChildren() do
			if not lane:IsA("Model") then
				continue
			end
			local posts = {}
			for _, d in lane:GetChildren() do
				if d:IsA("BasePart") and d.Name == "ArchPost" then
					table.insert(posts, d)
				end
			end
			for _, p in posts do
				local look = p.CFrame.LookVector
				local g = p.Position - Vector3.new(0, p.Size.Y / 2, 0) - look * 1.2
				Christmas.CandyCane(folder, g, 5.5, -look)
			end
		end
	end
	-- 가게 정면 리스
	local shops = root:FindFirstChild("Shops", true)
	if shops then
		for _, shop in shops:GetChildren() do
			local special = shop:GetAttribute("Park_Special")
			if type(special) == "string" and special ~= "" and shop:IsA("Model") then
				local cf, size = shop:GetBoundingBox()
				local front = cf * CFrame.new(0, size.Y * 0.1, -size.Z / 2 - 0.4)
				for _, dx in { -size.X * 0.32, size.X * 0.32 } do
					Christmas.Wreath(folder, front * CFrame.new(dx, 0, 0), 2.2)
				end
			end
		end
	end
	snowGround(root)
	return folder
end

return Christmas
