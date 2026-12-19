--!strict
--[[
	CurrencyService — 코인을 바꾸는 유일한 통로.

	CurrencyService.Add(player, 50, "RoundReward", { Boostable = true })
	CurrencyService.TrySpend(player, 100, "Shop:hat_red")  -- 잔액이 부족하면 false

	Options:
		Boostable = true  → 코인 2배 패스, 부스트 같은 보너스를 적용 (게임 플레이 보상에만 사용)
		Ranked = false    → 주간 리더보드에 포함하지 않음 (Robux로 산 코인, 일일 보상 등)
	reason은 로그에 남는다. 어디서 코인이 늘었는지 추적할 때 쓴다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Types = require(ReplicatedStorage.Core.Shared.Types)
local DataService = require(script.Parent.DataService)

export type AddOptions = { Boostable: boolean?, Ranked: boolean? }
export type ChangedCallback = (player: Player, newCoins: number, delta: number, reason: string, ranked: boolean) -> ()

local CurrencyService = {}

local TAG = "Currency"
local config: Types.CoreConfig = nil :: any
local bonusSources: { (Player) -> number } = {}
local changedCallbacks: { ChangedCallback } = {}

function CurrencyService.Init(coreConfig: Types.CoreConfig)
	config = coreConfig
end

-- 보너스 공급원 등록. 함수는 추가 비율을 반환한다 (1.0 = +100%)
function CurrencyService.AddBonusSource(source: (Player) -> number)
	table.insert(bonusSources, source)
end

-- 최종 배율 = 1 + 모든 보너스의 합
function CurrencyService.GetMultiplier(player: Player): number
	local multiplier = 1
	for _, source in bonusSources do
		local ok, bonus = pcall(source, player)
		if ok and type(bonus) == "number" and bonus == bonus then
			multiplier += bonus
		end
	end
	return multiplier
end

function CurrencyService.OnChanged(callback: ChangedCallback)
	table.insert(changedCallbacks, callback)
end

local function fireChanged(player: Player, newCoins: number, delta: number, reason: string, ranked: boolean)
	for _, callback in changedCallbacks do
		-- (:: any) 반환값이 없는 함수라도 실패하면 pcall이 에러 메시지를 두 번째 값으로 준다. 타입 검사기에 그걸 알려 주는 표시
		local ok, err = pcall(callback :: any, player, newCoins, delta, reason, ranked)
		if not ok then
			Log.Error(TAG, "OnChanged callback error: %s", tostring(err))
		end
	end
end

function CurrencyService.Get(player: Player): number
	local data = DataService.Get(player)
	return if data then data.Coins else 0
end

-- 실제로 더해진 양을 반환한다 (보너스 적용, 상한 반영 후)
function CurrencyService.Add(player: Player, amount: number, reason: string, options: AddOptions?): number
	if amount ~= amount or amount <= 0 or amount == math.huge then
		Log.Warn(TAG, "Bad Add amount=%s reason=%s", tostring(amount), reason)
		return 0
	end
	local data = DataService.Get(player)
	if data == nil then
		Log.Warn(TAG, "Add before data loaded uid=%d reason=%s", player.UserId, reason)
		return 0
	end
	local opts: AddOptions = options or {}
	local final = amount
	if opts.Boostable then
		final = amount * CurrencyService.GetMultiplier(player)
	end
	final = math.floor(final)

	local before = data.Coins
	data.Coins = math.min(config.Currency.MaxCoins, before + final)
	local delta = data.Coins - before
	data.Stats.TotalCoinsEarned += delta

	Log.Info(TAG, "uid=%d +%d (%s) -> %d", player.UserId, delta, reason, data.Coins)
	fireChanged(player, data.Coins, delta, reason, opts.Ranked ~= false)
	DataService.SendState(player)
	return delta
end

function CurrencyService.TrySpend(player: Player, amount: number, reason: string): boolean
	if amount ~= amount or amount <= 0 or amount % 1 ~= 0 then
		Log.Warn(TAG, "Bad Spend amount=%s reason=%s", tostring(amount), reason)
		return false
	end
	local data = DataService.Get(player)
	if data == nil or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	Log.Info(TAG, "uid=%d -%d (%s) -> %d", player.UserId, amount, reason, data.Coins)
	fireChanged(player, data.Coins, -amount, reason, false)
	DataService.SendState(player)
	return true
end

return CurrencyService
