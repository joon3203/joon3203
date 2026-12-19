--!strict
--[[
	Sky — 매 프레임 공원 시각을 계산해 Lighting을 부드럽게 바꾼다 (서버 1초 갱신보다 자연스럽게).
	시간대별 색: 낮(맑은 하늘) → 노을(주황·분홍) → 밤(남보라, 네온이 돋보이게).
	Spin: Attribute "Park_Spin"(초당 도)이 붙은 파트를 로컬에서 천천히 돌린다 (지구본 등).
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Game.Config)
local DayClock = require(ReplicatedStorage.Game.DayClock)

local Sky = {}

type Look = {
	ambient: Color3,
	outdoor: Color3,
	atmo: Color3,
	decay: Color3,
	density: number,
	tint: Color3,
	brightness: number,
	exposure: number,
}

-- 시각(0~24) → 모습. 사이 값은 보간
local KEYS: { { number | Look } } = {
	{
		0,
		{
			ambient = Color3.fromRGB(70, 66, 110),
			outdoor = Color3.fromRGB(80, 80, 140),
			atmo = Color3.fromRGB(60, 60, 110),
			decay = Color3.fromRGB(40, 40, 80),
			density = 0.34,
			tint = Color3.fromRGB(210, 210, 255),
			brightness = 1.2,
			exposure = 0.35,
		},
	},
	{
		5.6,
		{
			ambient = Color3.fromRGB(70, 66, 110),
			outdoor = Color3.fromRGB(80, 80, 140),
			atmo = Color3.fromRGB(60, 60, 110),
			decay = Color3.fromRGB(40, 40, 80),
			density = 0.34,
			tint = Color3.fromRGB(210, 210, 255),
			brightness = 1.2,
			exposure = 0.35,
		},
	},
	{
		7,
		{
			ambient = Color3.fromRGB(120, 110, 120),
			outdoor = Color3.fromRGB(160, 140, 140),
			atmo = Color3.fromRGB(255, 200, 180),
			decay = Color3.fromRGB(160, 120, 140),
			density = 0.3,
			tint = Color3.fromRGB(255, 236, 226),
			brightness = 2.2,
			exposure = 0.15,
		},
	},
	{
		10,
		{
			ambient = Color3.fromRGB(156, 142, 128),
			outdoor = Color3.fromRGB(164, 160, 156),
			atmo = Color3.fromRGB(200, 220, 255),
			decay = Color3.fromRGB(120, 150, 200),
			density = 0.26,
			tint = Color3.fromRGB(255, 246, 230),
			brightness = 2.6,
			exposure = -0.1,
		},
	},
	{
		15.5,
		{
			ambient = Color3.fromRGB(156, 142, 128),
			outdoor = Color3.fromRGB(164, 160, 156),
			atmo = Color3.fromRGB(200, 220, 255),
			decay = Color3.fromRGB(120, 150, 200),
			density = 0.26,
			tint = Color3.fromRGB(255, 246, 230),
			brightness = 2.6,
			exposure = -0.1,
		},
	},
	{
		17.6,
		{
			ambient = Color3.fromRGB(130, 100, 110),
			outdoor = Color3.fromRGB(190, 130, 120),
			atmo = Color3.fromRGB(255, 170, 140),
			decay = Color3.fromRGB(190, 100, 140),
			density = 0.34,
			tint = Color3.fromRGB(255, 220, 200),
			brightness = 2.2,
			exposure = 0.18,
		},
	},
	{
		19,
		{
			ambient = Color3.fromRGB(110, 86, 120),
			outdoor = Color3.fromRGB(150, 100, 140),
			atmo = Color3.fromRGB(230, 130, 150),
			decay = Color3.fromRGB(110, 70, 130),
			density = 0.36,
			tint = Color3.fromRGB(255, 210, 220),
			brightness = 1.6,
			exposure = 0.28,
		},
	},
	{
		20.4,
		{
			ambient = Color3.fromRGB(70, 66, 110),
			outdoor = Color3.fromRGB(80, 80, 140),
			atmo = Color3.fromRGB(60, 60, 110),
			decay = Color3.fromRGB(40, 40, 80),
			density = 0.34,
			tint = Color3.fromRGB(210, 210, 255),
			brightness = 1.2,
			exposure = 0.35,
		},
	},
	{
		24,
		{
			ambient = Color3.fromRGB(70, 66, 110),
			outdoor = Color3.fromRGB(80, 80, 140),
			atmo = Color3.fromRGB(60, 60, 110),
			decay = Color3.fromRGB(40, 40, 80),
			density = 0.34,
			tint = Color3.fromRGB(210, 210, 255),
			brightness = 1.2,
			exposure = 0.35,
		},
	},
}

-- 돔 안 조명 (시각과 상관없이 따뜻하게)
local INDOOR: Look = {
	ambient = Color3.fromRGB(150, 132, 122),
	outdoor = Color3.fromRGB(168, 152, 144),
	atmo = Color3.fromRGB(255, 236, 220),
	decay = Color3.fromRGB(255, 220, 200),
	density = 0.12,
	tint = Color3.fromRGB(255, 244, 232),
	brightness = 2,
	exposure = 0.12,
}

-- 지하 1층 (언더랜드): 천장이 낮아서 안개를 거의 없앤다 (v8: 먼 바닥·천장이 뿌연 하늘처럼 보이던 문제)
local UNDER: Look = {
	ambient = Color3.fromRGB(150, 134, 140),
	outdoor = Color3.fromRGB(128, 118, 128),
	atmo = Color3.fromRGB(240, 226, 230),
	decay = Color3.fromRGB(200, 180, 190),
	density = 0.02,
	tint = Color3.fromRGB(255, 244, 240),
	brightness = 1.4,
	exposure = 0.1,
}

local function blend(a: Look, b: Look, t: number): Look
	return {
		ambient = a.ambient:Lerp(b.ambient, t),
		outdoor = a.outdoor:Lerp(b.outdoor, t),
		atmo = a.atmo:Lerp(b.atmo, t),
		decay = a.decay:Lerp(b.decay, t),
		density = a.density + (b.density - a.density) * t,
		tint = a.tint:Lerp(b.tint, t),
		brightness = a.brightness + (b.brightness - a.brightness) * t,
		exposure = a.exposure + (b.exposure - a.exposure) * t,
	}
end

local function lookAt(clock: number): Look
	for i = 1, #KEYS - 1 do
		local t0 = KEYS[i][1] :: number
		local t1 = KEYS[i + 1][1] :: number
		if clock >= t0 and clock <= t1 then
			local a = KEYS[i][2] :: Look
			local b = KEYS[i + 1][2] :: Look
			local t = if t1 > t0 then (clock - t0) / (t1 - t0) else 0
			return {
				ambient = a.ambient:Lerp(b.ambient, t),
				outdoor = a.outdoor:Lerp(b.outdoor, t),
				atmo = a.atmo:Lerp(b.atmo, t),
				decay = a.decay:Lerp(b.decay, t),
				density = a.density + (b.density - a.density) * t,
				tint = a.tint:Lerp(b.tint, t),
				brightness = a.brightness + (b.brightness - a.brightness) * t,
				exposure = a.exposure + (b.exposure - a.exposure) * t,
			}
		end
	end
	return KEYS[1][2] :: Look
end

-- Server clock synchronizes the choreography. Particles stay local.
local function nightShow()
 local stage=Config.Game.Map.Island.Center+Vector3.new(-44,5,-132)
 local colors={Color3.fromRGB(255,185,75),Color3.fromRGB(255,85,146),Color3.fromRGB(82,231,255),Color3.fromRGB(186,137,255)}
 local function bloom(p:Vector3,c:Color3,speed:number,count:number)
  local holder=Instance.new("Part")
  holder.Name="ParkStarlight"
  holder.Size=Vector3.one
  holder.Transparency=1
  holder.Anchored=true
  holder.CanCollide=false
  holder.CanQuery=false
  holder.CanTouch=false
  holder.Position=p
  local stars=Instance.new("ParticleEmitter")
  stars.Enabled=false
  stars.Texture="rbxasset://textures/particles/sparkles_main.dds"
  stars.Color=ColorSequence.new(c,Color3.fromRGB(255,231,167))
  stars.LightEmission=1
  stars.LightInfluence=0
  stars.SpreadAngle=Vector2.new(180,180)
  stars.Speed=NumberRange.new(speed*0.86,speed)
  stars.Drag=1.1
  stars.Acceleration=Vector3.new(0,-17,0)
  stars.Lifetime=NumberRange.new(1.6,2.5)
  stars.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.24,4),NumberSequenceKeypoint.new(1,0)})
  stars.Parent=holder
  holder.Parent=workspace
  game:GetService("Debris"):AddItem(holder,3)
  stars:Emit(count)
 end
 local last=-1
 while true do
  local _,segment,progress=DayClock.Now()
  local cam=workspace.CurrentCamera
  if segment=="Night" and cam and (cam.CFrame.Position-stage).Magnitude<650 then
   local beat=math.floor(progress*180)
   local n=beat%30
   if beat~=last and n<12 then
    local index=(n*5)%6
    local pos=stage+Vector3.new((index-2.5)*26,110+(n%3)*26,-25)
    bloom(pos,colors[n%4+1],62,70)
    if n>=9 then
     bloom(pos,colors[1],32,45)
     bloom(stage+Vector3.new((2.5-index)*26,175,-45),colors[(n+2)%4+1],82,90)
    end
   end
   last=beat
  else
   last=-1
  end
  task.wait(0.25)
 end
end

function Sky.Start()
 task.spawn(nightShow)
	local spinners: { [BasePart]: number } = {}
	local function watch(part: Instance)
		if part:IsA("BasePart") then
			local rate = part:GetAttribute("Park_Spin")
			if type(rate) == "number" then
				spinners[part] = rate
			end
		end
	end
	for _, d in workspace:GetDescendants() do
		watch(d)
	end
	workspace.DescendantAdded:Connect(watch)
	workspace.DescendantRemoving:Connect(function(d: Instance)
		if d:IsA("BasePart") then
			spinners[d] = nil
		end
	end)

	local accum = 0
	local indoor = 0 -- 0 = 바깥, 1 = 돔 안 (부드럽게 바뀜)
	local under = 0 -- 1 = 지하 1층
	local dome = Config.Game.Map.Dome
	RunService.RenderStepped:Connect(function(dt: number)
		accum += dt
		local clock = DayClock.Now()
		Lighting.ClockTime = clock
		if accum >= 0.1 then
			local step = accum
			accum = 0
			-- v8: 실내 테마파크는 밤에도 따뜻한 조명 (바깥 밤빛 때문에 홀 전체가 파랗게 보이던 문제)
			local cam = workspace.CurrentCamera
			local p = if cam then cam.CFrame.Position else Vector3.zero
			local inside = math.abs(p.X) < dome.HalfX and math.abs(p.Z) < dome.HalfZ and p.Y < dome.RoofTop
			indoor = math.clamp(indoor + (if inside then step else -step) * 1.5, 0, 1)
			local look = lookAt(clock)
			if indoor > 0 then
				look = blend(look, INDOOR, indoor)
			end
			local below = inside and p.Y < dome.FloorY[1] - 3
			under = math.clamp(under + (if below then step else -step) * 3, 0, 1)
			if under > 0 then
				look = blend(look, UNDER, under)
			end
			Lighting.Ambient = look.ambient
			Lighting.OutdoorAmbient = look.outdoor
			Lighting.Brightness = look.brightness
			Lighting.ExposureCompensation = look.exposure
			local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
			if atmo then
				atmo.Color = look.atmo
				atmo.Decay = look.decay
				atmo.Density = look.density
				atmo.Haze = 1.2 * (1 - under)
			end
			local grade = Lighting:FindFirstChild("ParkGrade")
			if grade and grade:IsA("ColorCorrectionEffect") then
				grade.TintColor = look.tint
			end
		end
		for part, rate in spinners do
			part.CFrame = part.CFrame * CFrame.Angles(0, math.rad(rate) * dt, 0)
		end
	end)
end

return Sky
