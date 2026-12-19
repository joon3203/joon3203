--!strict
--[[
	MonetizationService — 게임패스(영구) + 개발자 상품(소모성).

	ID 설정 위치: games/<게임>/src/Shared/Config.luau 의 Core.Monetization
		GamePasses = { DoubleCoins = { Id = 0, CoinBonus = 1.0 } }
		Products   = { CoinsSmall = { Id = 0, Kind = "Coins", Amount = 500 } }
	Id = 0이면 "아직 안 만든 상품"으로 보고 경고를 남기며, 클라이언트는 버튼을 숨긴다.

	개발자 상품 Kind:
		"Coins"  → Amount만큼 코인 (리더보드 제외)
		"Item"   → ItemId를 인벤토리에 영구 지급 (유료 스킨)
		"Boost"  → BoostId 부스트를 Minutes분 연장 (Config.Core.Boosts의 CoinBonus 적용)
		"Custom" → 게임이 RegisterCustomHandler로 직접 처리 (예: 게임 B 출신 변경권)

	중복 지급 방지: 처리한 PurchaseId를 플레이어 데이터(Receipts)에 같이 저장한다.
	지급과 영수증이 같은 데이터에 같이 저장되므로, 서버가 중간에 죽어도
	"돈은 냈는데 못 받음" 또는 "두 번 받음"이 생기지 않는다.
	ProcessReceipt는 게임 전체에서 딱 한 곳(여기)에서만 설정해야 한다.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Types = require(ReplicatedStorage.Core.Shared.Types)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local ShopService = require(script.Parent.ShopService)

export type CustomHandler = (player: Player, data: Types.PlayerData) -> boolean

local MonetizationService = {}

local TAG = "Monetization"
local config: Types.CoreConfig = nil :: any
local ownedPasses: { [Player]: { [string]: boolean } } = {}
local passKeyById: { [number]: string } = {}
local productKeyById: { [number]: string } = {}
local customHandlers: { [string]: CustomHandler } = {}

local function refreshPasses(player: Player)
	local owned: { [string]: boolean } = {}
	for key, def in config.Monetization.GamePasses do
		if def.Id ~= 0 then
			local ok, result = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, def.Id)
			end)
			if ok then
				owned[key] = result == true
			else
				Log.Warn(
					TAG,
					"UserOwnsGamePassAsync failed uid=%d pass=%s err=%s",
					player.UserId,
					key,
					tostring(result)
				)
			end
		end
	end
	if player.Parent ~= nil then
		ownedPasses[player] = owned
		DataService.SendState(player)
	end
end

local function coinBonus(player: Player): number
	local bonus = 0
	local owned = ownedPasses[player]
	if owned then
		for key, isOwned in owned do
			local def = config.Monetization.GamePasses[key]
			if isOwned and def then
				bonus += def.CoinBonus
			end
		end
	end
	local data = DataService.Get(player)
	if data then
		local now = os.time()
		for boostId, expiresAt in data.Boosts do
			local def = config.Boosts[boostId]
			if def and expiresAt > now then
				bonus += def.CoinBonus
			end
		end
	end
	return bonus
end

local function grant(player: Player, data: Types.PlayerData, key: string, def: Types.ProductDef): boolean
	if def.Kind == "Coins" then
		local amount = def.Amount
		if amount == nil then
			return false
		end
		CurrencyService.Add(player, amount, "Product:" .. key, { Boostable = false, Ranked = false })
		return true
	elseif def.Kind == "Item" then
		local itemId = def.ItemId
		if itemId == nil then
			return false
		end
		if data.Inventory[itemId] then
			Log.Warn(TAG, "uid=%d bought already-owned item %s (client should hide the button)", player.UserId, itemId)
		end
		return ShopService.Grant(player, itemId)
	elseif def.Kind == "Boost" then
		local boostId = def.BoostId
		local minutes = def.Minutes
		if boostId == nil or minutes == nil then
			return false
		end
		local now = os.time()
		local current = data.Boosts[boostId] or 0
		data.Boosts[boostId] = math.max(current, now) + minutes * 60
		return true
	elseif def.Kind == "Custom" then
		local handler = customHandlers[key]
		if handler == nil then
			Log.Error(TAG, "No custom handler registered for product %s", key)
			return false
		end
		return handler(player, data)
	end
	Log.Error(TAG, "Unknown product Kind '%s' for %s", def.Kind, key)
	return false
end

local function processReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet
	local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted

	local userId = tonumber(receiptInfo.PlayerId)
	local productId = tonumber(receiptInfo.ProductId)
	local purchaseId = tostring(receiptInfo.PurchaseId)

	local player = if userId then Players:GetPlayerByUserId(userId) else nil
	if player == nil then
		return NOT_YET -- 플레이어가 다시 들어오면 Roblox가 다시 호출한다
	end
	local data = DataService.Get(player)
	if data == nil then
		Log.Info(TAG, "Receipt waiting for data load uid=%d", player.UserId)
		return NOT_YET
	end

	-- 이미 지급한 영수증: 저장이 확실히 된 뒤에 Granted
	if table.find(data.Receipts, purchaseId) then
		return if DataService.SaveAsync(player) then GRANTED else NOT_YET
	end

	local key = if productId then productKeyById[productId] else nil
	if key == nil then
		Log.Error(TAG, "Unknown productId=%s. Is it in Config.Core.Monetization.Products?", tostring(productId))
		return NOT_YET
	end
	local def = config.Monetization.Products[key]
	if def == nil then
		Log.Error(TAG, "Product key %s has no definition", key)
		return NOT_YET
	end

	local ok, granted = pcall(grant, player, data, key, def)
	if not ok or granted ~= true then
		Log.Error(TAG, "Grant failed uid=%d product=%s err=%s", player.UserId, key, tostring(granted))
		return NOT_YET
	end

	table.insert(data.Receipts, purchaseId)
	while #data.Receipts > DataService.MAX_RECEIPTS do
		table.remove(data.Receipts, 1)
	end
	Log.Info(TAG, "uid=%d purchased %s (purchaseId=%s)", player.UserId, key, purchaseId)
	DataService.SendState(player)
	DataService.Notify(player, "Core.Purchase.Thanks")

	if DataService.SaveAsync(player) then
		return GRANTED
	end
	-- 지급은 메모리에 되어 있고 영수증도 기록됨 → 다음 호출 때 중복 지급 없이 저장만 다시 시도
	Log.Warn(TAG, "Granted in memory but save failed uid=%d product=%s; Roblox will retry", player.UserId, key)
	return NOT_YET
end

function MonetizationService.Init(coreConfig: Types.CoreConfig)
	config = coreConfig

	for key, def in config.Monetization.GamePasses do
		if def.Id == 0 then
			Log.Warn(TAG, "GamePass '%s' has placeholder Id 0 -> hidden. Set the real Id in Config.luau", key)
		else
			passKeyById[def.Id] = key
		end
	end
	for key, def in config.Monetization.Products do
		if def.Id == 0 then
			Log.Warn(TAG, "Product '%s' has placeholder Id 0 -> hidden. Set the real Id in Config.luau", key)
		else
			productKeyById[def.Id] = key
		end
	end

	CurrencyService.AddBonusSource(coinBonus)

	DataService.AddStateField("Passes", function(player: Player): any
		return ownedPasses[player] or {}
	end)
	-- 부스트 남은 시간(초)
	DataService.AddStateField("Boosts", function(player: Player): any
		local data = DataService.Get(player)
		local remaining: { [string]: number } = {}
		if data then
			local now = os.time()
			for boostId, expiresAt in data.Boosts do
				if expiresAt > now then
					remaining[boostId] = expiresAt - now
				end
			end
		end
		return remaining
	end)

	DataService.OnPlayerLoaded(function(player: Player, data: Types.PlayerData)
		-- 만료된 부스트 정리
		local now = os.time()
		for boostId, expiresAt in data.Boosts do
			if expiresAt <= now then
				data.Boosts[boostId] = nil
			end
		end
		refreshPasses(player)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		ownedPasses[player] = nil
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(who: Instance, passId: number, purchased: boolean)
			if not who:IsA("Player") then
				return
			end
			local player: Player = who
			local key = passKeyById[passId]
			if not purchased or key == nil then
				return
			end
			local owned = ownedPasses[player] or {}
			owned[key] = true
			ownedPasses[player] = owned
			Log.Info(TAG, "uid=%d bought pass %s", player.UserId, key)
			DataService.Notify(player, "Core.Pass.Unlocked")
			DataService.SendState(player)
		end
	)

	MarketplaceService.ProcessReceipt = processReceipt
end

function MonetizationService.OwnsPass(player: Player, key: string): boolean
	local owned = ownedPasses[player]
	return owned ~= nil and owned[key] == true
end

-- Kind = "Custom" 상품의 지급 함수를 등록한다. 성공하면 true를 반환해야 한다.
function MonetizationService.RegisterCustomHandler(productKey: string, handler: CustomHandler)
	customHandlers[productKey] = handler
end

return MonetizationService
