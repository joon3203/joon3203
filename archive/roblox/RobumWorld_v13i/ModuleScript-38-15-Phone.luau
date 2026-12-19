--!strict
-- v13f: 호수 지도와 별도 터치 도구 모음을 추가한다.
--[[
	Phone — 화면 오른쪽 아래 핸드폰 (v10, 2026-12-05). [P] 열기/닫기, [M] 바로 지도.
	  v11: GTA처럼 화면 아래에 폰 윗부분만 살짝 보이다가(누르면 열림) 아래에서 위로 쓱 올라온다. 닫으면 다시 내려감.
	       지도: 층마다 실제 평면 — 바닥·회랑·뚫린 홀·벽 가게 줄·에스컬레이터·엘리베이터·놀이기구 구역 색칠, 이름표, 나침반.

	  홈      : 시계(공원 시각) · 내 위치 위젯 · 앱 3개
	  지도    : 층(B1~4F) 탭, 돔 평면 + 놀이기구·가게 아이콘 + 사람 점 (나 = 분홍 화살표, 친구 = 노란 별+이름, 그 외 = 회색 점)
	  친구    : 같은 서버 사람 목록 (로블록스 친구 먼저) + 지금 위치("2F · 해적선 근처") + [지도] [📞]
	  전화    : 거는 중 / 걸려옴(벨소리, 핸드폰이 저절로 열림) / 통화 중(타이머, 채팅이 상대에게만) — 서버 CallService
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")

local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Text = require(ReplicatedStorage.Core.Shared.Text)
local Config = require(ReplicatedStorage.Game.Config)
local DayClock = require(ReplicatedStorage.Game.DayClock)
local Landmarks = require(ReplicatedStorage.Game.Landmarks)
local Net = require(ReplicatedStorage.Game.Net)
local Store = require(script.Parent.Store)
local PhotoAlbum = require(script.Parent.PhotoAlbum)
local Ui = require(script.Parent.Ui)

local Phone = {}

local me = Players.LocalPlayer
local DOME = Config.Game.Map.Dome
local W, Hh = 290, 560
local MAP_W = 266
local SCALE = MAP_W / (DOME.HalfX * 2)
local MAP_H = math.floor(DOME.HalfZ * 2 * SCALE)
local DARK = Color3.fromRGB(28, 24, 40)
local PINK = Color3.fromRGB(255, 110, 170)

local gui: ScreenGui = nil :: any
local body: Frame = nil :: any
local screens: { [string]: Frame } = {}
local current = "Home"
local mapFloor = 1 -- v13: 1F = 정문 층(맨 위)
local highlight: number? = nil -- 지도에서 강조할 userId

local friendCache: { [number]: boolean } = {}
local function isFriend(p: Player): boolean
	local v = friendCache[p.UserId]
	if v == nil then
		friendCache[p.UserId] = false
		task.spawn(function()
			local ok, r = pcall(function()
				return me:IsFriendsWith(p.UserId)
			end)
			friendCache[p.UserId] = ok and r == true
		end)
		return false
	end
	return v
end

local function name(l: Landmarks.Landmark): string
	return if Ui.IsKorean() then l.Ko else l.En
end

local function outside(pos: Vector3): boolean
	return math.abs(pos.X) > DOME.HalfX or math.abs(pos.Z) > DOME.HalfZ
end

-- "2F · 해적선 근처"
local function whereText(pos: Vector3): string
	if outside(pos) then
		return Text.Format("Phone_Outside")
	end
	local f = Landmarks.FloorName(Landmarks.FloorOf(pos.Y))
	local near = Landmarks.Nearest(pos)
	if near then
		return Text.Format("Phone_Near", { floor = f, place = name(near) })
	end
	return f
end

local function rootPos(p: Player): Vector3?
	local c = p.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r.Position else nil
end

local function show(screen: string)
	current = screen
	for k, f in screens do
		f.Visible = k == screen
	end
end

local TweenService = game:GetService("TweenService")
local isOpen = false
local phoneScale: UIScale = nil :: any
-- v13 모바일: 폰은 화면이 좁아 위로 보이는 부분이 창·탑승 바를 가렸음 → 터치 기기는 완전히 숨기고 📱 버튼으로만 엶
local PEEK = if Ui.IsTouch() then 0 else 54 -- 닫혀 있을 때 화면 아래로 보이는 폰 윗부분 높이
-- v13 모바일: 오른쪽 아래는 로블록스 점프 버튼 자리 → 터치 기기에서는 폰을 그만큼 왼쪽으로
local RIGHT_GAP = if Ui.IsTouch() then -124 else -96

local function placePhone(animate: boolean)
	if Ui.IsTouch() then
		gui.Enabled = isOpen
		return
	end
	local h = Hh * (if phoneScale then phoneScale.Scale else 1)
	local target = if isOpen then UDim2.new(1, RIGHT_GAP, 1, -20) else UDim2.new(1, RIGHT_GAP, 1, h - PEEK)
	if animate then
		TweenService:Create(
			body,
			TweenInfo.new(if isOpen then 0.32 else 0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Position = target }
		):Play()
	else
		body.Position = target
	end
end

local function open(screen: string?)
	show(screen or current)
	if not isOpen then
		isOpen = true
		placePhone(true)
	end
end

local function close()
	if isOpen then
		isOpen = false
		placePhone(true)
	end
end

------------------------------------------------------------------------
-- 공통 화면 틀
------------------------------------------------------------------------

local function newScreen(key: string, title: string?): Frame
	local f = Ui.Frame(body, UDim2.new(1, -20, 1, -86), UDim2.fromOffset(10, 46), Ui.Colors.White, 1)
	f.Visible = false
	screens[key] = f
	if title then
		Ui.Text(f, title, UDim2.new(1, 0, 0, 30), UDim2.new(), {
			Font = Ui.FontTitle,
			Color = Color3.new(1, 1, 1),
			Align = Enum.TextXAlignment.Left,
		})
	end
	return f
end

------------------------------------------------------------------------
-- 홈
------------------------------------------------------------------------

local clockLabel: TextLabel = nil :: any
local statusClock: TextLabel = nil :: any
local whereLabel: TextLabel = nil :: any

local selectMap: (() -> ())? = nil
local function buildHome()
	local f = newScreen("Home")
	clockLabel = Ui.Text(f, "12:00", UDim2.new(1, 0, 0, 70), UDim2.fromOffset(0, 20), {
		Font = Ui.FontTitle,
		Color = Color3.new(1, 1, 1),
	})
	Ui.Text(f, Text.Format("Phone_Park"), UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 90), {
		Color = Color3.fromRGB(255, 230, 245),
	})
	local widget = Ui.Frame(f, UDim2.new(1, 0, 0, 64), UDim2.fromOffset(0, 126), Color3.new(1, 1, 1), 0.82)
	Ui.Corner(widget, 0, 16)
	Ui.Text(widget, "📍 " .. Text.Format("Phone_MyPlace"), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 6), {
		Font = Ui.FontBold,
		Color = Color3.new(1, 1, 1),
		Align = Enum.TextXAlignment.Left,
	})
	whereLabel = Ui.Text(widget, "", UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 30), {
		Color = Color3.new(1, 1, 1),
		Align = Enum.TextXAlignment.Left,
	})
	type App = { icon: string, key: string, screen: string, color: Color3 }
	local apps: { App } = {
		{ icon = "🗺️", key = "Phone_AppMap", screen = "Map", color = Color3.fromRGB(90, 190, 140) },
		{ icon = "👥", key = "Phone_AppFriends", screen = "Friends", color = Color3.fromRGB(110, 150, 255) },
		{ icon = "📞", key = "Phone_AppCall", screen = "Call", color = Color3.fromRGB(80, 200, 110) },
		{ icon = "📷", key = "Phone_AppAlbum", screen = "Album", color = Color3.fromRGB(255, 150, 90) },
	}
	for i, a in apps do
		local x = ((i - 1) % 3) * 90 + 6
		local rowY = math.floor((i - 1) / 3) * 100
		local icon = Instance.new("TextButton")
		icon.Size = UDim2.fromOffset(66, 66)
		icon.Position = UDim2.fromOffset(x, 220 + rowY)
		icon.BackgroundColor3 = a.color
		icon.Text = a.icon
		icon.TextScaled = true
		icon.AutoButtonColor = true
		icon.Parent = f
		Ui.Corner(icon, 0, 18)
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 12)
		pad.PaddingBottom = UDim.new(0, 12)
		pad.Parent = icon
		Ui.Text(f, Text.Format(a.key), UDim2.fromOffset(86, 20), UDim2.fromOffset(x - 10, 290 + rowY), {
			Color = Color3.new(1, 1, 1),
		})
		icon.Activated:Connect(function()
			if a.screen == "Album" then
				Phone.Toggle()
				PhotoAlbum.Open()
			else
				show(a.screen)
				if a.screen=="Map" and selectMap then selectMap() end
			end
		end)
	end
	if not Ui.IsTouch() then -- 키보드 단축키 안내는 PC에서만
		Ui.Text(f, Text.Format("Phone_Keys"), UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 1, -24), {
			Color = Color3.fromRGB(255, 225, 240),
		})
	end
end

------------------------------------------------------------------------
-- 지도
------------------------------------------------------------------------

local mapCanvas: Frame = nil :: any
local staticLayer: Frame = nil :: any
local dotLayer: Frame = nil :: any
local floorButtons: { [number]: TextButton } = {}
local dots: { [Player]: Frame } = {}

local function outsidePoint(x: number, z: number): UDim2
	return UDim2.fromOffset(MAP_W/2+math.clamp(x,-465,465)*0.26,11+(math.clamp(z,-720,-112)+720)*0.26)
end

local function toMap(x: number, z: number): UDim2
	return UDim2.fromOffset((x + DOME.HalfX) * SCALE, (z + DOME.HalfZ) * SCALE)
end

local function rect(parent: Instance, x1: number, z1: number, x2: number, z2: number, color: Color3, t: number)
	local f = Ui.Frame(parent, UDim2.fromOffset((x2 - x1) * SCALE, (z2 - z1) * SCALE), toMap(x1, z1), color, t)
	f.BorderSizePixel = 0
	return f
end

local function badge(parent: Instance, text: string, pos: UDim2, size: number, bg: Color3)
	local c = Ui.Frame(parent, UDim2.fromOffset(size, size), pos, bg, 0)
	c.AnchorPoint = Vector2.new(0.5, 0.5)
	c.ZIndex = 3
	Ui.Corner(c, 0.5, 0)
	Ui.Stroke(c, Color3.new(1, 1, 1), 1.5)
	local t = Ui.Text(c, text, UDim2.fromScale(1, 1), UDim2.new(), {})
	t.ZIndex = 4
	return c
end

local function pill(parent: Instance, text: string, pos: UDim2)
	local width = math.max(34, utf8.len(text) :: number * 7 + 10)
	local p = Ui.Frame(parent, UDim2.fromOffset(width, 13), pos, Color3.fromRGB(40, 32, 58), 0.15)
	p.AnchorPoint = Vector2.new(0.5, -0.75)
	p.ZIndex = 3
	Ui.Corner(p, 0.5, 0)
	local t = Ui.Text(p, text, UDim2.fromScale(1, 1), UDim2.new(), {
		Color = Color3.new(1, 1, 1),
		Font = Ui.FontBold,
	})
	t.ZIndex = 4
end

-- 맵에서 에스컬레이터 램프 위치 모으기 (층 → 사각형 목록)
local escCache: { { x1: number, z1: number, x2: number, z2: number, lo: number, hi: number } }? = nil
local function escalators()
	if escCache then
		return escCache
	end
	local list = {}
	local map = workspace:FindFirstChild("ParkMap")
	if map then
		for _, d in map:GetDescendants() do
			if d:IsA("WedgePart") and d.Name == "Escalator" then
				local cf, sz = d.CFrame, d.Size
				local hx = math.abs(cf.RightVector.X) * sz.X / 2 + math.abs(cf.LookVector.X) * sz.Z / 2
				local hz = math.abs(cf.RightVector.Z) * sz.X / 2 + math.abs(cf.LookVector.Z) * sz.Z / 2
				table.insert(list, {
					x1 = d.Position.X - hx,
					x2 = d.Position.X + hx,
					z1 = d.Position.Z - hz,
					z2 = d.Position.Z + hz,
					lo = Landmarks.FloorOf(d.Position.Y - sz.Y / 2 + 1),
					hi = Landmarks.FloorOf(d.Position.Y + sz.Y / 2 - 1),
				})
			end
		end
	end
	if #list > 0 then
		escCache = list
	end
	return list
end

local function drawFloor()
	for _, c in staticLayer:GetChildren() do
		c:Destroy()
	end
	for f, b in floorButtons do
		b.BackgroundColor3 = if f == mapFloor then PINK else Color3.fromRGB(70, 60, 90)
	end
	-- v13f: 호수와 북문은 실내와 다른 축척을 쓴다.
	if mapFloor == -1 then
		local sea = Color3.fromRGB(31,78,112)
		local ice = Color3.fromRGB(146,218,219)
		local function block(x: number,z: number,w: number,h: number,c: Color3)
			local tile = Ui.Frame(staticLayer,UDim2.fromOffset(w*0.26,h*0.26),outsidePoint(x,z),c)
			tile.AnchorPoint = Vector2.new(0.5,0.5)
			Ui.Corner(tile,0,5)
			return tile
		end
		Ui.Frame(staticLayer,UDim2.fromScale(1,1),UDim2.new(),Color3.fromRGB(217,233,228))
		block(0,-465,900,500,sea)
		local land = block(0,-482,306,306,ice)
		local edge = land:FindFirstChildOfClass("UICorner")
		if edge then edge.CornerRadius=UDim.new(1,0) end
		block(0,-280,27,128,Color3.fromRGB(244,199,122))
		block(-152,-260,55,96,Color3.fromRGB(244,199,122))
		block(0,-160,560,76,Color3.fromRGB(135,155,179))
		pill(staticLayer,Text.Format("Map_Dome"),outsidePoint(0,-168))
		local coords = {
			{key="Wheel_Name",x=-152,z=-292,dx=-39,dy=-12},
			{key="ExpressDrop",x=-86,z=-534,dx=-46,dy=-22},
			{key="Map_Castle",x=0,z=-530,dx=28,dy=-2},
			{key="Map_Bridge",x=0,z=-281,dx=38,dy=-15},
		}
		for _,item in coords do
			local p = outsidePoint(item.x,item.z)
			badge(staticLayer,"✦",p,13,Color3.fromRGB(255,197,104))
			pill(staticLayer,Text.Format(item.key),p+UDim2.fromOffset(item.dx,item.dy))
		end
		return
	end

	local hx, hz = DOME.HalfX, DOME.HalfZ
	-- 바닥 + 은은한 격자
	local floorColor = if mapFloor == 0 then Color3.fromRGB(226, 236, 246) else Color3.fromRGB(248, 241, 231)
	local base = rect(staticLayer, -hx, -hz, hx, hz, floorColor, 0)
	Ui.Stroke(base, Color3.fromRGB(200, 170, 120), 2)
	for gx = -hx + 40, hx - 1, 40 do
		rect(staticLayer, gx, -hz, gx + 1.2, hz, Color3.fromRGB(0, 0, 0), 0.94)
	end
	for gz = -hz + 40, hz - 1, 40 do
		rect(staticLayer, -hx, gz, hx, gz + 1.2, Color3.fromRGB(0, 0, 0), 0.94)
	end
	-- 벽 따라 가게 줄 (분홍 띠 + 칸막이)
	if mapFloor >= 1 then
		local d = 12
		local shop = Color3.fromRGB(255, 205, 222)
		rect(staticLayer, -hx, -hz, hx, -hz + d, shop, 0.1)
		rect(staticLayer, -hx, hz - d, hx, hz, shop, 0.1)
		rect(staticLayer, -hx, -hz, -hx + d, hz, shop, 0.1)
		rect(staticLayer, hx - d, -hz, hx, hz, shop, 0.1)
		for x = -hx + 24, hx - 1, 24 do
			rect(staticLayer, x, -hz, x + 1, -hz + d, Color3.new(1, 1, 1), 0.2)
			rect(staticLayer, x, hz - d, x + 1, hz, Color3.new(1, 1, 1), 0.2)
		end
	end
	if mapFloor >= 1 then
		-- v13: 모든 층 가운데에 링크까지 뚫린 구멍
		local pit = rect(
			staticLayer,
			-DOME.PitHalfX,
			-DOME.PitHalfZ,
			DOME.PitHalfX,
			DOME.PitHalfZ,
			Color3.fromRGB(150, 200, 240),
			0.15
		)
		Ui.Stroke(pit, Color3.fromRGB(255, 255, 255), 1.5)
	else
		local rink = Config.Game.Map.Rink
		local ice =
			rect(staticLayer, -rink.HalfX, -rink.HalfZ, rink.HalfX, rink.HalfZ, Color3.fromRGB(196, 232, 255), 0)
		Ui.Stroke(ice, Color3.fromRGB(110, 170, 230), 2)
		Ui.Corner(ice, 0, 8)
	end
	-- 에스컬레이터 (이 층에서 타거나 내리는 것)
	for _, e in escalators() do
		if e.lo == mapFloor or e.hi == mapFloor then
			local r = rect(staticLayer, e.x1, e.z1, e.x2, e.z2, Color3.fromRGB(120, 126, 140), 0.05)
			r.ZIndex = 2
			local t = Ui.Text(r, if e.lo == mapFloor then "▲" else "▼", UDim2.fromScale(1, 1), UDim2.new(), {
				Color = Color3.new(1, 1, 1),
				Font = Ui.FontBold,
			})
			t.ZIndex = 2
		end
	end
	-- 엘리베이터
	for _, e in Config.Game.Map.Elevators.List do
		badge(staticLayer, "🛗", toMap(e.X, e.Z), 16, Color3.fromRGB(230, 190, 90))
	end
	for _, l in Landmarks.List do
		if not outside(l.Pos) and Landmarks.FloorOf(l.Pos.Y) == mapFloor then
			badge(
				staticLayer,
				l.Icon,
				toMap(l.Pos.X, l.Pos.Z),
				if l.Big then 20 else 15,
				if l.Big then PINK else Color3.fromRGB(255, 255, 255)
			)
			if l.Big then
				pill(staticLayer, name(l), toMap(l.Pos.X, l.Pos.Z))
			end
		end
	end
	-- 간식 가게 (맵의 프롬프트 위치)
	for _, d in workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") and d:GetAttribute("Park_Prompt") == "Snack" then
			local p = d.Parent
			if p and p:IsA("BasePart") and Landmarks.FloorOf(p.Position.Y) == mapFloor then
				badge(staticLayer, "🍦", toMap(p.Position.X, p.Position.Z), 12, Color3.fromRGB(255, 240, 200))
			end
		end
	end
	-- 정문 표시 (1층)
	if mapFloor == 1 then
		pill(staticLayer, Text.Format("Phone_MapGate"), toMap(0, hz - 14))
	end
end

local function setFloor(f: number)
	mapFloor = f
	drawFloor()
end

local function buildMap()
	selectMap = function()
		local pos = rootPos(me)
		if pos then setFloor(if pos.Z < -200 then -1 elseif outside(pos) then 1 else Landmarks.FloorOf(pos.Y)) end
	end
	local f = newScreen("Map", Text.Format("Phone_AppMap"))
	local tabs = table.clone(Config.Game.Map.Dome.FloorOrder)
	table.insert(tabs,-1) -- v13: 위층부터 1F, B1, B2, B3, B4
	for i, fl in tabs do
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(42, 32)
		b.Position = UDim2.fromOffset((i - 1) * 45, 35)
		b.Text = if fl==-1 then Text.Format("Map_Lake") else Landmarks.FloorName(fl)
		b.Font = Ui.FontBold
		b.TextScaled = true
		b.TextColor3 = Color3.new(1, 1, 1)
		b.BackgroundColor3 = Color3.fromRGB(70, 60, 90)
		b.Parent = f
		Ui.Corner(b, 0.5, 0)
		floorButtons[fl] = b
		b.Activated:Connect(function()
			setFloor(fl)
		end)
	end
	mapCanvas = Ui.Frame(f, UDim2.fromOffset(MAP_W, MAP_H), UDim2.fromOffset(2, 72), Color3.fromRGB(40, 34, 56), 0)
	mapCanvas.ClipsDescendants = true
	Ui.Corner(mapCanvas, 0, 10)
	staticLayer = Ui.Frame(mapCanvas, UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 1)
	dotLayer = Ui.Frame(mapCanvas, UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 1)
	dotLayer.ZIndex = 5
	Ui.Text(
		f,
		"▲ " .. Text.Format("Phone_MapNorth") .. "      " .. Text.Format("Phone_MapGate") .. " ▼",
		UDim2.new(1, 0, 0, 16),
		UDim2.fromOffset(0, 76 + MAP_H),
		{
			Color = Color3.fromRGB(255, 225, 240),
		}
	)
	local legend = Text.Format("Phone_MapLegend")
	Ui.Text(f, legend, UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 96 + MAP_H), {
		Color = Color3.new(1, 1, 1),
	})
end

local function updateDots()
	local seen: { [Player]: boolean } = {}
	for _, p in Players:GetPlayers() do
		local pos = rootPos(p)
		if not pos then
			continue
		end
		seen[p] = true
		local dot = dots[p]
		if not dot then
			local d = Ui.Frame(dotLayer, UDim2.fromOffset(8, 8), UDim2.new(), Color3.fromRGB(180, 180, 190), 0)
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.ZIndex = 6
			Ui.Corner(d, 0.5, 0)
			local label = Ui.Text(d, "", UDim2.fromOffset(80, 12), UDim2.fromOffset(-36, -14), {
				Font = Ui.FontBold,
				Color = DARK,
				Stroke = Color3.new(1, 1, 1),
			})
			label.Name = "Name"
			label.ZIndex = 7
			dots[p] = d
			dot = d
		end
		local d = dot :: Frame
		local x = math.clamp(pos.X, -DOME.HalfX, DOME.HalfX)
		local z = math.clamp(pos.Z, -DOME.HalfZ, DOME.HalfZ)
		d.Position = if mapFloor==-1 then outsidePoint(pos.X,pos.Z) else toMap(x,z)
		local sameFloor = pos.Z < -200 and mapFloor==-1 or (outside(pos) and pos.Z>=-200 and mapFloor==1) or (not outside(pos) and Landmarks.FloorOf(pos.Y) == mapFloor)
		local label = d:FindFirstChild("Name") :: TextLabel
		if p == me then
			d.Size = UDim2.fromOffset(14, 14)
			local c = me.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				local look = r.CFrame.LookVector
				d.Rotation = math.deg(math.atan2(look.X, -look.Z))
			end
			if not d:FindFirstChild("Arrow") then
				local arrow = Ui.Text(d, "▲", UDim2.fromScale(1, 1), UDim2.fromOffset(0, -1), {
					Color = Color3.new(1, 1, 1),
					Font = Ui.FontBold,
				})
				arrow.Name = "Arrow"
				arrow.ZIndex = 8
				Ui.Stroke(d, Color3.new(1, 1, 1), 2)
			end
			d.BackgroundColor3 = PINK
			label.Text = Text.Format("Phone_Me")
			d.Visible = true
			d.BackgroundTransparency = if sameFloor then 0 else 0.6
		else
			local friend = isFriend(p)
			local hl = highlight == p.UserId
			d.Size = UDim2.fromOffset(if friend or hl then 10 else 7, if friend or hl then 10 else 7)
			d.BackgroundColor3 = if hl
				then Color3.fromRGB(255, 80, 80)
				elseif friend then Color3.fromRGB(255, 210, 60)
				else Color3.fromRGB(170, 170, 185)
			d.Visible = sameFloor or friend or hl
			d.BackgroundTransparency = if sameFloor then 0 else 0.55
			label.Text = if friend or hl
				then p.DisplayName .. (if sameFloor
					then ""
					else " (" .. Landmarks.FloorName(Landmarks.FloorOf(pos.Y)) .. ")")
				else ""
		end
	end
	for p, d in dots do
		if not seen[p] then
			d:Destroy()
			dots[p] = nil
		end
	end
end

------------------------------------------------------------------------
-- 친구
------------------------------------------------------------------------

local friendList: ScrollingFrame = nil :: any
local rows: { [Player]: Frame } = {}

local function buildFriends()
	local f = newScreen("Friends", Text.Format("Phone_AppFriends"))
	friendList = Instance.new("ScrollingFrame")
	friendList.Size = UDim2.new(1, 0, 1, -40)
	friendList.Position = UDim2.fromOffset(0, 38)
	friendList.BackgroundTransparency = 1
	friendList.BorderSizePixel = 0
	friendList.ScrollBarThickness = 4
	friendList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	friendList.CanvasSize = UDim2.new()
	friendList.Parent = f
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = friendList
end

local function updateFriends()
	local list = Players:GetPlayers()
	table.sort(list, function(a: Player, b: Player): boolean
		local fa, fb = isFriend(a), isFriend(b)
		if fa ~= fb then
			return fa
		end
		return a.DisplayName < b.DisplayName
	end)
	local seen: { [Player]: boolean } = {}
	for i, p in list do
		if p == me then
			continue
		end
		seen[p] = true
		local row = rows[p]
		if not row then
			local r = Ui.Frame(friendList, UDim2.new(1, -6, 0, 62), UDim2.new(), Color3.new(1, 1, 1), 0.85)
			Ui.Corner(r, 0, 12)
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.fromOffset(44, 44)
			img.Position = UDim2.fromOffset(8, 9)
			img.BackgroundColor3 = Color3.fromRGB(255, 220, 235)
			img.Parent = r
			Ui.Corner(img, 0.5, 0)
			task.spawn(function()
				local ok, url = pcall(function()
					return Players:GetUserThumbnailAsync(
						p.UserId,
						Enum.ThumbnailType.HeadShot,
						Enum.ThumbnailSize.Size48x48
					)
				end)
				if ok then
					img.Image = url
				end
			end)
			local nm = Ui.Text(r, "", UDim2.new(1, -150, 0, 20), UDim2.fromOffset(58, 8), {
				Font = Ui.FontBold,
				Color = Color3.new(1, 1, 1),
				Align = Enum.TextXAlignment.Left,
			})
			nm.Name = "PName"
			local wh = Ui.Text(r, "", UDim2.new(1, -150, 0, 18), UDim2.fromOffset(58, 32), {
				Color = Color3.fromRGB(255, 235, 245),
				Align = Enum.TextXAlignment.Left,
			})
			wh.Name = "Where"
			local mapBtn = Ui.Button(
				r,
				"📍",
				UDim2.fromOffset(38, 38),
				UDim2.new(1, -88, 0, 12),
				Ui.Colors.Sky,
				Ui.Colors.Lavender,
				function()
					highlight = p.UserId
					local pos = rootPos(p)
					show("Map")
					if pos then
						setFloor(if pos.Z < -200 then -1 elseif outside(pos) then 1 else Landmarks.FloorOf(pos.Y))
					end
				end
			)
			mapBtn.Name = "MapBtn"
			Ui.Button(
				r,
				"📞",
				UDim2.fromOffset(38, 38),
				UDim2.new(1, -44, 0, 12),
				Ui.Colors.Mint,
				Color3.fromRGB(80, 180, 150),
				function()
					Store.Send("CallStart", p.UserId)
				end
			)
			rows[p] = r
			row = r
		end
		local r = row :: Frame
		r.LayoutOrder = i
		local pos = rootPos(p);
		(r:FindFirstChild("PName") :: TextLabel).Text = (if isFriend(p) then "⭐ " else "") .. p.DisplayName;
		(r:FindFirstChild("Where") :: TextLabel).Text = if pos then whereText(pos) else "-"
	end
	for p, r in rows do
		if not seen[p] then
			r:Destroy()
			rows[p] = nil
		end
	end
	if #list <= 1 and not friendList:FindFirstChild("Empty") then
		local e = Ui.Text(friendList, Text.Format("Phone_NoOne"), UDim2.new(1, 0, 0, 60), UDim2.new(), {
			Color = Color3.new(1, 1, 1),
		})
		e.Name = "Empty"
	elseif #list > 1 then
		local e = friendList:FindFirstChild("Empty")
		if e then
			e:Destroy()
		end
	end
end

------------------------------------------------------------------------
-- 전화
------------------------------------------------------------------------

local callTitle: TextLabel = nil :: any
local callSub: TextLabel = nil :: any
local callImg: ImageLabel = nil :: any
local answerBtn: TextButton = nil :: any
local declineBtn: TextButton = nil :: any
local callState = "Idle"
local callWith = 0
local callStart = 0
local ring: Sound? = nil

local function stopRing()
	if ring then
		ring:Destroy()
		ring = nil
	end
end

local function startRing(id: number, volume: number)
	stopRing()
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume
	s.Looped = true
	s.Parent = SoundService
	s:Play()
	ring = s
end

local function setChatTarget(channelName: string?)
	local cfg = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	if not cfg then
		return
	end
	local channels = TextChatService:FindFirstChild("TextChannels")
	if channelName and channels then
		task.spawn(function()
			local ch = channels:WaitForChild(channelName, 5)
			if ch and ch:IsA("TextChannel") and callState == "Connected" then
				cfg.TargetTextChannel = ch
			end
		end)
	else
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general and general:IsA("TextChannel") then
			cfg.TargetTextChannel = general
		end
	end
end

local function withName(userId: number): string
	local p = Players:GetPlayerByUserId(userId)
	return if p then p.DisplayName else "?"
end

local function refreshCall()
	answerBtn.Visible = callState == "Incoming"
	declineBtn.Visible = callState ~= "Idle"
	Ui.SetButtonText(declineBtn, Text.Format(if callState == "Incoming" then "Phone_Decline" else "Phone_Hangup"))
	callImg.Visible = callState ~= "Idle"
	if callState == "Idle" then
		callTitle.Text = Text.Format("Phone_CallIdle")
		callSub.Text = Text.Format("Phone_CallHint")
	elseif callState == "Ringing" then
		callTitle.Text = withName(callWith)
		callSub.Text = Text.Format("Phone_Calling")
	elseif callState == "Incoming" then
		callTitle.Text = withName(callWith)
		callSub.Text = Text.Format("Phone_Incoming")
	end
	if callWith ~= 0 then
		task.spawn(function()
			local ok, url = pcall(function()
				return Players:GetUserThumbnailAsync(
					callWith,
					Enum.ThumbnailType.HeadShot,
					Enum.ThumbnailSize.Size150x150
				)
			end)
			if ok then
				callImg.Image = url
			end
		end)
	end
end

local function buildCall()
	local f = newScreen("Call", Text.Format("Phone_AppCall"))
	callImg = Instance.new("ImageLabel")
	callImg.Size = UDim2.fromOffset(110, 110)
	callImg.Position = UDim2.new(0.5, -55, 0, 60)
	callImg.BackgroundColor3 = Color3.fromRGB(255, 220, 235)
	callImg.Parent = f
	Ui.Corner(callImg, 0.5, 0)
	callTitle = Ui.Text(f, "", UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 184), {
		Font = Ui.FontTitle,
		Color = Color3.new(1, 1, 1),
	})
	callSub = Ui.Text(f, "", UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 222), {
		Color = Color3.fromRGB(255, 230, 245),
	})
	answerBtn = Ui.Button(
		f,
		Text.Format("Phone_Answer"),
		UDim2.fromOffset(110, 52),
		UDim2.new(0, 4, 1, -70),
		Color3.fromRGB(70, 200, 100),
		Color3.fromRGB(40, 160, 80),
		function()
			Store.Send("CallAnswer", true)
		end
	)
	declineBtn = Ui.Button(
		f,
		Text.Format("Phone_Hangup"),
		UDim2.fromOffset(110, 52),
		UDim2.new(1, -114, 1, -70),
		Color3.fromRGB(240, 80, 90),
		Color3.fromRGB(200, 50, 60),
		function()
			if callState == "Incoming" then
				Store.Send("CallAnswer", false)
			else
				Store.Send("CallEnd")
			end
		end
	)
	refreshCall()
end

local function onCall(msg: any)
	if type(msg) ~= "table" then
		return
	end
	local kind = msg.Type
	local with = if type(msg.With) == "number" then msg.With else 0
	if kind == "Ringing" then
		callState, callWith = "Ringing", with
		startRing(Config.Game.Sfx.PhoneRingOld, 0.25)
		open("Call")
	elseif kind == "Incoming" then
		callState, callWith = "Incoming", with
		startRing(Config.Game.Sfx.PhoneRing, 0.7)
		open("Call")
	elseif kind == "Connected" then
		stopRing()
		callState, callWith, callStart = "Connected", with, os.clock()
		setChatTarget(if type(msg.Channel) == "string" then msg.Channel else nil)
		Ui.Toast(Text.Format("Phone_Connected", { name = withName(with) }), Ui.Colors.Mint)
	else
		stopRing()
		if callState == "Connected" then
			setChatTarget(nil)
		end
		local keys: { [string]: string } = {
			Busy = "Phone_Busy",
			Missed = "Phone_Missed",
			Declined = "Phone_Declined",
			Ended = "Phone_Ended",
		}
		if keys[kind] then
			Ui.Toast(Text.Format(keys[kind], { name = withName(with) }), Ui.Colors.Sky)
		end
		callState, callWith = "Idle", 0
	end
	refreshCall()
end

------------------------------------------------------------------------

function Phone.IsOpen(): boolean
	return isOpen
end

function Phone.Toggle()
	if isOpen then
		close()
	else
		open("Home")
	end
end

function Phone.Start()
	gui = Ui.ScreenGui("ParkPhone", 30, true) -- 폰은 아래 fit()으로만 크기 맞춤 (예전엔 AutoScale까지 겹쳐 폰에서 1/3 크기)
	if Ui.IsTouch() then gui.Enabled = false end
	body = Ui.Frame(gui, UDim2.fromOffset(W, Hh), UDim2.new(1, RIGHT_GAP, 1, -20), DARK, 0)
	body.AnchorPoint = Vector2.new(1, 1) -- 오른쪽 아래 기준 (작은 화면에서 줄어도 바닥에 붙음)
	Ui.Corner(body, 0, 34)
	Ui.Stroke(body, Color3.fromRGB(255, 180, 210), 3)
	local scale = Instance.new("UIScale")
	scale.Parent = body
	phoneScale = scale
	-- v13f: 터치는 실제 UI 가용 폭과 높이 양쪽으로 맞춘다. 닫기·앱 전환은 폰 축소와 별개다.
	local dock: Frame? = nil
	if Ui.IsTouch() then
		local shade = Instance.new("TextButton")
		shade.Name = "PhoneShade"
		shade.Size = UDim2.fromScale(1,1)
		shade.BackgroundColor3 = Color3.fromRGB(12,24,45)
		shade.BackgroundTransparency = 0.29
		shade.BorderSizePixel = 0
		shade.Text = ""
		shade.Parent = gui
		shade.Activated:Connect(close)
		body.ZIndex = 2
		local rail = Ui.Frame(gui,UDim2.fromOffset(50,216),UDim2.fromScale(0.5,0.5),DARK,1)
		rail.AnchorPoint = Vector2.new(0.5,0.5)
		rail.Name = "AppDock"
		rail.ZIndex = 3
		dock = rail
		local grid = Instance.new("UIGridLayout")
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.CellSize = UDim2.fromOffset(44,44)
		grid.CellPadding = UDim2.fromOffset(6,6)
		grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		grid.VerticalAlignment = Enum.VerticalAlignment.Center
		grid.Parent = rail
		for i,key in { "Home","Map","Friends","Call","Close" } do
			local symbols = { "⌂","🗺️","👥","📞","×" }
			local button = Ui.Button(rail,symbols[i],UDim2.fromOffset(44,44),UDim2.new(),DARK,Color3.fromRGB(49,81,116),function()
				if key=="Close" then close() else show(key) end
				if key=="Map" and selectMap then selectMap() end
			end)
			button.LayoutOrder = i
			button.Name = key
		end
	end
	local function fit()
		local v = gui.AbsoluteSize
		if v.X<=0 or v.Y<=0 then return end
		if dock then
			local s,x,y,dx,dy,wide = Ui.PhoneLayout(v.X,v.Y)
			scale.Scale = s
			body.AnchorPoint = Vector2.new(0.5,0.5)
			body.Position = UDim2.fromOffset(x,y)
			dock.Size = if wide then UDim2.fromOffset(46,246) else UDim2.fromOffset(246,46)
			dock.Position = UDim2.fromOffset(dx,dy)
		else
			scale.Scale = math.clamp(math.min((v.Y-24)/Hh,(v.X-110)/W),0.25,1)
			placePhone(false)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local screen = Ui.Frame(body, UDim2.new(1, -16, 1, -16), UDim2.fromOffset(8, 8), Color3.new(1, 1, 1), 0)
	Ui.Corner(screen, 0, 28)
	Ui.Gradient(screen, Color3.fromRGB(255, 150, 200), Color3.fromRGB(140, 110, 230), 90)
	statusClock = Ui.Text(body, "", UDim2.fromOffset(80, 18), UDim2.fromOffset(26, 18), {
		Font = Ui.FontBold,
		Color = Color3.new(1, 1, 1),
		Align = Enum.TextXAlignment.Left,
	})
	-- v13: "▮" 글자는 폰트에 없어 네모(□)로 나왔음 → 신호 막대는 작은 판 3개로 그림
	Ui.Text(body, "로범 5G", UDim2.fromOffset(80, 18), UDim2.new(1, -128, 0, 18), {
		Font = Ui.FontBold,
		Color = Color3.new(1, 1, 1),
		Align = Enum.TextXAlignment.Right,
	})
	for i = 1, 3 do
		local barH = 4 + i * 3
		local bar =
			Ui.Frame(body, UDim2.fromOffset(4, barH), UDim2.new(1, -44 + i * 6, 0, 32 - barH), Color3.new(1, 1, 1), 0)
		Ui.Corner(bar, 0, 1)
	end
	buildHome()
	buildMap()
	buildFriends()
	buildCall()
	-- 아래: 홈 버튼 · 닫기
	local home = Instance.new("TextButton")
	home.Size = UDim2.fromOffset(110, 8)
	home.Position = UDim2.new(0.5, -55, 1, -24)
	home.BackgroundColor3 = Color3.new(1, 1, 1)
	home.Text = ""
	home.Parent = body
	Ui.Corner(home, 0.5, 0)
	local homeHit = Instance.new("TextButton")
	homeHit.Size = UDim2.fromOffset(150, 30)
	homeHit.Position = UDim2.new(0.5, -75, 1, -36)
	homeHit.BackgroundTransparency = 1
	homeHit.Text = ""
	homeHit.Parent = body
	homeHit.Activated:Connect(function()
		show("Home")
	end)
	local x = Ui.Button(
		body,
		"✕",
		UDim2.fromOffset(30, 30),
		UDim2.new(1, -46, 0, 40),
		Color3.fromRGB(70, 60, 90),
		DARK,
		close
	)
	x.ZIndex = 10
	-- 닫혀 있을 때 보이는 윗부분을 누르면 올라옴
	local peek = Instance.new("TextButton")
	peek.Name = "PeekTap"
	peek.Size = UDim2.new(1, 0, 0, PEEK)
	peek.BackgroundTransparency = 1
	peek.Text = ""
	peek.ZIndex = 20
	peek.Parent = body
	peek.Activated:Connect(function()
		if not isOpen then
			open("Home")
		end
	end)
	if not Ui.IsTouch() then
		RunService.Heartbeat:Connect(function()
			peek.Visible = not isOpen
		end)
	else
		peek.Visible = false
	end
	show("Home")
	-- v13g: 대기열에 들어가거나 탑승할 때 휴대폰이 벨트와 하차 버튼을 덮지 않게 한다.
	if Ui.IsTouch() then
		local function clearRideOverlay()
			if me:GetAttribute("Park_Ride") or me:GetAttribute("Park_QueueRide") then close() end
		end
		me:GetAttributeChangedSignal("Park_Ride"):Connect(clearRideOverlay)
		me:GetAttributeChangedSignal("Park_QueueRide"):Connect(clearRideOverlay)
	end
	placePhone(false)
	setFloor(1)

	Remotes.Event(Net.Call).OnClientEvent:Connect(onCall)
	ContextActionService:BindAction("ParkPhone", function(_, state)
		if state == Enum.UserInputState.Begin then
			Phone.Toggle()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.P)
	ContextActionService:BindAction("ParkMap", function(_, state)
		if state == Enum.UserInputState.Begin then
			if isOpen and current == "Map" then
				close()
			else
				local pos = rootPos(me)
				open("Map")
				if pos then
					setFloor(if pos.Z < -200 then -1 elseif outside(pos) then 1 else Landmarks.FloorOf(pos.Y))
				end
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.M)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.2 or not isOpen then
			return
		end
		acc = 0
		local clock = DayClock.Now()
		local hh = math.floor(clock)
		local mm = math.floor((clock - hh) * 60)
		local t = string.format("%d:%02d", hh, mm)
		statusClock.Text = t
		clockLabel.Text = t
		local pos = rootPos(me)
		whereLabel.Text = if pos then whereText(pos) else "-"
		if current == "Map" then
			updateDots()
		elseif current == "Friends" then
			updateFriends()
		elseif current == "Call" and callState == "Connected" then
			local s = math.floor(os.clock() - callStart)
			callTitle.Text = withName(callWith)
			callSub.Text = Text.Format("Phone_InCall", { time = string.format("%d:%02d", s // 60, s % 60) })
			declineBtn.Visible = true
			answerBtn.Visible = false
			callImg.Visible = true
		end
	end)
end

return Phone
