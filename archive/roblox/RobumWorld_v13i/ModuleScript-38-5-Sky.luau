--!strict
-- v13f: 야간 하늘과 호수 공연을 관객 위치에 맞춰 표시한다.
-- v13e: 시간에 맞춘 대형 시계와 구름다리 야간 연출을 추가한다.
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
			density = 0.265,
			tint = Color3.fromRGB(228, 230, 255),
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
			density = 0.265,
			tint = Color3.fromRGB(228, 230, 255),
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
			density = 0.265,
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
			density = 0.265,
			tint = Color3.fromRGB(228, 230, 255),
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
			density = 0.265,
			tint = Color3.fromRGB(228, 230, 255),
			brightness = 1.2,
			exposure = 0.35,
		},
	},
}

-- 돔 안 조명 (시각과 상관없이 따뜻하게)
local INDOOR: Look = {
	ambient = Color3.fromRGB(127, 128, 145),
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
	tint = Color3.fromRGB(249, 247, 255),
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

-- v13e: 공원 시각에 맞춰 주변 관객에게만 공연을 그려 서버 복제를 줄인다.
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
		stars:Emit(if game:GetService("UserInputService").TouchEnabled then math.ceil(count*0.55) else count)
	end
	local function rise(from:Vector3,to:Vector3,color:Color3,finale:boolean)
		local spark = Instance.new("Part")
		spark.Name = "SkyPearl"
		spark.Anchored = true
		spark.CanCollide = false
		spark.CanTouch = false
		spark.CanQuery = false
		spark.Shape = Enum.PartType.Ball
		spark.Size = Vector3.one*1.25
		spark.Position = from
		spark.Material = Enum.Material.Neon
		spark.Color = color
		local left = Instance.new("Attachment")
		left.Position = Vector3.new(-0.55,0,0)
		left.Parent = spark
		local right = Instance.new("Attachment")
		right.Position = Vector3.new(0.55,0,0)
		right.Parent = spark
		local ribbon = Instance.new("Trail")
		ribbon.Attachment0 = left
		ribbon.Attachment1 = right
		ribbon.Lifetime = 0.45
		ribbon.FaceCamera = true
		ribbon.Color = ColorSequence.new(color)
		ribbon.Transparency = NumberSequence.new(0,1)
		ribbon.LightEmission = 1
		ribbon.Parent = spark
		spark.Parent = workspace
		game:GetService("Debris"):AddItem(spark,2)
		local flight = game:GetService("TweenService"):Create(spark,TweenInfo.new(1.15,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Position=to})
		flight:Play()
		task.delay(1.15,function()
			if not spark.Parent then return end
			spark.Transparency = 1
			bloom(to,color,62,68)
			if finale then bloom(to,colors[1],30,36) end
		end)
	end
	local last=-1
	while true do
		local _,segment,progress=DayClock.Now()
		local cam=workspace.CurrentCamera
		if segment=="Night" and cam and cam.CFrame.Position.Z < -190 and (cam.CFrame.Position-stage).Magnitude<650 then
			local beat=math.floor(progress*180)
			local n=beat%30
			if beat~=last and n<12 then
				local index=(n*5)%6
				local pos=stage+Vector3.new((index-2.5)*26,110+(n%3)*26,-25)
				rise(stage+Vector3.new(index*8-20,0,0),pos,colors[n%4+1],n>=9)
				if n>=9 then
					rise(stage+Vector3.new(20-index*8,0,0),stage+Vector3.new((2.5-index)*26,175,-45),colors[(n+2)%4+1],true)
				end
			end
			last=beat
		else
			last=-1
		end
		task.wait(0.25)
	end
end

-- v13f: 호수 분수는 가까이 왔을 때만 만든다. 포물선의 끝점은 수면에 고정하고 높이만 바꾼다.
local function lakeBallet()
	local touch = game:GetService("UserInputService").TouchEnabled or
		(RunService:IsStudio() and workspace:GetAttribute("Park_ForceTouch")==true)
	local center = Vector3.new(0,Config.Game.Map.Lake.WaterTop,-285)
	local root: Part? = nil
	type WaterJet = { core: Beam, veil: Beam?, phase: number, side: number, tip: Attachment }
	local jets: {WaterJet} = {}
	local pearl = Color3.fromRGB(255,236,180)
	local cyan = Color3.fromRGB(77,220,255)
	local violet = Color3.fromRGB(171,128,255)
	local coral = Color3.fromRGB(255,113,157)
	local function build()
		local anchor = Instance.new("Part")
		anchor.Name = "AuroraMist"
		anchor.Anchored = true
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.Position = center
		anchor.Parent = workspace
		root = anchor
		local function node(position: Vector3, sign: number): Attachment
			local tip = Instance.new("Attachment")
			tip.CFrame = CFrame.new(position)*CFrame.Angles(0,0,sign*math.pi/2)
			tip.Parent = anchor
			return tip
		end
		local half = if touch then 3 else 5
		for side = -1, 1, 2 do
			for i = -half,half do
				local u = i/half
				local base = node(Vector3.new(side*(59+11*math.abs(u)),-1.1,u*40),1)
				local tip = node(Vector3.new(side*22,-1.1,u*32),-1)
				local function channel(width: number, alpha: number): Beam
					local beam = Instance.new("Beam")
					beam.Attachment0 = base
					beam.Attachment1 = tip
					beam.FaceCamera = true
					beam.Width0 = width
					beam.Width1 = width*0.46
					beam.Segments = if touch then 12 else 20
					beam.Transparency = NumberSequence.new(alpha,math.min(1,alpha+0.33))
					beam.LightEmission = 0.65
					beam.LightInfluence = 0.15
					beam.Parent = anchor
					return beam
				end
				table.insert(jets,{core=channel(1.24,0.17),veil=if touch then nil else channel(3.7,0.65),phase=u,side=side,tip=tip})
			end
		end
	end
	local function hide()
		if root then root:Destroy() end
		root = nil
		table.clear(jets)
	end
	while true do
		local camera = workspace.CurrentCamera
		local p = if camera then camera.CFrame.Position else Vector3.zero
		local near = (p-center).Magnitude < (if touch then 324 else 485)
		if near and (p.Z < -192 or p.Y>162) and p.Y > -12 then
			if not root then build() end
			local _,segment,progress = DayClock.Now()
			local now = workspace:GetServerTimeNow()
			local night = segment=="Night"
			local beat = if night then progress*360%60 else now%60
			local chorus = night and beat<24
			local power = if chorus then 38 elseif night then 22 else 15
			for _,j in jets do
				local u = j.phase
				local wave = 0.5+0.5*math.cos(beat*math.pi-u*4.3)
				local sway = math.sin(beat*1.55+u*2.8)
				local h = 7+power*(0.25+0.75*wave)*(1-0.45*math.abs(u))
				local color = cyan:Lerp(violet,0.5+sway*0.5)
				if chorus then color = color:Lerp(coral,0.5+0.5*math.sin(beat*0.78+u*3)) end
				local gradient = ColorSequence.new(color,pearl)
				j.tip.Position = Vector3.new(j.side*(23+6*sway),-1.1,u*32)
				j.core.CurveSize0 = h*1.45
				j.core.CurveSize1 = h*1.21
				j.core.Color = gradient
				local veil = j.veil
				if veil then
					veil.CurveSize0 = h*1.45
					veil.CurveSize1 = h*1.21
					veil.Color = gradient
				end
			end
			task.wait(if touch then 0.08 else 0.05)
		else
			if root then hide() end
			task.wait(0.65)
		end
	end
end

-- v13f: 밤하늘의 얇은 색 띠. 북쪽 하늘과 돔 정면 위에서만 보이고 실내에서는 갱신을 멈춘다.
local function polarSky()
	local touch = game:GetService("UserInputService").TouchEnabled
	local veil = Instance.new("Part")
	veil.Name = "PolarVeil"
	veil.Transparency = 1
	veil.Anchored = true
	veil.CanCollide = false
	veil.CanQuery = false
	veil.CanTouch = false
	veil.Position = Vector3.new(0,244,-95)
	local rays: {Beam} = {}
	local edges: {Attachment} = {}
	local function node(x: number, y: number, z: number): Attachment
		local point = Instance.new("Attachment")
		point.Position = Vector3.new(x,y,z)
		point.Parent = veil
		table.insert(edges,point)
		return point
	end
	local tint = ColorSequence.new({
		ColorSequenceKeypoint.new(0,Color3.fromRGB(78,97,223)),
		ColorSequenceKeypoint.new(0.32,Color3.fromRGB(45,228,204)),
		ColorSequenceKeypoint.new(0.65,Color3.fromRGB(128,161,254)),
		ColorSequenceKeypoint.new(1,Color3.fromRGB(236,111,230)),
	})
	local layers = if touch then 4 else 7
	for half = 1,2 do
		for k = 1,layers do
			local z = if half==1 then -625 else 14
			local y = 24 + k*5
			local a = node(-425,y,z)
			local b = node(425,y-14,z)
			local beam = Instance.new("Beam")
			beam.Attachment0 = a
			beam.Attachment1 = b
			beam.Color = tint
			beam.LightEmission = 0.9
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Width0 = 6+k*4
			beam.Width1 = 8+k*5
			beam.Segments = if touch then 24 else 40
			beam.CurveSize0 = 370
			beam.CurveSize1 = 360
			beam.Enabled = false
			beam.Parent = veil
			table.insert(rays,beam)
		end
	end
	veil.Parent = workspace
	local last = -1
	while true do
		local cam = workspace.CurrentCamera
		local pos = if cam then cam.CFrame.Position else Vector3.zero
		local hour = DayClock.Now()
		local strength = math.clamp((math.abs(hour-12)-5.8)*0.72,0,1)
		local outdoor = math.abs(pos.Z)>200 or math.abs(pos.X)>280 or pos.Y>164
		local step = if outdoor then math.floor(strength*16+0.5) else 0
		if last~=step then
			for i,ray in rays do
				local k = (i-1)%layers
				local alpha = 1-(0.36-0.26*k/layers)*step/16
				ray.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(0.29,alpha),
					NumberSequenceKeypoint.new(0.62,alpha), NumberSequenceKeypoint.new(1,1),
				})
				ray.Enabled = step>0
			end
			last = step
		end
		if step>0 then
			local t = workspace:GetServerTimeNow()*0.32
			for i,point in edges do
				local k = math.ceil(i/2)
				local wave = 0.56+0.2*math.sin(t+k*0.18)+0.07*math.cos(t*1.5+i)
				point.Orientation = Vector3.new(0,12*math.sin(t*0.8+i*0.06),math.deg(wave))
			end
		end
		task.wait(if step==0 then 0.8 elseif touch then 0.14 else 0.08)
	end
end

function Sky.Start()
	task.spawn(nightShow)
	task.spawn(lakeBallet)
	task.spawn(polarSky)
	local hands: {[BasePart]:number} = {}
	local waves: {[BasePart]:number} = {}
	local warm = Color3.fromRGB(255,226,164)
	local aqua = Color3.fromRGB(92,223,255)
	local petal = Color3.fromRGB(255,147,196)
	local planets: {[BasePart]: CFrame} = {}
	local spinners: { [BasePart]: number } = {}
	local function watch(part: Instance)
		if part:IsA("BasePart") then
			local orbit = part:GetAttribute("Park_OrbitCF")
			if typeof(orbit) == "CFrame" then planets[part] = orbit end
			local rateHand = part:GetAttribute("DialRate")
			local phase = part:GetAttribute("WavePhase")
			if type(rateHand)=="number" then hands[part]=rateHand end
			if type(phase)=="number" then waves[part]=phase end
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
			hands[d] = nil
			waves[d] = nil
			spinners[d] = nil
			planets[d] = nil
		end
	end)

	local accum = 0
	local indoor = 0 -- 0 = 바깥, 1 = 돔 안 (부드럽게 바뀜)
	local crypt = 0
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
			-- v13e: 매 프레임 대신 하늘 갱신 주기에 맞춰 시침과 분침을 맞춘다.
			for hand, rate in hands do
				local center = hand:GetAttribute("DialCenter")
				if typeof(center)=="Vector3" then
					hand.CFrame = CFrame.new(center)*CFrame.Angles(0,0,-clock*rate*math.pi*2)*CFrame.new(0,hand.Size.Y/2,0)
				end
			end
			if (p-Vector3.new(0,10,-280)).Magnitude<410 then
				local time = workspace:GetServerTimeNow()
				local dusk = math.clamp((math.abs(clock-12)-5.6)/1.4,0,1)
				for piece, phase in waves do
					local u = 0.5+0.5*math.cos(time*1.9-phase)
					piece.Color = warm:Lerp(aqua:Lerp(petal,u),dusk)
				end
			end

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
			-- v13i: 묘실에 들어간 이용자의 화면만 어둡게 한다.
			local b = Config.Game.Map.Mummy
			local within = p.X>b.X1 and p.X<b.X2 and p.Z>b.Z1 and p.Z<b.Z2 and p.Y>b.Y and p.Y<b.Y+18
			crypt = math.clamp(crypt + step*(if within then 1.25 else -2.5),0,1)
			if crypt > 0 then
				look = blend(look, {
					ambient = Color3.fromRGB(35,33,47), outdoor = Color3.fromRGB(43,47,59),
					atmo = Color3.fromRGB(122,104,85), decay = Color3.fromRGB(52,40,41),
					density = 0.31, tint = Color3.fromRGB(240,218,203), brightness = 0.46, exposure = -0.48,
				},crypt)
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
				atmo.Haze = 0.8 * (1 - under)
			end
			local grade = Lighting:FindFirstChild("ParkGrade")
			if grade and grade:IsA("ColorCorrectionEffect") then
				grade.TintColor = look.tint
			end
		end
		-- v13i: 실제 고리의 로컬 평면을 따라 카메라 근처에서만 공전한다.
		local view = workspace.CurrentCamera
		if view then
			for planet,orbit in planets do
				if (view.CFrame.Position-orbit.Position).Magnitude < 155 then
					local r = tonumber(planet:GetAttribute("Park_OrbitRadius")) or 10
					local a = workspace:GetServerTimeNow()*(2.5/r)
					planet.Position = orbit:PointToWorldSpace(Vector3.new(math.cos(a)*r,0,math.sin(a)*r))
				end
			end
		end
		for part, rate in spinners do
			part.CFrame = part.CFrame * CFrame.Angles(0, math.rad(rate) * dt, 0)
		end
	end)
end

return Sky
