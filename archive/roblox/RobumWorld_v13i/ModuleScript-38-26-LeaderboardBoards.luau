--!strict
--[[
	LeaderboardBoards — 태그 "LeaderboardBoard"가 붙은 Part의 앞면(Front)에 주간 랭킹 표를 그린다.

	- 표는 클라이언트마다 따로 그리므로 각자 자기 언어로 보인다.
	- StreamingEnabled에서 Part가 스트리밍되어 들어오고 나갈 때를 태그 신호로 처리한다.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Remotes = require(script.Parent.Parent.Shared.Remotes)
local Text = require(script.Parent.Parent.Shared.Text)

type Entry = { Name: string, Value: number }

local LeaderboardBoards = {}

local TAG_NAME = "LeaderboardBoard"
local entries: { Entry } = {}
local guis: { [Instance]: SurfaceGui } = {}

local function addRow(parent: Instance, text: string, order: number, heightScale: number)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, heightScale)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = text
	label.LayoutOrder = order
	label.Parent = parent
end

local function render(gui: SurfaceGui)
	gui:ClearAllChildren()
	local background = Instance.new("Frame")
	background.Size = UDim2.fromScale(1, 1)
	background.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	background.BorderSizePixel = 0
	background.Parent = gui

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.04, 0)
	padding.PaddingLeft = UDim.new(0.05, 0)
	padding.PaddingRight = UDim.new(0.05, 0)
	padding.Parent = background

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = background

	addRow(background, Text.Format("Core.Leaderboard.Title"), 0, 0.12)
	if #entries == 0 then
		addRow(background, Text.Format("Core.Leaderboard.Empty"), 1, 0.08)
		return
	end
	for rank, entry in entries do
		local line = Text.Format("Core.Leaderboard.Row", {
			rank = rank,
			name = entry.Name,
			value = Text.Number(entry.Value),
		})
		addRow(background, line, rank, 0.08)
	end
end

local function attach(instance: Instance)
	if not instance:IsA("BasePart") or guis[instance] then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LeaderboardGui"
	gui.Adornee = instance
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	guis[instance] = gui
	render(gui)
end

local function detach(instance: Instance)
	local gui = guis[instance]
	if gui then
		gui:Destroy()
		guis[instance] = nil
	end
end

function LeaderboardBoards.Start()
	for _, instance in CollectionService:GetTagged(TAG_NAME) do
		attach(instance)
	end
	CollectionService:GetInstanceAddedSignal(TAG_NAME):Connect(attach)
	CollectionService:GetInstanceRemovedSignal(TAG_NAME):Connect(detach)

	Remotes.Event(Remotes.Names.Leaderboard).OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		local clean: { Entry } = {}
		for _, item in data do
			if typeof(item) == "table" and typeof(item.Name) == "string" and typeof(item.Value) == "number" then
				table.insert(clean, { Name = item.Name, Value = item.Value })
			end
		end
		entries = clean
		for _, gui in guis do
			render(gui)
		end
	end)
end

return LeaderboardBoards
