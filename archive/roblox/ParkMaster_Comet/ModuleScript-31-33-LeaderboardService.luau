--!strict
--[[
	LeaderboardService — 머리 위/플레이어 목록 leaderstats + 주간 코인 랭킹.

	- leaderstats.Coins: 현재 코인 (플레이어 목록에 표시)
	- 주간 랭킹: "이번 주에 플레이로 번 코인"(Ranked 코인만, Robux 코인 제외)을
	  OrderedDataStore "<WeeklyStoreName>_<주 번호>"에 기록하고, RefreshSeconds마다 상위 목록을 모든 클라이언트에 보낸다.
	- 표시: 맵에 Part를 놓고 태그 "LeaderboardBoard"를 붙이면 클라이언트가 그 Part의 앞면(Front)에 표를 그린다.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Types = require(ReplicatedStorage.Core.Shared.Types)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)

type Entry = { Name: string, Value: number }

local LeaderboardService = {}

local TAG = "Leaderboard"
local SECONDS_PER_WEEK = 604800
local config: Types.CoreConfig = nil :: any
local leaderboardRemote: RemoteEvent = nil :: any
local weeklyStores: { [number]: OrderedDataStore } = {}
local dirty: { [Player]: boolean } = {}
local nameCache: { [number]: string } = {}
local topEntries: { Entry } = {}

local function currentWeek(): number
	return os.time() // SECONDS_PER_WEEK
end

local function getWeeklyStore(week: number): OrderedDataStore?
	local cached = weeklyStores[week]
	if cached then
		return cached
	end
	local suffix = if RunService:IsStudio() then "_STUDIO" else ""
	local name = string.format("%s_%d%s", config.Leaderboard.WeeklyStoreName, week, suffix)
	local ok, err = pcall(function()
		weeklyStores[week] = DataStoreService:GetOrderedDataStore(name)
	end)
	if not ok then
		Log.Warn(TAG, "GetOrderedDataStore('%s') failed: %s", name, tostring(err))
	end
	return weeklyStores[week]
end

local function rollWeek(data: Types.PlayerData)
	local week = currentWeek()
	if data.Weekly.Week ~= week then
		data.Weekly.Week = week
		data.Weekly.Earned = 0
	end
end

local function setLeaderstat(player: Player, coins: number)
	local folder = player:FindFirstChild("leaderstats")
	local value = if folder then folder:FindFirstChild("Coins") else nil
	if value and value:IsA("IntValue") then
		value.Value = coins
	end
end

local function pushWeekly(player: Player)
	if not dirty[player] or DataService.IsMemoryOnly() then
		return
	end
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	local store = getWeeklyStore(data.Weekly.Week)
	if store == nil then
		return
	end
	local value = math.floor(data.Weekly.Earned)
	local ok, err = pcall(function()
		store:SetAsync(tostring(player.UserId), value)
	end)
	if ok then
		dirty[player] = nil
	else
		Log.Warn(TAG, "Weekly SetAsync failed uid=%d err=%s", player.UserId, tostring(err))
	end
end

local function getName(userId: number): string
	local cached = nameCache[userId]
	if cached then
		return cached
	end
	local ok, result = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local name = if ok and type(result) == "string" then result else tostring(userId)
	nameCache[userId] = name
	return name
end

local function refreshTop()
	if DataService.IsMemoryOnly() then
		return
	end
	local store = getWeeklyStore(currentWeek())
	if store == nil then
		return
	end
	local entries: { Entry } = {}
	local ok, err = pcall(function()
		local pages = store:GetSortedAsync(false, config.Leaderboard.TopCount)
		for _, entry in pages:GetCurrentPage() do
			local userId = tonumber(entry.key)
			table.insert(entries, {
				Name = if userId then getName(userId) else tostring(entry.key),
				Value = tonumber(entry.value) or 0,
			})
		end
	end)
	if not ok then
		Log.Warn(TAG, "GetSortedAsync failed: %s", tostring(err))
		return
	end
	topEntries = entries
	leaderboardRemote:FireAllClients(topEntries)
end

local function refreshLoop()
	while true do
		task.wait(config.Leaderboard.RefreshSeconds)
		-- pushWeekly가 yield하는 동안 dirty가 바뀔 수 있으므로 목록을 먼저 복사한다
		local players: { Player } = {}
		for player in dirty do
			table.insert(players, player)
		end
		for _, player in players do
			if player.Parent ~= nil then
				pushWeekly(player)
			end
		end
		refreshTop()
	end
end

function LeaderboardService.Init(coreConfig: Types.CoreConfig)
	config = coreConfig
	leaderboardRemote = Remotes.Event(Remotes.Names.Leaderboard)

	DataService.OnPlayerLoaded(function(player: Player, data: Types.PlayerData)
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		local coins = Instance.new("IntValue")
		coins.Name = "Coins"
		coins.Value = data.Coins
		coins.Parent = folder
		folder.Parent = player

		rollWeek(data)
		leaderboardRemote:FireClient(player, topEntries)
	end)

	CurrencyService.OnChanged(
		function(player: Player, newCoins: number, delta: number, _reason: string, ranked: boolean)
			setLeaderstat(player, newCoins)
			if ranked and delta > 0 then
				local data = DataService.Get(player)
				if data then
					rollWeek(data)
					data.Weekly.Earned += delta
					dirty[player] = true
				end
			end
		end
	)

	DataService.OnPlayerLeaving(function(player: Player)
		pushWeekly(player)
		dirty[player] = nil
	end)

	task.spawn(function()
		task.wait(5) -- 서버 시작 직후 한 번
		refreshTop()
	end)
	task.spawn(refreshLoop)
end

return LeaderboardService
