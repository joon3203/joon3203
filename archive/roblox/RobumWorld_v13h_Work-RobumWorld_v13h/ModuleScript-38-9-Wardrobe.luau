--!strict
--[[
	Wardrobe — 교복 대여점 / 머리띠 가게 창.

	탭 2개(교복·머리띠), 카드 그리드: 카탈로그 썸네일(rbxthumb) + 이름 + [입기] + [🛒 아바타용 구매]
	아래: [내 아바타](원래대로) [벗기](머리띠)
	입기 요청은 서버(WardrobeService)가 검사·적용한다. 구매는 로블록스 정상 구매 창(PromptPurchase).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Looks = require(ReplicatedStorage.Game.Looks)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local Wardrobe = {}

local gui: ScreenGui = nil :: any
local window: Frame = nil :: any
local grid: ScrollingFrame = nil :: any
local tabButtons: { [string]: TextButton } = {}
local currentTab = "Uniform"
local wearButtons: { [string]: TextButton } = {}

local premiumIds: { [string]: boolean } = {}
for _, u in Looks.Uniforms do
	if u.Premium then
		premiumIds[u.Id] = true
	end
end

local function thumb(assetId: number): string
	return string.format("rbxthumb://type=Asset&id=%d&w=150&h=150", assetId)
end

local function displayName(ko: string, en: string): string
	return if Ui.IsKorean() then ko else en
end

local function isWearing(kind: string, id: string): boolean
	local outfit = Store.Get().Outfit
	return if kind == "Uniform" then outfit.Uniform == id else outfit.Headband == id
end

local function refreshButtons()
	for key, button in wearButtons do
		local kind, id = string.match(key, "^(%a+):(.+)$")
		if kind and id then
			local wearing = isWearing(kind, id)
			-- 특별 교복은 패스가 없으면 "입어보기"(1분 무료)
			local trial = kind == "Uniform"
				and premiumIds[id] == true
				and Players.LocalPlayer:GetAttribute("Park_OwnPremium") ~= true
			Ui.SetButtonText(
				button,
				Text.Format(if wearing then "Wardrobe_Wearing" elseif trial then "Shop_TryOn" else "Wardrobe_Wear")
			)
			local g = button:FindFirstChildOfClass("UIGradient")
			if g then
				g.Color = if wearing
					then ColorSequence.new(Ui.Colors.Mint, Color3.fromRGB(80, 180, 150))
					else ColorSequence.new(Ui.Colors.Pink, Ui.Colors.Lavender)
			end
		end
	end
end

local function card(kind: string, id: string, name: string, accent: Color3, images: { number }, buyIds: { number })
	local c = Ui.Frame(grid, UDim2.fromOffset(150, 214), UDim2.fromScale(0, 0), Ui.Colors.Panel2)
	Ui.Corner(c, 0, 16)
	Ui.Stroke(c, accent:Lerp(Color3.new(1, 1, 1), 0.4), 2)
	-- 썸네일 배경
	local well = Ui.Frame(c, UDim2.new(1, -16, 0, 118), UDim2.fromOffset(8, 8), Ui.Colors.White)
	Ui.Corner(well, 0, 12)
	Ui.Gradient(well, Color3.fromRGB(255, 255, 255), accent:Lerp(Color3.new(1, 1, 1), 0.7))
	for i, assetId in images do
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Image = thumb(assetId)
		img.ScaleType = Enum.ScaleType.Fit
		if #images == 1 then
			img.Size = UDim2.fromScale(0.9, 0.9)
			img.Position = UDim2.fromScale(0.05, 0.05)
		else
			-- 교복: 상의 크게 + 하의 작게
			img.Size = if i == 1 then UDim2.fromScale(0.72, 0.9) else UDim2.fromScale(0.46, 0.6)
			img.Position = if i == 1 then UDim2.fromScale(0.0, 0.05) else UDim2.fromScale(0.52, 0.36)
		end
		img.Parent = well
	end
	Ui.Text(c, name, UDim2.new(1, -12, 0, 20), UDim2.fromOffset(6, 130), { Font = Ui.FontBold, Color = Ui.Colors.Ink })
	local premium = premiumIds[id] == true
	local free = Ui.Text(
		c,
		Text.Format(if premium then "Wardrobe_Premium" else "Wardrobe_Free"),
		UDim2.fromOffset(if premium then 70 else 46, 18),
		UDim2.fromOffset(12, 14),
		{
			Font = Ui.FontBold,
			Color = Ui.Colors.White,
		}
	)
	free.BackgroundTransparency = 0
	free.BackgroundColor3 = if premium then Color3.fromRGB(170, 110, 240) else Ui.Colors.Mint
	Ui.Corner(free, 0.5, 0)
	local wear = Ui.Button(
		c,
		Text.Format("Wardrobe_Wear"),
		UDim2.new(1, -16, 0, 30),
		UDim2.fromOffset(8, 152),
		Ui.Colors.Pink,
		Ui.Colors.Lavender,
		function()
			if isWearing(kind, id) then
				return
			end
			Store.Send("Wear", kind, id)
		end
	)
	wearButtons[kind .. ":" .. id] = wear
	local buy = Instance.new("TextButton")
	buy.Size = UDim2.new(1, -16, 0, 22)
	buy.Position = UDim2.fromOffset(8, 186)
	buy.BackgroundTransparency = 1
	buy.Font = Ui.Font
	buy.TextScaled = true
	buy.TextColor3 = Ui.Colors.InkDim
	buy.Text = "🛒 " .. Text.Format("Wardrobe_Buy")
	buy.Parent = c
	buy.MouseButton1Click:Connect(function()
		-- 교복은 상의 → 하의 순서로 구매 창 (하나 끝나면 다음)
		task.spawn(function()
			for _, assetId in buyIds do
				local ok = pcall(function()
					MarketplaceService:PromptPurchase(Players.LocalPlayer, assetId)
				end)
				if not ok then
					break
				end
				if #buyIds > 1 then
					MarketplaceService.PromptPurchaseFinished:Wait()
				end
			end
		end)
	end)
end

local function fill()
	for _, child in grid:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	table.clear(wearButtons)
	if currentTab == "Uniform" then
		for _, u in Looks.Uniforms do
			card("Uniform", u.Id, displayName(u.Ko, u.En), u.Accent, { u.Shirt, u.Pants }, { u.Shirt, u.Pants })
		end
	else
		for _, h in Looks.Headbands do
			card("Headband", h.Id, displayName(h.Ko, h.En), h.Accent, { h.Asset }, { h.Asset })
		end
	end
	refreshButtons()
	for tab, button in tabButtons do
		local g = button:FindFirstChildOfClass("UIGradient")
		if g then
			g.Color = if tab == currentTab
				then ColorSequence.new(Ui.Colors.Pink, Ui.Colors.Lavender)
				else ColorSequence.new(Ui.Colors.Disabled, Color3.fromRGB(190, 186, 204))
		end
	end
end

function Wardrobe.Open(tab: string?)
	if tab == "Uniform" or tab == "Headband" then
		currentTab = tab
	end
	fill()
	gui.Enabled = true
	Ui.Pop(window)
end

function Wardrobe.Close()
	gui.Enabled = false
end

function Wardrobe.IsOpen(): boolean
	return gui.Enabled
end

function Wardrobe.Start()
	gui = Ui.ScreenGui("ParkWardrobe", 20)
	gui.Enabled = false
	local body
	window, body = Ui.Window(gui, Text.Format("Wardrobe_Title"), UDim2.fromScale(0.7, 0.8), Wardrobe.Close)
	-- 탭
	local tabs = { { "Uniform", "Wardrobe_TabUniform" }, { "Headband", "Wardrobe_TabHeadband" } }
	for i, t in tabs do
		local key = t[1]
		tabButtons[key] = Ui.Button(
			body,
			Text.Format(t[2]),
			UDim2.fromOffset(130, 36),
			UDim2.fromOffset((i - 1) * 140, 0),
			Ui.Colors.Pink,
			Ui.Colors.Lavender,
			function()
				currentTab = key
				fill()
			end
		)
	end
	-- 아래 버튼
	Ui.Button(
		body,
		Text.Format("Wardrobe_Reset"),
		UDim2.fromOffset(150, 38),
		UDim2.new(1, -310, 1, -40),
		Ui.Colors.Sky,
		Color3.fromRGB(90, 150, 230),
		function()
			Store.Send("ResetLook")
		end
	)
	Ui.Button(
		body,
		Text.Format("Wardrobe_TakeOff"),
		UDim2.fromOffset(150, 38),
		UDim2.new(1, -150, 1, -40),
		Color3.fromRGB(190, 186, 204),
		Color3.fromRGB(150, 146, 170),
		function()
			Store.Send("Wear", currentTab, "")
		end
	)
	-- 카드 그리드
	grid = Instance.new("ScrollingFrame")
	grid.Size = UDim2.new(1, 0, 1, -96)
	grid.Position = UDim2.fromOffset(0, 46)
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 6
	grid.ScrollBarImageColor3 = Ui.Colors.Pink
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.Parent = body
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(150, 214)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = grid
	Store.OnChanged(function()
		refreshButtons()
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("Park_OwnPremium"):Connect(refreshButtons)
end

return Wardrobe
