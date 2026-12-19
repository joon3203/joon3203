--!strict
--[[
	로범월드 서버 진입점. Rojo에서 ServerScriptService > Game (Script).

	부팅 순서
	1) 로그 / 문자열
	2) 조명 + 맵 (코드로 생성) + 하루 주기
	3) 공통 코어 (DataService, RemoteGuard, Currency/Shop/Monetization)
	4) 게임 서비스 (이름표 → 옷장 → 프로필/요청), 마네킹, 놀이기구·범퍼카·간식
	5) DataService.Start (반드시 마지막: 이때부터 플레이어 데이터 로드)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CoreShared = ReplicatedStorage.Core.Shared
local CoreServer = ServerScriptService.Core

local Log = require(CoreShared.Log)
local Text = require(CoreShared.Text)
local CurrencyService = require(CoreServer.CurrencyService)
local DataService = require(CoreServer.DataService)
local MonetizationService = require(CoreServer.MonetizationService)
local ShopService = require(CoreServer.ShopService)
local RemoteGuard = require(CoreServer.RemoteGuard)

local Config = require(ReplicatedStorage.Game.Config)
local Strings = require(ReplicatedStorage.Game.Strings)

local Environment = require(script.Map.Environment)
local ParkMap = require(script.Map.ParkMap)
local NameTagService = require(script.Social.NameTagService)
local ProfileService = require(script.Social.ProfileService)
local WardrobeService = require(script.Social.WardrobeService)
local SnackService = require(script.Social.SnackService)
local StaffService = require(script.Social.StaffService)
local RideService = require(script.Rides.RideService)
local BumperService = require(script.Rides.BumperService)
local ElevatorService = require(script.Rides.ElevatorService)
local CallService = require(script.Social.CallService)
local SkateService = require(script.Social.SkateService)
local ReportService = require(script.Social.ReportService)
local VenueService = require(script.Social.VenueService)
local Commerce = require(script.Shop.Commerce)

-- 1) 로그 / 문자열
Log.SetVerbose(Config.Core.Debug.Verbose)
Text.Init(Strings)

-- 2) 조명 + 맵 + 하루 주기 (맵을 먼저 지어야 밤 조명 태그가 다 붙는다)
Environment.Apply()
local map = ParkMap.Build()
Environment.Start()

-- 3) 공통 코어
RemoteGuard.Init(Config.Core)
DataService.Init(Config.Core)
CurrencyService.Init(Config.Core)
ShopService.Init(Config.Core)
MonetizationService.Init(Config.Core)
Commerce.Init() -- 패스·후원 핸들러 (코어 MonetizationService 다음)

-- 4) 게임 서비스
NameTagService.Init()
WardrobeService.Init()
ProfileService.Init()
WardrobeService.BuildMannequins(map)
RideService.Init()
BumperService.Init()
ElevatorService.Init()
CallService.Init()
SkateService.Init()
ReportService.Init()
VenueService.Init()
SnackService.Init()
SnackService.Setup(map)
StaffService.Init()
StaffService.Build(map)

-- Studio 테스트 훅: ServerStorage.Park_DebugPrompt:Fire(prompt, player) = 그 프롬프트를 누른 것과 같음
if game:GetService("RunService"):IsStudio() then
	local hook = Instance.new("BindableEvent")
	hook.Name = "Park_DebugPrompt"
	hook.Parent = game:GetService("ServerStorage")
	hook.Event:Connect(function(prompt: ProximityPrompt, player: Player)
		RideService.OnPrompt(prompt, player)
		BumperService.OnPrompt(prompt, player)
		SnackService.OnPrompt(prompt, player)
		StaffService.OnPrompt(prompt, player)
		VenueService.OnPrompt(prompt, player)
	end)
end

-- 5) 데이터 로드 시작
DataService.Start()
Log.Info("Park", "Server ready")
