--!strict
--[[
	Social — 행아웃 분위기 ("전 세계 사람들을 만나세요" 류)
	  배경음악: Config.Game.Music 목록을 섞어서 계속 재생 (설정에서 끄기, 이 기기에서만)
	  이모트: 인사·응원·춤·웃기·가리키기 (기본 Animate의 PlayEmote = 채팅 /e 와 같은 애니메이션)
	  말풍선 채팅: 흰 둥근 말풍선 + 진한 글씨 (TextChatService 버블 설정)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Config = require(ReplicatedStorage.Game.Config)
local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Ui = require(script.Parent.Ui)

local Social = {}

local EMOTES = { "wave", "cheer", "dance", "dance2", "dance3", "laugh", "point" }
local EMOTE_ICONS: { [string]: string } =
	{ wave = "👋", cheer = "🙌", dance = "💃", dance2 = "🕺", dance3 = "🎶", laugh = "😆", point = "👉" }

local music: Sound? = nil
local musicOn = true
local emoteGui: ScreenGui = nil :: any

------------------------------------------------------------------------
-- 배경음악
------------------------------------------------------------------------

local function startMusic()
	local tracks = table.clone(Config.Game.Music.Tracks)
	if #tracks == 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "ParkMusic"
	sound.Volume = Config.Game.Music.Volume
	sound.Parent = SoundService
	music = sound
	local order: { number } = {}
	local index = 0
	local function nextTrack()
		index += 1
		if index > #order then
			order = table.clone(tracks)
			for i = #order, 2, -1 do
				local j = math.random(1, i)
				order[i], order[j] = order[j], order[i]
			end
			index = 1
		end
		sound.SoundId = "rbxassetid://" .. tostring(order[index])
		if musicOn then
			sound:Play()
		end
		-- 못 불러오는 곡(권한·삭제)은 8초 뒤 다음 곡으로
		local id = sound.SoundId
		task.delay(8, function()
			if sound.SoundId == id and not sound.IsLoaded then
				nextTrack()
			end
		end)
	end
	sound.Ended:Connect(nextTrack)
	nextTrack()
end

-- 회전목마 왈츠: 회전목마 가운데 3D 소리, 가까울수록 배경음악을 줄임
local function startCarouselMusic()
	local def = RideDefs.Get("Carousel")
	local ids = Config.Game.Music.Carousel
	if not def or #ids == 0 then
		return
	end
	local center = def.Center :: Vector3
	local anchor = Instance.new("Part")
	anchor.Name = "CarouselMusic"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = center + Vector3.new(0, 10, 0)
	anchor.Parent = workspace
	local waltz = Instance.new("Sound")
	waltz.Name = "Waltz"
	waltz.Volume = Config.Game.Music.CarouselVolume
	waltz.RollOffMode = Enum.RollOffMode.LinearSquare
	waltz.RollOffMinDistance = Config.Game.Music.CarouselNear
	waltz.RollOffMaxDistance = Config.Game.Music.CarouselFar
	waltz.Parent = anchor
	local k = 0
	local function nextWaltz()
		k = k % #ids + 1
		waltz.SoundId = "rbxassetid://" .. tostring(ids[k])
		if musicOn then
			waltz:Play()
		end
	end
	waltz.Ended:Connect(nextWaltz)
	nextWaltz()
	local near, far = Config.Game.Music.CarouselNear, Config.Game.Music.CarouselFar
	while true do
		local cam = workspace.CurrentCamera
		local d = if cam then (cam.CFrame.Position - anchor.Position).Magnitude else far
		local t = math.clamp((d - near) / (far - near), 0, 1) -- 0 = 바로 옆, 1 = 멀리
		local bgm = music
		if bgm then
			bgm.Volume = Config.Game.Music.Volume * (0.1 + 0.9 * t)
		end
		if musicOn and not waltz.IsPlaying then
			waltz:Resume()
		elseif not musicOn and waltz.IsPlaying then
			waltz:Pause()
		end
		task.wait(0.25)
	end
end

function Social.SetMusic(on: boolean)
	musicOn = on
	local s = music
	if s then
		if on then
			s:Resume()
			if not s.IsPlaying then
				s:Play()
			end
		else
			s:Pause()
		end
	end
end

function Social.IsMusicOn(): boolean
	return musicOn
end

------------------------------------------------------------------------
-- 이모트
------------------------------------------------------------------------

local function playEmote(name: string)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and character and not humanoid.Sit then
		-- 기본 Animate 스크립트의 PlayEmote(채팅 /e 와 같은 경로) → 안 되면 Humanoid:PlayEmote
		local animate = character:FindFirstChild("Animate")
		local bind = animate and animate:FindFirstChild("PlayEmote")
		local ok = false
		if bind and bind:IsA("BindableFunction") then
			ok = pcall(function()
				bind:Invoke(name)
			end)
		end
		if not ok then
			pcall(function()
				humanoid:PlayEmote(name)
			end)
		end
	end
	emoteGui.Enabled = false
end

local function buildEmotes()
	emoteGui = Ui.ScreenGui("ParkEmotes", 20)
	emoteGui.Enabled = false
	local _, body = Ui.Window(emoteGui, Text.Format("Emote_Title"), UDim2.fromScale(0.42, 0.5), function()
		emoteGui.Enabled = false
	end)
	local grid = Ui.Frame(body, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Ui.Colors.White, 1)
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(110, 70)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = grid
	for i, name in EMOTES do
		local colors = { Ui.Colors.Pink, Ui.Colors.Sky, Ui.Colors.Lavender, Ui.Colors.Mint }
		local c = colors[(i - 1) % #colors + 1]
		Ui.Button(
			grid,
			EMOTE_ICONS[name] .. " " .. Text.Format("Emote_" .. name),
			UDim2.fromOffset(110, 70),
			UDim2.new(),
			c,
			c:Lerp(Color3.new(0, 0, 0), 0.15),
			function()
				playEmote(name)
			end
		)
	end
end

function Social.ToggleEmotes()
	emoteGui.Enabled = not emoteGui.Enabled
end

------------------------------------------------------------------------
-- 말풍선
------------------------------------------------------------------------

local function styleBubbles()
	local cfg = TextChatService:FindFirstChildOfClass("BubbleChatConfiguration")
	if not cfg then
		return
	end
	pcall(function()
		cfg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		cfg.BackgroundTransparency = 0.05
		cfg.TextColor3 = Color3.fromRGB(60, 50, 80)
		cfg.TextSize = 17
		cfg.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
		cfg.TailVisible = true
		cfg.MaxDistance = 90
		cfg.BubblesSpacing = 6
	end)
end

function Social.Start()
	buildEmotes()
	styleBubbles()
	task.spawn(startMusic)
	task.spawn(startCarouselMusic)
end

return Social
