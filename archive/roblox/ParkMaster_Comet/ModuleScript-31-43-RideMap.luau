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

local RideMap = {}

local FLOOR_B1 = Config.Game.Map.Dome.B1Y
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
		local floorY = if inPit then FLOOR_B1 else 0
		-- v9: 빙판(링크 펜스 안)과 북·남 출입문 안쪽 길 위에는 기둥을 세우지 않음
		local onIce = inPit and math.abs(p.X) < 62 and math.abs(p.Z) < 37
		local onGatePath = inPit and math.abs(p.X) < 7
		if upright and inHall and p.Y > floorY + 8 and not onIce and not onGatePath then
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
	-- 2F 동쪽 회랑 남쪽 승강장 (v9: 레일 x 254, z 78~124). 대기줄은 Queue가 짓는다
	local def = RideDefs.Get("NightLoop") :: RideDefs.RideDef
	local y = 24
	local SZ = 101 -- 승강장 가운데 z
	local st = Kit.Model(m, "Station")
	Kit.Fence(st, Vector3.new(248.6, y, 76), Vector3.new(248.6, y, 126)) -- 레일 안쪽 (아트리움 쪽)
	-- 레일이 회랑 끝을 지나는 틈 (북쪽으로 나가는 곳 z≈50, 남쪽에서 들어오는 곳 z≈140)
	Kit.Invisible(st, "GapBlockN", Vector3.new(0.6, 8, 28), CFrame.new(HALL_X, y + 4, 50))
	Kit.Invisible(st, "GapBlockS", Vector3.new(0.6, 8, 20), CFrame.new(HALL_X, y + 4, 140))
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
	local y = 72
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
	local face = Kit.Deco(
		m,
		"Facade",
		Vector3.new(x2 - x1 + 2, top - y, 0.4),
		CFrame.new(0, (y + top) / 2, z2 + 1.25),
		Color3.fromRGB(30, 34, 90)
	)
	face.CastShadow = false
	Kit.Box(
		m,
		"FacadeHole",
		-12,
		10,
		y,
		y + 9,
		z2 + 1,
		z2 + 1.5,
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{ Transparency = 1, Collide = false }
	)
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
	local n = math.floor(spline.Length / step)
	for i = 0, n - 1 do
		local a = spline:At(i * step).Position + Vector3.new(0, railUp, 0)
		local b = spline:At((i + 1) * step).Position + Vector3.new(0, railUp, 0)
		Kit.Beam(rail, "Rail", a, b, 1.2, 0.8, Kit.C.Gold, Enum.Material.Metal)
		if i % 5 == 0 then
			local roofY = 98 + 34 * math.sqrt(math.max(0, 1 - (a.Z / 121) ^ 2))
			Kit.Rod(rail, "Hanger", a, Vector3.new(a.X, roofY - 1, a.Z), 0.18, Kit.C.White)
		end
	end
	-- 4F 서쪽 승강장
	local y = 72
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
	st:PivotTo(st:GetPivot() + Vector3.new(-136, 0, 0)) -- v6: 4층 서쪽 회랑 (승강장은 옛 좌표로 짓고 이동)
	prompt(st, def.Prompt, "Ride", { Park_RideId = def.Id })
end

------------------------------------------------------------------------
-- 회전목마 (고정 부분)
------------------------------------------------------------------------

local function carousel(parent: Instance)
	-- v6 고급 회전목마: 3단 대리석 받침, 거울·그림 기둥, 줄무늬 2단 지붕, 물결 장식 띠 + 전구, 금 기둥, 울타리, 사진 스폿
	local m = Kit.Model(parent, "Carousel")
	local def = RideDefs.Get("Carousel") :: RideDefs.RideDef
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
	disc("Drum", 5.2, 10, 17, Color3.fromRGB(255, 220, 230), Enum.Material.SmoothPlastic)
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
	for _, y in { 2.5, 6.2, 13.8, 18 } do
		disc("DrumBand", 5.5, y, 0.5, gold, Enum.Material.Metal, false)
	end
	-- 바깥 금 기둥 12개 (지붕 받침)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2 + 0.13
		Kit.Pillar(
			m,
			"OuterPost",
			0.55,
			17,
			c + Vector3.new(math.cos(a) * (R + 0.4), 2, math.sin(a) * (R + 0.4)),
			gold,
			Enum.Material.Metal,
			true
		)
	end
	-- 1단 지붕: 물결 장식 띠 (분홍·크림 번갈아) + 전구
	local roofY = 19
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
	local apex = coneBase + Vector3.new(0, 8, 0)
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
	Kit.Cone(m, c + Vector3.new(0, roofY + 11, 0), 7, 6, 16, Color3.fromRGB(110, 170, 230), Enum.Material.SmoothPlastic)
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
		"기사의 회전목마 KNIGHT'S CAROUSEL",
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
			CFrame.new(stand.X, 0.06, stand.Z) * CFrame.Angles(0, 0, math.rad(90)),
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
		{ Vector3.new(b.X1, 0, b.Z2), Vector3.new(cx - 4, 0, b.Z2) },
		{ Vector3.new(cx + 4, 0, b.Z2), Vector3.new(b.X2, 0, b.Z2) },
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
end

------------------------------------------------------------------------
-- 미라의 무덤 (3F 남동쪽 귀신의 집)
------------------------------------------------------------------------

RideMap.Mummy = Config.Game.Map.Mummy
-- 미로 세부는 옛 좌표(X1 108, Z1 66)로 짓고 Config 위치로 옮긴다
local MUMMY_OLD = { X1 = 108, X2 = 152, Z1 = 66, Z2 = 102, Y = 72 }

local function mummyHouse(parent: Instance)
	local m = Kit.Model(parent, "MummyTomb")
	local b = MUMMY_OLD
	local sand = Color3.fromRGB(196, 166, 116)
	local darkSand = Color3.fromRGB(70, 56, 40)
	local top = b.Y + 21.6
	-- 바깥 벽 (북쪽 = 아트리움 쪽 정면, 입구 x 112~118, 출구 x 142~148)
	Kit.Box(m, "WallS", b.X1, b.X2, b.Y, top, b.Z2, b.Z2 + 1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "WallW", b.X1 - 1, b.X1, b.Y, top, b.Z1, b.Z2 + 1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "WallE", b.X2, b.X2 + 1, b.Y, top, b.Z1, b.Z2 + 1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "WallN1", b.X1, 112, b.Y, top, b.Z1 - 1, b.Z1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "WallN2", 118, 142, b.Y, top, b.Z1 - 1, b.Z1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "WallN3", 148, b.X2, b.Y, top, b.Z1 - 1, b.Z1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "WallNTop1", 112, 118, b.Y + 9, top, b.Z1 - 1, b.Z1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "WallNTop2", 142, 148, b.Y + 9, top, b.Z1 - 1, b.Z1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "Ceiling", b.X1, b.X2, top - 0.4, top, b.Z1, b.Z2, darkSand, Enum.Material.Sandstone)
	Kit.Box(m, "Floor", b.X1, b.X2, b.Y, b.Y + 0.15, b.Z1, b.Z2, darkSand, Enum.Material.Sand)
	-- 미로 벽 (입구 → 지그재그 → 출구)
	local maze = {
		{ 118, b.Z1, 118, 94 },
		{ 124, 74, 124, b.Z2 },
		{ 130, b.Z1, 130, 94 },
		{ 136, 74, 136, b.Z2 },
		{ 142, b.Z1, 142, 94 },
	}
	for _, w in maze do
		Kit.Box(
			m,
			"Maze",
			w[1] - 0.6,
			w[1] + 0.6,
			b.Y,
			b.Y + 12,
			math.min(w[2], w[4]),
			math.max(w[2], w[4]),
			sand:Lerp(Color3.new(0, 0, 0), 0.25),
			Enum.Material.Sandstone
		)
	end
	-- 횃불 (깜빡이는 주황 빛)
	for _, p in
		{
			Vector3.new(112, b.Y + 6, 80),
			Vector3.new(121, b.Y + 6, 98),
			Vector3.new(127, b.Y + 6, 70),
			Vector3.new(133, b.Y + 6, 98),
			Vector3.new(139, b.Y + 6, 70),
			Vector3.new(149, b.Y + 6, 90),
		}
	do
		local torch = Kit.Deco(
			m,
			"Torch",
			Vector3.new(0.6, 0.8, 0.6),
			CFrame.new(p),
			Color3.fromRGB(255, 140, 40),
			Enum.Material.Neon
		)
		local light = Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1.2
		light.Color = Color3.fromRGB(255, 120, 40)
		light.Parent = torch
		torch:SetAttribute("Park_Flicker", true)
		local fire = Instance.new("Fire")
		fire.Size = 1.4
		fire.Heat = 4
		fire.Parent = torch
	end
	-- 관 (장식 → 놀래키기 위치 표시)
	for _, p in { Vector3.new(121, b.Y, 84), Vector3.new(133, b.Y, 80), Vector3.new(145, b.Y, 96) } do
		Kit.Part(
			m,
			"Coffin",
			Vector3.new(2.6, 1.6, 6.4),
			CFrame.new(p + Vector3.new(0, 0.8, 0)),
			Color3.fromRGB(150, 110, 50),
			Enum.Material.Wood
		)
		Kit.Deco(
			m,
			"CoffinLid",
			Vector3.new(2.4, 0.3, 6),
			CFrame.new(p + Vector3.new(0, 1.75, 0)),
			Kit.C.Gold,
			Enum.Material.Metal
		)
	end
	-- 놀래키기 구역 (클라이언트 Haunted가 지나가는 순간 미라를 튀어나오게)
	for i, p in { Vector3.new(121, b.Y + 3, 90), Vector3.new(133, b.Y + 3, 76), Vector3.new(145, b.Y + 3, 90) } do
		local zone = Kit.Invisible(m, "ScareZone", Vector3.new(5, 6, 5), CFrame.new(p))
		zone.CanCollide = false
		zone:SetAttribute("Park_Scare", i)
	end
	-- 정면: 신전 기둥 + 간판 + 눈 문양
	for _, x in { 110, 120, 140, 150 } do
		Kit.Part(
			m,
			"Column",
			Vector3.new(2.2, 16, 2.2),
			CFrame.new(x, b.Y + 8, b.Z1 - 2.2),
			sand,
			Enum.Material.Sandstone
		)
		Kit.Deco(
			m,
			"ColumnCap",
			Vector3.new(3, 1, 3),
			CFrame.new(x, b.Y + 16.5, b.Z1 - 2.2),
			Kit.C.Gold,
			Enum.Material.Metal
		)
	end
	Kit.Part(
		m,
		"Lintel",
		Vector3.new(b.X2 - b.X1 + 4, 2, 4),
		CFrame.new((b.X1 + b.X2) / 2, b.Y + 18, b.Z1 - 2.2),
		sand,
		Enum.Material.Sandstone
	)
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(130, b.Y + 13, b.Z1 - 1.2), Vector3.new(0, 0, -1)),
		18,
		3.2,
		Color3.fromRGB(40, 30, 20),
		"파라오의 무덤 PHARAOH'S TOMB",
		{
			TextColor = Color3.fromRGB(255, 200, 80),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
	local exitSign = Kit.Deco(
		m,
		"ExitSign",
		Vector3.new(5, 1.2, 0.2),
		Kit.Face(Vector3.new(145, b.Y + 10, b.Z1 - 1.2), Vector3.new(0, 0, -1)),
		Color3.fromRGB(30, 120, 60),
		Enum.Material.Neon
	)
	Kit.Text(exitSign, "EXIT 출구", { Face = Enum.NormalId.Front })
	local inSign = Kit.Deco(
		m,
		"InSign",
		Vector3.new(5, 1.2, 0.2),
		Kit.Face(Vector3.new(115, b.Y + 10, b.Z1 - 1.2), Vector3.new(0, 0, -1)),
		Color3.fromRGB(160, 30, 30),
		Enum.Material.Neon
	)
	Kit.Text(inSign, "ENTER 입장", { Face = Enum.NormalId.Front })
	m:SetAttribute("Park_Zone", "MummyTomb")
	local target = RideMap.Mummy
	m:PivotTo(m:GetPivot() + Vector3.new(target.X1 - b.X1, target.Y - b.Y, target.Z1 - b.Z1))
end

------------------------------------------------------------------------
-- 해적선 (1F 남서쪽 항구)
------------------------------------------------------------------------

local function pirateShip(parent: Instance)
	local m = Kit.Model(parent, "PirateShip")
	local def = RideDefs.Get("PirateShip") :: RideDefs.RideDef
	local pivot = def.Pivot :: Vector3
	local floorY = 0
	local wood = Color3.fromRGB(120, 78, 46)
	-- 항구 바닥 (나무 부두) + 물결 바닥
	Kit.Part(
		m,
		"Dock",
		Vector3.new(60, 0.4, 36),
		CFrame.new(pivot.X, floorY + 0.2, pivot.Z),
		Color3.fromRGB(150, 104, 66),
		Enum.Material.WoodPlanks
	)
	local water = Kit.Deco(
		m,
		"HarborWater",
		Vector3.new(44, 0.2, 16),
		CFrame.new(pivot.X, floorY + 0.45, pivot.Z),
		Color3.fromRGB(70, 150, 190),
		Enum.Material.Glass
	)
	water.Transparency = 0.2
	-- A자 받침 (앞뒤 2개)
	for _, dz in { -5.5, 5.5 } do
		local top = Vector3.new(pivot.X, pivot.Y + 0.6, pivot.Z + dz)
		for _, dx in { -9, 9 } do
			Kit.Beam(
				m,
				"Frame",
				Vector3.new(pivot.X + dx, floorY, pivot.Z + dz),
				top,
				1.4,
				1.4,
				Color3.fromRGB(60, 40, 30),
				Enum.Material.Wood,
				true
			)
		end
	end
	Kit.Part(m, "Axle", Vector3.new(1.2, 1.2, 12), CFrame.new(pivot), Kit.C.Gold, Enum.Material.Metal)
	-- 둘레 울타리 (입구 = 북쪽 가운데)
	local x1, x2, z1, z2 = pivot.X - 26, pivot.X + 26, pivot.Z - 16, pivot.Z + 16
	Kit.Fence(m, Vector3.new(x1, floorY, z1), Vector3.new(pivot.X - 4, floorY, z1))
	Kit.Fence(m, Vector3.new(pivot.X + 4, floorY, z1), Vector3.new(x2, floorY, z1))
	Kit.Fence(m, Vector3.new(x1, floorY, z1), Vector3.new(x1, floorY, z2))
	Kit.Fence(m, Vector3.new(x2, floorY, z1), Vector3.new(x2, floorY, z2))
	-- 항구 소품: 등대 기둥 + 깃발 + 밧줄 말뚝
	for _, x in { x1 + 2, x2 - 2 } do
		Kit.Pillar(m, "Bollard", 0.7, 2, Vector3.new(x, floorY, z1 + 2), wood, Enum.Material.Wood, true)
	end
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(pivot.X, floorY + 6, z1 - 0.4), Vector3.new(0, 0, -1)),
		14,
		2.6,
		Color3.fromRGB(60, 40, 30),
		"해적선 그란데 GRAND GALLEON",
		{
			TextColor = Color3.fromRGB(255, 210, 120),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
	for _, sx in { -6, 6 } do
		Kit.Part(
			m,
			"SignPost",
			Vector3.new(0.6, 7, 0.6),
			CFrame.new(pivot.X + sx, floorY + 3.5, z1 - 0.4),
			wood,
			Enum.Material.Wood
		)
	end
	prompt(m, def.Prompt, "Ride", { Park_RideId = def.Id })
end

------------------------------------------------------------------------
-- 정글 후룸 (물길 + 정글 + 물보라 수조)
------------------------------------------------------------------------

local function flume(parent: Instance)
	local m = Kit.Model(parent, "Flume")
	local def = RideDefs.Get("Flume") :: RideDefs.RideDef
	local spline = RideDefs.LocalSpline("Flume") -- 옛 좌표로 짓고 끝에 Offset만큼 이동
	if not spline then
		return
	end
	local trough = Color3.fromRGB(150, 110, 70)
	local water = Color3.fromRGB(80, 170, 200)
	local step = 3
	for i = 0, math.floor(spline.Length / step) - 1 do
		local a = spline:At(i * step)
		local b = spline:At((i + 1) * step)
		local pa, pb = a.Position, b.Position
		Kit.Beam(
			m,
			"TroughFloor",
			pa - Vector3.new(0, 0.2, 0),
			pb - Vector3.new(0, 0.2, 0),
			4.6,
			0.4,
			trough,
			Enum.Material.Wood
		)
		local w = Kit.Beam(
			m,
			"Water",
			pa + Vector3.new(0, 0.15, 0),
			pb + Vector3.new(0, 0.15, 0),
			3.8,
			0.2,
			water,
			Enum.Material.Glass
		)
		w.Transparency = 0.3
		for _, sx in { -2.3, 2.3 } do
			Kit.Beam(
				m,
				"TroughSide",
				(a * CFrame.new(sx, 0.6, 0)).Position,
				(b * CFrame.new(sx, 0.6, 0)).Position,
				0.4,
				1.6,
				trough,
				Enum.Material.Wood
			)
		end
		-- 받침 (바닥에서 들려 있는 곳)
		if i % 4 == 0 then
			local floorY = if math.abs(pa.X) < 96 and math.abs(pa.Z) < 56 then FLOOR_B1 else 0
			if pa.Y - floorY > 3 then
				Kit.Part(
					m,
					"Stilt",
					Vector3.new(0.9, pa.Y - floorY - 0.4, 0.9),
					CFrame.new(pa.X, (pa.Y + floorY) / 2 - 0.2, pa.Z),
					Color3.fromRGB(90, 60, 40),
					Enum.Material.Wood
				)
			end
		end
	end
	-- 낙하 끝 물보라 수조 (지하 1층)
	local pool = Kit.Deco(
		m,
		"SplashPool",
		Vector3.new(14, 0.3, 40),
		CFrame.new(-78, FLOOR_B1 + 0.3, 12),
		water,
		Enum.Material.Glass
	)
	pool.Transparency = 0.25
	local splashAt = Kit.Invisible(m, "SplashFx", Vector3.new(4, 1, 4), CFrame.new(-78, FLOOR_B1 + 1.5, -6))
	splashAt.CanCollide = false
	splashAt:SetAttribute("Park_Splash", true)
	-- 1층 북서 정글: 바위산 + 야자수 + 덩굴
	local rock = Color3.fromRGB(120, 108, 92)
	local rockAt = { Vector3.new(-160, 0, -92), Vector3.new(-120, 0, -104), Vector3.new(-140, 0, -70) }
	local rockSize = { 14, 12, 9 }
	for ri, at in rockAt do
		local size = rockSize[ri]
		Kit.Part(
			m,
			"Rock",
			Vector3.new(size, size * 0.8, size),
			CFrame.new(at + Vector3.new(0, size * 0.4, 0)) * CFrame.Angles(0, math.rad(at.X % 60), 0),
			rock,
			Enum.Material.Rock
		)
	end
	for _, p in
		{
			Vector3.new(-170, 0, -70),
			Vector3.new(-150, 0, -64),
			Vector3.new(-112, 0, -70),
			Vector3.new(-128, 0, -90),
			Vector3.new(-170, 0, -106),
		}
	do
		Kit.Tree(m, p, Kit.R(1.1, 1.4), "Palm")
	end
	-- 정글 바닥 (풀) + 간판
	Kit.Box(m, "JungleFloor", -176, -96, 0, 0.15, -106, -60, Color3.fromRGB(90, 140, 70), Enum.Material.Grass)
	Kit.SignBoard(
		m,
		-- v9: 대기줄이 구덩이 바깥(서쪽 지하 홀)으로 옮겨져서 간판도 구덩이 벽 바깥면에 (Offset 전 좌표)
		Kit.Face(Vector3.new(-93.7, FLOOR_B1 + 12, 26), Vector3.new(-1, 0, 0)),
		16,
		3,
		Color3.fromRGB(40, 90, 50),
		"정글 후룸 JUNGLE FLUME",
		{
			TextColor = Color3.fromRGB(255, 240, 160),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
	Kit.Part(
		m,
		"StationDeck",
		Vector3.new(5, 0.5, 30),
		CFrame.new(-84.5, FLOOR_B1 + 0.25, 24),
		Color3.fromRGB(150, 104, 66),
		Enum.Material.WoodPlanks
	)
	prompt(m, def.Prompt, "Ride", { Park_RideId = def.Id })
	m:PivotTo(m:GetPivot() + (def.Offset or Vector3.zero))
end

------------------------------------------------------------------------
-- 사막의 모험 (1F 북동쪽 아라비안 궁전)
------------------------------------------------------------------------

local function desertPalace(parent: Instance)
	local m = Kit.Model(parent, "DesertPalace")
	local def = RideDefs.Get("DesertBoat") :: RideDefs.RideDef
	local spline = RideDefs.LocalSpline("DesertBoat") -- 옛 좌표로 짓고 끝에 Offset만큼 이동
	local sand = Color3.fromRGB(232, 206, 160)
	local x1, x2, z1, z2 = 98, 176, -108, -62
	local top = 21.6
	-- 안쪽 벽·천장 (밤하늘 같은 남보라)
	Kit.Box(m, "Ceiling", x1, x2, top - 0.4, top, z1, z2, Color3.fromRGB(20, 16, 50), Enum.Material.SmoothPlastic)
	Kit.Box(m, "WallW", x1 - 1, x1, 0, top, z1, z2, sand, Enum.Material.Sandstone)
	Kit.Box(m, "WallFrontL", x1, 120, 0, top, z2, z2 + 1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "WallFrontR", 136, x2, 0, top, z2, z2 + 1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "WallFrontTop", 120, 136, 9, top, z2, z2 + 1, sand, Enum.Material.Sandstone)
	Kit.Box(m, "Floor", x1, x2, 0, 0.12, z1, z2, Color3.fromRGB(60, 44, 40), Enum.Material.Sand)
	-- 정면: 양파 돔 + 첨탑 + 아치 입구
	for _, x in { 104, 168 } do
		Kit.Pillar(m, "Minaret", 2, 20, Vector3.new(x, 0, z2 + 1.5), sand, Enum.Material.Sandstone, true)
		Kit.Shape(
			Kit.Deco(
				m,
				"MinaretDome",
				Vector3.new(4.6, 5.4, 4.6),
				CFrame.new(x, 21.5, z2 + 1.5),
				Color3.fromRGB(60, 150, 170),
				Enum.Material.SmoothPlastic
			),
			Enum.PartType.Ball
		)
	end
	Kit.Shape(
		Kit.Deco(m, "BigDome", Vector3.new(14, 10, 14), CFrame.new(128, 20, z2 + 3), Kit.C.Gold, Enum.Material.Metal),
		Enum.PartType.Ball
	)
	local arch = Kit.Shape(
		Kit.Deco(
			m,
			"Arch",
			Vector3.new(0.4, 16, 16),
			CFrame.new(128, 9, z2 + 1.3) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(196, 150, 90),
			Enum.Material.Sandstone
		),
		Enum.PartType.Cylinder
	)
	arch.Transparency = 0
	for i = 0, 9 do
		local lamp = Kit.Deco(
			m,
			"Lantern",
			Vector3.new(0.9, 1.4, 0.9),
			CFrame.new(104 + i * 7, 14, z2 + 1.8),
			Color3.fromRGB(255, 170, 70),
			Enum.Material.Neon
		)
		Kit.Light(lamp, 10, 0.8, Color3.fromRGB(255, 170, 70))
	end
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(128, 16.5, z2 + 1.9), Vector3.new(0, 0, 1)),
		18,
		2.8,
		Color3.fromRGB(90, 40, 70),
		"사막의 모험 DESERT VOYAGE",
		{
			TextColor = Color3.fromRGB(255, 220, 140),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
	-- 물길
	if spline then
		local water = Color3.fromRGB(60, 120, 170)
		for i = 0, math.floor(spline.Length / 3) - 1 do
			local a = spline:At(i * 3).Position
			local b = spline:At((i + 1) * 3).Position
			local w = Kit.Beam(
				m,
				"Canal",
				a + Vector3.new(0, -0.3, 0),
				b + Vector3.new(0, -0.3, 0),
				5,
				0.3,
				water,
				Enum.Material.Glass
			)
			w.Transparency = 0.2
		end
	end
	-- 안: 모래언덕, 야자수, 보물 더미, 램프
	for _, d in { Vector3.new(160, 0, -92), Vector3.new(118, 0, -84), Vector3.new(146, 0, -80) } do
		Kit.Shape(
			Kit.Deco(m, "Dune", Vector3.new(12, 5, 9), CFrame.new(d), Color3.fromRGB(214, 176, 110), Enum.Material.Sand),
			Enum.PartType.Ball
		)
	end
	for _, p in { Vector3.new(134, 0, -94), Vector3.new(152, 0, -78) } do
		Kit.Shape(
			Kit.Deco(
				m,
				"Treasure",
				Vector3.new(4, 3, 4),
				CFrame.new(p + Vector3.new(0, 1, 0)),
				Kit.C.Gold,
				Enum.Material.Neon
			),
			Enum.PartType.Ball
		)
	end
	for _, p in
		{ Vector3.new(110, 6, -104), Vector3.new(150, 6, -106), Vector3.new(172, 6, -70), Vector3.new(124, 6, -76) }
	do
		local l = Kit.Deco(
			m,
			"InnerLamp",
			Vector3.new(1, 1.4, 1),
			CFrame.new(p),
			Color3.fromRGB(255, 160, 60),
			Enum.Material.Neon
		)
		local light = Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 1
		light.Color = Color3.fromRGB(255, 160, 80)
		light.Parent = l
	end
	for _ = 1, 30 do
		Kit.Deco(
			m,
			"Star",
			Vector3.new(0.3, 0.3, 0.3),
			CFrame.new(Kit.R(x1 + 2, x2 - 2), top - 0.6, Kit.R(z1 + 2, z2 - 2)),
			Color3.fromRGB(255, 250, 220),
			Enum.Material.Neon
		)
	end
	Kit.Part(
		m,
		"StationDeck",
		Vector3.new(30, 0.5, 3),
		CFrame.new(126, 0.25, -61.5),
		Color3.fromRGB(150, 104, 66),
		Enum.Material.WoodPlanks
	)
	prompt(m, def.Prompt, "Ride", { Park_RideId = def.Id })
	m:PivotTo(m:GetPivot() + (def.Offset or Vector3.zero))
end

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
	local floorY = 48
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
			Enum.Material.Neon
		)
		if i % 4 == 0 then
			Kit.Part(
				m,
				"Pylon",
				Vector3.new(1.2, a.Y - floorY - 1.5, 1.2),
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
		CFrame.new(-40, floorY + 6.6, 162.4),
		Color3.fromRGB(70, 74, 100),
		Enum.Material.DiamondPlate
	)
	for _, x in { -56, -24 } do
		Kit.Part(
			m,
			"PlatformLeg",
			Vector3.new(0.8, 6.6, 0.8),
			CFrame.new(x, floorY + 3.3, 162.4),
			Kit.C.MetalDark,
			Enum.Material.Metal
		)
	end
	Kit.Part(
		m,
		"Canopy",
		Vector3.new(36, 0.5, 9),
		CFrame.new(-40, floorY + 15, 160),
		Color3.fromRGB(60, 150, 230),
		Enum.Material.SmoothPlastic
	)
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(-40, floorY + 12.5, 153.6), Vector3.new(0, 0, -1)),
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

function RideMap.Build(parent: Instance)
	local folder = Kit.Folder(parent, "Rides")
	Kit.Seed(3131)
	nightLoop(folder)
	starCruiser(folder)
	balloon(folder)
	carousel(folder)
	pirateShip(folder)
	flume(folder)
	desertPalace(folder)
	monorail(folder)
	QueueLanes.Build(folder)
	RideBlocks.Build(folder)
	bumperArena(folder)
	mummyHouse(folder)
	return folder
end

return RideMap
