--!strict
--[[
	ProfileService — 클라이언트 요청(Net.Request) 처리 + 내 프로필(Net.Profile) 보내기.
	요청 형식은 Shared/Net.luau 참고. 모든 값은 여기서 검사한다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local DataService = require(ServerScriptService.Core.DataService)
local RemoteGuard = require(ServerScriptService.Core.RemoteGuard)
local Looks = require(ReplicatedStorage.Game.Looks)
local Net = require(ReplicatedStorage.Game.Net)
local NameTagService = require(script.Parent.NameTagService)
local WardrobeService = require(script.Parent.WardrobeService)
local RideService = require(script.Parent.Parent.Rides.RideService)
local Commerce = require(script.Parent.Parent.Shop.Commerce)
local SnackService = require(script.Parent.SnackService)

local ProfileService = {}

local profileRemote: RemoteEvent = nil :: any
local notifyRemote: RemoteEvent = nil :: any

local function gameData(player: Player): { [string]: any }?
	local data = DataService.Get(player)
	return if data then data.Game else nil
end

local function sendProfile(player: Player)
	local g = gameData(player)
	if not g then
		return
	end
	profileRemote:FireClient(player, {
		Outfit = { Uniform = g.Outfit.Uniform, Headband = g.Outfit.Headband },
		ShowFlag = g.ShowFlag ~= false,
		Status = g.Status,
		StatusPreset = g.StatusPreset,
	})
end

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

local function onRequest(player: Player, action: any, a: any, b: any)
	local g = gameData(player)
	if not g then
		return
	end
	if action == "Wear" then
		if not RemoteGuard.IsOneOf(a, { "Uniform", "Headband" }) or not RemoteGuard.IsString(b, 40) then
			return
		end
		if not WardrobeService.CanApply(player) then
			notify(player, "Notify_TooFast")
			return
		end
		local premium = a == "Uniform" and Looks.GetUniform(b) and (Looks.GetUniform(b) :: any).Premium
		if premium and not Commerce.Owns(player, "PremiumUniforms") then
			-- 먼저 무료로 입어보기 (교복마다 1번), 이미 입어봤으면 상점 안내 (구매 창을 억지로 띄우지 않음)
			local r = WardrobeService.Trial(player, g, b)
			if r == "ok" then
				notifyRemote:FireClient(player, "Shop_TrialStart", { id = b })
			else
				notifyRemote:FireClient(player, "Shop_NeedPremium", { id = b })
			end
		else
			WardrobeService.EndTrial(player)
			if not WardrobeService.Wear(player, g, a, b) then
				notify(player, "Notify_WearFailed")
			end
		end
		sendProfile(player)
	elseif action == "ResetLook" then
		if not WardrobeService.CanApply(player) then
			notify(player, "Notify_TooFast")
			return
		end
		WardrobeService.EndTrial(player)
		WardrobeService.Reset(player, g)
		sendProfile(player)
	elseif action == "Status" then
		if not RemoteGuard.IsString(a, 200) then
			return
		end
		local result = NameTagService.SetStatus(player, g, a)
		if result == "cooldown" then
			notify(player, "Notify_TooFast")
		elseif result == "filtered" then
			notify(player, "Notify_Filtered")
		elseif result == "ok" then
			notify(player, "Notify_StatusSet")
		end
		sendProfile(player)
	elseif action == "StatusPreset" then
		if not RemoteGuard.IsString(a, 20) then
			return
		end
		if a ~= "" and not NameTagService.IsPreset(a) then
			return
		end
		NameTagService.SetPreset(player, g, a)
		sendProfile(player)
	elseif action == "TryOn" then
		-- 상점 미리보기에서 바로 입어보기
		if RemoteGuard.IsString(a, 40) and WardrobeService.CanApply(player) then
			local r = WardrobeService.Trial(player, g, a)
			notifyRemote:FireClient(player, if r == "ok" then "Shop_TrialStart" else "Shop_NeedPremium", { id = a })
		end
	elseif action == "DevGrant" then
		-- Studio 전용 시험 (Commerce가 Studio가 아니면 무시)
		if RemoteGuard.IsOneOf(a, { "FastPass", "PremiumUniforms", "RomanceBundle", "FastDay" }) then
			Commerce.DevGrant(player, a)
		end
	elseif action == "DevDonate" then
		if RemoteGuard.IsString(a, 20) then
			Commerce.DevDonate(player, a)
		end
	elseif action == "Snack" then
		if RemoteGuard.IsString(a, 20) then
			SnackService.Order(player, a)
		end
	elseif action == "LeaveRide" then
		RideService.Leave(player)
	elseif action == "ShowFlag" then
		if type(a) ~= "boolean" then
			return
		end
		NameTagService.SetShowFlag(player, g, a)
		sendProfile(player)
	end
end

function ProfileService.Init()
	profileRemote = Remotes.Event(Net.Profile)
	notifyRemote = Remotes.Event(Net.Notify)
	RemoteGuard.OnEvent(Remotes.Event(Net.Request), onRequest)

	DataService.OnPlayerLoaded(function(player: Player, data)
		local g = data.Game
		NameTagService.Load(player, g)
		WardrobeService.Track(player, function()
			return gameData(player)
		end)
		sendProfile(player)
		notify(player, "Notify_Welcome")
	end)
end

return ProfileService
