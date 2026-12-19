--!strict
--[[
	ShopService — 코인 상점 + 장착.

	상품 목록은 Config.Core.Shop.Items = { [itemId] = { Slot = "Hat", PriceCoins = 100 } }
	- 클라이언트는 itemId만 보낸다. 가격, 소유 여부, 잔액은 전부 서버가 확인한다.
	- PriceCoins = 0인 아이템은 코인으로 살 수 없다 (Robux 개발자 상품으로만 지급: ShopService.Grant).
	- 한 번 사면 영구 소유하는 아이템만 다룬다. 레벨이 있는 업그레이드는 게임별 서비스에서 만든다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Types = require(ReplicatedStorage.Core.Shared.Types)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local RemoteGuard = require(script.Parent.RemoteGuard)

export type EquipCallback = (player: Player, slot: string, itemId: string?) -> ()

local ShopService = {}

local TAG = "Shop"
local MAX_ID_LENGTH = 64
local config: Types.CoreConfig = nil :: any
local equipCallbacks: { EquipCallback } = {}

local function fireEquip(player: Player, slot: string, itemId: string?)
	for _, callback in equipCallbacks do
		-- (:: any) 반환값이 없는 함수라도 실패하면 pcall이 에러 메시지를 두 번째 값으로 준다. 타입 검사기에 그걸 알려 주는 표시
		local ok, err = pcall(callback :: any, player, slot, itemId)
		if not ok then
			Log.Error(TAG, "OnEquipChanged callback error: %s", tostring(err))
		end
	end
end

local function onBuy(player: Player, rawItemId: any)
	if not RemoteGuard.IsString(rawItemId, MAX_ID_LENGTH) then
		RemoteGuard.Reject(player, Remotes.Names.ShopBuy, "BadType")
		return
	end
	local itemId: string = rawItemId
	local item = config.Shop.Items[itemId]
	if item == nil then
		RemoteGuard.Reject(player, Remotes.Names.ShopBuy, "UnknownItem")
		return
	end
	if item.PriceCoins <= 0 then
		RemoteGuard.Reject(player, Remotes.Names.ShopBuy, "NotForCoins")
		return
	end
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	if data.Inventory[itemId] then
		DataService.Notify(player, "Core.Shop.AlreadyOwned")
		return
	end
	if not CurrencyService.TrySpend(player, item.PriceCoins, "Shop:" .. itemId) then
		DataService.Notify(player, "Core.Shop.NotEnoughCoins", { need = item.PriceCoins - data.Coins })
		return
	end
	data.Inventory[itemId] = true
	Log.Info(TAG, "uid=%d bought %s for %d", player.UserId, itemId, item.PriceCoins)
	DataService.Notify(player, "Core.Shop.Purchased")
	DataService.SendState(player)
end

-- 이미 장착한 아이템이면 해제, 아니면 장착
local function onEquip(player: Player, rawItemId: any)
	if not RemoteGuard.IsString(rawItemId, MAX_ID_LENGTH) then
		RemoteGuard.Reject(player, Remotes.Names.ShopEquip, "BadType")
		return
	end
	local itemId: string = rawItemId
	local item = config.Shop.Items[itemId]
	if item == nil then
		RemoteGuard.Reject(player, Remotes.Names.ShopEquip, "UnknownItem")
		return
	end
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	if not data.Inventory[itemId] then
		RemoteGuard.Reject(player, Remotes.Names.ShopEquip, "NotOwned")
		return
	end
	if data.Equipped[item.Slot] == itemId then
		data.Equipped[item.Slot] = nil
		fireEquip(player, item.Slot, nil)
		DataService.Notify(player, "Core.Shop.Unequipped")
	else
		data.Equipped[item.Slot] = itemId
		fireEquip(player, item.Slot, itemId)
		DataService.Notify(player, "Core.Shop.Equipped")
	end
	DataService.SendState(player)
end

function ShopService.Init(coreConfig: Types.CoreConfig)
	config = coreConfig
	RemoteGuard.OnEvent(Remotes.Event(Remotes.Names.ShopBuy), onBuy)
	RemoteGuard.OnEvent(Remotes.Event(Remotes.Names.ShopEquip), onEquip)

	-- 장착 정보가 있는 채로 로드되면 게임 쪽에 알려준다 (외형 적용용)
	DataService.OnPlayerLoaded(function(player: Player, data: Types.PlayerData)
		for slot, itemId in data.Equipped do
			if config.Shop.Items[itemId] and data.Inventory[itemId] then
				fireEquip(player, slot, itemId)
			end
		end
	end)
end

function ShopService.Owns(player: Player, itemId: string): boolean
	local data = DataService.Get(player)
	return data ~= nil and data.Inventory[itemId] == true
end

-- 서버 내부용: Robux 구매, 퀘스트 보상 등으로 아이템 지급
function ShopService.Grant(player: Player, itemId: string): boolean
	local data = DataService.Get(player)
	if data == nil then
		return false
	end
	if config.Shop.Items[itemId] == nil then
		Log.Warn(TAG, "Grant unknown item %s (add it to Config.Core.Shop.Items)", itemId)
	end
	data.Inventory[itemId] = true
	Log.Info(TAG, "uid=%d granted %s", player.UserId, itemId)
	DataService.SendState(player)
	return true
end

-- 장착이 바뀔 때 호출 (게임에서 실제 외형을 바꾸는 코드를 연결)
function ShopService.OnEquipChanged(callback: EquipCallback)
	table.insert(equipCallbacks, callback)
end

return ShopService
