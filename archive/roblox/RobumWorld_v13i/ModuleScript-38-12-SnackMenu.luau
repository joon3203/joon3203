--!strict
--[[
	SnackMenu — 간식 가게 메뉴 창 (v7).
	메뉴가 여러 개인 계산대 프롬프트(Park_Prompt "Snack", Park_Menu)를 누르면 열린다.
	카드: 큰 이모지 + 이름 + 한 줄 소개 + [받기] → Net.Request "Snack" (서버가 계산대 근처인지 확인 후 지급)
]]

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- v13h: 계절 메뉴도 공통 번역 사용.
local Text = require(ReplicatedStorage.Core.Shared.Text)
local Foods = require(ReplicatedStorage.Game.Foods)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local SnackMenu = {}

local gui: ScreenGui = nil :: any
local window: Frame = nil :: any
local titleLabel: TextLabel? = nil
local grid: Frame = nil :: any

local function close()
	gui.Enabled = false
end

local function card(food: Foods.Food, accent: Color3)
	local ko = Ui.IsKorean()
	local c = Ui.Frame(grid, UDim2.fromOffset(150, 200), UDim2.new(), Ui.Colors.Panel2)
	Ui.Corner(c, 0, 18)
	Ui.Stroke(c, accent:Lerp(Color3.new(1, 1, 1), 0.45), 2)
	local well = Ui.Frame(c, UDim2.new(1, -16, 0, 92), UDim2.fromOffset(8, 8), Ui.Colors.White)
	Ui.Corner(well, 0, 14)
	Ui.Gradient(well, Color3.fromRGB(255, 255, 255), accent:Lerp(Color3.new(1, 1, 1), 0.72), 90)
	Ui.Text(well, food.Emoji, UDim2.fromScale(0.8, 0.8), UDim2.fromScale(0.1, 0.1), {})
	Ui.Text(
		c,
		if food.Id == "Cocoa" then Text.Format("SnowCup") elseif ko then food.Ko else food.En,
		UDim2.new(1, -12, 0, 22),
		UDim2.fromOffset(6, 104),
		{ Font = Ui.FontBold, Color = Ui.Colors.Ink }
	)
	Ui.Text(
		c,
		if food.Id == "Cocoa" then Text.Format("SnowDesc") elseif ko then food.Ko2 else food.En2,
		UDim2.new(1, -16, 0, 30),
		UDim2.fromOffset(8, 126),
		{ Font = Ui.Font, Color = Ui.Colors.InkDim }
	)
	local id = food.Id
	Ui.Button(
		c,
		if ko then "받기 · 무료" else "Get · Free",
		UDim2.new(1, -20, 0, 32),
		UDim2.fromOffset(10, 160),
		accent,
		accent:Lerp(Ui.Colors.Lavender, 0.5),
		function()
			Store.Send("Snack", id)
			close()
		end
	)
end

function SnackMenu.Open(menuId: string)
	local menu = Foods.GetMenu(menuId)
	if not menu then
		return
	end
	for _, child in grid:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for _, id in menu.Items do
		local f = Foods.Get(id)
		if f then
			card(f, menu.Color)
		end
	end
	if titleLabel then
		titleLabel.Text = (if Ui.IsKorean() then menu.Ko else menu.En) .. "  🍓"
	end
	gui.Enabled = true
	Ui.Pop(window)
end

function SnackMenu.Start()
	gui = Ui.ScreenGui("ParkSnackMenu", 21)
	gui.Enabled = false
	local body
	window, body = Ui.Window(gui, "MENU", UDim2.fromOffset(700, 320), close)
	for _, d in window:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == "MENU" then
			titleLabel = d
		end
	end
	grid = Ui.Frame(body, UDim2.fromScale(1, 1), UDim2.new(), Ui.Colors.White, 1)
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(150, 200)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt:GetAttribute("Park_Prompt") ~= "Snack" then
			return
		end
		local menu = Foods.GetMenu(tostring(prompt:GetAttribute("Park_Menu")))
		if menu and #menu.Items > 1 then
			SnackMenu.Open(menu.Id)
		end
	end)
end

return SnackMenu
