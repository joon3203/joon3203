--!strict
--[[
	CallService — 핸드폰 전화 (v10, 2026-12-05). 같은 서버에 있는 사람끼리.

	  Net.Request "CallStart", userId   → 상대에게 벨 (20초 안 받으면 부재중)
	  Net.Request "CallAnswer", bool    → 받기/거절
	  Net.Request "CallEnd"             → 끊기
	  S→C Net.Call: { Type = "Ringing"|"Incoming"|"Connected"|"Ended"|"Busy"|"Missed"|"Declined", With = userId, Channel = 이름? }

	통화 중
	  - 둘만 있는 TextChannel(TextChatService)을 만들어 채팅이 상대에게만 간다 (클라이언트가 입력창 대상 채널을 바꿈)
	  - 음성: 이 체험에서 새 오디오 API(VoiceChatService.UseAudioApi)가 켜져 있고 두 사람 다 음성 채팅을 쓰면,
	    각자의 마이크(AudioDeviceInput)를 상대만 듣는 AudioDeviceOutput(Player = 상대)에 연결 → 거리와 상관없이 들림.
	    (음성 채팅은 로블록스 계정 조건이 있어 없는 사람은 채팅만 됨. Studio에서는 시험할 수 없음)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Net = require(ReplicatedStorage.Game.Net)

local CallService = {}

local RING_SECONDS = 20

type Call = {
	a: Player,
	b: Player,
	connected: boolean,
	startedAt: number,
	channel: TextChannel?,
	audio: { Instance },
}

local calls: { [Player]: Call } = {}
local callRemote: RemoteEvent = nil :: any

local function send(player: Player, kind: string, with: Player?, channel: string?)
	if player.Parent then
		callRemote:FireClient(player, {
			Type = kind,
			With = if with then with.UserId else 0,
			Channel = channel,
		})
	end
end

local function other(c: Call, p: Player): Player
	return if c.a == p then c.b else c.a
end

-- 마이크 → 상대만 듣는 출력 (새 오디오 API가 켜져 있을 때만)
local function routeVoice(c: Call)
	local function link(from: Player, to: Player)
		local input = from:FindFirstChildOfClass("AudioDeviceInput")
		if not input then
			return
		end
		local ok, err = pcall(function()
			local out = Instance.new("AudioDeviceOutput")
			out.Name = "ParkCallOut";
			(out :: any).Player = to
			out.Parent = workspace
			local wire = Instance.new("Wire")
			wire.SourceInstance = input
			wire.TargetInstance = out
			wire.Parent = out
			table.insert(c.audio, out)
		end)
		if not ok then
			Log.Warn("Call", "voice route failed: %s", tostring(err))
		end
	end
	link(c.a, c.b)
	link(c.b, c.a)
end

local function finish(c: Call, kindA: string, kindB: string)
	if calls[c.a] == c then
		calls[c.a] = nil
	end
	if calls[c.b] == c then
		calls[c.b] = nil
	end
	for _, inst in c.audio do
		inst:Destroy()
	end
	if c.channel then
		c.channel:Destroy()
	end
	send(c.a, kindA, c.b)
	send(c.b, kindB, c.a)
end

function CallService.Start(caller: Player, userId: any)
	if type(userId) ~= "number" or calls[caller] then
		return
	end
	local target = Players:GetPlayerByUserId(userId)
	if not target or target == caller then
		return
	end
	if calls[target] then
		send(caller, "Busy", target)
		return
	end
	local c: Call = { a = caller, b = target, connected = false, startedAt = os.clock(), channel = nil, audio = {} }
	calls[caller] = c
	calls[target] = c
	send(caller, "Ringing", target)
	send(target, "Incoming", caller)
	task.delay(RING_SECONDS, function()
		if calls[caller] == c and not c.connected then
			finish(c, "Missed", "Missed")
		end
	end)
end

function CallService.Answer(player: Player, accept: any)
	local c = calls[player]
	if not c or c.connected or c.b ~= player then
		return
	end
	if accept ~= true then
		finish(c, "Declined", "Ended")
		return
	end
	c.connected = true
	local ok, err = pcall(function()
		local channel = Instance.new("TextChannel")
		channel.Name = string.format("ParkCall_%d_%d", c.a.UserId, c.b.UserId)
		local folder = TextChatService:FindFirstChild("TextChannels") or TextChatService
		channel.Parent = folder
		channel:AddUserAsync(c.a.UserId)
		channel:AddUserAsync(c.b.UserId)
		c.channel = channel
	end)
	if not ok then
		Log.Warn("Call", "channel failed: %s", tostring(err))
	end
	routeVoice(c)
	local name = if c.channel then c.channel.Name else nil
	send(c.a, "Connected", c.b, name)
	send(c.b, "Connected", c.a, name)
end

function CallService.Hangup(player: Player)
	local c = calls[player]
	if c then
		finish(c, "Ended", "Ended")
	end
end

function CallService.Init()
	callRemote = Remotes.Event(Net.Call)
	Players.PlayerRemoving:Connect(function(player: Player)
		local c = calls[player]
		if c then
			local o = other(c, player)
			finish(c, "Ended", "Ended")
			calls[o] = nil
		end
	end)
end

return CallService
