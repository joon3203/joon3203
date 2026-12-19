--!strict
-- v13f: 손들기와 함성 버튼을 탑승 안내에 맞춰 배치한다.
--[[
	Thrill — 놀이기구 탈 때의 스릴 (v10, 2026-12-05).

	  버튼 (탄 동안 화면 아래): 🙌 손들기(H, 켜고 끄기) · 😱 소리 지르기(G)
	    → Net.Request "HandsUp"(bool) / "Scream" → 서버가 Player Attribute로 모두에게 (Poses가 그림)
	  화면 효과 (내가 탄 동안만, 놀이기구마다 다르게 Strength)
	    - 빠를수록 시야각(FOV)이 넓어짐 (속도감)
	    - 급하게 꺾이거나 떨어질 때 화면 흔들림
	    - 빠르게 떨어지는 순간 바람 소리 + 주변 사람들 비명 (나만 들림)
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Config = require(ReplicatedStorage.Game.Config)
local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local Thrill = {}

local SFX = Config.Game.Sfx
local BASE_FOV = 70
-- 놀이기구별 스릴 세기 (FOV·흔들림·비명 기준)
local STRENGTH: { [string]: number } = {
	NightLoop = 1.3,
	StarCruiser = 1.1,
	PirateShip = 1.2,
	ThunderSwing = 1.1, -- v12
	CometSpin = 0.9, -- v12
	DesertBoat = 0.5,
	Balloon = 0.3,
	Monorail = 0.3,
	Carousel = 0.15,
	StormViking = 1.0, -- v13 지하 새 놀이기구
	NeonRush = 1.0,
	DragonCoaster = 0.5,
	CloudCarousel = 0.15,
}

local me = Players.LocalPlayer
local handsUp = false
local lastScream = 0

local function play(id: number, volume: number)
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

local function setHands(on: boolean)
	handsUp = on
	Store.Send("HandsUp", on)
end

-- v11: 내릴 때 서버가 손을 내려도 여기 값이 true로 남아 다음 놀이기구에서 "눌러도 안 되던" 버그
--      → 지금 실제 상태(Attribute)를 보고 반대로 바꾼다
local function toggleHands()
	setHands(me:GetAttribute("Park_HandsUp") ~= true)
end

local function scream()
	if os.clock() - lastScream < 1.6 then
		return
	end
	lastScream = os.clock()
	Store.Send("Scream")
end

function Thrill.Start()
	local gui = Ui.ScreenGui("ParkThrill", 9, Ui.IsTouch())
	local row = Ui.Frame(gui, UDim2.fromOffset(300, 46), UDim2.new(0.5, -150, 1, -188), Ui.Colors.White, 1)
	row.Visible = false
	local handsBtn = Ui.Button(
		row,
		Ui.KeyHint(Text.Format("Ride_HandsUp")),
		UDim2.fromOffset(144, 44),
		UDim2.fromOffset(0, 0),
		Ui.Colors.Sky,
		Ui.Colors.Lavender,
		toggleHands
	)
	Ui.Button(
		row,
		Ui.KeyHint(Text.Format("Ride_Scream")),
		UDim2.fromOffset(144, 44),
		UDim2.fromOffset(156, 0),
		Ui.Colors.Pink,
		Color3.fromRGB(240, 100, 150),
		scream
	)
	if Ui.IsTouch() then
		local function resize()
			local w,bottom = Ui.RideLayout(gui.AbsoluteSize.X,gui.AbsoluteSize.Y)
			w = math.min(300,w)
			row.Size = UDim2.fromOffset(w,44)
			row.Position = UDim2.new(0.5,-w/2,1,-bottom-101)
			for _, child in row:GetChildren() do
				if child:IsA("TextButton") then
					child.Size = UDim2.fromOffset(w/2-4,44)
					child.Position = UDim2.fromOffset(if child==handsBtn then 0 else w/2+4,0)
				end
			end
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
		resize()
	end
	ContextActionService:BindAction("ParkHandsUp", function(_, state)
		if state == Enum.UserInputState.Begin and me:GetAttribute("Park_Ride") then
			toggleHands()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.H)
	ContextActionService:BindAction("ParkScream", function(_, state)
		if state == Enum.UserInputState.Begin and me:GetAttribute("Park_Ride") then
			scream()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.G)

	local lastPos: Vector3? = nil
	local lastVel = Vector3.zero
	local shake = 0
	local fovNow = BASE_FOV
	local lastWhoosh = 0
	local lastCrowd = 0
	local wasRiding = false
	RunService:BindToRenderStep("ParkThrill", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		local cam = workspace.CurrentCamera
		local id = me:GetAttribute("Park_Ride")
		local character = me.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local riding = type(id) == "string" and root ~= nil and root:IsA("BasePart")
		row.Visible = riding
		if not riding then
			if wasRiding then
				handsUp = false
				lastPos = nil
				cam.FieldOfView = BASE_FOV
			end
			wasRiding = false
			return
		end
		wasRiding = true
		Ui.SetButtonText(handsBtn, Ui.KeyHint(Text.Format(if handsUp then "Ride_HandsDown" else "Ride_HandsUp")))
		local def = RideDefs.Get(id :: string)
		local k = if def then STRENGTH[def.Id] or 0.5 else 0.5
		local pos = (root :: BasePart).Position
		local vel = if lastPos and dt > 0 then (pos - lastPos) / dt else Vector3.zero
		lastPos = pos
		if vel.Magnitude > 400 then -- 순간이동(탑승 시작) 프레임은 무시
			vel = lastVel
		end
		local acc = if dt > 0 then (vel - lastVel).Magnitude / dt else 0
		lastVel = lastVel:Lerp(vel, math.min(1, dt * 12))
		local speed = vel.Magnitude
		-- 속도감 FOV
		local want = BASE_FOV + math.clamp((speed - 12) * 0.2 * k, 0, 12 * k) -- v13: 화면 늘어남도 줄임
		fovNow += (want - fovNow) * math.min(1, dt * 4)
		cam.FieldOfView = fovNow
		-- 급가속·급회전 흔들림
		-- v13: 사용자 요청 "흔들리는 거 줄여" → 세기 1/3, 느리게(덜 덜덜거리게), 큰 가속에서만
		shake = math.max(shake * math.exp(-dt * 6), math.clamp((acc - 70) / 600, 0, 0.35) * k)
		if shake > 0.02 then
			local t = os.clock() * 14
			cam.CFrame = cam.CFrame
				* CFrame.Angles(
					math.noise(t, 1) * shake * 0.02,
					math.noise(t, 2) * shake * 0.02,
					math.noise(t, 3) * shake * 0.01
				)
		end
		-- 빠르게 떨어질 때: 바람 + (센 놀이기구면) 다 같이 비명
		local now = os.clock()
		if vel.Y < -38 and k >= 0.9 then
			if now - lastWhoosh > 3 then
				lastWhoosh = now
				play(SFX.Whoosh, 0.7)
			end
			if now - lastCrowd > 10 then
				lastCrowd = now
				play(SFX.CrowdScream, 0.45)
			end
		end
	end)
end

return Thrill
