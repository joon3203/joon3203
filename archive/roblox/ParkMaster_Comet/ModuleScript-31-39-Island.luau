--!strict
--[[
	Island — 야외존 "낭만 아일랜드": 호수 위 원형 섬.

	배치 (섬 중심 C = (0, 0, -400), 반지름 150, 남쪽 끝 = 다리 도착)
	  가운데 북쪽: 동화의 성 (오리지널 디자인: 크림색 벽 + 장밋빛 장식 + 청록 원뿔 지붕)
	  동쪽: 스카이 드롭 (자유낙하 타워, 높이 220) — E1은 구조물만, E2에서 운행
	  서쪽: 썬더 스윙 자리 / 남서: 파이럿 쉽 자리 (E3, 공사 가림막)
	  남동: 포토 테라스 (돔·타워가 보이는 사진 명당)
	  북쪽 물가: 불꽃놀이 무대 (E4)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Game.Config)
local Kit = require(script.Parent.Kit)

local Island = {}

local C = Config.Game.Map.Island.Center
local R = Config.Game.Map.Island.Radius
local TOP = 0.6 -- 섬 잔디 윗면
local PATH_TOP = 0.8

local CASTLE = C + Vector3.new(0, 0, -48)
-- 배치는 공식 가이드맵 기준: 자유낙하탑 북서, 대형 스윙 북쪽, 발사형 코스터·보라 돔 신전 동쪽, 회전 코스터 서쪽, 성 가운데
local DROP = C + Vector3.new(-86, 0, -52)
local SWING = C + Vector3.new(42, 0, -112)
local SHIP = C + Vector3.new(-100, 0, 48) -- 서쪽 회전 코스터 자리 (E3)
local TEMPLE = C + Vector3.new(98, 0, 6) -- 동쪽 신전 + 발사형 코스터 자리 (E3)
local TERRACE = C + Vector3.new(78, 0, 104)
local STAGE = C + Vector3.new(-44, 0, -128)

local ROOF = Color3.fromRGB(64, 150, 150)
local ROOF_DEEP = Color3.fromRGB(44, 116, 122)
local WALL = Color3.fromRGB(246, 236, 220)
local ROSE = Color3.fromRGB(226, 140, 160)

local function cylinderY(
	parent: Instance,
	name: string,
	radius: number,
	y1: number,
	y2: number,
	at: Vector3,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): BasePart
	return Kit.Part(
		parent,
		name,
		Vector3.new(y2 - y1, radius * 2, radius * 2),
		CFrame.new(at.X, (y1 + y2) / 2, at.Z) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		{ Shape = Enum.PartType.Cylinder, Collide = collide, Shadow = collide ~= false }
	)
end

local function base(parent: Instance)
	local folder = Kit.Folder(parent, "IslandBase")
	cylinderY(folder, "Rim", R + 2, -14, TOP - 0.3, C, Kit.C.Stone, Enum.Material.Limestone, true)
	cylinderY(folder, "Lawn", R, -14, TOP, C, Kit.C.Grass, Enum.Material.Grass, true)
	-- 둘레 길 (링)
	local ringR = R - 14
	local segs = 56
	for i = 0, segs - 1 do
		local a1 = i / segs * math.pi * 2
		local a2 = (i + 1) / segs * math.pi * 2
		local p1 = C + Vector3.new(math.cos(a1) * ringR, 0, math.sin(a1) * ringR)
		local p2 = C + Vector3.new(math.cos(a2) * ringR, 0, math.sin(a2) * ringR)
		local mid = (p1 + p2) / 2
		local len = (p2 - p1).Magnitude + 1.2
		Kit.Part(
			folder,
			"RingPath",
			Vector3.new(12, 0.4, len),
			CFrame.lookAt(mid, p2) + Vector3.new(0, PATH_TOP - 0.2, 0),
			Kit.C.Paving,
			Enum.Material.Pavement
		)
		if i % 4 == 0 then
			local out = C + Vector3.new(math.cos(a1) * (ringR + 7.5), TOP, math.sin(a1) * (ringR + 7.5))
			Kit.LampPost(folder, out, 11)
		end
	end
	-- 물가 난간
	for i = 0, segs - 1 do
		local a1 = i / segs * math.pi * 2
		local a2 = (i + 1) / segs * math.pi * 2
		local p1 = C + Vector3.new(math.cos(a1) * (R - 1), TOP, math.sin(a1) * (R - 1))
		local p2 = C + Vector3.new(math.cos(a2) * (R - 1), TOP, math.sin(a2) * (R - 1))
		-- 다리 도착 지점(남쪽)은 비움
		if not (((p1 + p2) / 2 - (C + Vector3.new(0, 0, R))).Magnitude < 14) then
			Kit.Fence(folder, p1, p2)
		end
	end
	-- 가운데 광장 + 남북 축 길 + 동서 길
	local plaza = Kit.Part(
		folder,
		"Plaza",
		Vector3.new(0.4, 76, 76),
		CFrame.new(C.X, PATH_TOP - 0.2, C.Z + 10) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.Paving,
		Enum.Material.Pavement,
		{
			Shape = Enum.PartType.Cylinder,
		}
	)
	plaza.Name = "Plaza"
	Kit.Shape(
		Kit.Deco(
			folder,
			"PlazaRing",
			Vector3.new(0.45, 60, 60),
			CFrame.new(C.X, PATH_TOP - 0.18, C.Z + 10) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.PavingDark,
			Enum.Material.Pavement
		),
		Enum.PartType.Cylinder
	)
	Kit.Shape(
		Kit.Deco(
			folder,
			"PlazaIn",
			Vector3.new(0.5, 56, 56),
			CFrame.new(C.X, PATH_TOP - 0.16, C.Z + 10) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.Paving,
			Enum.Material.Pavement
		),
		Enum.PartType.Cylinder
	)
	Kit.Part(
		folder,
		"AxisPath",
		Vector3.new(16, 0.4, R - 40),
		CFrame.new(C.X, PATH_TOP - 0.2, C.Z + 40 + (R - 40) / 2),
		Kit.C.Paving,
		Enum.Material.Pavement
	)
	Kit.Part(
		folder,
		"EastPath",
		Vector3.new(R - 50, 0.4, 12),
		CFrame.new(C.X + 30 + (R - 50) / 2, PATH_TOP - 0.2, C.Z + 16),
		Kit.C.Paving,
		Enum.Material.Pavement
	)
	Kit.Part(
		folder,
		"WestPath",
		Vector3.new(R - 50, 0.4, 12),
		CFrame.new(C.X - 30 - (R - 50) / 2, PATH_TOP - 0.2, C.Z + 12),
		Kit.C.Paving,
		Enum.Material.Pavement
	)
	-- 축 길 양옆 꽃길
	for z = C.Z + 50, C.Z + R - 20, 16 do
		for _, sx in { -12, 12 } do
			Kit.Planter(folder, Vector3.new(C.X + sx, TOP, z), 3, false)
		end
	end
	Kit.Fountain(folder, Vector3.new(C.X, PATH_TOP, C.Z + 18), 10)
	-- 나무 (구조물 피해서)
	Kit.Seed(909)
	local avoidAt = { CASTLE, DROP, SWING, SHIP, TERRACE, STAGE, C + Vector3.new(0, 0, 18), TEMPLE }
	local avoidR = { 62, 34, 34, 34, 26, 24, 44, 44 }
	local placed = 0
	for _ = 1, 400 do
		if placed >= 70 then
			break
		end
		local a = Kit.R(0, math.pi * 2)
		local d = Kit.R(30, R - 24)
		local p = C + Vector3.new(math.cos(a) * d, TOP, math.sin(a) * d)
		local ok = not (p.X < -20 and p.X > -124 and math.abs(p.Z-C.Z-12)<14) and math.abs(d - (R - 14)) > 9 and math.abs(p.X - C.X) > 12
		for k, at in avoidAt do
			if (Vector3.new(p.X, 0, p.Z) - Vector3.new(at.X, 0, at.Z)).Magnitude < avoidR[k] then
				ok = false
			end
		end
		if ok then
			Kit.Tree(folder, p, Kit.R(1.0, 1.6), Kit.Pick({ "Round", "Round", "Blossom", "Cone" }))
			placed += 1
		end
	end
end

------------------------------------------------------------------------
-- 동화의 성
------------------------------------------------------------------------

local function tower(parent: Instance, at: Vector3, radius: number, height: number, roofH: number)
	local y0 = at.Y
	cylinderY(parent, "Tower", radius, y0, y0 + height, at, WALL, Enum.Material.Plaster, true)
	-- 장밋빛 띠 + 창
	for y = y0 + 10, y0 + height - 6, 12 do
		local band = Kit.Deco(
			parent,
			"TowerBand",
			Vector3.new(0.8, radius * 2 + 0.4, radius * 2 + 0.4),
			CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, 0, math.rad(90)),
			ROSE
		) :: Part
		band.Shape = Enum.PartType.Cylinder
	end
	local windows = math.max(3, math.floor(radius))
	for i = 0, windows - 1 do
		local a = i / windows * math.pi * 2 + math.pi / windows
		for y = y0 + 16, y0 + height - 8, 12 do
			local p = Vector3.new(at.X + math.cos(a) * (radius + 0.05), y, at.Z + math.sin(a) * (radius + 0.05))
			local win = Kit.Deco(
				parent,
				"TowerWin",
				Vector3.new(1.6, 3.4, 0.3),
				CFrame.lookAt(p, p + Vector3.new(math.cos(a), 0, math.sin(a))),
				Color3.fromRGB(255, 220, 150),
				Enum.Material.Neon
			)
			win.Transparency = 0.2
		end
	end
	-- 처마 링 + 원뿔 지붕 + 금 장식 + 깃발
	local top = Vector3.new(at.X, y0 + height, at.Z)
	local eave = Kit.Deco(
		parent,
		"Eave",
		Vector3.new(1.4, radius * 2 + 2.6, radius * 2 + 2.6),
		CFrame.new(top) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.Gold,
		Enum.Material.Metal
	) :: Part
	eave.Shape = Enum.PartType.Cylinder
	Kit.Cone(parent, top + Vector3.new(0, 0.6, 0), radius + 1.4, roofH, 16, ROOF, Enum.Material.SmoothPlastic)
	local tip = top + Vector3.new(0, roofH + 0.6, 0)
	Kit.Pillar(parent, "Finial", 0.25, 5, tip - Vector3.new(0, 0.5, 0), Kit.C.Gold, Enum.Material.Metal, false)
	local ball = Kit.Deco(
		parent,
		"FinialBall",
		Vector3.new(1.1, 1.1, 1.1),
		CFrame.new(tip + Vector3.new(0, 1.4, 0)),
		Kit.C.Gold,
		Enum.Material.Metal
	) :: Part
	ball.Shape = Enum.PartType.Ball
	local flag = Kit.Deco(
		parent,
		"Pennant",
		Vector3.new(0.1, 1.6, 3),
		CFrame.new(tip + Vector3.new(0, 3.8, 1.5)),
		ROSE,
		Enum.Material.Fabric
	)
	local wedge = Instance.new("SpecialMesh")
	wedge.MeshType = Enum.MeshType.Wedge
	wedge.Parent = flag
end

local function crenellate(parent: Instance, from: Vector3, to: Vector3)
	local len = (to - from).Magnitude
	local cf = CFrame.lookAt((from + to) / 2, to)
	local n = math.floor(len / 3)
	for i = 0, n - 1 do
		if i % 2 == 0 then
			Kit.Deco(
				parent,
				"Merlon",
				Vector3.new(1.6, 2.2, 2.4),
				cf * CFrame.new(0, 1.1, -len / 2 + (i + 0.5) * len / n),
				WALL,
				Enum.Material.Plaster
			)
		end
	end
end

local function castle(parent: Instance)
	local m = Kit.Model(parent, "FairyCastle")
	m:SetAttribute("Park_Landmark", true)
	local c = CASTLE
	local terraceTop = TOP + 4
	-- 기단 + 앞 계단
	Kit.Box(
		m,
		"Terrace",
		c.X - 40,
		c.X + 40,
		TOP - 1,
		terraceTop,
		c.Z - 30,
		c.Z + 30,
		Kit.C.Stone,
		Enum.Material.Limestone
	)
	for i = 0, 7 do
		local h = terraceTop - i * 0.5
		Kit.Box(
			m,
			"Step",
			c.X - 14,
			c.X + 14,
			TOP - 1,
			h,
			c.Z + 30 + i * 1.2,
			c.Z + 31.2 + i * 1.2,
			Kit.C.Stone,
			Enum.Material.Limestone
		)
	end
	Kit.Fence(m, Vector3.new(c.X - 40, terraceTop, c.Z + 30), Vector3.new(c.X - 15, terraceTop, c.Z + 30))
	Kit.Fence(m, Vector3.new(c.X + 15, terraceTop, c.Z + 30), Vector3.new(c.X + 40, terraceTop, c.Z + 30))
	-- 본관
	local hx, hz, hh = 22, 15, 26
	local hy = terraceTop
	Kit.Box(m, "Hall", c.X - hx, c.X + hx, hy, hy + hh, c.Z - hz, c.Z + hz, WALL, Enum.Material.Plaster)
	Kit.Box(
		m,
		"HallBase",
		c.X - hx - 0.4,
		c.X + hx + 0.4,
		hy,
		hy + 3,
		c.Z - hz - 0.4,
		c.Z + hz + 0.4,
		Kit.C.Stone,
		Enum.Material.Limestone
	)
	Kit.Deco(m, "HallBand", Vector3.new(hx * 2 + 0.6, 1, hz * 2 + 0.6), CFrame.new(c.X, hy + hh - 4, c.Z), ROSE)
	crenellate(m, Vector3.new(c.X - hx, hy + hh, c.Z + hz), Vector3.new(c.X + hx, hy + hh, c.Z + hz))
	crenellate(m, Vector3.new(c.X - hx, hy + hh, c.Z - hz), Vector3.new(c.X + hx, hy + hh, c.Z - hz))
	crenellate(m, Vector3.new(c.X - hx, hy + hh, c.Z - hz), Vector3.new(c.X - hx, hy + hh, c.Z + hz))
	crenellate(m, Vector3.new(c.X + hx, hy + hh, c.Z - hz), Vector3.new(c.X + hx, hy + hh, c.Z + hz))
	-- 본관 지붕 (청록 박공) → 사각 피라미드 두 개로 대신
	Kit.Pyramid(m, Vector3.new(c.X - 9, hy + hh, c.Z), 16, 22, 14, ROOF_DEEP, Enum.Material.SmoothPlastic)
	Kit.Pyramid(m, Vector3.new(c.X + 9, hy + hh, c.Z), 16, 22, 14, ROOF_DEEP, Enum.Material.SmoothPlastic)
	-- 정면 아치 문 + 장미창
	local front = c.Z + hz + 0.1
	Kit.Deco(m, "Gate", Vector3.new(9, 13, 0.4), CFrame.new(c.X, hy + 6.5, front), Kit.C.DarkWood, Enum.Material.Wood)
	local arch = Kit.Deco(
		m,
		"GateArch",
		Vector3.new(0.4, 9, 9),
		CFrame.new(c.X, hy + 13, front) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, 0),
		Kit.C.DarkWood,
		Enum.Material.Wood
	) :: Part
	arch.Shape = Enum.PartType.Cylinder
	arch.CFrame = CFrame.new(c.X, hy + 13, front) * CFrame.Angles(0, math.rad(90), 0)
	Kit.Deco(
		m,
		"GateFrame",
		Vector3.new(11, 1, 0.8),
		CFrame.new(c.X, hy + 0.5, front + 0.2),
		Kit.C.Gold,
		Enum.Material.Metal
	)
	local rose = Kit.Deco(
		m,
		"RoseWindow",
		Vector3.new(0.4, 7, 7),
		CFrame.new(c.X, hy + 21, front) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(255, 160, 200),
		Enum.Material.Neon
	) :: Part
	rose.Shape = Enum.PartType.Cylinder
	rose.Transparency = 0.15
	local roseFrame = Kit.Deco(
		m,
		"RoseFrame",
		Vector3.new(0.3, 8.4, 8.4),
		CFrame.new(c.X, hy + 21, front - 0.1) * CFrame.Angles(0, math.rad(90), 0),
		Kit.C.Gold,
		Enum.Material.Metal
	) :: Part
	roseFrame.Shape = Enum.PartType.Cylinder
	-- 본관 창 (양옆)
	for _, sx in { -15, -8, 8, 15 } do
		local win = Kit.Deco(
			m,
			"HallWin",
			Vector3.new(2.6, 6, 0.3),
			CFrame.new(c.X + sx, hy + 12, front),
			Color3.fromRGB(255, 220, 150),
			Enum.Material.Neon
		)
		win.Transparency = 0.2
		Kit.Deco(
			m,
			"HallWinTop",
			Vector3.new(3.4, 0.6, 0.6),
			CFrame.new(c.X + sx, hy + 15.4, front + 0.1),
			Kit.C.Gold,
			Enum.Material.Metal
		)
		Kit.Deco(m, "Balcony", Vector3.new(4, 0.6, 2), CFrame.new(c.X + sx, hy + 8.6, front + 1), WALL)
	end
	-- 탑들: 가운데 큰 탑, 정문 양옆, 네 모서리, 뒤쪽 높은 탑
	tower(m, Vector3.new(c.X, hy + hh, c.Z - 2), 8, 34, 28)
	tower(m, Vector3.new(c.X, hy, c.Z - hz - 6), 6.5, 64, 22)
	for _, sx in { -1, 1 } do
		tower(m, Vector3.new(c.X + sx * 13, hy, c.Z + hz + 3), 5, 40, 16)
		tower(m, Vector3.new(c.X + sx * hx, hy, c.Z + hz), 4.2, 34, 13)
		tower(m, Vector3.new(c.X + sx * hx, hy, c.Z - hz), 4.6, 44, 15)
		tower(m, Vector3.new(c.X + sx * 32, hy, c.Z - 4), 5.6, 30, 15)
		-- 옆 탑과 본관을 잇는 성벽
		Kit.Box(
			m,
			"CurtainWall",
			math.min(c.X + sx * hx, c.X + sx * 32),
			math.max(c.X + sx * hx, c.X + sx * 32),
			hy,
			hy + 16,
			c.Z - 7,
			c.Z - 1,
			WALL,
			Enum.Material.Plaster
		)
		crenellate(m, Vector3.new(c.X + sx * hx, hy + 16, c.Z - 4), Vector3.new(c.X + sx * 30, hy + 16, c.Z - 4))
	end
	-- 밤 조명 (분홍·보라 업라이트)
	for _, p in
		{
			Vector3.new(c.X - 30, terraceTop + 0.5, c.Z + 26),
			Vector3.new(c.X + 30, terraceTop + 0.5, c.Z + 26),
			Vector3.new(c.X - 10, terraceTop + 0.5, c.Z + 26),
			Vector3.new(c.X + 10, terraceTop + 0.5, c.Z + 26),
		}
	do
		local lamp =
			Kit.Deco(m, "UpLight", Vector3.new(1.4, 0.6, 1.4), CFrame.new(p), Kit.C.MetalDark, Enum.Material.Metal)
		Kit.Spot(
			lamp,
			Enum.NormalId.Top,
			60,
			4,
			50,
			if p.X % 20 == 0 then Color3.fromRGB(255, 140, 200) else Color3.fromRGB(170, 130, 255)
		)
	end
	-- 성 앞 간판
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(c.X, terraceTop + 3, c.Z + 44), Vector3.new(0, 0, 1)),
		18,
		2.6,
		Color3.fromRGB(64, 150, 150),
		"동화의 성 · FAIRY CASTLE",
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
	Kit.Part(
		m,
		"SignPost",
		Vector3.new(1, 3, 1),
		CFrame.new(c.X - 8, terraceTop + 1.5 - 4, c.Z + 44.4),
		Kit.C.MetalDark,
		Enum.Material.Metal
	)
end

------------------------------------------------------------------------
-- 스카이 드롭 (구조물)
------------------------------------------------------------------------

local function dropTower(parent: Instance)
	local m = Kit.Model(parent, "SkyDrop")
	m:SetAttribute("Park_Ride", "SkyDrop")
	local p = DROP
	local H = 220
	local half = 5
	-- 바닥 원판 + 대기 줄 울타리
	cylinderY(m, "Pad", 22, TOP - 0.2, TOP + 0.6, p, Color3.fromRGB(70, 74, 90), Enum.Material.DiamondPlate, true)
	cylinderY(m, "PadRing", 23, TOP - 0.2, TOP + 0.4, p, Kit.C.Gold, Enum.Material.Metal, true)
	-- 기둥 4개 + 가새
	local corners = {
		Vector3.new(-half, 0, -half),
		Vector3.new(half, 0, -half),
		Vector3.new(half, 0, half),
		Vector3.new(-half, 0, half),
	}
	for _, cn in corners do
		Kit.Part(
			m,
			"Leg",
			Vector3.new(1.6, H, 1.6),
			CFrame.new(p + cn + Vector3.new(0, TOP + H / 2, 0)),
			Kit.C.Metal,
			Enum.Material.Metal
		)
	end
	local bay = 12
	for y = TOP + 6, TOP + H - bay, bay do
		for i = 1, 4 do
			local a, b = corners[i], corners[(i % 4) + 1]
			local pa = p + a + Vector3.new(0, y, 0)
			local pb = p + b + Vector3.new(0, y + bay, 0)
			Kit.Beam(m, "Brace", pa, pb, 0.5, 0.5, Kit.C.Metal, Enum.Material.Metal)
			Kit.Beam(
				m,
				"Ring",
				p + a + Vector3.new(0, y, 0),
				p + b + Vector3.new(0, y, 0),
				0.6,
				0.6,
				Kit.C.Metal,
				Enum.Material.Metal
			)
		end
	end
	-- 세로 LED (밤에 빛나는 4색)
	local ledColors = {
		Color3.fromRGB(255, 90, 140),
		Color3.fromRGB(120, 200, 255),
		Color3.fromRGB(255, 220, 90),
		Color3.fromRGB(170, 120, 255),
	}
	for i, cn in corners do
		local led = Kit.Deco(
			m,
			"Led",
			Vector3.new(0.4, H - 10, 0.4),
			CFrame.new(p + cn * 1.18 + Vector3.new(0, TOP + H / 2, 0)),
			ledColors[i],
			Enum.Material.Neon
		)
		led.Transparency = 0.15
	end
	-- 꼭대기 왕관 + 간판 + 비콘
	local top = p + Vector3.new(0, TOP + H, 0)
	Kit.Part(
		m,
		"Crown",
		Vector3.new(16, 8, 16),
		CFrame.new(top + Vector3.new(0, 4, 0)),
		Color3.fromRGB(40, 44, 70),
		Enum.Material.Metal
	)
	for k = 0, 3 do
		local a = k * math.pi / 2
		local face = CFrame.new(top + Vector3.new(0, 4, 0)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -8.1)
		local sign = Kit.Deco(m, "CrownSign", Vector3.new(15, 6, 0.2), face, Color3.fromRGB(20, 20, 40))
		Kit.Text(sign, "SKY DROP", {
			TextColor = Color3.fromRGB(255, 200, 90),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
			Face = Enum.NormalId.Back,
		})
	end
	Kit.Pyramid(m, top + Vector3.new(0, 8, 0), 16, 16, 10, Color3.fromRGB(226, 70, 90), Enum.Material.SmoothPlastic)
	Kit.Pillar(m, "Mast", 0.4, 16, top + Vector3.new(0, 17, 0), Kit.C.White, Enum.Material.Metal, false)
	local beacon = Kit.Deco(
		m,
		"Beacon",
		Vector3.new(2, 2, 2),
		CFrame.new(top + Vector3.new(0, 33, 0)),
		Color3.fromRGB(255, 70, 90),
		Enum.Material.Neon
	) :: Part
	beacon.Shape = Enum.PartType.Ball
	Kit.Light(beacon, 40, 2, Color3.fromRGB(255, 70, 90))
	-- 탑승 링 (16좌석, 바깥을 봄) — E2에서 움직임. 지금은 바닥에 정지
	local ring = Kit.Model(m, "Gondola")
	local ringY = TOP + 4
	local ringR = 10
	for i = 0, 15 do
		local a1 = i / 16 * math.pi * 2
		local a2 = (i + 1) / 16 * math.pi * 2
		local q1 = p + Vector3.new(math.cos(a1) * ringR, ringY, math.sin(a1) * ringR)
		local q2 = p + Vector3.new(math.cos(a2) * ringR, ringY, math.sin(a2) * ringR)
		Kit.Beam(ring, "RingFrame", q1, q2, 1.6, 1.2, Color3.fromRGB(40, 44, 70), Enum.Material.Metal)
		local am = (a1 + a2) / 2
		local seatPos = p + Vector3.new(math.cos(am) * (ringR + 1.2), ringY - 0.6, math.sin(am) * (ringR + 1.2))
		local outward = Vector3.new(math.cos(am), 0, math.sin(am))
		local seatCf = CFrame.lookAt(seatPos, seatPos + outward)
		Kit.Deco(ring, "SeatBack", Vector3.new(2, 3.6, 0.6), seatCf * CFrame.new(0, 1.4, 0.8), ledColors[(i % 4) + 1])
		Kit.Deco(
			ring,
			"SeatBase",
			Vector3.new(2, 0.6, 1.8),
			seatCf * CFrame.new(0, -0.3, 0),
			Color3.fromRGB(40, 44, 70)
		)
		Kit.Deco(
			ring,
			"Harness",
			Vector3.new(1.8, 2.6, 0.4),
			seatCf * CFrame.new(0, 1.4, -0.4) * CFrame.Angles(math.rad(-12), 0, 0),
			Color3.fromRGB(230, 232, 236),
			Enum.Material.Metal
		)
	end
	-- 입구 간판 + 울타리
	local signPos = p + Vector3.new(-26, TOP + 8, 14)
	Kit.SignBoard(
		m,
		Kit.Face(signPos, Vector3.new(-1, 0, 0.6)),
		14,
		3.4,
		Color3.fromRGB(226, 70, 90),
		"스카이 드롭 SKY DROP",
		{
			TextColor = Kit.C.White,
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
	Kit.Part(
		m,
		"SignLeg",
		Vector3.new(0.8, 7, 0.8),
		CFrame.new(signPos - Vector3.new(0, 5, 0)),
		Kit.C.MetalDark,
		Enum.Material.Metal
	)
	for i = 0, 11 do
		local a1 = i / 12 * math.pi * 2
		local a2 = (i + 1) / 12 * math.pi * 2
		if i ~= 6 then -- 서쪽 입구
			Kit.Fence(
				m,
				p + Vector3.new(math.cos(a1) * 25, TOP, math.sin(a1) * 25),
				p + Vector3.new(math.cos(a2) * 25, TOP, math.sin(a2) * 25)
			)
		end
	end
	local soon = Kit.Deco(
		m,
		"SoonSign",
		Vector3.new(8, 2, 0.2),
		Kit.Face(p + Vector3.new(-25.6, TOP + 3, 0), Vector3.new(-1, 0, 0)),
		Color3.fromRGB(250, 236, 246)
	)
	Kit.Text(soon, "곧 운행 · OPENING SOON", { TextColor = Color3.fromRGB(196, 40, 70) })
end

------------------------------------------------------------------------
-- 포토 테라스 · 불꽃놀이 무대 · 공사 자리
------------------------------------------------------------------------

local function terrace(parent: Instance)
	local m = Kit.Model(parent, "PhotoTerrace")
	m:SetAttribute("Park_Zone", "PhotoTerrace")
	local p = TERRACE
	local deckTop = TOP + 2
	Kit.Part(
		m,
		"Deck",
		Vector3.new(36, 2, 24),
		CFrame.new(p.X, deckTop - 1, p.Z),
		Color3.fromRGB(170, 124, 86),
		Enum.Material.WoodPlanks
	)
	for i = 0, 3 do
		Kit.Box(
			m,
			"Step",
			p.X - 6,
			p.X + 6,
			TOP - 0.5,
			TOP + 0.5 * (i + 1),
			p.Z - 12 - (4 - i) * 1.2,
			p.Z - 12 - (3 - i) * 1.2,
			Color3.fromRGB(170, 124, 86),
			Enum.Material.WoodPlanks
		)
	end
	-- 별 모양 액자 (사진 프레임)
	local frameC = Vector3.new(p.X, deckTop + 7, p.Z + 9)
	local pts: { Vector3 } = {}
	for i = 0, 10 do
		local a = math.pi / 2 + i * math.pi / 5
		local r = if i % 2 == 0 then 7 else 3.2
		table.insert(pts, frameC + Vector3.new(math.cos(a) * r, math.sin(a) * r, 0))
	end
	for i = 1, 10 do
		Kit.Beam(m, "StarFrame", pts[i], pts[i + 1], 0.7, 0.7, Color3.fromRGB(255, 210, 90), Enum.Material.Neon)
	end
	Kit.Part(
		m,
		"FramePost",
		Vector3.new(0.8, 4, 0.8),
		CFrame.new(frameC - Vector3.new(0, 5, 0)),
		Kit.C.Gold,
		Enum.Material.Metal
	)
	local label = Kit.Deco(
		m,
		"PhotoSign",
		Vector3.new(10, 1.6, 0.2),
		CFrame.new(frameC + Vector3.new(0, -8.6, 0.6)),
		Color3.fromRGB(46, 58, 104)
	)
	Kit.Text(label, "PHOTO ZONE 📸", { TextColor = Kit.C.White, Light = true, Face = Enum.NormalId.Back })
	Kit.Text(label, "PHOTO ZONE 📸", { TextColor = Kit.C.White, Light = true, Face = Enum.NormalId.Front })
	for _, sx in { -16, 16 } do
		Kit.LampPost(m, Vector3.new(p.X + sx, deckTop, p.Z - 10), 10)
	end
	Kit.Fence(m, Vector3.new(p.X - 18, deckTop, p.Z + 12), Vector3.new(p.X + 18, deckTop, p.Z + 12))
	Kit.Fence(m, Vector3.new(p.X + 18, deckTop, p.Z - 12), Vector3.new(p.X + 18, deckTop, p.Z + 12))
	Kit.Bench(m, Kit.Face(Vector3.new(p.X - 10, deckTop, p.Z + 6), Vector3.new(0, 0, -1)))
	Kit.Bench(m, Kit.Face(Vector3.new(p.X + 10, deckTop, p.Z + 6), Vector3.new(0, 0, -1)))
end

local function stage(parent: Instance)
	local m = Kit.Model(parent, "FireworksStage")
	local p = STAGE
	Kit.Part(
		m,
		"Stage",
		Vector3.new(44, 2, 16),
		CFrame.new(p.X, TOP + 1, p.Z),
		Color3.fromRGB(60, 62, 80),
		Enum.Material.DiamondPlate
	)
	for x = -20, 20, 8 do
		local mortar = Kit.Deco(
			m,
			"Mortar",
			Vector3.new(1.6, 2, 1.6),
			CFrame.new(p.X + x, TOP + 3, p.Z - 4),
			Color3.fromRGB(30, 30, 40),
			Enum.Material.Metal
		)
		mortar:SetAttribute("Park_FireworkMortar", true)
	end
	Kit.LightString(m, Vector3.new(p.X - 22, TOP + 9, p.Z + 8), Vector3.new(p.X + 22, TOP + 9, p.Z + 8), 30, 2)
	for _, sx in { -22, 22 } do
		Kit.Part(
			m,
			"StagePost",
			Vector3.new(1, 9, 1),
			CFrame.new(p.X + sx, TOP + 4.5, p.Z + 8),
			Kit.C.MetalDark,
			Enum.Material.Metal
		)
	end
end

local function comingSoon(parent: Instance, center: Vector3, w: number, d: number, title: string)
	local m = Kit.Model(parent, "ComingSoon")
	local hw, hd = w / 2, d / 2
	local corners = {
		center + Vector3.new(-hw, TOP, -hd),
		center + Vector3.new(hw, TOP, -hd),
		center + Vector3.new(hw, TOP, hd),
		center + Vector3.new(-hw, TOP, hd),
	}
	for i = 1, 4 do
		local a, b = corners[i], corners[(i % 4) + 1]
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt((a + b) / 2, b)
		Kit.Part(
			m,
			"Hoarding",
			Vector3.new(0.4, 8, len),
			cf * CFrame.new(0, 4, 0),
			Color3.fromRGB(240, 246, 250),
			Enum.Material.SmoothPlastic
		)
		Kit.Deco(
			m,
			"HoardingStripe",
			Vector3.new(0.5, 1, len),
			cf * CFrame.new(0, 7.2, 0),
			Color3.fromRGB(60, 120, 200)
		)
	end
	Kit.SignBoard(
		m,
		Kit.Face(center + Vector3.new(0, TOP + 11, hd + 0.6), Vector3.new(0, 0, 1)),
		math.min(w - 4, 22),
		3.6,
		Color3.fromRGB(60, 120, 200),
		title,
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
	-- 크레인 느낌 (높은 기둥 + 팔)
	local mast = center + Vector3.new(hw - 4, TOP, -hd + 4)
	Kit.Part(
		m,
		"CraneMast",
		Vector3.new(2, 46, 2),
		CFrame.new(mast + Vector3.new(0, 23, 0)),
		Color3.fromRGB(250, 200, 60),
		Enum.Material.Metal
	)
	Kit.Beam(
		m,
		"CraneJib",
		mast + Vector3.new(0, 45, 0),
		mast + Vector3.new(-w * 0.7, 45, d * 0.3),
		1.2,
		1.2,
		Color3.fromRGB(250, 200, 60),
		Enum.Material.Metal
	)
end

-- 동쪽 신전 (보라 돔 + 바위산): 발사형 코스터가 감고 돌 자리 (E3에서 레일)
local function temple(parent: Instance)
	local m = Kit.Model(parent, "LostTemple")
	local p = TEMPLE
	local sand = Color3.fromRGB(226, 200, 150)
	local rock = Color3.fromRGB(130, 104, 80)
	Kit.Part(
		m,
		"Base",
		Vector3.new(34, 4, 30),
		CFrame.new(p + Vector3.new(0, TOP + 2, 0)),
		sand,
		Enum.Material.Sandstone
	)
	Kit.Part(
		m,
		"Hall",
		Vector3.new(24, 14, 20),
		CFrame.new(p + Vector3.new(0, TOP + 11, 0)),
		sand,
		Enum.Material.Sandstone
	)
	for _, sx in { -10, -5, 0, 5, 10 } do
		Kit.Pillar(
			m,
			"Column",
			1,
			14,
			p + Vector3.new(sx, TOP + 4, -10.6),
			Color3.fromRGB(240, 220, 180),
			Enum.Material.Sandstone,
			true
		)
	end
	local dome = Kit.Shape(
		Kit.Deco(
			m,
			"Dome",
			Vector3.new(18, 16, 18),
			CFrame.new(p + Vector3.new(0, TOP + 18, 0)),
			Color3.fromRGB(110, 70, 170),
			Enum.Material.SmoothPlastic
		),
		Enum.PartType.Ball
	)
	dome.CastShadow = true
	Kit.Shape(
		Kit.Deco(
			m,
			"DomeRing",
			Vector3.new(1.2, 19, 19),
			CFrame.new(p + Vector3.new(0, TOP + 18, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.Gold,
			Enum.Material.Metal
		),
		Enum.PartType.Cylinder
	)
	Kit.Pillar(m, "Spire", 0.4, 6, p + Vector3.new(0, TOP + 25.5, 0), Kit.C.Gold, Enum.Material.Metal, false)
	local rockAt = { Vector3.new(14, 0, 12), Vector3.new(-14, 0, 13), Vector3.new(16, 0, -8) }
	local rockSize = { 12, 10, 9 }
	for ri, at in rockAt do
		local size = rockSize[ri]
		Kit.Part(
			m,
			"Rock",
			Vector3.new(size, size * 1.1, size),
			CFrame.new(p + at + Vector3.new(0, TOP + size * 0.5, 0)) * CFrame.Angles(0, math.rad(size * 7), 0),
			rock,
			Enum.Material.Rock
		)
	end
	Kit.SignBoard(
		m,
		Kit.Face(p + Vector3.new(0, TOP + 8, -16), Vector3.new(0, 0, -1)),
		16,
		2.6,
		Color3.fromRGB(70, 40, 100),
		"잃어버린 신전 · COMING SOON",
		{
			TextColor = Color3.fromRGB(255, 220, 140),
			Light = true,
		}
	)
end

local function cometPark(root: Model)
 local defs=require(ReplicatedStorage.Game.RideDefs)
 local m=Kit.Model(root,"CometSpin")
 local v=Vector3.new
 local navy=Color3.fromRGB(36,32,78)
 local pink=Color3.fromRGB(255,113,169)
 local cyan=Color3.fromRGB(84,225,226)
 local sun=Color3.fromRGB(255,215,127)
 local metal=Enum.Material.Metal
 local neon=Enum.Material.Neon
 local tau=math.pi*2
 local function disk(r:number,y:number,h:number,col:Color3,mat:Enum.Material)
  cylinderY(m,"Orbit",r,y,y+h,SHIP,col,mat,false)
 end
 disk(18,0.62,0.34,navy,metal)
 disk(17.6,0.96,0.09,cyan,neon)
 disk(17.3,1.05,0.09,navy,metal)
 disk(6,1.14,0.6,pink,neon)
 disk(5.6,1.74,0.6,navy,metal)
 disk(2,2.34,10,navy,metal)
 for h=3,12,3 do disk(2.14,h,0.22,sun,neon) end
 local planet=SHIP+v(0,15,0)
 local orb=Kit.Deco(m,"Venus",v(8,8,8),CFrame.new(planet),pink,neon)
 Kit.Shape(orb,Enum.PartType.Ball)
 Kit.Light(orb,25,1.5,pink)
 local function ring(a:number):Vector3
  return planet+v(7*math.cos(a),2.8*math.sin(a),6*math.sin(a))
 end
 for i=0,23 do
  Kit.Beam(m,"Halo",ring(tau*i/24),ring(tau*(i+1)/24),0.3,0.3,sun,neon,false)
  local a=tau*i/24
  local pt=SHIP+v(17.9*math.cos(a),1,17.9*math.sin(a))
  local nxt=SHIP+v(17.9*math.cos(a+tau/24),1,17.9*math.sin(a+tau/24))
  Kit.Beam(m,"Rail",pt+v(0,3,0),nxt+v(0,3,0),0.24,0.24,sun,metal,false)
  Kit.Part(m,"Picket",v(0.32,3,0.32),CFrame.new(pt+v(0,1.5,0)),navy,metal)
  local bulb=Kit.Deco(m,"Pearl",v(0.65,0.65,0.65),CFrame.new(pt+v(0,3.22,0)),i%2==0 and pink or cyan,neon)
  Kit.Shape(bulb,Enum.PartType.Ball)
 end
 local block=cylinderY(m,"RideBlock",17.9,0.6,17,SHIP,navy,nil,true)
 block.Transparency=1
 block:SetAttribute("Park_RideBlock",true)
 for i=0,63 do
  local a=defs.CometTrack(tau*i/64)
  local b=defs.CometTrack(tau*(i+1)/64)
  Kit.Beam(m,"Track",a,b,1.15,0.55,Kit.C.Gold,metal,false)
  Kit.Beam(m,"Ribbon",a-v(0,0.26,0),b-v(0,0.26,0),1.25,0.2,cyan,neon,false)
  if i%4==0 then
   Kit.Beam(m,"Strut",v(a.X,1,a.Z),a,0.62,0.62,Kit.C.Gold,metal,false)
  end
 end
 Kit.Part(m,"Landing",v(46,0.21,15),CFrame.new(SHIP+v(5,0.695,-25)),Kit.C.Paving,Enum.Material.Pavement)
 local origin=SHIP+v(25,0.8,-25)
 local gate=Config.Game.Map.Spawn+v(-15,0.15,-3)
 local function stop(at:Vector3,dir:Vector3,title:string,to:Vector3,look:Vector3)
  local base=Kit.Face(at,dir)
  local kiosk=Kit.Model(root,"StarExpress",true)
  local post=Kit.Part(kiosk,"Express",v(1,7,1),base*CFrame.new(0,3.5,0),navy,metal)
  Kit.SignBoard(kiosk,base*CFrame.new(0,7,0),12,2.6,navy,title,{Light=true,TextColor=sun})
  local jewel=Kit.Deco(kiosk,"Beacon",v(1.5,1.5,1.5),base*CFrame.new(0,4,-0.6),cyan,neon)
  Kit.Shape(jewel,Enum.PartType.Ball)
  Kit.Light(jewel,12,1,cyan)
  local prompt=Instance.new("ProximityPrompt")
  prompt.ActionText="이동 / Travel"
  prompt.ObjectText=title
  prompt.MaxActivationDistance=11
  prompt.HoldDuration=0.35
  prompt.RequiresLineOfSight=false
  prompt.Parent=post
  prompt.Triggered:Connect(function(player:Player)
   local char=player.Character
   local hrp=char and char:FindFirstChild("HumanoidRootPart")
   local hum=char and char:FindFirstChildOfClass("Humanoid")
   if not char or not hrp or not hrp:IsA("BasePart") or hrp.Anchored or not hum or hum.Health<=0 or hum.Sit then return end
   if (hrp.Position-post.Position).Magnitude>14 or player:GetAttribute("Park_Ride") or player:GetAttribute("Park_Bumper") or player:GetAttribute("Park_QueueRide") then return end
   char:PivotTo(CFrame.lookAt(to,to+look))
  end)
 end
 stop(gate,v(1,0,0.6),"코멧 스핀  •  COMET",SHIP+v(0,4,-36),v(0,0,1))
 stop(origin,v(0,0,-1),"정문  •  MAIN GATE",Config.Game.Map.Spawn+v(0,4,0),v(0,0,-1))
 Kit.SignBoard(m,Kit.Face(SHIP+v(0,12,-18),v(0,0,-1)),19,3.4,navy,"COMET  ✦  SPIN",{Light=true,TextColor=sun})
 for side=-1,1,2 do
  Kit.Part(m,"Marquee",v(0.5,12,0.5),CFrame.new(SHIP+v(9*side,6.6,-18)),Kit.C.Gold,metal)
 end
end

function Island.Build(parent: Instance): Model
	local root = Kit.Model(parent, "RomanceIsland")
	Kit.Seed(5151)
	base(root)
	castle(root)
	dropTower(root)
	terrace(root)
	stage(root)
	comingSoon(root, SWING, 44, 40, "썬더 스윙 · COMING SOON")
	cometPark(root)
	temple(root)
	-- 섬 입구 환영 아치
	local gate = Kit.Model(root, "IslandGate")
	local gz = C.Z + R - 10
	for _, sx in { -10, 10 } do
		Kit.Part(
			gate,
			"Post",
			Vector3.new(2, 16, 2),
			CFrame.new(C.X + sx, TOP + 8, gz),
			Kit.C.White,
			Enum.Material.Marble
		)
		Kit.Cone(gate, Vector3.new(C.X + sx, TOP + 16, gz), 1.8, 4, 8, ROOF, Enum.Material.SmoothPlastic)
	end
	Kit.SignBoard(
		gate,
		Kit.Face(Vector3.new(C.X, TOP + 13.5, gz + 0.6), Vector3.new(0, 0, 1)),
		18,
		3,
		Color3.fromRGB(64, 150, 150),
		"낭만 아일랜드 ROMANCE ISLAND",
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
	Kit.LightString(gate, Vector3.new(C.X - 10, TOP + 15.5, gz), Vector3.new(C.X + 10, TOP + 15.5, gz), 12, 1)
	return root
end

return Island
