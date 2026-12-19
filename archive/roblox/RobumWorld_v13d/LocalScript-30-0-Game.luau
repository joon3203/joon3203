--!strict
--[[
	로범월드 클라이언트 진입점. Rojo에서 StarterPlayer > StarterPlayerScripts > Game (LocalScript).
	클라이언트는 화면 표시와 입력만 한다. 옷 입히기·상태 필터는 서버가 한다.
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local LocalizationService = game:GetService("LocalizationService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Text = require(ReplicatedStorage.Core.Shared.Text)

local Config = require(ReplicatedStorage.Game.Config)
local Strings = require(ReplicatedStorage.Game.Strings)

Log.SetVerbose(Config.Core.Debug.Verbose)
Text.Init(Strings)
Text.SetLanguage(Config.Core.Debug.ForceLanguage or Text.LanguageFromLocale(LocalizationService.RobloxLocaleId))

-- 언어가 정해진 뒤에 UI 모듈을 불러온다
local Activities = require(script.Activities)
local ElevatorClient = require(script.ElevatorClient)
local Hud = require(script.Hud)
local NameTags = require(script.NameTags)
local Phone = require(script.Phone)
local ReportUi = require(script.ReportUi)
local SkatePose = require(script.SkatePose)
local IceRink = require(script.IceRink)
local EscalatorClient = require(script.EscalatorClient)
local Snow = require(script.Snow)
local PhotoAlbum = require(script.PhotoAlbum)
local Poses = require(script.Poses)
local Prompts = require(script.Prompts)
local RideClient = require(script.RideClient)
local VenueClient = require(script.VenueClient)
local Sky = require(script.Sky)
local ShopUi = require(script.ShopUi)
local SnackMenu = require(script.SnackMenu)
local StaffClient = require(script.StaffClient)
local Social = require(script.Social)
local Skate = require(script.Skate)
local Store = require(script.Store)
local Thrill = require(script.Thrill)
local Wardrobe = require(script.Wardrobe)

Store.Start()
Sky.Start()
NameTags.Start()
Wardrobe.Start()
Social.Start()
ShopUi.Start()
Hud.Start()
Prompts.Start()
SnackMenu.Start()
StaffClient.Start()
RideClient.Start()
SkatePose.Start() -- 스케이트 다리·몸 (Poses보다 먼저: 팔 기술 자세가 위에 얹힘)
IceRink.Start()
EscalatorClient.Start()
Snow.Start()
PhotoAlbum.Start()
Poses.Start()
ElevatorClient.Start()
Phone.Start()
ReportUi.Start()
Thrill.Start()
Activities.Start()
Skate.Start()
VenueClient.Start()
Log.Info("Park", "Client ready (lang=%s)", Text.GetLanguage())
