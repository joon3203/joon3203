--!strict
--[[
	Commerce — 로범월드 유료 요소 (v7, 설계: docs/16_park_monetization.md).

	게임패스
	  FastPass         드림패스: 모든 놀이기구 패스트 레인 (RideService)
	  PremiumUniforms  특별 교복 컬렉션 (WardrobeService가 확인)
	  RomanceBundle    로범 세트 = 위 둘 + 골드 서포터 배지 (묶음 할인)
	개발자 상품 (Kind = "Custom", 코어 MonetizationService가 영수증 처리 → 여기 핸들러가 지급)
	  FastDay          1일 패스트 레인 (data.Game.FastUntil)
	  Donate10 ~ Donate1000  게임 개발 후원: 누적 후원액 저장 + 후원자 순위판 + 서버 전체 감사 알림·폭죽
	상품 Id가 0이면 아직 안 만든 상태(출시 후 Creator Hub에서 생성). Studio에서는 Net.Request "DevGrant"/"DevDonate"로 시험.

	후원자 순위판: OrderedDataStore(Config.Game.Shop.DonorStore). Studio에서는 메모리 표.
	  workspace.ParkVenues.Donors Attribute "Top" = "이름:금액|이름:금액|..." (클라이언트 DonorBoard가 그림)
]]

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local DataService = require(ServerScriptService.Core.DataService)
local MonetizationService = require(ServerScriptService.Core.MonetizationService)
local Config = require(ReplicatedStorage.Game.Config)
local Net = require(ReplicatedStorage.Game.Net)

local Commerce = {}

local TAG = "Commerce"
local IS_STUDIO = RunService:IsStudio()
local devOwned: { [Player]: { [string]: boolean } } = {}
local memoryBoard: { [string]: number } = {} -- Studio: [이름] = 금액
local donorStore: OrderedDataStore? = nil
local boardFolder: Configuration = nil :: any
local notifyRemote: RemoteEvent = nil :: any

function Commerce.PassId(key: string): number
	local def = Config.Core.Monetization.GamePasses[key]
	return if def then def.Id else 0
end

local function ownsRaw(player: Player, key: string): boolean
	local dev = devOwned[player]
	if dev and dev[key] then
		return true
	end
	return MonetizationService.OwnsPass(player, key)
end

-- 1일 패스트 레인 남은 초 (0 = 없음)
function Commerce.FastDayLeft(player: Player): number
	local data = DataService.Get(player)
	local untilT = data and data.Game.FastUntil or 0
	return math.max(0, untilT - os.time())
end

-- 로범 세트(RomanceBundle)는 드림패스 + 특별 교복을 포함, 1일 패스트 레인은 드림패스로 침
function Commerce.Owns(player: Player, key: string): boolean
	if ownsRaw(player, key) then
		return true
	end
	if (key == "FastPass" or key == "PremiumUniforms") and ownsRaw(player, "RomanceBundle") then
		return true
	end
	if key == "FastPass" and Commerce.FastDayLeft(player) > 0 then
		return true
	end
	return false
end

-- 서포터 배지 (이름표): "Gold" = 로범 세트 또는 후원 500+, "Heart" = 패스 하나라도 또는 후원
function Commerce.RefreshSupporter(player: Player)
	local data = DataService.Get(player)
	local donated = data and data.Game.Donated or 0
	local tier = ""
	if ownsRaw(player, "RomanceBundle") or donated >= 500 then
		tier = "Gold"
	elseif ownsRaw(player, "FastPass") or ownsRaw(player, "PremiumUniforms") or donated > 0 then
		tier = "Heart"
	end
	player:SetAttribute("Park_Supporter", tier)
	-- 상점 화면이 "보유 중"을 그릴 수 있게
	local bundle = ownsRaw(player, "RomanceBundle")
	player:SetAttribute("Park_OwnBundle", bundle)
	player:SetAttribute("Park_OwnFast", bundle or ownsRaw(player, "FastPass"))
	player:SetAttribute("Park_OwnPremium", bundle or ownsRaw(player, "PremiumUniforms"))
	player:SetAttribute("Park_FastUntil", data and data.Game.FastUntil or 0)
end

-- Studio 전용: 패스를 이번 접속 동안 가진 것처럼
function Commerce.DevGrant(player: Player, key: string)
	if not IS_STUDIO or workspace:GetAttribute("Park_TestPurchases") ~= true then
		return
	end
	if key == "FastDay" then
		Commerce.GrantFastDay(player)
	else
		devOwned[player] = devOwned[player] or {}
		devOwned[player][key] = true
	end
	Commerce.RefreshSupporter(player)
	notifyRemote:FireClient(player, "Shop_Bought", { key = key })
end

-- 1일 패스트 레인 지급 (남은 시간이 있으면 이어 붙임)
function Commerce.GrantFastDay(player: Player): boolean
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local now = os.time()
	data.Game.FastUntil = math.max(now, data.Game.FastUntil or 0) + Config.Game.Shop.FastDaySeconds
	Commerce.RefreshSupporter(player)
	return true
end

local function refreshBoard()
	local entries: { string } = {}
	if donorStore then
		local ok, pages = pcall(function()
			return (donorStore :: OrderedDataStore):GetSortedAsync(false, Config.Game.Shop.DonorBoardSize)
		end)
		if ok and pages then
			for _, item in pages:GetCurrentPage() do
				local name = "?"
				local okName, result = pcall(function()
					return Players:GetNameFromUserIdAsync(tonumber(item.key) :: number)
				end)
				if okName and type(result) == "string" then
					name = result
				end
				table.insert(entries, name .. ":" .. tostring(item.value))
			end
		end
	else
		type Row = { name: string, amount: number }
		local arr: { Row } = {}
		for name, amount in memoryBoard do
			table.insert(arr, { name = name, amount = amount })
		end
		table.sort(arr, function(a: Row, b: Row): boolean
			return a.amount > b.amount
		end)
		for i = 1, math.min(#arr, Config.Game.Shop.DonorBoardSize) do
			table.insert(entries, arr[i].name .. ":" .. tostring(arr[i].amount))
		end
	end
	boardFolder:SetAttribute("Top", table.concat(entries, "|"))
end

-- v13h: 기존 등급별 적립 수치는 후원 점수다. 개인의 결제 금액으로 표시하지 않는다.
local function recordDonation(player: Player, robux: number)
	local data = DataService.Get(player)
	if data then
		data.Game.Donated = (data.Game.Donated or 0) + robux
	end
	if donorStore then
		pcall(function()
			(donorStore :: OrderedDataStore):IncrementAsync(tostring(player.UserId), robux)
		end)
	else
		memoryBoard[player.DisplayName] = (memoryBoard[player.DisplayName] or 0) + robux
	end
	-- 서버 전체 감사 알림 + 폭죽 (클라이언트가 Shop_Thanks를 받으면 하늘에 폭죽)
	notifyRemote:FireAllClients("Shop_Thanks", { name = player.DisplayName, robux = robux })
	Commerce.RefreshSupporter(player)
	task.spawn(refreshBoard)
	Log.Info(TAG, "Donation uid=%d points=%d", player.UserId, robux)
end

function Commerce.DevDonate(player: Player, key: string)
	if not IS_STUDIO or workspace:GetAttribute("Park_TestPurchases") ~= true then
		return
	end
	for _, d in Config.Game.Shop.Donations do
		if d.Key == key then
			recordDonation(player, d.Robux)
		end
	end
end

function Commerce.Init()
	notifyRemote = Remotes.Event(Net.Notify)
	local root = workspace:FindFirstChild("ParkVenues") or Instance.new("Folder")
	root.Name = "ParkVenues"
	root.Parent = workspace
	boardFolder = Instance.new("Configuration")
	boardFolder.Name = "Donors"
	boardFolder:SetAttribute("Top", "")
	boardFolder.Parent = root
	if not IS_STUDIO then
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(Config.Game.Shop.DonorStore)
		end)
		if ok then
			donorStore = store
		end
	end
	MonetizationService.RegisterCustomHandler("FastDay", function(player: Player, _data)
		local ok = Commerce.GrantFastDay(player)
		if ok then
			notifyRemote:FireClient(player, "Shop_Bought", { key = "FastDay" })
		end
		return ok
	end)
	DataService.OnPlayerLoaded(function(player: Player, _data)
		Commerce.RefreshSupporter(player)
	end)
	for _, d in Config.Game.Shop.Donations do
		local robux = d.Robux
		MonetizationService.RegisterCustomHandler(d.Key, function(player: Player, _data)
			recordDonation(player, robux)
			return true
		end)
	end
	-- 게임 안에서 패스를 사면 바로 반영 (코어가 캐시를 다시 읽도록 안내만)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, purchased: boolean)
			if purchased then
				for key, def in Config.Core.Monetization.GamePasses do
					if def.Id == passId then
						devOwned[player] = devOwned[player] or {}
						devOwned[player][key] = true
						notifyRemote:FireClient(player, "Shop_Bought", { key = key })
					end
				end
				Commerce.RefreshSupporter(player)
			end
		end
	)
	Players.PlayerRemoving:Connect(function(player: Player)
		devOwned[player] = nil
	end)
	task.spawn(function()
		while true do
			refreshBoard()
			task.wait(60)
		end
	end)
end

return Commerce
