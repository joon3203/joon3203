--!strict
--[[
	Boutique — v13 (2026-12-09) 제대로 된 옷가게 "스쿨룩 부티크" (1F 남쪽 벽, 정문 서쪽).
	예전 "교복 대여점"(벽에 붙은 빈 상자 + 마네킹)과 "머리띠 가게"를 하나로 합침.

	  정면: 유리 쇼윈도 2칸(마네킹) + 가운데 유리문, 줄무늬 차양, 간판
	  안: 나무 바닥 + 러그, 옷걸이 행거(교복 색깔 셔츠·재킷), 가운데 진열대(개어 놓은 옷), 마네킹 단,
	      피팅룸 3칸(커튼) + 전신 거울, 계산대, 머리띠 진열 벽, 펜던트 조명, 화분
	  상호작용: "Wardrobe"(교복 고르기) 프롬프트 = 입구·계산대, "Headband" = 머리띠 벽
	  StaffService·Christmas·WardrobeService가 쓰는 표시 그대로: Model Attribute Park_Special = "Wardrobe",
	  자식 "PromptAnchor", "MannequinSpot"(Park_Mannequin, Park_Index)
]]

local Kit = require(script.Parent.Kit)

local Boutique = {}

local WALL = Color3.fromRGB(250, 240, 236)
local NAVY = Color3.fromRGB(40, 52, 98)
local RED = Color3.fromRGB(196, 40, 56)
local WOOD = Color3.fromRGB(196, 150, 104)
local DARK_WOOD = Color3.fromRGB(110, 76, 52)
local GOLD = Color3.fromRGB(214, 176, 96)
local GLASS = Color3.fromRGB(200, 226, 240)
local SHIRTS = {
	Color3.fromRGB(46, 58, 104),
	Color3.fromRGB(196, 40, 56),
	Color3.fromRGB(240, 232, 214),
	Color3.fromRGB(110, 150, 200),
	Color3.fromRGB(70, 110, 80),
	Color3.fromRGB(220, 170, 190),
	Color3.fromRGB(150, 120, 90),
	Color3.fromRGB(60, 60, 70),
}

local function prompt(parent: Instance, at: Vector3, kind: string, text: string)
	local anchor = Kit.Invisible(parent, "PromptAnchor", Vector3.new(1, 1, 1), CFrame.new(at))
	anchor.CanCollide = false
	local p = Instance.new("ProximityPrompt")
	p.ActionText = text
	p.ObjectText = kind
	p.HoldDuration = 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p:SetAttribute("Park_Prompt", kind)
	p.Parent = anchor
end

local function mannequinSpot(parent: Instance, cf: CFrame, kind: string, index: number)
	local spot = Kit.Invisible(parent, "MannequinSpot", Vector3.new(1, 1, 1), cf)
	spot.CanCollide = false
	spot:SetAttribute("Park_Mannequin", kind)
	spot:SetAttribute("Park_Index", index)
end

-- 옷걸이 행거: 가로 봉 + 옷 여러 벌 (셔츠 = 얇은 판 + 어깨)
local function rack(parent: Instance, base: CFrame, length: number, seed: number)
	local m = Kit.Model(parent, "ClothesRack", true)
	for _, sx in { -1, 1 } do
		Kit.Part(
			m,
			"RackPost",
			Vector3.new(0.3, 6, 0.3),
			base * CFrame.new(sx * length / 2, 3, 0),
			GOLD,
			Enum.Material.Metal
		)
		Kit.Part(
			m,
			"RackFoot",
			Vector3.new(0.4, 0.3, 2.4),
			base * CFrame.new(sx * length / 2, 0.15, 0),
			GOLD,
			Enum.Material.Metal
		)
	end
	Kit.Part(m, "RackBar", Vector3.new(length, 0.2, 0.2), base * CFrame.new(0, 5.8, 0), GOLD, Enum.Material.Metal)
	local n = math.floor(length / 0.9)
	for i = 0, n - 1 do
		local x = -length / 2 + 0.6 + i * (length - 1.2) / math.max(n - 1, 1)
		local c = SHIRTS[((i + seed) % #SHIRTS) + 1]
		Kit.Deco(m, "Shirt", Vector3.new(0.25, 3.2, 2), base * CFrame.new(x, 4, 0), c, Enum.Material.Fabric)
		Kit.Deco(
			m,
			"Hanger",
			Vector3.new(0.12, 0.12, 1.6),
			base * CFrame.new(x, 5.65, 0),
			DARK_WOOD,
			Enum.Material.Wood
		)
	end
	return m
end

-- 개어 놓은 옷 진열대
local function foldTable(parent: Instance, base: CFrame, seed: number)
	local m = Kit.Model(parent, "FoldTable", true)
	Kit.Part(m, "Top", Vector3.new(8, 0.4, 4), base * CFrame.new(0, 3, 0), WOOD, Enum.Material.Wood)
	Kit.Part(m, "Base", Vector3.new(7, 2.8, 3), base * CFrame.new(0, 1.4, 0), DARK_WOOD, Enum.Material.Wood)
	for i = 0, 3 do
		for k = 0, 1 do
			local c = SHIRTS[((i * 2 + k + seed) % #SHIRTS) + 1]
			local h = 0.5 + ((i + k + seed) % 3) * 0.3
			Kit.Deco(
				m,
				"Folded",
				Vector3.new(1.5, h, 1.3),
				base * CFrame.new(-2.7 + i * 1.8, 3.2 + h / 2, -0.8 + k * 1.6),
				c,
				Enum.Material.Fabric
			)
		end
	end
	return m
end

-- doorX: 출입문 가운데 x (돔 기둥이 정면을 가리지 않게 옆으로 뺄 수 있음, 기본 = 가게 가운데)
function Boutique.Build(
	parent: Instance,
	x1: number,
	x2: number,
	zFront: number,
	zBack: number,
	y: number,
	doorX: number?
): Model
	local m = Kit.Model(parent, "Shop_SchoolLookBoutique")
	m:SetAttribute("Park_Special", "Wardrobe")
	local W = x2 - x1
	local cx = (x1 + x2) / 2
	local H = 18
	local doorHalf = 5
	-- 바닥 (돔 바닥 위 0.2) + 러그
	Kit.Box(m, "ShopFloor", x1, x2, y, y + 0.2, zFront, zBack, WOOD, Enum.Material.WoodPlanks)
	Kit.Box(m, "Rug", cx - 12, cx + 12, y + 0.2, y + 0.35, zFront + 6, zFront + 18, NAVY, Enum.Material.Fabric)
	Kit.Box(
		m,
		"RugBorder",
		cx - 12.6,
		cx + 12.6,
		y + 0.2,
		y + 0.3,
		zFront + 5.4,
		zFront + 18.6,
		GOLD,
		Enum.Material.Fabric
	)
	-- 벽: 옆·뒤 + 정면 위 띠
	Kit.Box(m, "WallW", x1 - 1, x1, y, y + H, zFront, zBack, WALL, Enum.Material.Plaster)
	Kit.Box(m, "WallE", x2, x2 + 1, y, y + H, zFront, zBack, WALL, Enum.Material.Plaster)
	Kit.Box(m, "WallBack", x1 - 1, x2 + 1, y, y + H, zBack, zBack + 1, WALL, Enum.Material.Plaster)
	Kit.Box(m, "Wainscot", x1, x1 + 0.3, y, y + 4, zFront + 1, zBack, NAVY, Enum.Material.Wood)
	Kit.Box(m, "Wainscot", x2 - 0.3, x2, y, y + 4, zFront + 1, zBack, NAVY, Enum.Material.Wood)
	Kit.Box(m, "FrontHead", x1 - 1, x2 + 1, y + 11, y + H, zFront - 1, zFront, NAVY, Enum.Material.SmoothPlastic)
	Kit.Box(m, "Roof", x1 - 1.5, x2 + 1.5, y + H, y + H + 1, zFront - 1.5, zBack + 1, NAVY, Enum.Material.Slate)
	Kit.Box(
		m,
		"Ceiling",
		x1,
		x2,
		y + H - 0.4,
		y + H,
		zFront,
		zBack,
		Color3.fromRGB(255, 250, 244),
		Enum.Material.SmoothPlastic
	)
	Kit.Box(
		m,
		"Cornice",
		x1 - 1.6,
		x2 + 1.6,
		y + H + 1,
		y + H + 1.8,
		zFront - 1.8,
		zFront - 0.6,
		GOLD,
		Enum.Material.Metal
	)
	-- 정면 유리: 쇼윈도 2칸 + 문, 문틀 금색
	local dx = doorX or cx
	local wl, wr = dx - doorHalf, dx + doorHalf
	for _, seg in { { x1, wl }, { wr, x2 } } do
		Kit.Box(m, "Base", seg[1], seg[2], y, y + 1.6, zFront - 0.6, zFront, NAVY, Enum.Material.Marble)
		local g = Kit.Box(
			m,
			"ShopWindow",
			seg[1],
			seg[2],
			y + 1.6,
			y + 11,
			zFront - 0.4,
			zFront - 0.2,
			GLASS,
			Enum.Material.Glass
		)
		g.Transparency = 0.6
		g.CastShadow = false
	end
	for _, x in { x1, wl, wr, x2 } do
		Kit.Box(m, "Mullion", x - 0.4, x + 0.4, y, y + 11, zFront - 0.8, zFront, GOLD, Enum.Material.Metal)
	end
	Kit.Box(m, "DoorHead", wl, wr, y + 9.6, y + 11, zFront - 0.8, zFront, GOLD, Enum.Material.Metal)
	-- 줄무늬 차양 (쇼윈도 위)
	local stripes = math.floor(W / 3)
	for i = 0, stripes - 1 do
		local sx = x1 + (i + 0.5) * W / stripes
		Kit.Part(
			m,
			"Awning",
			Vector3.new(W / stripes, 0.3, 4),
			CFrame.new(sx, y + 11.6, zFront - 2.2) * CFrame.Angles(math.rad(-18), 0, 0),
			if i % 2 == 0 then RED else Kit.C.White,
			Enum.Material.Fabric
		)
	end
	-- 간판
	local sign = Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(cx, y + 14.5, zFront - 1.3), Vector3.new(0, 0, -1)),
		math.min(W - 8, 40),
		3.6,
		NAVY,
		"👔 스쿨룩 부티크  SCHOOL LOOK BOUTIQUE",
		{ TextColor = Color3.fromRGB(255, 236, 190), Light = true }
	)
	sign.Name = "BoutiqueSign"
	-- 쇼윈도 마네킹 (밖을 봄): 왼쪽 2, 오른쪽 2
	local idx = 0
	local windowSpots: { number } = {}
	for _, seg in { { x1, wl }, { wr, x2 } } do
		local n = math.max(1, math.floor((seg[2] - seg[1]) / 12))
		for k = 1, n do
			table.insert(windowSpots, seg[1] + (seg[2] - seg[1]) * (k - 0.5) / n)
		end
	end
	for _, x in windowSpots do
		idx += 1
		Kit.Box(
			m,
			"WindowStage",
			x - 2.5,
			x + 2.5,
			y + 0.2,
			y + 1.4,
			zFront + 1,
			zFront + 6,
			Kit.C.White,
			Enum.Material.Marble
		)
		mannequinSpot(m, CFrame.new(x, y + 1.4 + 3, zFront + 3.5), "Wardrobe", idx)
	end
	-- 옷걸이 행거 (양옆 벽)
	local seed = 0
	for z = zFront + 9, zBack - 6, 7 do
		seed += 3
		rack(m, Kit.Face(Vector3.new(x1 + 3, y + 0.2, z), Vector3.new(1, 0, 0)), 6, seed)
		rack(m, Kit.Face(Vector3.new(x2 - 3, y + 0.2, z), Vector3.new(-1, 0, 0)), 6, seed + 1)
	end
	-- 가운데 진열대 2개 + 마네킹 단 (안쪽을 봄)
	foldTable(m, Kit.Face(Vector3.new(cx - 16, y + 0.2, zFront + 12), Vector3.new(0, 0, -1)), 1)
	foldTable(
		m,
		Kit.Face(Vector3.new(if doorX then cx + 3 else cx + 16, y + 0.2, zFront + 12), Vector3.new(0, 0, -1)),
		5
	)
	Kit.Shape(
		Kit.Part(
			m,
			"MannequinStage",
			Vector3.new(1, 10, 10),
			CFrame.new(cx, y + 0.7, zFront + 20) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.White,
			Enum.Material.Marble
		),
		Enum.PartType.Cylinder
	)
	for k, ox in { -2.6, 0, 2.6 } do
		idx += 1
		mannequinSpot(m, CFrame.new(cx + ox, y + 1.2 + 3, zFront + 20 + (if k == 2 then 1.5 else 0)), "Wardrobe", idx)
	end
	-- 피팅룸 3칸 (왼쪽 뒤) + 커튼 + 전신 거울
	local fx0 = x1 + 1
	for i = 0, 2 do
		local bx = fx0 + i * 6
		Kit.Box(m, "FittingWall", bx, bx + 0.4, y + 0.2, y + 10, zBack - 8, zBack, WALL, Enum.Material.Plaster)
		local cur =
			Kit.Box(m, "Curtain", bx + 0.4, bx + 6, y + 1, y + 9.4, zBack - 8.2, zBack - 7.8, RED, Enum.Material.Fabric)
		cur.CanCollide = false
		Kit.Box(
			m,
			"CurtainRod",
			bx + 0.4,
			bx + 6,
			y + 9.4,
			y + 9.7,
			zBack - 8.2,
			zBack - 7.8,
			GOLD,
			Enum.Material.Metal
		)
		local mir = Kit.Box(
			m,
			"Mirror",
			bx + 1.5,
			bx + 4.9,
			y + 1,
			y + 8,
			zBack - 0.3,
			zBack,
			Color3.fromRGB(220, 230, 236),
			Enum.Material.Glass
		)
		mir.Reflectance = 0.6
	end
	Kit.Box(m, "FittingWall", fx0 + 18, fx0 + 18.4, y + 0.2, y + 10, zBack - 8, zBack, WALL, Enum.Material.Plaster)
	local sign2 = Kit.Deco(m, "FittingSign", Vector3.new(8, 1.4, 0.2), CFrame.new(fx0 + 9, y + 11, zBack - 8.2), NAVY)
	Kit.Text(sign2, "FITTING ROOM", { Face = Enum.NormalId.Front, TextColor = Kit.C.White })
	-- 큰 전신 거울 2개 (피팅룸 옆, 금색 테두리)
	for _, x in { fx0 + 21, fx0 + 26 } do
		local base = CFrame.new(x, y + 0.2, zBack - 0.6)
		Kit.Part(m, "MirrorFrame", Vector3.new(3.6, 9, 0.3), base * CFrame.new(0, 4.6, 0.1), GOLD, Enum.Material.Metal)
		local mir = Kit.Part(
			m,
			"BigMirror",
			Vector3.new(3, 8.4, 0.2),
			base * CFrame.new(0, 4.6, -0.1),
			Color3.fromRGB(226, 236, 242),
			Enum.Material.Glass
		)
		mir.Reflectance = 0.7
	end
	-- 머리띠 진열 벽 (뒤 가운데~오른쪽) + 머리띠 마네킹 2
	local hx1, hx2 = cx + 2, x2 - 16
	local board = Kit.Box(
		m,
		"HeadbandWall",
		hx1,
		hx2,
		y + 3,
		y + 12,
		zBack - 0.6,
		zBack,
		Color3.fromRGB(255, 220, 232),
		Enum.Material.SmoothPlastic
	)
	board.Name = "HeadbandWall"
	local colors = {
		Color3.fromRGB(255, 120, 170),
		Color3.fromRGB(120, 180, 255),
		Color3.fromRGB(255, 220, 90),
		Color3.fromRGB(170, 120, 230),
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(120, 210, 150),
	}
	local k = 0
	for hy = y + 4.5, y + 10.5, 2.2 do
		for hxx = hx1 + 1.6, hx2 - 1.2, 2.4 do
			k += 1
			local band = Kit.Deco(
				m,
				"HeadbandShow",
				Vector3.new(0.3, 1.6, 1.6),
				CFrame.new(hxx, hy, zBack - 0.8) * CFrame.Angles(0, math.rad(90), 0),
				colors[(k % #colors) + 1],
				Enum.Material.SmoothPlastic
			)
			Kit.Shape(band, Enum.PartType.Cylinder)
			local ear = Kit.Deco(
				m,
				"Ear",
				Vector3.new(0.5, 0.5, 0.3),
				CFrame.new(hxx - 0.5, hy + 0.9, zBack - 0.9),
				colors[((k + 2) % #colors) + 1]
			)
			Kit.Shape(ear, Enum.PartType.Ball)
		end
	end
	local hbSign = Kit.Deco(
		m,
		"HeadbandSign",
		Vector3.new(hx2 - hx1, 1.4, 0.2),
		CFrame.new((hx1 + hx2) / 2, y + 13, zBack - 0.7),
		RED
	)
	Kit.Text(hbSign, "🎀 머리띠 HEADBANDS", { Face = Enum.NormalId.Front, TextColor = Kit.C.White })
	mannequinSpot(m, CFrame.new(hx1 + 3, y + 0.2 + 3, zBack - 4), "Headband", 1)
	mannequinSpot(m, CFrame.new(hx2 - 3, y + 0.2 + 3, zBack - 4), "Headband", 2)
	-- 계산대 (오른쪽 뒤)
	Kit.Box(m, "Counter", x2 - 14, x2 - 2, y + 0.2, y + 3.6, zBack - 9, zBack - 6, Kit.C.White, Enum.Material.Marble)
	Kit.Box(m, "CounterTop", x2 - 14.3, x2 - 1.7, y + 3.6, y + 3.9, zBack - 9.3, zBack - 5.7, GOLD, Enum.Material.Metal)
	Kit.Box(
		m,
		"Register",
		x2 - 6,
		x2 - 4,
		y + 3.9,
		y + 5.1,
		zBack - 8,
		zBack - 6.6,
		Color3.fromRGB(40, 40, 46),
		Enum.Material.SmoothPlastic
	)
	Kit.Box(m, "BagStack", x2 - 12, x2 - 9.6, y + 3.9, y + 5.6, zBack - 8, zBack - 6.6, RED, Enum.Material.Fabric)
	-- 펜던트 조명
	for x = x1 + 8, x2 - 8, 12 do
		for _, z in { zFront + 10, zBack - 12 } do
			local lamp = Kit.Deco(
				m,
				"Pendant",
				Vector3.new(1.6, 1, 1.6),
				CFrame.new(x, y + H - 3, z),
				Color3.fromRGB(255, 240, 210),
				Enum.Material.Neon
			)
			Kit.Shape(lamp, Enum.PartType.Ball)
			Kit.Rod(
				m,
				"PendantCord",
				Vector3.new(x, y + H - 2.5, z),
				Vector3.new(x, y + H - 0.4, z),
				0.06,
				Color3.fromRGB(30, 30, 30)
			)
			local l = Instance.new("PointLight")
			l.Range = 16
			l.Brightness = 0.8
			l.Color = Color3.fromRGB(255, 232, 200)
			l.Parent = lamp
		end
	end
	-- 화분 (입구 양옆 안쪽)
	Kit.Pot(m, Vector3.new(wl - 1.6, y + 0.2, zFront + 7.5))
	Kit.Pot(m, Vector3.new(wr + 1.6, y + 0.2, zFront + 7.5))
	-- 프롬프트: 입구 앞(바깥) · 계산대 앞 = 교복 고르기, 머리띠 벽 앞 = 머리띠
	prompt(m, Vector3.new(dx, y + 3, zFront - 3), "Wardrobe", "교복 고르기")
	prompt(m, Vector3.new(x2 - 8, y + 3, zBack - 12), "Wardrobe", "교복 고르기")
	prompt(m, Vector3.new((hx1 + hx2) / 2, y + 3, zBack - 4), "Headband", "머리띠 고르기")
	return m
end

return Boutique
