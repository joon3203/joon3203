--!strict
--[[
	DesertVoyage — v13 (2026-12-09) "사막의 모험" 대형 실내 보트 다크라이드 건물 (1F 북동쪽 전체).

	예전: 78×46 작은 궁전 + 앞이 뚫린 아치 → 뒤로 텅 빈 벽(북쪽 벽 x 98~279)이 그대로 보였음.
	지금: x 94~265, z -198~-64 (171×134), 높이 40 의 닫힌 아라비안 궁전.
	  밖: 사암 벽 + 청록 타일 띠 + 성가퀴, 네 모서리 탑(앞 서쪽은 나이트 루프 레일 때문에 낮게),
	      지붕 위 커다란 금빛 양파 돔 + 작은 돔 2개, 정면 거대한 뾰족 아치 문(닫힌 나무 문) + 간판
	  안(보트 물길 ~ 1바퀴): 승강장 → 모래언덕·피라미드·달 → 오아시스(야자수·연못·폭포) →
	      기둥 사이 시장(천막 가게·등불·양탄자) → 보물 동굴(금 더미·보석·요술 램프·연기)
	  천장: 밤하늘(별·달). 나이트 루프 기둥은 지붕 위에 선다 (RideMap이 DesertVoyage.Covers로 확인).
	  탑승·하차는 대기줄(QueueLanes)이 하므로 건물은 완전히 닫힘.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local RideDefs = require(ReplicatedStorage.Game.RideDefs)

local DesertVoyage = {}

local X1, X2, Z1, Z2 = 94, 265, -198, -64
local H = 40
DesertVoyage.Box = { X1 = X1, X2 = X2, Z1 = Z1, Z2 = Z2 }
DesertVoyage.RoofY = H + 0.5

local SAND = Color3.fromRGB(232, 206, 160)
local SAND_DARK = Color3.fromRGB(200, 166, 116)
local TEAL = Color3.fromRGB(40, 150, 160)
local GOLD = Color3.fromRGB(230, 186, 80)
local NIGHT = Color3.fromRGB(22, 18, 54)
local WOOD = Color3.fromRGB(120, 72, 44)

function DesertVoyage.Covers(p: Vector3): boolean
	return p.X > X1 - 2 and p.X < X2 + 2 and p.Z > Z1 - 2 and p.Z < Z2 + 2
end

local function light(part: BasePart, range: number, brightness: number, color: Color3)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Parent = part
end

-- 양파 돔: 공 + 위로 뾰족한 원뿔 + 첨탑
local function onion(m: Instance, base: Vector3, r: number, color: Color3)
	Kit.Shape(
		Kit.Part(
			m,
			"OnionDome",
			Vector3.new(r * 2, r * 1.8, r * 2),
			CFrame.new(base + Vector3.new(0, r * 0.8, 0)),
			color,
			Enum.Material.Metal
		),
		Enum.PartType.Ball
	)
	Kit.Cone(m, base + Vector3.new(0, r * 1.45, 0), r * 0.55, r * 1.1, 12, color, Enum.Material.Metal)
	Kit.Pillar(
		m,
		"Finial",
		r * 0.06 + 0.1,
		r * 0.5,
		base + Vector3.new(0, r * 2.45, 0),
		GOLD,
		Enum.Material.Metal,
		false
	)
	Kit.Shape(
		Kit.Deco(
			m,
			"FinialBall",
			Vector3.one * (r * 0.18 + 0.4),
			CFrame.new(base + Vector3.new(0, r * 2.95, 0)),
			GOLD,
			Enum.Material.Metal
		),
		Enum.PartType.Ball
	)
end

local function tower(m: Instance, x: number, z: number, h: number, domeR: number)
	Kit.Pillar(m, "Tower", 7, h, Vector3.new(x, 0, z), SAND, Enum.Material.Sandstone, true)
	Kit.Pillar(m, "TowerBand", 7.3, 1.6, Vector3.new(x, h * 0.72, z), TEAL, Enum.Material.SmoothPlastic, true)
	Kit.Pillar(m, "TowerCap", 8, 1.2, Vector3.new(x, h, z), SAND_DARK, Enum.Material.Sandstone, true)
	-- 뾰족 아치 창문 4방향
	for k = 0, 3 do
		local a = k * math.pi / 2
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		local w = Kit.Deco(
			m,
			"TowerWindow",
			Vector3.new(2.2, 4.4, 0.4),
			CFrame.lookAt(Vector3.new(x, h * 0.55, z) + d * 7, Vector3.new(x, h * 0.55, z) + d * 8),
			Color3.fromRGB(255, 190, 90),
			Enum.Material.Neon
		)
		w.Transparency = 0.15
	end
	onion(m, Vector3.new(x, h + 1.2, z), domeR, TEAL)
end

local function exterior(m: Instance)
	-- 벽 4면 (뒤·동쪽은 돔 벽에 붙지만 막아 둠)
	Kit.Box(m, "WallW", X1 - 1, X1, 0, H, Z1, Z2 + 1, SAND, Enum.Material.Sandstone)
	Kit.Box(m, "WallE", X2, X2 + 1, 0, H, Z1, Z2 + 1, SAND, Enum.Material.Sandstone)
	Kit.Box(m, "WallBack", X1 - 1, X2 + 1, 0, H, Z1 - 1, Z1, SAND, Enum.Material.Sandstone)
	local gateX, gateHalf = 180, 13
	Kit.Box(m, "WallFrontL", X1 - 1, gateX - gateHalf, 0, H, Z2, Z2 + 1, SAND, Enum.Material.Sandstone)
	Kit.Box(m, "WallFrontR", gateX + gateHalf, X2 + 1, 0, H, Z2, Z2 + 1, SAND, Enum.Material.Sandstone)
	Kit.Box(m, "WallFrontTop", gateX - gateHalf, gateX + gateHalf, 26, H, Z2, Z2 + 1, SAND, Enum.Material.Sandstone)
	Kit.Box(m, "Roof", X1 - 1, X2 + 1, H, H + 0.5, Z1 - 1, Z2 + 1, SAND_DARK, Enum.Material.Sandstone)
	-- 동쪽 벽 ~ 돔 벽 사이 띠(x 266~279)는 통째로 막음 (동쪽 벽 마을 집은 이 구간에 안 지음 — Dome ZONE_SKIPS)
	Kit.Box(m, "EastFill", X2 + 1, X2 + 14, 0, H, Z1 - 1, Z2 + 1, SAND, Enum.Material.Sandstone)
	Kit.Box(m, "EastFillRoof", X2 + 1, X2 + 14, H, H + 0.5, Z1 - 1, Z2 + 1, SAND_DARK, Enum.Material.Sandstone)
	Kit.Box(m, "EastFillBand", X2 + 1, X2 + 14, 30, 32.4, Z2 + 1, Z2 + 1.4, TEAL, Enum.Material.SmoothPlastic)
	-- 바깥 받침 + 타일 띠 (앞·서쪽만 보임)
	Kit.Box(m, "Plinth", X1 - 1.8, X2 + 1, 0, 3, Z2 + 1, Z2 + 1.8, SAND_DARK, Enum.Material.Sandstone)
	Kit.Box(m, "PlinthW", X1 - 1.8, X1 - 1, 0, 3, Z1, Z2 + 1.8, SAND_DARK, Enum.Material.Sandstone)
	Kit.Box(m, "TileBand", X1 - 1.4, X2 + 1, 30, 32.4, Z2 + 1, Z2 + 1.4, TEAL, Enum.Material.SmoothPlastic)
	Kit.Box(m, "TileBandW", X1 - 1.4, X1 - 1, 30, 32.4, Z1, Z2 + 1.4, TEAL, Enum.Material.SmoothPlastic)
	Kit.Box(m, "GoldLine", X1 - 1.5, X2 + 1, 32.4, 33, Z2 + 1, Z2 + 1.5, GOLD, Enum.Material.Metal)
	Kit.Box(m, "GoldLineW", X1 - 1.5, X1 - 1, 32.4, 33, Z1, Z2 + 1.5, GOLD, Enum.Material.Metal)
	-- 성가퀴 (앞·서쪽 꼭대기)
	for x = X1 + 2, X2 - 2, 6 do
		Kit.Part(m, "Merlon", Vector3.new(3, 2.6, 1.2), CFrame.new(x, H + 1.8, Z2 + 0.6), SAND, Enum.Material.Sandstone)
	end
	for z = Z1 + 3, Z2 - 3, 6 do
		Kit.Part(m, "Merlon", Vector3.new(1.2, 2.6, 3), CFrame.new(X1 - 0.6, H + 1.8, z), SAND, Enum.Material.Sandstone)
	end
	-- 벽의 장식 아치 창 (앞면·서쪽면, 불 켜진 격자창)
	for x = X1 + 10, X2 - 10, 14 do
		if math.abs(x - gateX) > gateHalf + 8 then
			for _, wy in { 9, 21 } do
				local f = Kit.Deco(
					m,
					"WinFrame",
					Vector3.new(4.4, 7.4, 0.5),
					CFrame.new(x, wy, Z2 + 1.2),
					TEAL,
					Enum.Material.SmoothPlastic
				)
				f.CastShadow = false
				local g = Kit.Deco(
					m,
					"Win",
					Vector3.new(3.4, 6.2, 0.3),
					CFrame.new(x, wy, Z2 + 1.45),
					Color3.fromRGB(255, 196, 100),
					Enum.Material.Neon
				)
				g.Transparency = 0.2
				Kit.Part(
					m,
					"WinArch",
					Vector3.new(4.4, 2.2, 0.5),
					CFrame.new(x, wy + 4.6, Z2 + 1.2) * CFrame.Angles(0, 0, math.rad(45)),
					TEAL,
					Enum.Material.SmoothPlastic
				)
			end
		end
	end
	for z = Z1 + 16, Z2 - 10, 16 do
		local f = Kit.Deco(
			m,
			"WinFrame",
			Vector3.new(0.5, 7.4, 4.4),
			CFrame.new(X1 - 1.2, 15, z),
			TEAL,
			Enum.Material.SmoothPlastic
		)
		f.CastShadow = false
		local g = Kit.Deco(
			m,
			"Win",
			Vector3.new(0.3, 6.2, 3.4),
			CFrame.new(X1 - 1.45, 15, z),
			Color3.fromRGB(255, 196, 100),
			Enum.Material.Neon
		)
		g.Transparency = 0.2
	end
	-- 모서리 탑: 앞 서쪽(나이트 루프 레일이 y 42~ 지나감)은 낮게, 나머지는 높게
	tower(m, X1 + 1, Z2 + 1, 26, 3)
	tower(m, X2 - 7, Z2 + 1, 52, 6)
	tower(m, X1 + 1, Z1 + 4, 52, 6)
	-- 지붕 위 큰 금빛 양파 돔 + 받침 드럼 + 작은 돔 2개
	local dc = Vector3.new(196, H + 0.5, -138)
	Kit.Pillar(m, "Drum", 19, 9, dc, SAND, Enum.Material.Sandstone, true)
	Kit.Pillar(m, "DrumBand", 19.4, 1.4, dc + Vector3.new(0, 6, 0), TEAL, Enum.Material.SmoothPlastic, true)
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local p = dc + Vector3.new(math.cos(a) * 19.2, 4, math.sin(a) * 19.2)
		Kit.Deco(
			m,
			"DrumWin",
			Vector3.new(0.4, 3.6, 2),
			CFrame.lookAt(p, p + Vector3.new(math.cos(a), 0, math.sin(a))),
			Color3.fromRGB(255, 196, 100),
			Enum.Material.Neon
		)
	end
	onion(m, dc + Vector3.new(0, 9, 0), 17, GOLD)
	for _, p in { Vector3.new(136, H + 0.5, -110), Vector3.new(240, H + 0.5, -170) } do
		Kit.Pillar(m, "SmallDrum", 8, 5, p, SAND, Enum.Material.Sandstone, true)
		onion(m, p + Vector3.new(0, 5, 0), 7, TEAL)
	end
	-- 정문: 뾰족 아치 테두리(금) + 닫힌 나무 문 2짝 + 타일 + 램프
	local gz = Z2 + 1.2
	for k = 0, 28 do
		local t = k / 28
		local ang = t * math.pi
		local px = gateX - math.cos(ang) * (gateHalf + 1)
		local py = 18 + math.sin(ang) * 6 + (1 - math.abs(t - 0.5) * 2) ^ 3 * 4
		Kit.Shape(
			Kit.Deco(m, "ArchBead", Vector3.one * 1.6, CFrame.new(px, py, gz + 0.3), GOLD, Enum.Material.Metal),
			Enum.PartType.Ball
		)
	end
	for _, sx in { -1, 1 } do
		Kit.Box(
			m,
			"ArchJamb",
			gateX + sx * (gateHalf + 1.6) - 1.6,
			gateX + sx * (gateHalf + 1.6) + 1.6,
			0,
			18,
			gz - 1,
			gz + 1.6,
			TEAL,
			Enum.Material.SmoothPlastic
		)
		Kit.Box(
			m,
			"GateDoor",
			gateX + (if sx < 0 then -gateHalf else 0),
			gateX + (if sx < 0 then 0 else gateHalf),
			0,
			26,
			Z2 + 0.2,
			Z2 + 0.8,
			WOOD,
			Enum.Material.Wood
		)
		for r = 0, 4 do
			for c = 0, 2 do
				Kit.Shape(
					Kit.Deco(
						m,
						"DoorStud",
						Vector3.one * 0.7,
						CFrame.new(gateX + sx * (2.5 + c * 4), 3 + r * 4.6, Z2 + 1),
						GOLD,
						Enum.Material.Metal
					),
					Enum.PartType.Ball
				)
			end
		end
		local lamp = Kit.Deco(
			m,
			"GateLamp",
			Vector3.new(1.6, 2.4, 1.6),
			CFrame.new(gateX + sx * (gateHalf + 4.5), 12, gz + 1.6),
			Color3.fromRGB(255, 170, 70),
			Enum.Material.Neon
		)
		light(lamp, 20, 1.2, Color3.fromRGB(255, 170, 90))
	end
	Kit.Box(
		m,
		"GateInfill",
		gateX - gateHalf,
		gateX + gateHalf,
		18,
		26,
		Z2 + 0.2,
		Z2 + 0.8,
		TEAL,
		Enum.Material.SmoothPlastic
	)
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(gateX, 35.8, Z2 + 1.9), Vector3.new(0, 0, 1)),
		46,
		5,
		Color3.fromRGB(110, 40, 40),
		"🐪 사막의 모험 DESERT VOYAGE",
		{ TextColor = Color3.fromRGB(255, 220, 140), Light = true, Font = Enum.Font.LuckiestGuy }
	)
	-- 정문 앞 야자수 + 항아리
	for _, x in { gateX - 30, gateX + 30, X1 + 12, X2 - 14 } do
		Kit.Tree(m, Vector3.new(x, 0, Z2 + 7), 1.1, "Palm")
	end
	for _, x in { gateX - 20, gateX + 20 } do
		Kit.Pot(m, Vector3.new(x, 0, Z2 + 4), TEAL)
	end
end

local function canal(m: Instance, spline: any)
	local water = Color3.fromRGB(46, 120, 176)
	for i = 0, math.floor(spline.Length / 3) - 1 do
		local a = spline:At(i * 3).Position
		local b = spline:At((i + 1) * 3).Position
		local w = Kit.Beam(
			m,
			"Canal",
			a + Vector3.new(0, -0.35, 0),
			b + Vector3.new(0, -0.35, 0),
			6,
			0.3,
			water,
			Enum.Material.Glass
		)
		w.Transparency = 0.15
		w.CanCollide = false
		-- 물길 가장자리 돌 (양쪽)
		local dir = (b - a) * Vector3.new(1, 0, 1)
		if dir.Magnitude > 0.1 then
			local side = Vector3.new(-dir.Unit.Z, 0, dir.Unit.X)
			for _, s in { -1, 1 } do
				local o = side * s * 3.4
				local e = Kit.Beam(
					m,
					"CanalEdge",
					a + o + Vector3.new(0, -0.3, 0),
					b + o + Vector3.new(0, -0.3, 0),
					0.8,
					0.8,
					SAND_DARK,
					Enum.Material.Sandstone
				)
				e.CanCollide = false
			end
		end
	end
end

local function dunesScene(m: Instance)
	-- 동쪽: 모래언덕·피라미드·큰 달·낙타 대열 실루엣
	for _, d in
		{
			Vector3.new(232, 0, -124),
			Vector3.new(236, 0, -150),
			Vector3.new(222, 0, -112),
			Vector3.new(258, 0, -96),
			Vector3.new(226, 0, -140),
		}
	do
		Kit.Shape(
			Kit.Deco(
				m,
				"Dune",
				Vector3.new(22, 8, 16),
				-- v13d: 가운데가 바닥(y 0)이면 아래 절반이 바닥판을 뚫고 아래층(B1) 천장에 혹처럼 튀어나왔음
				CFrame.new(d + Vector3.new(0, 2.4, 0)),
				Color3.fromRGB(222, 180, 110),
				Enum.Material.Sand
			),
			Enum.PartType.Ball
		)
	end
	Kit.Pyramid(m, Vector3.new(232, 0, -133), 18, 18, 16, Color3.fromRGB(214, 176, 110), Enum.Material.Sandstone)
	Kit.Pyramid(m, Vector3.new(214, 0, -116), 10, 10, 9, Color3.fromRGB(206, 168, 104), Enum.Material.Sandstone)
	local moon = Kit.Shape(
		Kit.Deco(
			m,
			"Moon",
			Vector3.new(10, 10, 10),
			CFrame.new(258, 30, -150),
			Color3.fromRGB(255, 244, 200),
			Enum.Material.Neon
		),
		Enum.PartType.Ball
	)
	light(moon, 40, 1.2, Color3.fromRGB(200, 210, 255))
	-- 낙타 (몸통·혹·목·머리·다리, 어두운 실루엣)
	for i, base in { Vector3.new(224, 8, -126), Vector3.new(232, 8.6, -124), Vector3.new(240, 7.6, -122) } do
		local c = Color3.fromRGB(70, 50, 40)
		local cf = CFrame.new(base) * CFrame.Angles(0, math.rad(-10 * i), 0)
		Kit.Deco(m, "CamelBody", Vector3.new(4, 1.8, 1.6), cf, c)
		Kit.Shape(Kit.Deco(m, "CamelHump", Vector3.new(2, 1.6, 1.4), cf * CFrame.new(0, 1.2, 0), c), Enum.PartType.Ball)
		Kit.Deco(
			m,
			"CamelNeck",
			Vector3.new(0.8, 2.6, 0.8),
			cf * CFrame.new(2.1, 1.2, 0) * CFrame.Angles(0, 0, math.rad(-25)),
			c
		)
		Kit.Deco(m, "CamelHead", Vector3.new(1.4, 0.8, 0.8), cf * CFrame.new(2.9, 2.5, 0), c)
		for _, lx in { -1.5, 1.5 } do
			Kit.Deco(m, "CamelLeg", Vector3.new(0.5, 2.8, 0.5), cf * CFrame.new(lx, -2, 0), c)
		end
	end
end

local function oasisScene(m: Instance)
	-- 북쪽 가운데: 오아시스 연못 + 야자수 + 바위 폭포
	local c = Vector3.new(178, 0, -178)
	local pond = Kit.Shape(
		Kit.Deco(
			m,
			"Pond",
			Vector3.new(0.4, 18, 18),
			CFrame.new(c + Vector3.new(0, 0.3, -6)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(60, 170, 190),
			Enum.Material.Glass
		),
		Enum.PartType.Cylinder
	)
	pond.Transparency = 0.1
	for _, o in { Vector3.new(-12, 0, -12), Vector3.new(12, 0, -14), Vector3.new(-10, 0, 6) } do
		Kit.Tree(m, c + o, 1.0, "Palm")
	end
	-- 폭포 (뒤 벽 앞 바위 + 반투명 물줄기)
	for k = 0, 4 do
		Kit.Shape(
			Kit.Deco(
				m,
				"FallRock",
				Vector3.new(8, 6, 6),
				CFrame.new(c + Vector3.new(-14 + k * 7, 3 + (k % 2) * 4, -18)),
				Color3.fromRGB(150, 116, 86),
				Enum.Material.Slate
			),
			Enum.PartType.Ball
		)
	end
	local fall = Kit.Deco(
		m,
		"Waterfall",
		Vector3.new(10, 18, 0.6),
		CFrame.new(c + Vector3.new(0, 9, -16)),
		Color3.fromRGB(170, 220, 255),
		Enum.Material.Glass
	)
	fall.Transparency = 0.35
	local glow = Kit.Deco(
		m,
		"FallGlow",
		Vector3.new(1, 1, 1),
		CFrame.new(c + Vector3.new(0, 4, -12)),
		Color3.fromRGB(120, 210, 255),
		Enum.Material.Neon
	)
	glow.Transparency = 1
	light(glow, 30, 1.4, Color3.fromRGB(120, 210, 255))
	-- 반딧불
	for _ = 1, 26 do
		local f = Kit.Deco(
			m,
			"Firefly",
			Vector3.one * 0.35,
			CFrame.new(c + Vector3.new(Kit.R(-16, 16), Kit.R(3, 14), Kit.R(-18, 6))),
			Color3.fromRGB(220, 255, 140),
			Enum.Material.Neon
		)
		f.CastShadow = false
	end
end

local function bazaarScene(m: Instance)
	-- 가운데(기둥 사이): 시장 천막 가게, 등불 줄, 양탄자, 항아리
	local colors = {
		Color3.fromRGB(196, 40, 56),
		Color3.fromRGB(240, 170, 40),
		Color3.fromRGB(40, 140, 150),
		Color3.fromRGB(130, 60, 150),
	}
	type Stall = { pos: Vector3, yaw: number }
	local stalls: { Stall } = {
		{ pos = Vector3.new(172, 0, -100), yaw = 0 },
		{ pos = Vector3.new(160, 0, -100), yaw = 0 },
		{ pos = Vector3.new(176, 0, -134), yaw = 180 },
		{ pos = Vector3.new(214, 0, -160), yaw = 90 },
		{ pos = Vector3.new(140, 0, -104), yaw = 0 },
		{ pos = Vector3.new(174, 0, -160), yaw = 0 },
	}
	for i, s in stalls do
		local cf = CFrame.new(s.pos) * CFrame.Angles(0, math.rad(s.yaw), 0)
		local col = colors[(i % #colors) + 1]
		Kit.Part(m, "StallCounter", Vector3.new(8, 3, 3), cf * CFrame.new(0, 1.5, 0), WOOD, Enum.Material.Wood)
		for _, sx in { -3.8, 3.8 } do
			Kit.Part(m, "StallPost", Vector3.new(0.4, 8, 0.4), cf * CFrame.new(sx, 4, 1.4), WOOD, Enum.Material.Wood)
		end
		Kit.Part(
			m,
			"StallCanopy",
			Vector3.new(9, 0.4, 5),
			cf * CFrame.new(0, 8.2, 0) * CFrame.Angles(math.rad(-14), 0, 0),
			col,
			Enum.Material.Fabric
		)
		-- 물건: 항아리·과일·천 두루마리
		for k = -1, 1 do
			Kit.Shape(
				Kit.Deco(
					m,
					"Goods",
					Vector3.one * 1.2,
					cf * CFrame.new(k * 2.4, 3.6, 0),
					colors[((i + k + 2) % #colors) + 1],
					Enum.Material.SmoothPlastic
				),
				Enum.PartType.Ball
			)
		end
		local lamp = Kit.Deco(
			m,
			"StallLamp",
			Vector3.new(0.9, 1.3, 0.9),
			cf * CFrame.new(0, 7, 1.8),
			Color3.fromRGB(255, 170, 70),
			Enum.Material.Neon
		)
		light(lamp, 14, 0.9, Color3.fromRGB(255, 170, 90))
		Kit.Part(
			m,
			"Rug",
			Vector3.new(6, 0.12, 4),
			cf * CFrame.new(0, 0.18, 4.5),
			col:Lerp(Color3.new(1, 1, 1), 0.2),
			Enum.Material.Fabric
		)
	end
	-- 등불 줄 (높이 14, 시장 위)
	Kit.LightString(m, Vector3.new(150, 16, -96), Vector3.new(220, 16, -110), 18, 2)
	Kit.LightString(m, Vector3.new(130, 16, -140), Vector3.new(200, 16, -160), 18, 2)
	Kit.Bunting(m, Vector3.new(140, 18, -120), Vector3.new(230, 18, -130), 22, 2)
end

local function treasureScene(m: Instance)
	-- 서쪽: 보물 동굴 (바위 아치 + 금 더미 + 보석 + 요술 램프 + 보라 연기)
	for z = -190, -96, 12 do
		Kit.Shape(
			Kit.Deco(
				m,
				"CaveRock",
				Vector3.new(12, 22, 12),
				CFrame.new(X1 + 7, 10, z), -- v13d: X1-1이면 반쯤 바깥 벽 밖으로 튀어나와 거대한 쿠키처럼 보였음
				Color3.fromRGB(110, 84, 70),
				Enum.Material.Slate
			),
			Enum.PartType.Ball
		)
	end
	for _, p in
		{ Vector3.new(118, 0, -170), Vector3.new(126, 0, -194), Vector3.new(118, 0, -100), Vector3.new(128, 0, -152) }
	do
		Kit.Shape(
			Kit.Deco(m, "GoldPile", Vector3.new(8, 4, 7), CFrame.new(p), GOLD, Enum.Material.Metal),
			Enum.PartType.Ball
		)
		for _ = 1, 4 do
			local gem = Kit.Deco(
				m,
				"Gem",
				Vector3.one * 0.9,
				CFrame.new(p + Vector3.new(Kit.R(-3, 3), Kit.R(1.4, 2.2), Kit.R(-2.5, 2.5)))
					* CFrame.Angles(0.6, 0.6, 0),
				Kit.Pick({
					Color3.fromRGB(255, 60, 90),
					Color3.fromRGB(60, 200, 255),
					Color3.fromRGB(80, 255, 140),
					Color3.fromRGB(200, 90, 255),
				}),
				Enum.Material.Neon
			)
			gem.CastShadow = false
		end
		local g = Kit.Deco(m, "GoldGlow", Vector3.one, CFrame.new(p + Vector3.new(0, 4, 0)), GOLD, Enum.Material.Neon)
		g.Transparency = 1
		light(g, 16, 1, Color3.fromRGB(255, 200, 100))
	end
	-- 보물 상자
	for _, p in { Vector3.new(124, 0, -132), Vector3.new(130, 0, -178) } do
		Kit.Part(m, "Chest", Vector3.new(4, 2.4, 2.6), CFrame.new(p + Vector3.new(0, 1.2, 0)), WOOD, Enum.Material.Wood)
		Kit.Part(
			m,
			"ChestLid",
			Vector3.new(4.1, 0.8, 2.7),
			CFrame.new(p + Vector3.new(0, 2.8, -0.6)) * CFrame.Angles(math.rad(-30), 0, 0),
			WOOD,
			Enum.Material.Wood
		)
		Kit.Part(
			m,
			"ChestGold",
			Vector3.new(3.6, 0.6, 2.2),
			CFrame.new(p + Vector3.new(0, 2.5, 0)),
			GOLD,
			Enum.Material.Neon
		)
	end
	-- 요술 램프 (큰 금 램프 + 보라 연기 구름 + 지니 실루엣)
	local lc = Vector3.new(130, 0, -118)
	Kit.Pillar(m, "LampStand", 3, 4, lc, SAND_DARK, Enum.Material.Sandstone, true)
	Kit.Shape(
		Kit.Part(
			m,
			"MagicLamp",
			Vector3.new(6, 2.6, 3.4),
			CFrame.new(lc + Vector3.new(0, 5.4, 0)),
			GOLD,
			Enum.Material.Metal
		),
		Enum.PartType.Ball
	)
	Kit.Part(
		m,
		"LampSpout",
		Vector3.new(3, 0.7, 0.7),
		CFrame.new(lc + Vector3.new(3.8, 6, 0)) * CFrame.Angles(0, 0, math.rad(20)),
		GOLD,
		Enum.Material.Metal
	)
	for k = 0, 7 do
		local smoke = Kit.Shape(
			Kit.Deco(
				m,
				"Smoke",
				Vector3.one * (3 + k * 0.7),
				CFrame.new(lc + Vector3.new(5 + math.sin(k) * 2, 7 + k * 1.8, math.cos(k) * 1.5)),
				Color3.fromRGB(150, 90, 230),
				Enum.Material.Neon
			),
			Enum.PartType.Ball
		)
		smoke.Transparency = 0.55
		smoke.CastShadow = false
	end
	local genie = Kit.Deco(
		m,
		"GenieGlow",
		Vector3.one,
		CFrame.new(lc + Vector3.new(6, 16, 0)),
		Color3.fromRGB(150, 90, 230),
		Enum.Material.Neon
	)
	genie.Transparency = 1
	light(genie, 30, 1.6, Color3.fromRGB(170, 110, 255))
end

local function interior(m: Instance)
	-- 바닥 (모래) + 밤하늘 천장 + 안쪽 벽 (짙은 남색, 위쪽 별)
	Kit.Box(m, "Floor", X1, X2, 0, 0.12, Z1, Z2, Color3.fromRGB(150, 116, 80), Enum.Material.Sand)
	Kit.Box(m, "Ceiling", X1, X2, H - 0.6, H, Z1, Z2, NIGHT, Enum.Material.SmoothPlastic)
	for _, w in
		{
			{ X1, X1 + 0.2, Z1, Z2 },
			{ X2 - 0.2, X2, Z1, Z2 },
			{ X1, X2, Z1, Z1 + 0.2 },
			{ X1, X2, Z2 - 0.2, Z2 },
		}
	do
		Kit.Box(m, "InnerSky", w[1], w[2], 12, H - 0.6, w[3], w[4], NIGHT, Enum.Material.SmoothPlastic)
		Kit.Box(m, "InnerDune", w[1], w[2], 0.1, 12, w[3], w[4], Color3.fromRGB(176, 134, 90), Enum.Material.Sand)
	end
	for _ = 1, 140 do
		local s = Kit.Deco(
			m,
			"Star",
			Vector3.one * Kit.R(0.25, 0.6),
			CFrame.new(Kit.R(X1 + 2, X2 - 2), H - 0.9, Kit.R(Z1 + 2, Z2 - 2)),
			Color3.fromRGB(255, 250, 220),
			Enum.Material.Neon
		)
		s.CastShadow = false
	end
	-- 돔 안쪽 기둥(돔 구조 기둥)을 사암 기둥처럼 감싸기
	for _, p in
		{ Vector3.new(114, 0, -150), Vector3.new(171, 0, -150), Vector3.new(228, 0, -150), Vector3.new(229.6, 0, -74) }
	do
		Kit.Pillar(m, "PalaceColumn", 4.2, H - 0.6, p, SAND, Enum.Material.Sandstone, true)
		Kit.Pillar(m, "PalaceColumnBand", 4.5, 1.4, p + Vector3.new(0, 10, 0), TEAL, Enum.Material.SmoothPlastic, true)
		Kit.Pillar(m, "PalaceColumnCap", 5.2, 2, p + Vector3.new(0, H - 2.6, 0), GOLD, Enum.Material.Metal, true)
	end
	-- 승강장 (물길 남쪽, 등불 + 차양)
	Kit.Box(m, "StationDeck", 108, 158, 0, 0.6, -76.5, -70, Color3.fromRGB(150, 104, 66), Enum.Material.WoodPlanks)
	Kit.Box(m, "StationRoof", 106, 160, 12, 12.6, -84, -66, Color3.fromRGB(196, 40, 56), Enum.Material.Fabric)
	for x = 108, 158, 10 do
		Kit.Box(m, "StationPost", x - 0.4, x + 0.4, 0.6, 12, -70.4, -69.6, GOLD, Enum.Material.Metal)
		local lamp = Kit.Deco(
			m,
			"StationLamp",
			Vector3.new(1, 1.4, 1),
			CFrame.new(x, 10.6, -72),
			Color3.fromRGB(255, 180, 90),
			Enum.Material.Neon
		)
		light(lamp, 14, 0.8, Color3.fromRGB(255, 180, 100))
	end
	dunesScene(m)
	oasisScene(m)
	bazaarScene(m)
	treasureScene(m)
end

-- 크리스마스·광장 장식 등 다른 단계가 궁전 안(닫힌 건물 안)에 놓은 것을 치움. 지운 개수를 돌려줌.
-- 구조물(기둥·바닥·벽·가게·놀이기구 폴더)은 건드리지 않고, 궁전 안에 중심이 있는 장식 모델은 통째로 지움.
local KEEP =
	{ Columns = true, Floors = true, Walls = true, Shops = true, Rides = true, Elevators = true, Escalators = true }
function DesertVoyage.ClearInside(root: Instance): number
	local inside = function(p: Vector3): boolean
		return p.X > X1 and p.X < X2 and p.Z > Z1 and p.Z < Z2 and p.Y > -0.5 and p.Y < H
	end
	local victims: { Instance } = {}
	local seen: { [Instance]: boolean } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and inside(d.Position) then
			local keep = false
			local top: Instance = d
			local a = d.Parent
			-- 지울 단위 = 처음 만나는 폴더(또는 DreamDome) 바로 아래까지의 가장 바깥 모델
			local stop = false
			while a and a ~= root do
				if KEEP[a.Name] then
					keep = true
					break
				end
				if a:IsA("Folder") or a.Name == "DreamDome" or a.Parent == root then
					stop = true
				end
				if not stop and a:IsA("Model") then
					top = a
				end
				a = a.Parent
			end
			if not keep and not seen[top] then
				local pos = if top:IsA("Model") then top:GetPivot().Position else d.Position
				-- v13d: 벽에 걸친 작은 장식 섬(사진 액자 + 트리·눈밭)은 중심이 밖이라 남아서 궁전 안에 반쯤 보였음
				--       → 크기 40 이하 장식 묶음은 일부만 안에 들어와도 지움
				local straddle = false
				if top:IsA("Model") then
					local _, size = top:GetBoundingBox()
					straddle = math.max(size.X, size.Z) <= 40
				end
				if inside(pos) or straddle then
					seen[top] = true
					table.insert(victims, top)
				end
			end
		end
	end
	for _, v in victims do
		v:Destroy()
	end
	return #victims
end

function DesertVoyage.Build(parent: Instance): Model
	local m = Kit.Model(parent, "DesertPalace")
	local def = RideDefs.Get("DesertBoat") :: RideDefs.RideDef
	exterior(m)
	interior(m)
	local spline = RideDefs.LocalSpline("DesertBoat")
	if spline then
		canal(m, spline)
	end
	local anchor = Kit.Invisible(m, "PromptAnchor", Vector3.new(1, 1, 1), CFrame.new(def.Prompt))
	anchor.CanCollide = false
	return m
end

return DesertVoyage
