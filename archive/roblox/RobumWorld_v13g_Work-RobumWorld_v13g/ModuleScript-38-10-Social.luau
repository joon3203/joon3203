--!strict
--[[
	Social — 행아웃 분위기 ("전 세계 사람들을 만나세요" 류)
	  배경음악: Config.Game.Music 목록을 섞어서 계속 재생 (설정에서 끄기, 이 기기에서만)
	  이모트: 인사·응원·춤·웃기·가리키기 (v11: Animator로 직접 → 움직여도 계속됨)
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
local musicLevel = 1 -- v12: 배경음악 볼륨 배수 (0~1, 설정에서 조절). 회전목마 음악은 배경음악이 아님 → 영향 없음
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
	sound.Volume = Config.Game.Music.Volume * musicLevel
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
		waltz:Play() -- v12: 회전목마 테마송은 배경음악 끄기·볼륨과 상관없이 항상 나온다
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
			bgm.Volume = Config.Game.Music.Volume * musicLevel * (0.1 + 0.9 * t)
		end
		if not waltz.IsPlaying and waltz.IsLoaded then
			waltz:Resume()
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

-- v12: 배경음악 볼륨 (0~1). 회전목마 음악은 따로라 안 바뀜
function Social.SetMusicLevel(level: number)
	musicLevel = math.clamp(level, 0, 1)
	local s = music
	if s then
		s.Volume = Config.Game.Music.Volume * musicLevel
	end
end

function Social.GetMusicLevel(): number
	return musicLevel
end

------------------------------------------------------------------------
-- 이모트
------------------------------------------------------------------------

-- v11: 이모트를 Animator로 직접 튼다 (Action 우선순위) → 걸어도·뛰어도 계속된다.
--      (기본 Animate의 PlayEmote는 움직이는 순간 끊김.) 춤은 반복, 인사·응원 등은 한 번.
--      같은 이모트를 다시 누르거나, 점프·앉기·탑승하면 멈춘다.
local LOOPED: { [string]: boolean } = { dance = true, dance2 = true, dance3 = true, laugh = true }
local emoteTrack: AnimationTrack? = nil
local emoteName: string? = nil
local emoteConns: { RBXScriptConnection } = {}

local function stopEmote()
	for _, c in emoteConns do
		c:Disconnect()
	end
	table.clear(emoteConns)
	if emoteTrack then
		emoteTrack:Stop(0.25)
		emoteTrack = nil
	end
	emoteName = nil
end

local function emoteAnimation(character: Model, name: string): Animation?
	local animate = character:FindFirstChild("Animate")
	local holder = animate and animate:FindFirstChild(name)
	if holder then
		for _, d in holder:GetChildren() do
			if d:IsA("Animation") then
				return d
			end
		end
	end
	return nil
end

local function playEmote(name: string)
	emoteGui.Enabled = false
	local again = emoteName == name
	stopEmote()
	if again then
		return
	end
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or not character or humanoid.Sit then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	local anim = emoteAnimation(character, name)
	if not animator or not anim then
		pcall(function()
			(humanoid :: Humanoid):PlayEmoteAsync(name)
		end)
		return
	end
	local track = animator:LoadAnimation(anim)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = LOOPED[name] == true
	track:Play(0.2)
	emoteTrack = track
	emoteName = name
	table.insert(
		emoteConns,
		track.Stopped:Connect(function()
			if emoteTrack == track then
				stopEmote()
			end
		end)
	)
	table.insert(
		emoteConns,
		humanoid.StateChanged:Connect(function(_, new)
			if
				new == Enum.HumanoidStateType.Jumping
				or new == Enum.HumanoidStateType.Seated
				or new == Enum.HumanoidStateType.Dead
				or new == Enum.HumanoidStateType.Swimming
			then
				stopEmote()
			end
		end)
	)
	table.insert(
		emoteConns,
		Players.LocalPlayer:GetAttributeChangedSignal("Park_Ride"):Connect(function()
			if Players.LocalPlayer:GetAttribute("Park_Ride") then
				stopEmote()
			end
		end)
	)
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
