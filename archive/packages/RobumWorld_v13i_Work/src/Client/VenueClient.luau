--!strict
--[[
	VenueClient — 공간 상호작용 화면 연출.
	  노래방: 방 상태(workspace.ParkVenues.Karaoke)를 보고 디스코볼 회전·파티 조명·화면 문구 ("🎵 OO 님 노래 중")
	          (가사는 표시하지 않는다: 저작권. 노래는 보이스챗/채팅으로 직접)
	  대화 주제: 탁자 위 말풍선 카드 (보는 사람 언어로 번역)
	  인형뽑기: 집게가 내려갔다 올라옴 (성공이면 인형을 물고 올라옴)
	  사진관: 카메라를 부스 앞에 고정 → 3·2·1 → 하얀 섬광 + 찰칵 소리 → UI를 잠깐 숨겨 스크린샷하기 좋게
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local PhotoAlbum = require(script.Parent.PhotoAlbum)
local Ui = require(script.Parent.Ui)

local VenueClient = {}
local Config = require(ReplicatedStorage.Game.Config)
local Social = require(script.Parent.Social)
local caption: TextLabel
local progress: Frame

local discos: { [string]: { BasePart } } = {}
local partyLights: { [string]: { SpotLight } } = {}
local screens: { [string]: TextLabel } = {}
local topicAnchors: { [number]: BasePart } = {}
local topicBoards: { [number]: TextLabel } = {}
local claws: { [number]: BasePart } = {}

local function venueFolder(name: string): Instance?
	local root = workspace:FindFirstChild("ParkVenues")
	return root and root:FindFirstChild(name)
end

local function makeScreen(part: BasePart, room: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = if room:sub(1, 3) == "B1-" then Enum.NormalId.Front else Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.9, 0.6)
	label.Position = UDim2.fromScale(0.05, 0.2)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(255, 220, 250)
	label.TextWrapped = true
	label.TextScaled = true
	label.Text = Text.Format("Karaoke_Idle")
	label.Parent = gui
	screens[room] = label
end

local function makeTopicBoard(anchor: BasePart, id: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 90)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0)
	gui.MaxDistance = 40
	gui.Adornee = anchor
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local card = Ui.Frame(gui, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Ui.Colors.White, 0.05)
	Ui.Corner(card, 0, 16)
	Ui.Stroke(card, Ui.Colors.Lavender, 2)
	Ui.Text(
		card,
		Text.Format("Topic_Title"),
		UDim2.new(1, -16, 0, 20),
		UDim2.fromOffset(8, 6),
		{ Font = Ui.FontBold, Color = Ui.Colors.Lavender }
	)
	local body = Ui.Text(card, "", UDim2.new(1, -16, 0, 50), UDim2.fromOffset(8, 30), { Font = Ui.FontBold })
	topicAnchors[id] = anchor
	topicBoards[id] = body
end

-- v13i: 발판은 참가한 화면에서만 점등해 다른 사람의 진행을 방해하지 않는다.
local pads: {[number]: BasePart} = {}
local dancing = false
local best = 0
local function dance()
	if dancing then return end
	for k = 1,9 do if not pads[k] or not pads[k].Parent then return end end
	dancing = true
	local hud = Ui.ScreenGui("StepGame",9,true)
	local label = Ui.Text(hud,"",UDim2.fromScale(0.46,0.07),UDim2.fromScale(0.27,0.14),{Color=Ui.Colors.White,Stroke=Color3.new()})
	local deadline = os.clock()+28
	local score = 0
	local target = 2
	while os.clock()<deadline and score<12 do
		local pad = pads[target]
		if not pad or not pad.Parent then break end
		local old = pad.Color
		pad.Material = Enum.Material.Neon
		pad.Color = Color3.fromRGB(255,155,52)
		local hit = false
		while pad.Parent and os.clock()<deadline do
			local char = game:GetService("Players").LocalPlayer.Character
			if not char then break end
			local p = pad.CFrame:PointToObjectSpace(char:GetPivot().Position)
			if p.Magnitude > 38 then break end
			label.Text = Text.Format("DanceStep",{n=score,t=math.ceil(deadline-os.clock())})
			if math.abs(p.X)<3.25 and math.abs(p.Z)<3.25 and p.Y>0 and p.Y<6 then hit = true break end
			task.wait(0.05)
		end
		if pad.Parent then pad.Color = old pad.Material = Enum.Material.Metal end
		if not hit then break end
		score += 1
		Social.Chime(1+score/16)
		target = (target-1+math.random(1,8))%9+1
	end
	best = math.max(best,score)
	hud:Destroy()
	dancing = false
	Ui.Toast(Text.Format("DanceDone",{n=score,best=best}))
end

local function watch(d: Instance)
	if not d:IsA("BasePart") then
		return
	end
	local pad = d:GetAttribute("Park_Dance")
	if type(pad) == "number" then pads[pad] = d end
	local disco = d:GetAttribute("Park_Disco")
	if type(disco) == "string" then
		discos[disco] = discos[disco] or {}
		table.insert(discos[disco], d)
	end
	local party = d:GetAttribute("Park_PartyLight")
	if type(party) == "string" then
		local light = d:FindFirstChildOfClass("SpotLight")
		if light then
			partyLights[party] = partyLights[party] or {}
			table.insert(partyLights[party], light)
		end
	end
	local screen = d:GetAttribute("Park_Screen")
	if type(screen) == "string" then
		makeScreen(d, screen)
	end
	local topic = d:GetAttribute("Park_TopicTable")
	if type(topic) == "number" then
		makeTopicBoard(d, topic)
	end
	local claw = d:GetAttribute("Park_ClawHead")
	if type(claw) == "number" then
		claws[claw] = d
	end
end

------------------------------------------------------------------------
-- 노래방
------------------------------------------------------------------------

local function karaokeTick(dt: number)
	local folder = venueFolder("Karaoke")
	local t = os.clock()
	local booth = Social.Booth()
	local showCaption = false
	for room, label in screens do
		local singer = folder and folder:GetAttribute(room)
		local on = type(singer) == "string" and singer ~= ""
		-- v13h: 방 화면과 개인 자막이 같은 마디를 따라간다.
		local id = if folder then tonumber(folder:GetAttribute(room .. "_Track")) or 0 else 0
		local epoch = if folder then tonumber(folder:GetAttribute(room .. "_Epoch")) or 0 else 0
		local score = Config.Game.Scores[id]
		local line = if on then Text.Format("Karaoke_Singing", { name = singer }) else Text.Format(if room:sub(1, 3) == "B1-" then "SingReady" else "Karaoke_Idle")
		if score and epoch > 0 then
			on = true
			local seconds = workspace:GetServerTimeNow() - epoch
			-- v13i: 외부 곡의 가사는 싣지 않고 예약, 실제 곡명과 경과 시간을 표시한다.
			local elapsed = math.clamp(math.floor(seconds),0,score.Seconds)
			local function stamp(n: number): string
				return string.format("%d:%02d",math.floor(n/60),n%60)
			end
			local title = Text.Format("Song" .. id)
			local clock = if seconds < 0 then tostring(math.ceil(-seconds)) else stamp(elapsed) .. " / " .. stamp(score.Seconds)
			line = title .. "   " .. clock
			if room == booth then
				showCaption = true
				caption.Text = line
				progress.Size = UDim2.fromScale(elapsed/score.Seconds,0.075)
			end
			local queued = if folder then tonumber(folder:GetAttribute(room.."_Next")) else nil
			if queued then
				line ..= "\n" .. Text.Format("NextSong",{title=Text.Format("Song"..queued)})
			elseif type(singer) == "string" and singer ~= "" then
				line ..= "\n" .. Text.Format("Karaoke_Singing",{name=singer})
			end
		end
		if label.Text ~= line then label.Text = line end
		for _, light in (partyLights[room] or {}) :: { SpotLight } do
			light.Enabled = on
			if on then
				light.Color = Color3.fromHSV((t * 0.3 + light.Brightness * 0.07) % 1, 0.8, 1)
			end
		end
		for _, ball in (discos[room] or {}) :: { BasePart } do
			if on then
				ball.CFrame = ball.CFrame * CFrame.Angles(0, dt * 2, 0)
			end
		end
	end
	caption.Visible = showCaption
end

------------------------------------------------------------------------
-- 대화 주제
------------------------------------------------------------------------

local function topicTick()
	local folder = venueFolder("Topics")
	if not folder then
		return
	end
	for id, label in topicBoards do
		local pick = folder:GetAttribute(tostring(id))
		local gui = label:FindFirstAncestorOfClass("BillboardGui")
		if gui then
			if type(pick) == "number" then
				gui.Enabled = topicAnchors[id].Parent ~= nil
				label.Text = Text.Format("Topic_" .. pick)
			else
				gui.Enabled = false
			end
		end
	end
end

------------------------------------------------------------------------
-- 인형뽑기
------------------------------------------------------------------------

local lastClawSeen: { [number]: string } = {}

local function playClaw(id: number, win: boolean)
	local head = claws[id]
	if not head then
		return
	end
	local home = head.CFrame
	local down = home * CFrame.new(0, -3.4, 0)
	local t1 = TweenService:Create(head, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { CFrame = down })
	t1:Play()
	t1.Completed:Wait()
	local prize: Part? = nil
	if win then
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(1.2, 1.2, 1.2)
		p.Color = Color3.fromHSV(math.random(), 0.35, 1)
		p.Material = Enum.Material.Fabric
		p.Anchored = true
		p.CanCollide = false
		p.CFrame = down * CFrame.new(0, -0.9, 0)
		p.Parent = workspace
		prize = p
	end
	task.wait(0.3)
	local t2 = TweenService:Create(head, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { CFrame = home })
	t2:Play()
	if prize then
		TweenService
			:Create(prize, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { CFrame = home * CFrame.new(0, -0.9, 0) })
			:Play()
	end
	t2.Completed:Wait()
	if prize then
		task.delay(0.6, function()
			prize:Destroy()
		end)
	end
end

local function clawTick()
	local folder = venueFolder("Claws")
	if not folder then
		return
	end
	for id in claws do
		local v = folder:GetAttribute(tostring(id))
		if type(v) == "string" and v ~= lastClawSeen[id] then
			local first = lastClawSeen[id] == nil
			lastClawSeen[id] = v
			if not first then
				local win = string.sub(v, -1) == "1"
				task.spawn(playClaw, id, win)
			end
		end
	end
end

------------------------------------------------------------------------
-- 사진관
------------------------------------------------------------------------

local photoBusy = false

local function takePhoto(anchor: BasePart)
	if photoBusy then
		return
	end
	local stand = anchor:GetAttribute("Park_PhotoStand")
	local camPos = anchor:GetAttribute("Park_PhotoCam")
	local character = Players.LocalPlayer.Character
	if typeof(stand) ~= "Vector3" or typeof(camPos) ~= "Vector3" or not character then
		return
	end
	photoBusy = true
	local camera = workspace.CurrentCamera
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		character:PivotTo(CFrame.lookAt(stand, Vector3.new(camPos.X, stand.Y, camPos.Z)))
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(camPos, stand + Vector3.new(0, 1.2, 0))
	local gui = Ui.ScreenGui("ParkPhoto", 60)
	gui.IgnoreGuiInset = true
	local count = Ui.Text(gui, "", UDim2.fromOffset(200, 200), UDim2.new(0.5, -100, 0.5, -100), {
		Font = Ui.FontTitle,
		Color = Ui.Colors.White,
		Stroke = Ui.Colors.Pink,
	})
	for n = 3, 1, -1 do
		count.Text = tostring(n)
		Ui.Pop(count)
		task.wait(0.8)
	end
	count.Text = ""
	-- 다른 UI 숨기기
	local hidden: { ScreenGui } = {}
	for _, g in Players.LocalPlayer.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
	-- v11: 진짜 사진 찍어 앨범에 (같이 찍힌 사람 = 서 있는 자리 12스터드 안)
	local people: { number } = {}
	for _, pl in Players:GetPlayers() do
		local c = pl.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") and (r.Position - stand).Magnitude < 12 then
			table.insert(people, pl.UserId)
		end
	end
	local spotName = anchor:GetAttribute("Park_PhotoName")
	local captured = false
	PhotoAlbum.Capture(
		if type(spotName) == "string" then spotName else Text.Format("Album_DefaultSpot"),
		people,
		function()
			captured = true
		end
	)
	local waitStart = os.clock()
	while not captured and os.clock() - waitStart < 1 do
		task.wait()
	end
	local flash = Ui.Frame(gui, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.new(1, 1, 1), 0)
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	sound.Parent = gui
	sound:Play()
	TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	task.wait(2.4)
	for _, g in hidden do
		g.Enabled = true
	end
	gui:Destroy()
	camera.CameraType = Enum.CameraType.Custom
	Ui.Toast(Text.Format("Album_Saved"), Ui.Colors.Pink)
	photoBusy = false
end

-- v13h: 순방향과 역방향 기억 게임. 점수는 로컬 기록이며 결제·재화와 무관하다.
local playing = false
local function memoryGame(reverse: boolean, anchor: BasePart)
	if playing then return end
	playing = true
	local gui = Ui.ScreenGui("ParkMemory", 25, true)
	local frame = Ui.Frame(gui, UDim2.fromScale(0.68, 0.46), UDim2.fromScale(0.16, 0.24), Color3.fromRGB(23, 19, 50))
	Ui.Corner(frame, 0, 16)
	local title = Ui.Text(frame, "", UDim2.fromScale(0.76, 0.23), UDim2.fromScale(0.05, 0.08), {Font = Ui.FontBold, Color = Ui.Colors.White})
	local function close()
		if gui.Parent then gui:Destroy() playing = false end
	end
	Ui.Button(frame, "×", UDim2.fromScale(0.11, 0.24), UDim2.fromScale(0.85, 0.055), Ui.Colors.Pink, Ui.Colors.Lavender, close)
	local keys: {TextButton} = {}
	local pattern: {number} = {}
	local input, round = 0, 0
	local function flash(i: number)
		local button = keys[i]
		button.BackgroundTransparency = 0
		Ui.SetButtonText(button, "★")
		Social.Chime(({1, 1.25, 1.5})[i])
		task.delay(0.23, function()
			if button.Parent then
				button.BackgroundTransparency = 0.57
				Ui.SetButtonText(button, tostring(i))
			end
		end)
	end
	local function show()
		round += 1
		table.insert(pattern, math.random(1, 3))
		title.Text = tostring(round) .. "/5  ·  " .. Text.Format("EchoWatch")
		task.wait(0.7)
		for _, note in pattern do
			if not gui.Parent then return end
			flash(note)
			task.wait(0.55)
		end
		if not gui.Parent then return end
		title.Text = Text.Format(if reverse then "ReverseKeys" else "RepeatKeys")
		input = 1
	end
	for i, color in {Ui.Colors.Pink, Ui.Colors.Sky, Ui.Colors.Lavender} do
		local b = Ui.Button(frame, tostring(i), UDim2.fromScale(0.27, 0.45), UDim2.fromScale(0.055 + (i - 1) * 0.31, 0.4), color, color, function()
			if input == 0 then return end
			flash(i)
			local correct = pattern[if reverse then #pattern + 1 - input else input] == i
			if not correct or (input == #pattern and round == 5) then
				input = 0
				title.Text = if correct then Text.Format("EchoWin") else Text.Format("EchoFail", {n = round - 1})
				task.delay(2, close)
			elseif input == #pattern then
				input = 0
				task.spawn(show)
			else
				input += 1
			end
		end)
		b.BackgroundTransparency = 0.57
		keys[i] = b
		table.insert(pattern, math.random(1, 3))
	end
	task.spawn(show)
	while gui.Parent and task.wait(0.4) do
		local char = game:GetService("Players").LocalPlayer.Character
		if not char or not anchor.Parent or (char:GetPivot().Position - anchor.Position).Magnitude > 14 then close() end
	end
end

function VenueClient.Start()
	local overlay = Ui.ScreenGui("ParkLyrics", 7, true)
	caption = Ui.Text(overlay, "", UDim2.fromScale(0.48, 0.075), UDim2.fromScale(0.26, 0.19), {Font = Ui.FontBold, Color = Ui.Colors.White})
	caption.BackgroundTransparency = 0.18
	caption.BackgroundColor3 = Color3.fromRGB(31, 22, 58)
	Ui.Corner(caption, 0, 8)
	caption.Visible = false
	progress = Ui.Frame(caption, UDim2.new(), UDim2.fromScale(0, 0.925), Ui.Colors.Pink)
	for _, d in workspace:GetDescendants() do
		watch(d)
	end
	workspace.DescendantAdded:Connect(watch)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local kind = prompt:GetAttribute("Park_Prompt")
		local machine = prompt.Parent
		if kind == "DanceStart" then
			task.spawn(dance)
		elseif kind == "Chords" and machine and machine:IsA("BasePart") then
			local note = tonumber(machine:GetAttribute("Park_Note")) or 1
			Social.Chime(({0.75,0.89,1,1.125,1.335,1.5})[note])
			local c = machine.Color
			machine.Color = Color3.new(1,1,1)
			task.delay(0.32,function() if machine.Parent then machine.Color = c end end)
		elseif (kind == "Echo" or kind == "Orbit") and machine and machine:IsA("BasePart") then
			task.spawn(memoryGame, kind == "Orbit", machine)
		elseif kind == "Photo" then
			local anchor = prompt.Parent
			if anchor and anchor:IsA("BasePart") then
				task.spawn(takePhoto, anchor)
			end
		end
	end)
	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		karaokeTick(dt)
		acc += dt
		if acc > 0.25 then
			acc = 0
			topicTick()
			clawTick()
		end
	end)
end

return VenueClient
