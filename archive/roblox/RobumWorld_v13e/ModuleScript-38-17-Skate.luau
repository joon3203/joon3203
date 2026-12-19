--!strict
--[[
	Skate — 스케이트 기술 버튼 (v10, 2026-12-05). 아이스링크에서 스케이트를 신으면(Activities) 화면 아래에 나타난다.

	  ⭐ 트리플 악셀 [Z] : 앞으로 뛰어올라 공중에서 3바퀴 반 → 뒤로 착지 (실제 악셀처럼 반 바퀴 더)
	  🌀 스핀        [X] : 제자리 회전, 점점 빨라졌다가 풀림 (팔은 위로)
	  🦢 아라베스크  [C] : 한쪽 다리 들고 팔 벌려 길게 미끄러지기
	회전은 내 캐릭터(클라이언트 소유)를 직접 돌리고, 팔 자세는 서버에 알려 모두가 보게 한다 (Park_Trick → Poses).
	스케이트 날 소리: 미끄러지는 속도만큼 커짐.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Config = require(ReplicatedStorage.Game.Config)
local Activities = require(script.Parent.Activities)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local Skate = {}

local me = Players.LocalPlayer
local SFX = Config.Game.Sfx

type Trick = { name: string, t0: number, dur: number, yaw0: number, turns: number, float: VectorForce? }
local active: Trick? = nil
local lastTrickEnd = 0

local function parts(): (BasePart?, Humanoid?)
	local c = me.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if r and r:IsA("BasePart") and h then
		return r, h
	end
	return nil, nil
end

local function whoosh(speed: number)
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. SFX.Whoosh
	s.Volume = 0.6
	s.PlaybackSpeed = speed
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

local function start(name: string)
	local root, humanoid = parts()
	if not root or not humanoid or active or not Activities.IsSkating() or os.clock() - lastTrickEnd < 0.3 then
		return
	end
	local look = root.CFrame.LookVector
	local yaw0 = math.atan2(-look.X, -look.Z)
	if name == "Axel" then
		if humanoid.FloorMaterial == Enum.Material.Air then
			return
		end
		-- v11: 점프 상태로 바꾼 뒤 위로 (그냥 속도만 주면 바닥에 붙어 안 뜨던 문제)
		--      + 공중에 있는 동안 중력을 45%만 받게 해서 체공 ~1.1초 → 3바퀴 반을 공중에서 다 돈다
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, 50, v.Z) + look * 6
		local att = root:FindFirstChild("SkateAttachment") :: Attachment?
		local float: VectorForce? = nil
		if att then
			local f = Instance.new("VectorForce")
			f.Name = "AxelFloat"
			f.Attachment0 = att
			f.RelativeTo = Enum.ActuatorRelativeTo.World
			f.ApplyAtCenterOfMass = true
			f.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity * 0.55, 0)
			f.Parent = root
			float = f
		end
		active = { name = "Axel" :: string, t0 = os.clock(), dur = 1.1, yaw0 = yaw0, turns = 3.5, float = float }
		whoosh(1.15)
	elseif name == "Spin" then
		active = { name = "Spin" :: string, t0 = os.clock(), dur = 3.2, yaw0 = yaw0, turns = 8 }
		whoosh(0.8)
	else
		active = { name = name, t0 = os.clock(), dur = 2.6, yaw0 = yaw0, turns = 0 }
	end
	humanoid.AutoRotate = false
	Store.Send("Trick", name)
end

-- 회전량 곡선: 스핀은 천천히 → 빠르게 → 풀림, 악셀은 공중에서 고르게
local function progress(t: Trick, a: number): number
	if t.name == "Spin" then
		-- 속도 곡선 sin(πa)를 적분한 꼴 (0→1)
		return (1 - math.cos(math.pi * a)) / 2
	end
	return a
end

local function step()
	local t = active
	if not t then
		return
	end
	local root, humanoid = parts()
	if not root or not humanoid then
		active = nil
		return
	end
	local a = math.clamp((os.clock() - t.t0) / t.dur, 0, 1)
	-- 악셀: 일찍 착지하면 바로 마무리 (남은 회전은 한 번에 맞춤)
	if t.name == "Axel" and os.clock() - t.t0 > 0.25 and humanoid.FloorMaterial ~= Enum.Material.Air then
		a = 1
	end
	if t.turns > 0 then
		local yaw = t.yaw0 + progress(t, a) * t.turns * math.pi * 2
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
	end
	if a >= 1 then
		if t.float then
			t.float:Destroy()
		end
		active = nil
		lastTrickEnd = os.clock()
		humanoid.AutoRotate = true
		if t.name == "Axel" then
			Ui.Toast(Text.Format("Skate_AxelDone"), Color3.fromRGB(255, 210, 90))
		end
	end
end

function Skate.Start()
	local gui = Ui.ScreenGui("ParkSkate", 9)
	local row = Ui.Frame(gui, UDim2.fromOffset(372, 48), UDim2.new(0.5, -186, 1, -136), Ui.Colors.White, 1)
	row.Visible = false
	type Def = { name: string, key: string, color: Color3 }
	local defs: { Def } = {
		{ name = "Axel", key = "Skate_Axel", color = Color3.fromRGB(255, 190, 60) },
		{ name = "Spin", key = "Skate_Spin", color = Ui.Colors.Sky },
		{ name = "Arabesque", key = "Skate_Arabesque", color = Ui.Colors.Pink },
	}
	for i, d in defs do
		Ui.Button(
			row,
			Ui.KeyHint(Text.Format(d.key)),
			UDim2.fromOffset(118, 46),
			UDim2.fromOffset((i - 1) * 127, 0),
			d.color,
			Ui.Colors.Lavender,
			function()
				start(d.name)
			end
		)
	end
	local keys = { [Enum.KeyCode.Z] = "Axel", [Enum.KeyCode.X] = "Spin", [Enum.KeyCode.C] = "Arabesque" }
	ContextActionService:BindAction("ParkSkateTrick", function(_, state, input)
		if state == Enum.UserInputState.Begin and Activities.IsSkating() then
			local name = keys[input.KeyCode]
			if name then
				start(name)
				return Enum.ContextActionResult.Sink
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C)

	-- 스케이트 날 소리 (반복, 속도만큼)
	local glide = Instance.new("Sound")
	glide.SoundId = "rbxassetid://" .. SFX.Skate
	glide.Looped = true
	glide.Volume = 0
	glide.Parent = SoundService
	local wasSkating = false
	local baseHip: number? = nil
	RunService.PreSimulation:Connect(step)
	RunService.Heartbeat:Connect(function()
		local skating = Activities.IsSkating()
		row.Visible = skating
		local root, humanoid = parts()
		if skating ~= wasSkating then
			wasSkating = skating
			if skating then
				glide:Play()
				-- 날 높이만큼 살짝 띄움 (R15만, 날이 얼음에 박혀 보이지 않게)
				if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then
					baseHip = humanoid.HipHeight
					humanoid.HipHeight += 0.3
				end
			else
				glide:Stop()
				if humanoid and baseHip then
					humanoid.HipHeight = baseHip
				end
				baseHip = nil
				if active and humanoid then
					humanoid.AutoRotate = true
					local f = (active :: Trick).float
					if f then
						f:Destroy()
					end
					active = nil
				end
			end
		end
		if skating and root then
			local v = root.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			glide.Volume = math.clamp(speed / 30, 0, 1) * 0.5
			glide.PlaybackSpeed = 0.9 + math.clamp(speed / 60, 0, 0.4)
		end
	end)
end

return Skate
