--!strict
-- v13f: 급행과 선착장 간판을 두 언어로 제공한다.
-- v13e: 급행 표지판을 접속 언어에 맞춘다.
--[[
	Prompts — 맵의 ProximityPrompt(Attribute "Park_Prompt")를 번역하고, 눌렀을 때 창을 연다.
	  "Wardrobe" → 옷장(교복 탭), "Headband" → 옷장(머리띠 탭), "ElevCall" → 엘리베이터 호출 (v11: 층은 칸 안 버튼판에서 직접 누름)

	엘리베이터 (v10): 층을 고르면 서버에 호출(Net.Request "Elevator") — 칸이 와서 문이 열리면 타고 같이 움직인다.
	순간이동은 하지 않는다 (ElevatorService / ElevatorClient).
]]

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Foods = require(ReplicatedStorage.Game.Foods)
local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)
local Wardrobe = require(script.Parent.Wardrobe)

local Prompts = {}

local ACTION_KEYS: { [string]: string } = {
	Wardrobe = "Prompt_Wardrobe",
	Headband = "Prompt_Headband",
	Elevator = "Elevator_Prompt",
	ElevCall = "Elevator_Call",
	Ride = "Prompt_Ride",
	Snack = "Prompt_Snack",
	Bumper = "Prompt_Bumper",
	Karaoke = "Prompt_Karaoke",
	Echo = "Echo", Orbit = "Orbit",
	Song3 = "Song3", Song4 = "Song4", Song5 = "Song5", Song6 = "Song6",
	Song1 = "Song1", Song2 = "Song2", SingStop = "SingStop",
	Topic = "Prompt_Topic",
	Photo = "Prompt_Photo",
	Claw = "Prompt_Claw",
	IceLap = "IceLap", DanceStart = "DanceStart", Chords = "Chords",
	Relic = "CryptTake", Escape = "CryptCheck",
	FastPass = "Prompt_FastPass",
	Staff = "Prompt_Staff",
}

local function localize(prompt: Instance)
	-- v13e: 스트리밍 중 표지판이 프롬프트보다 늦게 오는 경우도 처리한다.
	if prompt:IsA("TextLabel") and (prompt.Name=="CryptEntry" or prompt.Name=="CryptExit" or prompt.Name=="ExpressDrop" or prompt.Name=="ExpressGate" or prompt.Name=="Wheel_Name") then
		prompt.Text = Text.Format(prompt.Name)
	end
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local kind = prompt:GetAttribute("Park_Prompt")
	if type(kind) == "string" and ACTION_KEYS[kind] then
		prompt.ActionText = Text.Format(ACTION_KEYS[kind])
	end
	if kind == "ExpressGate" or kind == "ExpressDrop" or kind == "Wheel_Name" then
		prompt.ActionText = Text.Format("ExpressTravel")
		prompt.ObjectText = Text.Format(kind)
		local board = prompt.Parent
		local label = board and board:FindFirstChildWhichIsA("TextLabel",true)
		if label then label.Text = prompt.ObjectText end
	elseif kind == "FastPass" or kind == "Ride" then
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

function Prompts.Start()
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
		elseif kind == "ElevCall" then
			-- v11: 문 옆 호출 버튼 → 칸이 이 층으로 옴. 문이 열리면 들어가서 안쪽 버튼판에서 층을 누른다
			Store.Send("ElevatorCall", prompt:GetAttribute("Park_ElevIndex"), prompt:GetAttribute("Park_ElevFloor"))
			Ui.Toast(Text.Format("Elevator_Called"), Ui.Colors.Sky)
		end
	end)
end

return Prompts
