--!strict
-- v13h: 링크 유리와 겹치던 상부 충돌벽 제거.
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
local Boutique = require(script.Parent.Boutique)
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
-- v13i: 층 번호 순서 ≠ 높이 순서 (1F 0, B1 -34, B2 -68, B3 -102, 링크 -136). 아래에서 위로 정렬한 목록
local BOTTOM_UP: { number } = { 0, 1, 2, 3, 4 }
table.sort(BOTTOM_UP, function(a: number, b: number): boolean
	return LEVEL(a) < LEVEL(b)
end)
local LOWEST_FLOOR = BOTTOM_UP[2] -- 링크 바로 위층 (그 밑면 = 링크 층 천장)
-- f 바로 위층의 바닥 높이 (맨 위층이면 nil)
local function levelAbove(f: number): number?
	for k, g in BOTTOM_UP do
		if g == f then
			local up = BOTTOM_UP[k + 1]
			return if up then LEVEL(up) else nil
		end
	end
	return nil
end
local SLAB = 2
local GROUND = D.GroundY -- v12: 바깥 땅 높이 (정문 층 바닥)
local NORTH_GATE_X = 0 -- 북문 (1F 북쪽 벽 가운데, 밖은 섬 다리)
local CLEAR = FLOORS[1] - FLOORS[2] - SLAB -- v13i: 지하 실내 높이
local FLOOR_LIGHT = Color3.fromRGB(242, 234, 222)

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

-- v13: lo = 아래층 번호, hi = 위층 번호 (높이 순서로 이웃한 두 층)
type Ramp = { lane: { number }, lo: number, hi: number, upZ: number, downZ: number }

local function rampsFor(sign: number): { Ramp }
	local list: { Ramp } = {}
	for k = 0, #BOTTOM_UP - 2 do
		local lo, hi = BOTTOM_UP[k + 1], BOTTOM_UP[k + 2]
		local lane = if k % 2 == 1 then LANE_A else LANE_B
		local l = { lane[1] * sign, lane[2] * sign }
		if k % 2 == 1 then
			table.insert(list, { lane = l, lo = lo, hi = hi, downZ = RAMP_LOW_Z, upZ = RAMP_HIGH_Z })
		else
			table.insert(list, { lane = l, lo = lo, hi = hi, downZ = RAMP_HIGH_Z, upZ = RAMP_LOW_Z })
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

-- v10: 위치는 Config.Game.Map.Elevators (서버 ElevatorService·클라이언트 ElevatorClient와 같이 씀)
local ELEVATORS: { { x: number, z: number } } = {}
for _, e in Config.Game.Map.Elevators.List do
	table.insert(ELEVATORS, { x = e.X, z = e.Z })
end
local ELEV_HALF = Config.Game.Map.Elevators.Half
local ELEV_DOOR_HALF = Config.Game.Map.Elevators.DoorHalf -- v11: 문 열리는 폭의 절반
local ELEV_DOOR_H = Config.Game.Map.Elevators.DoorH

-- 층 f 슬래브의 구멍 목록
local function holesFor(f: number): { Rect }
	local holes: { Rect } = {}
	for _, r in RAMPS do
		if r.hi == f then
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
	-- v13i: 겹친 격자판을 없애고 한 장의 석재로 마감한다.
	ground.Material = Enum.Material.Limestone
	ground.Color = Color3.fromRGB(211, 222, 224)
	local tones = {Color3.fromRGB(238, 226, 204), Color3.fromRGB(195, 212, 215), Color3.fromRGB(226, 204, 182), Color3.fromRGB(170, 175, 196)}
	for f = 1, 4 do
		local top = FLOORS[f]
		-- v13: 모든 층이 1F와 같은 넓이의 꽉 찬 바닥 + 가운데 링크까지 뚫린 구멍 (모서리 채움·난간은 Hall.Pit)
		local pieces = { rect(-HX, HX, -HZ, HZ) }
		local holes = holesFor(f)
		table.insert(holes, rect(-PX, PX, -PZ, PZ))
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
				slab.Material = Enum.Material.Limestone
				slab.Color = tones[f]
				if f == LOWEST_FLOOR then
					-- v8: 링크 층 천장 = 남색 밤하늘 + 별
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
		if f == LOWEST_FLOOR then
			continue
		end
		-- 천장 (아래층에서 보이는 슬래브 밑면 조명)
		local function overHole(x: number, z: number): boolean
			-- v12: 에스컬레이터 구멍 위 허공에 떠서 빛나던 천장 조명 네모 → 만들지 않음
			for _, h in holesFor(f) do
				if x > h.x1 - 4 and x < h.x2 + 4 and z > h.z1 - 4 and z < h.z2 + 4 then
					return true
				end
			end
			for _, r in RAMPS do
				local lx1, lx2 = math.min(r.lane[1], r.lane[2]), math.max(r.lane[1], r.lane[2])
				if
					x > lx1 - 4
					and x < lx2 + 4
					and z > math.min(r.upZ, r.downZ) - 6
					and z < math.max(r.upZ, r.downZ) + 6
				then
					return true
				end
			end
			return false
		end
		-- v13: 지하가 칙칙하다는 피드백 → 가장자리만이 아니라 천장 전체에 조명 격자 + 알록달록 가랜드·등불 줄
		local ceilY = top - SLAB
		local tint = ({
			[1] = Color3.fromRGB(255, 240, 214),
			[2] = Color3.fromRGB(230, 244, 255),
			[3] = Color3.fromRGB(255, 232, 246),
		})[f] or Color3.fromRGB(255, 240, 220)
		for x = -240, 240, 48 do
			for z = -168, 168, 42 do
				if overHole(x, z) then
					continue
				end
				-- 가운데 구멍(팔각) 위는 건너뜀
				if math.abs(x) < D.PitHalfX + 8 and math.abs(z) < D.PitHalfZ + 8 then
					continue
				end
				local panel = Kit.Deco(
					folder,
					"CeilLight",
					Vector3.new(8, 0.2, 8),
					CFrame.new(x, ceilY - 0.15, z),
					Color3.fromRGB(255, 250, 238),
					Enum.Material.Neon
				)
				local l = Instance.new("SurfaceLight")
				l.Face = Enum.NormalId.Bottom
				l.Range = 44
				l.Brightness = 1.55
				l.Color = tint
				l.Parent = panel
			end
		end
		-- 가랜드(삼각 깃발) + 전구 줄: 구멍 양옆 날개 위를 동서로 가로지름
		for _, z in { -150, -105, 105, 150 } do
			for _, side in { -1, 1 } do
				local xa, xb = side * 96, side * 236
				Kit.Bunting(folder, Vector3.new(xa, ceilY - 1, z), Vector3.new(xb, ceilY - 1, z), 30, 3)
				Kit.LightString(
					folder,
					Vector3.new(xa, ceilY - 1.6, z + 8),
					Vector3.new(xb, ceilY - 1.6, z + 8),
					26,
					2.4
				)
			end
		end
		for _, x in { -170, 170 } do
			Kit.Bunting(folder, Vector3.new(x, ceilY - 1, -60), Vector3.new(x, ceilY - 1, 60), 16, 2.4)
		end
	end
end

local function buildColumns(parent: Instance)
	local folder = Kit.Folder(parent, "Columns")
	local spots: { Vector3 } = {}
	for x = -AX, AX, 57 do
		-- v13d: x=0 기둥은 정문에서 들어오는 붉은 벽돌 길 한가운데를 막고 서 있었음 → 뺌
		if math.abs(x) < 1 then
			continue
		end
		-- v13d: 남쪽 x -114 기둥은 스쿨룩 부티크(x -150~-76) 간판 정면을 가렸음 → 뺌
		if not (x > -154 and x < -72) then
			table.insert(spots, Vector3.new(x, 0, AZ + 1.6))
		end
		table.insert(spots, Vector3.new(x, 0, -AZ - 1.6))
	end
	for _, z in { -74, 0, 74 } do
		table.insert(spots, Vector3.new(AX + 1.6, 0, z))
		table.insert(spots, Vector3.new(-AX - 1.6, 0, z))
	end
	for _, p in spots do
		-- v13: 링크 층 바닥부터 지붕까지 모든 층을 꿰뚫는 기둥
		Kit.Pillar(
			folder,
			"Column",
			2,
			D.WallTop - B1,
			p + Vector3.new(0, B1, 0),
			Kit.C.White,
			Enum.Material.Marble,
			true
		)
		Kit.Part(
			folder,
			"ColumnBase",
			Vector3.new(4.4, 1.6, 4.4),
			CFrame.new(p + Vector3.new(0, B1 + 0.8, 0)),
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

local ESC_SPEED = 7 -- 에스컬레이터 속도 (스터드/초, 경사면 따라)

local function buildEscalators(parent: Instance)
	local folder = Kit.Folder(parent, "Escalators")
	for _, r in RAMPS do
		local x1, x2 = math.min(r.lane[1], r.lane[2]), math.max(r.lane[1], r.lane[2])
		local cx = (x1 + x2) / 2
		local w = x2 - x1
		local yLow = LEVEL(r.lo)
		local yHigh = LEVEL(r.hi)
		local rise = yHigh - yLow
		local run = math.abs(r.upZ - r.downZ)
		local dirZ = if r.upZ > r.downZ then 1 else -1
		local center = Vector3.new(cx, yLow + rise / 2, (r.upZ + r.downZ) / 2)
		-- WedgePart: 높은 쪽이 로컬 +Z(뒤). 뒤가 올라가는 방향을 보게 → LookVector = 내려가는 방향
		-- v11: 진짜 에스컬레이터 — 레인을 두 줄로 나눠 한 줄은 올라가고 한 줄은 내려간다.
		--      경사면(WedgePart)에 AssemblyLinearVelocity를 줘서 서 있기만 해도 실려 간다 (컨베이어).
		--      디딤판 줄(EscStep)은 클라이언트 EscalatorClient가 경사를 따라 흘려 보낸다.
		local slopeLen = math.sqrt(rise * rise + run * run)
		local upDir = Vector3.new(0, rise, r.upZ - r.downZ).Unit
		local topCf = CFrame.lookAt(center, Vector3.new(cx, yHigh, r.upZ))
		local inner = w - 2.4
		local half = (inner - 0.6) / 2
		for k, sgn in { 1, -1 } do
			local lx = cx - inner / 2 + half / 2 + (k - 1) * (half + 0.6)
			local lc = Vector3.new(lx, center.Y, center.Z)
			local body = Kit.Part(
				folder,
				"Escalator",
				Vector3.new(half, rise, run),
				CFrame.lookAt(lc, lc + Vector3.new(0, 0, -dirZ)),
				Color3.fromRGB(228, 230, 236),
				Enum.Material.SmoothPlastic,
				{ Class = "WedgePart" }
			)
			body.AssemblyLinearVelocity = upDir * ESC_SPEED * sgn
			body:SetAttribute("Park_EscDir", sgn)
			Kit.Deco(
				folder,
				"Tread",
				Vector3.new(half - 0.1, 0.1, slopeLen),
				CFrame.new(lx - cx, 0, 0) * topCf * CFrame.new(0, 0.06, 0),
				Kit.C.MetalDark,
				Enum.Material.DiamondPlate
			)
			-- 흘러가는 디딤판 줄 (클라이언트가 A→B로 반복 이동, 내려가는 줄은 B→A)
			local lane = Kit.Folder(folder, "EscLane")
			local a = Vector3.new(lx, yLow + 0.18, r.downZ)
			local bb = Vector3.new(lx, yHigh + 0.18, r.upZ)
			lane:SetAttribute("Park_EscA", if sgn > 0 then a else bb)
			lane:SetAttribute("Park_EscB", if sgn > 0 then bb else a)
			lane:SetAttribute("Park_EscWidth", half - 0.3)
			-- 바닥 진입판 (빗살 철판 + 방향 화살표)
			for _, e in { a + Vector3.new(0, 0, -dirZ * 1.2), bb + Vector3.new(0, 0, dirZ * 1.2) } do
				local plate = Kit.Deco(
					folder,
					"CombPlate",
					Vector3.new(half, 0.12, 2.4),
					CFrame.new(e + Vector3.new(0, -0.1, 0)),
					Color3.fromRGB(190, 194, 204),
					Enum.Material.DiamondPlate
				)
				plate.Reflectance = 0.15
			end
			local arrowAt = if sgn > 0 then a else bb
			local arrowDir = if sgn > 0 then -dirZ else dirZ
			local arrow = Kit.Deco(
				folder,
				"EscArrow",
				Vector3.new(half - 0.6, 0.05, 1.6),
				CFrame.new(arrowAt + Vector3.new(0, -0.02, arrowDir * 2.2)),
				if sgn > 0 then Color3.fromRGB(90, 200, 130) else Color3.fromRGB(230, 110, 90),
				Enum.Material.SmoothPlastic -- v12: 빛나는 네모 없앰 (네온 → 일반 색판)
			)
			Kit.Text(arrow, if sgn > 0 then "▲ UP" else "▼ DOWN", { Face = Enum.NormalId.Top, Light = true })
		end
		-- 가운데 칸막이 (검은 고무 손잡이 + 은색 판)
		Kit.Beam(
			folder,
			"EscDivider",
			Vector3.new(cx, yLow + 1, r.downZ),
			Vector3.new(cx, yHigh + 1, r.upZ),
			0.5,
			2,
			Kit.C.Metal,
			Enum.Material.Metal
		)
		Kit.Beam(
			folder,
			"EscHandrail",
			Vector3.new(cx, yLow + 2.1, r.downZ),
			Vector3.new(cx, yHigh + 2.1, r.upZ),
			0.6,
			0.3,
			Color3.fromRGB(24, 24, 28),
			Enum.Material.Rubber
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
		-- 위층 구멍 둘레 난간 (긴 두 변 + 아래쪽 끝)
		local far = r.downZ + (if dirZ > 0 then -2 else 2)
		Kit.GlassRail(folder, Vector3.new(x1, yHigh, far), Vector3.new(x1, yHigh, r.upZ))
		Kit.GlassRail(folder, Vector3.new(x2, yHigh, far), Vector3.new(x2, yHigh, r.upZ))
		Kit.GlassRail(folder, Vector3.new(x1, yHigh, far), Vector3.new(x2, yHigh, far))
		-- 층 안내판: v12 천장에 매단다 (램프 아래쪽 입구 바로 위 천장 = 위층 슬래브 밑면)
		local ceil = yHigh - SLAB
		local signPos = Vector3.new(cx, ceil - 2.4, r.downZ - dirZ * 3)
		for _, sx in { -3, 3 } do
			Kit.Rod(
				folder,
				"SignHanger",
				signPos + Vector3.new(sx, 0.9, 0),
				Vector3.new(signPos.X + sx, ceil, signPos.Z),
				0.12,
				Kit.C.MetalDark
			)
		end
		Kit.SignBoard(
			folder,
			CFrame.lookAt(signPos, signPos - Vector3.new(0, 0, dirZ)),
			8,
			1.8,
			Color3.fromRGB(40, 60, 110),
			"▲ " .. D.FloorNames[r.hi] .. "   ▼ " .. D.FloorNames[r.lo],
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
		m:SetAttribute("Park_ElevIndex", i)
		local top = D.WallTop
		local h = ELEV_HALF
		-- 유리 승강로 4면 (아트리움 쪽 정면 = -Z)
		local faces = {
			{ Vector3.new(0, 0, -h), Vector3.new(h * 2, 0, 0.3) },
			{ Vector3.new(0, 0, h), Vector3.new(h * 2, 0, 0.3) },
			{ Vector3.new(-h, 0, 0), Vector3.new(0.3, 0, h * 2) },
			{ Vector3.new(h, 0, 0), Vector3.new(0.3, 0, h * 2) },
		}
		for fi, fc in faces do
			if fi == 1 then
				continue -- v11: 정면(-Z)은 층마다 문틀 + 유리로 따로 짓는다
			end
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
		-- v11: 진짜 엘리베이터처럼 — 층마다 스테인리스 문틀(양옆 판 + 위 머리판 + 층 표시), 가운데로 열리는 문(클라이언트),
		--      문 옆 호출 버튼 하나(▲▼), 칸 안에서 층 버튼을 직접 누름(ElevatorClient). 칸은 클라이언트가 그리고 움직인다.
		--      문이 닫혀 있을 땐 문 자리에 보이지 않는 벽(LandingBlock, 서버가 켜고 끔)
		local OW = ELEV_DOOR_HALF
		local steel = Color3.fromRGB(196, 200, 208)
		local fz = e.z - h
		for f = 0, 4 do
			local y = LEVEL(f)
			local y1 = levelAbove(f) or top
			local doorTop = y + ELEV_DOOR_H
			-- 문틀 양옆 판 + 머리판
			for _, sx in { -1, 1 } do
				local jw = h - OW
				local jamb = Kit.Part(
					m,
					"LandingJamb",
					Vector3.new(jw, ELEV_DOOR_H + 1, 0.5),
					CFrame.new(e.x + sx * (OW + jw / 2), y + (ELEV_DOOR_H + 1) / 2, fz - 0.1),
					steel,
					Enum.Material.Metal
				)
				jamb.Reflectance = 0.25
			end
			local header = Kit.Part(
				m,
				"LandingHeader",
				Vector3.new(OW * 2, 1, 0.5),
				CFrame.new(e.x, doorTop + 0.5, fz - 0.1),
				steel,
				Enum.Material.Metal
			)
			header.Reflectance = 0.25
			-- 층 표시판 (머리판 위)
			local ind = Kit.Deco(
				m,
				"FloorIndicator",
				Vector3.new(2.4, 0.9, 0.1),
				CFrame.new(e.x, doorTop + 0.5, fz - 0.4),
				Color3.fromRGB(20, 20, 26),
				Enum.Material.SmoothPlastic
			)
			Kit.Text(
				ind,
				D.FloorNames[f] .. " ⇅",
				{ Face = Enum.NormalId.Front, TextColor = Color3.fromRGB(255, 170, 60), Light = true }
			)
			-- 문 위 유리 (다음 층까지)
			if y1 - (doorTop + 1) > 0.5 then
				Kit.Part(
					m,
					"ShaftGlass",
					Vector3.new(h * 2, y1 - (doorTop + 1), 0.3),
					CFrame.new(e.x, (doorTop + 1 + y1) / 2, fz),
					Kit.C.Glass,
					Enum.Material.Glass,
					{ Transparency = 0.6, Shadow = false }
				)
			end
			-- 문턱 (스테인리스 띠) + 문 앞 바닥 마감 (대리석 판 + 금 테두리)
			Kit.Deco(
				m,
				"Sill",
				Vector3.new(OW * 2, 0.08, 0.9),
				CFrame.new(e.x, y + 0.04, fz - 0.45),
				steel,
				Enum.Material.Metal
			)
			Kit.Deco(
				m,
				"LobbyTile",
				Vector3.new(h * 2 + 3, 0.06, 5),
				CFrame.new(e.x, y + 0.03, fz - 3.4),
				Color3.fromRGB(236, 232, 226),
				Enum.Material.Marble
			)
			Kit.Deco(
				m,
				"LobbyTileEdge",
				Vector3.new(h * 2 + 3.4, 0.05, 5.4),
				CFrame.new(e.x, y + 0.02, fz - 3.4),
				Kit.C.Gold,
				Enum.Material.Metal
			)
			-- 승강로 구멍 둘레 마감 띠 (바닥 슬래브 잘린 면 가림)
			if f >= 1 then
				for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
					local sx, sz = side[1], side[2]
					local len = h * 2 + 1.6
					Kit.Deco(
						m,
						"HoleTrim",
						Vector3.new(if sx == 0 then len else 0.8, 0.08, if sz == 0 then len else 0.8),
						CFrame.new(e.x + sx * (h + 0.4), y + 0.04, e.z + sz * (h + 0.4)),
						steel,
						Enum.Material.Metal
					)
				end
			end
			-- 문 자리 보이지 않는 벽 (서버 ElevatorService가 문 열릴 때만 끔)
			local block = Kit.Invisible(
				m,
				"LandingBlock",
				Vector3.new(OW * 2, ELEV_DOOR_H, 0.6),
				CFrame.new(e.x, y + ELEV_DOOR_H / 2, fz)
			)
			block:SetAttribute("Park_ElevFloor", f)
			-- (v11: 승강로 바닥은 없음 — 칸 바닥은 각 화면의 칸이 직접 부딪힘. 문은 칸이 있을 때만 열림)
			-- 호출 버튼 판 (오른쪽 문틀, ▲▼ 한 개) — 누르면 칸이 이 층으로 온다
			local panelPos = Vector3.new(e.x + OW + (h - OW) / 2, y + 4.2, fz - 0.45)
			local panel = Kit.Part(
				m,
				"CallPanel",
				Vector3.new(0.9, 1.6, 0.12),
				CFrame.lookAt(panelPos, panelPos - Vector3.new(0, 0, 1)),
				Color3.fromRGB(150, 156, 166),
				Enum.Material.Metal
			)
			for k, dy in { 0.35, -0.35 } do
				local btn = Kit.Shape(
					Kit.Deco(
						m,
						"CallButton",
						Vector3.new(0.12, 0.42, 0.42),
						panel.CFrame * CFrame.new(0, dy, -0.08) * CFrame.Angles(0, math.pi / 2, 0),
						Color3.fromRGB(255, 236, 200),
						Enum.Material.Neon
					),
					Enum.PartType.Cylinder
				)
				btn:SetAttribute("Park_CallDir", if k == 1 then 1 else -1)
			end
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "ElevatorPrompt"
			prompt.ActionText = "Call"
			prompt.ObjectText = "Elevator"
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 7
			prompt.RequiresLineOfSight = false
			prompt.Style = Enum.ProximityPromptStyle.Default
			prompt:SetAttribute("Park_Prompt", "ElevCall")
			prompt:SetAttribute("Park_ElevFloor", f)
			prompt:SetAttribute("Park_ElevIndex", i)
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
-- v13: 가짜 가게(벽에 붙은 빈 상자) 대신 제대로 된 옷가게 하나 (Boutique.luau, 안에 들어가서 둘러보는 가게)
--   머리띠 가게는 이 안의 머리띠 벽으로 합침. 나머지 벽은 전부 상호작용 없는 마을 벽.
--   x -150 ~ -76 (엘리베이터·에스컬레이터 x -70~-50 비킴), 앞면 z 160 (기둥 z 149.6 앞), 뒤 z 198
local SPECIALS: { Special } = {
	{
		floor = 1,
		wall = "S",
		a = -150,
		b = -76,
		name = "스쿨룩 부티크 SCHOOL LOOK BOUTIQUE",
		kind = "Goods",
		prompt = "Wardrobe",
	},
}
local BOUTIQUE_FRONT_Z = 160

-- 벽 하나를 가게로 채운다. wall: "S" 남(정면 -Z), "N" 북(정면 +Z), "W" 서(정면 +X), "E" 동(정면 -X)
-- v13h: 지하 네 층의 바깥 벽을 층별 회랑으로 교체한다. 전면은 기존 경계에서 더 나오지 않는다.
local function gallery(parent: Instance, base: CFrame, length: number, floor: number)
	local v, cf = Vector3.new, CFrame.new
	local m = Kit.Model(parent, "Gallery" .. floor)
	local c = Color3.fromRGB
	local dark = ({[0] = c(43, 69, 102), [2] = c(31, 45, 73), [3] = c(85, 54, 62), [4] = c(30, 26, 60)})[floor]
	local tint = ({[0] = c(170, 239, 255), [2] = c(76, 226, 206), [3] = c(255, 193, 117), [4] = c(172, 138, 255)})[floor]
	local brass = c(233, 187, 112)
	local neon, metal = Enum.Material.Neon, Enum.Material.Metal
	Kit.Part(m, "GalleryWall", v(length, CLEAR, Shops.Depth), base * cf(0, CLEAR / 2, Shops.Depth / 2), dark, Enum.Material.Slate)
	local count = math.max(1, math.floor(length / 26))
	local span = length / count
	-- 긴 벽은 짧은 구간별로 금속 띠와 조명을 나누어 그린다.
	for i = 1, count do
		local axis = base * cf(-length / 2 + span * (i - 0.5), 0, 0)
		local function detail(size: Vector3, frame: CFrame, color: Color3, mat: Enum.Material)
			Kit.Deco(m, "GalleryTrim", size, axis * frame, color, mat)
		end
		detail(v(span, 2, 0.32), cf(0, 1, 0), dark:Lerp(brass, 0.24), metal)
		detail(v(span, 0.18, 0.34), cf(0, 2.1, 0), tint, neon)
		detail(v(span, 0.4, 0.6), cf(0, 20.8, 0), brass, metal)
		detail(v(0.65, 18, 0.6), cf(0.5 - span / 2, 11.4, 0), brass, metal)
		local center = cf(0, 11, -0.1)
		if floor == 2 then
			for k = -2, 2 do
				local h = 3 + 8 * math.sin(i * 1.1 + k * 0.92)^2
				detail(v(1.6, h, 0.26), cf(k * 2.4, 5 + h / 2, 0), dark:Lerp(tint, 0.48), metal)
				detail(v(1.6, 0.42, 0.3), cf(k * 2.4, 5.2 + h, 0), tint, neon)
			end
		elseif floor == 3 then
			for side = -1, 1, 2 do
				detail(v(0.36, 10, 0.4), cf(side * 5, 8, 0), brass, metal)
				detail(v(0.37, 7.1, 0.37), cf(side * 2.5, 15.5, 0) * CFrame.Angles(0, 0, side * math.pi / 4), brass, metal)
			end
			detail(v(0.12, 5, 0.28), cf(0, 15.5, 0), brass, metal)
			Kit.Shape(Kit.Deco(m, "Pendant", v(2.7, 2.7, 2.7), axis * center, tint, neon), Enum.PartType.Ball)
		elseif floor == 4 then
			local face = axis * center * CFrame.Angles(0, math.pi / 2, 0)
			Kit.Shape(Kit.Deco(m, "Eclipse", v(0.32, 10, 10), face, tint, neon), Enum.PartType.Cylinder)
			Kit.Shape(Kit.Deco(m, "Shadow", v(0.45, 9.6, 9.6), face * cf(0, 0.48, math.sin(i) * 1.4), dark, Enum.Material.SmoothPlastic), Enum.PartType.Cylinder)
			detail(v(math.min(18, span - 2), 0.19, 0.15), center * cf(0, 0, -0.36) * CFrame.Angles(0, 0, 0.32), brass, neon)
		else
			for k = 0, 2 do
				local arm = center * CFrame.Angles(0, 0, math.pi * k / 3)
				detail(v(0.25, 12, 0.24), arm, tint, neon)
				for side = -1, 1, 2 do
					detail(v(1.35, 1.35, 0.22), arm * cf(0, 4.6 * side, -0.06) * CFrame.Angles(0, 0, math.pi / 4), brass, metal)
				end
			end
		end
	end
end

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
				Shops.TownWall(parent, base, len, 22, true)
			else
				gallery(parent, base, len, f)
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
	-- v11: 정글 후룸 철거 → 북서 1층 벽은 일반 벽·가게로
	{ floor = 1, wall = "N", a = 86, b = HX - 1 }, -- 사막의 모험 궁전 (v13: 거대한 닫힌 건물, 탑 x 88~)
	{ floor = 1, wall = "E", a = -HZ, b = -63 }, -- 사막의 모험 궁전 동쪽 (DesertVoyage EastFill이 막음)
	{ floor = 4, wall = "N", a = -36, b = 36 }, -- 스타 크루저 건물
	-- v13h: 이동 전 좌표 때문에 남쪽 회랑이 현재 무덤 안을 가로질렀다.
	{ floor = 4, wall = "S", a = Config.Game.Map.Mummy.X1 - 1, b = Config.Game.Map.Mummy.X2 + 1 },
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
			-- 정문·북문 (1F = 바깥 땅 높이)
			table.insert(skipS, { -30, 30 }) -- 정문
			table.insert(skipN, { NORTH_GATE_X - 18, NORTH_GATE_X + 18 }) -- 북문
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
	-- 특별 가게 = 옷가게 (Boutique)
	for _, sp in SPECIALS do
		-- 문은 x -95 (정면 앞 돔 기둥 x -114를 피해서)
		Boutique.Build(folder, sp.a, sp.b, BOUTIQUE_FRONT_Z, HZ - 2, FLOORS[sp.floor], -95)
	end
	-- v13: 네 모서리 (남북 벽 가게 끝 ~ 동서 벽 가게 끝 사이 틈) 막기 — 모든 층
	for f = 0, 4 do
		local y = LEVEL(f)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local xa, xb = sx * (HX - 1), sx * (HX - 1 - Shops.Depth - 2)
				local za, zb = sz * (HZ - 1), sz * cornerZ
				Kit.Box(
					folder,
					"CornerFill",
					math.min(xa, xb),
					math.max(xa, xb),
					y,
					y + CLEAR,
					math.min(za, zb),
					math.max(za, zb),
					Color3.fromRGB(236, 226, 212),
					Enum.Material.Plaster
				)
			end
		end
	end
end

local function buildWalls(parent: Instance)
	local folder = Kit.Folder(parent, "Walls")
	-- v12: 바깥 땅이 GROUND(예전 4F 높이)로 올라감 → 땅 아래(B1 바닥 ~ GROUND)는 통째로 석재 벽 (지하),
	--      땅 위(GROUND ~ 벽 꼭대기)만 유리 커튼월. 정문·북문 틈은 땅 위 높이에만 낸다.
	local top = D.WallTop
	Kit.Box(folder, "UnderWallS", -HX - 2, HX + 2, B1 - 2, GROUND, HZ - 1, HZ + 1, Kit.C.Stone, Enum.Material.Limestone)
	Kit.Box(
		folder,
		"UnderWallN",
		-HX - 2,
		HX + 2,
		B1 - 2,
		GROUND,
		-HZ - 1,
		-HZ + 1,
		Kit.C.Stone,
		Enum.Material.Limestone
	)
	Kit.Box(folder, "UnderWallW", -HX - 1, -HX + 1, B1 - 2, GROUND, -HZ, HZ, Kit.C.Stone, Enum.Material.Limestone)
	Kit.Box(folder, "UnderWallE", HX - 1, HX + 1, B1 - 2, GROUND, -HZ, HZ, Kit.C.Stone, Enum.Material.Limestone)
	type WallDef = { name: string, cf: CFrame, len: number, gaps: { { number } } }
	local walls: { WallDef } = {
		{ name = "South", cf = CFrame.new(0, GROUND, HZ), len = HX * 2, gaps = { { -24, 24 } } },
		{
			name = "North",
			-- 북쪽은 로컬 x가 뒤집혀 있음 (Angles π) → 월드 x = -로컬 x
			cf = CFrame.new(0, GROUND, -HZ) * CFrame.Angles(0, math.pi, 0),
			len = HX * 2,
			gaps = { { -NORTH_GATE_X - 14, -NORTH_GATE_X + 14 } },
		},
		{ name = "West", cf = CFrame.new(-HX, GROUND, 0) * CFrame.Angles(0, -math.pi / 2, 0), len = HZ * 2, gaps = {} },
		{ name = "East", cf = CFrame.new(HX, GROUND, 0) * CFrame.Angles(0, math.pi / 2, 0), len = HZ * 2, gaps = {} },
	}
	local H = top - GROUND
	local DOOR_H = 20
	for _, wd in walls do
		local m = Kit.Model(folder, "Wall" .. wd.name)
		local segs: { { number } } = { { -wd.len / 2, wd.len / 2 } }
		for _, g in wd.gaps do
			local n: { { number } } = {}
			for _, sg in segs do
				if g[2] <= sg[1] or g[1] >= sg[2] then
					table.insert(n, sg)
				else
					if g[1] > sg[1] then
						table.insert(n, { sg[1], g[1] })
					end
					if g[2] < sg[2] then
						table.insert(n, { g[2], sg[2] })
					end
				end
			end
			segs = n
		end
		-- 땅 위 석재 띠 (0~3) + 유리 커튼월 (3~꼭대기), 문 자리 비움
		for _, sg in segs do
			local len = sg[2] - sg[1]
			local cx = (sg[1] + sg[2]) / 2
			Kit.Part(
				m,
				"Stone",
				Vector3.new(len, 3, 2),
				wd.cf * CFrame.new(cx, 1.5, 0),
				Kit.C.Stone,
				Enum.Material.Limestone
			)
			Kit.Part(
				m,
				"Curtain",
				Vector3.new(len, H - 3, 0.8),
				wd.cf * CFrame.new(cx, 3 + (H - 3) / 2, 0),
				Color3.fromRGB(150, 196, 226),
				Enum.Material.Glass,
				{ Transparency = 0.45, Reflect = 0.15, Shadow = false }
			)
		end
		-- 문 위 (DOOR_H 위로 막기)
		for _, g in wd.gaps do
			local gl = g[2] - g[1]
			Kit.Part(
				m,
				"Over",
				Vector3.new(gl, H - DOOR_H, 0.8),
				wd.cf * CFrame.new((g[1] + g[2]) / 2, DOOR_H + (H - DOOR_H) / 2, 0),
				Color3.fromRGB(150, 196, 226),
				Enum.Material.Glass,
				{ Transparency = 0.45, Reflect = 0.15, Shadow = false }
			)
			Kit.Deco(
				m,
				"DoorHead",
				Vector3.new(gl + 1, 1.2, 2.2),
				wd.cf * CFrame.new((g[1] + g[2]) / 2, DOOR_H, 0),
				Kit.C.Gold,
				Enum.Material.Metal
			)
		end
		-- v13i: 넓은 유리벽에 수평 보를 넣어 빈 구멍처럼 보이던 구간의 경계를 읽게 한다.
		for _, height in {45,70,93} do
			Kit.Deco(m,"Clerestory",Vector3.new(wd.len,1.25,1.9),wd.cf*CFrame.new(0,height,0),Kit.C.Cream,Enum.Material.Metal)
			Kit.Deco(m,"Sill",Vector3.new(wd.len,0.2,2.12),wd.cf*CFrame.new(0,height-0.64,0),Kit.C.Gold,Enum.Material.Metal)
		end
		local mull = math.floor(wd.len / 12)
		for i = 0, mull do
			local x = -wd.len / 2 + wd.len * i / mull
			local inGap = false
			for _, g in wd.gaps do
				if x > g[1] - 0.5 and x < g[2] + 0.5 then
					inGap = true
				end
			end
			Kit.Deco(
				m,
				"Mullion",
				Vector3.new(0.8, if inGap then H - DOOR_H else H, 1.2),
				wd.cf * CFrame.new(x, if inGap then DOOR_H + (H - DOOR_H) / 2 else H / 2, 0.2),
				Kit.C.White,
				Enum.Material.Metal
			)
		end
		Kit.Deco(
			m,
			"Transom",
			Vector3.new(wd.len, 0.8, 1.2),
			wd.cf * CFrame.new(0, DOOR_H + 2, 0.2),
			Kit.C.White,
			Enum.Material.Metal
		)
		Kit.Part(
			m,
			"TopBeam",
			Vector3.new(wd.len + 2, 2, 3),
			wd.cf * CFrame.new(0, H + 1, 0),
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
		"로범월드  ROBUM WORLD",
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
		Kit.Face(Vector3.new(NORTH_GATE_X, 21.5, -HZ - 1.4), Vector3.new(0, 0, -1)),
		22,
		3.4,
		Color3.fromRGB(40, 70, 130),
		"로범 아일랜드 ROBUM ISLAND →",
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
	Kit.SignBoard(
		n,
		Kit.Face(Vector3.new(NORTH_GATE_X, 21.5, -HZ + 1.4), Vector3.new(0, 0, 1)),
		22,
		3.4,
		Color3.fromRGB(40, 70, 130),
		"← 로범 아일랜드 ROBUM ISLAND",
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
	-- v12: 정문·북문은 맨 위층(바깥 땅 높이)에 있다 → 지은 뒤 통째로 GROUND만큼 올림
	for _, gate in { s, n } do
		gate:PivotTo(gate:GetPivot() + Vector3.new(0, GROUND, 0))
	end
end

------------------------------------------------------------------------
-- 지붕 (유리 볼트)
------------------------------------------------------------------------

local function buildRoof(parent: Instance)
	local folder = Kit.Folder(parent, "Roof")
	local base = D.WallTop + 2
	local rise = D.RoofTop - base
	local N = 24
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
	for rib = 0, 20 do
		local x = -HX + rib * HX / 10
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
	-- v13i: 커튼월과 지붕 이음부를 닫고 양끝에 아치형 테두리를 맞춘다.
	for side = -1, 1, 2 do
		Kit.Part(folder, "Cornice", Vector3.new(HX*2+3,3.2,3.4), CFrame.new(0,base-0.55,side*HZ), Kit.C.Cream, Enum.Material.Limestone)
		Kit.Part(folder, "EndCap", Vector3.new(2.8,3.2,HZ*2+2), CFrame.new(side*HX,base-0.55,0), Kit.C.Cream, Enum.Material.Limestone)
		for _, sz in {-1,1} do
			Kit.Part(folder, "CornerPier", Vector3.new(3.4,base,3.4), CFrame.new(side*HX,base/2,sz*HZ), Kit.C.Cream, Enum.Material.Limestone)
		end
	end
	-- 양 끝 박공 (유리 부채꼴)
	for _, x in { -HX, HX } do
		local center = Vector3.new(x, base, 0)
		for i = 1, N do
			local offset = Vector3.new(x,0,0)
			Kit.Beam(folder,"ArchSeal",pts[i]+offset,pts[i+1]+offset,2.2,2,Kit.C.Cream,Enum.Material.Metal,true)
			if i % 2 == 0 then Kit.Beam(folder,"Fan",center,pts[i]+offset,0.7,0.7,Kit.C.Gold,Enum.Material.Metal) end
			Kit.Triangle(
				folder,
				center,
				pts[i] + Vector3.new(x, 0, 0),
				pts[i + 1] + Vector3.new(x, 0, 0),
				Color3.fromRGB(176, 214, 236),
				Enum.Material.Glass,
				0.5, true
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
	-- v13i: 중앙판과 양 날개, 펜스와 같은 각도의 부채꼴만 사용한다.
	local ice = Color3.fromRGB(215, 235, 244)
	Kit.Part(m, "Ice", Vector3.new(hx*2-r*2,0.4,hz*2), CFrame.new(0,0.2,0), ice, Enum.Material.Ice)
	for sx = -1, 1, 2 do
		Kit.Part(m, "Ice", Vector3.new(r,0.4,hz*2-r*2), CFrame.new(sx*(hx-r/2),0.2,0), ice, Enum.Material.Ice)
		for sz = -1, 1, 2 do
			local origin = Vector3.new(sx*(hx-r),0.2,sz*(hz-r))
			local function edge(k: number): Vector3
				return origin + Vector3.new(sx*r*math.cos(k*math.pi/12),0,sz*r*math.sin(k*math.pi/12))
			end
			for k = 0, 5 do Kit.Triangle(m,origin,edge(k),edge(k+1),ice,Enum.Material.Ice,0.4,true) end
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
		CFrame.new(0, 0.465, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(60, 110, 220),
		Enum.Material.SmoothPlastic
	) :: Part
	circle.Shape = Enum.PartType.Cylinder
	Kit.Shape(
		Kit.Deco(
			m,
			"CenterCircleIn",
			Vector3.new(0.06, 20.6, 20.6),
			CFrame.new(0, 0.505, 0) * CFrame.Angles(0, 0, math.rad(90)),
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
			-- v12: 보드 위 유리를 진짜 벽으로 (부딪힘, 높이 3.4~9)
			local glass = Kit.Part(
				m,
				"BoardGlass",
				Vector3.new(0.3, 5.6, len + 0.2),
				cf * CFrame.new(0, 6.3, 0),
				Kit.C.Glass,
				Enum.Material.Glass,
				{ Transparency = 0.7, Shadow = false }
			)
			glass.CanCollide = true
			Kit.Deco(
				m,
				"GlassTop",
				Vector3.new(0.5, 0.3, len + 0.2),
				cf * CFrame.new(0, 9.2, 0),
				Color3.fromRGB(60, 110, 220),
				Enum.Material.SmoothPlastic
			)
		end
	end
	-- 출입구 2곳: 문틀(기둥 + 위 간판)만, 문 자리는 지나갈 수 있음
	for _, sz in { 1, -1 } do
		local z = sz * hz
		for _, sx in { -6, 6 } do
			Kit.Part(
				m,
				"GatePost",
				Vector3.new(0.8, 9.4, 0.8),
				CFrame.new(sx, 4.7, z),
				Kit.C.White,
				Enum.Material.SmoothPlastic
			)
		end
		local head = Kit.Part(
			m,
			"GateHead",
			Vector3.new(12.8, 1.4, 0.8),
			CFrame.new(0, 9.4, z),
			Color3.fromRGB(60, 110, 220),
			Enum.Material.SmoothPlastic
		)
		Kit.Text(
			head,
			"⛸ ICE RINK",
			{ Face = if sz > 0 then Enum.NormalId.Back else Enum.NormalId.Front, Light = true }
		)
	end
	local start = Kit.Part(m,"LapStart",Vector3.new(2,3.6,1),CFrame.new(10,1.8,hz+1.4),Kit.C.MetalDark,Enum.Material.Metal)
	Kit.Text(start,"⏱",{Face=Enum.NormalId.Back,TextColor=Kit.C.White})
	local use = Instance.new("ProximityPrompt")
	use.MaxActivationDistance = 7
	use.RequiresLineOfSight = false
	use:SetAttribute("Park_Prompt","IceLap")
	use.Parent = start
	m:SetAttribute("Park_Zone", "IceRink")
	m:PivotTo(m:GetPivot() + Vector3.new(0, B1, 0))
end

local function buildAtriumDecor(parent: Instance)
	local folder = Kit.Folder(parent, "AtriumDecor")
	-- 층 사이 전구줄 (아트리움을 가로질러)
	-- v13: 지하층마다 가운데 구멍을 가로지르는 전구줄
	for f = 2, 4 do
		local y = FLOORS[f] + CLEAR - 3
		for _, x in { -40, 40 } do
			Kit.LightString(folder, Vector3.new(x, y, -PZ), Vector3.new(x, y, PZ), 12, 3)
		end
	end
	-- 매달린 대형 배너 (세로)
	local banners = { "WELCOME", "로범월드", "FRIENDS", "SMILE" }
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
	-- 지하층 (B1·B3) 가로등 줄 (B2는 모노레일이 지나가서 뺌)
	for f = 2, 4 do
		if f == 3 then
			continue
		end
		local y = FLOORS[f]
		local edge = AZ
		for x = -200, 200, 50 do
			if f ~= 4 or x < 100 then Kit.LampPost(folder, Vector3.new(x, y, edge + 5), 9) end
			Kit.LampPost(folder, Vector3.new(x, y, -edge - 5), 9)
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
			CFrame.new(c + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, 0, math.rad(90)),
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
			CFrame.new(c + Vector3.new(0, 0.20, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(61, 119, 143),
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
			CFrame.new(c + l[1] + Vector3.new(0, 0.265, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(159, 199, 167),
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
			Vector3.new(96, y, 158),
		}
	do
		Kit.Planter(folder, p, 6, true, if (p.X + p.Z) % 3 == 0 then "Blossom" else "Round")
	end
end

-- 1층 간식 수레 3대 (Park_Snack → SnackService가 프롬프트를 붙임)

-- v12: 넓어진 맨 위층(정문 층, 예전 4F) 회랑 — 벤치·화단 (가로등 x 50 간격, 기둥, 대기줄 피해서)
local function buildTopPromenade(parent: Instance)
	local folder = Kit.Folder(parent, "TopPromenade")
	local y = FLOORS[4]
	for _, sz in { 1, -1 } do
		for _, x in { -162, -112, 112, 162 } do
			if sz > 0 and x > 100 then continue end
			Kit.Bench(folder, Kit.Face(Vector3.new(x, y, sz * 144), Vector3.new(0, 0, -sz)))
		end
		for _, x in { -187, -87, 87, 187 } do
			if sz > 0 and x > 100 then continue end
			Kit.Planter(folder, Vector3.new(x, y, sz * 144), 2.6, true, "Round")
		end
	end
	for _, sx in { 1, -1 } do
		for _, z in { -110, -40, 40, 110 } do
			if (sx > 0 and z > 80) or (sx < 0 and z == 40) then
				continue -- 서쪽 열기구 대기줄 옆
			end
			Kit.Bench(folder, Kit.Face(Vector3.new(sx * 214, y, z), Vector3.new(-sx, 0, 0)))
		end
		for _, z in { -90, 90 } do
			if sx > 0 and z > 0 then continue end
			Kit.Planter(folder, Vector3.new(sx * 214, y, z), 2.6, true, "Round")
		end
	end
end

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
		}, -- v12: 넓어진 맨 위층(정문 층) 회랑 간식 수레
		{
			at = Vector3.new(-75, FLOORS[4], 142),
			snack = "Churros",
			label = "츄러스 CHURROS",
			color = Color3.fromRGB(226, 70, 90),
		},
		{
			at = Vector3.new(75, FLOORS[4], 142),
			snack = "BubbleTea",
			label = "버블티 BUBBLE TEA",
			color = Color3.fromRGB(150, 110, 80),
		},
		{
			at = Vector3.new(-75, FLOORS[4], -142),
			snack = "CottonCandy",
			label = "솜사탕 COTTON CANDY",
			color = Color3.fromRGB(240, 120, 190),
		},
		{
			at = Vector3.new(125, FLOORS[4], -142),
			snack = "IceCream",
			label = "아이스크림 ICE CREAM",
			color = Color3.fromRGB(90, 170, 230),
		},
		{
			at = Vector3.new(214, FLOORS[4], -20),
			snack = "Balloon",
			label = "풍선 BALLOONS",
			color = Color3.fromRGB(255, 190, 60),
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
					CFrame.new(p + Vector3.new(sx, 0.8, 1.9)) * CFrame.Angles(0, math.pi / 2, 0),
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
		-- v13h: 수레 처마와 바퀴의 방향을 맞추고 양면에 작은 전구를 단다.
		for _, side in {-1, 1} do
			for k = -3, 3 do
				local at = CFrame.new(p + Vector3.new(k * 1.15, 8.82, side * 2.36))
				Kit.Deco(m, "Valance", Vector3.new(1.14, 0.69, 0.21), at, if k % 2 == 0 then Kit.C.White else c.color, Enum.Material.Fabric)
				Kit.Shape(Kit.Deco(m, "Bulb", Vector3.one * 0.24, at * CFrame.new(0, -0.39, 0), Color3.fromRGB(255, 220, 160), Enum.Material.Neon), Enum.PartType.Ball)
			end
		end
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
	buildAtriumDecor(dome)
	buildWorldPlaza(dome)
	buildSkyGarden(dome)
	RideMap.Build(dome)
	Venues.Build(dome)
	buildSnackCarts(dome)
	buildTopPromenade(dome)
	Underland.Build(dome)
	HallDecor.Build(dome, B1)
	Kit.IndoorMode = false
	return dome
end

return Dome
