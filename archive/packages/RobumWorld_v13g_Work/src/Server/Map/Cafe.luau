--!strict
--[[
	Cafe — v12 (2026-12-09) "제대로 된 카페" 링크사이드 카페 건물 (지금 B4 = 링크 층, 남쪽 길 동쪽).

	  유리 쇼윈도 정면(링크 쪽) + 가운데 출입문, 길 쪽 옆문
	  안: 나무 바닥, 벽돌 허리벽, 대리석 계산대 + 에스프레소 머신·그라인더·계산기·케이크 진열장,
	      뒷벽 선반(컵·원두 병) + 칠판 메뉴판, 펜던트 조명, 2인 테이블 6개, 화분
	  주문: 계산대 앞 보이지 않는 자리 3곳 (Park_Snack = BubbleTea / IceCream / Churros → SnackService)
]]

local Kit = require(script.Parent.Kit)

local Cafe = {}

local CREAM = Color3.fromRGB(246, 236, 218)
local BRICK = Color3.fromRGB(168, 92, 70)
local WOOD = Color3.fromRGB(150, 104, 70)
local DARK = Color3.fromRGB(52, 40, 36)
local GREEN = Color3.fromRGB(46, 110, 84)
local MARBLE = Color3.fromRGB(240, 238, 234)

local function chairSeat(parent: Instance, at: Vector3, face: Vector3)
	local cf = CFrame.lookAt(at, Vector3.new(face.X, at.Y, face.Z))
	Kit.Part(parent, "ChairLegs", Vector3.new(1.6, 1.6, 1.6), cf * CFrame.new(0, -0.9, 0), DARK, Enum.Material.Metal)
	Kit.Part(parent, "ChairBack", Vector3.new(1.8, 2.2, 0.25), cf * CFrame.new(0, 0.9, 0.9), WOOD, Enum.Material.Wood)
	local s = Instance.new("Seat")
	s.Name = "Seat"
	s.Anchored = true
	s.Size = Vector3.new(1.8, 0.3, 1.8)
	s.CFrame = cf
	s.Color = WOOD
	s.Material = Enum.Material.Wood
	s.TopSurface = Enum.SurfaceType.Smooth
	s.Parent = parent
end

local function table2(parent: Instance, ground: Vector3, alongX: boolean)
	local m = Kit.Model(parent, "CafeTable", true)
	Kit.Shape(
		Kit.Part(
			m,
			"TableTop",
			Vector3.new(0.25, 3.4, 3.4),
			CFrame.new(ground + Vector3.new(0, 2.9, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			MARBLE,
			Enum.Material.Marble
		),
		Enum.PartType.Cylinder
	)
	Kit.Pillar(m, "TableLeg", 0.2, 2.8, ground, DARK, Enum.Material.Metal, true)
	-- 컵 2개
	for _, k in { -1, 1 } do
		local off = if alongX then Vector3.new(k * 0.8, 0, 0) else Vector3.new(0, 0, k * 0.8)
		Kit.Pillar(
			m,
			"Cup",
			0.22,
			0.45,
			ground + off + Vector3.new(0, 3.05, 0),
			Kit.C.White,
			Enum.Material.SmoothPlastic,
			true
		)
	end
	for _, k in { -1, 1 } do
		local off = if alongX then Vector3.new(k * 2.6, 0, 0) else Vector3.new(0, 0, k * 2.6)
		chairSeat(m, ground + off + Vector3.new(0, 1.85, 0), ground)
	end
end

function Cafe.Build(parent: Instance, y0: number)
	local m = Kit.Model(parent, "RinksideCafeHouse")
	local X1, X2, Z1, Z2, H = 12, 66, 58, 96, 13
	local cx = (X1 + X2) / 2
	local DOOR_X1, DOOR_X2 = cx - 4, cx + 4
	-- 바닥 (나무)
	Kit.Box(m, "CafeFloor", X1, X2, y0, y0 + 0.2, Z1, Z2, Color3.fromRGB(176, 128, 88), Enum.Material.WoodPlanks)
	-- 뒷벽 · 동쪽 벽 (위 크림 회벽, 아래 벽돌 허리벽)
	Kit.Box(m, "CafeWall", X1, X2, y0, y0 + H, Z2 - 1, Z2, CREAM, Enum.Material.Plaster)
	Kit.Box(m, "CafeWall", X2 - 1, X2, y0, y0 + H, Z1, Z2, CREAM, Enum.Material.Plaster)
	Kit.Box(m, "Wainscot", X1 + 0.5, X2 - 1, y0, y0 + 4, Z2 - 1.3, Z2 - 1, BRICK, Enum.Material.Brick)
	Kit.Box(m, "Wainscot", X2 - 1.3, X2 - 1, y0, y0 + 4, Z1 + 0.5, Z2 - 1, BRICK, Enum.Material.Brick)
	-- 서쪽 벽 (길 쪽): 옆문 z 64~72
	Kit.Box(m, "CafeWall", X1, X1 + 1, y0, y0 + H, Z1, 64, CREAM, Enum.Material.Plaster)
	Kit.Box(m, "CafeWall", X1, X1 + 1, y0, y0 + H, 72, Z2, CREAM, Enum.Material.Plaster)
	Kit.Box(m, "CafeWall", X1, X1 + 1, y0 + 9, y0 + H, 64, 72, CREAM, Enum.Material.Plaster)
	Kit.Box(m, "DoorFrame", X1 - 0.2, X1 + 1.2, y0 + 8.6, y0 + 9.2, 63.6, 72.4, DARK, Enum.Material.Wood)
	-- 정면 (링크 쪽, z = Z1): 벽돌 밑단 + 유리 쇼윈도 + 가운데 문 + 위 간판 띠
	for _, seg in { { X1, DOOR_X1 }, { DOOR_X2, X2 } } do
		Kit.Box(m, "FrontBase", seg[1], seg[2], y0, y0 + 2.4, Z1, Z1 + 1, BRICK, Enum.Material.Brick)
		Kit.Part(
			m,
			"ShopGlass",
			Vector3.new(seg[2] - seg[1], 7.6, 0.3),
			CFrame.new((seg[1] + seg[2]) / 2, y0 + 6.2, Z1 + 0.5),
			Color3.fromRGB(190, 225, 240),
			Enum.Material.Glass,
			{ Transparency = 0.6, Reflect = 0.1, Shadow = false }
		)
		for x = seg[1], seg[2], 4.5 do
			Kit.Part(
				m,
				"Mullion",
				Vector3.new(0.4, 7.6, 0.6),
				CFrame.new(x, y0 + 6.2, Z1 + 0.5),
				GREEN,
				Enum.Material.Metal
			)
		end
	end
	Kit.Box(m, "FrontHeader", X1, X2, y0 + 10, y0 + H, Z1, Z1 + 1, GREEN, Enum.Material.SmoothPlastic)
	Kit.Box(m, "FrontHeader", DOOR_X1, DOOR_X2, y0 + 9, y0 + 10, Z1, Z1 + 1, GREEN, Enum.Material.SmoothPlastic)
	for _, x in { DOOR_X1, DOOR_X2 } do
		Kit.Part(m, "DoorPost", Vector3.new(0.6, 10, 1.2), CFrame.new(x, y0 + 5, Z1 + 0.5), GREEN, Enum.Material.Metal)
	end
	-- 지붕 + 처마
	Kit.Box(m, "CafeRoof", X1 - 1, X2 + 1, y0 + H, y0 + H + 0.8, Z1 - 1, Z2 + 1, DARK, Enum.Material.Slate)
	-- 정면 줄무늬 차양 (초록·크림)
	for i = 0, math.floor((X2 - X1) / 3) - 1 do
		Kit.Deco(
			m,
			"Awning",
			Vector3.new(3, 0.25, 4.4),
			CFrame.new(X1 + 1.5 + i * 3, y0 + 9.6, Z1 - 1.8) * CFrame.Angles(math.rad(18), 0, 0),
			if i % 2 == 0 then GREEN else CREAM,
			Enum.Material.Fabric
		)
	end
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(cx, y0 + 11.6, Z1 - 0.5), Vector3.new(0, 0, -1)),
		26,
		2.4,
		DARK,
		"☕ 링크사이드 카페  RINKSIDE CAFÉ",
		{ TextColor = Color3.fromRGB(255, 236, 200), Light = true }
	)
	-- 계산대 (대리석 윗판 + 나무 앞판)
	local CZ = 86
	Kit.Part(m, "Counter", Vector3.new(36, 3.6, 2.6), CFrame.new(cx, y0 + 1.8, CZ), WOOD, Enum.Material.Wood)
	Kit.Part(m, "CounterTop", Vector3.new(36.6, 0.3, 3.0), CFrame.new(cx, y0 + 3.75, CZ), MARBLE, Enum.Material.Marble)
	-- 케이크 진열장 (서쪽 끝, 유리 상자 안에 케이크)
	local caseC = Vector3.new(cx - 13, y0 + 3.9, CZ)
	Kit.Part(
		m,
		"PastryCase",
		Vector3.new(7, 2.6, 2.6),
		CFrame.new(caseC + Vector3.new(0, 1.3, 0)),
		Color3.fromRGB(210, 235, 245),
		Enum.Material.Glass,
		{ Transparency = 0.55, Shadow = false }
	)
	local cakes = {
		Color3.fromRGB(255, 190, 210),
		Color3.fromRGB(120, 70, 50),
		Color3.fromRGB(255, 240, 200),
		Color3.fromRGB(200, 60, 80),
	}
	for i, c in cakes do
		local p = caseC + Vector3.new(-2.6 + (i - 1) * 1.75, 0.55, 0)
		Kit.Pillar(m, "Cake", 0.65, 0.7, p, c, Enum.Material.SmoothPlastic, true)
		local berry = Kit.Deco(
			m,
			"Berry",
			Vector3.new(0.35, 0.35, 0.35),
			CFrame.new(p + Vector3.new(0, 0.85, 0)),
			Color3.fromRGB(220, 30, 50),
			Enum.Material.SmoothPlastic
		)
		Kit.Shape(berry, Enum.PartType.Ball)
	end
	-- 에스프레소 머신 (동쪽) + 그라인더 + 계산기
	local mach = Vector3.new(cx + 10, y0 + 3.9, CZ + 0.4)
	Kit.Part(
		m,
		"Espresso",
		Vector3.new(3.4, 1.9, 1.8),
		CFrame.new(mach + Vector3.new(0, 0.95, 0)),
		Color3.fromRGB(205, 210, 218),
		Enum.Material.Metal,
		{ Reflect = 0.3 }
	)
	Kit.Part(
		m,
		"EspressoTop",
		Vector3.new(3.4, 0.3, 1.8),
		CFrame.new(mach + Vector3.new(0, 2.05, 0)),
		DARK,
		Enum.Material.Metal
	)
	for _, dx in { -0.8, 0.8 } do
		Kit.Rod(m, "Portafilter", mach + Vector3.new(dx, 1.1, -0.9), mach + Vector3.new(dx, 1.1, -1.6), 0.12, DARK)
		Kit.Pillar(
			m,
			"Cup",
			0.25,
			0.4,
			mach + Vector3.new(dx, 0.05, -1.2),
			Kit.C.White,
			Enum.Material.SmoothPlastic,
			true
		)
	end
	Kit.Pillar(m, "Grinder", 0.5, 1.6, mach + Vector3.new(3.2, 0, 0), DARK, Enum.Material.Metal, true)
	Kit.Pillar(
		m,
		"Beans",
		0.55,
		0.9,
		mach + Vector3.new(3.2, 1.6, 0),
		Color3.fromRGB(120, 76, 50),
		Enum.Material.Glass,
		true
	)
	local reg = Kit.Part(
		m,
		"Register",
		Vector3.new(1.8, 1, 1.4),
		CFrame.new(cx, y0 + 4.4, CZ),
		DARK,
		Enum.Material.SmoothPlastic
	)
	reg.CastShadow = false
	-- 뒷벽 선반 (컵·원두 병) + 칠판 메뉴판
	for k, y in { 5.2, 7.2 } do
		Kit.Part(m, "Shelf", Vector3.new(14, 0.3, 1.2), CFrame.new(cx + 13, y0 + y, Z2 - 1.6), WOOD, Enum.Material.Wood)
		for i = 0, 6 do
			local col = if (i + k) % 3 == 0 then Color3.fromRGB(120, 76, 50) else Kit.C.White
			Kit.Pillar(
				m,
				"Jar",
				0.35,
				0.9,
				Vector3.new(cx + 7.4 + i * 1.9, y0 + y + 0.15, Z2 - 1.6),
				col,
				Enum.Material.SmoothPlastic,
				true
			)
		end
	end
	local board = Kit.Part(
		m,
		"MenuBoard",
		Vector3.new(18, 5, 0.3),
		CFrame.new(cx - 4, y0 + 8, Z2 - 1.2),
		Color3.fromRGB(34, 44, 40),
		Enum.Material.Slate
	)
	Kit.Text(
		board,
		"MENU\n아메리카노 · 카페라떼 · 버블티\n아이스크림 · 츄러스 · 조각 케이크",
		{ Face = Enum.NormalId.Front, TextColor = Color3.fromRGB(250, 246, 230) }
	)
	Kit.Box(m, "BoardFrame", cx - 13.3, cx + 5.3, y0 + 5.3, y0 + 5.5, Z2 - 1.4, Z2 - 1, WOOD, Enum.Material.Wood)
	-- 펜던트 조명
	for _, x in { cx - 12, cx - 4, cx + 4, cx + 12 } do
		for _, z in { 68, 80 } do
			local top = Vector3.new(x, y0 + H, z)
			local lampAt = top - Vector3.new(0, 3.6, 0)
			Kit.Rod(m, "LampCord", top, lampAt + Vector3.new(0, 0.5, 0), 0.06, DARK)
			local shade = Kit.Deco(
				m,
				"LampShade",
				Vector3.new(1.4, 0.8, 1.4),
				CFrame.new(lampAt),
				Color3.fromRGB(255, 220, 160),
				Enum.Material.Neon
			)
			Kit.Shape(shade, Enum.PartType.Ball)
			local l = Instance.new("PointLight")
			l.Range = 14
			l.Brightness = 0.9
			l.Color = Color3.fromRGB(255, 214, 160)
			l.Parent = shade
		end
	end
	-- 테이블 (문에서 계산대 가는 길 x DOOR_X1-2 ~ DOOR_X2+2는 비움)
	for _, p in { { 18, 66 }, { 18, 78 }, { 27, 72 }, { 51, 72 }, { 60, 66 }, { 60, 78 } } do
		table2(m, Vector3.new(p[1], y0 + 0.2, p[2]), true)
	end
	-- 화분
	for _, p in { { X1 + 2.5, Z2 - 3 }, { X2 - 3, Z2 - 3 }, { X2 - 3, Z1 + 3 } } do
		Kit.Pot(m, Vector3.new(p[1], y0 + 0.2, p[2]), Color3.fromRGB(230, 220, 200))
	end
	-- 주문 자리 (계산대 앞)
	for i, snack in { "BubbleTea", "IceCream", "Churros" } do
		local x = cx - 8 + (i - 1) * 8
		local anchor = Kit.Invisible(m, "SnackCounter", Vector3.new(1, 1, 1), CFrame.new(x, y0 + 4.2, CZ - 2.2))
		anchor.CanCollide = false
		anchor:SetAttribute("Park_Snack", snack)
	end
	return m
end

return Cafe
