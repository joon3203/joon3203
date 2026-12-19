--!strict
--[[
	Prompts — 맵의 ProximityPrompt(Attribute "Park_Prompt")를 번역하고, 눌렀을 때 창을 연다.
	  "Wardrobe" → 옷장(교복 탭), "Headband" → 옷장(머리띠 탭), "Elevator" → 층 선택 창

	엘리베이터: 프롬프트가 달린 판의 부모 모델(Attribute Park_Elevator)에 F1~F4(Vector3) 내리는 위치가 있다.
	층을 고르면 내 캐릭터를 그 위치로 옮긴다 (캐릭터는 클라이언트 소유라 클라이언트에서 옮김).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Foods = require(ReplicatedStorage.Game.Foods)
local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Ui = require(script.Parent.Ui)
local Wardrobe = require(script.Parent.Wardrobe)

local Prompts = {}

local ACTION_KEYS: { [string]: string } = {
	Wardrobe = "Prompt_Wardrobe",
	Headband = "Prompt_Headband",
	Elevator = "Elevator_Prompt",
	Ride = "Prompt_Ride",
	Snack = "Prompt_Snack",
	Bumper = "Prompt_Bumper",
	Karaoke = "Prompt_Karaoke",
	Topic = "Prompt_Topic",
	Photo = "Prompt_Photo",
	Claw = "Prompt_Claw",
	FastPass = "Prompt_FastPass",
	Staff = "Prompt_Staff",
}

local elevatorGui: ScreenGui = nil :: any
local elevatorButtons: Frame = nil :: any
local currentElevator: Instance? = nil

local function localize(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local kind = prompt:GetAttribute("Park_Prompt")
	if type(kind) == "string" and ACTION_KEYS[kind] then
		prompt.ActionText = Text.Format(ACTION_KEYS[kind])
	end
	if kind == "FastPass" or kind == "Ride" then
		local def = RideDefs.Get(tostring(prompt:GetAttribute("Park_RideId")))
		if def then
			prompt.ObjectText = if Ui.IsKorean() then def.Ko else def.En
		end
	elseif kind == "Snack" then
		local menu = Foods.GetMenu(tostring(prompt:GetAttribute("Park_Menu")))
		if menu then
			prompt.ObjectText = if Ui.IsKorean() then menu.Ko else menu.En
		end
	end
end

local function goFloor(floor: number)
	local model = currentElevator
	elevatorGui.Enabled = false
	if not model then
		return
	end
	local pos = model:GetAttribute("F" .. floor)
	local character = Players.LocalPlayer.Character
	if typeof(pos) ~= "Vector3" or not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	-- 짧게 화면을 하얗게 → 이동 (엘리베이터 탄 느낌)
	local flash = Ui.Frame(
		elevatorGui.Parent :: Instance,
		UDim2.fromScale(1, 1),
		UDim2.fromScale(0, 0),
		Color3.fromRGB(255, 246, 250),
		0
	)
	flash.ZIndex = 100
	character:PivotTo(CFrame.new(pos) * root.CFrame.Rotation)
	task.delay(0.05, function()
		local tween = game:GetService("TweenService"):Create(flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		flash:Destroy()
	end)
end

local function buildElevatorUi()
	elevatorGui = Ui.ScreenGui("ParkElevator", 25)
	elevatorGui.IgnoreGuiInset = true
	elevatorGui.Enabled = false
	local _, body = Ui.Window(elevatorGui, Text.Format("Elevator_Title"), UDim2.fromScale(0.4, 0.56), function()
		elevatorGui.Enabled = false
	end)
	elevatorButtons = Ui.Frame(body, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Ui.Colors.White, 1)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = elevatorButtons
	local b1Colors = { Color3.fromRGB(150, 200, 240), Color3.fromRGB(100, 160, 220) }
	local colors = {
		{ Ui.Colors.Pink, Color3.fromRGB(240, 100, 150) },
		{ Ui.Colors.Sky, Color3.fromRGB(90, 150, 230) },
		{ Ui.Colors.Lavender, Color3.fromRGB(140, 110, 230) },
		{ Ui.Colors.Mint, Color3.fromRGB(80, 180, 150) },
	}
	for f = 4, 0, -1 do
		local b = Ui.Button(
			elevatorButtons,
			Text.Format("Floor_" .. f),
			UDim2.new(1, -10, 0, 42),
			UDim2.new(),
			(if f == 0 then b1Colors else colors[f])[1],
			(if f == 0 then b1Colors else colors[f])[2],
			function()
				goFloor(f)
			end
		)
		b.LayoutOrder = 5 - f
	end
end

function Prompts.Start()
	buildElevatorUi()
	for _, d in workspace:GetDescendants() do
		localize(d)
	end
	workspace.DescendantAdded:Connect(localize)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local kind = prompt:GetAttribute("Park_Prompt")
		if kind == "Wardrobe" then
			Wardrobe.Open("Uniform")
		elseif kind == "Headband" then
			Wardrobe.Open("Headband")
		elseif kind == "Elevator" then
			local model = prompt.Parent and prompt.Parent.Parent
			if model and model:GetAttribute("Park_Elevator") then
				currentElevator = model
				elevatorGui.Enabled = true
				Ui.Pop(elevatorButtons.Parent :: GuiObject)
			end
		end
	end)
end

return Prompts
