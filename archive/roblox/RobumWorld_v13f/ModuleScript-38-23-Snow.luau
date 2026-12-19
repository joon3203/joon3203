--!strict
-- v13f: 기기와 위치에 따라 눈 입자 수를 줄인다.
--[[
	Snow — 크리스마스 눈 (v11, 2026-12-05). 카메라 위에 눈 내리는 파티클 상자를 따라다니게 한다 (내 화면에서만).
	돔 안에서는 조금만(실내 장식 눈), 밖에서는 펑펑. 지하 1층은 별 천장이라 아주 조금.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Game.Config)

local Snow = {}

function Snow.Start()
	local dome = Config.Game.Map.Dome
	local box = Instance.new("Part")
	box.Name = "ParkSnowBox"
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.Transparency = 1
	box.Size = Vector3.new(120, 1, 120)
	box.Parent = workspace
	local fx = Instance.new("ParticleEmitter")
	fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	fx.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	fx.LightEmission = 0.3
	fx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0.18) })
	fx.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.15),
		NumberSequenceKeypoint.new(0.85, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	fx.Lifetime = NumberRange.new(7, 9)
	fx.Speed = NumberRange.new(5, 8)
	fx.SpreadAngle = Vector2.new(15, 15)
	fx.EmissionDirection = Enum.NormalId.Bottom
	fx.Acceleration = Vector3.new(0.8, 0, 0.4)
	fx.RotSpeed = NumberRange.new(-60, 60)
	fx.Rate = 0
	fx.Parent = box
	local touch = game:GetService("UserInputService").TouchEnabled or (RunService:IsStudio() and workspace:GetAttribute("Park_ForceTouch")==true)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed<0.1 then return end
		elapsed = 0
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local p = cam.CFrame.Position
		box.Position = p + Vector3.new(0, 34, 0)
		local inside = math.abs(p.X) < dome.HalfX and math.abs(p.Z) < dome.HalfZ and p.Y < dome.RoofTop
		local below = inside and p.Y < dome.FloorY[1] - 3
		local rate = if below then 0 elseif inside then 34 else 260
		fx.Rate = if touch then math.floor(rate*0.36) else rate
	end)
end

return Snow
