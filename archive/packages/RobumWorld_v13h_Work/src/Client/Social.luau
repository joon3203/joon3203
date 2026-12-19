--!strict
--[[
	Social — 행아웃 분위기 ("전 세계 사람들을 만나세요" 류)
	  배경음악: 겨울 악보를 반복 재생 (설정에서 끄기, 이 기기에서만)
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

local duck = 1
local inBooth = false
local musicOn = true
local musicLevel = 1
local emoteGui: ScreenGui = nil :: any

------------------------------------------------------------------------
-- 배경음악
------------------------------------------------------------------------

-- v13h: 방 내부에서만 서버 시계에 맞추고 저사양 기기에서 밀린 음은 건너뛴다.
function Social.Booth(): string?
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local p = root.Position
	local k = math.round(p.X / 24)
	local y = p.Y - Config.Game.Map.Dome.B1Y
	if math.abs(k) <= 2 and math.abs(p.X - k * 24) < 10 and p.Z < -82 and p.Z > -102 and y > 0 and y < 14 then
		return "B1-" .. (k + 3)
	end
	return nil
end

local function startMusic()
	local tones: {Sound} = {}
	for i = 1, 8 do
		local tone = Instance.new("Sound")
		tone.Name = "ParkBell"
		tone.SoundId = "rbxasset://sounds/electronicpingshort.wav"
		tone.Parent = SoundService
		tones[i] = tone
	end
	local master = Instance.new("Sound")
	master.Name = "ParkWinter"
	master.Parent = SoundService
	local cursor, last, current, origin = 0, -1, -1, -1
	local function note(pitch: number, volume: number)
		if pitch <= 0 then return end
		cursor = cursor % #tones + 1
		local tone = tones[cursor]
		tone.PlaybackSpeed = 2 ^ ((pitch - 72) / 12)
		tone.Volume = volume
		tone.TimePosition = 0
		tone:Play()
	end
	while true do
		task.wait(0.035)
		local room = Social.Booth()
		inBooth = room ~= nil
		local venue = workspace:FindFirstChild("ParkVenues")
		local state = venue and venue:FindFirstChild("Karaoke")
		local id, epoch = 1, 0
		if room then
			id = if state then tonumber(state:GetAttribute(room .. "_Track")) or 0 else 0
			epoch = if state then tonumber(state:GetAttribute(room .. "_Epoch")) or 0 else 0
		end
		if not musicOn or musicLevel == 0 then id = 0 end
		local score = Config.Game.Scores[id]
		if id ~= current or epoch ~= origin then
			for _, tone in tones do tone:Stop() end
			master:Stop()
			current, origin, last = id, epoch, -1
			if score and score.AssetId > 0 then master.SoundId = "rbxassetid://" .. score.AssetId end
		end
		if not score then continue end
		local tickSize = 30 / score.Bpm
		local t = workspace:GetServerTimeNow() - epoch
		local duration = tickSize * #score.Notes
		if t < 0 or (room and t >= duration) then continue end
		t = t % duration
		local gain = musicLevel * (if room then 0.44 else Config.Game.Music.Volume * duck)
		if score.AssetId > 0 and master.IsLoaded then
			master.Volume = gain
			if not master.IsPlaying or math.abs(master.TimePosition - t) > 0.22 then
				master.TimePosition = t
				if not master.IsPlaying then master:Play() end
			end
		else
			local step = math.floor(t / tickSize)
			if last ~= step then
				last = step
				note(score.Notes[step + 1], gain * 0.56)
				if step % 4 == 0 then note(score.Bass[math.floor(step / 8) + 1], gain * 0.24) end
			end
		end
	end
end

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
	waltz.Volume = 0
	waltz.RollOffMode = Enum.RollOffMode.LinearSquare
	waltz.RollOffMinDistance = Config.Game.Music.CarouselNear
	waltz.RollOffMaxDistance = Config.Game.Music.CarouselFar
	waltz.Parent = anchor
	local k = 0
	local function nextWaltz()
		k = k % #ids + 1
		waltz.SoundId = "rbxassetid://" .. tostring(ids[k])
		waltz:Play()
	end
	waltz.Ended:Connect(nextWaltz)
	nextWaltz()
	local near, far = Config.Game.Music.CarouselNear, Config.Game.Music.CarouselFar
	while true do
		local cam = workspace.CurrentCamera
		local d = if cam then (cam.CFrame.Position - anchor.Position).Magnitude else far
		local t = math.clamp((d - near) / (far - near), 0, 1) -- 0 = 바로 옆, 1 = 멀리
		duck = if waltz.IsLoaded and waltz.IsPlaying then 0.08 + 0.92 * t else 1
		waltz.Volume = if musicOn and not inBooth then Config.Game.Music.CarouselVolume * musicLevel else 0
		if not waltz.IsPlaying and waltz.IsLoaded then
			waltz:Resume()
		end
		task.wait(0.25)
	end
end

function Social.SetMusic(on: boolean)
	musicOn = on

end

-- v13h: 짧은 효과음도 음량 설정을 따르고 종료 뒤 제거한다.
function Social.Chime(speed: number, sweep: boolean?)
	if not musicOn or musicLevel <= 0 then return end
	local sound = Instance.new("Sound")
	sound.SoundId = if sweep then "rbxasset://sounds/swoosh.wav" else "rbxasset://sounds/electronicpingshort.wav"
	sound.Volume = musicLevel * 0.32
	sound.PlaybackSpeed = speed
	sound.Parent = SoundService
	sound:Play()
	game:GetService("Debris"):AddItem(sound, 3)
end

function Social.IsMusicOn(): boolean
	return musicOn
end

-- v12: 배경음악 볼륨 (0~1). 회전목마와 겨울 반주도 함께 조절
function Social.SetMusicLevel(level: number)
	musicLevel = math.clamp(level, 0, 1)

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
