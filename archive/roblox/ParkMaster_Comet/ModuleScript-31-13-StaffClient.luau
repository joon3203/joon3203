--!strict
--[[
	StaffClient — 다람쥐 크루 이름표 + 말풍선 (Shared/Staff).
	  이름표: "🐿️ 코코 · CREW" (머리 위)
	  [말 걸기]를 누르면 그 크루의 안내 줄을 차례로, 근처(28스터드)에 있으면 가끔 혼잣말.
	말풍선은 이 화면에만 보인다 (서버는 손 흔들기만).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Staff = require(ReplicatedStorage.Game.Staff)
local Ui = require(script.Parent.Ui)

local StaffClient = {}

local NEAR = 28
local crewById: { [string]: Staff.Crew } = {}
for _, c in Staff.List do
	crewById[c.Id] = c
end

type View = { model: Model, head: BasePart, bubble: BillboardGui, label: TextLabel, nextLine: number, token: number }
local views: { [Model]: View } = {}

local function line(crew: Staff.Crew, i: number): string
	local l = crew.Lines[(i - 1) % #crew.Lines + 1]
	return if Ui.IsKorean() then l.Ko else l.En
end

local function say(v: View, text: string)
	v.token += 1
	local token = v.token
	v.label.Text = text
	v.bubble.Enabled = true
	local frame = v.label.Parent :: Frame
	local scale = frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = frame
	scale.Scale = 0.6
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	task.delay(3.6, function()
		if v.token == token then
			v.bubble.Enabled = false
		end
	end)
end

local function attach(model: Model)
	if views[model] then
		return
	end
	local id = model:GetAttribute("Park_Staff")
	local crew = if type(id) == "string" then crewById[id] else nil
	local head = model:FindFirstChild("Head")
	if not crew or not head or not head:IsA("BasePart") then
		return
	end
	-- 이름표
	local tag = Instance.new("BillboardGui")
	tag.Name = "CrewTag"
	tag.Size = UDim2.fromOffset(150, 30)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
	tag.MaxDistance = 70
	tag.AlwaysOnTop = false
	tag.LightInfluence = 0
	tag.Parent = head
	local pill = Ui.Frame(tag, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(255, 244, 232))
	Ui.Corner(pill, 0.5, 0)
	Ui.Stroke(pill, Color3.fromRGB(196, 120, 70), 2)
	Ui.Text(
		pill,
		"🐿️ " .. (if Ui.IsKorean() then crew.Ko else crew.En) .. " · CREW",
		UDim2.fromScale(0.9, 0.8),
		UDim2.fromScale(0.05, 0.1),
		{ Font = Ui.FontBold, Color = Color3.fromRGB(150, 80, 40) }
	)
	-- 말풍선
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "CrewBubble"
	bubble.Size = UDim2.fromOffset(240, 64)
	bubble.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0)
	bubble.MaxDistance = 60
	bubble.LightInfluence = 0
	bubble.Enabled = false
	bubble.Parent = head
	local frame = Ui.Frame(bubble, UDim2.fromScale(1, 0.82), UDim2.new(), Color3.fromRGB(255, 255, 255))
	Ui.Corner(frame, 0, 18)
	Ui.Stroke(frame, Color3.fromRGB(255, 170, 200), 2.5)
	local label = Ui.Text(frame, "", UDim2.fromScale(0.9, 0.76), UDim2.fromScale(0.05, 0.12), {
		Font = Ui.FontBold,
		Color = Color3.fromRGB(90, 60, 80),
	})
	local tail = Ui.Frame(bubble, UDim2.fromOffset(14, 14), UDim2.new(0.5, -7, 0.82, -8), Color3.fromRGB(255, 255, 255))
	tail.Rotation = 45
	views[model] = {
		model = model,
		head = head,
		bubble = bubble,
		label = label,
		nextLine = 1,
		token = 0,
	}
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			views[model] = nil
		end
	end)
end

local function scan()
	local folder = workspace:FindFirstChild("ParkCrew")
	if not folder then
		return
	end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") then
			attach(m)
		end
	end
end

function StaffClient.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt:GetAttribute("Park_Prompt") ~= "Staff" then
			return
		end
		local model = prompt:FindFirstAncestorOfClass("Model")
		local v = model and views[model]
		local crew = crewById[tostring(prompt:GetAttribute("Park_Staff"))]
		if v and crew then
			say(v, line(crew, v.nextLine))
			v.nextLine += 1
		end
	end)
	task.spawn(function()
		while true do
			scan()
			-- 근처 크루 혼잣말 (가끔, 한 번에 한 명)
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				for model, v in views do
					local crew = crewById[tostring(model:GetAttribute("Park_Staff"))]
					if crew and not v.bubble.Enabled and (v.head.Position - root.Position).Magnitude < NEAR then
						if math.random() < 0.35 then
							say(v, line(crew, math.random(1, #crew.Lines)))
							break
						end
					end
				end
			end
			task.wait(4)
		end
	end)
end

return StaffClient
