--!strict
--[[
	HallDecor — 1층 대형 홀의 빈 바닥을 채우는 장식 섬들 (v8, 2026-12-04).

	자리는 Studio에서 실제로 비어 있는 곳을 재서 골랐다:
	  - 24×24 스터드 상자 안(바닥 위 0.5~13)에 아무 파트도 없는 곳
	  - 놀이기구 대기줄 28 / 출구 18 / 프롬프트·포토존 16 스터드 안은 제외
	  - 가운데 큰 통로(|x|<16, |z|<14)와 퍼레이드 길(사각 루프 ±16) 제외, 섬끼리 42 이상 떨어뜨림
	종류 5가지를 번갈아 둔다: 꽃 정원 / 풍선 카트 / 곰 토피어리+하트 포토 프레임 / 선물상자 더미 / 꽃 아치.
	전부 장식이라 사람은 둘레로 걸어 다닌다 (둘레 받침만 충돌).
]]

local Kit = require(script.Parent.Kit)
local Config = require(game:GetService("ReplicatedStorage").Game.Config)
local Underland = require(script.Parent.Underland)
local Christmas = require(script.Parent.Christmas)
local PhotoSpots = require(script.Parent.PhotoSpots)

local HallDecor = {}

-- {x, z, 크기} — 1층 바닥(y=0). 36×36이 통째로 빈 곳은 1.4배로 키운다
local SPOTS: { { number } } = {
	{ 156, -20, 1.4 },
	{ -152, -44, 1.4 },
	-- v10: (-208,104)·(-164,100) 자리는 회전목마가 옮겨 와서 뺌, 예전 해적선 부두 자리에 하나 추가
	{ -172, 40, 1.4 },
	{ 200, 100, 1.4 },
	{ -56, -84, 1.4 },
	{ -180, -84, 1.4 },
	{ -48, 116, 1.4 },
	{ 40, 116, 1.4 },
	{ 56, -92, 1.4 },
	{ 216, 36, 1.4 },
	{ -216, 40, 1.4 },
	{ 108, 40, 1.4 },
	{ 72, 80, 1.4 },
	{ -108, 44, 1.4 },
	{ 140, 72, 1.4 },
	{ 156, -116, 1.4 },
	{ 88, -132, 1.4 },
	{ 164, 124, 1.4 },
	{ -84, -132, 1.4 },
	{ -152, -128, 1.4 },
	{ 80, 132, 1.4 },
	{ -24, 80, 1 },
	{ 216, -100, 1 },
	{ -40, -128, 1 },
	{ 40, -136, 1 },
	{ 192, -60, 1 },
}

-- 지하 1층(언더랜드, 바닥 y=-24) 빈 자리 — 같은 방법으로 잼 (에스컬레이터 양끝 30·엘리베이터 22 추가로 피함)
local SPOTS_B1: { { number } } = {
	{ 200, -32, 1.4 },
	{ 184, 32, 1.4 },
	{ -96, 152, 1.4 },
	{ -100, 32, 1.4 },
	{ 136, 32, 1.4 },
	{ -220, 36, 1.4 },
	{ -32, 152, 1.4 },
	{ -168, 152, 1.4 },
	{ 156, -12, 1.4 },
	{ 116, 152, 1.4 },
	{ -176, -12, 1.4 },
	{ 100, -12, 1.4 },
	{ -128, -12, 1.4 },
	{ 20, 152, 1.4 },
	{ 244, 60, 1.4 },
	{ 68, 148, 1.4 },
	{ -184, 68, 1.4 },
	{ -216, 148, 1.4 },
	{ 240, 148, 1.4 },
	{ 184, 148, 1.4 },
	{ -208, -48, 1.4 },
	{ 160, -60, 1.4 },
	{ 112, -60, 1.4 },
	{ -160, -56, 1.4 },
	{ -100, -60, 1.4 },
	{ -132, 120, 1.4 },
	{ -64, 116, 1.4 },
	{ 148, 116, 1.4 },
	{ -244, 84, 1.4 },
	{ 192, 80, 1.4 },
	{ 64, 80, 1.4 },
	{ -48, 72, 1.4 },
	{ 76, -136, 1.4 },
	{ 28, -136, 1.4 },
	{ 168, -136, 1.4 },
	{ -124, -136, 1.4 },
	{ -172, -136, 1.4 },
	{ -32, -136, 1.4 },
	{ -240, -132, 1.4 },
	{ 244, -136, 1.4 },
	{ -80, -120, 1.4 },
	{ 116, -160, 1.4 },
	{ -244, -80, 1.4 },
	{ 228, -84, 1.4 },
	{ 120, -112, 1.4 },
	{ -196, -96, 1.4 },
}

local PINK = Color3.fromRGB(255, 150, 190)
local rng = Random.new(8080)

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function ball(parent: Instance, name: string, d: number, pos: Vector3, color: Color3, material: Enum.Material?)
	return Kit.Shape(Kit.Deco(parent, name, Vector3.new(d, d, d), CFrame.new(pos), color, material), Enum.PartType.Ball)
end

-- 대리석 테두리 둥근 화단 (위가 흙/잔디). 윗면 높이를 돌려준다
local function roundBed(parent: Instance, base: CFrame, radius: number): number
	local p = base.Position
	Kit.Part(
		parent,
		"BedRim",
		Vector3.new(1.6, radius * 2, radius * 2),
		CFrame.new(p + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.White,
		Enum.Material.Marble,
		{ Shape = Enum.PartType.Cylinder }
	)
	Kit.Deco(
		parent,
		"BedGold",
		Vector3.new(0.2, radius * 2 + 0.2, radius * 2 + 0.2),
		CFrame.new(p + Vector3.new(0, 1.55, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.Gold,
		Enum.Material.Metal
	)
	local soil = Kit.Deco(
		parent,
		"BedSoil",
		Vector3.new(0.3, radius * 2 - 1, radius * 2 - 1),
		CFrame.new(p + Vector3.new(0, 1.62, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.Grass,
		Enum.Material.Grass
	)
	Kit.Shape(soil, Enum.PartType.Cylinder)
	return 1.75
end

-- 동그랗게 꽃 두르기
local function flowerRing(parent: Instance, center: Vector3, radius: number, count: number, size: number)
	for i = 1, count do
		local a = (i / count) * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * radius, size * 0.4, math.sin(a) * radius)
		ball(parent, "Leaf", size * 1.25, p - Vector3.new(0, size * 0.25, 0), Kit.C.Leaf, Enum.Material.Grass)
		ball(parent, "Flower", size, p + Vector3.new(0, size * 0.35, 0), pick(Kit.C.Bright))
	end
end

-- 1) 꽃 정원: 벚꽃나무 + 꽃 두 겹 + 가로등
local function flowerGarden(parent: Instance, base: CFrame)
	local m = Kit.Model(parent, "FlowerGarden", true)
	local top = roundBed(m, base, 7)
	local g = base.Position + Vector3.new(0, top, 0)
	Kit.Tree(m, g, 0.62, "Blossom")
	flowerRing(m, g, 5.3, 18, 0.9)
	flowerRing(m, g, 3.4, 11, 0.8)
	Kit.LampPost(m, (base * CFrame.new(8.6, 0, 0)).Position, 10)
end

-- 2) 풍선 카트 (줄무늬 차양 + 풍선 다발)
local function balloonCart(parent: Instance, base: CFrame)
	local m = Kit.Model(parent, "BalloonCart", true)
	local counter = Kit.Invisible(m, "SnackCounter", Vector3.one, base * CFrame.new(0, 3.8, -1.6))
	counter:SetAttribute("Park_Snack", "Balloon")
	local body = Kit.C.Pastel[rng:NextInteger(1, 5)]
	Kit.Part(m, "Cart", Vector3.new(6, 2.6, 3.4), base * CFrame.new(0, 2.1, 0), body, Enum.Material.SmoothPlastic)
	Kit.Deco(m, "CartTrim", Vector3.new(6.2, 0.3, 3.6), base * CFrame.new(0, 3.45, 0), Kit.C.Gold, Enum.Material.Metal)
	for _, x in { -2.2, 2.2 } do
		for _, z in { -1.8, 1.8 } do
			Kit.Shape(
				Kit.Deco(
					m,
					"Wheel",
					Vector3.new(0.5, 1.6, 1.6),
					base * CFrame.new(x, 0.8, z) * CFrame.Angles(0, math.rad(90), 0),
					Kit.C.MetalDark,
					Enum.Material.Metal
				),
				Enum.PartType.Cylinder
			)
		end
	end
	-- 차양 기둥 + 줄무늬 지붕
	for _, x in { -2.8, 2.8 } do
		for _, z in { -1.5, 1.5 } do
			Kit.Deco(
				m,
				"Post",
				Vector3.new(0.2, 3.6, 0.2),
				base * CFrame.new(x, 5.2, z),
				Kit.C.White,
				Enum.Material.Metal
			)
		end
	end
	for i = 0, 5 do
		local col = if i % 2 == 0 then Color3.fromRGB(255, 120, 160) else Kit.C.White
		Kit.Deco(
			m,
			"Awning",
			Vector3.new(1.1, 0.25, 4),
			base * CFrame.new(-2.75 + i * 1.1, 7.15, 0),
			col,
			Enum.Material.Fabric
		)
	end
	-- 풍선 다발 (끈 + 풍선)
	local anchor = (base * CFrame.new(2.4, 7.3, 0)).Position
	for _ = 1, 11 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(0.4, 2.4)
		local p = anchor + Vector3.new(math.cos(a) * r, rng:NextNumber(3.5, 6.5), math.sin(a) * r)
		Kit.Rod(m, "String", anchor, p - Vector3.new(0, 0.8, 0), 0.03, Kit.C.White, Enum.Material.SmoothPlastic)
		local bl =
			Kit.Deco(m, "Balloon", Vector3.new(1.5, 1.8, 1.5), CFrame.new(p), pick(Kit.C.Bright), Enum.Material.Glass)
		Kit.Shape(bl, Enum.PartType.Ball)
		bl.Transparency = 0.08
		bl.Reflectance = 0.15
	end
	-- 양옆 화분
	Kit.Pot(m, (base * CFrame.new(-5.2, 0, 1.6)).Position, Kit.C.Pastel[1])
	Kit.Pot(m, (base * CFrame.new(5.2, 0, -1.6)).Position, Kit.C.Pastel[2])
end

-- 3) 곰 토피어리 + 하트 포토 프레임
local function heartFrame(parent: Instance, base: CFrame)
	local center = base * CFrame.new(0, 6.8, 0)
	-- 하트 곡선: x = 16 sin^3 t, y = 13 cos t - 5 cos 2t - 2 cos 3t - cos 4t
	local n = 30
	for i = 0, n - 1 do
		local t = i / n * math.pi * 2
		local x = 16 * math.sin(t) ^ 3
		local y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
		local p = (center * CFrame.new(x * 0.25, y * 0.25, 0)).Position
		local bulb = ball(parent, "HeartBulb", 0.6, p, PINK, Enum.Material.Neon)
		if i % 6 == 0 then
			Kit.Light(bulb, 10, 0.5, PINK)
		end
		ball(parent, "HeartRose", 0.85, p + (center.LookVector * -0.25), Color3.fromRGB(255, 196, 214))
	end
	-- 받침 기둥 2개
	for _, x in { -3.2, 3.2 } do
		Kit.Pillar(
			parent,
			"FramePost",
			0.18,
			4.6,
			(base * CFrame.new(x, 0, 0)).Position,
			Kit.C.Gold,
			Enum.Material.Metal,
			true
		)
	end
end

local function bearTopiary(parent: Instance, base: CFrame)
	local m = Kit.Model(parent, "BearTopiary", true)
	local top = roundBed(m, base * CFrame.new(-4.5, 0, 0), 4.2)
	local g = (base * CFrame.new(-4.5, top, 0)).Position
	local leaf = Kit.C.LeafDark
	ball(m, "Body", 5, g + Vector3.new(0, 2.5, 0), leaf, Enum.Material.Grass)
	ball(m, "Head", 3.6, g + Vector3.new(0, 6.2, 0), leaf, Enum.Material.Grass)
	for _, s in { -1, 1 } do
		ball(
			m,
			"Ear",
			1.4,
			(CFrame.new(g + Vector3.new(0, 7.7, 0)) * base.Rotation * CFrame.new(s * 1.4, 0, 0)).Position,
			leaf,
			Enum.Material.Grass
		)
		ball(
			m,
			"Paw",
			1.5,
			(CFrame.new(g + Vector3.new(0, 3.2, 0)) * base.Rotation * CFrame.new(s * 2.1, 0, -1)).Position,
			leaf,
			Enum.Material.Grass
		)
	end
	-- 분홍 리본
	Kit.Deco(
		m,
		"Bow",
		Vector3.new(1.6, 0.8, 0.5),
		CFrame.new(g + Vector3.new(0, 4.6, 0)) * base.Rotation * CFrame.new(0, 0, -2.1),
		PINK,
		Enum.Material.Fabric
	)
	flowerRing(m, g, 3.3, 10, 0.75)
	heartFrame(m, base * CFrame.new(4.5, 0, 0))
end

-- 4) 커다란 선물상자 더미 + 막대사탕
local function giftBox(parent: Instance, cf: CFrame, size: Vector3, color: Color3, ribbon: Color3)
	Kit.Part(parent, "Gift", size, cf, color, Enum.Material.SmoothPlastic)
	-- v13: 리본 윗면을 상자·서로와 0.1씩 떨어뜨림 (0.03 차이라 깜빡였음)
	Kit.Deco(parent, "Ribbon", Vector3.new(size.X + 0.06, size.Y + 0.2, 0.5), cf, ribbon, Enum.Material.Fabric)
	Kit.Deco(parent, "Ribbon", Vector3.new(0.5, size.Y + 0.4, size.Z + 0.06), cf, ribbon, Enum.Material.Fabric)
	local top = cf * CFrame.new(0, size.Y / 2 + 0.4, 0)
	for _, s in { -1, 1 } do
		Kit.Deco(
			parent,
			"Bow",
			Vector3.new(1.3, 0.8, 0.6),
			top * CFrame.new(s * 0.6, 0, 0) * CFrame.Angles(0, 0, math.rad(s * 25)),
			ribbon,
			Enum.Material.Fabric
		)
	end
end

local function lollipop(parent: Instance, ground: Vector3, height: number, colors: { Color3 })
	Kit.Pillar(parent, "Stick", 0.2, height, ground, Kit.C.White, Enum.Material.SmoothPlastic, true)
	local head = CFrame.new(ground + Vector3.new(0, height + 1.4, 0))
	for k = 0, 4 do
		local d = 3.2 - k * 0.6
		Kit.Deco(
			parent,
			"Swirl",
			Vector3.new(0.4 + k * 0.02, d, d),
			head * CFrame.Angles(0, math.rad(90), 0),
			colors[(k % #colors) + 1],
			Enum.Material.SmoothPlastic
		)
	end
end

local function giftStack(parent: Instance, base: CFrame)
	local m = Kit.Model(parent, "GiftStack", true)
	local pastel = Kit.C.Pastel
	giftBox(
		m,
		base * CFrame.new(-1.5, 2.25, 0) * CFrame.Angles(0, math.rad(12), 0),
		Vector3.new(5, 4.5, 5),
		pastel[1],
		Kit.C.Gold
	)
	giftBox(
		m,
		base * CFrame.new(3, 1.6, 1) * CFrame.Angles(0, math.rad(-20), 0),
		Vector3.new(3.4, 3.2, 3.4),
		pastel[2],
		PINK
	)
	giftBox(
		m,
		base * CFrame.new(-1.2, 5.9, 0.2) * CFrame.Angles(0, math.rad(-8), 0),
		Vector3.new(3, 2.8, 3),
		pastel[5],
		Kit.C.White
	)
	giftBox(
		m,
		base * CFrame.new(1.4, 1.1, -3.4) * CFrame.Angles(0, math.rad(30), 0),
		Vector3.new(2.2, 2.2, 2.2),
		pastel[4],
		Color3.fromRGB(110, 170, 230)
	)
	lollipop(m, (base * CFrame.new(-5.6, 0, -2)).Position, 6.5, { PINK, Kit.C.White })
	lollipop(m, (base * CFrame.new(6, 0, -1.5)).Position, 5.2, { Color3.fromRGB(120, 200, 255), Kit.C.White })
	for i = 1, 3 do
		Kit.Pot(m, (base * CFrame.new(-4 + i * 2.6, 0, 4.2)).Position, pastel[i + 2])
	end
end

-- 5) 꽃 아치 (사이로 지나갈 수 있음)
local function flowerArch(parent: Instance, base: CFrame)
	local m = Kit.Model(parent, "FlowerArch", true)
	local r = 6.5
	for _, s in { -1, 1 } do
		local foot = base * CFrame.new(s * r, 0, 0)
		Kit.Part(
			m,
			"ArchPlanter",
			Vector3.new(2.6, 1.8, 2.6),
			foot * CFrame.new(0, 0.9, 0),
			Kit.C.White,
			Enum.Material.Marble
		)
		Kit.Deco(
			m,
			"ArchSoil",
			Vector3.new(2.3, 0.2, 2.3),
			foot * CFrame.new(0, 1.85, 0),
			Kit.C.Grass,
			Enum.Material.Grass
		)
		Kit.Pillar(
			m,
			"ArchLeg",
			0.15,
			4.5,
			(foot * CFrame.new(0, 1.8, 0)).Position,
			Kit.C.Metal,
			Enum.Material.Metal,
			false
		)
	end
	local n = 22
	for i = 0, n do
		local a = i / n * math.pi
		local p = (base * CFrame.new(math.cos(a) * r, 6.3 + math.sin(a) * r * 0.85, 0)).Position
		ball(m, "ArchLeaf", 1.9, p, Kit.C.Leaf, Enum.Material.Grass)
		ball(
			m,
			"ArchFlower",
			1.1,
			p + base.LookVector * -0.7 + Vector3.new(0, 0.3, 0),
			pick({ PINK, Kit.C.White, Color3.fromRGB(255, 220, 120), Color3.fromRGB(214, 170, 255) })
		)
		ball(
			m,
			"ArchFlower",
			1.1,
			p + base.LookVector * 0.7 + Vector3.new(0, 0.3, 0),
			pick({ PINK, Kit.C.White, Color3.fromRGB(255, 220, 120), Color3.fromRGB(214, 170, 255) })
		)
	end
	-- 아치 양옆 작은 꽃밭
	for _, s in { -1, 1 } do
		local g = (base * CFrame.new(s * (r + 3.4), 0, 0)).Position
		flowerRing(m, g, 1.4, 7, 0.8)
		ball(m, "Shrub", 2.4, g + Vector3.new(0, 1.2, 0), Kit.C.LeafDark, Enum.Material.Grass)
	end
end

-- 6) 빛나는 버섯 숲 (지하 언더랜드 테마)
local MUSHROOM = {
	Color3.fromRGB(255, 120, 150),
	Color3.fromRGB(255, 170, 90),
	Color3.fromRGB(170, 140, 255),
	Color3.fromRGB(110, 200, 255),
}
local function mushroom(parent: Instance, ground: Vector3, h: number, color: Color3)
	Kit.Pillar(parent, "Stem", h * 0.13, h, ground, Color3.fromRGB(250, 240, 222), Enum.Material.SmoothPlastic, true)
	local capR = h * 0.55
	-- 납작한 반구 갓: Ball 파트는 강제로 구가 되므로 블록 + 구 메시로 타원체를 만든다
	local cap = Kit.Deco(
		parent,
		"Cap",
		Vector3.new(capR * 2, capR * 1.1, capR * 2),
		CFrame.new(ground + Vector3.new(0, h, 0)),
		color,
		Enum.Material.SmoothPlastic
	)
	cap.CastShadow = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = cap
	-- 갓 아래 빛 (밑면 원판이 은은하게 빛남)
	local glow = Kit.Deco(
		parent,
		"CapGlow",
		Vector3.new(0.2, capR * 1.7, capR * 1.7),
		CFrame.new(ground + Vector3.new(0, h - 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(255, 240, 200),
		Enum.Material.Neon
	)
	Kit.Shape(glow, Enum.PartType.Cylinder)
	Kit.Light(glow, h * 2.2, 0.7, color:Lerp(Color3.new(1, 1, 1), 0.5))
	-- 흰 점무늬 (갓 윗면 위에 살짝 박히게)
	for k = 1, 6 do
		local a = k / 6 * math.pi * 2 + rng:NextNumber(0, 0.5)
		local rr = capR * rng:NextNumber(0.35, 0.6)
		local y = capR * 0.55 * math.sqrt(math.max(0, 1 - (rr / capR) ^ 2))
		ball(
			parent,
			"Dot",
			capR * 0.26,
			ground + Vector3.new(math.cos(a) * rr, h + y - capR * 0.04, math.sin(a) * rr),
			Kit.C.White
		)
	end
end

local function mushroomGrove(parent: Instance, base: CFrame)
	local m = Kit.Model(parent, "MushroomGrove", true)
	local g = base.Position
	Kit.Shape(
		Kit.Deco(
			m,
			"Moss",
			Vector3.new(0.3, 15, 15),
			CFrame.new(g + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.Grass,
			Enum.Material.Grass
		),
		Enum.PartType.Cylinder
	)
	mushroom(m, g + Vector3.new(0, 0.2, 0), 7.5, MUSHROOM[rng:NextInteger(1, #MUSHROOM)])
	for k = 1, 4 do
		local a = k / 4 * math.pi * 2 + 0.4
		local r = rng:NextNumber(3.6, 5.2)
		mushroom(
			m,
			g + Vector3.new(math.cos(a) * r, 0.2, math.sin(a) * r),
			rng:NextNumber(2.6, 4.4),
			MUSHROOM[rng:NextInteger(1, #MUSHROOM)]
		)
	end
	flowerRing(m, g + Vector3.new(0, 0.2, 0), 6.6, 14, 0.7)
end

-- v11: 크리스마스 — 섬마다 번갈아 트리
local function xmasTree(parent: Instance, base: CFrame)
	Christmas.Tree(parent, base.Position, 15)
end
-- v11: 크리스마스 포토존 — 테마를 돌아가며 (액자·썰매·눈사람·하트·선물)
local photoCount = 0
local function photoSpot(parent: Instance, base: CFrame)
	photoCount += 1
	local themes = PhotoSpots.Themes
	PhotoSpots.Build(parent, base, themes[((photoCount - 1) % #themes) + 1])
end
local BUILDERS =
	{ xmasTree, photoSpot, balloonCart, xmasTree, photoSpot, giftStack, bearTopiary, photoSpot, flowerArch }
local BUILDERS_B1 =
	{ xmasTree, mushroomGrove, photoSpot, flowerGarden, xmasTree, flowerArch, photoSpot, balloonCart, giftStack }

-- 퍼레이드 길(링크 둘레 사각 루프 x ±90, z ±62)까지 거리
local function paradeDistance(x: number, z: number): number
	local ax, az = math.abs(x), math.abs(z)
	if ax <= 90 and az <= 62 then
		return math.min(90 - ax, 62 - az)
	end
	local dx, dz = math.max(ax - 90, 0), math.max(az - 62, 0)
	return math.sqrt(dx * dx + dz * dz)
end

-- 섬 아래 바닥 원형 무늬 (넓은 흰 바닥이 덜 휑하게)
local MEDALLION = {
	Color3.fromRGB(250, 214, 224),
	Color3.fromRGB(214, 232, 250),
	Color3.fromRGB(226, 240, 214),
	Color3.fromRGB(240, 226, 250),
}
local function medallion(parent: Instance, pos: Vector3, radius: number, color: Color3)
	local function disk(name: string, r: number, y: number, c: Color3, mat: Enum.Material)
		local d = Kit.Deco(
			parent,
			name,
			Vector3.new(0.04, r * 2, r * 2),
			CFrame.new(pos + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			c,
			mat
		)
		Kit.Shape(d, Enum.PartType.Cylinder)
	end
	disk("MedallionRim", radius, 0.08, Kit.C.Gold, Enum.Material.Metal)
	disk("Medallion", radius - 0.5, 0.125, color, Enum.Material.Marble)
	disk("MedallionInner", radius - 3, 0.12, Kit.C.White, Enum.Material.Marble)
end

local function place(
	folder: Instance,
	spots: { { number } },
	y: number,
	builders: { (Instance, CFrame) -> () },
	parade: boolean,
	filter: ((number, number, number) -> boolean)?
)
	for i, s in spots do
		-- v9: 지하는 길·카페·대기줄 위에 놓이는 장식은 뺀다
		if filter and not filter(s[1], s[2], 12 * (s[3] or 1)) then
			continue
		end
		local pos = Vector3.new(s[1], y, s[2])
		local scale = s[3] or 1
		-- 홀 가운데(링크)를 바라보게
		local base = Kit.Face(pos, -Vector3.new(s[1], 0, s[2]))
		local island = Kit.Folder(folder, "Island")
		builders[((i - 1) % #builders) + 1](island, base)
		local model = island:FindFirstChildWhichIsA("Model")
		-- 포토존은 사진 자리·카메라 좌표가 Attribute라 크기를 바꾸지 않는다
		if model and scale ~= 1 and string.sub(model.Name, 1, 10) ~= "PhotoSpot_" then
			-- 바닥 점(pos)을 기준으로 키운다 (ScaleTo는 피벗 기준이라 피벗을 바닥 점으로 옮긴 뒤)
			model.WorldPivot = base
			model:ScaleTo(scale)
		end
		local r = 12 * scale
		if parade then
			r = math.min(r, paradeDistance(s[1], s[2]) - 3)
		end
		if r > 6 then
			medallion(island, pos, r, MEDALLION[(i % #MEDALLION) + 1])
		end
	end
end

-- v13: 1F와 같은 넓이가 된 지하층(B1·B2·B3)의 빈 바닥을 장식 섬으로 채운다.
--   맵을 다 지은 뒤 한 번 (다른 구조물·대기줄·놀이기구를 피해야 해서). 격자 44 간격 → 섬 사이에 걷는 길이 남음.
-- v13h: 층마다 다른 실루엣과 체험을 만들고 중앙 통로를 비운다.
local function pavilion(parent: Instance, base: CFrame, floor: number)
	local m = Kit.Model(parent, "Pavilion" .. floor, true)
	local v, cf = Vector3.new, CFrame.new
	local tint = ({Color3.fromRGB(56, 235, 222), Color3.fromRGB(245, 141, 91), Color3.fromRGB(155, 126, 255)})[floor]
	local dark, brass = Color3.fromRGB(25, 29, 60), Color3.fromRGB(255, 216, 142)
	local neon, metal = Enum.Material.Neon, Enum.Material.Metal
	local function trim(size: Vector3, at: CFrame, col: Color3)
		Kit.Deco(m, "Inlay", size, base * at, col, neon)
	end
	for i = 1, 2 do
		local r = 13.5 - i * 0.6
		Kit.Shape(Kit.Deco(m, "Terrazzo", v(0.06, r, r), base * cf(0, i * 0.048, 0) * CFrame.Angles(0, 0, math.pi / 2), if i == 1 then brass else dark, metal), Enum.PartType.Cylinder)
	end
	if floor == 2 then
		Kit.Part(m, "Bar", v(9, 3, 3), base * cf(0, 1.5, 0), Color3.fromRGB(128, 64, 49), Enum.Material.WoodPlanks)
		Kit.Part(m, "Top", v(9.4, 0.22, 3.4), base * cf(0, 3.11, 0), brass, Enum.Material.Marble)
		for side = -1, 1, 2 do
			Kit.Part(m, "Column", v(0.3, 8, 0.3), base * cf(side * 4.25, 4, 1), brass, metal)
			trim(v(0.25, 1.4, 0.25), cf(side * 3, 7.2, -1.3), brass)
		end
		for i = -5, 5 do
			Kit.Deco(m, "Awning", v(0.96, 0.4, 5), base * cf(i * 0.96, 8, 0) * CFrame.Angles(-0.16, 0, 0), if i % 2 == 0 then tint else Kit.C.White, Enum.Material.Fabric)
		end
		trim(v(9, 0.11, 0.1), cf(0, 2.7, -1.54), brass)
		local counter = Kit.Invisible(m, "SnackCounter", Vector3.one, base * cf(0, 4.3, -1.3))
		counter:SetAttribute("Park_Snack", "BubbleTea")
		return
	end
	Kit.Part(m, "Arcade", v(5, 6.3, 2.4), base * cf(0, 3.2, 1), dark, metal)
	local screen = Kit.Deco(m, "Keypad", v(4.4, 3, 0.3), base * cf(0, 4.2, -0.3), tint, neon)
	Kit.Text(screen, if floor == 1 then "◆  ●  ▲" else "☾  ✧  ☄", {Face = Enum.NormalId.Front, TextColor = dark})
	for i = -1, 1 do
		trim(v(0.8, 0.24, 0.85), cf(i * 1.25, 2.58, -0.85), if i == 0 then brass else tint)
	end
	Kit.Part(m, "Deck", v(5, 0.5, 1.6), base * cf(0, 2.22, -0.85), dark)
	for side = -1, 1, 2 do
		trim(v(0.12, 6.3, 0.15), cf(side * 2.4, 3.22, -0.22), tint)
	end
	if floor == 3 then
		ball(m, "Planet", 4.1, (base * cf(0, 9.3, 1)).Position, tint, Enum.Material.Foil)
		for i = 1, 14 do
			local a = i * math.pi / 7
			ball(m, "Moon", 0.34, (base * cf(3.9 * math.cos(a), 9.3 + 1.5 * math.cos(a), 1 + 3 * math.sin(a))).Position, brass, neon)
		end
	else
		for i = -4, 4 do
			local h = 1 + 2 * math.cos(i * 0.84)^2
			trim(v(0.44, h, 1), cf(i * 0.55, 6.35 + h / 2, 1), if i % 2 == 0 then tint else brass)
		end
	end
	local play = Instance.new("ProximityPrompt")
	play:SetAttribute("Park_Prompt", if floor == 1 then "Echo" else "Orbit")
	play.MaxActivationDistance = 7
	play.Parent = screen
end

-- v13i: 층마다 정해진 광장을 먼저 짓고 주변 빈자리만 소품용으로 고른다.
local function concourse(parent: Instance, y: number, floor: number)
	local v, cf, rgb = Vector3.new, CFrame.new, Color3.fromRGB
	local dark, gold, aqua = rgb(28,37,62), rgb(242,182,94), rgb(72,219,201)
	local light, iron = Enum.Material.Neon, Enum.Material.Metal
	local m = Kit.Model(parent,"Concourse" .. floor,true)
	local origin = ({v(0,y,106),v(-148,y,0),v(157,y,-42)})[floor]
	local base = cf(origin)
	local function detail(size: Vector3, pos: CFrame, color: Color3, mat: Enum.Material): BasePart
		return Kit.Deco(m,"Craft",size,base*pos,color,mat)
	end
	local function use(part: BasePart,key: string)
		local prompt = Instance.new("ProximityPrompt")
		prompt:SetAttribute("Park_Prompt",key)
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = 8
		prompt.Parent = part
	end
	local function disc(radius: number, h: number, tint: Color3)
		Kit.Shape(detail(v(0.06,2*radius,2*radius),cf(0,h,0)*CFrame.Angles(0,0,math.pi/2),tint,iron),Enum.PartType.Cylinder)
	end
	local function crown(radius: number, h: number, count: number)
		local function at(k: number): Vector3
			local a = 2*math.pi*k/count
			return origin + v(math.cos(a)*radius,h,math.sin(a)*radius)
		end
		for i = 1,count do
			Kit.Beam(m,"Canopy",at(i-1),at(i),0.56,0.68,gold,iron)
			if i%3 == 0 then
				Kit.Rod(m,"Suspension",at(i),at(i)+v(0,32-h,0),0.13,dark)
				local lamp = ball(m,"Opal",1.38,at(i)-v(0,1,0),aqua,light)
				if i%6 == 0 then
					local l = Instance.new("PointLight")
					l.Range,l.Brightness,l.Color = 25,0.8,aqua
					l.Parent = lamp
				end
			end
		end
	end
	if floor == 2 then
		-- 식당차를 본뜬 개방형 주방. 중앙 주문대와 양옆 부스 사이를 통과할 수 있다.
		local red = rgb(149,53,55)
		detail(v(48,0.11,38),cf(0,0.06,0),rgb(171,124,88),Enum.Material.WoodPlanks)
		for sx = -1,1,2 do
			for sz = -1,1,2 do
				Kit.Pillar(m,"ArchPost",0.55,16,origin+v(sx*21,0,sz*15),dark,iron,true)
				Kit.Bench(m,base*cf(sx*15,0,sz*11)*CFrame.Angles(0,if sz==1 then 0 else math.pi,0))
				local foot = origin+v(sx*15,0,sz*7)
				Kit.Pillar(m,"Foot",0.34,2.5,foot,gold,iron,true)
				Kit.Pillar(m,"Table",2.4,0.32,foot+v(0,2.5,0),Kit.C.Cream,Enum.Material.Marble,true)
			end
		end
		for i = -4,4 do
			local a = i*math.pi/20
			detail(v(46,0.45,4.1),cf(0,20-23*(1-math.cos(a)),23*math.sin(a))*CFrame.Angles(a,0,0),if i%2==0 then red else Kit.C.Cream,Enum.Material.Fabric)
		end
		for _, z in {-15,15} do
			detail(v(44,0.5,0.5),cf(0,15.5,z),gold,light)
			Kit.LightString(m,origin+v(-21,15,z),origin+v(21,15,z),14,2)
		end
		Kit.Part(m,"Buffet",v(32,3,4),base*cf(0,1.6,0),red,Enum.Material.Wood)
		Kit.Part(m,"Counter",v(33,0.28,4.4),base*cf(0,3.24,0),Kit.C.Cream,Enum.Material.Marble)
		for i,snack in {"Churros","BubbleTea","IceCream"} do
			local x = (i-2)*11
			local register = Kit.Invisible(m,"SnackCounter",v(1,1,1),base*cf(x,4.5,-1.8))
			register:SetAttribute("Park_Snack",snack)
			local tile = detail(v(8.5,3,0.4),cf(x,10,0),dark,iron)
			for _, face in {Enum.NormalId.Front,Enum.NormalId.Back} do
				Kit.Text(tile,({"🥨","☕","🍨"})[i],{Face=face,Light=true})
			end
			detail(v(0.15,8,0.15),cf(x,15,0),gold,iron)
		end
		return
	end
	disc(24,0.05,gold)
	disc(23.4,0.11,dark)
	crown(20,22,24)
	for side = -1,1,2 do
		local at = base*cf(side*20,0,0)*CFrame.Angles(0,side*math.pi/2,0)
		Kit.Bench(m,at)
		for _, z in {-8,8} do Kit.Planter(m,origin+v(side*20,0,z),2.4,false,"Round") end
	end
	if floor == 1 then
		for k = 1,9 do
			local x,z = ((k-1)%3-1)*7,(math.floor((k-1)/3)-1)*7
			local pad = detail(v(6.65,0.08,6.65),cf(x,0.21,z),rgb(56,88,117),iron)
			pad:SetAttribute("Park_Dance",k)
			Kit.Text(pad,tostring(k),{Face=Enum.NormalId.Top,TextColor=Kit.C.White})
		end
		for k = -8,8 do
			local height = 3+9*math.cos(k*0.55)^2
			detail(v(1.15,height,0.8),cf(k*1.65,3+height/2,15),if k%3==0 then gold else aqua,light)
		end
		local start = detail(v(4.2,2.8,1.4),cf(0,1.6,-14),aqua,light)
		Kit.Text(start,"♫",{Face=Enum.NormalId.Front,TextColor=dark})
		use(start,"DanceStart")
		ball(m,"Disco",5,origin+v(0,17,0),Kit.C.White,Enum.Material.Foil)
		detail(v(0.16,13,0.16),cf(0,25.5,0),gold,iron)
	else
		-- 황도면과 행성은 서로 다른 기울기로 배치한다.
		ball(m,"Star",6.4,origin+v(0,13,0),gold,light)
		for j = 1,3 do
			local radius = 4+j*3
			local orbit = base*cf(0,13,0)*CFrame.Angles(0,j,0.23*j)
			local function point(k: number): Vector3
				return (orbit*cf(radius*math.cos(k*math.pi/12),0,radius*math.sin(k*math.pi/12))).Position
			end
			for k = 1,24 do Kit.Beam(m,"Orbit",point(k-1),point(k),0.13,0.13,if j==2 then gold else aqua,iron) end
			local planet = ball(m,"Planet",1.8+j*0.4,point(4*j),if j==2 then rgb(224,122,158) else aqua,Enum.Material.Foil)
			planet:SetAttribute("Park_OrbitCF",orbit)
			planet:SetAttribute("Park_OrbitRadius",radius)
		end
		for k = 1,6 do
			local a = k*math.pi/3
			local p = origin+v(math.cos(a)*14,0,math.sin(a)*14)
			Kit.Pillar(m,"Astrolabe",1.55,2.7,p,dark,iron,true)
			local key = Kit.Pillar(m,"Note",1.63,0.4,p+v(0,2.7,0),if k%2==0 then gold else aqua,light,false)
			key:SetAttribute("Park_Note",k)
			Kit.Text(key,tostring(k),{Face=Enum.NormalId.Right,TextColor=dark})
			use(key,"Chords")
		end
	end
end

function HallDecor.FillFloor(root: Instance, parent: Instance, y: number, seed: number): number
	local D = Config.Game.Map.Dome
	local floor = math.clamp(seed - 901,1,3)
	concourse(parent,y,floor)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { root }
	local spots: { { number } } = {}
	local row = 0
	for z = -(D.HalfZ - 34), D.HalfZ - 34, 44 do
		row += 1
		local shift = if row % 2 == 0 then 22 else 0
		for x = -(D.HalfX - 34) + shift, D.HalfX - 34, 44 do
			local nearPit = math.abs(x) < D.PitHalfX + 18 and math.abs(z) < D.PitHalfZ + 18
			local nearEsc = math.abs(x) > D.HalfX - 60 and z > -50 and z < 26
			local plaza = (floor==1 and math.abs(x)<42 and math.abs(z-106)<42)
				or (floor==2 and math.abs(x+148)<43 and math.abs(z)<40)
				or (floor==3 and math.abs(x-157)<42 and math.abs(z+42)<42)
				or (floor==3 and x>90 and z>67)
			if plaza or nearPit or nearEsc or math.abs(x) < 14 or math.abs(z) < 14 then
				continue
			end
			local hits = workspace:GetPartBoundsInBox(CFrame.new(x, y + 5, z), Vector3.new(28, 9, 28), params)
			local blocked = false
			for _, h in hits do
				if h.Transparency < 1 or h.CanCollide then
					blocked = true
					break
				end
			end
			if not blocked then
				table.insert(spots, { x, z })
			end
		end
	end
	local folder = Kit.Folder(parent, "FloorFill")
	Kit.Seed(seed)
	local function feature(group: Instance, base: CFrame)
		pavilion(group, base, floor)
	end
	local builders: {(Instance, CFrame) -> ()} = {feature, photoSpot, if floor == 2 then flowerGarden else giftStack, feature, if floor == 3 then mushroomGrove else balloonCart}
	-- 공간이 많아도 같은 기계가 줄지어 나오지 않게 층 전체에서 고르게 고른다.
	if #spots > 18 then
		local sample: {{number}} = {}
		for k = 0, 17 do table.insert(sample, spots[1 + math.floor(k * (#spots - 1) / 17)]) end
		spots = sample
	end
	place(folder, spots, y, builders, false)
	return #spots
end

function HallDecor.Build(parent: Instance, b1Y: number): Folder
	local folder = Kit.Folder(parent, "HallDecor")
	place(folder, SPOTS, 0, BUILDERS, true)
	place(Kit.Folder(folder, "B1"), SPOTS_B1, b1Y, BUILDERS_B1, false, Underland.Clear)
	return folder
end

return HallDecor
