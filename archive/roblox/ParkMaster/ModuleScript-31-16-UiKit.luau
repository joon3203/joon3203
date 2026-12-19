--!strict
--[[
	UiKit — Scale 기반 UI 생성 도우미 (모바일 대응).

	규칙
	- 크기와 위치는 전부 UDim2.fromScale (화면 비율). Offset(픽셀)은 쓰지 않는다.
	- 글자는 TextScaled + 최대 크기 제한 → 큰 화면에서 너무 커지지 않게.
	- ScreenInsets = CoreUISafeInsets → 노치, Roblox 기본 버튼과 겹치지 않게.

	예:
		local gui = UiKit.ScreenGui("Hud")
		local panel = UiKit.Panel(gui, UDim2.fromScale(0.3, 0.6), UDim2.fromScale(0.98, 0.5), Vector2.new(1, 0.5))
		UiKit.VerticalList(panel, 0.01)
		UiKit.Label(panel, "Hello", UDim2.fromScale(1, 0.1))
		UiKit.Button(panel, "Click", UDim2.fromScale(1, 0.1), function() print("clicked") end)
]]

local Players = game:GetService("Players")

local Remotes = require(script.Parent.Parent.Shared.Remotes)
local Text = require(script.Parent.Parent.Shared.Text)

local UiKit = {}

UiKit.Colors = {
	Panel = Color3.fromRGB(28, 28, 34),
	Button = Color3.fromRGB(60, 90, 160),
	ButtonDisabled = Color3.fromRGB(80, 80, 88),
	Text = Color3.fromRGB(255, 255, 255),
	Toast = Color3.fromRGB(20, 20, 24),
}
UiKit.MaxTextSize = 28
-- 게임마다 글꼴을 바꿀 수 있다 (예: UiKit.Font = Enum.Font.FredokaOne). Start 전에 바꾼다
UiKit.Font = Enum.Font.GothamBold
UiKit.ToastStroke = nil :: Color3? -- 토스트 외곽선 색 (nil이면 없음)

local layoutCounter = 0
local function nextLayoutOrder(): number
	layoutCounter += 1
	return layoutCounter
end

local function addCorner(parent: Instance, scale: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(scale, 0)
	corner.Parent = parent
end

local function addTextLimit(parent: Instance)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = UiKit.MaxTextSize
	limit.MinTextSize = 8
	limit.Parent = parent
end

function UiKit.ScreenGui(name: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

function UiKit.Panel(parent: Instance, size: UDim2, position: UDim2, anchor: Vector2): Frame
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor
	frame.BackgroundColor3 = UiKit.Colors.Panel
	frame.BackgroundTransparency = 0.15
	frame.BorderSizePixel = 0
	addCorner(frame, 0.03)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.02, 0)
	padding.PaddingBottom = UDim.new(0.02, 0)
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.Parent = frame
	frame.Parent = parent
	return frame
end

function UiKit.VerticalList(parent: Instance, paddingScale: number): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(paddingScale, 0)
	layout.Parent = parent
	return layout
end

function UiKit.Label(parent: Instance, text: string, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = size
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = UiKit.Colors.Text
	label.TextScaled = true
	label.Font = UiKit.Font
	label.LayoutOrder = nextLayoutOrder()
	addTextLimit(label)
	label.Parent = parent
	return label
end

function UiKit.Button(parent: Instance, text: string, size: UDim2, onClick: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.Size = size
	button.BackgroundColor3 = UiKit.Colors.Button
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.Text = text
	button.TextColor3 = UiKit.Colors.Text
	button.TextScaled = true
	button.Font = UiKit.Font
	button.LayoutOrder = nextLayoutOrder()
	addCorner(button, 0.2)
	addTextLimit(button)
	button.Activated:Connect(onClick) -- Activated는 마우스 클릭과 터치 모두 처리한다
	button.Parent = parent
	return button
end

------------------------------------------------------------------------
-- 토스트 알림 (화면 위쪽에 잠깐 뜨는 메시지)
------------------------------------------------------------------------

local toastGui: ScreenGui? = nil
local currentToast: TextLabel? = nil

local function getToastGui(): ScreenGui
	local existing = toastGui
	if existing then
		return existing
	end
	local created = UiKit.ScreenGui("CoreToasts")
	created.DisplayOrder = 10
	toastGui = created
	return created
end

function UiKit.Toast(message: string, seconds: number?)
	local previous = currentToast
	if previous then
		previous:Destroy()
	end
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.1)
	label.Size = UDim2.fromScale(0.6, 0.07)
	label.BackgroundColor3 = UiKit.Colors.Toast
	label.BackgroundTransparency = 0.2
	label.TextColor3 = UiKit.Colors.Text
	label.TextScaled = true
	label.Font = UiKit.Font
	label.Text = message
	addCorner(label, 0.25)
	local strokeColor = UiKit.ToastStroke
	if strokeColor then
		local stroke = Instance.new("UIStroke")
		stroke.Color = strokeColor
		stroke.Thickness = 3
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = label
	end
	addTextLimit(label)
	label.Parent = getToastGui()
	currentToast = label
	task.delay(seconds or 2.5, function()
		if currentToast == label then
			currentToast = nil
		end
		label:Destroy()
	end)
end

-- 서버의 DataService.Notify(player, key, args)를 받아 토스트로 보여준다
function UiKit.StartNotifications()
	Remotes.Event(Remotes.Names.Notify).OnClientEvent:Connect(function(key: any, args: any)
		if typeof(key) ~= "string" then
			return
		end
		UiKit.Toast(Text.Format(key, if typeof(args) == "table" then args else nil))
	end)
end

return UiKit
