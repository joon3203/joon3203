--!strict
--[[
	DailyRewardService — 일일 보상 + 연속 출석.

	- 날짜 기준: 서버 UTC 날짜 (os.time() // 86400). 한국 시간 오전 9시에 날짜가 바뀐다.
	- 어제 받았으면 연속 +1, 하루라도 건너뛰면 1일차부터 다시.
	- 보상표 Config.Core.Daily.Rewards = { 50, 75, ... } 길이만큼 돌고 다시 1일차.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Types = require(ReplicatedStorage.Core.Shared.Types)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local RemoteGuard = require(script.Parent.RemoteGuard)

local DailyRewardService = {}

local TAG = "Daily"
local config: Types.CoreConfig = nil :: any

local function today(): number
	return os.time() // 86400
end

local function canClaim(data: Types.PlayerData): boolean
	return data.Daily.LastClaimDay ~= today()
end

local function nextStreak(data: Types.PlayerData): number
	local streak = if data.Daily.LastClaimDay == today() - 1 then data.Daily.Streak + 1 else 1
	if streak > #config.Daily.Rewards then
		streak = 1
	end
	return streak
end

local function onClaim(player: Player)
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	if not canClaim(data) then
		DataService.Notify(player, "Core.Daily.AlreadyClaimed")
		return
	end
	local streak = nextStreak(data)
	local reward = config.Daily.Rewards[streak]
	data.Daily.LastClaimDay = today()
	data.Daily.Streak = streak
	Log.Info(TAG, "uid=%d claimed day %d reward %d", player.UserId, streak, reward)
	-- Add 안에서 SendState를 하므로 Daily 값을 먼저 바꿔 둔다
	CurrencyService.Add(player, reward, "Daily", { Boostable = false, Ranked = false })
	DataService.Notify(player, "Core.Daily.Claimed", { day = streak, amount = reward })
end

function DailyRewardService.Init(coreConfig: Types.CoreConfig)
	config = coreConfig
	if #config.Daily.Rewards == 0 then
		Log.Error(TAG, "Config.Core.Daily.Rewards is empty")
	end
	RemoteGuard.OnEvent(Remotes.Event(Remotes.Names.DailyClaim), onClaim)

	DataService.AddStateField("Daily", function(player: Player): any
		local data = DataService.Get(player)
		if data == nil then
			return nil
		end
		local streak = nextStreak(data)
		return {
			CanClaim = canClaim(data),
			Streak = data.Daily.Streak,
			NextReward = config.Daily.Rewards[streak] or 0,
		}
	end)
end

return DailyRewardService
