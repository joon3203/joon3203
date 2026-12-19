--!strict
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

local function buildTopLeft(gui: ScreenGui)
	local logo = Ui.Frame(gui, UDim2.fromOffset(190, 46), UDim2.new(0.5, -95, 0, 6), Ui.Colors.White) -- 왼쪽 위는 로블록스 채팅 창 자리
	Ui.Corner(logo, 0.5, 0)
	Ui.Gradient(logo, Ui.Colors.Pink, Ui.Colors.Lavender, 0)
	Ui.Stroke(logo, Ui.Colors.White, 3)
	Ui.Text(logo, "✦ " .. Text.Format("Park_Name"), UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 8), {
		Color = Ui.Colors.White,
		Font = Ui.FontTitle,
		Stroke = Color3.fromRGB(200, 90, 150),
	})
	local chip = Ui.Frame(gui, UDim2.fromOffset(150, 30), UDim2.new(0.5, -75, 0, 56), Ui.Colors.White, 0.08)
	Ui.Corner(chip, 0.5, 0)
	Ui.Stroke(chip, Ui.Colors.LavenderLight, 2)
	local label = Ui.Text(
		chip,
		"",
		UDim2.new(1, -16, 0, 20),
		UDim2.fromOffset(8, 5),
		{ Font = Ui.FontBold, Color = Ui.Colors.Ink }
	)
	task.spawn(function()
		while true do
			local clock, segment = DayClock.Now()
			local icon = if segment == "Day" then "☀" elseif segment == "Dusk" then "🌇" else "🌙"
			local h = math.floor(clock)
			local m = math.floor((clock - h) * 60 / 10) * 10
			label.Text = string.format(
				"%s %s  %s",
				icon,
				Text.Format("Time_" .. segment),
				Text.Format("Time_Clock", { h = h, m = string.format("%02d", m) })
			)
			task.wait(1)
		end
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
	Ui.Text(b, icon, UDim2.fromOffset(34, 30), UDim2.fromOffset(15, 6), { Font = Ui.FontBold })
	Ui.Text(b, label, UDim2.new(1, -6, 0, 16), UDim2.fromOffset(3, 42), { Font = Ui.FontBold, Color = Ui.Colors.Ink })
	b.MouseButton1Click:Connect(function()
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

function Hud.Start()
	local gui = Ui.ScreenGui("ParkHud", 5)
	buildTopLeft(gui)
	-- v13 모바일: 세로 7개 한 줄은 폰에서 맨 아래(신고)가 로블록스 점프 버튼에 겹쳤음
	--   → 터치 기기는 오른쪽 위 2열 격자(4줄)로, 점프 버튼 위쪽에서 끝나게
	local column: Frame
	if Ui.IsTouch() then
		column = Ui.Frame(gui, UDim2.fromOffset(138, 4 * 64 + 3 * 10), UDim2.new(1, -150, 0, 8), Ui.Colors.White, 1)
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(64, 64)
		grid.CellPadding = UDim2.fromOffset(10, 10)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.FillDirection = Enum.FillDirection.Horizontal
		grid.Parent = column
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
