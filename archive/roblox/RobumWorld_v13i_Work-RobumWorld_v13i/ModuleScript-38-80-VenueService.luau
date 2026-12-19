--!strict
--[[
	VenueService — 공간 상호작용 (서버).

	노래방 (Park_Prompt = "Karaoke", Park_Room = 방 Id)
	  비어 있는 방의 마이크를 누르면 그 사람이 "노래 중" (최대 KaraokeSeconds초). 다시 누르거나 방에서 멀어지면 끝.
	  방 상태는 workspace.ParkVenues.Karaoke Attribute "<방 Id>" = 부르는 사람 DisplayName ("" = 비어 있음)
	  부르는 사람 Player Attribute Park_Singing = 방 Id (이름표에 🎤)
	  음악은 Shared/Config의 Scores로 동기화한다.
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

type Singing = { player: Player, room: string, startedAt: number, micAt: Vector3, audio: { Instance } }
local singing: { [string]: Singing } = {}
local lastTopic: { [number]: number } = {}
local lastClaw: { [Player]: number } = {}

local function folder(name: string): Configuration
	local f = Instance.new("Configuration")
	f.Name = name
	return f
end

-- v10: 진짜 마이크 — 부르는 사람의 마이크(AudioDeviceInput, 새 오디오 API)를 방 스피커로 크게 내보낸다.
--   마이크 → AudioFader(볼륨 ×MicGain) → AudioReverb(노래방 울림) → 스피커 AudioEmitter (멀리까지 들리게 거리 감쇠 완만)
--   VoiceChatService.UseAudioApi가 켜져 있고 그 사람이 음성 채팅을 쓸 때만 동작 (아니면 안내 알림). Studio에서는 소리를 시험할 수 없음
local function routeMic(s: Singing): boolean
	local input = s.player:FindFirstChildOfClass("AudioDeviceInput")
	if not input then
		return false
	end
	local ok, err = pcall(function()
		local speaker = Instance.new("Part")
		speaker.Name = "KaraokeSpeaker_" .. s.room
		speaker.Anchored = true
		speaker.CanCollide = false
		speaker.CanQuery = false
		speaker.Transparency = 1
		speaker.Size = Vector3.one
		speaker.Position = s.micAt + Vector3.new(0, 6, 0)
		speaker.Parent = workspace
		table.insert(s.audio, speaker)
		local fader = Instance.new("AudioFader")
		fader.Volume = cfg.MicGain or 3
		fader.Parent = speaker
		local reverb = Instance.new("AudioReverb")
		reverb.Parent = speaker
		pcall(function()
			(reverb :: any).WetLevel = -8;
			(reverb :: any).DecayTime = 1.2
		end)
		local emitter = Instance.new("AudioEmitter")
		emitter.Parent = speaker
		pcall(function()
			emitter:SetDistanceAttenuation({ [0] = 1, [7] = 0.85, [13] = 0.28, [18] = 0 })
		end)
		local function wire(a: Instance, b: Instance)
			local w = Instance.new("Wire")
			w.SourceInstance = a
			w.TargetInstance = b
			w.Parent = speaker
		end
		wire(input, fader)
		wire(fader, reverb)
		wire(reverb, emitter)
	end)
	if not ok then
		warn("[Venue] mic route failed: " .. tostring(err))
		return false
	end
	return true
end

local function stopSinging(room: string)
	local s = singing[room]
	if not s then
		return
	end
	singing[room] = nil
	for _, inst in s.audio do
		inst:Destroy()
	end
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
	local s: Singing = { player = player, room = room, startedAt = os.clock(), micAt = micAt, audio = {} }
	singing[room] = s
	karaokeFolder:SetAttribute(room, player.DisplayName)
	player:SetAttribute("Park_Singing", room)
	notifyRemote:FireClient(player, if routeMic(s) then "Karaoke_Start" else "Karaoke_NoVoice")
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

-- v13h: 방별 반주와 마이크 소유권을 분리해 보이스챗 없이도 같이 부른다.
-- v13i: 서버가 현재 곡과 다음 한 곡의 소유권, 시각을 관리한다.
type Session = {host: Player, finish: number, nextHost: Player?, nextId: number?}
local sessions: {[string]: Session} = {}
local function inside(player: Player, room: string): boolean
	local p = rootPos(player)
	local k = tonumber(string.match(room, "^B1%-([1-5])$"))
	if not p or not k then return false end
	local y = p.Y - Config.Game.Map.Dome.B1Y
	return y > 0 and y < 14 and p.Z < -82 and p.Z > -102 and math.abs(p.X - (k - 3) * 24) < 10
end

local function clearSong(room: string)
	sessions[room] = nil
	karaokeFolder:SetAttribute(room .. "_Next", nil)
	karaokeFolder:SetAttribute(room .. "_Track", nil)
	karaokeFolder:SetAttribute(room .. "_Epoch", nil)
end

local function beginSong(room: string, player: Player, id: number)
	local score = Config.Game.Scores[id]
	if not score then return end
	local epoch = workspace:GetServerTimeNow()+3
	sessions[room] = {host=player,finish=epoch+score.Seconds}
	karaokeFolder:SetAttribute(room .. "_Epoch",epoch)
	karaokeFolder:SetAttribute(room .. "_Track",id)
end

local function advance(room: string, state: Session)
	local who, id = state.nextHost, state.nextId
	clearSong(room)
	if who and id and inside(who,room) then beginSong(room,who,id) end
end

local function choose(player: Player, room: string, id: number)
	if not inside(player,room) then return end
	local state = sessions[room]
	if id == 0 then
		if state and state.host == player then
			advance(room,state)
		elseif state then
			notifyRemote:FireClient(player,"SingWait")
		end
		return
	end
	if not Config.Game.Scores[id] then return end
	if not state then
		beginSong(room,player,id)
	elseif state.nextHost then
		notifyRemote:FireClient(player,"FullQueue")
	else
		state.nextHost, state.nextId = player,id
		karaokeFolder:SetAttribute(room .. "_Next",id)
		notifyRemote:FireClient(player,"Queued")
	end
end

function VenueService.OnPrompt(prompt: ProximityPrompt, player: Player)
	local kind = prompt:GetAttribute("Park_Prompt")
	if kind == "Karaoke" or (type(kind) == "string" and kind:match("^Song[1-6]$")) or kind == "SingStop" then
		local part = prompt.Parent
		local pos = rootPos(player)
		local room = prompt:GetAttribute("Park_Room")
		if not part or not part:IsA("BasePart") or not pos or type(room) ~= "string" then return end
		if (part.Position - pos).Magnitude > prompt.MaxActivationDistance + 1 then return end
		if room:sub(1, 3) == "B1-" and not inside(player, room) then return end
		if kind ~= "Karaoke" then choose(player, room, tonumber(kind:sub(-1)) or 0) return end
		onKaraoke(prompt, player)
	elseif kind == "Topic" then
		onTopic(prompt, player)
	elseif kind == "Claw" then
		onClaw(prompt, player)
	end
end

function VenueService.Init()
	notifyRemote = Remotes.Event(Net.Notify)
	local root = workspace:FindFirstChild("ParkVenues") or Instance.new("Folder")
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
	-- v13h: 밟기만 해도 음성이 송출되는 문제를 없애고 이탈·시간 제한만 검사한다.
	task.spawn(function()
		while task.wait(0.25) do
			for room, st in singing do
				local pos = rootPos(st.player)
				if not pos or (pos - st.micAt).Magnitude > 8 or os.clock() - st.startedAt > cfg.KaraokeSeconds
					or (room:sub(1, 3) == "B1-" and not inside(st.player, room)) then
					stopSinging(room)
				end
			end
			for room, state in sessions do
				local queued = state.nextHost
				if queued and not inside(queued,room) then
					state.nextHost, state.nextId = nil,nil
					karaokeFolder:SetAttribute(room .. "_Next",nil)
				end
				if workspace:GetServerTimeNow() >= state.finish or not inside(state.host, room) then advance(room,state) end
			end
		end
	end)
end

return VenueService
