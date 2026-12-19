--!strict
--[[
	RideMap — 실내 놀이기구의 "움직이지 않는 부분"을 짓는다 (레일·지지대·승강장·건물).
	움직이는 차량·말·열기구는 클라이언트(RideClient)가 RideDefs로 직접 만들어 움직인다.

	  NightLoop   : 아트리움 루프 코스터 레일 + 지지대, 3F 동쪽 승강장(울타리 + 지붕)
	  StarCruiser : 3F 북쪽 "우주 정거장" 건물 (안은 깜깜, 네온 별) + 레일
	  Balloon     : 천장 레일 + 4F 서쪽 승강장
	  Carousel    : 2F 남쪽 받침·가운데 기둥·차양 지붕
	  BumperCars  : 2F 북동쪽 경기장 (BumperService)
	  Mummy       : 3F 남동쪽 귀신의 집 미로 + 놀래키기 구역 (클라이언트 Haunted)

	탑승 프롬프트: Attribute Park_Prompt = "Ride", Park_RideId = 놀이기구 Id (RideService가 처리)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Game.Config)
local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Spline = require(ReplicatedStorage.Game.Spline)
local QueueLanes = require(script.Parent.QueueLanes)
local RideBlocks = require(script.Parent.RideBlocks)
local Kit = require(script.Parent.Kit)
local DesertVoyage = require(script.Parent.DesertVoyage)

local RideMap = {}

local FLOOR_B1 = Config.Game.Map.Dome.B1Y
local FY = Config.Game.Map.Dome.FloorY -- v13: 1F 0, B1 -24, B2 -48, B3 -72
local PIT_X, PIT_Z = Config.Game.Map.Dome.PitHalfX, Config.Game.Map.Dome.PitHalfZ
local HALL_X, HALL_Z = Config.Game.Map.Dome.AtriumHalfX, Config.Game.Map.Dome.AtriumHalfZ

local SPINE = Color3.fromRGB(40, 44, 70)

local function prompt(
	parent: Instance,
	at: Vector3,
	kind: string,
	attrs: { [string]: any },
	distance: number?
): BasePart
	local anchor = Kit.Invisible(parent, "PromptAnchor", Vector3.new(1, 1, 1), CFrame.new(at))
	anchor.CanCollide = false
	if kind == "Ride" then
		-- v6: 탑승은 대기줄(QueueLanes)로만. 위치 표시용 앵커만 남김
		return anchor
	end
	local p = Instance.new("ProximityPrompt")
	p.ActionText = kind
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 12
	p.RequiresLineOfSight = false
	p:SetAttribute("Park_Prompt", kind)
	for k, v in attrs do
		p:SetAttribute(k, v)
	end
	p.Parent = anchor
	return anchor
end

-- 레일: 3스터드마다 등뼈 + 레일 2줄, 6스터드마다 침목
local function track(
	parent: Instance,
	id: string,
	railColor: Color3,
	spineColor: Color3,
	width: number,
	gauge: number,
	localCoords: boolean?
): Spline.Spline?
	local spline = if localCoords then RideDefs.LocalSpline(id) else RideDefs.Spline(id)
	if not spline then
		return nil
	end
	local folder = Kit.Folder(parent, "Track")
	local step = 3
	local count = math.floor(spline.Length / step)
	-- v8: 굵은 강철 레일(관) + 상자형 척추 + 침목 매 칸 + 척추 아래 얇은 빛 띠 (예전 가는 네온 선 대신)
	local tube = math.max(0.5, width * 0.28)
	for i = 0, count - 1 do
		local a = spline:At(i * step)
		local b = spline:At((i + 1) * step)
		Kit.Beam(
			folder,
			"Spine",
			(a * CFrame.new(0, -0.75, 0)).Position,
			(b * CFrame.new(0, -0.75, 0)).Position,
			width,
			width * 0.8,
			spineColor,
			Enum.Material.Metal
		)
		Kit.Beam(
			folder,
			"Glow",
			(a * CFrame.new(0, -0.75 - width * 0.42, 0)).Position,
			(b * CFrame.new(0, -0.75 - width * 0.42, 0)).Position,
			width * 0.35,
			0.12,
			railColor,
			Enum.Material.Neon
		)
		for _, sx in { -gauge, gauge } do
			Kit.Beam(
				folder,
				"Rail",
				(a * CFrame.new(sx, 0, 0)).Position,
				(b * CFrame.new(sx, 0, 0)).Position,
				tube,
				tube,
				railColor,
				Enum.Material.Metal
			)
		end
		Kit.Deco(
			folder,
			"Tie",
			Vector3.new(gauge * 2 + tube, 0.35, 0.6),
			a * CFrame.new(0, -0.3, 0),
			spineColor,
			Enum.Material.Metal
		)
	end
	return spline
end

------------------------------------------------------------------------
-- 나이트 루프
------------------------------------------------------------------------

local function nightLoop(parent: Instance)
	local m = Kit.Model(parent, "NightLoop")
	local spline = track(m, "NightLoop", Color3.fromRGB(255, 90, 160), SPINE, 2.2, 1.35)
	if not spline then
		return
	end
	-- 지지대: 아트리움 위를 지나는 곳에 바닥에서 기둥 (아래에 다른 레일이 지나면 생략)
	local supports = Kit.Folder(m, "Supports")
	local samples: { Vector3 } = {}
	for s = 0, spline.Length, 2 do
		table.insert(samples, spline:At(s).Position)
	end
	for s = 0, spline.Length, 16 do
		local cf = spline:At(s)
		local p = cf.Position
		local upright = cf.UpVector.Y > 0.7
		-- 링크 구덩이 위면 지하 바닥에서, 아니면 1층 바닥에서 (회랑 위 구간은 생략)
		local inPit = math.abs(p.X) < PIT_X and math.abs(p.Z) < PIT_Z
		local inHall = math.abs(p.X) < HALL_X - 2 and math.abs(p.Z) < HALL_Z - 2
		-- v13: 사막의 모험 궁전 위를 지나는 곳은 기둥이 궁전 지붕 위에 섬
		local floorY = if inPit then FLOOR_B1 elseif DesertVoyage.Covers(p) then DesertVoyage.RoofY else 0
		-- v9: 빙판(링크 펜스 안)과 북·남 출입문 안쪽 길 위에는 기둥을 세우지 않음
		local onIce = inPit and math.abs(p.X) < 62 and math.abs(p.Z) < 37
		local onGatePath = inPit and math.abs(p.X) < 7
		-- v13: 링크까지 뚫린 구멍 위는 기둥을 세우지 않음 (90스터드짜리 막대가 링크 위로 내려왔음)
		if upright and inHall and not inPit and p.Y > floorY + 8 and not onIce and not onGatePath then
			local blocked = false
			for _, q in samples do
				if q.Y < p.Y - 4 and (Vector3.new(q.X - p.X, 0, q.Z - p.Z)).Magnitude < 3.5 then
					blocked = true
					break
				end
			end
			if not blocked then
				local top = p.Y - 1 - floorY
				Kit.Part(
					supports,
					"Support",
					Vector3.new(1.8, top, 1.8),
					CFrame.new(p.X, floorY + top / 2, p.Z),
					Color3.fromRGB(236, 236, 244),
					Enum.Material.Metal
				)
				Kit.Deco(
					supports,
					"SupportFoot",
					Vector3.new(2.6, 0.6, 2.6),
					CFrame.new(p.X, floorY + 0.3, p.Z),
					SPINE,
					Enum.Material.Metal
				)
			end
		end
	end
	-- 세로 루프 받침 (A자 다리 2쌍, v8 큰 루프: 중심 x -124 y 40 z -9, 반지름 26)
	for _, z in { -20, 2 } do
		for _, x in { -146, -102 } do
			Kit.Beam(
				supports,
				"LoopLeg",
				Vector3.new(x, 0, z),
				Vector3.new(-124, 13, -9 + (z - -9) * 0.2),
				2,
				2,
				Color3.fromRGB(236, 236, 244),
				Enum.Material.Metal,
				true
			)
		end
	end
	-- 1F(맨 위층) 동쪽 승강장 (v13: 예전 2F에서 옮김, 레일 x 254, z 78~124). 대기줄은 Queue가 짓는다
	local def = RideDefs.Get("NightLoop") :: RideDefs.RideDef
	local y = FY[1]
	local SZ = 101 -- 승강장 가운데 z
	local st = Kit.Model(m, "Station")
	Kit.Fence(st, Vector3.new(248.6, y, 76), Vector3.new(248.6, y, 126)) -- 레일 안쪽 (아트리움 쪽)
	Kit.Part(
		st,
		"Platform",
		Vector3.new(9, 0.6, 50),
		CFrame.new(262, y + 0.3, SZ),
		Color3.fromRGB(60, 64, 96),
		Enum.Material.DiamondPlate
	)
	local edge = Kit.Deco(
		st,
		"PlatformEdge",
		Vector3.new(0.4, 0.2, 50),
		CFrame.new(257.7, y + 0.65, SZ),
		Color3.fromRGB(255, 220, 60),
		Enum.Material.Neon
	)
	edge.CastShadow = false
	for z = SZ - 24, SZ + 24, 12 do
		Kit.Part(
			st,
			"CanopyPost",
			Vector3.new(0.6, 14, 0.6),
			CFrame.new(267, y + 7, z),
			Kit.C.MetalDark,
			Enum.Material.Metal
		)
	end
	Kit.Part(
		st,
		"Canopy",
		Vector3.new(22, 0.6, 52),
		CFrame.new(258, y + 14.3, SZ) * CFrame.Angles(0, 0, math.rad(-6)),
		Color3.fromRGB(255, 90, 160),
		Enum.Material.SmoothPlastic
	)
	local led = Kit.Deco(
		st,
		"CanopyLed",
		Vector3.new(21, 0.2, 51),
		CFrame.new(258, y + 13.9, SZ) * CFrame.Angles(0, 0, math.rad(-6)),
		Color3.fromRGB(255, 200, 240),
		Enum.Material.Neon
	)
	led.Transparency = 0.3
	Kit.SignBoard(
		st,
		Kit.Face(Vector3.new(240, y + 16, SZ), Vector3.new(-1, 0, 0)),
		20,
		3.6,
		Color3.fromRGB(40, 20, 60),
		"나이트 루프 NIGHT LOOP",
		{
			TextColor = Color3.fromRGB(255, 120, 200),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
	prompt(st, def.Prompt, "Ride", { Park_RideId = def.Id })
end

------------------------------------------------------------------------
-- 스타 크루저 (우주 정거장 건물)
------------------------------------------------------------------------

local function starCruiser(parent: Instance)
	local m = Kit.Model(parent, "StarCruiser")
	local def = RideDefs.Get("StarCruiser") :: RideDefs.RideDef
	local y = FY[4]
	local x1, x2, z1, z2 = -32, 32, -104, -66
	local top = y + 22
	local dark = Color3.fromRGB(14, 14, 30)
	-- 벽 (앞벽에 입구)
	Kit.Box(m, "WallBack", x1, x2, y, top, z1 - 1, z1, dark, Enum.Material.SmoothPlastic)
	Kit.Box(m, "WallL", x1 - 1, x1, y, top, z1, z2, dark, Enum.Material.SmoothPlastic)
	Kit.Box(m, "WallR", x2, x2 + 1, y, top, z1, z2, dark, Enum.Material.SmoothPlastic)
	Kit.Box(m, "WallFrontL", x1, -12, y, top, z2, z2 + 1, dark, Enum.Material.SmoothPlastic)
	Kit.Box(m, "WallFrontR", 10, x2, y, top, z2, z2 + 1, dark, Enum.Material.SmoothPlastic)
	Kit.Box(m, "WallFrontTop", -12, 10, y + 9, top, z2, z2 + 1, dark, Enum.Material.SmoothPlastic)
	Kit.Box(m, "Ceiling", x1, x2, top - 0.6, top - 0.1, z1, z2, Color3.fromRGB(8, 8, 20), Enum.Material.SmoothPlastic)
	Kit.Box(m, "Floor", x1, x2, y, y + 0.15, z1, z2, Color3.fromRGB(20, 20, 40), Enum.Material.SmoothPlastic)
	-- 바깥 정면: 남색 판 + 네온 테두리 + 간판 + 로켓
	-- v13h: 투명 판으로는 불투명 외벽에 구멍이 나지 않는다. 실제 문 양옆과 상인방만 마감한다.
	local function facing(a: number, b: number, bottom: number)
		Kit.Deco(m, "Facade", Vector3.new(b - a, top - bottom, 0.4),
			CFrame.new((a + b) / 2, (bottom + top) / 2, z2 + 1.25), Color3.fromRGB(30, 34, 90))
	end
	facing(x1 - 1, -12, y)
	facing(10, x2 + 1, y)
	facing(-12, 10, y + 9)
	for _, frameX in {-12.2, 10.2} do
		Kit.Deco(m, "Portal", Vector3.new(0.35, 9, 0.32), CFrame.new(frameX, y + 4.5, z2 + 1.61), Color3.fromRGB(129, 222, 255), Enum.Material.Neon)
	end
	for _, xx in { x1 - 0.5, x2 + 0.5 } do
		Kit.Deco(
			m,
			"NeonEdge",
			Vector3.new(0.5, top - y, 0.5),
			CFrame.new(xx, (y + top) / 2, z2 + 1.6),
			Color3.fromRGB(110, 200, 255),
			Enum.Material.Neon
		)
	end
	Kit.Deco(
		m,
		"NeonTop",
		Vector3.new(x2 - x1 + 1, 0.5, 0.5),
		CFrame.new(0, top - 0.8, z2 + 1.6),
		Color3.fromRGB(110, 200, 255),
		Enum.Material.Neon
	)
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(0, y + 15, z2 + 1.8), Vector3.new(0, 0, 1)),
		30,
		4.4,
		Color3.fromRGB(16, 18, 50),
		"★ 스타 크루저 STAR CRUISER ★",
		{
			TextColor = Color3.fromRGB(150, 220, 255),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
	-- 정면 별 장식
	for _ = 1, 14 do
		local s = Kit.Deco(
			m,
			"FaceStar",
			Vector3.new(0.7, 0.7, 0.3),
			CFrame.new(Kit.R(x1 + 2, x2 - 2), Kit.R(y + 10, top - 2), z2 + 1.55) * CFrame.Angles(0, 0, math.rad(45)),
			Color3.fromRGB(255, 240, 160),
			Enum.Material.Neon
		)
		if (Vector3.new(s.Position.X, s.Position.Y, 0) - Vector3.new(0, y + 15, 0)).Magnitude < 16 then
			s:Destroy()
		end
	end
	-- 안: 네온 별 + 행성
	for _ = 1, 60 do
		local side = Kit.I(1, 4)
		local pos: Vector3
		if side == 1 then
			pos = Vector3.new(Kit.R(x1 + 1, x2 - 1), Kit.R(y + 3, top - 1), z1 + 0.1)
		elseif side == 2 then
			pos = Vector3.new(x1 + 0.1, Kit.R(y + 3, top - 1), Kit.R(z1 + 1, z2 - 1))
		elseif side == 3 then
			pos = Vector3.new(x2 - 0.1, Kit.R(y + 3, top - 1), Kit.R(z1 + 1, z2 - 1))
		else
			pos = Vector3.new(Kit.R(x1 + 1, x2 - 1), top - 0.7, Kit.R(z1 + 1, z2 - 1))
		end
		local sz = Kit.R(0.2, 0.5)
		Kit.Deco(
			m,
			"Star",
			Vector3.new(sz, sz, sz),
			CFrame.new(pos),
			Kit.Pick({ Color3.fromRGB(255, 255, 255), Color3.fromRGB(180, 220, 255), Color3.fromRGB(255, 230, 170) }),
			Enum.Material.Neon
		)
	end
	local planetAt = { Vector3.new(0, y + 10, -86), Vector3.new(-22, y + 17, -98), Vector3.new(24, y + 16, -76) }
	local planetR = { 6, 3, 2.4 }
	local planetColor = { Color3.fromRGB(255, 150, 80), Color3.fromRGB(120, 180, 255), Color3.fromRGB(200, 120, 255) }
	for i, at in planetAt do
		local r = planetR[i]
		local ball = Kit.Shape(
			Kit.Deco(m, "Planet", Vector3.one * r * 2, CFrame.new(at), planetColor[i], Enum.Material.Neon),
			Enum.PartType.Ball
		)
		ball.Transparency = 0.15
		local ring = Kit.Deco(
			m,
			"PlanetRing",
			Vector3.new(0.2, r * 3.2, r * 3.2),
			CFrame.new(at) * CFrame.Angles(0, 0, math.rad(70)),
			Color3.fromRGB(255, 230, 200),
			Enum.Material.Neon
		)
		ring.Transparency = 0.5
		Kit.Shape(ring, Enum.PartType.Cylinder)
	end
	local spline = track(m, "StarCruiser", Color3.fromRGB(120, 220, 255), Color3.fromRGB(30, 34, 70), 1.2, 1, true)
	if spline then
		for s = 8, spline.Length, 12 do
			local p = spline:At(s).Position
			if p.Y > y + 3 then
				Kit.Deco(
					m,
					"Pole",
					Vector3.new(0.4, p.Y - y - 1, 0.4),
					CFrame.new(p.X, (y + p.Y - 1) / 2, p.Z),
					Color3.fromRGB(50, 54, 90),
					Enum.Material.Metal
				)
			end
		end
	end
	-- 승강장 (입구 안쪽)
	Kit.Part(
		m,
		"Platform",
		Vector3.new(26, 0.6, 3.4),
		CFrame.new(-5, y + 0.3, -67.5),
		Color3.fromRGB(40, 44, 90),
		Enum.Material.DiamondPlate
	)
	local edge = Kit.Deco(
		m,
		"PlatformEdge",
		Vector3.new(26, 0.2, 0.3),
		CFrame.new(-5, y + 0.65, -68.9),
		Color3.fromRGB(110, 200, 255),
		Enum.Material.Neon
	)
	edge.CastShadow = false
	local glow = Kit.Deco(
		m,
		"StationGlow",
		Vector3.new(20, 0.2, 2),
		CFrame.new(-5, top - 1, -68),
		Color3.fromRGB(110, 160, 255),
		Enum.Material.Neon
	)
	local l = Instance.new("SurfaceLight")
	l.Face = Enum.NormalId.Bottom
	l.Range = 14
	l.Brightness = 1
	l.Color = Color3.fromRGB(120, 170, 255)
	l.Parent = glow
	prompt(m, def.Prompt, "Ride", { Park_RideId = def.Id })
	m:PivotTo(m:GetPivot() + (def.Offset or Vector3.zero)) -- v6: 4층 북쪽 회랑으로 통째 이동
end

------------------------------------------------------------------------
-- 열기구 여행 (천장 레일 + 4F 승강장)
------------------------------------------------------------------------

local function balloon(parent: Instance)
	local m = Kit.Model(parent, "Balloon")
	local def = RideDefs.Get("Balloon") :: RideDefs.RideDef
	local spline = RideDefs.Spline("Balloon")
	if not spline then
		return
	end
	local rail = Kit.Folder(m, "Rail")
	local railUp = 15 -- 바구니 위 이만큼에 레일 (풍선 꼭대기 위)
	local step = 6
	local n = math.ceil(spline.Length / step)
	step = spline.Length / n -- v13i: 마지막 레일의 남는 길이를 전 구간에 나눠 이음부를 닫는다.
	for i = 0, n - 1 do
		local a = spline:At(i * step).Position + Vector3.new(0, railUp, 0)
		local b = spline:At((i + 1) * step).Position + Vector3.new(0, railUp, 0)
		Kit.Beam(rail, "Rail", a, b, 1.2, 0.8, Kit.C.Gold, Enum.Material.Metal)
		if i % 5 == 0 then
			local dome = Config.Game.Map.Dome
			local base = dome.WallTop + 2
			local roofY = base + (dome.RoofTop-base)*math.sqrt(math.max(0,1-(a.Z/(dome.HalfZ+1))^2))
			Kit.Rod(rail, "Hanger", a, Vector3.new(a.X, roofY - 0.15, a.Z), 0.18, Kit.C.White)
		end
	end
	-- v13: 1F(맨 위층) 서쪽 승강장
	local y = FY[1]
	local st = Kit.Model(m, "Station")
	Kit.Part(
		st,
		"Deck",
		Vector3.new(8, 0.6, 52),
		CFrame.new(-110, y + 0.3, 0),
		Color3.fromRGB(176, 130, 92),
		Enum.Material.WoodPlanks
	)
	Kit.Fence(st, Vector3.new(-106, y + 0.6, -26), Vector3.new(-106, y + 0.6, -4))
	Kit.Fence(st, Vector3.new(-106, y + 0.6, 4), Vector3.new(-106, y + 0.6, 26))
	for z = -24, 24, 12 do
		Kit.Part(st, "Post", Vector3.new(0.6, 12, 0.6), CFrame.new(-107, y + 6, z), Kit.C.White, Enum.Material.Metal)
	end
	Kit.Part(
		st,
		"Roof",
		Vector3.new(10, 0.6, 54),
		CFrame.new(-110, y + 12.3, 0),
		Color3.fromRGB(110, 200, 230),
		Enum.Material.SmoothPlastic
	)
	Kit.SignBoard(
		st,
		Kit.Face(Vector3.new(-105.6, y + 9.6, 0), Vector3.new(1, 0, 0)),
		16,
		2.6,
		Color3.fromRGB(46, 90, 170),
		"열기구 여행 BALLOON VOYAGE",
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
	st:PivotTo(st:GetPivot() + Vector3.new(-130, 0, 0)) -- v13: 1F 서쪽 x -240 (에스컬레이터 레인 x -250 밖, 승강장은 옛 좌표로 짓고 이동)
	prompt(st, def.Prompt, "Ride", { Park_RideId = def.Id })
end

------------------------------------------------------------------------
-- 회전목마 (고정 부분)
------------------------------------------------------------------------

-- v11: 회전목마 크리스마스 레전드판 — 빨강·초록·금 지붕 + 전구 약 450개 + 꼭대기 별
local function carouselLegend(m: Model, c: Vector3, R: number, roofY: number)
	local red = Color3.fromRGB(196, 26, 44)
	local green = Color3.fromRGB(22, 112, 64)
	local gold = Kit.C.Gold
	local idx = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			idx += 1
			local n = d.Name
			if n == "Scallop" then
				d.Color = if idx % 2 == 0 then red else green
			elseif n == "RoofRing" or n == "Drum" then
				d.Color = red
				d.Material = Enum.Material.SmoothPlastic
			elseif n == "Lantern" then
				d.Color = green
			elseif n == "DrumPanel" and d.Material ~= Enum.Material.Glass then
				d.Color = if idx % 3 == 0 then gold else red
			elseif d:IsA("WedgePart") then
				-- 원뿔 지붕 삼각형: 빨강·초록 번갈아
				d.Color = if math.floor(idx / 2) % 2 == 0 then red else green
			end
		elseif d:IsA("MeshPart") then
			continue
		end
	end
	local warm = Color3.fromRGB(255, 226, 150)
	local white = Color3.fromRGB(255, 246, 220)
	local count = 0
	local function bulb(p: Vector3, size: number?)
		count += 1
		local b = Kit.Shape(
			Kit.Deco(
				m,
				"LegendBulb",
				Vector3.one * (size or 0.45),
				CFrame.new(p),
				if count % 2 == 0 then warm else white,
				Enum.Material.Neon
			),
			Enum.PartType.Ball
		)
		b.CastShadow = false
	end
	-- 바깥 기둥마다 세로 전구 줄
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2 + 0.13
		for y = 3, 18, 1.6 do
			bulb(c + Vector3.new(math.cos(a) * (R + 1.05), y, math.sin(a) * (R + 1.05)), 0.38)
		end
	end
	-- 지붕 테두리 두 줄 + 받침 테두리
	for k = 0, 71 do
		local a = k / 72 * math.pi * 2
		bulb(c + Vector3.new(math.cos(a) * (R + 1.85), roofY - 0.6, math.sin(a) * (R + 1.85)))
		bulb(c + Vector3.new(math.cos(a) * (R + 1.4), 2.1, math.sin(a) * (R + 1.4)), 0.35)
	end
	-- 원뿔 지붕 골마다 전구 (가장자리 → 꼭대기)
	local low = roofY < 16 -- v13 지하 실내형 (위 탑 없음)
	local coneBase = c + Vector3.new(0, roofY + 1.1, 0)
	local apex = coneBase + Vector3.new(0, if low then 5 else 8, 0)
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		local edge = coneBase + Vector3.new(math.cos(a) * (R + 2), 0, math.sin(a) * (R + 2))
		for t = 0.08, 0.9, 0.14 do
			bulb(edge:Lerp(apex, t) + Vector3.new(0, 0.25, 0), 0.4)
		end
	end
	if low then
		return
	end
	-- 위 탑 둘레
	for k = 0, 31 do
		local a = k / 32 * math.pi * 2
		bulb(c + Vector3.new(math.cos(a) * 6.2, roofY + 11.2, math.sin(a) * 6.2), 0.35)
	end
	-- 꼭대기 금색 별 (빛나는 공 + 뾰족 5개)
	local top = c + Vector3.new(0, roofY + 23.4, 0)
	Kit.Shape(
		Kit.Deco(m, "StarCore", Vector3.one * 1.6, CFrame.new(top), Color3.fromRGB(255, 214, 90), Enum.Material.Neon),
		Enum.PartType.Ball
	)
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		local tip = top + Vector3.new(math.sin(a) * 2.2, math.cos(a) * 2.2, 0)
		Kit.Rod(m, "StarRay", top, tip, 0.35, Color3.fromRGB(255, 214, 90), Enum.Material.Neon)
	end
	local glow = Kit.Invisible(m, "StarGlow", Vector3.one, CFrame.new(top))
	glow.CanCollide = false
	Kit.Light(glow, 30, 2, Color3.fromRGB(255, 220, 140))
end

-- id/title/low: v13 지하 "구름 회전목마"도 같은 함수로 (low = 지붕을 낮게, 위 원뿔 탑 없음 — 지하 천장 22 아래)
local function carousel(parent: Instance, id: string?, title: string?, low: boolean?)
	-- v6 고급 회전목마: 3단 대리석 받침, 거울·그림 기둥, 줄무늬 2단 지붕, 물결 장식 띠 + 전구, 금 기둥, 울타리, 사진 스폿
	local m = Kit.Model(parent, id or "Carousel")
	local def = RideDefs.Get(id or "Carousel") :: RideDefs.RideDef
	local c = def.Center :: Vector3
	local maxR = 0
	for _, r in def.Rings :: { { number } } do
		maxR = math.max(maxR, r[1])
	end
	local R = maxR + 5 -- 원판 반지름
	local pink = Color3.fromRGB(255, 150, 190)
	local cream = Color3.fromRGB(255, 248, 236)
	local gold = Kit.C.Gold
	local function disc(
		name: string,
		radius: number,
		y: number,
		h: number,
		color: Color3,
		material: Enum.Material?,
		collide: boolean?
	)
		return Kit.Part(
			m,
			name,
			Vector3.new(h, radius * 2, radius * 2),
			CFrame.new(c + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			color,
			material,
			{
				Shape = Enum.PartType.Cylinder,
				Collide = collide,
			}
		)
	end
	-- 받침 3단
	disc("Step1", R + 4, 0.4, 0.8, Color3.fromRGB(236, 230, 220), Enum.Material.Marble)
	disc("Step2", R + 2.4, 1, 0.8, cream, Enum.Material.Marble)
	disc("Base", R + 1, 1.5, 1, cream, Enum.Material.Marble)
	disc("BaseTrim", R + 1.3, 1.9, 0.3, gold, Enum.Material.Metal, false)
	-- 가운데 기둥: 거울 판 + 파스텔 그림 판 번갈아, 금 띠
	disc(
		"Drum",
		5.2,
		if low then 8 else 10,
		if low then 13 else 17,
		Color3.fromRGB(255, 220, 230),
		Enum.Material.SmoothPlastic
	)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * 5.25, 10, math.sin(a) * 5.25)
		local panel = Kit.Deco(
			m,
			"DrumPanel",
			Vector3.new(1.7, 7, 0.2),
			CFrame.lookAt(p, p + Vector3.new(math.cos(a), 0, math.sin(a))),
			if i % 2 == 0 then Color3.fromRGB(220, 235, 255) else Kit.C.Pastel[(i % #Kit.C.Pastel) + 1],
			if i % 2 == 0 then Enum.Material.Glass else Enum.Material.SmoothPlastic
		)
		panel.Reflectance = if i % 2 == 0 then 0.5 else 0
		Kit.Deco(
			m,
			"PanelFrame",
			Vector3.new(2, 0.3, 0.3),
			CFrame.lookAt(
				p + Vector3.new(0, 3.7, 0),
				p + Vector3.new(0, 3.7, 0) + Vector3.new(math.cos(a), 0, math.sin(a))
			),
			gold,
			Enum.Material.Metal
		)
	end
	local bands: { number } = if low then { 2.5, 6.2, 10.5, 14 } else { 2.5, 6.2, 13.8, 18 }
	for _, y in bands do
		disc("DrumBand", 5.5, y, 0.5, gold, Enum.Material.Metal, false)
	end
	-- 바깥 금 기둥 12개 (지붕 받침)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2 + 0.13
		Kit.Pillar(
			m,
			"OuterPost",
			0.55,
			if low then 12 else 17,
			c + Vector3.new(math.cos(a) * (R + 0.4), 2, math.sin(a) * (R + 0.4)),
			gold,
			Enum.Material.Metal,
			true
		)
	end
	-- 1단 지붕: 물결 장식 띠 (분홍·크림 번갈아) + 전구
	local roofY = if low then 14 else 19
	disc("RoofRing", R + 1.6, roofY, 2.2, cream, Enum.Material.SmoothPlastic, false)
	disc("RoofRingTrim", R + 1.8, roofY - 1.2, 0.4, gold, Enum.Material.Metal, false)
	local scallops = 40
	for i = 0, scallops - 1 do
		local a = (i + 0.5) / scallops * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * (R + 1.75), roofY - 2.1, math.sin(a) * (R + 1.75))
		local sc = Kit.Shape(
			Kit.Deco(
				m,
				"Scallop",
				Vector3.new(0.3, 3.4, 3.4),
				CFrame.lookAt(p, p + Vector3.new(math.cos(a), 0, math.sin(a))) * CFrame.Angles(0, math.rad(90), 0),
				if i % 2 == 0 then pink else cream
			),
			Enum.PartType.Cylinder
		)
		sc.CastShadow = false
		local bulb = Kit.Shape(
			Kit.Deco(
				m,
				"Bulb",
				Vector3.new(0.6, 0.6, 0.6),
				CFrame.new(c + Vector3.new(math.cos(a) * (R + 1.9), roofY + 0.4, math.sin(a) * (R + 1.9))),
				Color3.fromRGB(255, 230, 170),
				Enum.Material.Neon
			),
			Enum.PartType.Ball
		)
		bulb.CastShadow = false
	end
	-- 줄무늬 원뿔 지붕 (분홍·크림 번갈아 삼각형)
	local coneBase = c + Vector3.new(0, roofY + 1.1, 0)
	local apex = coneBase + Vector3.new(0, if low then 5 else 8, 0)
	local sides = 24
	for i = 0, sides - 1 do
		local a1 = i / sides * math.pi * 2
		local a2 = (i + 1) / sides * math.pi * 2
		Kit.Triangle(
			m,
			coneBase + Vector3.new(math.cos(a1) * (R + 2), 0, math.sin(a1) * (R + 2)),
			coneBase + Vector3.new(math.cos(a2) * (R + 2), 0, math.sin(a2) * (R + 2)),
			apex,
			if i % 2 == 0 then pink else cream,
			Enum.Material.SmoothPlastic,
			0.3
		)
	end
	if not low then
		-- 2단 탑: 작은 원통 + 창 + 원뿔 + 금 장식 + 깃발
		disc("Lantern", 6, roofY + 9, 4, cream, Enum.Material.SmoothPlastic, false)
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			local p = c + Vector3.new(math.cos(a) * 6.05, roofY + 9, math.sin(a) * 6.05)
			local w = Kit.Deco(
				m,
				"LanternWin",
				Vector3.new(1.4, 2.2, 0.2),
				CFrame.lookAt(p, p + Vector3.new(math.cos(a), 0, math.sin(a))),
				Color3.fromRGB(255, 226, 160),
				Enum.Material.Neon
			)
			w.Transparency = 0.15
		end
		Kit.Cone(
			m,
			c + Vector3.new(0, roofY + 11, 0),
			7,
			6,
			16,
			Color3.fromRGB(110, 170, 230),
			Enum.Material.SmoothPlastic
		)
		Kit.Pillar(m, "Finial", 0.3, 4, c + Vector3.new(0, roofY + 17, 0), gold, Enum.Material.Metal, false)
		Kit.Shape(
			Kit.Deco(
				m,
				"FinialBall",
				Vector3.new(1.2, 1.2, 1.2),
				CFrame.new(c + Vector3.new(0, roofY + 21.3, 0)),
				gold,
				Enum.Material.Metal
			),
			Enum.PartType.Ball
		)
	end
	carouselLegend(m, c, R, roofY)
	local light = Kit.Invisible(m, "CanopyLight", Vector3.one, CFrame.new(c + Vector3.new(0, roofY - 3, 0)))
	light.CanCollide = false
	Kit.Light(light, 40, 1.6, Color3.fromRGB(255, 220, 180))
	-- 울타리 (남쪽 = 링크 쪽 입구) + 간판
	local fenceR = R + 7
	for i = 0, 23 do
		local a1 = i / 24 * math.pi * 2
		local a2 = (i + 1) / 24 * math.pi * 2
		local mid = (a1 + a2) / 2
		if not (math.abs(math.cos(mid)) < 0.2 and math.sin(mid) > 0) then
			Kit.Fence(
				m,
				c + Vector3.new(math.cos(a1) * fenceR, 0, math.sin(a1) * fenceR),
				c + Vector3.new(math.cos(a2) * fenceR, 0, math.sin(a2) * fenceR)
			)
		end
	end
	Kit.SignBoard(
		m,
		Kit.Face(c + Vector3.new(0, 7, fenceR + 0.6), Vector3.new(0, 0, 1)),
		16,
		2.6,
		Color3.fromRGB(255, 120, 170),
		title or "기사의 회전목마 KNIGHT'S CAROUSEL",
		{
			TextColor = Kit.C.White,
			Light = true,
			Font = Enum.Font.FredokaOne,
		}
	)
	for _, sx in { -7, 7 } do
		Kit.Part(
			m,
			"GatePost",
			Vector3.new(1, 9, 1),
			CFrame.new(c + Vector3.new(sx, 4.5, fenceR + 0.6)),
			gold,
			Enum.Material.Metal
		)
		local orb = Kit.Shape(
			Kit.Deco(
				m,
				"GateOrb",
				Vector3.new(1.4, 1.4, 1.4),
				CFrame.new(c + Vector3.new(sx, 9.7, fenceR + 0.6)),
				Color3.fromRGB(255, 230, 170),
				Enum.Material.Neon
			),
			Enum.PartType.Ball
		)
		Kit.Light(orb, 14, 1)
	end
	-- 사진 스폿: 회전목마를 배경으로 찍히는 자리 (VenueClient Photo가 처리)
	local stand = c + Vector3.new(0, 3, fenceR + 8)
	local mark = Kit.Shape(
		Kit.Deco(
			m,
			"PhotoMark",
			Vector3.new(0.1, 5, 5),
			CFrame.new(stand.X, c.Y + 0.06, stand.Z) * CFrame.Angles(0, 0, math.rad(90)),
			pink,
			Enum.Material.SmoothPlastic
		),
		Enum.PartType.Cylinder
	)
	mark.Transparency = 0.2
	local frame = Kit.Model(m, "PhotoFrame")
	local fpos = c + Vector3.new(9, 0, fenceR + 8)
	Kit.Part(
		frame,
		"FramePost",
		Vector3.new(0.6, 6, 0.6),
		CFrame.new(fpos + Vector3.new(0, 3, 0)),
		gold,
		Enum.Material.Metal
	)
	local board = Kit.Deco(
		frame,
		"PhotoBoard",
		Vector3.new(5, 2.2, 0.3),
		Kit.Face(fpos + Vector3.new(0, 6.6, 0), Vector3.new(0, 0, 1)),
		Color3.fromRGB(255, 120, 170)
	)
	Kit.Text(board, "📸 PHOTO SPOT", { Face = Enum.NormalId.Front, Light = true })
	local anchor = Kit.Invisible(m, "PhotoAnchor", Vector3.one, CFrame.new(stand))
	anchor.CanCollide = false
	anchor:SetAttribute("Park_PhotoStand", stand)
	anchor:SetAttribute("Park_PhotoCam", stand + Vector3.new(0, 3.2, 17))
	anchor:SetAttribute("Park_PhotoName", "레전드 회전목마")
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Photo"
	p.HoldDuration = 0
	p.MaxActivationDistance = 8
	p.RequiresLineOfSight = false
	p:SetAttribute("Park_Prompt", "Photo")
	p.Parent = anchor
	prompt(m, def.Prompt, "Ride", { Park_RideId = def.Id })
end

------------------------------------------------------------------------
-- 범퍼카 경기장 (2F 북동쪽)
------------------------------------------------------------------------

RideMap.Bumper = Config.Game.Map.Bumper

local function bumperArena(parent: Instance)
	local m = Kit.Model(parent, "BumperCars")
	local b = RideMap.Bumper
	m:SetAttribute("Park_Zone", "BumperCars")
	Kit.Box(
		m,
		"Floor",
		b.X1,
		b.X2,
		b.Y,
		b.Y + 0.2,
		b.Z1,
		b.Z2,
		Color3.fromRGB(40, 44, 70),
		Enum.Material.SmoothPlastic,
		{ Reflect = 0.2 }
	)
	-- 바닥 체크 무늬 라인
	for x = b.X1 + 8, b.X2 - 8, 8 do
		Kit.Deco(
			m,
			"Line",
			Vector3.new(0.2, 0.05, b.Z2 - b.Z1),
			CFrame.new(x, b.Y + 0.22, (b.Z1 + b.Z2) / 2),
			Color3.fromRGB(80, 90, 140),
			Enum.Material.Neon
		).Transparency =
			0.6
	end
	-- 고무 벽 (입구 = 남쪽 가운데)
	local cx = (b.X1 + b.X2) / 2
	local walls = {
		{ Vector3.new(b.X1, 0, b.Z1), Vector3.new(b.X2, 0, b.Z1) },
		{ Vector3.new(b.X1, 0, b.Z1), Vector3.new(b.X1, 0, b.Z2) },
		{ Vector3.new(b.X2, 0, b.Z1), Vector3.new(b.X2, 0, b.Z2) },
		-- v13d: 입구 폭 8 → 12 (차 머리를 틀며 나가면 벽 끝에 걸려 못 나갔음)
		{ Vector3.new(b.X1, 0, b.Z2), Vector3.new(cx - 6, 0, b.Z2) },
		{ Vector3.new(cx + 6, 0, b.Z2), Vector3.new(b.X2, 0, b.Z2) },
	}
	for i, w in walls do
		local a, c = w[1] + Vector3.new(0, b.Y, 0), w[2] + Vector3.new(0, b.Y, 0)
		local len = (c - a).Magnitude
		local cf = CFrame.lookAt((a + c) / 2, c)
		Kit.Part(
			m,
			"Bumper",
			Vector3.new(1.4, 2.4, len),
			cf * CFrame.new(0, 1.2, 0),
			if i % 2 == 0 then Color3.fromRGB(255, 200, 40) else Color3.fromRGB(30, 30, 36),
			Enum.Material.Rubber
		)
	end
	-- 천장 전기망 느낌 그물 + 조명
	for x = b.X1 + 4, b.X2 - 4, 12 do
		local glow = Kit.Deco(
			m,
			"Grid",
			Vector3.new(0.3, 0.3, b.Z2 - b.Z1 - 4),
			CFrame.new(x, b.Y + 20, (b.Z1 + b.Z2) / 2),
			Color3.fromRGB(120, 200, 255),
			Enum.Material.Neon
		)
		glow.Transparency = 0.3
	end
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(cx, b.Y + 8, b.Z2 + 0.8), Vector3.new(0, 0, 1)),
		16,
		3,
		Color3.fromRGB(255, 200, 40),
		"범퍼카 BUMPER CARS",
		{
			TextColor = Color3.fromRGB(40, 30, 20),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
	for _, sx in { -5, 5 } do
		Kit.Part(
			m,
			"SignPost",
			Vector3.new(0.6, 10, 0.6),
			CFrame.new(cx + sx * 1.6, b.Y + 5, b.Z2 + 0.8),
			Kit.C.MetalDark,
			Enum.Material.Metal
		)
	end
	prompt(m, Vector3.new(cx, b.Y + 3, b.Z2 + 2.4), "Bumper", {}, 10)
	-- v13d: 아무도 안 탈 땐 경기장이 텅 비어 보였음 → 서쪽 벽에 빈 범퍼카 3대 주차 (차 머리는 동쪽)
	--       (클라이언트 범퍼카는 서쪽 벽 X1+12에서 튕겨 나가므로 주차 칸으로는 안 들어옴)
	local parkColors = { Color3.fromRGB(255, 70, 90), Color3.fromRGB(60, 150, 255), Color3.fromRGB(80, 210, 120) }
	for i, col in parkColors do
		local z = b.Z1 + 5 + (i - 1) * ((b.Z2 - b.Z1 - 10) / 2)
		local base = CFrame.new(b.X1 + 5, b.Y + 0.2, z) * CFrame.Angles(0, math.rad(-90), 0)
		Kit.Part(
			m,
			"ParkedBumper",
			Vector3.new(5.8, 0.9, 7.2),
			base * CFrame.new(0, 0.75, 0.2),
			Color3.fromRGB(30, 30, 36),
			Enum.Material.Rubber
		)
		Kit.Part(
			m,
			"ParkedBody",
			Vector3.new(5, 1.9, 6.4),
			base * CFrame.new(0, 1.3, 0.2),
			col,
			Enum.Material.SmoothPlastic
		)
		Kit.Deco(
			m,
			"ParkedHood",
			Vector3.new(4.6, 0.8, 2.2),
			base * CFrame.new(0, 2.5, -2.1),
			col,
			Enum.Material.SmoothPlastic
		)
		Kit.Deco(
			m,
			"ParkedStripe",
			Vector3.new(5.1, 0.3, 6.5),
			base * CFrame.new(0, 1.8, 0.2),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic
		)
		Kit.Deco(
			m,
			"ParkedSeat",
			Vector3.new(3.6, 2.4, 0.6),
			base * CFrame.new(0, 3, 2.4),
			Color3.fromRGB(240, 240, 245),
			Enum.Material.SmoothPlastic
		)
		Kit.Deco(
			m,
			"ParkedPole",
			Vector3.new(0.25, 7, 0.25),
			base * CFrame.new(0, 5.6, 3.1),
			Color3.fromRGB(200, 200, 210),
			Enum.Material.Metal
		)
		Kit.Part(
			m,
			"ParkedSpark",
			Vector3.new(0.6, 0.6, 0.6),
			base * CFrame.new(0, 9.2, 3.1),
			Color3.fromRGB(150, 220, 255),
			Enum.Material.Neon,
			{ Collide = false, Shadow = false, Shape = Enum.PartType.Ball }
		)
		Kit.Part(
			m,
			"ParkedWheel",
			Vector3.new(0.3, 1.6, 1.6),
			base * CFrame.new(0, 3.3, -1.2) * CFrame.Angles(math.rad(-30), 0, math.rad(90)),
			Color3.fromRGB(40, 40, 46),
			Enum.Material.SmoothPlastic,
			{ Collide = false, Shadow = false, Shape = Enum.PartType.Cylinder }
		)
	end
end

------------------------------------------------------------------------
-- 미라의 무덤 (3F 남동쪽 귀신의 집)
------------------------------------------------------------------------

RideMap.Mummy = Config.Game.Map.Mummy
-- v13i: 11×8 묘실. 각 방의 부모 번호와 동선을 별도로 기록해 벽의 연결을 검증한다.
local function mummyHouse(parent: Instance)
	local m = Kit.Model(parent, "MummyTomb")
	m:SetAttribute("Park_Zone","MummyTomb")
	local b = RideMap.Mummy
	local v, cf, rgb = Vector3.new, CFrame.new, Color3.fromRGB
	local stone, metal, glow = Enum.Material.Sandstone, Enum.Material.Metal, Enum.Material.Neon
	local sand, basalt, copper = rgb(125,90,68),rgb(43,40,48),rgb(189,132,62)
	local fire, jade = rgb(255,143,54),rgb(68,225,202)
	local previous = { -1, 12, 1, 4, 5, 16, 5, 6, 7, 8, 21, 0, 23, 2, 3, 26, 15, 18, 19, 30, 9, 32, 11, 22, 13, 36, 25, 38, 27, 18, 41, 20, 43, 44, 33, 24, 47, 48, 37, 28, 39, 40, 31, 54, 55, 46, 35, 58, 59, 50, 51, 40, 53, 42, 65, 56, 45, 58, 69, 60, 61, 72, 51, 52, 63, 76, 55, 66, 67, 70, 81, 82, 71, 62, 75, 64, 87, 78, 79, 68, 79, 80, 83, 84, 85, 74, 85, 86 }
	local route = { 0, 11, 22, 23, 12, 1, 2, 13, 24, 35, 46, 45, 56, 55, 66, 67, 68, 79, 80, 81, 70, 69, 58, 47, 36, 25, 26, 15, 16, 5, 6, 7, 8, 9, 20, 31, 42, 53, 52, 63, 64, 75, 74, 85, 86, 87, 76, 65, 54, 43, 32, 21, 10 }
	local width, depth = (b.X2-b.X1)/11, (b.Z2-b.Z1)/8
	local y = b.Y
	local function center(i: number): Vector3
		return v(b.X1+(i%11+0.5)*width, y, b.Z1+(math.floor(i/11)+0.5)*depth)
	end
	local function closed(i: number, j: number): boolean
		return previous[i+1] ~= j and previous[j+1] ~= i
	end
	local function wall(pos: Vector3, w: number, d: number)
		Kit.Part(m,"TombWall",v(w,18,d),cf(pos+v(0,9,0)),basalt,Enum.Material.Slate)
		Kit.Deco(m,"Dado",v(w+0.13,1.45,d+0.13),cf(pos+v(0,0.85,0)),sand,stone)
		Kit.Deco(m,"Fresco",v(w+0.22,0.32,d+0.22),cf(pos+v(0,9.7,0)),copper,metal)
	end
	Kit.Box(m,"CryptFloor",b.X1,b.X2,y,y+0.18,b.Z1,b.Z2,rgb(72,57,50),Enum.Material.Cobblestone)
	Kit.Box(m,"Vault",b.X1-0.6,b.X2+0.6,y+18,y+19,b.Z1-0.6,b.Z2+0.6,basalt,Enum.Material.Slate)
	-- 뒤벽과 양 측벽, 북쪽의 두 출입구
	wall(v(178,y,b.Z2),132,1)
	for _, x in {b.X1,b.X2} do wall(v(x,y,142),1,100) end
	wall(v(178,y,b.Z1),108,1)
	for id = 0,87 do
		local p = center(id)
		if id%11 < 10 and closed(id,id+1) then wall(p+v(width/2,0,0),1,depth) end
		if id < 77 and closed(id,id+11) then wall(p+v(0,0,depth/2),width,1) end
		if id%3 == 0 then
			local altar = p+v(-4.25,0,-4.3)
			Kit.Pillar(m,"Fluted",0.83,18,altar,sand,stone,true)
			for _, h in {1,8,15} do Kit.Pillar(m,"Band",0.94,0.45,altar+v(0,h,0),copper,metal,false) end
			local flame = Kit.Shape(Kit.Deco(m,"Ember",v(0.55,1.6,0.55),cf(altar+v(0.8,6,0.8)),if id%2 == 0 then fire else jade,glow),Enum.PartType.Ball)
			flame:SetAttribute("Park_Flicker",true)
			Kit.Light(flame,16,1.2,flame.Color)
		elseif id%4 == 1 then
			local tomb = cf(p+v(4,0,2)) * CFrame.Angles(0,-0.65,0)
			Kit.Part(m,"Casket",v(2.45,7.7,1.6),tomb*cf(0,4,0),sand,stone)
			for k = 0,4 do Kit.Deco(m,"Seal",v(2.54,0.22,1.72),tomb*cf(0,1.2+k*1.1,0),copper,metal) end
			Kit.Shape(Kit.Deco(m,"Mask",v(1.76,2.25,1.3),tomb*cf(0,6.33,-0.75),copper,metal),Enum.PartType.Ball)
			for _, side in {-1,1} do Kit.Deco(m,"Watch",v(0.38,0.12,0.12),tomb*cf(side*0.36,6.5,-1.35),jade,glow) end
		end
	end
	for k,id in route do
		local p = center(id)
		if k < #route then
			local ahead = center(route[k+1])
			local face = CFrame.lookAt(p+v(0,0.225,0),ahead+v(0,0.225,0))
			for side = -1, 1, 2 do
				Kit.Deco(m,"Guide",v(0.15,0.055,1.3),face*cf(0.41*side,0,-1.8)*CFrame.Angles(0,side*0.7,0),copper,metal)
			end
		end
		if k == 10 or k == 24 or k == 40 then
			local index = if k == 10 then 1 elseif k == 24 then 2 else 3
			local relic = Kit.Deco(m,"Sigil",v(1.6,1.6,1.6),cf(p+v(0,3.8,0))*CFrame.Angles(0.7,0,0.7),jade,glow)
			Kit.Light(relic,12,1.65,jade)
			prompt(m,p+v(0,3.6,0),"Relic",{Park_Relic=index},5.3)
		elseif k%7 == 4 and k < #route-1 then
			local scare = Kit.Invisible(m,"ScareZone",v(9,7,9),cf(p+v(0,3,0)))
			scare:SetAttribute("Park_Scare",k)
			scare:SetAttribute("Park_Next",center(route[k+1]))
		end
	end
	prompt(m,center(10)+v(0,3,-3),"Escape",{},6)
	-- 높은 쌍탑, 해의 날개, 반전된 문양과 사암 단층으로 입구를 읽게 한다.
	for _, x in {118,238} do
		local gate = cf(x,y,b.Z1-1.5)
		for side = -1, 1, 2 do
			local foot = v(x+side*6,y,b.Z1-1.5)
			Kit.Pillar(m,"Portal",1.52,19,foot,sand,stone,true)
			for _, height in {0,14,17} do Kit.Pillar(m,"Capital",1.85,1,foot+v(0,height,0),copper,metal,false) end
		end
		Kit.Part(m,"Lintel",v(16,6.8,4),gate*cf(0,15.6,0),basalt,stone)
		local sign = Kit.Deco(m,"PortalName",v(14,3.8,0.25),gate*cf(0,15.6,-2.1),basalt)
		Kit.Text(sign,"",{Face=Enum.NormalId.Front,TextColor=fire,Light=true})
		local label = sign:FindFirstChildWhichIsA("TextLabel",true)
		if label then label.Name = if x==118 then "CryptEntry" else "CryptExit" end
		Kit.Light(sign,20,1.6,fire)
	end
	for k = 0,8 do
		local x = 130 + k*12
		local height = 23 + 4*math.cos(k*math.pi/2)
		Kit.Part(m,"Pylon",v(11.96,height,4),cf(x,y+height/2,b.Z1-1.7),sand,stone)
		Kit.Deco(m,"Crown",v(12,1.2,5),cf(x,y+height,b.Z1-1.7),copper,metal)
		for j = 1,5 do
			Kit.Deco(m,"Glyph",v(0.44,2.4,0.28),cf(x+(j-3)*1.6,y+6+(j%2),b.Z1-3.78)*CFrame.Angles(0,0,math.sin(j+k)),basalt,metal)
		end
	end
	local sun = v(178,y+16,b.Z1-4.25)
	Kit.Shape(Kit.Deco(m,"SolarDisk",v(0.6,10,10),cf(sun)*CFrame.Angles(0,math.pi/2,0),fire,glow),Enum.PartType.Cylinder)
	for side = -1,1,2 do
		for k = 1,11 do
			Kit.Deco(m,"Feather",v(2.1,9-k*0.52,0.4),cf(sun+v(side*(5+k*2.3),k*0.31,0))*CFrame.Angles(0,0,side*0.42),if k%2==0 then copper else jade,metal)
		end
	end
end

local function pirateShip(parent: Instance, id: string?, title: string?)
	local m = Kit.Model(parent, id or "PirateShip")
	local def = RideDefs.Get(id or "PirateShip") :: RideDefs.RideDef
	local pivot = def.Pivot :: Vector3
	local floorY = def.FloorY or 0
	local arm = def.Arm :: number
	local hullW = def.HullWidth or 9
	local reach = arm + 8
	local dark = Color3.fromRGB(46, 36, 60)
	local gold = Kit.C.Gold
	-- 바닥: 둥근 물결 무늬 원판 대신 넓은 데크 (배가 도는 원 아래)
	Kit.Part(
		m,
		"Deck",
		Vector3.new(reach * 2 + 8, 0.4, hullW + 26),
		CFrame.new(pivot.X, floorY + 0.2, pivot.Z),
		Color3.fromRGB(60, 54, 84),
		Enum.Material.DiamondPlate
	)
	-- A자 받침 (배 양옆, 회전 원 바깥)
	for _, side in { -1, 1 } do
		local z = pivot.Z + side * (hullW / 2 + 3)
		local top = Vector3.new(pivot.X, pivot.Y + 1, z)
		for _, dx in { -1, 1 } do
			Kit.Beam(
				m,
				"Frame",
				Vector3.new(pivot.X + dx * 20, floorY, z + side * 4),
				top,
				2,
				2,
				dark,
				Enum.Material.Metal,
				true
			)
		end
		Kit.Beam(
			m,
			"FrameTie",
			Vector3.new(pivot.X - 10, (floorY + pivot.Y) / 2, z + side * 2),
			Vector3.new(pivot.X + 10, (floorY + pivot.Y) / 2, z + side * 2),
			1,
			1,
			gold,
			Enum.Material.Metal
		)
		Kit.Shape(
			Kit.Part(
				m,
				"Hub",
				Vector3.new(1.6, 4, 4),
				CFrame.new(top) * CFrame.Angles(0, math.rad(90), 0),
				gold,
				Enum.Material.Metal
			),
			Enum.PartType.Cylinder
		)
	end
	Kit.Shape(
		Kit.Part(
			m,
			"Axle",
			Vector3.new(hullW + 6, 1.4, 1.4),
			CFrame.new(pivot) * CFrame.Angles(0, math.rad(90), 0),
			gold,
			Enum.Material.Metal
		),
		Enum.PartType.Cylinder
	)
	-- 울타리 (입구 = 남쪽(+z) 가운데)
	local x1, x2 = pivot.X - reach - 4, pivot.X + reach + 4
	local z1, z2 = pivot.Z - hullW / 2 - 12, pivot.Z + hullW / 2 + 12
	Kit.Fence(m, Vector3.new(x1, floorY, z2), Vector3.new(pivot.X - 5, floorY, z2))
	Kit.Fence(m, Vector3.new(pivot.X + 5, floorY, z2), Vector3.new(x2, floorY, z2))
	Kit.Fence(m, Vector3.new(x1, floorY, z1), Vector3.new(x2, floorY, z1))
	Kit.Fence(m, Vector3.new(x1, floorY, z1), Vector3.new(x1, floorY, z2))
	Kit.Fence(m, Vector3.new(x2, floorY, z1), Vector3.new(x2, floorY, z2))
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(pivot.X, floorY + 9, z2 + 0.4), Vector3.new(0, 0, 1)),
		18,
		3,
		Color3.fromRGB(60, 30, 50),
		title or "해적선 그란데 360 GALLEON 360",
		{
			TextColor = Color3.fromRGB(255, 210, 120),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
	for _, sx in { -8, 8 } do
		Kit.Part(
			m,
			"SignPost",
			Vector3.new(0.7, 10, 0.7),
			CFrame.new(pivot.X + sx, floorY + 5, z2 + 0.4),
			dark,
			Enum.Material.Metal
		)
	end
	prompt(m, def.Prompt, "Ride", { Park_RideId = def.Id })
end

------------------------------------------------------------------------
-- 사막의 모험 (1F 북동쪽 아라비안 궁전)
------------------------------------------------------------------------

------------------------------------------------------------------------
-- 모노레일 (3F 빔 + 기둥 + 승강장)
------------------------------------------------------------------------

local function monorail(parent: Instance)
	local m = Kit.Model(parent, "Monorail")
	local def = RideDefs.Get("Monorail") :: RideDefs.RideDef
	local spline = RideDefs.Spline("Monorail")
	if not spline then
		return
	end
	local floorY = FY[3]
	for i = 0, math.floor(spline.Length / 4) - 1 do
		local a = spline:At(i * 4).Position
		local b = spline:At((i + 1) * 4).Position
		Kit.Beam(
			m,
			"Beam",
			a - Vector3.new(0, 0.8, 0),
			b - Vector3.new(0, 0.8, 0),
			1.6,
			1.4,
			Color3.fromRGB(240, 240, 246),
			Enum.Material.Concrete,
			true
		)
		Kit.Beam(
			m,
			"BeamLed",
			a - Vector3.new(0, 1.55, 0),
			b - Vector3.new(0, 1.55, 0),
			1.7,
			0.15,
			Color3.fromRGB(120, 200, 255),
			Enum.Material.SmoothPlastic -- v12: 빛나는 네모 조각처럼 보여서 네온 → 일반 색
		)
		if i % 5 == 0 then
			-- v12: 기둥을 가늘고 드물게 (빔도 바닥에서 6 높이로 낮춤 → 덜 튀어나옴)
			Kit.Part(
				m,
				"Pylon",
				Vector3.new(0.9, a.Y - floorY - 1.5, 0.9),
				CFrame.new(a.X, (a.Y + floorY) / 2 - 0.75, a.Z),
				Color3.fromRGB(230, 230, 236),
				Enum.Material.Metal
			)
		end
	end
	-- 승강장 (빔 옆 데크 + 계단 느낌 경사)
	Kit.Part(
		m,
		"Platform",
		Vector3.new(34, 0.6, 4),
		CFrame.new(-40, floorY + 12.1, 164.4),
		Color3.fromRGB(70, 74, 100),
		Enum.Material.DiamondPlate
	)
	for _, x in { -56, -24 } do
		Kit.Part(
			m,
			"PlatformLeg",
			Vector3.new(0.8, 12.1, 0.8),
			CFrame.new(x, floorY + 6.05, 164.4),
			Kit.C.MetalDark,
			Enum.Material.Metal
		)
	end
	Kit.Part(
		m,
		"Canopy",
		Vector3.new(36, 0.5, 9),
		CFrame.new(-40, floorY + 20.5, 161),
		Color3.fromRGB(60, 150, 230),
		Enum.Material.SmoothPlastic
	)
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(-40, floorY + 8.5, 154.6), Vector3.new(0, 0, -1)),
		16,
		2.2,
		Color3.fromRGB(30, 80, 150),
		"월드 모노레일 SKYLINE MONORAIL",
		{
			TextColor = Kit.C.White,
			Light = true,
		}
	)
	prompt(m, def.Prompt, "Ride", { Park_RideId = def.Id })
end

------------------------------------------------------------------------
-- v12 코멧 스핀 (로범 아일랜드 서쪽 8자 코스터)
------------------------------------------------------------------------

-- v13: 코멧 스핀·네온 러시·꼬마 드래곤 공용 (데크·울타리 크기는 레일 범위에서 계산)
type CoasterStyle = { rail: Color3, spine: Color3, deck: Color3, board: Color3, text: Color3, title: string }
local function coasterRide(parent: Instance, id: string, style: CoasterStyle)
	local m = Kit.Model(parent, id)
	local def = RideDefs.Get(id) :: RideDefs.RideDef
	local spline = track(m, id, style.rail, style.spine, 2, 1.3)
	if not spline then
		return
	end
	local q = def.Queue :: RideDefs.Queue
	local ground = q.Center.Y
	local samples: { Vector3 } = {}
	for s = 0, spline.Length, 2 do
		table.insert(samples, spline:At(s).Position)
	end
	-- 기둥: 아래로 다른 레일이 지나가면 생략
	for s = 0, spline.Length, 6 do
		local p = spline:At(s).Position
		if p.Y - ground < 2.4 then
			continue
		end
		local blocked = false
		for _, o in samples do
			if o.Y < p.Y - 3 and Vector3.new(o.X - p.X, 0, o.Z - p.Z).Magnitude < 3 then
				blocked = true
				break
			end
		end
		if not blocked then
			local top = p.Y - 1 - ground
			Kit.Part(
				m,
				"Support",
				Vector3.new(1.2, top, 1.2),
				CFrame.new(p.X, ground + top / 2, p.Z),
				Color3.fromRGB(236, 236, 244),
				Enum.Material.Metal
			)
		end
	end
	-- 바닥 데크 + 울타리 (남쪽 가운데 = 대기줄 쪽 입구)
	local x1, x2, z1, z2 = math.huge, -math.huge, math.huge, -math.huge
	for _, o in samples do
		x1, x2 = math.min(x1, o.X), math.max(x2, o.X)
		z1, z2 = math.min(z1, o.Z), math.max(z2, o.Z)
	end
	x1, x2, z1, z2 = x1 - 4, x2 + 4, z1 - 4, z2 + 4
	local c = Vector3.new((x1 + x2) / 2, ground, (z1 + z2) / 2)
	Kit.Part(
		m,
		"Deck",
		Vector3.new(x2 - x1, 0.4, z2 - z1),
		CFrame.new(c + Vector3.new(0, 0.2, 0)),
		style.deck,
		Enum.Material.DiamondPlate
	)
	Kit.Fence(m, Vector3.new(x1, ground, z2), Vector3.new(c.X - 4, ground, z2))
	Kit.Fence(m, Vector3.new(c.X + 4, ground, z2), Vector3.new(x2, ground, z2))
	Kit.Fence(m, Vector3.new(x1, ground, z1), Vector3.new(x2, ground, z1))
	Kit.Fence(m, Vector3.new(x1, ground, z1), Vector3.new(x1, ground, z2))
	Kit.Fence(m, Vector3.new(x2, ground, z1), Vector3.new(x2, ground, z2))
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(c.X, ground + 9, z2 + 0.6), Vector3.new(0, 0, 1)),
		18,
		3,
		style.board,
		style.title,
		{ TextColor = style.text, Light = true, Font = Enum.Font.LuckiestGuy }
	)
	for _, sx in { -8, 8 } do
		Kit.Part(
			m,
			"SignPost",
			Vector3.new(0.7, 10, 0.7),
			CFrame.new(c.X + sx, ground + 5, z2 + 0.6),
			style.board,
			Enum.Material.Metal
		)
	end
	prompt(m, def.Prompt, "Ride", { Park_RideId = def.Id })
end

function RideMap.Build(parent: Instance)
	local folder = Kit.Folder(parent, "Rides")
	Kit.Seed(3131)
	nightLoop(folder)
	starCruiser(folder)
	balloon(folder)
	carousel(folder)
	pirateShip(folder)
	DesertVoyage.Build(folder) -- v13: 거대한 닫힌 궁전
	-- v13: 지하 새 놀이기구 4개
	pirateShip(folder, "StormViking", "🌊 폭풍 바이킹 STORM VIKING")
	carousel(folder, "CloudCarousel", "☁ 구름 회전목마 CLOUD CAROUSEL", true)
	coasterRide(folder, "NeonRush", {
		rail = Color3.fromRGB(255, 70, 200),
		spine = Color3.fromRGB(40, 30, 80),
		deck = Color3.fromRGB(46, 40, 90),
		board = Color3.fromRGB(30, 20, 60),
		text = Color3.fromRGB(255, 120, 230),
		title = "⚡ 네온 러시 NEON RUSH",
	})
	coasterRide(folder, "DragonCoaster", {
		rail = Color3.fromRGB(90, 210, 110),
		spine = Color3.fromRGB(230, 120, 40),
		deck = Color3.fromRGB(120, 170, 110),
		board = Color3.fromRGB(40, 110, 60),
		text = Color3.fromRGB(255, 230, 120),
		title = "🐉 꼬마 드래곤 LITTLE DRAGON",
	})
	monorail(folder)
	-- v12: 로범 아일랜드 새 놀이기구 2개 (예전 COMING SOON 자리)
	pirateShip(folder, "ThunderSwing", "⚡ 썬더 스윙 THUNDER SWING")
	coasterRide(folder, "CometSpin", {
		rail = Color3.fromRGB(120, 220, 255),
		spine = Color3.fromRGB(60, 70, 130),
		deck = Color3.fromRGB(70, 80, 120),
		board = Color3.fromRGB(40, 50, 110),
		text = Color3.fromRGB(150, 230, 255),
		title = "☄ 코멧 스핀 COMET SPIN",
	})
	QueueLanes.Build(folder)
	RideBlocks.Build(folder)
	bumperArena(folder)
	mummyHouse(folder)
	return folder
end

return RideMap
