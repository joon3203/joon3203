--!strict
--[[
	Venues — 상점 대신 들어간 "실제로 쓰는 공간" (2026-12-01 사용자 요청: 쉼터·대화 공간·노래방).

	  B1 북쪽   : 노래방 5실 (마이크 프롬프트 → VenueService가 방 상태 Park_Singer, 클라이언트가 조명·화면 연출)
	  B1 남쪽   : 언더랜드 쉼터 — 소파 원형 모임 6곳, 탁자에서 "대화 주제 뽑기" (Park_TopicTable)
	  B1 서쪽   : 스티커 사진관 부스 3개 (클라이언트 Photo: 카운트다운 촬영)
	  B1 동쪽   : 푸드코트 (간식 카운터 + 테이블 좌석)
	  3F 서쪽   : 오락실 — 인형뽑기 기계 6대 (Park_Claw)
	  3F 북쪽   : 푸드코트 2 (테이블)
	  4F 남쪽   : 하늘 무대 (야외 노래 무대, 노래방과 같은 방식) + 관객 벤치

	프롬프트 Attribute Park_Prompt = "Karaoke" | "Topic" | "Photo" | "Claw" (+ Park_Room / Park_TableId 등)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Game.Config)
local Kit = require(script.Parent.Kit)
local Cafe = require(script.Parent.Cafe)
local PhotoStudio = require(script.Parent.PhotoStudio)

local Venues = {}

local B1 = Config.Game.Map.Dome.B1Y
local F3 = Config.Game.Map.Dome.FloorY[3] -- v13: B2 (-48)
local F4 = Config.Game.Map.Dome.FloorY[4] -- v13: B3 (-72)

-- v11: 진짜 같은 마이크 스탠드 (삼각 받침 + 크롬 봉 + 붐 + 그릴 망 마이크 + 빨간 불) + 바닥 "여기 서서 노래" 원.
--      누르는 버튼(토글) 없음: 이 원 안(반지름 3.5)에 서 있으면 VenueService가 목소리를 크게 내보낸다.
local function micStand(parent: Instance, ground: Vector3, toward: Vector3, roomId: string)
	local m = Kit.Model(parent, "MicStand_" .. roomId, true)
	local flat = Vector3.new(toward.X, 0, toward.Z)
	local dir = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local yaw = CFrame.lookAt(Vector3.zero, dir)
	local chrome = Color3.fromRGB(205, 210, 220)
	local black = Color3.fromRGB(28, 28, 32)
	-- 삼각 받침
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		local foot = ground + Vector3.new(math.cos(a) * 1.3, 0.1, math.sin(a) * 1.3)
		Kit.Rod(m, "MicLeg", ground + Vector3.new(0, 0.9, 0), foot, 0.12, black)
	end
	local top = ground + Vector3.new(0, 4.4, 0)
	Kit.Rod(m, "MicPole", ground + Vector3.new(0, 0.8, 0), top, 0.14, chrome)
	Kit.Shape(
		Kit.Deco(
			m,
			"MicClutch",
			Vector3.new(0.3, 0.32, 0.32),
			CFrame.new(ground + Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			black,
			Enum.Material.SmoothPlastic
		),
		Enum.PartType.Cylinder
	)
	-- 붐 (사람 쪽으로 살짝 기울어진 짧은 팔)
	local head = top + dir * 0.9 + Vector3.new(0, 0.35, 0)
	Kit.Rod(m, "MicBoom", top, head, 0.1, chrome)
	-- 마이크: 손잡이(검정) → 금색 띠 → 은색 그릴 망(공)
	local micCf = CFrame.lookAt(head, head + dir + Vector3.new(0, 0.35, 0))
	Kit.Shape(
		Kit.Deco(
			m,
			"MicHandle",
			Vector3.new(1.0, 0.36, 0.36),
			micCf * CFrame.new(0, 0, -0.35) * CFrame.Angles(0, math.pi / 2, 0),
			black,
			Enum.Material.SmoothPlastic
		),
		Enum.PartType.Cylinder
	)
	Kit.Shape(
		Kit.Deco(
			m,
			"MicBand",
			Vector3.new(0.12, 0.44, 0.44),
			micCf * CFrame.new(0, 0, -0.9) * CFrame.Angles(0, math.pi / 2, 0),
			Color3.fromRGB(230, 190, 90),
			Enum.Material.Metal
		),
		Enum.PartType.Cylinder
	)
	Kit.Shape(
		Kit.Deco(
			m,
			"MicGrille",
			Vector3.new(0.7, 0.7, 0.7),
			micCf * CFrame.new(0, 0, -1.2),
			Color3.fromRGB(190, 196, 206),
			Enum.Material.DiamondPlate
		),
		Enum.PartType.Ball
	)
	local led = Kit.Shape(
		Kit.Deco(
			m,
			"MicLed",
			Vector3.new(0.12, 0.12, 0.12),
			micCf * CFrame.new(0, 0.2, -0.45),
			Color3.fromRGB(255, 60, 70),
			Enum.Material.Neon
		),
		Enum.PartType.Ball
	)
	led:SetAttribute("Park_MicLed", roomId)
	-- 바닥 원 + 안내 글씨 (서 있는 자리 = 마이크 앞)
	local spotPos = ground + dir * 2.2
	local ring = Kit.Shape(
		Kit.Deco(
			m,
			"MicSpotRing",
			Vector3.new(0.06, 5, 5),
			CFrame.new(spotPos + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(255, 120, 190),
			Enum.Material.Neon
		),
		Enum.PartType.Cylinder
	)
	ring.Transparency = 0.55
	local spot = Kit.Invisible(m, "MicSpot", Vector3.new(1, 1, 1), CFrame.new(spotPos + Vector3.new(0, 3, 0)))
	spot.CanCollide = false
	spot:SetAttribute("Park_MicRoom", roomId)
	-- v13h: 마이크는 길게 눌러야 켜진다.
	local use = Instance.new("ProximityPrompt")
	use.HoldDuration = 0.55
	use.MaxActivationDistance = 4.8
	use.RequiresLineOfSight = false
	use:SetAttribute("Park_Prompt", "Karaoke")
	use:SetAttribute("Park_Room", roomId)
	use.Parent = spot
	local label = Kit.Deco(
		m,
		"MicSpotLabel",
		Vector3.new(4.6, 0.05, 1.2),
		CFrame.new(spotPos + dir * 3 + Vector3.new(0, 0.08, 0)) * yaw.Rotation * CFrame.Angles(0, math.pi, 0),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic
	)
	label.Transparency = 1
	Kit.Text(
		label,
		"🎤",
		{ Face = Enum.NormalId.Top, TextColor = Color3.fromRGB(255, 220, 240) }
	)
	return m
end

local function prompt(
	parent: Instance,
	at: Vector3,
	kind: string,
	attrs: { [string]: any },
	distance: number?
): BasePart
	local anchor = Kit.Invisible(parent, "PromptAnchor", Vector3.new(1, 1, 1), CFrame.new(at))
	anchor.CanCollide = false
	local p = Instance.new("ProximityPrompt")
	p.ActionText = kind
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 8
	p.RequiresLineOfSight = false
	p:SetAttribute("Park_Prompt", kind)
	for k, v in attrs do
		p:SetAttribute(k, v)
	end
	p.Parent = anchor
	return anchor
end

local function seat(parent: Instance, cf: CFrame, color: Color3)
	local s = Instance.new("Seat")
	s.Name = "Seat"
	s.Anchored = true
	s.Size = Vector3.new(2.2, 0.8, 2.2)
	s.CFrame = cf
	s.Color = color
	s.Material = Enum.Material.Fabric
	s.TopSurface = Enum.SurfaceType.Smooth
	s.Parent = parent
end

-- 2인 소파 (base 정면 = 앉는 사람이 보는 방향)
local function sofa(parent: Instance, base: CFrame, color: Color3)
	Kit.Part(
		parent,
		"SofaBase",
		Vector3.new(5.6, 1.4, 2.6),
		base * CFrame.new(0, 0.7, 0.2),
		color:Lerp(Color3.new(0, 0, 0), 0.15),
		Enum.Material.Fabric
	)
	Kit.Part(parent, "SofaBack", Vector3.new(5.6, 2.6, 0.8), base * CFrame.new(0, 2, 1.4), color, Enum.Material.Fabric)
	for _, sx in { -2.9, 2.9 } do
		Kit.Part(
			parent,
			"SofaArm",
			Vector3.new(0.6, 2, 2.6),
			base * CFrame.new(sx, 1.4, 0.2),
			color,
			Enum.Material.Fabric
		)
	end
	for _, sx in { -1.3, 1.3 } do
		seat(parent, base * CFrame.new(sx, 1.6, 0.1), color) -- 소파 정면을 보고 앉음
	end
end

------------------------------------------------------------------------
-- 노래방
------------------------------------------------------------------------

local ROOM_COLORS = {
	Color3.fromRGB(255, 110, 170),
	Color3.fromRGB(120, 140, 255),
	Color3.fromRGB(90, 210, 190),
	Color3.fromRGB(255, 180, 70),
	Color3.fromRGB(190, 110, 255),
}

-- 방 하나: front = 문 쪽(+Z 방향을 보는 base)
local function karaokeRoom(parent: Instance, base: CFrame, index: number, roomId: string)
	local m = Kit.Model(parent, "Karaoke_" .. roomId)
	m:SetAttribute("Park_KaraokeRoom", roomId)
	local w, d, h = 20, 20, 14
	local accent = ROOM_COLORS[(index - 1) % #ROOM_COLORS + 1]
	local wallC = Color3.fromRGB(34, 26, 52)
	-- 바닥·천장·벽 (정면은 유리 + 문)
	Kit.Part(
		m,
		"Floor",
		Vector3.new(w, 0.2, d),
		base * CFrame.new(0, 0.1, d / 2),
		Color3.fromRGB(50, 40, 70),
		Enum.Material.Carpet
	)
	Kit.Part(m, "Ceiling", Vector3.new(w, 0.6, d), base * CFrame.new(0, h, d / 2), wallC)
	Kit.Part(m, "Back", Vector3.new(w, h, 0.8), base * CFrame.new(0, h / 2, d), wallC)
	for _, sx in { -1, 1 } do
		Kit.Part(m, "Side", Vector3.new(0.8, h, d), base * CFrame.new(sx * w / 2, h / 2, d / 2), wallC)
	end
	for _, sx in { -1, 1 } do
		Kit.Part(
			m,
			"FrontGlass",
			Vector3.new(w / 2 - 2.6, h - 1, 0.3),
			base * CFrame.new(sx * (w / 4 + 1.3), (h - 1) / 2, 0),
			Color3.fromRGB(160, 140, 220),
			Enum.Material.Glass,
			{
				Transparency = 0.55,
				Shadow = false,
			}
		)
	end
	Kit.Part(m, "FrontTop", Vector3.new(w, 1, 0.6), base * CFrame.new(0, h - 0.5, 0), accent, Enum.Material.Neon)
	-- 문 위 네온 간판
	local sign = Kit.Deco(
		m,
		"RoomSign",
		Vector3.new(8, 1.6, 0.3),
		base * CFrame.new(0, h - 2.4, -0.38),
		Color3.fromRGB(20, 16, 30)
	)
	Kit.Text(
		sign,
		string.format("♫  %02d", index),
		{ TextColor = accent, Light = true, Face = Enum.NormalId.Front }
	)
	-- 화면 (뒤벽): SurfaceGui는 클라이언트가 내용 표시 (Park_Screen)
	local screen = Kit.Deco(
		m,
		"Screen",
		Vector3.new(10, 5.6, 0.3),
		base * CFrame.new(0, 5.4, d - 0.6),
		Color3.fromRGB(10, 10, 20),
		Enum.Material.Neon
	)
	screen:SetAttribute("Park_Screen", roomId)
	Kit.Deco(
		m,
		"ScreenFrame",
		Vector3.new(10.8, 6.4, 0.2),
		base * CFrame.new(0, 5.4, d - 0.4),
		Color3.fromRGB(60, 60, 70),
		Enum.Material.Metal
	)
	-- v13h: 시야를 가리던 중앙 가구를 걷어내고 양옆 부스에 선곡대를 둔다.
	local neon = Enum.Material.Neon
	local warm = Color3.fromRGB(255, 214, 149)
	local dark = Color3.fromRGB(20, 17, 38)
	local function panel(x: number, z: number, key: string, glyph: string)
		local station = base * CFrame.new(x, 0, z)
		Kit.Part(m, "Console", Vector3.new(2.4, 2.7, 1.7), station * CFrame.new(0, 1.55, 0), dark, Enum.Material.Metal)
		local pad = Kit.Deco(m, "SongKey", Vector3.new(2.5, 0.25, 1.85), station * CFrame.new(0, 3, 0), accent, neon)
		Kit.Text(pad, glyph, {Face = Enum.NormalId.Top, TextColor = dark})
		local choose = Instance.new("ProximityPrompt")
		choose.MaxActivationDistance = 4
		choose.RequiresLineOfSight = false
		choose.HoldDuration = 0.25
		choose:SetAttribute("Park_Prompt", key)
		choose:SetAttribute("Park_Room", roomId)
		choose.Parent = pad
	end
	-- v13i: 좌우 선곡대 네 곳과 뒤편 두 곳은 예약을 겸한다.
	panel(-7.8, 2.5, "Song1", "♪ 01")
	panel(-4.3, 2.5, "Song2", "♪ 02")
	panel(4.3, 2.5, "Song3", "♪ 03")
	panel(7.8, 2.5, "Song4", "♪ 04")
	panel(-6.7, 16.1, "Song5", "♪ 05")
	panel(6.7, 16.1, "Song6", "♪ 06")
	panel(0, 17.7, "SingStop", "■")
	for _, side in { -1, 1 } do
		sofa(m, base * CFrame.new(side * 7.5, 0.2, 9.8) * CFrame.Angles(0, side * math.pi / 2, 0), accent)
		for k = 1, 11 do
			local height = 2 + 3 * math.sin(k * 0.76 + index)^2
			Kit.Deco(m, "Wave", Vector3.new(0.18, height, 0.39), base * CFrame.new(side * 9.49, 7.6, k * 1.45 + 1), if k % 3 == 0 then warm else accent, neon)
		end
		for _, y in {0.5, 12.9} do
			Kit.Deco(m, "Cove", Vector3.new(0.25, 0.12, 19), base * CFrame.new(side * 9.45, y, 10), accent, neon)
		end
		Kit.Deco(m, "DoorEdge", Vector3.new(0.14, 10, 0.42), base * CFrame.new(side * 2.68, 5.2, 0), warm, neon)
		Kit.Deco(m, "Stack", Vector3.new(2.5, 6.8, 0.75), base * CFrame.new(side * 7.4, 6, 19.15), dark)
		for _, y in {4.5, 7.5} do
			local cf = base * CFrame.new(side * 7.4, y, 18.7) * CFrame.Angles(0, math.pi / 2, 0)
			Kit.Shape(Kit.Deco(m, "Woofer", Vector3.new(0.16, 2, 2), cf, accent, neon), Enum.PartType.Cylinder)
			Kit.Shape(Kit.Deco(m, "Cone", Vector3.new(0.26, 1.75, 1.75), cf, dark), Enum.PartType.Cylinder)
		end
		Kit.Deco(m, "StageEdge", Vector3.new(11, 0.1, 0.14), base * CFrame.new(0, 5.4 + side * 3.2, 19.3), accent, neon)
	end
	local micBase = base * CFrame.new(0, 0.2, 12)
	micStand(m, micBase.Position, micBase.LookVector, roomId)
	-- 디스코볼 + 조명 (클라이언트가 노래 중일 때 돌림·켬)
	local ball = Kit.Shape(
		Kit.Deco(
			m,
			"DiscoBall",
			Vector3.new(1.8, 1.8, 1.8),
			base * CFrame.new(0, h - 1.6, d / 2),
			Color3.fromRGB(220, 220, 230),
			Enum.Material.Foil
		),
		Enum.PartType.Ball
	)
	ball.Reflectance = 0.6
	ball:SetAttribute("Park_Disco", roomId)
	for i, c in { Color3.fromRGB(255, 80, 160), Color3.fromRGB(80, 160, 255), Color3.fromRGB(255, 220, 80) } do
		local spot = Kit.Deco(
			m,
			"PartyLight",
			Vector3.new(0.8, 0.8, 0.8),
			base * CFrame.new((i - 2) * 6, h - 0.8, d / 2 + 4),
			c,
			Enum.Material.Neon
		)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 60
		light.Range = 16
		light.Brightness = 3
		light.Color = c
		light.Enabled = false
		light.Parent = spot
		spot:SetAttribute("Park_PartyLight", roomId)
	end
	local glow = Kit.Deco(
		m,
		"RoomGlow",
		Vector3.new(w - 2, 0.2, 2),
		base * CFrame.new(0, h - 0.4, d - 2),
		accent,
		Enum.Material.Neon
	)
	local l = Instance.new("SurfaceLight")
	l.Face = Enum.NormalId.Bottom
	l.Range = 12
	l.Brightness = 0.8
	l.Color = accent
	l.Parent = glow
	return m
end

local function karaokeRow(parent: Instance)
	local folder = Kit.Folder(parent, "KaraokeRow")
	for i = 1, 5 do
		local x = -48 + (i - 1) * 24
		-- 방 문은 +Z(아트리움 쪽)를 봄: base 로컬 +Z가 방 안쪽이므로 정면을 +Z로, 안쪽 = -Z
		local base = Kit.Face(Vector3.new(x, B1, -82), Vector3.new(0, 0, 1))
		karaokeRoom(folder, base, i, "B1-" .. i)
	end
	Kit.SignBoard(
		folder,
		Kit.Face(Vector3.new(0, B1 + 18, -80), Vector3.new(0, 0, 1)),
		22,
		3,
		Color3.fromRGB(34, 26, 52),
		"🎤 언더랜드 노래방 KARAOKE",
		{
			TextColor = Color3.fromRGB(255, 130, 200),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
end

------------------------------------------------------------------------
-- 쉼터·대화 라운지 (소파 원형 모임 + 대화 주제 탁자)
------------------------------------------------------------------------

local tableCounter = 0

local function pod(parent: Instance, center: Vector3, color: Color3)
	tableCounter += 1
	local m = Kit.Model(parent, "LoungePod")
	Kit.Shape(
		Kit.Deco(
			m,
			"Rug",
			Vector3.new(0.1, 17, 17),
			CFrame.new(center + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			color:Lerp(Color3.new(1, 1, 1), 0.5),
			Enum.Material.Fabric
		),
		Enum.PartType.Cylinder
	)
	Kit.Part(
		m,
		"CoffeeTable",
		Vector3.new(1.4, 5, 5),
		CFrame.new(center + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(250, 246, 240),
		Enum.Material.Marble,
		{
			Shape = Enum.PartType.Cylinder,
		}
	)
	Kit.Pillar(m, "TableLeg", 0.4, 1, center, Kit.C.Gold, Enum.Material.Metal, true)
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * 6.4, 0, math.sin(a) * 6.4)
		sofa(m, Kit.Face(p, center - p), color)
	end
	-- 플로어 스탠드 2개
	for _, a in { math.pi / 4, math.pi * 1.25 } do
		local p = center + Vector3.new(math.cos(a) * 8.6, 0, math.sin(a) * 8.6)
		Kit.Pillar(m, "LampPole", 0.15, 6, p, Kit.C.Gold, Enum.Material.Metal, false)
		local shade = Kit.Deco(
			m,
			"LampShade",
			Vector3.new(1.8, 1.4, 1.8),
			CFrame.new(p + Vector3.new(0, 6.4, 0)),
			Color3.fromRGB(255, 236, 200),
			Enum.Material.Neon
		)
		Kit.Light(shade, 14, 0.9)
	end
	local anchor = prompt(m, center + Vector3.new(0, 2.4, 0), "Topic", { Park_TableId = tableCounter }, 10)
	anchor:SetAttribute("Park_TopicTable", tableCounter)
end

local function lounge(parent: Instance)
	local folder = Kit.Folder(parent, "Lounge")
	local colors = {
		Color3.fromRGB(255, 160, 180),
		Color3.fromRGB(150, 190, 255),
		Color3.fromRGB(170, 220, 170),
		Color3.fromRGB(255, 210, 140),
		Color3.fromRGB(210, 170, 255),
		Color3.fromRGB(255, 180, 140),
	}
	for i, x in { -140, -100, -64, 84, 112, 140 } do
		-- v12: 가운데 두 곳(x ±20)은 카페 건물 자리 → 옆으로
		pod(folder, Vector3.new(x, B1, if math.abs(x) < 90 then 116 else 88), colors[i])
	end
	for _, x in { -120, -40, 40, 120 } do
		Kit.Planter(folder, Vector3.new(x, B1, 94), 3, true, "Round")
	end
	Kit.SignBoard(
		folder,
		Kit.Face(Vector3.new(0, B1 + 12, 102), Vector3.new(0, 0, -1)),
		22,
		3,
		Color3.fromRGB(60, 90, 70),
		"☕ 언더랜드 쉼터 · 대화 라운지",
		{
			TextColor = Color3.fromRGB(255, 240, 200),
			Light = true,
		}
	)
end

------------------------------------------------------------------------
-- 스티커 사진관
------------------------------------------------------------------------

------------------------------------------------------------------------
-- 푸드코트
------------------------------------------------------------------------

local function foodCourt(parent: Instance, center: Vector3, faceDir: Vector3, counters: { string }, alongX: boolean)
	local folder = Kit.Folder(parent, "FoodCourt")
	local colors = {
		Color3.fromRGB(226, 70, 90),
		Color3.fromRGB(240, 160, 60),
		Color3.fromRGB(90, 170, 230),
		Color3.fromRGB(120, 200, 130),
	}
	for i, snack in counters do
		local offset = (i - (#counters + 1) / 2) * 12
		local pos = center + (if alongX then Vector3.new(offset, 0, 0) else Vector3.new(0, 0, offset))
		local base = Kit.Face(pos, faceDir)
		local c = colors[(i - 1) % #colors + 1]
		Kit.Part(
			folder,
			"Counter",
			Vector3.new(9, 3.4, 2.4),
			base * CFrame.new(0, 1.7, 0),
			Color3.fromRGB(250, 246, 240),
			Enum.Material.Marble
		)
		Kit.Deco(folder, "CounterBand", Vector3.new(9.1, 0.8, 2.5), base * CFrame.new(0, 2.6, 0), c)
		Kit.Part(folder, "Menu", Vector3.new(9, 3, 0.4), base * CFrame.new(0, 7.6, 2.4), c, Enum.Material.SmoothPlastic)
		local label = Kit.Deco(
			folder,
			"MenuText",
			Vector3.new(8.4, 2.4, 0.2),
			base * CFrame.new(0, 7.6, 2.15),
			Color3.fromRGB(255, 255, 255)
		)
		local names: { [string]: string } = {
			Churros = "츄러스",
			CottonCandy = "솜사탕",
			IceCream = "아이스크림",
			BubbleTea = "버블티",
			Balloon = "풍선",
		}
		Kit.Text(label, names[snack] or snack, { TextColor = c, Face = Enum.NormalId.Back })
		local anchor = Kit.Invisible(folder, "SnackCounter", Vector3.new(1, 1, 1), base * CFrame.new(0, 4.2, -1.6))
		anchor.CanCollide = false
		anchor:SetAttribute("Park_Snack", snack)
	end
end

local function cafeTables(parent: Instance, origin: Vector3, cols: number, rows: number, gap: number)
	local folder = Kit.Folder(parent, "Tables")
	for cx = 0, cols - 1 do
		for rz = 0, rows - 1 do
			local p = origin + Vector3.new(cx * gap, 0, rz * gap)
			-- 사실적인 카페 테이블 세트 에셋 (의자 2개 위치에 앉는 자리)
			local set = Kit.PlaceAsset(folder, "CafeSet", p, 3.9, 0)
			if set then
				for _, sx in { -1, 1 } do
					local s = Instance.new("Seat")
					s.Name = "Seat"
					s.Anchored = true
					s.Size = Vector3.new(1.8, 0.2, 1.8)
					s.CFrame = CFrame.lookAt(p + Vector3.new(sx * 3, 1.5, 0), p + Vector3.new(0, 1.5, 0))
					s.Transparency = 1
					s.CanCollide = false
					s.Parent = set
				end
				continue
			end
			Kit.Part(
				folder,
				"Table",
				Vector3.new(0.4, 4, 4),
				CFrame.new(p + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Kit.C.White,
				Enum.Material.Marble,
				{
					Shape = Enum.PartType.Cylinder,
				}
			)
			Kit.Pillar(folder, "TableLeg", 0.25, 3, p, Kit.C.MetalDark, Enum.Material.Metal, true)
			for _, a in { 0, math.pi } do
				local sp = p + Vector3.new(math.cos(a) * 3.2, 0, math.sin(a) * 3.2)
				seat(
					folder,
					CFrame.lookAt(sp + Vector3.new(0, 1.4, 0), p + Vector3.new(0, 1.4, 0)),
					Kit.Pick(Kit.C.Pastel)
				)
			end
		end
	end
end

------------------------------------------------------------------------
-- 오락실 (인형뽑기)
------------------------------------------------------------------------

local function arcade(parent: Instance)
	local folder = Kit.Folder(parent, "Arcade")
	local colors = {
		Color3.fromRGB(255, 90, 140),
		Color3.fromRGB(90, 180, 255),
		Color3.fromRGB(255, 200, 60),
		Color3.fromRGB(150, 110, 255),
		Color3.fromRGB(90, 220, 150),
		Color3.fromRGB(255, 140, 70),
	}
	for i = 1, 6 do
		local z = 18 + (i - 1) * 7
		local base = Kit.Face(Vector3.new(-160, F3, z), Vector3.new(1, 0, 0))
		local m = Kit.Model(folder, "ClawMachine")
		local c = colors[i]
		Kit.Part(m, "Cabinet", Vector3.new(5, 3, 5), base * CFrame.new(0, 1.5, 0), c, Enum.Material.SmoothPlastic)
		Kit.Part(
			m,
			"Glass",
			Vector3.new(5, 5, 5),
			base * CFrame.new(0, 5.5, 0),
			Color3.fromRGB(200, 230, 255),
			Enum.Material.Glass,
			{ Transparency = 0.7, Shadow = false }
		)
		Kit.Part(m, "Top", Vector3.new(5.2, 1.2, 5.2), base * CFrame.new(0, 8.6, 0), c, Enum.Material.Neon)
		-- 안에 인형 더미
		for _ = 1, 7 do
			Kit.Shape(
				Kit.Deco(
					m,
					"Plush",
					Vector3.new(1.3, 1.3, 1.3),
					base * CFrame.new(Kit.R(-1.6, 1.6), 3.6 + Kit.R(0, 0.6), Kit.R(-1.6, 1.6)),
					Kit.Pick(Kit.C.Pastel)
				),
				Enum.PartType.Ball
			)
		end
		local claw = Kit.Deco(
			m,
			"Claw",
			Vector3.new(1, 0.8, 1),
			base * CFrame.new(0, 7.4, 0),
			Color3.fromRGB(230, 230, 236),
			Enum.Material.Metal
		)
		claw:SetAttribute("Park_ClawHead", i)
		Kit.Deco(
			m,
			"Joystick",
			Vector3.new(0.3, 0.8, 0.3),
			base * CFrame.new(1, 3.4, -2.2),
			Color3.fromRGB(220, 40, 60),
			Enum.Material.SmoothPlastic
		)
		local anchor = prompt(m, (base * CFrame.new(0, 3, -3)).Position, "Claw", { Park_ClawId = i }, 7)
		anchor:SetAttribute("Park_ClawMachine", i)
	end
	Kit.SignBoard(
		folder,
		Kit.Face(Vector3.new(-160, F3 + 13, 36), Vector3.new(1, 0, 0)),
		16,
		2.6,
		Color3.fromRGB(40, 20, 60),
		"🕹 게임 빌리지 GAME VILLAGE",
		{
			TextColor = Color3.fromRGB(255, 220, 90),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
end

------------------------------------------------------------------------
-- 4F 하늘 무대
------------------------------------------------------------------------

local function skyStage(parent: Instance)
	local m = Kit.Model(parent, "SkyStage")
	m:SetAttribute("Park_KaraokeRoom", "SkyStage")
	local c = Vector3.new(-40, F4, 94)
	Kit.Part(
		m,
		"Stage",
		Vector3.new(30, 2, 12),
		CFrame.new(c + Vector3.new(0, 1, 0)),
		Color3.fromRGB(60, 50, 80),
		Enum.Material.WoodPlanks
	)
	Kit.Deco(
		m,
		"StageEdge",
		Vector3.new(30.2, 0.4, 0.4),
		CFrame.new(c + Vector3.new(0, 2, -6)),
		Color3.fromRGB(255, 120, 200),
		Enum.Material.Neon
	)
	for _, sx in { -14, 14 } do
		Kit.Part(
			m,
			"Truss",
			Vector3.new(1, 14, 1),
			CFrame.new(c + Vector3.new(sx, 9, 4)),
			Color3.fromRGB(200, 200, 210),
			Enum.Material.Metal
		)
	end
	Kit.Part(
		m,
		"TrussTop",
		Vector3.new(30, 1, 1),
		CFrame.new(c + Vector3.new(0, 16, 4)),
		Color3.fromRGB(200, 200, 210),
		Enum.Material.Metal
	)
	local screen = Kit.Deco(
		m,
		"Screen",
		Vector3.new(16, 7, 0.3),
		CFrame.new(c + Vector3.new(0, 8, 5.6)) * CFrame.Angles(0, math.pi, 0),
		Color3.fromRGB(10, 10, 20),
		Enum.Material.Neon
	)
	screen:SetAttribute("Park_Screen", "SkyStage")
	for i, col in
		{
			Color3.fromRGB(255, 80, 160),
			Color3.fromRGB(80, 160, 255),
			Color3.fromRGB(255, 220, 80),
			Color3.fromRGB(120, 255, 180),
		}
	do
		local spot = Kit.Deco(
			m,
			"PartyLight",
			Vector3.new(1, 1, 1),
			CFrame.new(c + Vector3.new(-12 + (i - 1) * 8, 15.2, 4)),
			col,
			Enum.Material.Neon
		)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 50
		light.Range = 24
		light.Brightness = 4
		light.Color = col
		light.Enabled = false
		light.Parent = spot
		spot:SetAttribute("Park_PartyLight", "SkyStage")
	end
	local mic = c + Vector3.new(0, 2, -2)
	micStand(m, mic, Vector3.new(0, 0, 1), "SkyStage")
	for row = 0, 2 do
		for k = -2, 2 do
			Kit.Bench(m, Kit.Face(c + Vector3.new(k * 7, 0, -14 - row * 6), Vector3.new(0, 0, 1)))
		end
	end
	Kit.SignBoard(
		m,
		Kit.Face(c + Vector3.new(0, 18, 4.6), Vector3.new(0, 0, -1)),
		18,
		2.6,
		Color3.fromRGB(60, 50, 80),
		"★ 하늘 무대 SKY STAGE ★",
		{
			TextColor = Color3.fromRGB(255, 200, 240),
			Light = true,
			Font = Enum.Font.LuckiestGuy,
		}
	)
end

------------------------------------------------------------------------
-- 1F 가든 스테이지 (링크 옆 궁전 무대: 공식 가이드맵의 공연장 자리)
------------------------------------------------------------------------

local function gardenStage(parent: Instance)
	local m = Kit.Model(parent, "GardenStage")
	m:SetAttribute("Park_KaraokeRoom", "GardenStage")
	local cream = Color3.fromRGB(246, 232, 204)
	-- 무대 (서쪽 = 아트리움 쪽을 봄)
	Kit.Part(
		m,
		"Stage",
		Vector3.new(16, 2, 44),
		CFrame.new(113, 1, 0),
		Color3.fromRGB(120, 70, 60),
		Enum.Material.WoodPlanks
	)
	Kit.Deco(
		m,
		"StageEdge",
		Vector3.new(0.4, 0.4, 44),
		CFrame.new(105, 2.1, 0),
		Color3.fromRGB(255, 210, 120),
		Enum.Material.Neon
	)
	for i = 0, 3 do
		Kit.Part(
			m,
			"Step",
			Vector3.new(1.2, 0.5 * (i + 1), 10),
			CFrame.new(104.4 - (3 - i) * 1.2, 0.25 * (i + 1), 0),
			Color3.fromRGB(120, 70, 60),
			Enum.Material.WoodPlanks
		)
	end
	-- 궁전 배경벽: 아치 창 + 금 돔 3개
	Kit.Part(m, "Palace", Vector3.new(2, 20, 48), CFrame.new(123, 10, 0), cream, Enum.Material.Plaster)
	for z = -18, 18, 9 do
		Kit.Deco(
			m,
			"Arch",
			Vector3.new(0.4, 9, 4.6),
			CFrame.new(121.9, 9.5, z),
			Color3.fromRGB(70, 50, 90),
			Enum.Material.SmoothPlastic
		)
		Kit.Shape(
			Kit.Deco(
				m,
				"ArchTop",
				Vector3.new(0.4, 4.6, 4.6),
				CFrame.new(121.9, 14, z) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, math.rad(90), 0),
				Color3.fromRGB(70, 50, 90)
			),
			Enum.PartType.Cylinder
		)
		Kit.Deco(m, "ArchFrame", Vector3.new(0.6, 0.6, 5.6), CFrame.new(121.7, 5, z), Kit.C.Gold, Enum.Material.Metal)
	end
	for _, z in { -18, 0, 18 } do
		local size = if z == 0 then 9 else 6
		Kit.Shape(
			Kit.Deco(
				m,
				"Dome",
				Vector3.new(size, size * 1.1, size),
				CFrame.new(123, 20 + size * 0.3, z),
				Kit.C.Gold,
				Enum.Material.Metal
			),
			Enum.PartType.Ball
		)
	end
	Kit.Deco(m, "Cornice", Vector3.new(3, 1, 49), CFrame.new(122.6, 20, 0), Color3.fromRGB(255, 250, 240))
	-- 커튼 + 조명
	for _, z in { -21, 21 } do
		Kit.Deco(
			m,
			"Curtain",
			Vector3.new(0.4, 16, 3),
			CFrame.new(121.6, 10, z),
			Color3.fromRGB(170, 30, 50),
			Enum.Material.Fabric
		)
	end
	for i, col in { Color3.fromRGB(255, 120, 180), Color3.fromRGB(120, 180, 255), Color3.fromRGB(255, 220, 120) } do
		local spot = Kit.Deco(
			m,
			"PartyLight",
			Vector3.new(1, 1, 1),
			CFrame.new(118, 19, -12 + (i - 1) * 12),
			col,
			Enum.Material.Neon
		)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 55
		light.Range = 24
		light.Brightness = 4
		light.Color = col
		light.Enabled = false
		light.Parent = spot
		spot:SetAttribute("Park_PartyLight", "GardenStage")
	end
	local screen = Kit.Deco(
		m,
		"Screen",
		Vector3.new(0.3, 4, 14),
		CFrame.new(121.7, 17, 0) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(20, 14, 30),
		Enum.Material.Neon
	)
	screen:SetAttribute("Park_Screen", "GardenStage")
	local mic = Vector3.new(109, 2, 0)
	micStand(m, mic, Vector3.new(1, 0, 0), "GardenStage")
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(121.6, 23.2, 0), Vector3.new(-1, 0, 0)),
		14,
		2,
		Color3.fromRGB(120, 40, 60),
		"가든 스테이지 GARDEN STAGE",
		{
			TextColor = Color3.fromRGB(255, 230, 160),
			Light = true,
		}
	)
end

-- v6: 옛 배치 좌표로 지은 공간을 통째로 옮긴다 (홀이 넓어지면서 회랑 위치가 바뀜)
local function moved(parent: Instance, name: string, offset: Vector3, build: (Instance) -> ())
	local m = Kit.Model(parent, name)
	build(m)
	m:PivotTo(m:GetPivot() + offset)
end

function Venues.Build(parent: Instance)
	local folder = Kit.Folder(parent, "Venues")
	Kit.Seed(777)
	-- 지하 1층 (구덩이 밖 지하 공간): 노래방·쉼터·사진관·푸드코트
	karaokeRow(folder)
	lounge(folder)
	-- v12: 작은 부스 3개 → 크게 만든 셀프 사진관 (머리띠 벽·거울·부스 4개) PhotoStudio.luau
	PhotoStudio.Build(folder, B1)
	-- v9: 푸드코트 → 링크 남쪽 문 바로 앞 "링크사이드 카페" (카페에서 문·링크가 바로 보이게)
	-- v12: 계산대만 덩그러니 있던 자리를 진짜 카페 건물로 (Cafe.luau: 쇼윈도·계산대·에스프레소 머신·테이블)
	Cafe.Build(folder, B1)
	-- v11: 테이블을 정글 후룸 승강장에서 떼어 남쪽 길 바로 서쪽으로 (사이에 산울타리)
	cafeTables(folder, Vector3.new(-34, B1, 68), 3, 2, 9)
	-- 3F 서쪽 회랑 오락실
	moved(folder, "ArcadeZone", Vector3.new(-84, 0, 0), arcade)
	-- 3F 북쪽 회랑 푸드코트 (모노레일 빔 z -158 피해서 테이블은 벽쪽)
	foodCourt(
		folder,
		Vector3.new(-40, F3, -180),
		Vector3.new(0, 0, 1),
		{ "Churros", "CottonCandy", "BubbleTea", "Balloon" },
		true
	)
	cafeTables(folder, Vector3.new(30, F3, -172), 5, 1, 11)
	-- 4F 남쪽 회랑 하늘 무대, 1F 동쪽 가든 스테이지
	moved(folder, "SkyStageZone", Vector3.new(0, 0, 84), skyStage)
	moved(folder, "GardenStageZone", Vector3.new(57, 0, 40), gardenStage)
	return folder
end

return Venues
