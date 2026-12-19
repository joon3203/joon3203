--!strict
-- v13f: 탑승 조작과 휴대폰을 사용 가능한 화면에 맞춘다.
--[[
	Ui — 로범월드 UI 도우미.
	톤: 하얀 판 + 파스텔(핑크·라벤더·민트) 그라데이션 + 둥근 모서리. 크기·위치는 Scale 기준.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Text = require(ReplicatedStorage.Core.Shared.Text)

local Ui = {}

Ui.Colors = {
	Panel = Color3.fromRGB(255, 255, 255),
	Panel2 = Color3.fromRGB(250, 244, 250),
	Ink = Color3.fromRGB(60, 50, 80),
	InkDim = Color3.fromRGB(140, 130, 160),
	Pink = Color3.fromRGB(255, 130, 170),
	PinkLight = Color3.fromRGB(255, 196, 214),
	Lavender = Color3.fromRGB(176, 150, 255),
	LavenderLight = Color3.fromRGB(222, 210, 255),
	Mint = Color3.fromRGB(110, 214, 180),
	Sky = Color3.fromRGB(120, 190, 255),
	Gold = Color3.fromRGB(255, 200, 90),
	Disabled = Color3.fromRGB(210, 206, 220),
	White = Color3.fromRGB(255, 255, 255),
}
Ui.Font = Enum.Font.GothamMedium
Ui.FontBold = Enum.Font.GothamBold
Ui.FontTitle = Enum.Font.FredokaOne

-- v13f: 화면 회전과 상단 시스템 메뉴를 반영한 실제 사용 가능 영역에서만 계산한다.
function Ui.MenuGap(w: number, h: number): number
	if h < 294 and w >= 360 then return 122 end
	return 7
end

function Ui.PhoneLayout(w: number, h: number): (number, number, number, number, number, boolean)
	local wide = h >= 250 and (w > h or w < 250)
	local dx, dy = 0, 58
	if wide then dx, dy = 58, 0 end
	local scale = math.max(0.1,math.min((w-dx-16)/290,(h-dy-16)/560,1.18))
	local x,y = (w-dx)/2,(h-dy)/2
	local railX,railY = w/2,h/2
	if wide then
		railX = x + 145*scale + 34
	else
		railY = y + 280*scale + 34
	end
	return scale,x,y,railX,railY,wide
end

function Ui.RideLayout(w: number, h: number): (number, number)
	local width = math.min(374,w-20)
	local bottom = math.max(8,math.min(116,h-166))
	if w>=482 then width = math.min(width,w-238) end
	return width,bottom
end

function Ui.IsTouch(): boolean
	-- Studio 테스트용: workspace 속성 Park_ForceTouch = true면 모바일 배치로 (Studio에서만)
	if RunService:IsStudio() and workspace:GetAttribute("Park_ForceTouch") == true then
		return true
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Ui.IsKorean(): boolean
	return Text.GetLanguage() == "ko"
end

-- 터치 전용 기기(폰·태블릿)에서는 키보드 단축키 안내 "[H]" 같은 글자를 뺀다 (v13 모바일)
function Ui.KeyHint(text: string): string
	if Ui.IsTouch() then
		return (text:gsub("%s*%[%w%]", ""))
	end
	return text
end

-- v11: 창 크기가 고정 픽셀이라 핸드폰(작은 화면)에서는 화면을 꽉 채웠다 → 화면 크기에 맞춰 줄인다
-- v13 모바일: 1280×760 기준으로 줄이면 폰(844×390)에서 0.51배 → 글자 7px·버튼 33px로 너무 작음.
--   터치 기기는 1100×620 기준(폰 ≈ 0.63배)으로 줄임. 창은 Ui.Window 크기 제한이 화면 안에 맞춰 줌.
function Ui.AutoScale(gui: ScreenGui)
	local scale = Instance.new("UIScale")
	scale.Name = "ParkAutoScale"
	scale.Parent = gui
	local function fit()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local v = cam.ViewportSize
		if Ui.IsTouch() then
			scale.Scale = math.clamp(math.min(v.X / 1100, v.Y / 620), 0.55, 1)
		else
			scale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 760), 0.5, 1)
		end
	end
	fit()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
end

-- noScale: 자기 크기 맞춤(UIScale)을 따로 하는 화면(핸드폰)은 AutoScale을 겹쳐 걸지 않음
function Ui.ScreenGui(name: string, order: number?, noScale: boolean?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order or 0
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	if not noScale then
		Ui.AutoScale(gui)
	end
	return gui
end

function Ui.Corner(parent: Instance, scale: number?, offset: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0, offset or 12)
	c.Parent = parent
end

function Ui.Stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or Ui.Colors.White
	s.Thickness = thickness or 2
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

function Ui.Gradient(parent: Instance, a: Color3, b: Color3, rotation: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rotation or 90
	g.Parent = parent
end

function Ui.Padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.Parent = parent
end

function Ui.Frame(parent: Instance, size: UDim2, position: UDim2, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = position
	f.BackgroundColor3 = color or Ui.Colors.Panel
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

export type TextOptions = {
	Color: Color3?,
	Font: Enum.Font?,
	Align: Enum.TextXAlignment?,
	Scaled: boolean?, -- 기본 true
	Size: number?, -- Scaled = false일 때 글자 크기
	Stroke: Color3?,
}

function Ui.Text(parent: Instance, text: string, size: UDim2, position: UDim2, options: TextOptions?): TextLabel
	local o: TextOptions = options or {}
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = size
	label.Position = position
	label.Font = o.Font or Ui.Font
	label.TextColor3 = o.Color or Ui.Colors.Ink
	label.TextXAlignment = o.Align or Enum.TextXAlignment.Center
	label.TextWrapped = true -- TextScaled보다 먼저 (게임 D에서 확인한 순서 문제)
	if o.Scaled == false then
		label.TextSize = o.Size or 16
	else
		label.TextScaled = true
	end
	label.Text = text
	label.Parent = parent
	if o.Stroke then
		local s = Instance.new("UIStroke")
		s.Color = o.Stroke
		s.Thickness = 1.5
		s.Parent = label
	end
	return label
end

function Ui.Pop(object: GuiObject)
	local scale = object:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = object
	scale.Scale = 0.86
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

-- 알약 모양 버튼 (그라데이션 + 흰 테두리)
function Ui.Button(
	parent: Instance,
	text: string,
	size: UDim2,
	position: UDim2,
	top: Color3,
	bottom: Color3,
	onClick: () -> ()
): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = position
	b.BackgroundColor3 = Ui.Colors.White
	b.AutoButtonColor = false
	b.Text = ""
	b.BorderSizePixel = 0
	b.Parent = parent
	Ui.Corner(b, 0.5, 0)
	Ui.Gradient(b, top, bottom)
	Ui.Stroke(b, Ui.Colors.White, 2, 0.1)
	local label = Ui.Text(b, text, UDim2.fromScale(0.86, 0.62), UDim2.fromScale(0.07, 0.19), {
		Color = Ui.Colors.White,
		Font = Ui.FontBold,
		Stroke = top:Lerp(Color3.new(0, 0, 0), 0.35),
	})
	label.Name = "Label"
	b.MouseButton1Click:Connect(function()
		Ui.Pop(b)
		onClick()
	end)
	b.MouseEnter:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = Color3.fromRGB(235, 235, 235) }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = Ui.Colors.White }):Play()
	end)
	return b
end

function Ui.SetButtonText(button: TextButton, text: string)
	local label = button:FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

-- 큰 창: 흰 판 + 파스텔 머리띠 + 제목 + 닫기 버튼. 반환: 창, 내용 영역
function Ui.Window(parent: Instance, title: string, size: UDim2, onClose: () -> ()): (Frame, Frame)
	local win = Ui.Frame(parent, size, UDim2.fromScale(0.5, 0.5), Ui.Colors.Panel)
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	Ui.Corner(win, 0, 22)
	Ui.Stroke(win, Ui.Colors.PinkLight, 3)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(900, 640)
	limit.MinSize = Vector2.new(300, 260)
	limit.Parent = win
	local header = Ui.Frame(win, UDim2.new(1, 0, 0, 56), UDim2.fromScale(0, 0), Ui.Colors.White)
	Ui.Corner(header, 0, 22)
	Ui.Gradient(header, Ui.Colors.Pink, Ui.Colors.Lavender, 0)
	-- 머리띠 아래쪽 모서리는 각지게
	local square = Ui.Frame(header, UDim2.new(1, 0, 0, 22), UDim2.new(0, 0, 1, -22), Ui.Colors.White)
	Ui.Gradient(square, Ui.Colors.Pink, Ui.Colors.Lavender, 0)
	Ui.Text(header, title, UDim2.new(1, -120, 0, 34), UDim2.new(0, 22, 0, 11), {
		Color = Ui.Colors.White,
		Font = Ui.FontTitle,
		Align = Enum.TextXAlignment.Left,
		Stroke = Color3.fromRGB(200, 90, 150),
	})
	local close = Instance.new("TextButton")
	close.Size = UDim2.new(0, 38, 0, 38)
	close.Position = UDim2.new(1, -48, 0, 9)
	close.BackgroundColor3 = Ui.Colors.White
	close.Text = "X"
	close.Font = Ui.FontBold
	close.TextScaled = true
	close.TextColor3 = Ui.Colors.Pink
	close.AutoButtonColor = true
	close.ZIndex = 3
	close.Parent = header
	Ui.Corner(close, 0.5, 0)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = close
	close.MouseButton1Click:Connect(onClose)
	local body = Ui.Frame(win, UDim2.new(1, -28, 1, -72), UDim2.new(0, 14, 0, 62), Ui.Colors.Panel, 1)
	return win, body
end

-- 짧은 알림 (위쪽 가운데에서 내려옴)
local toastGui: ScreenGui? = nil
local toastList: Frame? = nil

function Ui.Toast(message: string, color: Color3?)
	if not toastGui then
		local created = Ui.ScreenGui("ParkToasts", 50)
		toastGui = created
		local list = Ui.Frame(created, UDim2.new(0.5, 0, 0.4, 0), UDim2.new(0.25, 0, 0, 100), Ui.Colors.White, 1)
		local layout = Instance.new("UIListLayout")
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.Padding = UDim.new(0, 6)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = list
		toastList = list
	end
	local list = toastList :: Frame
	local item = Ui.Frame(list, UDim2.new(1, 0, 0, 44), UDim2.fromScale(0, 0), Ui.Colors.White, 0.04)
	Ui.Corner(item, 0.5, 0)
	Ui.Stroke(item, color or Ui.Colors.Pink, 2)
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(620, 44)
	sizeLimit.Parent = item
	Ui.Text(
		item,
		message,
		UDim2.new(1, -28, 0, 26),
		UDim2.new(0, 14, 0, 9),
		{ Color = Ui.Colors.Ink, Font = Ui.FontBold }
	)
	Ui.Pop(item)
	task.delay(4, function()
		local tween = TweenService:Create(item, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
		tween:Play()
		for _, d in item:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, TweenInfo.new(0.3), { Transparency = 1 }):Play()
			end
		end
		tween.Completed:Wait()
		item:Destroy()
	end)
end

return Ui
