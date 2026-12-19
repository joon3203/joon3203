--!strict
--[[
	Dome — 실내존 "드림 돔": 4층 회랑 + 가운데 뚫린 아트리움 + 유리 볼트 지붕.

	치수: Config.Game.Map.Dome
	  X -180..180, Z -120..120. 아트리움(뚫린 곳) X -96..96, Z -56..56.
	  층 바닥 윗면 Y = 0, 24, 48, 72. 벽 높이 96, 지붕 꼭대기 132.
	  정문 = 남쪽(+Z) 1층 가운데, 북문(호수·다리 쪽) = 북쪽(-Z) 1층 가운데.

	층 이동
	  에스컬레이터: 서쪽·동쪽 회랑에 층마다 하나씩 (레인을 번갈아 써서 구멍이 겹치지 않음)
	  엘리베이터: 남쪽 회랑 X = ±60 유리 승강로. ProximityPrompt → 클라이언트 Elevator가 층 선택 후 이동
	    승강로 모델에 Attribute "Park_Elevator" = true, Attribute F1~F4 (Vector3) = 각 층 내리는 위치

	E2 놀이기구 자리 (여기서는 비워 둠)
	  2F 남쪽 회랑 가운데 = 꿈의 회전목마, 천장 레일 = 열기구 여행, 3F 북쪽 = 스타 크루저 입구, 4F = 나이트 루프
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Game.Config)
local Kit = require(script.Parent.Kit)
local RideMap = require(script.Parent.RideMap)
local Hall = require(script.Parent.Hall)
local HallDecor = require(script.Parent.HallDecor)
local Shops = require(script.Parent.Shops)
local Venues = require(script.Parent.Venues)
local Underland = require(script.Parent.Underland)

local Dome = {}

local D = Config.Game.Map.Dome
local HX, HZ = D.HalfX, D.HalfZ
local AX, AZ = D.AtriumHalfX, D.AtriumHalfZ
local PX, PZ = D.PitHalfX, D.PitHalfZ -- 1층 링크 구덩이
local FLOORS = D.FloorY
local B1 = D.B1Y
-- 층 번호 → 바닥 높이 (0 = 지하 1층)
local function LEVEL(f: number): number
	return if f == 0 then B1 else FLOORS[f]
end
local SLAB = 2
local CLEAR = 22 -- 층 높이 24 - 슬래브 2
local FLOOR_LIGHT = Color3.fromRGB(242, 234, 222)
local FLOOR_LINE = Color3.fromRGB(222, 206, 190)
local FLOOR_ROSE = Color3.fromRGB(236, 180, 186)

type Rect = { x1: number, x2: number, z1: number, z2: number }

local function rect(x1: number, x2: number, z1: number, z2: number): Rect
	return { x1 = math.min(x1, x2), x2 = math.max(x1, x2), z1 = math.min(z1, z2), z2 = math.max(z1, z2) }
end

-- 사각형에서 구멍을 빼면 최대 4조각
local function subtract(r: Rect, h: Rect): { Rect }
	if h.x2 <= r.x1 or h.x1 >= r.x2 or h.z2 <= r.z1 or h.z1 >= r.z2 then
		return { r }
	end
	local out: { Rect } = {}
	local ix1, ix2 = math.max(r.x1, h.x1), math.min(r.x2, h.x2)
	if h.z1 > r.z1 then
		table.insert(out, rect(r.x1, r.x2, r.z1, h.z1))
	end
	if h.z2 < r.z2 then
		table.insert(out, rect(r.x1, r.x2, h.z2, r.z2))
	end
	local zz1, zz2 = math.max(r.z1, h.z1), math.min(r.z2, h.z2)
	if ix1 > r.x1 then
		table.insert(out, rect(r.x1, ix1, zz1, zz2))
	end
	if ix2 < r.x2 then
		table.insert(out, rect(ix2, r.x2, zz1, zz2))
	end
	return out
end

------------------------------------------------------------------------
-- 층 이동 레이아웃
------------------------------------------------------------------------

-- 에스컬레이터 레인 (서쪽 기준, 동쪽은 X 반전)
local LANE_A = { -(HX - 18), -(HX - 30) }
local LANE_B = { -(HX - 34), -(HX - 46) }
local RAMP_LOW_Z, RAMP_HIGH_Z = -36, 12 -- 레인 A는 -36에서 12로 올라감, B는 반대

type Ramp = { lane: { number }, fromFloor: number, upZ: number, downZ: number }

local function rampsFor(sign: number): { Ramp }
	local list: { Ramp } = {}
	for f = 0, 3 do
		local lane = if f % 2 == 1 then LANE_A else LANE_B
		local l = { lane[1] * sign, lane[2] * sign }
		if f % 2 == 1 then
			table.insert(list, { lane = l, fromFloor = f, downZ = RAMP_LOW_Z, upZ = RAMP_HIGH_Z })
		else
			table.insert(list, { lane = l, fromFloor = f, downZ = RAMP_HIGH_Z, upZ = RAMP_LOW_Z })
		end
	end
	return list
end

local RAMPS: { Ramp } = {}
for _, r in rampsFor(1) do
	table.insert(RAMPS, r)
end
for _, r in rampsFor(-1) do
	table.insert(RAMPS, r)
end

local ELEVATORS = { { x = -60, z = HZ - 24 }, { x = 60, z = HZ - 24 } }
local ELEV_HALF = 6

-- 층 f 슬래브의 구멍 목록
local function holesFor(f: number): { Rect }
	local holes: { Rect } = {}
	for _, r in RAMPS do
		if r.fromFloor + 1 == f then
			-- 램프가 아래층에서 올라와 이 층에 닿는 지점(upZ)까지 뚫는다
			local far = r.downZ + (if r.upZ > r.downZ then -2 else 2)
			table.insert(holes, rect(r.lane[1], r.lane[2], far, r.upZ))
		end
	end
	for _, e in ELEVATORS do
		table.insert(holes, rect(e.x - ELEV_HALF, e.x + ELEV_HALF, e.z - ELEV_HALF, e.z + ELEV_HALF))
	end
	return holes
end

------------------------------------------------------------------------
-- 슬래브 · 난간 · 기둥
------------------------------------------------------------------------

local function buildSlabs(parent: Instance)
	local folder = Kit.Folder(parent, "Floors")
	-- 1층 바닥 (전체)
	local ground = Kit.Box(
		folder,
		"FloorB1",
		-HX,
		HX,
		B1 - 2,
		B1,
		-HZ,
		HZ,
		FLOOR_LIGHT,
		Enum.Material.SmoothPlastic,
		{ Reflect = 0.015 }
	)
	ground.Name = "FloorB1"
	-- 지하 1층 바닥 무늬: 12스터드 격자 줄눈 + 회랑 따라 장밋빛 띠
	for x = -HX + 12, HX - 12, 12 do
		Kit.Deco(
			folder,
			"Grout",
			Vector3.new(0.25, 0.04, HZ * 2),
			CFrame.new(x, B1 + 0.02, 0),
			FLOOR_LINE,
			Enum.Material.Marble
		)
	end
	for z = -HZ + 12, HZ - 12, 12 do
		Kit.Deco(
			folder,
			"Grout",
			Vector3.new(HX * 2, 0.04, 0.25),
			CFrame.new(0, B1 + 0.02, z),
			FLOOR_LINE,
			Enum.Material.Marble
		)
	end
	for _, z in { PZ - 4, -(PZ - 4) } do
		Kit.Deco(
			folder,
			"Inlay",
			Vector3.new(PX * 2 - 8, 0.06, 2),
			CFrame.new(0, B1 + 0.04, z),
			FLOOR_ROSE,
			Enum.Material.Marble
		)
	end
	for _, x in { PX - 4, -(PX - 4) } do
		Kit.Deco(
			folder,
			"Inlay",
			Vector3.new(2, 0.06, PZ * 2 - 8),
			CFrame.new(x, B1 + 0.04, 0),
			FLOOR_ROSE,
			Enum.Material.Marble
		)
	end

	for f = 1, 4 do
		local top = FLOORS[f]
		local bands: { Rect } = if f == 1
			then { rect(-HX, HX, -HZ, HZ) }
			else {
				rect(-HX, HX, AZ, HZ),
				rect(-HX, HX, -HZ, -AZ),
				rect(-HX, -AX, -AZ, AZ),
				rect(AX, HX, -AZ, AZ),
			}
		local pieces = bands
		local holes = holesFor(f)
		if f == 1 then
			table.insert(holes, rect(-PX, PX, -PZ, PZ))
		end
		for _, hole in holes do
			local nextPieces: { Rect } = {}
			for _, p in pieces do
				for _, q in subtract(p, hole) do
					table.insert(nextPieces, q)
				end
			end
			pieces = nextPieces
		end
		for _, p in pieces do
			if p.x2 - p.x1 > 0.05 and p.z2 - p.z1 > 0.05 then
				local slab = Kit.Box(
					folder,
					"Floor" .. f,
					p.x1,
					p.x2,
					top - SLAB,
					top,
					p.z1,
					p.z2,
					FLOOR_LIGHT,
					Enum.Material.SmoothPlastic,
					{ Reflect = 0.015 }
				)
				slab.Name = "Floor" .. f
				if f == 1 then
					-- v8: 지하 1층 천장 = 남색 밤하늘 + 별 (예전엔 흰 바닥 밑면이 안개에 섞여 뿌연 하늘처럼 보였음)
					Kit.Box(
						folder,
						"B1Ceiling",
						p.x1,
						p.x2,
						top - SLAB - 0.12,
						top - SLAB - 0.02,
						p.z1,
						p.z2,
						Color3.fromRGB(44, 48, 96),
						Enum.Material.SmoothPlastic,
						{ Collide = false, Shadow = false }
					)
					local area = (p.x2 - p.x1) * (p.z2 - p.z1)
					local stars = math.floor(area / 420)
					local starRng = Random.new(math.floor(p.x1 * 7 + p.z1 * 13))
					for _ = 1, stars do
						local d = starRng:NextNumber(0.18, 0.4)
						local star = Kit.Shape(
							Kit.Deco(
								folder,
								"B1Star",
								Vector3.new(d, d, d),
								CFrame.new(
									starRng:NextNumber(p.x1 + 1, p.x2 - 1),
									top - SLAB - 0.15,
									starRng:NextNumber(p.z1 + 1, p.z2 - 1)
								),
								if starRng:NextNumber() < 0.75
									then Color3.fromRGB(255, 246, 220)
									else Color3.fromRGB(255, 190, 220),
								Enum.Material.Neon
							),
							Enum.PartType.Ball
						)
						star.CastShadow = false
					end
				end
			end
		end
		if f == 1 then
			-- 1층 구덩이 테두리·난간·모서리 채움은 Hall.Pit이 짓는다
			continue
		end
		-- 아트리움 쪽 슬래브 가장자리: 금색 몰딩 + 밤에 빛나는 LED 띠
		local edges = {
			{ Vector3.new(0, top - 1, AZ), Vector3.new(AX * 2, 2.2, 0.6) },
			{ Vector3.new(0, top - 1, -AZ), Vector3.new(AX * 2, 2.2, 0.6) },
			{ Vector3.new(AX, top - 1, 0), Vector3.new(0.6, 2.2, AZ * 2) },
			{ Vector3.new(-AX, top - 1, 0), Vector3.new(0.6, 2.2, AZ * 2) },
		}
		for _, e in edges do
			Kit.Deco(folder, "Fascia", e[2], CFrame.new(e[1]), Kit.C.White, Enum.Material.SmoothPlastic)
			local led = Kit.Deco(
				folder,
				"Led",
				Vector3.new(math.max(e[2].X, 0.2), 0.3, math.max(e[2].Z, 0.2)),
				CFrame.new(e[1] - Vector3.new(0, 1.2, 0)),
				Color3.fromRGB(255, 200, 230),
				Enum.Material.Neon
			)
			led.Transparency = 0.2
		end
		-- 아트리움 난간 (유리)
		local y = top
		Kit.GlassRail(folder, Vector3.new(-AX, y, AZ), Vector3.new(AX, y, AZ))
		Kit.GlassRail(folder, Vector3.new(-AX, y, -AZ), Vector3.new(AX, y, -AZ))
		Kit.GlassRail(folder, Vector3.new(-AX, y, -AZ), Vector3.new(-AX, y, AZ))
		if f == 2 then
			-- 나이트 루프 레일이 지나가는 틈 (리프트 z -74~-42, 복귀 z 42~74)
			Kit.GlassRail(folder, Vector3.new(AX, y, -AZ), Vector3.new(AX, y, -74))
			Kit.GlassRail(folder, Vector3.new(AX, y, -42), Vector3.new(AX, y, 42))
			Kit.GlassRail(folder, Vector3.new(AX, y, 74), Vector3.new(AX, y, AZ))
		else
			Kit.GlassRail(folder, Vector3.new(AX, y, -AZ), Vector3.new(AX, y, AZ))
		end
		-- 천장 (아래층에서 보이는 슬래브 밑면 조명)
		for _, x in { -(HX - 26), HX - 26 } do
			for z = -120, 120, 40 do
				local panel = Kit.Deco(
					folder,
					"CeilLight",
					Vector3.new(6, 0.2, 6),
					CFrame.new(x, top - SLAB - 0.15, z),
					Color3.fromRGB(255, 246, 228),
					Enum.Material.Neon
				)
				local l = Instance.new("SurfaceLight")
				l.Face = Enum.NormalId.Bottom
				l.Range = 22
				l.Brightness = 0.9
				l.Color = Color3.fromRGB(255, 238, 214)
				l.Parent = panel
			end
		end
		for x = -240, 240, 48 do
			for _, z in { HZ - 26, -(HZ - 26) } do
				local panel = Kit.Deco(
					folder,
					"CeilLight",
					Vector3.new(6, 0.2, 6),
					CFrame.new(x, top - SLAB - 0.15, z),
					Color3.fromRGB(255, 246, 228),
					Enum.Material.Neon
				)
				local l = Instance.new("SurfaceLight")
				l.Face = Enum.NormalId.Bottom
				l.Range = 22
				l.Brightness = 0.9
				l.Color = Color3.fromRGB(255, 238, 214)
				l.Parent = panel
			end
		end
	end
end

local function buildColumns(parent: Instance)
	local folder = Kit.Folder(parent, "Columns")
	local spots: { Vector3 } = {}
	for x = -AX, AX, 57 do
		table.insert(spots, Vector3.new(x, 0, AZ + 1.6))
		table.insert(spots, Vector3.new(x, 0, -AZ - 1.6))
	end
	for _, z in { -74, 0, 74 } do
		table.insert(spots, Vector3.new(AX + 1.6, 0, z))
		table.insert(spots, Vector3.new(-AX - 1.6, 0, z))
	end
	for _, p in spots do
		Kit.Pillar(folder, "Column", 2, D.WallTop, p, Kit.C.White, Enum.Material.Marble, true)
		Kit.Part(
			folder,
			"ColumnBase",
			Vector3.new(4.4, 1.6, 4.4),
			CFrame.new(p + Vector3.new(0, 0.8, 0)),
			Kit.C.Stone,
			Enum.Material.Limestone
		)
		for f = 1, 4 do
			Kit.Shape(
				Kit.Deco(
					folder,
					"Ring",
					Vector3.new(1.2, 3.8, 3.8),
					CFrame.new(Vector3.new(p.X, FLOORS[f] + 0.6, p.Z)) * CFrame.Angles(0, 0, math.rad(90)),
					Kit.C.Gold,
					Enum.Material.Metal
				),
				Enum.PartType.Cylinder
			)
		end
		Kit.Deco(
			folder,
			"Capital",
			Vector3.new(4.6, 2, 4.6),
			CFrame.new(Vector3.new(p.X, D.WallTop - 1, p.Z)),
			Kit.C.Gold,
			Enum.Material.Metal
		)
	end
end

------------------------------------------------------------------------
-- 에스컬레이터 · 엘리베이터
------------------------------------------------------------------------

local function buildEscalators(parent: Instance)
	local folder = Kit.Folder(parent, "Escalators")
	for _, r in RAMPS do
		local x1, x2 = math.min(r.lane[1], r.lane[2]), math.max(r.lane[1], r.lane[2])
		local cx = (x1 + x2) / 2
		local w = x2 - x1
		local yLow = LEVEL(r.fromFloor)
		local yHigh = LEVEL(r.fromFloor + 1)
		local rise = yHigh - yLow
		local run = math.abs(r.upZ - r.downZ)
		local dirZ = if r.upZ > r.downZ then 1 else -1
		local center = Vector3.new(cx, yLow + rise / 2, (r.upZ + r.downZ) / 2)
		-- WedgePart: 높은 쪽이 로컬 +Z(뒤). 뒤가 올라가는 방향을 보게 → LookVector = 내려가는 방향
		local cf = CFrame.lookAt(center, center + Vector3.new(0, 0, -dirZ))
		local body = Kit.Part(
			folder,
			"Ramp",
			Vector3.new(w - 2, rise, run),
			cf,
			Color3.fromRGB(228, 230, 236),
			Enum.Material.SmoothPlastic,
			{ Class = "WedgePart" }
		)
		body.Name = "Escalator"
		-- v8: 옆면이 큰 검은 삼각형으로 보이던 문제 → 몸통은 밝은 은색, 디딤판만 어두운 철판
		local slopeLen = math.sqrt(rise * rise + run * run)
		local topCf = CFrame.lookAt(center, Vector3.new(cx, yHigh, r.upZ))
		Kit.Deco(
			folder,
			"Tread",
			Vector3.new(w - 2.2, 0.1, slopeLen),
			topCf * CFrame.new(0, 0.06, 0),
			Kit.C.MetalDark,
			Enum.Material.DiamondPlate
		)
		-- 옆판 (은색) + 유리 난간
		local low = Vector3.new(0, yLow, r.downZ)
		local high = Vector3.new(0, yHigh, r.upZ)
		for _, sx in { x1 + 0.6, x2 - 0.6 } do
			local a = Vector3.new(sx, low.Y, low.Z)
			local b = Vector3.new(sx, high.Y, high.Z)
			Kit.GlassRail(folder, a, b)
			Kit.Beam(
				folder,
				"Skirt",
				a + Vector3.new(0, -1.2, 0),
				b + Vector3.new(0, -1.2, 0),
				1.2,
				3,
				Kit.C.Metal,
				Enum.Material.Metal
			)
		end
		-- 계단 줄무늬 (노란 안전선)
		local steps = math.floor(run / 2)
		for i = 0, steps do
			local t = i / steps
			local p = Vector3.new(cx, yLow + rise * t + 0.15, r.downZ + (r.upZ - r.downZ) * t)
			local slope = math.atan2(rise, run)
			Kit.Deco(
				folder,
				"StepLine",
				Vector3.new(w - 2.4, 0.08, 0.3),
				CFrame.new(p) * CFrame.Angles(slope * dirZ * -1, 0, 0),
				Color3.fromRGB(240, 200, 60),
				Enum.Material.Neon
			).Transparency =
				0.3
		end
		-- 위층 구멍 둘레 난간 (긴 두 변 + 아래쪽 끝)
		local far = r.downZ + (if dirZ > 0 then -2 else 2)
		Kit.GlassRail(folder, Vector3.new(x1, yHigh, far), Vector3.new(x1, yHigh, r.upZ))
		Kit.GlassRail(folder, Vector3.new(x2, yHigh, far), Vector3.new(x2, yHigh, r.upZ))
		Kit.GlassRail(folder, Vector3.new(x1, yHigh, far), Vector3.new(x2, yHigh, far))
		-- 층 안내판 (램프 아래쪽 입구)
		local signPos = Vector3.new(cx, yLow + 9, r.downZ - dirZ * 1)
		Kit.SignBoard(
			folder,
			CFrame.lookAt(signPos, signPos - Vector3.new(0, 0, dirZ)),
			8,
			1.8,
			Color3.fromRGB(40, 60, 110),
			string.format("▲ %dF", r.fromFloor + 1),
			{
				TextColor = Kit.C.White,
				Light = true,
			}
		)
	end
end

local function buildElevators(parent: Instance)
	local folder = Kit.Folder(parent, "Elevators")
	for i, e in ELEVATORS do
		local m = Kit.Model(folder, "Elevator" .. i)
		m:SetAttribute("Park_Elevator", true)
		local top = D.WallTop
		local h = ELEV_HALF
		-- 유리 승강로 4면 (아트리움 쪽 정면 = -Z)
		local faces = {
			{ Vector3.new(0, 0, -h), Vector3.new(h * 2, 0, 0.3) },
			{ Vector3.new(0, 0, h), Vector3.new(h * 2, 0, 0.3) },
			{ Vector3.new(-h, 0, 0), Vector3.new(0.3, 0, h * 2) },
			{ Vector3.new(h, 0, 0), Vector3.new(0.3, 0, h * 2) },
		}
		for _, fc in faces do
			local size = Vector3.new(math.max(fc[2].X, 0.3), top - B1, math.max(fc[2].Z, 0.3))
			Kit.Part(
				m,
				"ShaftGlass",
				size,
				CFrame.new(e.x + fc[1].X, (top + B1) / 2, e.z + fc[1].Z),
				Kit.C.Glass,
				Enum.Material.Glass,
				{
					Transparency = 0.6,
					Shadow = false,
				}
			)
		end
		for _, cx in { -h, h } do
			for _, cz in { -h, h } do
				Kit.Part(
					m,
					"ShaftPost",
					Vector3.new(0.8, top - B1, 0.8),
					CFrame.new(e.x + cx, (top + B1) / 2, e.z + cz),
					Kit.C.Gold,
					Enum.Material.Metal
				)
			end
		end
		for f = 1, 4 do
			Kit.Deco(
				m,
				"FloorBand",
				Vector3.new(h * 2 + 0.6, 0.6, h * 2 + 0.6),
				CFrame.new(e.x, FLOORS[f] + CLEAR - 0.5, e.z),
				Kit.C.Gold,
				Enum.Material.Metal
			)
		end
		Kit.Part(
			m,
			"ShaftRoof",
			Vector3.new(h * 2 + 1, 1, h * 2 + 1),
			CFrame.new(e.x, top + 0.5, e.z),
			Kit.C.Gold,
			Enum.Material.Metal
		)
		-- 엘리베이터 칸 (장식, 1층에 서 있음)
		local car = Kit.Deco(
			m,
			"Car",
			Vector3.new(h * 2 - 1.4, 9, h * 2 - 1.4),
			CFrame.new(e.x, B1 + 4.6, e.z),
			Color3.fromRGB(250, 240, 230),
			Enum.Material.SmoothPlastic
		)
		car.Transparency = 0.3
		local carLight = Kit.Deco(
			m,
			"CarLight",
			Vector3.new(h * 2 - 2, 0.2, h * 2 - 2),
			CFrame.new(e.x, B1 + 9.2, e.z),
			Kit.C.Lamp,
			Enum.Material.Neon
		)
		carLight.Transparency = 0.2
		-- 층마다 호출 버튼 판 + 내리는 위치 (0 = 지하 1층)
		for f = 0, 4 do
			local y = LEVEL(f)
			local panelPos = Vector3.new(e.x + h + 1.6, y + 4.2, e.z - h - 0.8)
			local panel = Kit.Part(
				m,
				"CallPanel",
				Vector3.new(1.4, 2.4, 0.4),
				CFrame.lookAt(panelPos, panelPos - Vector3.new(0, 0, 1)),
				Kit.C.MetalDark,
				Enum.Material.Metal
			)
			Kit.Deco(
				m,
				"CallButton",
				Vector3.new(0.6, 0.6, 0.2),
				panel.CFrame * CFrame.new(0, 0.3, -0.25),
				Color3.fromRGB(255, 210, 120),
				Enum.Material.Neon
			)
			Kit.SignBoard(
				m,
				CFrame.lookAt(Vector3.new(e.x, y + 12, e.z - h - 0.6), Vector3.new(e.x, y + 12, e.z - h - 2)),
				6,
				1.4,
				Kit.C.DarkWood,
				(if f == 0 then "B1" else tostring(f) .. "F") .. "  ⇅",
				{
					TextColor = Kit.C.Gold,
					Light = true,
				}
			)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "ElevatorPrompt"
			prompt.ActionText = "Elevator"
			prompt.ObjectText = if f == 0 then "B1" else string.format("%dF", f)
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt:SetAttribute("Park_Prompt", "Elevator")
			prompt.Parent = panel
			m:SetAttribute("F" .. f, Vector3.new(e.x + 0.5, y + 3.2, e.z - h - 4))
		end
	end
end

------------------------------------------------------------------------
-- 벽 · 가게 · 출입구
------------------------------------------------------------------------

-- 특별 가게 (교복 대여점 등): [층] = { 벽, x1, x2, 이름, 종류, 프롬프트 }
type Special = { floor: number, wall: string, a: number, b: number, name: string, kind: string, prompt: string? }
local SPECIALS: { Special } = {
	{
		floor = 1,
		wall = "S",
		a = -96,
		b = -36,
		name = "교복 대여점 SCHOOL LOOK",
		kind = "Goods",
		prompt = "Wardrobe",
	},
	{ floor = 1, wall = "S", a = 36, b = 84, name = "머리띠 가게 HEADBANDS", kind = "Goods", prompt = "Headband" },
}

-- 벽 하나를 가게로 채운다. wall: "S" 남(정면 -Z), "N" 북(정면 +Z), "W" 서(정면 +X), "E" 동(정면 -X)
local function lineWall(parent: Instance, f: number, wall: string, from: number, to: number, skip: { { number } })
	local y = LEVEL(f)
	local depth = Shops.Depth
	local function baseAt(c: number): CFrame
		if wall == "S" then
			return Kit.Face(Vector3.new(c, y, HZ - 1 - depth - 1), Vector3.new(0, 0, -1))
		elseif wall == "N" then
			return Kit.Face(Vector3.new(c, y, -HZ + 1 + depth + 1), Vector3.new(0, 0, 1))
		elseif wall == "W" then
			return Kit.Face(Vector3.new(-HX + 1 + depth + 1, y, c), Vector3.new(1, 0, 0))
		else
			return Kit.Face(Vector3.new(HX - 1 - depth - 1, y, c), Vector3.new(-1, 0, 0))
		end
	end
	-- 구간 나누기 (skip 구간 제외)
	local segments: { { number } } = { { from, to } }
	for _, s in skip do
		local nextSeg: { { number } } = {}
		for _, seg in segments do
			if s[2] <= seg[1] or s[1] >= seg[2] then
				table.insert(nextSeg, seg)
			else
				if s[1] > seg[1] then
					table.insert(nextSeg, { seg[1], s[1] })
				end
				if s[2] < seg[2] then
					table.insert(nextSeg, { s[2], seg[2] })
				end
			end
		end
		segments = nextSeg
	end
	for _, seg in segments do
		local len = seg[2] - seg[1]
		if len >= 14 then
			-- 상점이 아니라 "성곽 마을 벽" (문·간판 없음, 탑과 원뿔 지붕). 4층은 위가 트여 탑이 높이 솟음
			local base = baseAt((seg[1] + seg[2]) / 2)
			if f == 1 then
				-- 1층: 동화 마을 거리
				Shops.TownWall(parent, base, len, CLEAR, false)
			else
				-- 지하 = 이끼 낀 숲 절벽, 2~4층 = 갈색 바위 절벽 동굴 회랑 (4층은 봉우리)
				Shops.CliffWall(parent, base, len, CLEAR, f == 0, f == 4)
			end
		elseif len > 0.5 then
			-- 남는 틈은 벽 패널로
			local b = baseAt((seg[1] + seg[2]) / 2)
			Kit.Part(
				parent,
				"WallPanel",
				Vector3.new(len, CLEAR, 1),
				b * CFrame.new(0, CLEAR / 2, depth),
				Kit.C.Cream,
				Enum.Material.Plaster
			)
		end
	end
end

-- 놀이기구·구역 테마 건물이 벽을 차지하는 구간 (그 앞면은 RideMap/Venues가 짓는다)
type ZoneSkip = { floor: number, wall: string, a: number, b: number }
local ZONE_SKIPS: { ZoneSkip } = {
	{ floor = 1, wall = "N", a = -HX + 1, b = -96 }, -- 정글 후룸 (RideMap)
	{ floor = 1, wall = "N", a = 98, b = HX - 1 }, -- 사막의 모험 궁전
	{ floor = 4, wall = "N", a = -36, b = 36 }, -- 스타 크루저 건물
	{ floor = 4, wall = "S", a = 104, b = 156 }, -- 파라오의 무덤
}
Dome.ZoneSkips = ZONE_SKIPS

local function buildShops(parent: Instance)
	local folder = Kit.Folder(parent, "Shops")
	local cornerZ = HZ - Shops.Depth - 2 -- 동서 벽 가게는 남북 가게와 겹치지 않게
	for f = 0, 4 do
		local skipS: { { number } } = {}
		local skipN: { { number } } = {}
		local skipW: { { number } } = {}
		local skipE: { { number } } = {}
		for _, z in ZONE_SKIPS do
			if z.floor == f then
				local list = if z.wall == "S"
					then skipS
					elseif z.wall == "N" then skipN
					elseif z.wall == "W" then skipW
					else skipE
				table.insert(list, { z.a, z.b })
			end
		end
		if f == 1 then
			table.insert(skipS, { -30, 30 }) -- 정문
			table.insert(skipN, { -24, 24 }) -- 북문
		end
		for _, sp in SPECIALS do
			if sp.floor == f then
				local list = if sp.wall == "S" then skipS else skipN
				table.insert(list, { sp.a, sp.b })
			end
		end
		lineWall(folder, f, "S", -HX + 1, HX - 1, skipS)
		lineWall(folder, f, "N", -HX + 1, HX - 1, skipN)
		lineWall(folder, f, "W", -cornerZ, cornerZ, skipW)
		lineWall(folder, f, "E", -cornerZ, cornerZ, skipE)
	end
	-- 특별 가게
	for _, sp in SPECIALS do
		local y = FLOORS[sp.floor]
		local c = (sp.a + sp.b) / 2
		local w = sp.b - sp.a
		local base = if sp.wall == "S"
			then Kit.Face(Vector3.new(c, y, HZ - 1 - Shops.Depth - 1), Vector3.new(0, 0, -1))
			else Kit.Face(Vector3.new(c, y, -HZ + 1 + Shops.Depth + 1), Vector3.new(0, 0, 1))
		local shop = Shops.Build(folder, base, w, CLEAR, {
			Name = sp.name,
			Kind = sp.kind,
			Wall = if sp.prompt == "Wardrobe" then Color3.fromRGB(46, 58, 104) else Color3.fromRGB(250, 196, 214),
			Awning = if sp.prompt == "Wardrobe" then Color3.fromRGB(196, 40, 56) else Color3.fromRGB(230, 110, 160),
			Open = true,
		})
		shop:SetAttribute("Park_Special", sp.prompt or "")
		if sp.prompt then
			-- 계산대 앞 + 입구 앞 두 군데에 프롬프트
			for _, pos in { base * CFrame.new(-w / 4, 4, Shops.Depth - 5.6), base * CFrame.new(0, 4, -4) } do
				local anchor = Kit.Invisible(shop, "PromptAnchor", Vector3.new(1, 1, 1), pos)
				anchor.CanCollide = false
				local prompt = Instance.new("ProximityPrompt")
				prompt.ActionText = sp.prompt
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = 12
				prompt.RequiresLineOfSight = false
				prompt:SetAttribute("Park_Prompt", sp.prompt)
				prompt.Parent = anchor
			end
			-- 마네킹 자리 (WardrobeService가 R15 마네킹을 세움)
			local count = math.floor((w - 10) / 6)
			for i = 1, count do
				local x = -w / 2 + 3 + (w - 14) * (i - 0.5) / count
				local spot = Kit.Invisible(
					shop,
					"MannequinSpot",
					Vector3.new(1, 1, 1),
					base * CFrame.new(x, 3, 2.4) * CFrame.Angles(0, math.pi, 0)
				)
				spot.CanCollide = false
				spot:SetAttribute("Park_Mannequin", sp.prompt)
				spot:SetAttribute("Park_Index", i)
			end
		end
	end
end

local function buildWalls(parent: Instance)
	local folder = Kit.Folder(parent, "Walls")
	-- 지하 1층 벽 (땅속)
	Kit.Box(folder, "B1WallS", -HX - 2, HX + 2, B1 - 2, 0, HZ, HZ + 2, Kit.C.Stone, Enum.Material.Limestone)
	Kit.Box(folder, "B1WallN", -HX - 2, HX + 2, B1 - 2, 0, -HZ - 2, -HZ, Kit.C.Stone, Enum.Material.Limestone)
	Kit.Box(folder, "B1WallW", -HX - 2, -HX, B1 - 2, 0, -HZ, HZ, Kit.C.Stone, Enum.Material.Limestone)
	Kit.Box(folder, "B1WallE", HX, HX + 2, B1 - 2, 0, -HZ, HZ, Kit.C.Stone, Enum.Material.Limestone)
	local top = D.WallTop
	-- 바깥벽: 아래 석재(0~24) + 위 유리 커튼월(24~96)
	type WallDef = { name: string, cf: CFrame, len: number, gaps: { { number } } }
	local walls: { WallDef } = {
		{ name = "South", cf = CFrame.new(0, 0, HZ), len = HX * 2, gaps = { { -24, 24 } } },
		{
			name = "North",
			cf = CFrame.new(0, 0, -HZ) * CFrame.Angles(0, math.pi, 0),
			len = HX * 2,
			gaps = { { -16, 16 } },
		},
		{ name = "West", cf = CFrame.new(-HX, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), len = HZ * 2, gaps = {} },
		{ name = "East", cf = CFrame.new(HX, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), len = HZ * 2, gaps = {} },
	}
	for _, wd in walls do
		local m = Kit.Model(folder, "Wall" .. wd.name)
		-- 아래 석재 띠 (정문 구간은 비움). 로컬 +Z가 바깥
		local segs: { { number } } = { { -wd.len / 2, wd.len / 2 } }
		for _, g in wd.gaps do
			local n: { { number } } = {}
			for _, s in segs do
				if g[2] <= s[1] or g[1] >= s[2] then
					table.insert(n, s)
				else
					if g[1] > s[1] then
						table.insert(n, { s[1], g[1] })
					end
					if g[2] < s[2] then
						table.insert(n, { g[2], s[2] })
					end
				end
			end
			segs = n
		end
		for _, s in segs do
			local len = s[2] - s[1]
			local cx = (s[1] + s[2]) / 2
			Kit.Part(
				m,
				"Stone",
				Vector3.new(len, 24, 2),
				wd.cf * CFrame.new(cx, 12, 0),
				Kit.C.Stone,
				Enum.Material.Limestone
			)
			-- 아치 창 장식 (바깥 면)
			local arches = math.floor(len / 16)
			for i = 1, arches do
				local ax = s[1] + len * (i - 0.5) / arches
				Kit.Deco(
					m,
					"ArchWin",
					Vector3.new(7, 12, 0.4),
					wd.cf * CFrame.new(ax, 9, 1.1),
					Color3.fromRGB(70, 90, 130),
					Enum.Material.Glass
				).Transparency =
					0.2
				local arc = Kit.Deco(
					m,
					"ArchTop",
					Vector3.new(0.4, 7, 7),
					wd.cf * CFrame.new(ax, 15, 1.1) * CFrame.Angles(0, 0, math.rad(90)),
					Color3.fromRGB(70, 90, 130),
					Enum.Material.Glass
				) :: Part
				arc.Shape = Enum.PartType.Cylinder
				arc.Transparency = 0.2
				Kit.Deco(m, "ArchFrame", Vector3.new(8.4, 0.6, 0.6), wd.cf * CFrame.new(ax, 2.7, 1.3), Kit.C.White)
			end
		end
		-- 출입구 위 (24 높이까지 막기)
		for _, g in wd.gaps do
			local gl = g[2] - g[1]
			Kit.Part(
				m,
				"Over",
				Vector3.new(gl, 24 - 20, 2),
				wd.cf * CFrame.new((g[1] + g[2]) / 2, 22, 0),
				Kit.C.Stone,
				Enum.Material.Limestone
			)
		end
		Kit.Deco(m, "Cornice", Vector3.new(wd.len + 2, 1.6, 3.4), wd.cf * CFrame.new(0, 24.4, 0.8), Kit.C.White)
		-- 유리 커튼월
		Kit.Part(
			m,
			"Curtain",
			Vector3.new(wd.len, top - 25, 0.8),
			wd.cf * CFrame.new(0, 25 + (top - 25) / 2, 0),
			Color3.fromRGB(150, 196, 226),
			Enum.Material.Glass,
			{
				Transparency = 0.45,
				Reflect = 0.15,
				Shadow = false,
			}
		)
		local mull = math.floor(wd.len / 12)
		for i = 0, mull do
			local x = -wd.len / 2 + wd.len * i / mull
			Kit.Deco(
				m,
				"Mullion",
				Vector3.new(0.8, top - 25, 1.2),
				wd.cf * CFrame.new(x, 25 + (top - 25) / 2, 0.2),
				Kit.C.White,
				Enum.Material.Metal
			)
		end
		for y = 48, top - 1, 24 do
			Kit.Deco(
				m,
				"Transom",
				Vector3.new(wd.len, 0.8, 1.2),
				wd.cf * CFrame.new(0, y, 0.2),
				Kit.C.White,
				Enum.Material.Metal
			)
		end
		Kit.Part(
			m,
			"TopBeam",
			Vector3.new(wd.len + 2, 2, 3),
			wd.cf * CFrame.new(0, top + 1, 0),
			Kit.C.White,
			Enum.Material.Metal
		)
	end
end

local function buildEntrances(parent: Instance)
	local folder = Kit.Folder(parent, "Entrances")
	-- 정문 (남쪽): 큰 아치 + 금색 간판 + 캐노피
	local s = Kit.Model(folder, "MainGate")
	for _, sx in { -26, 26 } do
		Kit.Part(s, "GatePillar", Vector3.new(6, 34, 6), CFrame.new(sx, 17, HZ + 2), Kit.C.White, Enum.Material.Marble)
		Kit.Deco(
			s,
			"PillarCap",
			Vector3.new(7.4, 2, 7.4),
			CFrame.new(sx, 34.6, HZ + 2),
			Kit.C.Gold,
			Enum.Material.Metal
		)
		local orb =
			Kit.Deco(s, "Orb", Vector3.new(3, 3, 3), CFrame.new(sx, 37, HZ + 2), Kit.C.Gold, Enum.Material.Neon) :: Part
		orb.Shape = Enum.PartType.Ball
		Kit.Light(orb, 30, 1.6)
	end
	-- 아치 (반원을 조각으로)
	for i = 0, 12 do
		local a = math.pi * i / 12
		local p = Vector3.new(math.cos(a) * 23, 24 + math.sin(a) * 10, HZ + 2.4)
		Kit.Deco(
			s,
			"ArchSeg",
			Vector3.new(6.4, 2.4, 3),
			CFrame.new(p) * CFrame.Angles(0, 0, a + math.pi / 2),
			Kit.C.Gold,
			Enum.Material.Metal
		)
	end
	Kit.SignBoard(
		s,
		Kit.Face(Vector3.new(0, 29, HZ + 4.2), Vector3.new(0, 0, 1)),
		30,
		6,
		Color3.fromRGB(196, 40, 70),
		"낭만월드  NANGMAN WORLD",
		{
			TextColor = Color3.fromRGB(255, 240, 200),
			Light = true,
			Stroke = Color3.fromRGB(120, 20, 40),
		}
	)
	Kit.Part(s, "Canopy", Vector3.new(50, 1, 14), CFrame.new(0, 20.5, HZ + 8), Kit.C.White, Enum.Material.SmoothPlastic)
	local canopyLight = Kit.Deco(
		s,
		"CanopyLight",
		Vector3.new(46, 0.2, 10),
		CFrame.new(0, 19.9, HZ + 8),
		Kit.C.Lamp,
		Enum.Material.Neon
	)
	Kit.Spot(canopyLight, Enum.NormalId.Bottom, 30, 2, 90)
	-- 회전문 느낌 유리문 틀 (통과 가능)
	for x = -18, 18, 12 do
		Kit.Deco(s, "DoorFrame", Vector3.new(0.6, 20, 0.6), CFrame.new(x, 10, HZ), Kit.C.Gold, Enum.Material.Metal)
	end
	-- 북문 (호수 쪽)
	local n = Kit.Model(folder, "NorthGate")
	Kit.SignBoard(
		n,
		Kit.Face(Vector3.new(0, 21.5, -HZ - 1.4), Vector3.new(0, 0, -1)),
		22,
		3.4,
		Color3.fromRGB(40, 70, 130),
		"낭만 아일랜드 ROMANCE ISLAND →",
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
	Kit.SignBoard(
		n,
		Kit.Face(Vector3.new(0, 21.5, -HZ + 1.4), Vector3.new(0, 0, 1)),
		22,
		3.4,
		Color3.fromRGB(40, 70, 130),
		"← 낭만 아일랜드 ROMANCE ISLAND",
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
	Kit.SignBoard(
		s,
		Kit.Face(Vector3.new(0, 21.5, HZ - 1.4), Vector3.new(0, 0, -1)),
		22,
		3.4,
		Color3.fromRGB(196, 40, 70),
		"어서 오세요! WELCOME",
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
end

------------------------------------------------------------------------
-- 지붕 (유리 볼트)
------------------------------------------------------------------------

local function buildRoof(parent: Instance)
	local folder = Kit.Folder(parent, "Roof")
	local base = D.WallTop + 2
	local rise = D.RoofTop - base
	local N = 14
	local pts: { Vector3 } = {}
	for i = 0, N do
		local a = math.pi * i / N
		table.insert(pts, Vector3.new(0, base + math.sin(a) * rise, math.cos(a) * (HZ + 1)))
	end
	for i = 1, N do
		local a, b = pts[i], pts[i + 1]
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt(mid, mid + (b - a).Unit)
		Kit.Part(
			folder,
			"RoofGlass",
			Vector3.new(HX * 2 + 2, 0.5, len + 0.3),
			cf,
			Color3.fromRGB(196, 228, 246),
			Enum.Material.Glass,
			{
				Transparency = 0.62,
				Reflect = 0.1,
				Shadow = false,
			}
		)
	end
	-- 아치 리브
	for x = -HX, HX, 24 do
		for i = 1, N do
			local a = pts[i] + Vector3.new(x, -0.6, 0)
			local b = pts[i + 1] + Vector3.new(x, -0.6, 0)
			Kit.Beam(folder, "Rib", a, b, 1, 1.4, Kit.C.White, Enum.Material.Metal)
		end
	end
	-- 세로 보 (용마루 방향)
	for i = 2, N, 2 do
		local p = pts[i]
		Kit.Deco(
			folder,
			"Purlin",
			Vector3.new(HX * 2, 0.8, 0.8),
			CFrame.new(p + Vector3.new(0, -0.8, 0)),
			Kit.C.White,
			Enum.Material.Metal
		)
	end
	-- 양 끝 박공 (유리 부채꼴)
	for _, x in { -HX, HX } do
		local center = Vector3.new(x, base, 0)
		for i = 1, N do
			Kit.Triangle(
				folder,
				center,
				pts[i] + Vector3.new(x, 0, 0),
				pts[i + 1] + Vector3.new(x, 0, 0),
				Color3.fromRGB(176, 214, 236),
				Enum.Material.Glass,
				0.4
			)
		end
	end
	for _, tri in folder:GetChildren() do
		if tri.Name == "Tri" and tri:IsA("BasePart") then
			tri.Transparency = 0.55
			tri.CastShadow = false
		end
	end
	-- 용마루 금장식 + 밤 조명 띠
	local ridge = Kit.Deco(
		folder,
		"Ridge",
		Vector3.new(HX * 2 + 4, 1.4, 2),
		CFrame.new(0, D.RoofTop + 0.8, 0),
		Kit.C.Gold,
		Enum.Material.Metal
	)
	ridge.CastShadow = false
	local ridgeLed = Kit.Deco(
		folder,
		"RidgeLed",
		Vector3.new(HX * 2 + 4, 0.4, 0.6),
		CFrame.new(0, D.RoofTop + 1.7, 0),
		Color3.fromRGB(236, 226, 214),
		Enum.Material.Metal -- v8: 위에서 보면 하늘에 뜬 흰 선처럼 보여서 빛 끔
	)
	ridgeLed.CastShadow = false
end

------------------------------------------------------------------------
-- 1층 아이스링크 · 아트리움 장식
------------------------------------------------------------------------

local function buildRink(parent: Instance)
	local m = Kit.Model(parent, "IceRink")
	local hx, hz, r = Config.Game.Map.Rink.HalfX, Config.Game.Map.Rink.HalfZ, 14
	-- 빙판: 가운데 사각 + 모서리 원
	local ice = Color3.fromRGB(232, 246, 255)
	Kit.Part(m, "Ice", Vector3.new(hx * 2 - r * 2, 0.4, hz * 2), CFrame.new(0, 0.2, 0), ice, Enum.Material.Ice)
	Kit.Part(m, "Ice", Vector3.new(hx * 2, 0.4, hz * 2 - r * 2), CFrame.new(0, 0.2, 0), ice, Enum.Material.Ice)
	for _, cx in { -(hx - r), hx - r } do
		for _, cz in { -(hz - r), hz - r } do
			Kit.Part(
				m,
				"Ice",
				Vector3.new(0.4, r * 2, r * 2),
				CFrame.new(cx, 0.2, cz) * CFrame.Angles(0, 0, math.rad(90)),
				ice,
				Enum.Material.Ice,
				{
					Shape = Enum.PartType.Cylinder,
				}
			)
		end
	end
	-- 링크 바닥 라인 (빨강·파랑)
	Kit.Deco(
		m,
		"CenterLine",
		Vector3.new(1, 0.05, hz * 2 - 4),
		CFrame.new(0, 0.42, 0),
		Color3.fromRGB(220, 60, 70),
		Enum.Material.SmoothPlastic
	)
	for _, x in { -30, 30 } do
		Kit.Deco(
			m,
			"BlueLine",
			Vector3.new(0.8, 0.05, hz * 2 - 4),
			CFrame.new(x, 0.42, 0),
			Color3.fromRGB(60, 110, 220),
			Enum.Material.SmoothPlastic
		)
	end
	local circle = Kit.Deco(
		m,
		"CenterCircle",
		Vector3.new(0.05, 22, 22),
		CFrame.new(0, 0.41, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(60, 110, 220),
		Enum.Material.SmoothPlastic
	) :: Part
	circle.Shape = Enum.PartType.Cylinder
	Kit.Shape(
		Kit.Deco(
			m,
			"CenterCircleIn",
			Vector3.new(0.06, 20.6, 20.6),
			CFrame.new(0, 0.42, 0) * CFrame.Angles(0, 0, math.rad(90)),
			ice,
			Enum.Material.Ice
		),
		Enum.PartType.Cylinder
	)
	-- 펜스: 둥근 사각형 둘레 (출입구 2곳)
	local pts: { Vector3 } = {}
	local function arc(cx: number, cz: number, a0: number)
		for i = 0, 6 do
			local a = a0 + (math.pi / 2) * i / 6
			table.insert(pts, Vector3.new(cx + math.cos(a) * r, 0, cz + math.sin(a) * r))
		end
	end
	arc(hx - r, hz - r, 0)
	arc(-(hx - r), hz - r, math.pi / 2)
	arc(-(hx - r), -(hz - r), math.pi)
	arc(hx - r, -(hz - r), math.pi * 1.5)
	table.insert(pts, pts[1])
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local mid = (a + b) / 2
		-- 남북 가운데 출입구
		if not (math.abs(mid.X) < 6 and math.abs(mid.Z) > hz - 2) then
			local len = (b - a).Magnitude
			local cf = CFrame.lookAt(mid, b)
			Kit.Part(
				m,
				"Board",
				Vector3.new(0.6, 3.2, len + 0.2),
				cf * CFrame.new(0, 1.6, 0),
				Kit.C.White,
				Enum.Material.SmoothPlastic
			)
			Kit.Deco(
				m,
				"BoardTop",
				Vector3.new(0.9, 0.4, len + 0.2),
				cf * CFrame.new(0, 3.3, 0),
				Color3.fromRGB(60, 110, 220),
				Enum.Material.SmoothPlastic
			)
			Kit.Deco(
				m,
				"BoardGlass",
				Vector3.new(0.2, 3, len),
				cf * CFrame.new(0, 5, 0),
				Kit.C.Glass,
				Enum.Material.Glass
			).Transparency =
				0.75
		end
	end
	m:SetAttribute("Park_Zone", "IceRink")
	m:PivotTo(m:GetPivot() + Vector3.new(0, B1, 0))
end

local function buildAtriumDecor(parent: Instance)
	local folder = Kit.Folder(parent, "AtriumDecor")
	-- 층 사이 전구줄 (아트리움을 가로질러)
	for f = 2, 4 do
		local y = FLOORS[f] + 19
		for _, x in { -60, 60 } do
			Kit.LightString(folder, Vector3.new(x, y, -AZ), Vector3.new(x, y, AZ), 24, 5)
		end
	end
	-- 매달린 대형 배너 (세로)
	local banners = { "WELCOME", "낭만월드", "FRIENDS", "SMILE" }
	for i, x in { -150, -50, 50, 150 } do
		local top = Vector3.new(x, D.WallTop - 4, 0)
		Kit.Rod(folder, "BannerRod", top + Vector3.new(-4, 0, 0), top + Vector3.new(4, 0, 0), 0.25, Kit.C.Gold)
		local banner = Kit.Deco(
			folder,
			"Banner",
			Vector3.new(7, 22, 0.2),
			CFrame.new(top - Vector3.new(0, 11.4, 0)),
			Kit.C.Bright[i],
			Enum.Material.Fabric
		)
		Kit.Text(banner, banners[i], { Face = Enum.NormalId.Front, Font = Enum.Font.FredokaOne })
		Kit.Text(banner, banners[i], { Face = Enum.NormalId.Back, Font = Enum.Font.FredokaOne })
	end
	-- 지하 1층 링크 둘레 가로등·벤치 (서쪽 띠는 후룸 수로)
	-- v9: 가운데(x=0)는 출입문 → 링크 펜스 출입구로 가는 길이라 비워 둔다
	for _, x in { -46, -22, -8, 8, 22, 46 } do
		for _, z in { PZ - 4, -(PZ - 4) } do
			Kit.LampPost(folder, Vector3.new(x, B1, z), 11, true)
		end
	end
	for _, x in { -36, -15, 15, 36 } do
		Kit.Bench(folder, Kit.Face(Vector3.new(x, B1, PZ - 9), Vector3.new(0, 0, -1)))
		Kit.Bench(folder, Kit.Face(Vector3.new(x, B1, -(PZ - 9)), Vector3.new(0, 0, 1)))
	end
	-- 회랑 (2~4층): 안쪽 가장자리 가로등
	for f = 2, 4 do
		local y = FLOORS[f]
		for x = -200, 200, 50 do
			Kit.LampPost(folder, Vector3.new(x, y, AZ + 5), 9)
			Kit.LampPost(folder, Vector3.new(x, y, -AZ - 5), 9)
		end
	end
end

------------------------------------------------------------------------
-- 2F 세계 친구 광장 · 4F 하늘 정원 · E2 자리
------------------------------------------------------------------------

local FLAGS = {
	"🇰🇷",
	"🇺🇸",
	"🇯🇵",
	"🇧🇷",
	"🇵🇭",
	"🇮🇩",
	"🇬🇧",
	"🇲🇽",
	"🇹🇭",
	"🇻🇳",
	"🇫🇷",
	"🇩🇪",
	"🇨🇦",
	"🇦🇺",
	"🇪🇸",
	"🇹🇷",
}

local function buildWorldPlaza(parent: Instance)
	local m = Kit.Model(parent, "WorldPlaza")
	m:SetAttribute("Park_Zone", "WorldPlaza")
	local y = FLOORS[1]
	local c = Vector3.new(0, y, 112) -- 1층 남쪽 만남의 광장
	-- 바닥: 바다색 원 + 금색 테두리 + 나침반
	Kit.Shape(
		Kit.Deco(
			m,
			"Ring",
			Vector3.new(0.12, 50, 50),
			CFrame.new(c + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.Gold,
			Enum.Material.Metal
		),
		Enum.PartType.Cylinder
	)
	Kit.Shape(
		Kit.Deco(
			m,
			"Sea",
			Vector3.new(0.14, 47, 47),
			CFrame.new(c + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(70, 140, 210),
			Enum.Material.Marble
		),
		Enum.PartType.Cylinder
	)
	-- 대륙 느낌 조각 (추상)
	local lands = {
		{ Vector3.new(-12, 0, -6), Vector3.new(9, 0, 7) },
		{ Vector3.new(-9, 0, 8), Vector3.new(5, 0, 9) },
		{ Vector3.new(2, 0, -8), Vector3.new(6, 0, 5) },
		{ Vector3.new(3, 0, 3), Vector3.new(5, 0, 8) },
		{ Vector3.new(12, 0, -5), Vector3.new(11, 0, 7) },
		{ Vector3.new(15, 0, 9), Vector3.new(5, 0, 4) },
	}
	for _, l in lands do
		local p = Kit.Deco(
			m,
			"Land",
			Vector3.new(0.1, l[2].X, l[2].Z),
			CFrame.new(c + l[1] + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(150, 200, 120),
			Enum.Material.Marble
		) :: Part
		p.Shape = Enum.PartType.Cylinder
	end
	-- 가운데 지구본
	local globeC = c + Vector3.new(0, 9, 0)
	Kit.Part(
		m,
		"GlobeStand",
		Vector3.new(6, 2, 6),
		CFrame.new(c + Vector3.new(0, 1, 0)),
		Kit.C.Gold,
		Enum.Material.Metal
	)
	Kit.Pillar(m, "GlobeStem", 0.6, 4, c + Vector3.new(0, 2, 0), Kit.C.Gold, Enum.Material.Metal, true)
	local globe = Kit.Part(
		m,
		"Globe",
		Vector3.new(9, 9, 9),
		CFrame.new(globeC),
		Color3.fromRGB(80, 150, 220),
		Enum.Material.Glass,
		{
			Shape = Enum.PartType.Ball,
			Transparency = 0.15,
		}
	)
	globe.CanCollide = true
	for i = 0, 2 do
		Kit.Deco(
			m,
			"Meridian",
			Vector3.new(0.3, 10.4, 10.4),
			CFrame.new(globeC) * CFrame.Angles(0, math.rad(60 * i), 0),
			Kit.C.Gold,
			Enum.Material.Metal
		)
	end
	local glow = Kit.Deco(
		m,
		"GlobeCore",
		Vector3.new(4, 4, 4),
		CFrame.new(globeC),
		Color3.fromRGB(150, 220, 255),
		Enum.Material.Neon
	) :: Part
	glow.Shape = Enum.PartType.Ball
	glow.Transparency = 0.4
	Kit.Light(glow, 24, 1.2, Color3.fromRGB(150, 220, 255))
	-- 회전 (서버 회전은 복제 부하 → 클라이언트 Spin이 Attribute를 보고 돌린다)
	globe:SetAttribute("Park_Spin", 10)
	-- 국기 화분 원형 배치 (v8: 빙 둘러앉는 벤치 제거 → 꽃 화분 + 작은 국기 스탠드)
	local potColors = { Kit.C.White, Color3.fromRGB(255, 214, 226), Color3.fromRGB(214, 236, 255) }
	for i = 1, #FLAGS do
		local a = (i / #FLAGS) * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * 19, 0, math.sin(a) * 19)
		if p.Z < c.Z + 16 then
			local base = Kit.Face(p, c - p)
			Kit.Pot(m, p, potColors[(i % #potColors) + 1])
			Kit.Pillar(
				m,
				"FlagStand",
				0.12,
				5.4,
				(base * CFrame.new(1.8, 0, 0)).Position,
				Kit.C.Metal,
				Enum.Material.Metal,
				false
			)
			local flag =
				Kit.Deco(m, "FlagPlate", Vector3.new(2.4, 1.6, 0.2), base * CFrame.new(1.8, 4.4, 0), Kit.C.White)
			Kit.Text(flag, FLAGS[i], { Face = Enum.NormalId.Front, Font = Enum.Font.GothamBold })
			Kit.Text(flag, FLAGS[i], { Face = Enum.NormalId.Back, Font = Enum.Font.GothamBold })
		end
	end
	-- 광장 간판
	Kit.SignBoard(
		m,
		Kit.Face(c + Vector3.new(0, 15, -24), Vector3.new(0, 0, 1)),
		24,
		3.6,
		Color3.fromRGB(46, 90, 170),
		"세계 친구 광장 · WORLD FRIENDS PLAZA",
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
	-- 국기 기둥 줄 (뒤편)
	for i, x in { -21, -15, -9, -3, 3, 9, 15, 21 } do
		local base = c + Vector3.new(x, 0, -27)
		Kit.Pillar(m, "FlagPole", 0.2, 14, base, Kit.C.Metal, Enum.Material.Metal, false)
		local fl = Kit.Deco(
			m,
			"Flag",
			Vector3.new(3.2, 2.2, 0.1),
			CFrame.new(base + Vector3.new(1.7, 12.6, 0)),
			Kit.C.White,
			Enum.Material.Fabric
		)
		Kit.Text(fl, FLAGS[i], { Face = Enum.NormalId.Back, Font = Enum.Font.GothamBold })
		Kit.Text(fl, FLAGS[i], { Face = Enum.NormalId.Front, Font = Enum.Font.GothamBold })
	end
end

local function buildSkyGarden(parent: Instance)
	local folder = Kit.Folder(parent, "SkyGarden")
	local y = FLOORS[4]
	-- 하늘 정원 나무 (남동쪽은 파라오의 무덤, 남쪽 가운데는 하늘 무대 자리라 비움)
	for _, p in
		{
			Vector3.new(-252, y, -172),
			Vector3.new(252, y, -172),
			Vector3.new(-252, y, 172),
			Vector3.new(-120, y, -172),
			Vector3.new(130, y, 172),
		}
	do
		Kit.Planter(folder, p, 6, true, if (p.X + p.Z) % 3 == 0 then "Blossom" else "Round")
	end
end

-- 1층 간식 수레 3대 (Park_Snack → SnackService가 프롬프트를 붙임)
local function buildSnackCarts(parent: Instance)
	local folder = Kit.Folder(parent, "SnackCarts")
	type Cart = { at: Vector3, snack: string, label: string, color: Color3 }
	local carts: { Cart } = {
		{
			at = Vector3.new(-110, 0, 66),
			snack = "Churros",
			label = "츄러스 CHURROS",
			color = Color3.fromRGB(226, 70, 90),
		},
		{
			at = Vector3.new(110, 0, 66),
			snack = "CottonCandy",
			label = "솜사탕 COTTON CANDY",
			color = Color3.fromRGB(240, 120, 190),
		},
		{
			at = Vector3.new(64, 0, -64),
			snack = "IceCream",
			label = "아이스크림 ICE CREAM",
			color = Color3.fromRGB(90, 170, 230),
		},
	}
	for _, c in carts do
		local p = c.at
		local m = Kit.Model(folder, "Cart_" .. c.snack, true)
		Kit.Part(
			m,
			"Body",
			Vector3.new(7, 3.4, 3.6),
			CFrame.new(p + Vector3.new(0, 2.4, 0)),
			Kit.C.White,
			Enum.Material.SmoothPlastic
		)
		Kit.Deco(m, "Stripe", Vector3.new(7.1, 0.8, 3.7), CFrame.new(p + Vector3.new(0, 3.2, 0)), c.color)
		for _, sx in { -2.6, 2.6 } do
			Kit.Shape(
				Kit.Deco(
					m,
					"Wheel",
					Vector3.new(0.5, 1.6, 1.6),
					CFrame.new(p + Vector3.new(sx, 0.8, 1.9)),
					Kit.C.MetalDark,
					Enum.Material.Metal
				),
				Enum.PartType.Cylinder
			)
			Kit.Deco(
				m,
				"Pole",
				Vector3.new(0.25, 5, 0.25),
				CFrame.new(p + Vector3.new(sx, 6.6, 0)),
				Kit.C.Gold,
				Enum.Material.Metal
			)
		end
		Kit.Part(
			m,
			"Roof",
			Vector3.new(8.4, 0.5, 5),
			CFrame.new(p + Vector3.new(0, 9.2, 0)),
			c.color,
			Enum.Material.Fabric
		)
		Kit.SignBoard(m, CFrame.new(p + Vector3.new(0, 10.4, 0)), 7, 1.2, Kit.C.White, c.label, { TextColor = c.color })
		local anchor = Kit.Invisible(m, "SnackCounter", Vector3.new(1, 1, 1), CFrame.new(p + Vector3.new(0, 4.6, 0)))
		anchor.CanCollide = false
		anchor:SetAttribute("Park_Snack", c.snack)
	end
end

------------------------------------------------------------------------
-- 지하 1층 숲 + 링크 끝 자이로스코프 조형물 · 1층 퍼레이드 길 (공식 가이드맵 기준)
------------------------------------------------------------------------

local function buildUnderlandForest(parent: Instance)
	local folder = Kit.Folder(parent, "UnderlandForest")
	local grass = Color3.fromRGB(96, 150, 78)
	-- 링크 둘레 잔디 띠 (서쪽 띠는 후룸 수로)
	local rhx, rhz = Config.Game.Map.Rink.HalfX, Config.Game.Map.Rink.HalfZ
	Kit.Box(folder, "GrassN", -58, PX, B1, B1 + 0.18, -PZ, -rhz - 2, grass, Enum.Material.Grass)
	Kit.Box(folder, "GrassS", -58, PX, B1, B1 + 0.18, rhz + 2, PZ, grass, Enum.Material.Grass)
	Kit.Box(folder, "GrassE", rhx + 2, PX, B1, B1 + 0.18, -rhz - 2, rhz + 2, grass, Enum.Material.Grass)
	-- 숲 (커다란 나무 + 꽃 화단)
	-- v8: 나무를 벽에서 안쪽으로 (가지가 구덩이 벽을 뚫고 바깥 지하 홀로 삐져나오던 문제)
	-- 북쪽 띠는 롤러코스터가 낮게 지나가서 나무 대신 키 작은 덤불 (v9)
	for _, x in { -27, 27, 50 } do
		Kit.Bush(folder, Vector3.new(x, B1 + 0.2, -(PZ - 10)), 4)
		Kit.Tree(folder, Vector3.new(x, B1 + 0.2, PZ - 10), 1.1, if x % 2 == 0 then "Blossom" else "Round")
	end
	for _, z in { -26, 26 } do
		Kit.Tree(folder, Vector3.new(PX - 11, B1 + 0.2, z), if z < 0 then 0.8 else 1.1, "Round")
	end
	-- 자이로스코프 조형물 (링크 동쪽 끝): 받침 + 금색 고리 3개 + 빛나는 가운데 구
	local c = Vector3.new(PX - 9, B1, 0)
	Kit.Part(
		folder,
		"GyroBase",
		Vector3.new(2, 14, 14),
		CFrame.new(c + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(120, 90, 60),
		Enum.Material.Wood,
		{
			Shape = Enum.PartType.Cylinder,
		}
	)
	Kit.Pillar(folder, "GyroStem", 1.2, 8, c + Vector3.new(0, 2, 0), Kit.C.Gold, Enum.Material.Metal, true)
	local center = c + Vector3.new(0, 20, 0)
	-- 고리 3개: 각각 24조각 금속 띠로 둥글게 (원기둥은 속이 찬 원판이라 고리로 안 보임)
	for i, tilt in { 0, 55, -55 } do
		local r = 11 - i * 1.3
		local frame = CFrame.new(center) * CFrame.Angles(math.rad(tilt), math.rad(i * 40), 0)
		for k = 0, 23 do
			local a1 = k / 24 * math.pi * 2
			local a2 = (k + 1) / 24 * math.pi * 2
			local p1 = (frame * CFrame.new(math.cos(a1) * r, math.sin(a1) * r, 0)).Position
			local p2 = (frame * CFrame.new(math.cos(a2) * r, math.sin(a2) * r, 0)).Position
			Kit.Beam(folder, "GyroRing", p1, p2, 0.9, 1.6, Kit.C.Gold, Enum.Material.Metal)
		end
	end
	local orb = Kit.Shape(
		Kit.Deco(
			folder,
			"GyroOrb",
			Vector3.new(6, 6, 6),
			CFrame.new(center),
			Color3.fromRGB(255, 220, 140),
			Enum.Material.Neon
		),
		Enum.PartType.Ball
	)
	Kit.Light(orb, 30, 1.6)
end

local function buildParadeRoute(parent: Instance)
	local folder = Kit.Folder(parent, "ParadeRoute")
	local brick = Color3.fromRGB(200, 120, 100)
	local xh, zh, w = PX + 12, PZ + 12, 4
	Kit.Deco(folder, "ParadeS", Vector3.new(xh * 2, 0.06, w), CFrame.new(0, 0.04, zh), brick, Enum.Material.Brick)
	Kit.Deco(folder, "ParadeN", Vector3.new(xh * 2, 0.06, w), CFrame.new(0, 0.04, -zh), brick, Enum.Material.Brick)
	Kit.Deco(folder, "ParadeE", Vector3.new(w, 0.06, zh * 2), CFrame.new(xh, 0.04, 0), brick, Enum.Material.Brick)
	Kit.Deco(folder, "ParadeW", Vector3.new(w, 0.06, zh * 2), CFrame.new(-xh, 0.04, 0), brick, Enum.Material.Brick)
	for _, z in { -zh, zh } do
		for _, sx in { -1, 1 } do
			Kit.Deco(
				folder,
				"ParadeEdge",
				Vector3.new(xh * 2, 0.07, 0.3),
				CFrame.new(0, 0.05, z + sx * w / 2),
				Kit.C.Gold,
				Enum.Material.Metal
			)
		end
	end
	for _, x in { -xh, xh } do
		for _, sx in { -1, 1 } do
			Kit.Deco(
				folder,
				"ParadeEdge",
				Vector3.new(0.3, 0.07, zh * 2),
				CFrame.new(x + sx * w / 2, 0.05, 0),
				Kit.C.Gold,
				Enum.Material.Metal
			)
		end
	end
end

function Dome.Build(parent: Instance): Model
	local dome = Kit.Model(parent, "DreamDome")
	Kit.IndoorMode = true -- 실내 조명은 낮에도 켬
	Kit.Seed(1201)
	buildSlabs(dome)
	buildColumns(dome)
	buildEscalators(dome)
	buildElevators(dome)
	buildWalls(dome)
	buildEntrances(dome)
	buildShops(dome)
	buildRoof(dome)
	buildRink(dome)
	Hall.Build(dome)
	buildUnderlandForest(dome)
	buildParadeRoute(dome)
	buildAtriumDecor(dome)
	buildWorldPlaza(dome)
	buildSkyGarden(dome)
	RideMap.Build(dome)
	Venues.Build(dome)
	buildSnackCarts(dome)
	Underland.Build(dome)
	HallDecor.Build(dome, B1)
	Kit.IndoorMode = false
	return dome
end

return Dome
