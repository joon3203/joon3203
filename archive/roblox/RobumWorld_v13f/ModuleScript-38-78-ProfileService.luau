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
local ElevatorService = require(script.Parent.Parent.Rides.ElevatorService)
local CallService = require(script.Parent.CallService)
local SkateService = require(script.Parent.SkateService)
local Commerce = require(script.Parent.Parent.Shop.Commerce)
local SnackService = require(script.Parent.SnackService)
local ReportService = require(script.Parent.ReportService)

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
		Album = g.Album or {},
	})
end

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

local screamAt: { [Player]: number } = {}
game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
	screamAt[player] = nil
end)

local function onRequest(player: Player, action: any, a: any, b: any, c: any)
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
	elseif action == "Belt" then
		RideService.Belt(player)
	elseif action == "Skate" then
		SkateService.Skate(player, a)
	elseif action == "Trick" then
		SkateService.Trick(player, a)
	elseif action == "CallStart" then
		CallService.Start(player, a)
	elseif action == "CallAnswer" then
		CallService.Answer(player, a)
	elseif action == "CallEnd" then
		CallService.Hangup(player)
	elseif action == "ElevatorCall" then
		ElevatorService.Call(player, a, b)
	elseif action == "ElevatorGo" then
		ElevatorService.Go(player, a, b)
	elseif action == "HandsUp" then
		-- v10: 놀이기구에서 손들기 (탄 동안만, 내리면 RideService가 지움)
		if type(a) == "boolean" and RideService.IsRiding(player) then
			player:SetAttribute("Park_HandsUp", a or nil)
		end
	elseif action == "Scream" then
		-- v10: 소리 지르기 — 1.5초에 한 번, 탄 동안만. 모든 클라이언트(Poses)가 그 사람 머리에서 소리를 낸다
		local last = screamAt[player] or 0
		if RideService.IsRiding(player) and os.clock() - last >= 1.5 then
			screamAt[player] = os.clock()
			player:SetAttribute("Park_Scream", tostring(math.floor(os.clock() * 10) % 100000))
		end
	elseif action == "PhotoSave" then
		-- v11: 포토존 추억 카드 (장소·시각·같이 찍힌 사람) — 사진 파일은 로블록스가 저장을 허락하지 않아 카드만
		if not RemoteGuard.IsString(a, 40) or type(b) ~= "table" then
			return
		end
		local people = {}
		for i, uid in b do
			if i > 6 then
				break
			end
			if type(uid) == "number" then
				table.insert(people, math.floor(uid))
			end
		end
		g.Album = g.Album or {}
		table.insert(
			g.Album,
			{ Spot = a, Time = if type(c) == "number" then math.floor(c) else os.time(), People = people }
		)
		while #g.Album > 40 do
			table.remove(g.Album, 1)
		end
		sendProfile(player)
	elseif action == "Report" then
		-- v11: 오류 신고 창 → DataStore (개발자만 봄)
		notify(player, ReportService.Submit(player, a, b, c))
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
