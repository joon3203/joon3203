--!strict
--[[
	VenueService — 공간 상호작용 (서버).

	노래방 (Park_Prompt = "Karaoke", Park_Room = 방 Id)
	  비어 있는 방의 마이크를 누르면 그 사람이 "노래 중" (최대 KaraokeSeconds초). 다시 누르거나 방에서 멀어지면 끝.
	  방 상태는 workspace.ParkVenues.Karaoke Attribute "<방 Id>" = 부르는 사람 DisplayName ("" = 비어 있음)
	  부르는 사람 Player Attribute Park_Singing = 방 Id (이름표에 🎤)
	  음악: 로블록스 라이선스 음원 Id를 Config.Game.Karaoke.Tracks에 넣으면 방에서 재생 (지금은 비어 있음 = 무음, 보이스챗으로 직접 노래)
	대화 주제 (Park_Prompt = "Topic", Park_TableId)
	  누르면 그 탁자 주제가 무작위로 바뀜 → workspace.ParkVenues.Topics Attribute "<탁자 Id>" = 주제 번호 (Strings "Topic_<번호>")
	인형뽑기 (Park_Prompt = "Claw", Park_ClawId)
	  서버가 확률로 성공 판정 → 성공하면 인형 Tool 지급. workspace.ParkVenues.Claws Attribute "<기계 Id>" = "시각:성공여부" (클라이언트가 집게 연출)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Config = require(ReplicatedStorage.Game.Config)
local Net = require(ReplicatedStorage.Game.Net)

local VenueService = {}

local cfg = Config.Game.Venues
local karaokeFolder: Configuration = nil :: any
local topicFolder: Configuration = nil :: any
local clawFolder: Configuration = nil :: any
local notifyRemote: RemoteEvent = nil :: any

type Singing = { player: Player, room: string, startedAt: number, micAt: Vector3 }
local singing: { [string]: Singing } = {}
local lastTopic: { [number]: number } = {}
local lastClaw: { [Player]: number } = {}

local function folder(name: string): Configuration
	local f = Instance.new("Configuration")
	f.Name = name
	return f
end

local function stopSinging(room: string)
	local s = singing[room]
	if not s then
		return
	end
	singing[room] = nil
	karaokeFolder:SetAttribute(room, "")
	if s.player.Parent then
		s.player:SetAttribute("Park_Singing", nil)
	end
end

local function rootPos(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function onKaraoke(prompt: ProximityPrompt, player: Player)
	local room = prompt:GetAttribute("Park_Room")
	if type(room) ~= "string" then
		return
	end
	local current = singing[room]
	if current and current.player == player then
		stopSinging(room)
		return
	end
	if current then
		notifyRemote:FireClient(player, "Karaoke_Busy", { name = current.player.DisplayName })
		return
	end
	-- 다른 방에서 부르던 중이면 그 방은 끝
	local other = player:GetAttribute("Park_Singing")
	if type(other) == "string" then
		stopSinging(other)
	end
	local anchor = prompt.Parent
	local micAt = if anchor and anchor:IsA("BasePart") then anchor.Position else Vector3.zero
	singing[room] = { player = player, room = room, startedAt = os.clock(), micAt = micAt }
	karaokeFolder:SetAttribute(room, player.DisplayName)
	player:SetAttribute("Park_Singing", room)
	notifyRemote:FireClient(player, "Karaoke_Start")
end

local TOPIC_COUNT = 24

local function onTopic(prompt: ProximityPrompt, _player: Player)
	local id = prompt:GetAttribute("Park_TableId")
	if type(id) ~= "number" then
		return
	end
	local now = os.clock()
	if lastTopic[id] and now - lastTopic[id] < 3 then
		return
	end
	lastTopic[id] = now
	local current = topicFolder:GetAttribute(tostring(id))
	local pick = math.random(1, TOPIC_COUNT)
	if pick == current then
		pick = pick % TOPIC_COUNT + 1
	end
	topicFolder:SetAttribute(tostring(id), pick)
end

local function plushTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Plush"
	tool.CanBeDropped = false
	tool:SetAttribute("Park_SnackTool", true)
	local color = Color3.fromHSV(math.random(), 0.35, 1)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Shape = Enum.PartType.Ball
	handle.Size = Vector3.new(1.6, 1.6, 1.6)
	handle.Color = color
	handle.Material = Enum.Material.Fabric
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	local function piece(name: string, size: Vector3, offset: CFrame)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Ball
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Fabric
		p.CanCollide = false
		p.Massless = true
		p.CFrame = handle.CFrame * offset
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		p.Parent = tool
	end
	piece("Head", Vector3.new(1.3, 1.3, 1.3), CFrame.new(0, 1.2, 0))
	piece("EarL", Vector3.new(0.5, 0.5, 0.4), CFrame.new(-0.45, 1.8, 0))
	piece("EarR", Vector3.new(0.5, 0.5, 0.4), CFrame.new(0.45, 1.8, 0))
	tool.Grip = CFrame.new(0, -0.3, 0)
	return tool
end

local function onClaw(prompt: ProximityPrompt, player: Player)
	local id = prompt:GetAttribute("Park_ClawId")
	if type(id) ~= "number" then
		return
	end
	local now = os.clock()
	if lastClaw[player] and now - lastClaw[player] < cfg.ClawCooldown then
		notifyRemote:FireClient(player, "Notify_TooFast")
		return
	end
	lastClaw[player] = now
	local win = math.random() < cfg.ClawWinChance
	clawFolder:SetAttribute(
		tostring(id),
		string.format("%.2f:%s", workspace:GetServerTimeNow(), if win then "1" else "0")
	)
	task.delay(2.2, function()
		if not player.Parent then
			return
		end
		if win then
			local backpack = player:FindFirstChildOfClass("Backpack")
			local plushCount = 0
			if backpack then
				for _, t in backpack:GetChildren() do
					if t.Name == "Plush" then
						plushCount += 1
					end
				end
			end
			if backpack and plushCount < 3 then
				plushTool().Parent = backpack
			end
			notifyRemote:FireClient(player, "Claw_Win")
		else
			notifyRemote:FireClient(player, "Claw_Lose")
		end
	end)
end

function VenueService.OnPrompt(prompt: ProximityPrompt, player: Player)
	local kind = prompt:GetAttribute("Park_Prompt")
	if kind == "Karaoke" then
		onKaraoke(prompt, player)
	elseif kind == "Topic" then
		onTopic(prompt, player)
	elseif kind == "Claw" then
		onClaw(prompt, player)
	end
end

function VenueService.Init()
	notifyRemote = Remotes.Event(Net.Notify)
	local root = Instance.new("Folder")
	root.Name = "ParkVenues"
	karaokeFolder = folder("Karaoke")
	topicFolder = folder("Topics")
	clawFolder = folder("Claws")
	karaokeFolder.Parent = root
	topicFolder.Parent = root
	clawFolder.Parent = root
	root.Parent = workspace
	game:GetService("ProximityPromptService").PromptTriggered:Connect(VenueService.OnPrompt)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastClaw[player] = nil
		for room, s in singing do
			if s.player == player then
				stopSinging(room)
			end
		end
	end)
	-- 시간 초과·방 이탈 정리
	task.spawn(function()
		while true do
			task.wait(1)
			for room, s in singing do
				local pos = rootPos(s.player)
				if
					not pos
					or (pos - s.micAt).Magnitude > cfg.KaraokeLeaveDistance
					or os.clock() - s.startedAt > cfg.KaraokeSeconds
				then
					stopSinging(room)
				end
			end
		end
	end)
end

return VenueService
