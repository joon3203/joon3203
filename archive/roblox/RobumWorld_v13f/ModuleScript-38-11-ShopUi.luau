--!strict
--[[
	ShopUi — 패스·후원 창 + 후원 감사 연출 + 후원자 순위판 (v7, 설계 docs/16_park_monetization.md).
	  v7: 맨 위 로범 세트(묶음, 낱개 합계에 줄 긋기) → 오늘 하루 패스트 레인(R$49) → 낱개 패스 → 특별 교복 1분 입어보기 → 후원
	      상황 칩: 긴 줄(예상 대기 > QueueOfferEta)에서 "바로 타기" 제안 1번, 입어보기 남은 시간 + 계속 입기

	  패스: 드림패스(모든 놀이기구 패스트 레인), 특별 교복 컬렉션 → MarketplaceService:PromptGamePassPurchase
	  후원: 10 / 50 / 100 / 500 / 1000 로벅스 개발자 상품 → PromptProductPurchase
	  상품 Id가 0(출시 전)이면 Studio에서만 "개발용 지급"(Net.Request DevGrant/DevDonate)으로 시험
	  누가 후원하면 (Notify Shop_Thanks) 모두의 화면에 감사 토스트 + 돔 아래 폭죽
	  후원자 순위판: 맵 파트(Attribute Park_DonorBoard)에 workspace.ParkVenues.Donors.Top 을 그림
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Text = require(ReplicatedStorage.Core.Shared.Text)
local Config = require(ReplicatedStorage.Game.Config)
local Looks = require(ReplicatedStorage.Game.Looks)
local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Net = require(ReplicatedStorage.Game.Net)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local ShopUi = {}

local gui: ScreenGui = nil :: any
local IS_STUDIO = RunService:IsStudio()

local function passId(key: string): number
	local def = Config.Core.Monetization.GamePasses[key]
	return if def then def.Id else 0
end

local function productId(key: string): number
	local def = Config.Core.Monetization.Products[key]
	return if def then def.Id else 0
end

local function buyPass(key: string)
	local id = passId(key)
	if id ~= 0 then
		MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, id)
	elseif IS_STUDIO then
		Store.Send("DevGrant", key)
	else
		Ui.Toast(Text.Format("Shop_NotReady"))
	end
end

local function buyProduct(key: string)
	local id = productId(key)
	if id ~= 0 then
		MarketplaceService:PromptProductPurchase(Players.LocalPlayer, id)
	elseif IS_STUDIO then
		Store.Send("DevGrant", key)
	else
		Ui.Toast(Text.Format("Shop_NotReady"))
	end
end

local function donate(key: string)
	local id = productId(key)
	if id ~= 0 then
		MarketplaceService:PromptProductPurchase(Players.LocalPlayer, id)
	elseif IS_STUDIO then
		Store.Send("DevDonate", key)
	else
		Ui.Toast(Text.Format("Shop_NotReady"))
	end
end

local function lp(): Player
	return Players.LocalPlayer
end

local function ownsFast(): boolean
	local untilT = lp():GetAttribute("Park_FastUntil")
	return lp():GetAttribute("Park_OwnFast") == true
		or (type(untilT) == "number" and untilT > workspace:GetServerTimeNow())
end

local function ownsPremium(): boolean
	return lp():GetAttribute("Park_OwnPremium") == true
end

local function ownsBundle(): boolean
	return lp():GetAttribute("Park_OwnBundle") == true
end

-- 화면 갱신 함수들 (보유 상태가 바뀌면 다시 그림)
local refreshers: { () -> () } = {}

local function ownedButton(button: TextButton, owned: () -> boolean, priceText: string)
	table.insert(refreshers, function()
		local o = owned()
		Ui.SetButtonText(button, if o then Text.Format("Shop_Owned") else priceText)
		button.Active = not o
		button.AutoButtonColor = not o
	end)
end

local function card(parent: Instance, y: number, h: number, color: Color3): Frame
	local c = Ui.Frame(parent, UDim2.new(1, -8, 0, h), UDim2.fromOffset(4, y), Ui.Colors.Panel2)
	Ui.Corner(c, 0, 18)
	Ui.Stroke(c, color, 2)
	return c
end

local function passRow(
	parent: Instance,
	y: number,
	icon: string,
	titleKey: string,
	descKey: string,
	price: number,
	key: string,
	color: Color3,
	owned: () -> boolean
)
	local c = card(parent, y, 74, color)
	Ui.Text(c, icon, UDim2.fromOffset(46, 46), UDim2.fromOffset(12, 14), { Font = Ui.FontBold })
	Ui.Text(
		c,
		Text.Format(titleKey),
		UDim2.new(1, -210, 0, 26),
		UDim2.fromOffset(66, 10),
		{ Font = Ui.FontTitle, Align = Enum.TextXAlignment.Left }
	)
	Ui.Text(
		c,
		Text.Format(descKey),
		UDim2.new(1, -210, 0, 22),
		UDim2.fromOffset(66, 40),
		{ Font = Ui.Font, Color = Ui.Colors.InkDim, Align = Enum.TextXAlignment.Left }
	)
	local b = Ui.Button(
		c,
		"R$ " .. price,
		UDim2.fromOffset(120, 44),
		UDim2.new(1, -132, 0, 15),
		color,
		color:Lerp(Color3.new(0, 0, 0), 0.2),
		function()
			if not owned() then
				buyPass(key)
			end
		end
	)
	ownedButton(b, owned, "R$ " .. price)
end

local function section(parent: Instance, y: number, key: string)
	Ui.Text(
		parent,
		Text.Format(key),
		UDim2.new(1, -8, 0, 26),
		UDim2.fromOffset(6, y),
		{ Font = Ui.FontTitle, Align = Enum.TextXAlignment.Left }
	)
end

local scroll: ScrollingFrame = nil :: any
local sectionY: { [string]: number } = {}

local function build()
	gui = Ui.ScreenGui("ParkShop", 22)
	gui.Enabled = false
	local _, body = Ui.Window(gui, Text.Format("Shop_Title"), UDim2.fromScale(0.6, 0.84), function()
		gui.Enabled = false
	end)
	scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Ui.Colors.Pink
	scroll.Parent = body
	local shop = Config.Game.Shop
	local y = 4

	-- 1) 로범 세트 (묶음): 따로 사면 얼마인지 줄 긋고 보여줌 (가격 앵커 + 미끼 효과: 낱개 상품이 아래에 있음)
	sectionY.Bundle = y
	local gold = Color3.fromRGB(255, 150, 190)
	local hero = card(scroll, y, 150, gold)
	Ui.Gradient(hero, Color3.fromRGB(255, 240, 246), Color3.fromRGB(240, 230, 255), 0)
	local sum = shop.FastPassPrice + shop.PremiumUniformsPrice
	local pct = math.floor((1 - shop.BundlePrice / sum) * 100 + 0.5)
	local ribbon = Ui.Text(
		hero,
		Text.Format("Shop_BundleRibbon", { pct = pct }),
		UDim2.fromOffset(150, 26),
		UDim2.fromOffset(14, 12),
		{ Font = Ui.FontBold, Color = Ui.Colors.White }
	)
	ribbon.BackgroundTransparency = 0
	ribbon.BackgroundColor3 = Color3.fromRGB(240, 90, 140)
	Ui.Corner(ribbon, 0.5, 0)
	Ui.Text(
		hero,
		"💗 " .. Text.Format("Shop_BundleTitle"),
		UDim2.new(1, -200, 0, 32),
		UDim2.fromOffset(14, 42),
		{ Font = Ui.FontTitle, Align = Enum.TextXAlignment.Left }
	)
	Ui.Text(
		hero,
		Text.Format("Shop_BundleDesc"),
		UDim2.new(1, -200, 0, 60),
		UDim2.fromOffset(14, 78),
		{ Font = Ui.Font, Color = Ui.Colors.InkDim, Align = Enum.TextXAlignment.Left }
	)
	local was = Ui.Text(
		hero,
		"R$ " .. sum,
		UDim2.fromOffset(120, 22),
		UDim2.new(1, -150, 0, 20),
		{ Font = Ui.FontBold, Color = Ui.Colors.InkDim }
	)
	local strike = Ui.Frame(was, UDim2.new(0.6, 0, 0, 2), UDim2.new(0.2, 0, 0.5, 0), Ui.Colors.InkDim)
	strike.Rotation = -6
	local bundleBtn = Ui.Button(
		hero,
		"R$ " .. shop.BundlePrice,
		UDim2.fromOffset(150, 54),
		UDim2.new(1, -164, 0, 50),
		Color3.fromRGB(255, 110, 160),
		Color3.fromRGB(190, 120, 240),
		function()
			if not ownsBundle() then
				buyPass("RomanceBundle")
			end
		end
	)
	ownedButton(bundleBtn, ownsBundle, "R$ " .. shop.BundlePrice)
	Ui.Text(
		hero,
		Text.Format("Shop_BundleOnce"),
		UDim2.fromOffset(150, 18),
		UDim2.new(1, -164, 0, 110),
		{ Font = Ui.Font, Color = Ui.Colors.InkDim }
	)
	y += 162

	-- 2) 오늘 하루 패스트 레인 (낮은 첫 구매 문턱)
	sectionY.FastDay = y
	local dayColor = Color3.fromRGB(255, 190, 70)
	local day = card(scroll, y, 74, dayColor)
	Ui.Text(day, "⏱️", UDim2.fromOffset(46, 46), UDim2.fromOffset(12, 14), { Font = Ui.FontBold })
	Ui.Text(
		day,
		Text.Format("Shop_DayTitle"),
		UDim2.new(1, -210, 0, 26),
		UDim2.fromOffset(66, 10),
		{ Font = Ui.FontTitle, Align = Enum.TextXAlignment.Left }
	)
	local dayDesc = Ui.Text(
		day,
		Text.Format("Shop_DayDesc"),
		UDim2.new(1, -210, 0, 22),
		UDim2.fromOffset(66, 40),
		{ Font = Ui.Font, Color = Ui.Colors.InkDim, Align = Enum.TextXAlignment.Left }
	)
	Ui.Button(
		day,
		"R$ " .. shop.FastDayPrice,
		UDim2.fromOffset(120, 44),
		UDim2.new(1, -132, 0, 15),
		dayColor,
		dayColor:Lerp(Color3.new(0, 0, 0), 0.2),
		function()
			buyProduct("FastDay")
		end
	)
	table.insert(refreshers, function()
		local untilT = lp():GetAttribute("Park_FastUntil")
		local left = if type(untilT) == "number" then untilT - workspace:GetServerTimeNow() else 0
		dayDesc.Text = if left > 0
			then Text.Format("Shop_DayLeft", { h = math.floor(left / 3600), m = math.floor(left % 3600 / 60) })
			else Text.Format("Shop_DayDesc")
	end)
	y += 86

	-- 3) 낱개 패스
	section(scroll, y, "Shop_PassSection")
	y += 32
	passRow(
		scroll,
		y,
		"⚡",
		"Shop_FastTitle",
		"Shop_FastDesc",
		shop.FastPassPrice,
		"FastPass",
		Color3.fromRGB(240, 170, 50),
		function()
			return lp():GetAttribute("Park_OwnFast") == true
		end
	)
	y += 86
	passRow(
		scroll,
		y,
		"👑",
		"Shop_PremiumTitle",
		"Shop_PremiumDesc",
		shop.PremiumUniformsPrice,
		"PremiumUniforms",
		Color3.fromRGB(170, 110, 240),
		ownsPremium
	)
	y += 86

	-- 4) 특별 교복 미리보기 + 1분 입어보기 (보유 효과)
	sectionY.Premium = y
	section(scroll, y, "Shop_TrySection")
	y += 32
	local row = Ui.Frame(scroll, UDim2.new(1, -8, 0, 150), UDim2.fromOffset(4, y), Ui.Colors.White, 1)
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 8)
	rl.Parent = row
	for _, u in Looks.Uniforms do
		if u.Premium then
			local cell = Ui.Frame(row, UDim2.fromOffset(96, 150), UDim2.new(), Ui.Colors.Panel2)
			Ui.Corner(cell, 0, 14)
			Ui.Stroke(cell, u.Accent:Lerp(Color3.new(1, 1, 1), 0.4), 2)
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Size = UDim2.fromOffset(84, 84)
			img.Position = UDim2.fromOffset(6, 6)
			img.ScaleType = Enum.ScaleType.Fit
			img.Image = string.format("rbxthumb://type=Asset&id=%d&w=150&h=150", u.Shirt)
			img.Parent = cell
			Ui.Text(
				cell,
				if Ui.IsKorean() then u.Ko else u.En,
				UDim2.new(1, -8, 0, 18),
				UDim2.fromOffset(4, 92),
				{ Font = Ui.FontBold }
			)
			local id = u.Id
			local tb = Ui.Button(
				cell,
				Text.Format("Shop_TryOn"),
				UDim2.new(1, -12, 0, 30),
				UDim2.fromOffset(6, 114),
				Color3.fromRGB(190, 140, 250),
				Color3.fromRGB(140, 100, 220),
				function()
					if ownsPremium() then
						Store.Send("Wear", "Uniform", id)
					else
						Store.Send("TryOn", id)
					end
					gui.Enabled = false
				end
			)
			table.insert(refreshers, function()
				Ui.SetButtonText(tb, Text.Format(if ownsPremium() then "Wardrobe_Wear" else "Shop_TryOn"))
			end)
		end
	end
	y += 162

	-- 5) 후원
	sectionY.Donate = y
	section(scroll, y, "Shop_DonateTitle")
	y += 30
	Ui.Text(
		scroll,
		Text.Format("Shop_DonateDesc"),
		UDim2.new(1, -8, 0, 40),
		UDim2.fromOffset(6, y),
		{ Font = Ui.Font, Color = Ui.Colors.InkDim, Align = Enum.TextXAlignment.Left }
	)
	y += 46
	local grid = Ui.Frame(scroll, UDim2.new(1, -8, 0, 140), UDim2.fromOffset(4, y), Ui.Colors.White, 1)
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.33, -8, 0, 60)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.Parent = grid
	local hearts = { "💗", "💖", "💝", "🌟", "👑" }
	for i, d in shop.Donations do
		local key = d.Key
		Ui.Button(
			grid,
			hearts[i] .. " R$ " .. d.Robux,
			UDim2.fromOffset(100, 60),
			UDim2.new(),
			Ui.Colors.Pink,
			Ui.Colors.Lavender,
			function()
				donate(key)
			end
		)
	end
	y += 150
	Ui.Text(
		scroll,
		Text.Format("Shop_Promise"),
		UDim2.new(1, -8, 0, 36),
		UDim2.fromOffset(6, y),
		{ Font = Ui.Font, Color = Ui.Colors.InkDim }
	)
	y += 44
	scroll.CanvasSize = UDim2.fromOffset(0, y)
end

local function refresh()
	for _, f in refreshers do
		f()
	end
end

function ShopUi.Open(sectionKey: string?)
	refresh()
	gui.Enabled = true
	if sectionKey and sectionY[sectionKey] then
		scroll.CanvasPosition = Vector2.new(0, math.max(0, sectionY[sectionKey] - 6))
	else
		scroll.CanvasPosition = Vector2.zero
	end
end

------------------------------------------------------------------------
-- 상황 칩: 긴 줄에서 "바로 타기" 제안 / 특별 교복 입어보기 남은 시간
------------------------------------------------------------------------

local chipGui: ScreenGui = nil :: any
local offerChip: Frame = nil :: any
local offerText: TextLabel = nil :: any
local trialChip: Frame = nil :: any
local trialText: TextLabel = nil :: any
local offerToken = 0

local function buildChips()
	chipGui = Ui.ScreenGui("ParkShopChips", 18)
	-- 오른쪽 아래: 대기 제안 (10초 뒤 저절로 사라짐, 닫기 가능, 놀이기구마다 1번)
	offerChip = Ui.Frame(chipGui, UDim2.fromOffset(300, 92), UDim2.new(1, -316, 1, -250), Ui.Colors.Panel)
	Ui.Corner(offerChip, 0, 18)
	Ui.Stroke(offerChip, Color3.fromRGB(255, 190, 70), 2)
	offerChip.Visible = false
	offerText = Ui.Text(offerChip, "", UDim2.new(1, -50, 0, 40), UDim2.fromOffset(12, 6), {
		Font = Ui.FontBold,
		Align = Enum.TextXAlignment.Left,
	})
	Ui.Button(
		offerChip,
		Text.Format("Shop_OfferButton", { price = Config.Game.Shop.FastDayPrice }),
		UDim2.new(1, -24, 0, 36),
		UDim2.fromOffset(12, 48),
		Color3.fromRGB(255, 190, 70),
		Color3.fromRGB(240, 140, 60),
		function()
			offerChip.Visible = false
			ShopUi.Open("FastDay")
		end
	)
	local x = Instance.new("TextButton")
	x.Size = UDim2.fromOffset(28, 28)
	x.Position = UDim2.new(1, -36, 0, 8)
	x.BackgroundTransparency = 1
	x.Text = "X"
	x.TextColor3 = Ui.Colors.InkDim
	x.Font = Ui.FontBold
	x.TextScaled = true
	x.Parent = offerChip
	x.MouseButton1Click:Connect(function()
		offerChip.Visible = false
	end)
	-- 위 가운데: 입어보기 남은 시간 + 계속 입기
	trialChip = Ui.Frame(chipGui, UDim2.fromOffset(380, 52), UDim2.new(0.5, -190, 0, 86), Ui.Colors.Panel)
	Ui.Corner(trialChip, 0.5, 0)
	Ui.Stroke(trialChip, Color3.fromRGB(190, 140, 250), 2)
	trialChip.Visible = false
	trialText = Ui.Text(trialChip, "", UDim2.new(1, -170, 0, 30), UDim2.fromOffset(18, 11), {
		Font = Ui.FontBold,
		Align = Enum.TextXAlignment.Left,
	})
	Ui.Button(
		trialChip,
		Text.Format("Shop_KeepWearing"),
		UDim2.fromOffset(140, 38),
		UDim2.new(1, -150, 0, 7),
		Color3.fromRGB(190, 140, 250),
		Color3.fromRGB(140, 100, 220),
		function()
			ShopUi.Open("Bundle")
		end
	)
end

local function showOffer(args: any)
	if ownsFast() or type(args) ~= "table" then
		return
	end
	local def = RideDefs.Get(tostring(args.ride))
	local minutes = math.max(1, math.floor((tonumber(args.eta) or 60) / 60 + 0.5))
	offerText.Text = Text.Format("Shop_OfferText", {
		ride = if def then (if Ui.IsKorean() then def.Ko else def.En) else "",
		min = minutes,
	})
	offerChip.Visible = true
	Ui.Pop(offerChip)
	offerToken += 1
	local token = offerToken
	task.delay(10, function()
		if offerToken == token then
			offerChip.Visible = false
		end
	end)
end

local function trialLoop()
	while true do
		local endT = lp():GetAttribute("Park_TrialEnd")
		if type(endT) == "number" and not ownsPremium() then
			local left = math.max(0, math.floor(endT - workspace:GetServerTimeNow()))
			trialText.Text = Text.Format("Shop_Trialing", { s = left })
			trialChip.Visible = true
		else
			trialChip.Visible = false
		end
		task.wait(0.5)
	end
end

function ShopUi.Toggle()
	if gui.Enabled then
		gui.Enabled = false
	else
		ShopUi.Open()
	end
end

------------------------------------------------------------------------
-- 후원 감사 폭죽 (내 화면에서만, 돔 아래)
------------------------------------------------------------------------

local function fireworks()
	local colors = {
		Color3.fromRGB(255, 90, 150),
		Color3.fromRGB(255, 210, 80),
		Color3.fromRGB(120, 200, 255),
		Color3.fromRGB(170, 120, 255),
		Color3.fromRGB(120, 240, 170),
	}
	for i = 1, 7 do
		task.delay(i * 0.35, function()
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.Transparency = 1
			p.Size = Vector3.one
			p.Position = Vector3.new(math.random(-160, 160), math.random(70, 100), math.random(-100, 100))
			p.Parent = workspace
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(colors[(i % #colors) + 1])
			e.LightEmission = 1
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.2) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(1, 1.6)
			e.Speed = NumberRange.new(24, 34)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Acceleration = Vector3.new(0, -14, 0)
			e.Rate = 0
			e.Parent = p
			e:Emit(140)
			task.delay(2.5, function()
				p:Destroy()
			end)
		end)
	end
end

------------------------------------------------------------------------
-- 후원자 순위판
------------------------------------------------------------------------

local boardLabels: { TextLabel } = {}

local function watchBoard(d: Instance)
	if not d:IsA("BasePart") or not d:GetAttribute("Park_DonorBoard") then
		return
	end
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30
	sg.LightInfluence = 0
	sg.Parent = d
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.9, 0.9)
	label.Position = UDim2.fromScale(0.05, 0.05)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(255, 236, 190)
	label.TextScaled = true
	label.TextWrapped = true
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Parent = sg
	table.insert(boardLabels, label)
end

local function updateBoards()
	local root = workspace:FindFirstChild("ParkVenues")
	local donors = root and root:FindFirstChild("Donors")
	local top = donors and donors:GetAttribute("Top")
	local lines = { Text.Format("Shop_BoardTitle") }
	if type(top) == "string" and top ~= "" then
		local rank = 0
		for entry in string.gmatch(top, "[^|]+") do
			rank += 1
			local name, amount = string.match(entry, "^(.*):(%d+)$")
			if name then
				table.insert(lines, string.format("%d. %s  ·  R$ %s", rank, name, tostring(amount)))
			end
		end
	else
		table.insert(lines, Text.Format("Shop_BoardEmpty"))
	end
	local text = table.concat(lines, "\n")
	for _, l in boardLabels do
		l.Text = text
	end
end

function ShopUi.Start()
	build()
	buildChips()
	task.spawn(trialLoop)
	for _, attr in { "Park_OwnFast", "Park_OwnPremium", "Park_OwnBundle", "Park_FastUntil" } do
		lp():GetAttributeChangedSignal(attr):Connect(refresh)
	end
	Remotes.Event(Net.Notify).OnClientEvent:Connect(function(key: any, args: any)
		if key == "Shop_Thanks" then
			fireworks()
		elseif key == "Shop_QueueOffer" then
			showOffer(args)
		elseif key == "Shop_TrialStart" then
			Ui.Toast(
				Text.Format("Shop_TrialToast", { s = Config.Game.Shop.TrialSeconds }),
				Color3.fromRGB(190, 140, 250)
			)
		elseif key == "Shop_NeedPremium" then
			ShopUi.Open("Premium")
		elseif key == "Queue_NeedPass" then
			-- v11: 상점 창을 갑자기 크게 띄우지 않는다 (작은 안내만)
			Ui.Toast(Text.Format("Queue_NeedPass"), Color3.fromRGB(255, 190, 90))
		elseif key == "Shop_Bought" then
			-- 산 순간을 기분 좋게 (피크엔드): 폭죽 + 고마움 + 바로 쓰는 법
			fireworks()
			local k = if type(args) == "table" then tostring(args.key) else ""
			Ui.Toast(Text.Format("Shop_BoughtToast_" .. k), Color3.fromRGB(255, 150, 190))
			refresh()
		end
	end)
	for _, d in workspace:GetDescendants() do
		watchBoard(d)
	end
	workspace.DescendantAdded:Connect(watchBoard)
	task.spawn(function()
		while true do
			updateBoards()
			task.wait(5)
		end
	end)
end

return ShopUi
