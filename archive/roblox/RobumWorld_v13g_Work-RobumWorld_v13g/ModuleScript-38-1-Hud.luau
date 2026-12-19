--!strict
-- v13f: 현재 접속의 완주 도장과 대기 시간, 방향을 표시하고 터치 메뉴를 접는다.
--[[
	Hud — 화면 고정 UI.
	  위 가운데: 로범월드 로고 + 시간 칩 (☀ 낮 / 🌇 노을 / 🌙 밤 + 시계)
	  오른쪽: 세로 버튼 (👗 옷장, 💬 상태, ⚙ 설정)
	  상태 메시지 창, 설정 창, 서버 알림(Net.Notify) 토스트
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Text = require(ReplicatedStorage.Core.Shared.Text)
local Config = require(ReplicatedStorage.Game.Config)
local DayClock = require(ReplicatedStorage.Game.DayClock)
local Net = require(ReplicatedStorage.Game.Net)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)
local Phone = require(script.Parent.Phone)
local ReportUi = require(script.Parent.ReportUi)
local ShopUi = require(script.Parent.ShopUi)
local Social = require(script.Parent.Social)
local Wardrobe = require(script.Parent.Wardrobe)

local Hud = {}

local statusGui: ScreenGui = nil :: any
local settingsGui: ScreenGui = nil :: any

local function closeAll()
	statusGui.Enabled = false
	settingsGui.Enabled = false
	Wardrobe.Close()
	ReportUi.Close()
end

------------------------------------------------------------------------
-- 왼쪽 위: 로고 + 시간
------------------------------------------------------------------------

-- v13f: 탑승 기록은 서버가 완주 시 남긴 현재 접속의 도장만 읽는다.
local function buildTopLeft(gui: ScreenGui)
	local rides = require(ReplicatedStorage.Game.RideDefs)
	local places = require(ReplicatedStorage.Game.Landmarks)
	local player = game:GetService("Players").LocalPlayer
	local ink = Color3.fromRGB(18,34,58)
	local sea = Color3.fromRGB(31,72,88)
	local mint = Color3.fromRGB(127,242,215)
	local gold = Color3.fromRGB(255,213,142)
	local light = Color3.fromRGB(247,247,236)
	local function action(parent: Instance, size: UDim2, pos: UDim2, color: Color3): TextButton
		local button = Instance.new("TextButton")
		button.Size = size
		button.Position = pos
		button.Text = ""
		button.BackgroundColor3 = color
		button.BorderSizePixel = 0
		button.Parent = parent
		Ui.Corner(button,0,14)
		return button
	end
	local function caption(parent: Instance, text: string, w: number, h: number, x: number, y: number, color: Color3): TextLabel
		return Ui.Text(parent,text,UDim2.new(1,w,0,h),UDim2.fromOffset(x,y),{Color=color,Font=Ui.FontBold,Align=Enum.TextXAlignment.Left})
	end
	local ticket = action(gui,UDim2.fromOffset(176,46),UDim2.new(0.5,-88,0,6),ink)
	if Ui.IsTouch() then
		local function fitTicket()
			local w = math.clamp(gui.AbsoluteSize.X-132,120,176)
			ticket.Size = UDim2.fromOffset(w,46)
			ticket.Position = UDim2.new(0.5,-w/2,0,6)
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTicket)
		fitTicket()
	end
	ticket.Name = "ParkPass"
	Ui.Stroke(ticket,gold,1.4)
	local title = caption(ticket,"",-46,17,12,5,light)
	local subtitle = caption(ticket,"",-39,14,12,26,mint)
	local compass = Ui.Text(ticket,"✦",UDim2.fromOffset(28,28),UDim2.new(1,-33,0,9),{Color=gold,Font=Ui.FontBold})
	local popup = Ui.ScreenGui("ParkPassport",32,true)
	popup.Enabled = false
	local veil = action(popup,UDim2.fromScale(1,1),UDim2.new(),ink)
	veil.BackgroundTransparency = 0.29
	local panel = Ui.Frame(popup,UDim2.new(1,-20,1,-16),UDim2.fromScale(0.5,0.5),ink)
	panel.AnchorPoint = Vector2.new(0.5,0.5)
	panel.Active = true
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(510,566)
	limit.Parent = panel
	Ui.Corner(panel,0,20)
	Ui.Stroke(panel,gold,1.5)
	local heading = caption(panel,"",-83,23,18,10,gold)
	caption(panel,Text.Format("Pass_Hint"),-76,16,18,38,light)
	local dismiss = action(panel,UDim2.fromOffset(44,44),UDim2.new(1,-54,0,9),sea)
	Ui.Text(dismiss,"×",UDim2.fromScale(0.6,0.6),UDim2.fromScale(0.2,0.2),{Color=light})
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1,-24,1,-82)
	list.Position = UDim2.fromOffset(12,67)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 4
	list.ScrollBarImageColor3 = mint
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0,6)
	layout.Parent = list
	local target: string? = nil
	local rows: {[string]: {button: TextButton, mark: TextLabel, waitLabel: TextLabel}} = {}
	local function nameOf(def: rides.RideDef): string
		if def.Id=="AuroraWheel" then return Text.Format("Wheel_Name") end
		if def.Id=="SkyDrop" then return Text.Format("ExpressDrop") end
		return if Ui.IsKorean() then def.Ko else def.En
	end
	local function floorOf(p: Vector3): string
		if math.abs(p.Z)>200 then return Text.Format("Phone_Outside") end
		return places.FloorName(places.FloorOf(p.Y))
	end
	local function shut()
		popup.Enabled = false
	end
	dismiss.Activated:Connect(shut)
	veil.Activated:Connect(shut)
	for index,def in rides.List do
		local q = def.Queue
		if not q then continue end
		local row = action(list,UDim2.new(1,-7,0,57),UDim2.new(),sea)
		row.LayoutOrder = index
		local mark = Ui.Text(row,"",UDim2.fromOffset(32,26),UDim2.fromOffset(6,15),{Color=gold,Font=Ui.FontBold})
		caption(row,nameOf(def),-131,20,44,8,light)
		caption(row,floorOf(q.Center),-131,14,44,33,mint)
		local waitLabel = Ui.Text(row,"",UDim2.fromOffset(71,21),UDim2.new(1,-81,0,18),{Color=light,Font=Ui.FontBold})
		rows[def.Id] = {button=row,mark=mark,waitLabel=waitLabel}
		row.Activated:Connect(function()
			target = if target==def.Id then nil else def.Id
			shut()
		end)
	end
	-- v13f: 새 도장만 한 번 축하한다. 같은 기구를 다시 타면 반복해서 뜨지 않는다.
	local lastEarned = ""
	local untilTime = 0
	for _,ride in rides.List do
		local key = "Stamp_"..ride.Id
		player:GetAttributeChangedSignal(key):Connect(function()
			if player:GetAttribute(key)~=true then return end
			lastEarned = nameOf(ride)
			untilTime = os.clock()+4.5
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local fx = Instance.new("ParticleEmitter")
				fx.Name = "StarlightStamp"
				fx.Enabled = false
				fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				fx.Color = ColorSequence.new(gold,mint)
				fx.LightEmission = 0.8
				fx.Speed = NumberRange.new(5,10)
				fx.Lifetime = NumberRange.new(0.65,1.45)
				fx.Acceleration = Vector3.new(0,-11,0)
				fx.Size = NumberSequence.new(0.68,0)
				fx.SpreadAngle = Vector2.new(65,65)
				fx.Parent = root
				game:GetService("Debris"):AddItem(fx,2)
				fx:Emit(if Ui.IsTouch() then 12 else 23)
			end
		end)
	end

	local function refresh()
		local done = 0
		local state = workspace:FindFirstChild("ParkRides")
		for id,row in rows do
			local stamped = player:GetAttribute("Stamp_"..id)==true
			if stamped then done += 1 end
			if popup.Enabled then
				local item = state and state:FindFirstChild(id)
				local seconds = item and item:GetAttribute("WaitSec")
				row.mark.Text = if stamped then "★" else "◇"
				row.mark.TextColor3 = if stamped then gold else mint
				row.button.BackgroundColor3 = if target==id then Color3.fromRGB(53,102,116) else sea
				row.waitLabel.Text = if target==id then Text.Format("Pass_Clear") elseif seconds==0 then Text.Format("Pass_Open") elseif type(seconds)=="number" then Text.Format("Pass_Wait",{n=math.ceil(seconds/60)}) else "…"
			end
		end
		heading.Text = Text.Format("Pass_Count",{n=done,total=#rides.List})
		local selected = target and rides.Get(target)
		local q = selected and selected.Queue
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if selected and q and root and root:IsA("BasePart") then
			local delta = q.Center-root.Position
			title.Text = nameOf(selected)
			subtitle.Text = Text.Format("Pass_Distance",{floor=floorOf(q.Center),n=math.floor(delta.Magnitude)})
			compass.Text = "↑"
			if delta.Magnitude<9 or player:GetAttribute("Park_Ride")==target then target=nil end
		else
			if os.clock()<untilTime then
				title.Text = Text.Format("Pass_Stamped")
				subtitle.Text = lastEarned
				compass.Text = "★"
				compass.Rotation = 0
				return
			end
			local clock = DayClock.Now()
			title.Text = Text.Format("Pass_Count",{n=done,total=#rides.List})
			subtitle.Text = Text.Format("Pass_Clock",{h=math.floor(clock),m=string.format("%02d",math.floor(clock*60)%60)})
			compass.Text = "✦"
			compass.Rotation = 0
		end
	end
	ticket.Activated:Connect(function()
		closeAll()
		local tray = gui:FindFirstChild("ToolTray")
		if tray and tray:IsA("Frame") then tray.Visible=false end
		if Phone.IsOpen() then Phone.Toggle() end
		popup.Enabled = true
		refresh()
	end)
	player:GetAttributeChangedSignal("Park_Ride"):Connect(function()
		ticket.Visible = player:GetAttribute("Park_Ride")==nil
		if not ticket.Visible then
			target = nil
			shut()
		end
	end)
	task.spawn(function()
		while gui.Parent do
			refresh()
			task.wait(if target then 0.25 else 1)
		end
	end)
	local elapsed = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt: number)
		if not target then return end
		elapsed += dt
		if elapsed<0.07 then return end
		elapsed = 0
		local camera = workspace.CurrentCamera
		local def = rides.Get(target)
		local q = def and def.Queue
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not camera or not q or not root or not root:IsA("BasePart") then return end
		local right = camera.CFrame.RightVector
		local delta = q.Center-root.Position
		compass.Rotation = math.deg(math.atan2(delta.X*right.X+delta.Z*right.Z,delta.X*right.Z-delta.Z*right.X))
	end)
end

------------------------------------------------------------------------
-- 오른쪽 버튼
------------------------------------------------------------------------

local function sideButton(parent: Instance, icon: string, label: string, order: number, onClick: () -> ())
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(64, 64)
	b.BackgroundColor3 = Ui.Colors.White
	b.AutoButtonColor = false
	b.Text = ""
	b.LayoutOrder = order
	b.Parent = parent
	Ui.Corner(b, 0, 20)
	Ui.Gradient(b, Color3.fromRGB(255, 255, 255), Ui.Colors.PinkLight)
	Ui.Stroke(b, Ui.Colors.Pink, 2)
	Ui.Text(b, icon, UDim2.new(0.55,0,0.46,0), UDim2.fromScale(0.225,0.08), { Font = Ui.FontBold })
	Ui.Text(b, label, UDim2.new(1,-4,0.27,0), UDim2.new(0,2,0.63,0), { Font = Ui.FontBold, Color = Ui.Colors.Ink })
	b.Activated:Connect(function()
		if Ui.IsTouch() and parent:IsA("Frame") then parent.Visible=false end
		Ui.Pop(b)
		onClick()
	end)
end

------------------------------------------------------------------------
-- 상태 메시지 창
------------------------------------------------------------------------

local function buildStatus()
	statusGui = Ui.ScreenGui("ParkStatus", 20)
	statusGui.Enabled = false
	local _, body = Ui.Window(statusGui, Text.Format("Status_Title"), UDim2.fromScale(0.5, 0.62), function()
		statusGui.Enabled = false
	end)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -170, 0, 44)
	box.Position = UDim2.fromOffset(0, 4)
	box.BackgroundColor3 = Ui.Colors.Panel2
	box.PlaceholderText = Text.Format("Status_Placeholder")
	box.PlaceholderColor3 = Ui.Colors.InkDim
	box.Text = ""
	box.ClearTextOnFocus = false
	box.Font = Ui.Font
	box.TextSize = 18
	box.TextColor3 = Ui.Colors.Ink
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Parent = body
	Ui.Corner(box, 0, 12)
	Ui.Stroke(box, Ui.Colors.LavenderLight, 2)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.Parent = box
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local max = Config.Game.NameTag.StatusMaxLength
		local len = utf8.len(box.Text)
		if len and len > max then
			local cut = utf8.offset(box.Text, max + 1)
			if cut then
				box.Text = string.sub(box.Text, 1, cut - 1)
			end
		end
	end)
	Ui.Button(
		body,
		Text.Format("Status_Set"),
		UDim2.fromOffset(76, 44),
		UDim2.new(1, -160, 0, 4),
		Ui.Colors.Pink,
		Ui.Colors.Lavender,
		function()
			Store.Send("Status", box.Text)
		end
	)
	Ui.Button(
		body,
		Text.Format("Status_Clear"),
		UDim2.fromOffset(76, 44),
		UDim2.new(1, -78, 0, 4),
		Color3.fromRGB(190, 186, 204),
		Color3.fromRGB(150, 146, 170),
		function()
			box.Text = ""
			Store.Send("StatusPreset", "")
		end
	)
	Ui.Text(body, Text.Format("Status_Presets"), UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 62), {
		Font = Ui.FontBold,
		Color = Ui.Colors.InkDim,
		Align = Enum.TextXAlignment.Left,
	})
	local chips = Ui.Frame(body, UDim2.new(1, 0, 1, -96), UDim2.fromOffset(0, 90), Ui.Colors.White, 1)
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.5, -6, 0, 40)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.Parent = chips
	for _, key in Config.Game.NameTag.Presets do
		Ui.Button(
			chips,
			Text.Format("Status_" .. key),
			UDim2.fromOffset(100, 40),
			UDim2.new(),
			Ui.Colors.Sky,
			Ui.Colors.Lavender,
			function()
				box.Text = ""
				Store.Send("StatusPreset", key)
			end
		)
	end
	Store.OnChanged(function(p)
		if p.Status ~= "" and not box:IsFocused() then
			box.Text = p.Status
		end
	end)
end

------------------------------------------------------------------------
-- 설정 창
------------------------------------------------------------------------

local function buildSettings()
	settingsGui = Ui.ScreenGui("ParkSettings", 20)
	settingsGui.Enabled = false
	local _, body = Ui.Window(settingsGui, Text.Format("Settings_Title"), UDim2.fromScale(0.42, 0.52), function()
		settingsGui.Enabled = false
	end)
	Ui.Text(body, Text.Format("Settings_ShowFlag"), UDim2.new(1, -150, 0, 26), UDim2.fromOffset(4, 16), {
		Font = Ui.FontBold,
		Align = Enum.TextXAlignment.Left,
	})
	local toggle: TextButton
	toggle = Ui.Button(
		body,
		"",
		UDim2.fromOffset(120, 40),
		UDim2.new(1, -124, 0, 10),
		Ui.Colors.Mint,
		Color3.fromRGB(80, 180, 150),
		function()
			Store.Send("ShowFlag", not Store.Get().ShowFlag)
		end
	)
	local function sync()
		local on = Store.Get().ShowFlag
		Ui.SetButtonText(toggle, Text.Format(if on then "Settings_On" else "Settings_Off"))
		local g = toggle:FindFirstChildOfClass("UIGradient")
		if g then
			g.Color = if on
				then ColorSequence.new(Ui.Colors.Mint, Color3.fromRGB(80, 180, 150))
				else ColorSequence.new(Color3.fromRGB(190, 186, 204), Color3.fromRGB(150, 146, 170))
		end
	end
	sync()
	Store.OnChanged(sync)
	Ui.Text(body, Text.Format("Settings_Music"), UDim2.new(1, -150, 0, 26), UDim2.fromOffset(4, 70), {
		Font = Ui.FontBold,
		Align = Enum.TextXAlignment.Left,
	})
	local musicToggle: TextButton
	local function syncMusic()
		local on = Social.IsMusicOn()
		Ui.SetButtonText(musicToggle, Text.Format(if on then "Settings_On" else "Settings_Off"))
		local g = musicToggle:FindFirstChildOfClass("UIGradient")
		if g then
			g.Color = if on
				then ColorSequence.new(Ui.Colors.Mint, Color3.fromRGB(80, 180, 150))
				else ColorSequence.new(Color3.fromRGB(190, 186, 204), Color3.fromRGB(150, 146, 170))
		end
	end
	musicToggle = Ui.Button(
		body,
		"",
		UDim2.fromOffset(120, 40),
		UDim2.new(1, -124, 0, 64),
		Ui.Colors.Mint,
		Color3.fromRGB(80, 180, 150),
		function()
			Social.SetMusic(not Social.IsMusicOn())
			syncMusic()
		end
	)
	syncMusic()
	-- v12: 배경음악 볼륨 (−/+ 10%씩). 회전목마 테마송은 따로라 안 바뀜
	Ui.Text(body, Text.Format("Settings_MusicVolume"), UDim2.new(1, -230, 0, 26), UDim2.fromOffset(4, 124), {
		Font = Ui.FontBold,
		Align = Enum.TextXAlignment.Left,
	})
	local level = Ui.Text(body, "", UDim2.fromOffset(64, 40), UDim2.new(1, -144, 0, 118), {
		Font = Ui.FontBold,
	})
	local function syncLevel()
		level.Text = string.format("%d%%", math.floor(Social.GetMusicLevel() * 100 + 0.5))
	end
	Ui.Button(
		body,
		"−",
		UDim2.fromOffset(52, 40),
		UDim2.new(1, -200, 0, 118),
		Ui.Colors.Mint,
		Color3.fromRGB(80, 180, 150),
		function()
			Social.SetMusicLevel(Social.GetMusicLevel() - 0.1)
			syncLevel()
		end
	)
	Ui.Button(
		body,
		"+",
		UDim2.fromOffset(52, 40),
		UDim2.new(1, -76, 0, 118),
		Ui.Colors.Mint,
		Color3.fromRGB(80, 180, 150),
		function()
			Social.SetMusicLevel(Social.GetMusicLevel() + 0.1)
			syncLevel()
		end
	)
	syncLevel()
end

function Hud.OpenStatus()
	closeAll()
	statusGui.Enabled = true
end

-- v13f: 스튜디오 터치 세션에서 첫 배치가 안정된 뒤 딱 한 번만 실측한다.
local function auditTouch(gui: ScreenGui)
	local run = game:GetService("RunService")
	if not run:IsStudio() or not Ui.IsTouch() then return end
	task.delay(7,function()
		if not gui.Parent then return end
		local playerGui = gui.Parent
		local v = gui.AbsoluteSize
		local issues: {string} = {}
		local count = 0
		local function check(b: GuiObject, screen: ScreenGui)
			local at = b.AbsolutePosition-screen.AbsolutePosition
			local size = b.AbsoluteSize
			count += 1
			if at.X < -1 or at.Y < -1 or at.X+size.X>screen.AbsoluteSize.X+1 or at.Y+size.Y>screen.AbsoluteSize.Y+1 then
				table.insert(issues,screen.Name.."/"..b.Name)
			end
		end
		for _,name in {"ParkHud","ParkPhone","ParkRideHud","ParkThrill","ParkPassport"} do
			local screen = playerGui:FindFirstChild(name)
			if not screen or not screen:IsA("ScreenGui") then continue end
			for _,b in screen:GetDescendants() do
				if not b:IsA("GuiButton") or b.AbsoluteSize.X<1 or b.AbsoluteSize.Y<1 then continue end
				local ancestor: Instance? = b
				local visible = screen.Enabled
				while ancestor and ancestor~=screen do
					if ancestor:IsA("GuiObject") and (not ancestor.Visible or ancestor:IsA("ScrollingFrame")) then visible=false break end
					ancestor = ancestor.Parent
				end
				if visible then check(b,screen) end
			end
		end
		print(string.format("[v13f] 터치 가용 화면 %d × %d, 표시 버튼 %d개, 화면 밖 %d개",v.X,v.Y,count,#issues))
		if #issues>0 then warn(table.concat(issues,", ")) end
	end)
end

function Hud.Start()
	local gui = Ui.ScreenGui("ParkHud", 5, Ui.IsTouch())
	buildTopLeft(gui)
	auditTouch(gui)
	-- v13f: 가로 화면에서는 점프 영역의 왼쪽으로 메뉴를 피한다.
	local column: Frame
	if Ui.IsTouch() then
		-- v13f: 접힌 메뉴는 점프 영역을 비우고, 펼치면 위쪽 두 줄에 모든 기능을 모은다.
		local toggle = Ui.Button(gui,Text.Format("Hud_Menu"),UDim2.fromOffset(54,46),UDim2.new(1,-61,0,6),
			Color3.fromRGB(45,92,106),Color3.fromRGB(22,42,70),function() end)
		column = Ui.Frame(gui,UDim2.fromOffset(234,120),UDim2.new(1,-7,0,60),Color3.fromRGB(19,36,61),0.04)
		local function menuPosition()
			local size = gui.AbsoluteSize
			column.Position = UDim2.new(1,-Ui.MenuGap(size.X,size.Y),0,60)
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(menuPosition)
		menuPosition()
		column.Name = "ToolTray"
		column.AnchorPoint = Vector2.new(1,0)
		column.Visible = false
		Ui.Corner(column,0,14)
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(52,52)
		grid.CellPadding = UDim2.fromOffset(5,5)
		grid.FillDirectionMaxCells = 4
		grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		grid.VerticalAlignment = Enum.VerticalAlignment.Center
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = column
		toggle.Activated:Connect(function()
			column.Visible = not column.Visible
		end)
		local me = game:GetService("Players").LocalPlayer
		local function hideOnRide()
			column.Visible = false
			toggle.Visible = me:GetAttribute("Park_Ride")==nil and me:GetAttribute("Park_QueueRide")==nil
		end
		me:GetAttributeChangedSignal("Park_Ride"):Connect(hideOnRide)
		me:GetAttributeChangedSignal("Park_QueueRide"):Connect(hideOnRide)

	else
		column = Ui.Frame(gui, UDim2.fromOffset(64, 522), UDim2.new(1, -78, 0.5, -261), Ui.Colors.White, 1)
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 10)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = column
	end
	buildStatus()
	buildSettings()
	-- v10: 핸드폰 (지도·친구 위치·전화) [P]
	sideButton(column, "📱", Text.Format("Hud_Phone"), 0, function()
		closeAll()
		Phone.Toggle()
	end)
	sideButton(column, "👗", Text.Format("Hud_Wardrobe"), 1, function()
		local wasOpen = Wardrobe.IsOpen()
		closeAll()
		if not wasOpen then
			Wardrobe.Open()
		end
	end)
	sideButton(column, "💬", Text.Format("Hud_Status"), 2, function()
		local wasOpen = statusGui.Enabled
		closeAll()
		statusGui.Enabled = not wasOpen
	end)
	sideButton(column, "💃", Text.Format("Hud_Emotes"), 3, function()
		closeAll()
		Social.ToggleEmotes()
	end)
	sideButton(column, "🎟", Text.Format("Hud_Shop"), 4, function()
		closeAll()
		ShopUi.Toggle()
	end)
	sideButton(column, "⚙", Text.Format("Hud_Settings"), 5, function()
		local wasOpen = settingsGui.Enabled
		closeAll()
		settingsGui.Enabled = not wasOpen
	end)
	-- v11: 오류 신고
	sideButton(column, "🐞", Text.Format("Hud_Report"), 6, function()
		local wasOpen = ReportUi.IsOpen()
		closeAll()
		if not wasOpen then
			ReportUi.Toggle()
		end
	end)
	Remotes.Event(Net.Notify).OnClientEvent:Connect(function(key: any, args: any)
		-- 상점 전용 알림은 ShopUi가 따로 그림
		if type(key) == "string" and key ~= "Shop_QueueOffer" and key ~= "Shop_TrialStart" and key ~= "Shop_Bought" then
			Ui.Toast(Text.Format(key, if type(args) == "table" then args else nil))
		end
	end)
end

return Hud
