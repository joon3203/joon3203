--!strict
--[[
	낭만월드 클라이언트 진입점. Rojo에서 StarterPlayer > StarterPlayerScripts > Game (LocalScript).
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
local Hud = require(script.Hud)
local NameTags = require(script.NameTags)
local Prompts = require(script.Prompts)
local RideClient = require(script.RideClient)
local VenueClient = require(script.VenueClient)
local Sky = require(script.Sky)
local ShopUi = require(script.ShopUi)
local SnackMenu = require(script.SnackMenu)
local StaffClient = require(script.StaffClient)
local Social = require(script.Social)
local Store = require(script.Store)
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
Activities.Start()
VenueClient.Start()
Log.Info("Park", "Client ready (lang=%s)", Text.GetLanguage())
