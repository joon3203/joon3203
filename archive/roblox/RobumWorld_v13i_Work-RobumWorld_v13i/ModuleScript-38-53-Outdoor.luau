--!strict
-- v13f: 서쪽 수변에 관람차 선착장을 연결한다.
--[[
	Outdoor — 돔 바깥: 땅, 정문 광장(매표소·게이트·분수·스폰), 호수(Terrain 물), 호숫가 산책로, 구름다리, 스카이라인.

	좌표: Config.Game.Map
	  호수 X -420..420, Z -150..-640, 수면 약 Y -4
	  섬 중심 (0, 0, -400) 반지름 150 → 섬 남쪽 끝 Z -250
	  다리: 돔 북문(Z -120) → 산책로(Z -150) → 섬(Z -250)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Game.Config)
local Kit = require(script.Parent.Kit)

local Outdoor = {}

local M = Config.Game.Map
local L = M.Lake
local ISLAND = M.Island
local DOME = M.Dome

local function ground(parent: Instance)
	local folder = Kit.Folder(parent, "Ground")
	local grass = Kit.C.Grass
	-- 호수를 뺀 네 덩어리 (윗면 Y 0)
	-- 돔 아래(지하 1층 자리)는 비워 둔다
	local dx, dz = DOME.HalfX + 2, DOME.HalfZ + 2
	Kit.Box(folder, "GroundSouth", -1100, 1100, -40, 0, dz, 1100, grass, Enum.Material.Grass)
	Kit.Box(folder, "GroundMidW", -1100, -dx, -40, 0, L.Z1, dz, grass, Enum.Material.Grass)
	Kit.Box(folder, "GroundMidE", dx, 1100, -40, 0, L.Z1, dz, grass, Enum.Material.Grass)
	Kit.Box(folder, "GroundMidN", -dx, dx, -40, 0, L.Z1, -dz, grass, Enum.Material.Grass)
	Kit.Box(folder, "GroundNorth", -1100, 1100, -40, 0, -1300, L.Z2, grass, Enum.Material.Grass)
	Kit.Box(folder, "GroundWest", -1100, L.X1, -40, 0, L.Z2, L.Z1, grass, Enum.Material.Grass)
	Kit.Box(folder, "GroundEast", L.X2, 1100, -40, 0, L.Z2, L.Z1, grass, Enum.Material.Grass)
	-- 호숫가 석축 (물 쪽 면)
	local wallC = Kit.C.Stone
	Kit.Box(folder, "Embank", L.X1, L.X2, -12, 0.4, L.Z1, L.Z1 - 1.2, wallC, Enum.Material.Limestone)
	Kit.Box(folder, "Embank", L.X1, L.X2, -12, 0.4, L.Z2 + 1.2, L.Z2, wallC, Enum.Material.Limestone)
	Kit.Box(folder, "Embank", L.X1, L.X1 + 1.2, -12, 0.4, L.Z2, L.Z1, wallC, Enum.Material.Limestone)
	Kit.Box(folder, "Embank", L.X2 - 1.2, L.X2, -12, 0.4, L.Z2, L.Z1, wallC, Enum.Material.Limestone)
	-- 호수 바닥 (얕은 곳에서 떨어져도 헤엄쳐 나올 수 있게) + Terrain 물
	Kit.Box(folder, "LakeBed", L.X1, L.X2, -24, -20, L.Z2, L.Z1, Color3.fromRGB(70, 80, 60), Enum.Material.Mud)
	local terrain = workspace.Terrain
	-- Terrain은 4스터드 격자라 요청한 윗면보다 ~2 높게 차오른다 (게임 D Studio 확인) → 2 낮게 요청
	local top = L.WaterTop - 2
	local bottom = -20
	terrain:FillBlock(
		-- v12: 바깥 구역은 지은 뒤 GroundLift가 통째로 올림 → Terrain 물은 미리 그만큼 높여 채움
		CFrame.new((L.X1 + L.X2) / 2, (top + bottom) / 2 + Kit.TerrainLift, (L.Z1 + L.Z2) / 2),
		Vector3.new(L.X2 - L.X1 - 2, top - bottom, math.abs(L.Z1 - L.Z2) - 2),
		Enum.Material.Water
	)
	terrain.WaterColor = Color3.fromRGB(60, 130, 160)
	terrain.WaterTransparency = 0.6
	terrain.WaterReflectance = 0.6
	terrain.WaterWaveSize = 0.08
	terrain.WaterWaveSpeed = 6
end

------------------------------------------------------------------------
-- v8 정문 (실제 테마파크 정문 구성 참고: 양옆 탑 + 가운데 성곽 다리 + 큰 로고 간판 + 전구 장식 + 꽃 카펫.
-- 모양·이름·로고는 전부 오리지널)
------------------------------------------------------------------------

local GATE_PINK = Color3.fromRGB(252, 206, 220)
local GATE_ROSE = Color3.fromRGB(226, 84, 128)
local GATE_BLUE = Color3.fromRGB(70, 110, 196)
local GATE_CREAM = Color3.fromRGB(252, 242, 226)
local BULB_WARM = Color3.fromRGB(255, 226, 160)

local function stripedCone(parent: Instance, center: Vector3, radius: number, height: number, a: Color3, b: Color3)
	local apex = center + Vector3.new(0, height, 0)
	local sides = 16
	for i = 0, sides - 1 do
		local a1 = (i / sides) * math.pi * 2
		local a2 = ((i + 1) / sides) * math.pi * 2
		local p1 = center + Vector3.new(math.cos(a1) * radius, 0, math.sin(a1) * radius)
		local p2 = center + Vector3.new(math.cos(a2) * radius, 0, math.sin(a2) * radius)
		Kit.Triangle(parent, p1, p2, apex, if i % 2 == 0 then a else b, Enum.Material.SmoothPlastic, 0.3)
	end
	return apex
end

local function bulbs(parent: Instance, from: Vector3, to: Vector3, step: number, lightEvery: number?)
	local n = math.max(1, math.floor((to - from).Magnitude / step))
	for i = 0, n do
		local p = from:Lerp(to, i / n)
		local b = Kit.Deco(
			parent,
			"Bulb",
			Vector3.new(0.6, 0.6, 0.6),
			CFrame.new(p),
			if i % 2 == 0 then BULB_WARM else Color3.fromRGB(255, 160, 200),
			Enum.Material.Neon
		) :: Part
		b.Shape = Enum.PartType.Ball
		if lightEvery and i % lightEvery == 0 then
			Kit.Light(b, 12, 0.6, BULB_WARM)
		end
	end
end

local function pennant(parent: Instance, top: Vector3, color: Color3)
	Kit.Pillar(parent, "FlagPole", 0.12, 5, top, Kit.C.Gold, Enum.Material.Metal, false)
	Kit.Part(
		parent,
		"Pennant",
		Vector3.new(0.15, 1.6, 3.2),
		CFrame.new(top + Vector3.new(1.6, 4.1, 0)) * CFrame.Angles(0, math.rad(90), 0),
		color,
		Enum.Material.Fabric,
		{ Class = "WedgePart", Collide = false, Shadow = false }
	)
end

local function gateTower(parent: Instance, base: Vector3, roofA: Color3, roofB: Color3)
	local m = Kit.Model(parent, "GateTower", true)
	local r, h = 6.5, 30
	-- 돌 받침 + 몸통
	Kit.Part(
		m,
		"TowerBase",
		Vector3.new(3, r * 2 + 1.6, r * 2 + 1.6),
		CFrame.new(base + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.Stone,
		Enum.Material.Cobblestone,
		{ Shape = Enum.PartType.Cylinder }
	)
	Kit.Part(
		m,
		"TowerBody",
		Vector3.new(h, r * 2, r * 2),
		CFrame.new(base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		GATE_PINK,
		Enum.Material.Plaster,
		{ Shape = Enum.PartType.Cylinder }
	)
	-- 금색 띠 2줄
	for _, y in { 10, 20 } do
		Kit.Deco(
			m,
			"TowerBand",
			Vector3.new(0.6, r * 2 + 0.3, r * 2 + 0.3),
			CFrame.new(base + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.Gold,
			Enum.Material.Metal
		)
	end
	-- 아치 창 (밤에 따뜻하게 빛남): 정면(+Z)과 양옆
	for _, ang in { -50, 0, 50 } do
		local dir = CFrame.Angles(0, math.rad(ang), 0) * Vector3.new(0, 0, 1)
		for _, y in { 14.5, 24.5 } do
			local cf = CFrame.lookAt(
				base + Vector3.new(0, y, 0) + dir * (r - 0.05),
				base + Vector3.new(0, y, 0) + dir * (r + 5)
			)
			local win = Kit.Deco(m, "TowerWindow", Vector3.new(1.8, 3, 0.3), cf, BULB_WARM, Enum.Material.Neon)
			win.Transparency = 0.15
			local arch = Kit.Shape(
				Kit.Deco(
					m,
					"WindowArch",
					Vector3.new(0.3, 1.8, 1.8),
					cf * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, math.rad(90), 0),
					BULB_WARM,
					Enum.Material.Neon
				),
				Enum.PartType.Cylinder
			)
			arch.Transparency = 0.15
			Kit.Deco(
				m,
				"Sill",
				Vector3.new(2.4, 0.3, 0.8),
				cf * CFrame.new(0, -1.6, -0.3),
				Kit.C.White,
				Enum.Material.Marble
			)
		end
	end
	-- 성가퀴 (꼭대기 톱니)
	Kit.Part(
		m,
		"TowerCrown",
		Vector3.new(1.4, r * 2 + 1.4, r * 2 + 1.4),
		CFrame.new(base + Vector3.new(0, h + 0.7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		GATE_CREAM,
		Enum.Material.Marble,
		{ Shape = Enum.PartType.Cylinder }
	)
	for i = 0, 13 do
		local a = i / 14 * math.pi * 2
		local p = base + Vector3.new(math.cos(a) * (r + 0.3), h + 2.1, math.sin(a) * (r + 0.3))
		Kit.Deco(
			m,
			"Merlon",
			Vector3.new(1.4, 1.4, 1),
			CFrame.lookAt(p, Vector3.new(base.X, p.Y, base.Z)),
			GATE_CREAM,
			Enum.Material.Marble
		)
	end
	-- 줄무늬 원뿔 지붕 + 금 구슬 + 깃발
	local apex = stripedCone(m, base + Vector3.new(0, h + 2.8, 0), r + 1.2, 15, roofA, roofB)
	local orb = Kit.Shape(
		Kit.Deco(
			m,
			"Finial",
			Vector3.new(1.4, 1.4, 1.4),
			CFrame.new(apex + Vector3.new(0, 0.4, 0)),
			Kit.C.Gold,
			Enum.Material.Metal
		),
		Enum.PartType.Ball
	)
	pennant(m, orb.Position + Vector3.new(0, 0.5, 0), GATE_ROSE)
	-- 지붕 아래 전구 링
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		local b = Kit.Shape(
			Kit.Deco(
				m,
				"Bulb",
				Vector3.new(0.55, 0.55, 0.55),
				CFrame.new(base + Vector3.new(math.cos(a) * (r + 1.1), h + 2.6, math.sin(a) * (r + 1.1))),
				if i % 2 == 0 then BULB_WARM else Color3.fromRGB(255, 160, 200),
				Enum.Material.Neon
			),
			Enum.PartType.Ball
		)
		if i % 8 == 0 then
			Kit.Light(b, 16, 0.7, BULB_WARM)
		end
	end
end

local function grandGate(parent: Instance, gz: number)
	local m = Kit.Model(parent, "GrandGate")
	gateTower(m, Vector3.new(-42, 0.15, gz), GATE_BLUE, Kit.C.White)
	gateTower(m, Vector3.new(42, 0.15, gz), GATE_ROSE, Kit.C.White)
	-- 성곽 다리 (아래로 개찰구를 지나간다: 바닥~17은 비어 있음)
	local y0, y1 = 17, 26
	Kit.Part(
		m,
		"Bridge",
		Vector3.new(72, y1 - y0, 6),
		CFrame.new(0, (y0 + y1) / 2, gz),
		GATE_CREAM,
		Enum.Material.Marble
	)
	Kit.Deco(
		m,
		"BridgeStripe",
		Vector3.new(72.2, 1.4, 6.2),
		CFrame.new(0, y0 + 1.6, gz),
		GATE_PINK,
		Enum.Material.SmoothPlastic
	)
	Kit.Deco(m, "BridgeGold", Vector3.new(72.3, 0.4, 6.3), CFrame.new(0, y1 - 0.3, gz), Kit.C.Gold, Enum.Material.Metal)
	for x = -34, 34, 4 do
		Kit.Deco(m, "Merlon", Vector3.new(2, 1.6, 6), CFrame.new(x, y1 + 0.8, gz), GATE_CREAM, Enum.Material.Marble)
	end
	-- 다리 받침: 가느다란 금 기둥 4개 (사이로 지나감)
	for _, x in { -33, -12, 12, 33 } do
		Kit.Pillar(m, "BridgeColumn", 0.9, y0, Vector3.new(x, 0.15, gz), GATE_CREAM, Enum.Material.Marble, true)
		Kit.Deco(
			m,
			"ColumnCap",
			Vector3.new(2.6, 0.8, 2.6),
			CFrame.new(x, y0 - 0.4, gz),
			Kit.C.Gold,
			Enum.Material.Metal
		)
	end
	-- 다리 아래 물결 가랜드 (가운데가 아치처럼 보이게)
	for i = 0, 24 do
		local t = i / 24
		local x = -33 + 66 * t
		local sag = math.sin(t * math.pi * 3) ^ 2 * 2.2
		local b = Kit.Shape(
			Kit.Deco(
				m,
				"Garland",
				Vector3.new(1.2, 1.2, 1.2),
				CFrame.new(x, y0 - 0.6 - sag, gz + 2.6),
				Kit.C.Leaf,
				Enum.Material.Grass
			),
			Enum.PartType.Ball
		)
		b.CastShadow = false
		if i % 2 == 0 then
			Kit.Shape(
				Kit.Deco(
					m,
					"GarlandFlower",
					Vector3.new(0.8, 0.8, 0.8),
					CFrame.new(x, y0 - 0.6 - sag, gz + 3.2),
					if i % 4 == 0 then GATE_ROSE else Kit.C.White
				),
				Enum.PartType.Ball
			)
		end
	end
	-- 전구 테두리 (다리 위/아래 모서리, 앞뒤)
	for _, dz in { 3.2, -3.2 } do
		bulbs(m, Vector3.new(-36, y0 + 0.2, gz + dz), Vector3.new(36, y0 + 0.2, gz + dz), 2, 6)
		bulbs(m, Vector3.new(-36, y1 - 0.1, gz + dz), Vector3.new(36, y1 - 0.1, gz + dz), 2)
	end
	-- 가운데 박공 + 원형 로고 간판
	Kit.Triangle(
		m,
		Vector3.new(-18, y1, gz + 1),
		Vector3.new(18, y1, gz + 1),
		Vector3.new(0, y1 + 13, gz + 1),
		GATE_PINK,
		Enum.Material.Plaster,
		2
	)
	bulbs(m, Vector3.new(-18, y1 + 0.3, gz + 2.3), Vector3.new(0, y1 + 13.3, gz + 2.3), 1.8, 5)
	bulbs(m, Vector3.new(18, y1 + 0.3, gz + 2.3), Vector3.new(0, y1 + 13.3, gz + 2.3), 1.8, 5)
	local disc = Kit.Part(
		m,
		"LogoDisc",
		Vector3.new(1.2, 15, 15),
		CFrame.new(0, y1 + 3.6, gz + 3) * CFrame.Angles(0, math.rad(90), 0),
		Kit.C.Gold,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder, Collide = false }
	)
	disc.CastShadow = false
	local face = Kit.Part(
		m,
		"LogoFace",
		Vector3.new(1.3, 13.6, 13.6),
		CFrame.new(0, y1 + 3.6, gz + 3.05) * CFrame.Angles(0, math.rad(90), 0),
		GATE_ROSE,
		Enum.Material.SmoothPlastic,
		{ Shape = Enum.PartType.Cylinder, Collide = false }
	)
	face.CastShadow = false
	-- 글자는 원판 앞에 얇은 투명판으로 (원기둥 면에 SurfaceGui를 붙이면 찌그러짐)
	local label = Kit.Deco(m, "LogoText", Vector3.new(11, 5.2, 0.1), CFrame.new(0, y1 + 4.4, gz + 3.8), Kit.C.White)
	label.Transparency = 1
	Kit.Text(label, "로범월드", {
		Face = Enum.NormalId.Back,
		Font = Enum.Font.GothamBlack,
		TextColor = Color3.fromRGB(255, 248, 230),
		Stroke = Color3.fromRGB(140, 30, 70),
		Light = true,
		Pixels = 18, -- TextScaled는 100px까지만 커져서 스터드당 픽셀을 낮춰야 글자가 크게 나옴
	})
	local sub = Kit.Deco(m, "LogoSub", Vector3.new(10, 1.8, 0.1), CFrame.new(0, y1 + 0.6, gz + 3.8), Kit.C.White)
	sub.Transparency = 1
	Kit.Text(sub, "ROBUM WORLD", {
		Face = Enum.NormalId.Back,
		Font = Enum.Font.FredokaOne,
		TextColor = Color3.fromRGB(255, 226, 150),
		Light = true,
		Pixels = 60,
	})
	-- 하트 + 왕관 장식 (원판 위)
	local crown = CFrame.new(0, y1 + 12.2, gz + 3)
	for i = -2, 2 do
		local tip = Kit.Shape(
			Kit.Deco(
				m,
				"CrownTip",
				Vector3.new(0.9, 0.9, 0.9),
				crown * CFrame.new(i * 1.3, 1.6 - math.abs(i) * 0.4, 0),
				Kit.C.Gold,
				Enum.Material.Metal
			),
			Enum.PartType.Ball
		)
		tip.CastShadow = false
	end
	Kit.Deco(m, "CrownBand", Vector3.new(6.4, 1.2, 0.8), crown, Kit.C.Gold, Enum.Material.Metal)
	local heart = Kit.Shape(
		Kit.Deco(m, "Heart", Vector3.new(1.6, 1.6, 1.6), crown * CFrame.new(0, 0.1, 0.5), GATE_ROSE, Enum.Material.Neon),
		Enum.PartType.Ball
	)
	Kit.Light(heart, 18, 0.9, Color3.fromRGB(255, 150, 190))
	-- 풍선 다발 (박공 양옆)
	local rng = Random.new(262)
	for _, sx in { -1, 1 } do
		local anchor = Vector3.new(sx * 24, y1 + 1.6, gz + 1)
		for _ = 1, 9 do
			local p = anchor + Vector3.new(rng:NextNumber(-2.6, 2.6), rng:NextNumber(3.5, 8), rng:NextNumber(-1.4, 1.4))
			Kit.Rod(m, "String", anchor, p - Vector3.new(0, 1, 0), 0.04, Kit.C.White, Enum.Material.SmoothPlastic)
			local bl = Kit.Shape(
				Kit.Deco(
					m,
					"Balloon",
					Vector3.new(2, 2.4, 2),
					CFrame.new(p),
					Kit.C.Bright[rng:NextInteger(1, #Kit.C.Bright)],
					Enum.Material.Glass
				),
				Enum.PartType.Ball
			)
			bl.Transparency = 0.06
		end
	end
	-- 다리 앞 세로 배너 4장 (머리 위로 걸림)
	for i, x in { -27, -19, 19, 27 } do
		local col = if i % 2 == 0 then Color3.fromRGB(150, 190, 245) else Color3.fromRGB(255, 170, 200)
		Kit.Deco(
			m,
			"BannerRod",
			Vector3.new(4.6, 0.25, 0.25),
			CFrame.new(x, y0 - 0.4, gz + 3.4),
			Kit.C.Gold,
			Enum.Material.Metal
		)
		Kit.Deco(
			m,
			"Banner",
			Vector3.new(3.6, 5.4, 0.15),
			CFrame.new(x, y0 - 3.4, gz + 3.4),
			col,
			Enum.Material.SmoothPlastic
		)
		Kit.Deco(
			m,
			"BannerHem",
			Vector3.new(3.7, 0.35, 0.2),
			CFrame.new(x, y0 - 6.1, gz + 3.4),
			Kit.C.Gold,
			Enum.Material.Metal
		)
		for k = -1, 1 do
			local tassel = Kit.Shape(
				Kit.Deco(
					m,
					"Tassel",
					Vector3.new(0.5, 0.5, 0.5),
					CFrame.new(x + k * 1.2, y0 - 6.6, gz + 3.4),
					Kit.C.Gold,
					Enum.Material.Metal
				),
				Enum.PartType.Ball
			)
			tassel.CastShadow = false
		end
		local star = Kit.Shape(
			Kit.Deco(
				m,
				"BannerStar",
				Vector3.new(1.6, 1.6, 0.2),
				CFrame.new(x, y0 - 2.8, gz + 3.5),
				Kit.C.White,
				Enum.Material.Neon
			),
			Enum.PartType.Ball
		)
		star.CastShadow = false
	end
	-- 탑 앞 꽃 카펫 (무지개 줄)
	local stripes = {
		Color3.fromRGB(255, 120, 160),
		Color3.fromRGB(255, 196, 90),
		Color3.fromRGB(255, 244, 150),
		Color3.fromRGB(150, 220, 130),
		Color3.fromRGB(130, 190, 255),
		Color3.fromRGB(196, 150, 255),
	}
	for _, sx in { -1, 1 } do
		local cx = sx * 42
		Kit.Part(
			m,
			"CarpetRim",
			Vector3.new(16, 0.9, 13),
			CFrame.new(cx, 0.6, gz + 15),
			Kit.C.White,
			Enum.Material.Marble
		)
		for k, col in stripes do
			Kit.Deco(
				m,
				"FlowerStripe",
				Vector3.new(14.4, 0.7, 1.8),
				CFrame.new(cx, 1.3, gz + 9.9 + k * 1.75),
				col,
				Enum.Material.Grass
			)
		end
		for k = 0, 9 do
			local b = Kit.Shape(
				Kit.Deco(
					m,
					"Bloom",
					Vector3.new(0.9, 0.9, 0.9),
					CFrame.new(cx - 6.3 + k * 1.4, 1.8, gz + 21.2),
					stripes[(k % #stripes) + 1]
				),
				Enum.PartType.Ball
			)
			b.CastShadow = false
		end
	end
end

-- 회전목마 지붕 모양 원형 매표소
local function ticketKiosk(parent: Instance, at: Vector3, side: number)
	local m = Kit.Model(parent, "TicketBooth", true)
	local r = 5.2
	Kit.Part(
		m,
		"Booth",
		Vector3.new(9, r * 2, r * 2),
		CFrame.new(at + Vector3.new(0, 4.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		GATE_CREAM,
		Enum.Material.Plaster,
		{ Shape = Enum.PartType.Cylinder }
	)
	Kit.Deco(
		m,
		"BoothBand",
		Vector3.new(0.8, r * 2 + 0.3, r * 2 + 0.3),
		CFrame.new(at + Vector3.new(0, 9.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.Gold,
		Enum.Material.Metal
	)
	local apex =
		stripedCone(m, at + Vector3.new(0, 9.6, 0), r + 1.6, 6, if side < 0 then GATE_BLUE else GATE_ROSE, Kit.C.White)
	local orb = Kit.Shape(
		Kit.Deco(
			m,
			"Finial",
			Vector3.new(1.2, 1.2, 1.2),
			CFrame.new(apex + Vector3.new(0, 0.3, 0)),
			Kit.C.Gold,
			Enum.Material.Metal
		),
		Enum.PartType.Ball
	)
	pennant(m, orb.Position + Vector3.new(0, 0.4, 0), if side < 0 then GATE_ROSE else GATE_BLUE)
	-- 스캘럽 처마 전구
	for i = 0, 19 do
		local a = i / 20 * math.pi * 2
		Kit.Shape(
			Kit.Deco(
				m,
				"Bulb",
				Vector3.new(0.5, 0.5, 0.5),
				CFrame.new(at + Vector3.new(math.cos(a) * (r + 1.5), 9.4, math.sin(a) * (r + 1.5))),
				BULB_WARM,
				Enum.Material.Neon
			),
			Enum.PartType.Ball
		)
	end
	-- 매표 창 (정면 +Z, 손님 쪽)
	local cf = CFrame.lookAt(at + Vector3.new(0, 4.6, r - 0.1), at + Vector3.new(0, 4.6, r + 5))
	local win = Kit.Deco(m, "BoothWin", Vector3.new(4.2, 3, 0.3), cf, BULB_WARM, Enum.Material.Neon)
	win.Transparency = 0.3
	Kit.Light(win, 14, 0.8)
	Kit.Deco(m, "Counter", Vector3.new(5, 0.4, 1.4), cf * CFrame.new(0, -1.7, -0.6), Kit.C.Gold, Enum.Material.Metal)
	local sign = Kit.Deco(m, "TicketSign", Vector3.new(6, 1.4, 0.3), cf * CFrame.new(0, 2.6, -0.4), GATE_ROSE)
	Kit.Text(
		sign,
		"TICKETS · 매표소",
		{ Face = Enum.NormalId.Back, Font = Enum.Font.GothamBold, TextColor = Kit.C.White, Light = true, Pixels = 50 }
	)
end

local function entrancePlaza(parent: Instance)
	local folder = Kit.Folder(parent, "EntrancePlaza")
	local z0 = DOME.HalfZ
	-- 포장 광장
	Kit.Box(folder, "Plaza", -150, 150, -0.6, 0.15, z0, z0 + 200, Kit.C.Paving, Enum.Material.Pavement)
	-- 무늬 원
	for i, r in { 60, 46, 32 } do
		local disk = Kit.Deco(
			folder,
			"PlazaRing",
			Vector3.new(0.05 + i * 0.01, r * 2, r * 2),
			CFrame.new(0, 0.18 + i * 0.01, z0 + 110) * CFrame.Angles(0, 0, math.rad(90)),
			if i % 2 == 1 then Kit.C.PavingDark else Kit.C.Paving,
			Enum.Material.Pavement
		) :: Part
		disk.Shape = Enum.PartType.Cylinder
	end
	Kit.Fountain(folder, Vector3.new(0, 0.15, z0 + 110), 14)
	-- 스폰
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "ParkSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(20, 0.4, 12)
	spawn.CFrame = Kit.Face(M.Spawn + Vector3.new(0, 0.3, 0), Vector3.new(0, 0, -1))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = folder
	-- 매표소 + 게이트 (Z0+62) — v8: 동화 성문 스타일 정문 (원형 탑 2개 + 성곽 다리 + 하트 원형 간판)
	local gz = z0 + 62
	grandGate(folder, gz)
	for _, side in { -1, 1 } do
		ticketKiosk(folder, Vector3.new(side * 58, 0.15, gz + 2), side)
	end
	-- 개찰구 (지나갈 수 있는 틈)
	for x = -30, 30, 6 do
		local post = Kit.Model(folder, "Turnstile", true)
		Kit.Part(post, "Post", Vector3.new(1.4, 3.6, 4), CFrame.new(x, 1.8, gz), Kit.C.Metal, Enum.Material.Metal)
		local top = Kit.Deco(
			post,
			"PostLight",
			Vector3.new(1.2, 0.3, 1.2),
			CFrame.new(x, 3.75, gz - 1.2),
			Color3.fromRGB(90, 230, 140),
			Enum.Material.Neon
		)
		top.CastShadow = false
	end
	-- 가로수 길 + 가로등
	for z = z0 + 20, z0 + 190, 24 do
		for _, x in { -70, 70 } do
			Kit.Planter(folder, Vector3.new(x, 0.15, z), 4, true, if z % 48 == 0 then "Blossom" else "Round")
		end
		for _, x in { -40, 40 } do
			if math.abs(z - gz) > 8 then
				Kit.LampPost(folder, Vector3.new(x, 0.15, z), 13, true)
			end
		end
	end
	for _, x in { -100, 100 } do
		for z = z0 + 30, z0 + 180, 30 do
			Kit.Bench(folder, Kit.Face(Vector3.new(x, 0.15, z), Vector3.new(-math.sign(x), 0, 0)))
		end
	end
	-- 정문 앞 꽃 장식 글자판
	for _, sx in { -1, 1 } do
		Kit.Planter(folder, Vector3.new(sx * 30, 0.15, z0 + 16), 6, false)
	end
end

-- 호숫가 산책로 (돔 북쪽 Z -120 ~ -150, 동서로 길게) + 호수 둘레 길
local function promenade(parent: Instance)
	local folder = Kit.Folder(parent, "Promenade")
	Kit.Box(folder, "Walk", -420, 420, -0.6, 0.2, L.Z1, -DOME.HalfZ, Kit.C.Paving, Enum.Material.Pavement)
	-- 호수 쪽 난간 (다리 입구 비움)
	Kit.Fence(folder, Vector3.new(L.X1 + 2, 0.2, L.Z1 + 0.8), Vector3.new(-169.7, 0.2, L.Z1 + 0.8))
	Kit.Fence(folder, Vector3.new(-134.3,0.2,L.Z1+0.8), Vector3.new(-14,0.2,L.Z1+0.8))
	Kit.Fence(folder, Vector3.new(14, 0.2, L.Z1 + 0.8), Vector3.new(L.X2 - 2, 0.2, L.Z1 + 0.8))
	for x = -400, 400, 32 do
		if math.abs(x) > 20 and math.abs(x+152)>18 then
			Kit.LampPost(folder, Vector3.new(x, 0.2, L.Z1 + 3), 12)
		end
	end
	for x = -380, 380, 64 do
		if math.abs(x) > 40 then
			Kit.Bench(folder, Kit.Face(Vector3.new(x, 0.2, L.Z1 + 7), Vector3.new(0, 0, -1)))
			Kit.Trash(folder, Vector3.new(x + 5, 0.2, L.Z1 + 7.5))
		end
	end
	-- 호수 동·서·북 둘레 길 (풀밭 위 포장길) + 나무
	Kit.Box(folder, "WalkWest", L.X1 - 24, L.X1, -0.6, 0.15, L.Z2 - 24, L.Z1, Kit.C.Paving, Enum.Material.Pavement)
	Kit.Box(folder, "WalkEast", L.X2, L.X2 + 24, -0.6, 0.15, L.Z2 - 24, L.Z1, Kit.C.Paving, Enum.Material.Pavement)
	Kit.Box(
		folder,
		"WalkNorth",
		L.X1 - 24,
		L.X2 + 24,
		-0.6,
		0.15,
		L.Z2 - 24,
		L.Z2,
		Kit.C.Paving,
		Enum.Material.Pavement
	)
	for z = L.Z1 - 20, L.Z2, -40 do
		for _, x in { L.X1 - 34, L.X2 + 34 } do
			Kit.Tree(folder, Vector3.new(x, 0, z), Kit.R(1.1, 1.5), if (z // 40) % 2 == 0 then "Blossom" else "Round")
		end
		Kit.LampPost(folder, Vector3.new(L.X1 - 4, 0.15, z), 12)
		Kit.LampPost(folder, Vector3.new(L.X2 + 4, 0.15, z), 12)
	end
	for x = L.X1, L.X2, 40 do
		Kit.Tree(folder, Vector3.new(x, 0, L.Z2 - 34), Kit.R(1.1, 1.5), "Round")
	end
	Kit.Fence(folder, Vector3.new(L.X1 - 0.8, 0.15, L.Z1), Vector3.new(L.X1 - 0.8, 0.15, L.Z2))
	Kit.Fence(folder, Vector3.new(L.X2 + 0.8, 0.15, L.Z1), Vector3.new(L.X2 + 0.8, 0.15, L.Z2))
	Kit.Fence(folder, Vector3.new(L.X1, 0.15, L.Z2 - 0.8), Vector3.new(L.X2, 0.15, L.Z2 - 0.8))
end

-- 구름다리: 산책로(Z -150) → 섬 남쪽 끝(Z -250). 가운데가 살짝 솟은 아치
local function bridge(parent: Instance)
	local m = Kit.Model(parent, "CloudBridge")
	local zA, zB = L.Z1 + 2, ISLAND.Center.Z + ISLAND.Radius - 4
	local width = 20
	local segs = 20
	local peak = 7
	local pts: { Vector3 } = {}
	for i = 0, segs do
		local t = i / segs
		local z = zA + (zB - zA) * t
		local y = 0.2 + math.sin(t * math.pi) * peak
		table.insert(pts, Vector3.new(0, y, z))
	end
	for i = 1, segs do
		local a, b = pts[i], pts[i + 1]
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt(mid, b)
		Kit.Part(
			m,
			"Deck",
			Vector3.new(width, 1.4, len + 0.3),
			cf * CFrame.new(0, -0.7, 0),
			Color3.fromRGB(176, 130, 92),
			Enum.Material.WoodPlanks
		)
		Kit.Deco(
			m,
			"Edge",
			Vector3.new(width + 1.2, 1.6, len + 0.3),
			cf * CFrame.new(0, -1.6, 0),
			Kit.C.White,
			Enum.Material.Marble
		)
		for _, sx in { -1, 1 } do
			local ra = a + Vector3.new(sx * (width / 2 - 0.4), 0, 0)
			local rb = b + Vector3.new(sx * (width / 2 - 0.4), 0, 0)
			Kit.Fence(m, ra, rb)
		end
	end
	-- 아치 교각 (물 위로 보이는 반원)
	for _, t in { 0.25, 0.5, 0.75 } do
		local z = zA + (zB - zA) * t
		local y = 0.2 + math.sin(t * math.pi) * peak
		for _, sx in { -1, 1 } do
			Kit.Part(
				m,
				"Pier",
				Vector3.new(3, y + 14, 3),
				CFrame.new(sx * (width / 2 - 1), (y - 14) / 2, z),
				Kit.C.White,
				Enum.Material.Marble
			)
		end
	end
	-- 다리 가로등 + 전구줄
	for i = 0, segs, 4 do
		local p = pts[i + 1]
		for _, sx in { -1, 1 } do
			Kit.LampPost(m, p + Vector3.new(sx * (width / 2 - 1), 0, 0), 10)
		end
	end
	for i = 1, segs, 4 do
		local a = pts[i]
		local b = pts[math.min(i + 4, segs + 1)]
		for _, sx in { -1, 1 } do
			Kit.LightString(
				m,
				a + Vector3.new(sx * (width / 2 - 1), 10.5, 0),
				b + Vector3.new(sx * (width / 2 - 1), 10.5, 0),
				10,
				1.5
			)
		end
	end
	-- 다리 입구 간판
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(0, 14, zA + 1), Vector3.new(0, 0, 1)),
		22,
		3,
		Color3.fromRGB(46, 90, 170),
		"구름다리 → 로범 아일랜드",
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
	for _, sx in { -12, 12 } do
		Kit.Part(m, "GatePost", Vector3.new(2.4, 16, 2.4), CFrame.new(sx, 8, zA + 1), Kit.C.White, Enum.Material.Marble)
	end
	Kit.Part(m, "GateBeam", Vector3.new(26, 1.6, 1.6), CFrame.new(0, 16.4, zA + 1), Kit.C.Gold, Enum.Material.Metal)
end

-- 스카이라인: 호수 동쪽 초고층 타워 + 먼 도시
local function skyline(parent: Instance)
	local folder = Kit.Folder(parent, "Skyline")
	-- 초고층 타워 (오리지널 디자인: 원통 단을 쌓고 위로 갈수록 가늘어짐 + 세로 은색 핀 + 왕관형 꼭대기)
	local tower = Kit.Model(folder, "StarTower")
	local base = Vector3.new(620, 0, -330)
	local y = 0
	local r = 46
	local glass = Color3.fromRGB(150, 180, 210)
	for _ = 1, 11 do
		local h = 50
		Kit.Part(
			tower,
			"Tier",
			Vector3.new(h, r * 2, r * 2),
			CFrame.new(base + Vector3.new(0, y + h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			glass,
			Enum.Material.Glass,
			{
				Shape = Enum.PartType.Cylinder,
				Reflect = 0.25,
			}
		)
		local band = Kit.Deco(
			tower,
			"Band",
			Vector3.new(1.2, r * 2 + 1, r * 2 + 1),
			CFrame.new(base + Vector3.new(0, y + h, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(230, 236, 246),
			Enum.Material.Neon
		) :: Part
		band.Shape = Enum.PartType.Cylinder
		band.Transparency = 0.25
		y += h
		r *= 0.9
	end
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local p1 = base + Vector3.new(math.cos(a) * 47, 0, math.sin(a) * 47)
		local p2 = base + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
		Kit.Beam(tower, "Fin", p1, p2, 2, 2, Color3.fromRGB(226, 230, 238), Enum.Material.Metal)
	end
	-- 왕관 꼭대기
	local crownBase = base + Vector3.new(0, y, 0)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local p = crownBase + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		Kit.Beam(
			tower,
			"Crown",
			p,
			crownBase + Vector3.new(math.cos(a) * r * 0.4, 40, math.sin(a) * r * 0.4),
			1.4,
			1.4,
			Kit.C.White,
			Enum.Material.Metal
		)
	end
	local beacon = Kit.Deco(
		tower,
		"Beacon",
		Vector3.new(4, 4, 4),
		CFrame.new(crownBase + Vector3.new(0, 44, 0)),
		Color3.fromRGB(255, 80, 100),
		Enum.Material.Neon
	) :: Part
	beacon.Shape = Enum.PartType.Ball
	Kit.Pillar(tower, "Spire", 0.8, 40, crownBase + Vector3.new(0, 40, 0), Kit.C.White, Enum.Material.Metal, false)
	tower:SetAttribute("Park_Landmark", true)

	-- 먼 도시 (단순 상자 + 창문 띠)
	Kit.Seed(77)
	local function cityBlock(cx: number, cz: number)
		local w = Kit.R(30, 70)
		local d = Kit.R(30, 70)
		local h = Kit.R(60, 240)
		local col = Color3.fromRGB(Kit.I(120, 170), Kit.I(130, 175), Kit.I(150, 190))
		Kit.Part(
			folder,
			"Building",
			Vector3.new(w, h, d),
			CFrame.new(cx, h / 2, cz),
			col,
			Enum.Material.Concrete,
			{ Shadow = false, Collide = false }
		)
		for yy = 16, h - 8, 22 do
			local strip = Kit.Deco(
				folder,
				"WinStrip",
				Vector3.new(w + 0.4, 3, d + 0.4),
				CFrame.new(cx, yy, cz),
				Color3.fromRGB(255, 230, 170),
				Enum.Material.Neon
			)
			strip.Transparency = 0.55
		end
	end
	for i = 1, 70 do
		local a = Kit.R(-math.pi * 0.95, math.pi * 0.05) -- 북쪽 반원 위주 (호수 너머)
		local dist = Kit.R(820, 1050)
		local cx, cz = math.cos(a) * dist, math.sin(a) * dist - 300
		if i % 5 ~= 0 or math.abs(cx - 620) > 120 then
			cityBlock(cx, cz)
		end
	end
	for _ = 1, 30 do
		local a = Kit.R(math.pi * 0.1, math.pi * 0.9) -- 남쪽 (입구 뒤)
		local dist = Kit.R(700, 950)
		cityBlock(math.cos(a) * dist, math.sin(a) * dist + 200)
	end
end

-- v13f: 물가의 기존 보행로와 서쪽 선착장을 잇는다. 정면 하차 통로와 일반 줄은 분리한다.
local function auroraPier(parent: Instance)
	local m = Kit.Model(parent,"AuroraPier")
	local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
	local ink = Color3.fromRGB(28,51,79)
	local brass = Color3.fromRGB(207,156,80)
	local ice = Color3.fromRGB(132,234,236)
	local warm = Color3.fromRGB(255,218,145)
	local metal, glow = Enum.Material.Metal, Enum.Material.Neon
	local function rod(a: Vector3, b: Vector3, w: number, col: Color3, mat: Enum.Material)
		Kit.Beam(m,"PierBeam",a,b,w,w,col,mat,false)
	end
	Kit.Part(m,"Boardwalk",v(36,1.6,42),cf(-152,-0.35,-251),Color3.fromRGB(148,103,76),Enum.Material.WoodPlanks)
	Kit.Part(m,"Deck",v(68,1.6,40),cf(-152,-0.35,-292),ink,Enum.Material.DiamondPlate)
	local center = v(-152,70,-292)
	for side = -1, 1, 2 do
		local x = -152+side*17.7
		Kit.Fence(m,v(x,0.45,-231),v(x,0.45,-272))
		Kit.Fence(m,v(x,0.45,-272),v(-152+side*33.6,0.45,-272))
		Kit.Fence(m,v(-152+side*33.6,0.45,-272),v(-152+side*33.6,0.45,-311.6))
		rod(v(x,0.5,-231),v(x,0.5,-272),0.24,ice,glow)
		for i = 0, 3 do
			local p = v(x,0.45,-235-i*11)
			Kit.LampPost(m,p,10)
			Kit.Part(m,"Piling",v(1.4,11,1.4),cf(p-v(0,5.5,0)),ink,metal)
			if i<3 then Kit.LightString(m,p+v(0,9,0),p+v(0,9,-11),6,1.65) end
		end
		for s = -1, 1, 2 do
			local foot = center+v(27*s,-69.55,12*side)
			local head = center+v(0,0,9*side)
			rod(foot,head,3.2,ink,metal)
			rod(foot+v(0,0,1.68*side),head+v(0,0,1.68*side),0.36,warm,glow)
			Kit.Part(m,"Foundation",v(7,10,7),cf(foot-v(0,2,0)),brass,metal)
		end
		local function disc(radius: number, offset: number, tint: Color3, mat: Enum.Material)
			Kit.Shape(Kit.Deco(m,"Medallion",v(0.7,radius*2,radius*2),cf(center+v(0,0,side*offset))*rot(0,math.pi/2,0),tint,mat),Enum.PartType.Cylinder)
		end
		disc(9,11.1,brass,metal)
		disc(8.3,11.65,ice,glow)
		disc(7.6,12.1,ink,metal)
		for k = 0, 3 do
			local a = k*math.pi/4
			local d = v(math.cos(a),math.sin(a),0)*(if k%2==0 then 6.1 else 3.7)
			local p = center+v(0,0,side*12.65)
			rod(p-d,p+d,0.67,warm,glow)
		end
	end
	Kit.Fence(m,v(-185.6,0.45,-311.6),v(-118.4,0.45,-311.6))
	Kit.Fence(m,v(-169.7,0.45,-281),v(-134.3,0.45,-281))
	rod(center-v(0,0,11),center+v(0,0,11),4.8,brass,metal)
	for _, x in { -162,-142 } do
		Kit.Part(m,"Pavilion",v(1,13,1),cf(x,6.95,-273),ink,metal)
	end
	Kit.Deco(m,"Canopy",v(23,0.7,10),cf(-152,13.65,-273),ink,metal)
	Kit.Deco(m,"Trim",v(23.1,0.3,10.1),cf(-152,13.19,-273),warm,glow)
	local board = Kit.SignBoard(m,Kit.Face(v(-152,11.3,-268),v(0,0,1)),19,3.2,ink,"",{TextColor=warm,Font=Enum.Font.GothamBold,Light=true})
	local title = board:FindFirstChildWhichIsA("TextLabel",true)
	if title then title.Name="Wheel_Name" end
end

function Outdoor.Build(parent: Instance): Model
	local root = Kit.Model(parent, "Outdoor")
	Kit.Seed(4242)
	ground(root)
	entrancePlaza(root)
	promenade(root)
	bridge(root)
	auroraPier(root)
	skyline(root)
	return root
end

return Outdoor
