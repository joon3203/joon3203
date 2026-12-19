--!strict
--[[
	Hall — 1층 큰 홀의 "풍성함" (v6, 2026-12-04 레퍼런스 사진 기준)

	  Pit      : 가운데 링크 구덩이 테두리 (모서리 깎은 팔각형). 흰 유리 난간 + 빨간 띠 2단 + 하늘색 구덩이 벽
	  Turrets  : 구덩이 둘레의 노란 탑 모양 등 (파란 원뿔 지붕, 밤에 빛나는 창)
	  Balloons : 돔 아래 매달린 열기구 무리 (장식, 천천히 흔들림은 없음)
	  Village  : 홀 안에 따로 선 동화 마을 집·탑·풍차 무리 (놀이기구 자리를 피해서)

	치수: Config.Game.Map.Dome (PitHalfX/Z/Chamfer, AtriumHalfX/Z)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Game.Config)
local Kit = require(script.Parent.Kit)

local Hall = {}

local D = Config.Game.Map.Dome
local PX, PZ, PC = D.PitHalfX, D.PitHalfZ, D.PitChamfer
local B1 = D.B1Y
-- v13: 링크 층 바로 위층 바닥 (구덩이 벽은 그 밑면까지)
local PIT_TOP_FLOOR = math.min(table.unpack(D.FloorY))

local RED = Color3.fromRGB(214, 40, 56)
local WHITE = Color3.fromRGB(250, 248, 244)
local PIT_WALL = Color3.fromRGB(150, 196, 226)

local function octagon(inset: number): { Vector3 }
	local x, z, c = PX - inset, PZ - inset, PC
	return {
		Vector3.new(x - c, 0, z),
		Vector3.new(-x + c, 0, z),
		Vector3.new(-x, 0, z - c),
		Vector3.new(-x, 0, -z + c),
		Vector3.new(-x + c, 0, -z),
		Vector3.new(x - c, 0, -z),
		Vector3.new(x, 0, -z + c),
		Vector3.new(x, 0, z - c),
	}
end

-- 구덩이 벽 한 변. 긴 변(남·북·동·서)은 유리창, 남·북 변 가운데는 출입문(너비 16, 높이 10)
local DOOR_HALF = 8
local DOOR_H = 10
local WIN_Y0, WIN_Y1 = 3, 10
local function pitWall(m: Instance, a: Vector3, b: Vector3, inward: Vector3)
	local along = (b - a).Unit
	local L = (b - a).Magnitude
	local mid = (a + b) / 2
	local longSide = math.abs(mid.X) < 1 or math.abs(mid.Z) < 1
	local door = math.abs(mid.X) < 1 -- 남·북 변
	local top = PIT_TOP_FLOOR - 2 -- 링크 바로 위층 바닥 밑면
	local function piece(s0: number, s1: number, y0: number, y1: number, glass: boolean?)
		if s1 - s0 < 0.05 or y1 - y0 < 0.05 then
			return
		end
		local c = a + along * ((s0 + s1) / 2) - inward * 0.6 + Vector3.new(0, B1 + (y0 + y1) / 2, 0)
		local cf = CFrame.lookAt(c, c + along)
		if glass then
			local g = Kit.Part(
				m,
				"PitWindow",
				Vector3.new(0.3, y1 - y0, s1 - s0),
				cf,
				Color3.fromRGB(200, 230, 250),
				Enum.Material.Glass,
				{ Transparency = 0.55, Shadow = false }
			)
			g.Name = "PitWindow"
		else
			Kit.Part(m, "PitWall", Vector3.new(1.2, y1 - y0, s1 - s0), cf, PIT_WALL, Enum.Material.SmoothPlastic)
		end
	end
	if not longSide then
		piece(0, L, 0, top - B1)
		return
	end
	-- 위 띠 (창·문 위 ~ 1층 바닥 밑)
	piece(0, L, WIN_Y1, top - B1)
	local d0, d1 = L / 2 - DOOR_HALF, L / 2 + DOOR_HALF
	-- 아래 띠 (바닥 ~ 창 아래), 문 자리는 비움
	if door then
		piece(0, d0, 0, WIN_Y0)
		piece(d1, L, 0, WIN_Y0)
	else
		piece(0, L, 0, WIN_Y0)
	end
	-- 창 띠: 양끝 기둥 + 창 + (문 양옆 기둥)
	local cuts: { { number } } = if door
		then { { 0, 5 }, { d0 - 5, d1 + 5 }, { L - 5, L } }
		else { { 0, 5 }, { L - 5, L } }
	local prev = 0
	for _, cut in cuts do
		if cut[1] > prev then
			piece(prev, cut[1], WIN_Y0, WIN_Y1, true)
			-- 창살 (8스터드마다 금색 세로살)
			local n = math.floor((cut[1] - prev) / 8)
			for k = 1, n do
				local sx = prev + (cut[1] - prev) * k / (n + 1)
				local c = a + along * sx - inward * 0.6 + Vector3.new(0, B1 + (WIN_Y0 + WIN_Y1) / 2, 0)
				Kit.Deco(
					m,
					"Mullion",
					Vector3.new(0.5, WIN_Y1 - WIN_Y0, 0.4),
					CFrame.lookAt(c, c + along),
					Kit.C.Gold,
					Enum.Material.Metal
				)
			end
		end
		local isDoorCut = door and cut[1] > 1 and cut[2] < L - 1
		if isDoorCut then
			piece(cut[1], d0, WIN_Y0, WIN_Y1)
			piece(d1, cut[2], WIN_Y0, WIN_Y1)
			piece(d0, d1, DOOR_H, WIN_Y1)
		else
			piece(cut[1], cut[2], WIN_Y0, WIN_Y1)
		end
		prev = cut[2]
	end
	-- 창틀 (위·아래 금색 띠, 바깥·안쪽 양면)
	for _, side in { -1, 1 } do
		for _, y in { WIN_Y0, WIN_Y1 } do
			-- 아래 창틀은 문 자리를 건너뜀 (문 가운데를 가로지르는 막대가 보이지 않게)
			local spans: { { number } } = if door and y == WIN_Y0 then { { 0, d0 }, { d1, L } } else { { 0, L } }
			for _, sp in spans do
				local c = a + along * ((sp[1] + sp[2]) / 2) - inward * (0.6 + side * 0.75) + Vector3.new(0, B1 + y, 0)
				Kit.Deco(
					m,
					"WindowSill",
					Vector3.new(0.35, 0.5, sp[2] - sp[1]),
					CFrame.lookAt(c, c + along),
					Kit.C.Gold,
					Enum.Material.Metal
				)
			end
		end
	end
end

------------------------------------------------------------------------
-- 링크 구덩이 테두리
------------------------------------------------------------------------

function Hall.Pit(parent: Instance)
	local m = Kit.Model(parent, "RinkPit")
	local pts = octagon(0)
	-- v13: 모든 층(1F·B1·B2·B3)의 구멍 가장자리 — 모서리 삼각 바닥 + 유리 난간 + 빨간 띠 + 흰 몰딩 + LED
	for _, fy in D.FloorY do
		local up = Vector3.new(0, fy, 0)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local corner = Vector3.new(sx * PX, fy - 1, sz * PZ)
				local a = Vector3.new(sx * (PX - PC), fy - 1, sz * PZ)
				local b = Vector3.new(sx * PX, fy - 1, sz * (PZ - PC))
				Kit.Triangle(m, corner, a, b, Color3.fromRGB(242, 234, 222), Enum.Material.SmoothPlastic, 2, true)
			end
		end
		for i = 1, #pts do
			local a = pts[i] + up
			local b = pts[i % #pts + 1] + up
			local inward = -Vector3.new((a + b).X, 0, (a + b).Z).Unit
			Kit.GlassRail(m, a, b)
			Kit.Beam(
				m,
				"RedBand",
				a + Vector3.new(0, -1.7, 0) + inward * 0.4,
				b + Vector3.new(0, -1.7, 0) + inward * 0.4,
				1,
				3.2, -- v13: 윗면을 바닥보다 0.1 아래로 (바닥과 같은 높이라 깜빡였음)
				RED,
				Enum.Material.SmoothPlastic
			)
			Kit.Beam(
				m,
				"WhiteTrim",
				a + Vector3.new(0, -3.4, 0) + inward * 0.5,
				b + Vector3.new(0, -3.4, 0) + inward * 0.5,
				1.1,
				0.5,
				WHITE,
				Enum.Material.SmoothPlastic
			)
			local led = Kit.Beam(
				m,
				"Led",
				a + Vector3.new(0, -0.3, 0) + inward * 0.95,
				b + Vector3.new(0, -0.3, 0) + inward * 0.95,
				0.2,
				0.25,
				Color3.fromRGB(255, 220, 240),
				Enum.Material.Neon
			)
			led.Transparency = 0.2
		end
	end
	-- 링크 층 구덩이 벽 (하늘색): 남북 가운데 출입문, 네 긴 변에 유리창 + 중간 턱
	local midY = (B1 + PIT_TOP_FLOOR) / 2
	for i = 1, #pts do
		local a = pts[i]
		local b = pts[i % #pts + 1]
		local inward = -Vector3.new((a + b).X, 0, (a + b).Z).Unit
		pitWall(m, a, b, inward)
		Kit.Beam(
			m,
			"Ledge",
			a + Vector3.new(0, midY, 0) + inward * 1.6,
			b + Vector3.new(0, midY, 0) + inward * 1.6,
			3.2,
			0.8,
			WHITE,
			Enum.Material.SmoothPlastic
		)
		Kit.Beam(
			m,
			"RedBand2",
			a + Vector3.new(0, midY - 1.6, 0) + inward * 3,
			b + Vector3.new(0, midY - 1.6, 0) + inward * 3,
			0.6,
			2.6,
			RED,
			Enum.Material.SmoothPlastic
		)
		local rail = Kit.Beam(
			m,
			"LedgeRail",
			a + Vector3.new(0, midY + 1.6, 0) + inward * 3,
			b + Vector3.new(0, midY + 1.6, 0) + inward * 3,
			0.25,
			2.8,
			Color3.fromRGB(200, 230, 250),
			Enum.Material.Glass
		)
		rail.Transparency = 0.5
		Kit.Beam(
			m,
			"LedgeHand",
			a + Vector3.new(0, midY + 3.1, 0) + inward * 3,
			b + Vector3.new(0, midY + 3.1, 0) + inward * 3,
			0.35,
			0.3,
			Kit.C.Gold,
			Enum.Material.Metal
		)
	end
	return m
end

------------------------------------------------------------------------
-- 노란 탑 모양 등
------------------------------------------------------------------------

local function turret(parent: Instance, ground: Vector3)
	local m = Kit.Model(parent, "TurretLamp", true)
	local yellow = Color3.fromRGB(246, 200, 80)
	Kit.Part(
		m,
		"Base",
		Vector3.new(1, 4.4, 4.4),
		CFrame.new(ground + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		WHITE,
		Enum.Material.SmoothPlastic,
		{
			Shape = Enum.PartType.Cylinder,
		}
	)
	Kit.Pillar(m, "Body", 1.6, 7, ground + Vector3.new(0, 1, 0), yellow, Enum.Material.SmoothPlastic, true)
	for i = 0, 3 do
		local a = i * math.pi / 2
		local win = Kit.Deco(
			m,
			"Window",
			Vector3.new(0.9, 1.6, 0.2),
			CFrame.new(ground + Vector3.new(math.cos(a) * 1.62, 5.6, math.sin(a) * 1.62))
				* CFrame.Angles(0, -a + math.pi / 2, 0),
			Color3.fromRGB(255, 232, 170),
			Enum.Material.Neon
		)
		win.Transparency = 0.1
	end
	Kit.Shape(
		Kit.Deco(
			m,
			"Band",
			Vector3.new(0.6, 3.6, 3.6),
			CFrame.new(ground + Vector3.new(0, 8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			WHITE
		),
		Enum.PartType.Cylinder
	)
	Kit.Cone(
		m,
		ground + Vector3.new(0, 8.3, 0),
		2.4,
		3.6,
		10,
		Color3.fromRGB(60, 130, 210),
		Enum.Material.SmoothPlastic
	)
	local tip = Kit.Shape(
		Kit.Deco(
			m,
			"Tip",
			Vector3.new(0.6, 0.6, 0.6),
			CFrame.new(ground + Vector3.new(0, 12.1, 0)),
			Kit.C.Gold,
			Enum.Material.Metal
		),
		Enum.PartType.Ball
	)
	local glow = Kit.Invisible(m, "Glow", Vector3.one, CFrame.new(ground + Vector3.new(0, 5.6, 0)))
	glow.CanCollide = false
	Kit.Light(glow, 14, 1)
	local _ = tip
end

function Hall.Turrets(parent: Instance)
	local folder = Kit.Folder(parent, "TurretLamps")
	local pts = octagon(-5) -- 구덩이 바깥 5
	for i = 1, #pts do
		local a = pts[i]
		local b = pts[i % #pts + 1]
		local len = (b - a).Magnitude
		local n = math.max(1, math.floor(len / 24))
		for k = 0, n - 1 do
			turret(folder, a:Lerp(b, k / n))
		end
	end
end

------------------------------------------------------------------------
-- 매달린 열기구
------------------------------------------------------------------------

function Hall.Balloons(parent: Instance)
	local folder = Kit.Folder(parent, "HangingBalloons")
	local schemes = {
		{ Color3.fromRGB(240, 120, 60), Color3.fromRGB(255, 220, 120) },
		{ Color3.fromRGB(250, 200, 70), Color3.fromRGB(255, 255, 255) },
		{ Color3.fromRGB(230, 90, 110), Color3.fromRGB(255, 220, 230) },
		{ Color3.fromRGB(110, 180, 240), Color3.fromRGB(255, 255, 255) },
		{ Color3.fromRGB(150, 210, 120), Color3.fromRGB(255, 245, 200) },
	}
	Kit.Seed(606)
	local i = 0
	for _, x in { -180, -108, -36, 36, 108, 180 } do
		for _, z in { -46, 34 } do
			i += 1
			local y = Kit.R(72, 88)
			local p = Vector3.new(x + Kit.R(-10, 10), y, z + Kit.R(-10, 10))
			Kit.Balloon(folder, p, Kit.R(1.1, 1.5), schemes[(i % #schemes) + 1])
			local roofY = D.WallTop + (D.RoofTop - D.WallTop) * math.sqrt(math.max(0, 1 - (p.Z / (D.HalfZ + 1)) ^ 2))
			Kit.Rod(
				folder,
				"Hanger",
				p + Vector3.new(0, 7, 0),
				Vector3.new(p.X, roofY - 2, p.Z),
				0.1,
				Color3.fromRGB(230, 230, 236)
			)
		end
	end
end

------------------------------------------------------------------------
-- 동화 마을 (홀 안에 따로 선 집·탑·풍차)
------------------------------------------------------------------------

local WALLS = {
	Color3.fromRGB(255, 224, 196),
	Color3.fromRGB(250, 246, 236),
	Color3.fromRGB(255, 214, 222),
	Color3.fromRGB(214, 232, 255),
	Color3.fromRGB(255, 238, 186),
}
local ROOFS = {
	Color3.fromRGB(208, 82, 62),
	Color3.fromRGB(70, 110, 190),
	Color3.fromRGB(64, 150, 140),
	Color3.fromRGB(150, 70, 96),
}
local TIMBER = Color3.fromRGB(96, 62, 42)
local WARM = Color3.fromRGB(255, 222, 160)

-- base = 집 정면 가운데 바닥 (LookVector = 정면). w = 폭, d = 깊이, floors = 층수
local function house(parent: Instance, base: CFrame, w: number, d: number, floors: number, idx: number)
	local m = Kit.Model(parent, "FairyHouse", true)
	local wall = WALLS[(idx % #WALLS) + 1]
	local roof = ROOFS[(idx % #ROOFS) + 1]
	local timber = idx % 2 == 0
	local h = floors * 9
	Kit.Part(m, "Body", Vector3.new(w, h, d), base * CFrame.new(0, h / 2, d / 2), wall, Enum.Material.Plaster)
	Kit.Part(
		m,
		"Plinth",
		Vector3.new(w + 0.6, 1.4, d + 0.6),
		base * CFrame.new(0, 0.7, d / 2),
		Kit.C.StoneDark,
		Enum.Material.Limestone
	)
	-- 정면·옆면 창 (층마다)
	for f = 0, floors - 1 do
		local y = f * 9 + 5
		local count = math.max(1, math.floor(w / 6))
		for k = 1, count do
			local x = -w / 2 + w * (k - 0.5) / count
			if not (f == 0 and k == math.ceil(count / 2)) then
				local cf = base * CFrame.new(x, y, -0.05)
				Kit.Deco(m, "WinFrame", Vector3.new(2.8, 3.8, 0.3), cf, Color3.fromRGB(255, 255, 255))
				local g = Kit.Deco(
					m,
					"WinGlass",
					Vector3.new(2.2, 3.2, 0.2),
					cf * CFrame.new(0, 0, -0.12),
					WARM,
					Enum.Material.Neon
				)
				g.Transparency = 0.25
				Kit.Deco(
					m,
					"Shutter",
					Vector3.new(1.1, 3.8, 0.2),
					cf * CFrame.new(-1.9, 0, -0.05),
					roof:Lerp(Color3.new(0, 0, 0), 0.2),
					Enum.Material.Wood
				)
				Kit.Deco(
					m,
					"Shutter",
					Vector3.new(1.1, 3.8, 0.2),
					cf * CFrame.new(1.9, 0, -0.05),
					roof:Lerp(Color3.new(0, 0, 0), 0.2),
					Enum.Material.Wood
				)
				Kit.Bush(m, (cf * CFrame.new(0, -2.2, -0.6)).Position, 1.2)
			end
		end
		if timber then
			Kit.Deco(
				m,
				"Beam",
				Vector3.new(w + 0.1, 0.5, 0.3),
				base * CFrame.new(0, f * 9 + 9, -0.1),
				TIMBER,
				Enum.Material.Wood
			)
		end
		for _, side in { -1, 1 } do
			local sc = base * CFrame.new(side * (w / 2 + 0.05), y, d / 2) * CFrame.Angles(0, side * math.pi / 2, 0)
			local g = Kit.Deco(m, "SideWin", Vector3.new(2.2, 3.2, 0.2), sc, WARM, Enum.Material.Neon)
			g.Transparency = 0.25
		end
	end
	if timber then
		for _, sx in { -1, 1 } do
			Kit.Deco(
				m,
				"Post",
				Vector3.new(0.5, h, 0.3),
				base * CFrame.new(sx * (w / 2 - 0.25), h / 2, -0.1),
				TIMBER,
				Enum.Material.Wood
			)
		end
	end
	-- 문 + 차양
	Kit.Deco(
		m,
		"Door",
		Vector3.new(3, 6, 0.3),
		base * CFrame.new(0, 3, -0.1),
		Color3.fromRGB(110, 70, 46),
		Enum.Material.Wood
	)
	Kit.Deco(m, "DoorLamp", Vector3.new(0.7, 1, 0.7), base * CFrame.new(2.4, 6.6, -0.6), WARM, Enum.Material.Neon)
	-- 박공지붕 (정면·뒷면 삼각형 + 경사면 2장) + 굴뚝
	local ridge = math.min(w, d) * 0.55 + 3
	local fl = (base * CFrame.new(-w / 2 - 0.6, h, -0.6)).Position
	local fr = (base * CFrame.new(w / 2 + 0.6, h, -0.6)).Position
	local apexF = (base * CFrame.new(0, h + ridge, -0.6)).Position
	local bl = (base * CFrame.new(-w / 2 - 0.6, h, d + 0.6)).Position
	local br = (base * CFrame.new(w / 2 + 0.6, h, d + 0.6)).Position
	local apexB = (base * CFrame.new(0, h + ridge, d + 0.6)).Position
	Kit.Triangle(m, fl + Vector3.new(0, 0, 0), fr, apexF, wall, Enum.Material.Plaster, 0.6, true)
	Kit.Triangle(m, bl, br, apexB, wall, Enum.Material.Plaster, 0.6, true)
	Kit.Beam(m, "RoofL", (fl + bl) / 2, (apexF + apexB) / 2, 0.7, d + 1.6, roof, Enum.Material.Slate, true)
	Kit.Beam(m, "RoofR", (fr + br) / 2, (apexF + apexB) / 2, 0.7, d + 1.6, roof, Enum.Material.Slate, true)
	Kit.Part(
		m,
		"Chimney",
		Vector3.new(1.6, ridge, 1.6),
		base * CFrame.new(w / 4, h + ridge / 2, d * 0.7),
		Color3.fromRGB(170, 90, 70),
		Enum.Material.Brick
	)
	-- 지붕창 (도머)
	if w >= 10 then
		local dormer = base * CFrame.new(0, h + ridge * 0.35, -0.2)
		Kit.Part(m, "Dormer", Vector3.new(3.2, 3, 2.4), dormer, wall, Enum.Material.Plaster)
		local dg = Kit.Deco(
			m,
			"DormerWin",
			Vector3.new(1.8, 2, 0.2),
			dormer * CFrame.new(0, 0, -1.25),
			WARM,
			Enum.Material.Neon
		)
		dg.Transparency = 0.25
		Kit.Pyramid(m, (dormer * CFrame.new(0, 1.5, 0)).Position, 3.8, 3, 2.2, roof, Enum.Material.Slate)
	end
	return m
end

local function tower(parent: Instance, ground: Vector3, r: number, h: number, idx: number)
	local m = Kit.Model(parent, "FairyTower", true)
	local wall = WALLS[((idx + 2) % #WALLS) + 1]
	Kit.Pillar(m, "Tower", r, h, ground, wall, Enum.Material.Plaster, true)
	for y = 6, h - 3, 8 do
		for k = 0, 2 do
			local a = k * math.pi * 2 / 3 + y
			local cf = CFrame.new(ground + Vector3.new(math.cos(a) * (r + 0.05), y, math.sin(a) * (r + 0.05)))
				* CFrame.Angles(0, -a + math.pi / 2, 0)
			local g = Kit.Deco(m, "Win", Vector3.new(1.4, 2.6, 0.2), cf, WARM, Enum.Material.Neon)
			g.Transparency = 0.2
		end
	end
	Kit.Shape(
		Kit.Deco(
			m,
			"Eave",
			Vector3.new(1, r * 2 + 1.6, r * 2 + 1.6),
			CFrame.new(ground + Vector3.new(0, h, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.Gold,
			Enum.Material.Metal
		),
		Enum.PartType.Cylinder
	)
	Kit.Cone(
		m,
		ground + Vector3.new(0, h + 0.5, 0),
		r + 1.2,
		r * 2.4,
		14,
		ROOFS[((idx + 1) % #ROOFS) + 1],
		Enum.Material.Slate
	)
	Kit.Pillar(
		m,
		"Finial",
		0.2,
		3,
		ground + Vector3.new(0, h + r * 2.4 + 0.5, 0),
		Kit.C.Gold,
		Enum.Material.Metal,
		false
	)
	local flag = Kit.Deco(
		m,
		"Pennant",
		Vector3.new(0.1, 1.2, 2.4),
		CFrame.new(ground + Vector3.new(0, h + r * 2.4 + 3, 1.2)),
		Color3.fromRGB(230, 70, 90),
		Enum.Material.Fabric
	)
	local wedge = Instance.new("SpecialMesh")
	wedge.MeshType = Enum.MeshType.Wedge
	wedge.Parent = flag
end

local function windmill(parent: Instance, base: CFrame, idx: number)
	local m = house(parent, base, 14, 14, 3, idx)
	m.Name = "Windmill"
	-- 날개 (정면, 4장 격자)
	local hub = base * CFrame.new(0, 3 * 9 + 2, -1.6)
	Kit.Shape(
		Kit.Deco(
			m,
			"Hub",
			Vector3.new(1.4, 2, 2),
			hub * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(90, 60, 40),
			Enum.Material.Wood
		),
		Enum.PartType.Cylinder
	)
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.rad(20)
		local dir = Vector3.new(math.cos(a), math.sin(a), 0)
		local tip = (hub * CFrame.new(dir * 14)).Position
		Kit.Beam(m, "SailArm", hub.Position, tip, 0.5, 0.5, Color3.fromRGB(120, 80, 50), Enum.Material.Wood)
		local mid = (hub * CFrame.new(dir * 8.5)).Position
		local sail = Kit.Deco(
			m,
			"Sail",
			Vector3.new(11, 3.6, 0.2),
			CFrame.lookAt(mid, mid + hub.LookVector) * CFrame.Angles(0, 0, a),
			if k % 2 == 0 then Color3.fromRGB(220, 60, 70) else WHITE,
			Enum.Material.Fabric
		)
		sail.CastShadow = true
	end
end

-- 무리: center 주변에 집 3~4채 + 탑 1개. front = 마을이 보는 방향
local function cluster(parent: Instance, center: Vector3, front: Vector3, seed: number, mill: boolean?)
	Kit.Seed(seed)
	local folder = Kit.Folder(parent, "Village")
	local look = Vector3.new(front.X, 0, front.Z).Unit
	local right = look:Cross(Vector3.yAxis)
	local spots = { -16, 0, 16 }
	for i, off in spots do
		local p = center + right * off + look * (if i == 2 then 4 else 0)
		local base = Kit.Face(p, look)
		if mill and i == 2 then
			windmill(folder, base, seed + i)
		else
			house(folder, base, Kit.R(10, 13), Kit.R(10, 13), Kit.I(2, 3), seed + i)
		end
	end
	tower(folder, center - look * 12 + right * Kit.R(-8, 8), 3.4, Kit.R(26, 34), seed)
	-- 앞마당: 화단 2개 + 벤치
	Kit.Planter(folder, center + look * 14 + right * 10, 3, true, "Blossom")
	Kit.Planter(folder, center + look * 14 - right * 10, 3, false)
	Kit.Bench(folder, Kit.Face(center + look * 16, look))
end

function Hall.Village(parent: Instance)
	local folder = Kit.Folder(parent, "HallVillage")
	-- 놀이기구 자리를 피한 무리들 (docs/15 v6 배치)
	-- v13: 남서 무리(101)는 옷가게(스쿨룩 부티크) 정면을 가려서 철거 → 가게 앞 광장
	cluster(folder, Vector3.new(122, 0, 124), Vector3.new(0, 0, -1), 202, true)
	cluster(folder, Vector3.new(-204, 0, -34), Vector3.new(1, 0, 0), 303)
	cluster(folder, Vector3.new(206, 0, -34), Vector3.new(-1, 0, 0), 404)
	cluster(folder, Vector3.new(-206, 0, -130), Vector3.new(1, 0, 0.4), 505)
	-- v13: 북동쪽 무리(606)는 사막의 모험 궁전 자리라 철거
	-- 홀 가장자리 탑 몇 개 (스카이라인 리듬)
	for i, p in
		{ Vector3.new(-60, 0, -142), Vector3.new(60, 0, -142), Vector3.new(-226, 0, 70), Vector3.new(226, 0, 96) }
	do
		tower(folder, p, 4, 38, i * 7)
	end
end

------------------------------------------------------------------------
-- 광장 바닥 채우기: 벽돌 산책로(링크 둘레 + 각 놀이기구로 뻗는 길), 타일 줄눈, 길가 나무·가로등·벤치
------------------------------------------------------------------------

local BRICK = Color3.fromRGB(196, 96, 78)
local BRICK_EDGE = Color3.fromRGB(246, 238, 226)

local function path(parent: Instance, a: Vector3, b: Vector3, w: number)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt(Vector3.new(mid.X, 0.07, mid.Z), Vector3.new(b.X, 0.07, b.Z))
	Kit.Deco(parent, "BrickPath", Vector3.new(w, 0.1, len), cf, BRICK, Enum.Material.Brick)
	for _, sx in { -1, 1 } do
		Kit.Deco(
			parent,
			"PathEdge",
			Vector3.new(0.8, 0.12, len),
			cf * CFrame.new(sx * (w / 2 + 0.4), 0.01, 0),
			BRICK_EDGE,
			Enum.Material.Limestone
		)
	end
end

function Hall.Plaza(parent: Instance)
	local folder = Kit.Folder(parent, "Plaza")
	local AX, AZ = D.AtriumHalfX, D.AtriumHalfZ
	-- 1층 바닥 타일 줄눈 (16 간격)
	for x = -AX + 16, AX - 16, 16 do
		if math.abs(x) > PX + 2 then
			Kit.Deco(
				folder,
				"Grout",
				Vector3.new(0.2, 0.05, AZ * 2),
				CFrame.new(x, 0.03, 0),
				Color3.fromRGB(222, 210, 194),
				Enum.Material.SmoothPlastic
			)
		end
	end
	for z = -AZ + 16, AZ - 16, 16 do
		-- 링크 구덩이 위를 지나는 줄은 양쪽으로 나눔 (v8: 구덩이 위에 줄이 떠 있던 문제)
		local spans: { { number } } = if math.abs(z) < PZ + 2
			then { { -AX, -PX - 2 }, { PX + 2, AX } }
			else { { -AX, AX } }
		for _, sp in spans do
			Kit.Deco(
				folder,
				"Grout",
				Vector3.new(sp[2] - sp[1], 0.05, 0.2),
				CFrame.new((sp[1] + sp[2]) / 2, 0.03, z),
				Color3.fromRGB(222, 210, 194),
				Enum.Material.SmoothPlastic
			)
		end
	end
	-- 링크 둘레 넓은 벽돌 띠 (팔각형, 폭 14)
	local ring = octagon(-12)
	for i = 1, #ring do
		local a = ring[i]
		local b = ring[i % #ring + 1]
		path(folder, a, b, 14)
	end
	-- 각 놀이기구로 뻗는 길
	local spokes = {
		{ Vector3.new(0, 0, -PZ - 19), Vector3.new(0, 0, -70) }, -- 회전목마
		{ Vector3.new(0, 0, PZ + 19), Vector3.new(0, 0, 186) }, -- 정문
		{ Vector3.new(-PX - 19, 0, 0), Vector3.new(-144, 0, 30) }, -- 해적선
		{ Vector3.new(PX + 19, 0, 0), Vector3.new(158, 0, 40) }, -- 가든 스테이지
		{ Vector3.new(PX - 4, 0, -PZ - 14), Vector3.new(120, 0, -86) }, -- 사막의 모험
		{ Vector3.new(-PX + 4, 0, PZ + 14), Vector3.new(-122, 0, 104) }, -- 남서 마을
		{ Vector3.new(PX - 4, 0, PZ + 14), Vector3.new(122, 0, 104) }, -- 남동 마을
	}
	Kit.Seed(808)
	for _, sp in spokes do
		local a, b = sp[1], sp[2]
		path(folder, a, b, 10)
		local dir = (b - a).Unit
		local side = dir:Cross(Vector3.yAxis)
		local len = (b - a).Magnitude
		local n = math.floor(len / 26)
		for k = 1, n do
			local p = a + dir * (k * 26 - 6)
			local s = if k % 2 == 0 then 1 else -1
			if k % 2 == 1 then
				Kit.Planter(folder, p + side * s * 9, 3.6, true, if k % 4 == 1 then "Blossom" else "Round")
			else
				Kit.LampPost(folder, p + side * s * 7, 12)
				Kit.Bench(folder, Kit.Face(p - side * s * 8, side * s))
			end
		end
	end
end

-- 후원자 순위판 — v11: 엘리베이터(60, 176) 문 바로 앞을 막고 있어서 정문 밖 광장 동쪽 벤치 줄 옆으로 옮김 (길 쪽을 봄)
function Hall.DonorBoard(parent: Instance)
	local m = Kit.Model(parent, "DonorBoard")
	local base = Kit.Face(Vector3.new(124, 0.15, D.HalfZ + 75), Vector3.new(-1, 0, 0))
	Kit.Part(m, "Frame", Vector3.new(19, 15, 1), base * CFrame.new(0, 9.5, 0.6), Kit.C.Gold, Enum.Material.Metal)
	local board = Kit.Part(
		m,
		"Board",
		Vector3.new(17, 13, 0.4),
		base * CFrame.new(0, 9.5, 0),
		Color3.fromRGB(70, 30, 60),
		Enum.Material.SmoothPlastic
	)
	board:SetAttribute("Park_DonorBoard", true)
	for _, sx in { -8, 8 } do
		Kit.Part(m, "Leg", Vector3.new(1, 3, 1), base * CFrame.new(sx, 1.5, 0.6), Kit.C.Gold, Enum.Material.Metal)
	end
	local crown = Kit.Deco(
		m,
		"Crown",
		Vector3.new(8, 2, 0.4),
		base * CFrame.new(0, 18, 0.3),
		Color3.fromRGB(255, 210, 90),
		Enum.Material.Neon
	)
	Kit.Text(crown, "💝 THANK YOU", { Face = Enum.NormalId.Front, TextColor = Color3.fromRGB(120, 40, 60) })
end

function Hall.Build(parent: Instance)
	local root = Kit.Folder(parent, "Hall")
	Hall.Pit(root)
	Hall.Plaza(root)
	Hall.Turrets(root)
	Hall.Balloons(root)
	Hall.Village(root)
	Hall.DonorBoard(root)
	return root
end

return Hall
