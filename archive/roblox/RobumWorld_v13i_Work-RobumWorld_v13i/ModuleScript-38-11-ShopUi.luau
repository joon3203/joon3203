--!strict
-- v13h: 구매는 본인이 선택한 상품만, 실제 가격 확인 뒤 Roblox 창에서 마친다.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")


local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Text = require(ReplicatedStorage.Core.Shared.Text)
local Config = require(ReplicatedStorage.Game.Config)
local Looks = require(ReplicatedStorage.Game.Looks)

local Net = require(ReplicatedStorage.Game.Net)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local ShopUi = {}

local gui: ScreenGui = nil :: any


local function passId(key: string): number
	local def = Config.Core.Monetization.GamePasses[key]
	return if def then def.Id else 0
end

local function productId(key: string): number
	local def = Config.Core.Monetization.Products[key]
	return if def then def.Id else 0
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

local function card(parent: Instance, y: number, h: number, color: Color3): Frame
	local c = Ui.Frame(parent, UDim2.new(1, -8, 0, h), UDim2.fromOffset(4, y), Ui.Colors.Panel2)
	Ui.Corner(c, 0, 18)
	Ui.Stroke(c, color, 2)
	return c
end

-- v13h: 영구권, 기간권, 후원 모두 같은 가격 조회와 중복 검사 경로를 사용한다.
local requests: {() -> ()} = {}
local busy = false
local function blockReason(key: string): string?
	if lp():GetAttribute("Park_OwnBundle") == nil then return "PricePending" end
	if key == "RomanceBundle" then
		if ownsBundle() then return "Shop_Owned" end
		if ownsFast() or ownsPremium() then return "Overlap" end
	elseif key == "FastPass" or key == "FastDay" then
		if ownsFast() then return "Shop_Owned" end
	elseif key == "PremiumUniforms" and ownsPremium() then return "Shop_Owned" end
	return nil
end

local function offer(parent: Instance, y: number, key: string, title: string, detail: string, product: boolean, tint: Color3)
	local c = card(parent, y, 84, tint)
	Ui.Text(c, title, UDim2.new(1, -176, 0, 26), UDim2.fromOffset(14, 10), {Font = Ui.FontTitle, Align = Enum.TextXAlignment.Left})
	Ui.Text(c, detail, UDim2.new(1, -176, 0, 30), UDim2.fromOffset(14, 41), {Color = Ui.Colors.InkDim, Align = Enum.TextXAlignment.Left})
	local id = if product then productId(key) else passId(key)
	local price: number? = nil
	local waiting = true
	local button: TextButton
	local function refreshCard()
		local reason = blockReason(key)
		local n = price
		local label = if reason then Text.Format(reason) elseif waiting then Text.Format("PricePending") elseif n then Text.Format("ShopReview", {n = n}) else Text.Format("PriceOff")
		Ui.SetButtonText(button, label)
		button.Active = reason == nil and not waiting and n ~= nil and not busy
		button.BackgroundTransparency = if button.Active then 0 else 0.55
	end
	button = Ui.Button(c, "", UDim2.fromOffset(140, 48), UDim2.new(1, -152, 0, 18), tint, tint:Lerp(Color3.new(), 0.26), function()
		if busy or waiting or not price or blockReason(key) or id <= 0 then return end
		busy = true
		local ok = pcall(function()
			if product then
				MarketplaceService:PromptProductPurchase(lp(), id)
			else
				MarketplaceService:PromptGamePassPurchase(lp(), id)
			end
		end)
		if not ok then busy = false Ui.Toast(Text.Format("PriceOff")) end
		for _, fn in refreshers do fn() end
	end)
	table.insert(refreshers, refreshCard)
	table.insert(requests, function()
		waiting = true
		refreshCard()
		local ok, info = pcall(function()
			if id <= 0 then return nil end
			return MarketplaceService:GetProductInfoAsync(id, if product then Enum.InfoType.Product else Enum.InfoType.GamePass)
		end)
		price = nil
		if ok and info and info.IsForSale == true and type(info.PriceInRobux) == "number" and info.PriceInRobux > 0 then
			price = info.PriceInRobux
		end
		waiting = false
		refreshCard()
	end)
	refreshCard()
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

	section(scroll, y, "Shop_PassSection")
	y += 34
	sectionY.Bundle = y
	offer(scroll, y, "PremiumUniforms", Text.Format("Shop_PremiumTitle"), Text.Format("LooksBenefit"), false, Ui.Colors.Lavender)
	y += 96
	offer(scroll, y, "FastDay", Text.Format("Shop_DayTitle"), Text.Format("DayBenefit"), true, Ui.Colors.Sky)
	y += 96
	offer(scroll, y, "FastPass", Text.Format("Shop_FastTitle"), Text.Format("FastBenefit"), false, Color3.fromRGB(206, 132, 43))
	y += 96
	offer(scroll, y, "RomanceBundle", Text.Format("Shop_BundleTitle"), Text.Format("SetBenefit"), false, Ui.Colors.Pink)
	y += 100
	sectionY.Premium = y
	section(scroll, y, "Shop_TrySection")
	y += 32
	local row = Instance.new("ScrollingFrame")
	row.Size = UDim2.new(1, -8, 0, 162)
	row.Position = UDim2.fromOffset(4, y)
	row.ScrollingDirection = Enum.ScrollingDirection.X
	row.AutomaticCanvasSize = Enum.AutomaticSize.X
	row.CanvasSize = UDim2.new()
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.ScrollBarThickness = 4
	row.Parent = scroll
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
	for _, d in shop.Donations do
		offer(scroll, y, d.Key, Text.Format("SupportPts", {n = d.Robux}), Text.Format("SupportInfo"), true, Ui.Colors.Pink)
		y += 94
	end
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

local lastCheck = -math.huge
function ShopUi.Open(sectionKey: string?)
	if os.clock() - lastCheck >= 60 then
		lastCheck = os.clock()
		for _, request in requests do task.spawn(request) end
	end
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
local trialChip: Frame = nil :: any
local trialText: TextLabel = nil :: any


local function buildChips()
	chipGui = Ui.ScreenGui("ParkShopChips", 18)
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

local function trialLoop()
	while true do
		if gui.Enabled then refresh() end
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
				table.insert(lines, string.format("%d. %s  ·  ♥ %s", rank, name, tostring(amount)))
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
	-- 구매창 닫힘은 잠금 해제에만 사용한다. 지급은 서버에서 처리한다.
	local function finish()
		busy = false
		refresh()
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player)
		if player == lp() then finish() end
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number)
		if userId == lp().UserId then finish() end
	end)
	build()
	buildChips()
	task.spawn(trialLoop)
	for _, attr in { "Park_OwnFast", "Park_OwnPremium", "Park_OwnBundle", "Park_FastUntil" } do
		lp():GetAttributeChangedSignal(attr):Connect(refresh)
	end
	Remotes.Event(Net.Notify).OnClientEvent:Connect(function(key: any, args: any)
		if key == "Shop_Thanks" then
			fireworks()
		elseif key == "Shop_TrialStart" then
			Ui.Toast(
				Text.Format("Shop_TrialToast", { s = Config.Game.Shop.TrialSeconds }),
				Color3.fromRGB(190, 140, 250)
			)
		elseif key == "Shop_NeedPremium" then
			ShopUi.Open("Premium")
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
