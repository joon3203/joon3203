--!strict
-- v13e: 눈과 네온의 밝은 부분이 뭉개지지 않도록 블룸과 색 보정을 조절한다.
--[[
	Environment — 조명 효과 + 하루 주기 (서버 쪽).

	- Lighting 효과(대기·블룸·색보정·햇살)를 만든다. 시간대별 색 변화는 클라이언트 Sky가 매 프레임 부드럽게 한다.
	- 서버도 1초마다 ClockTime을 맞춰 둔다 (클라이언트 스크립트가 늦게 떠도 시각이 맞게).
	- 밤이 되면 "Park_Night" 태그 파트의 빛(PointLight/SpotLight)을 켜고, 아침에 끈다.
	- 해질녘·밤이 시작될 때 모두에게 짧은 알림.
	Lighting.Technology = Future는 default.project.json에서 설정 (스크립트로는 못 바꿈).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local DayClock = require(ReplicatedStorage.Game.DayClock)
local Net = require(ReplicatedStorage.Game.Net)
local Kit = require(script.Parent.Kit)

local Environment = {}

local function effect<T>(className: string, name: string): T
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing :: any
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return created :: any
end

local function setLights(on: boolean)
	for _, part in CollectionService:GetTagged(Kit.NightTag) do
		for _, child in part:GetChildren() do
			if child:IsA("Light") then
				child.Enabled = on
			end
		end
	end
end

function Environment.Apply()
	Lighting.GeographicLatitude = 37 -- 서울 근처
	Lighting.Brightness = 2.4
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.8
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.37
	Lighting.ExposureCompensation = 0.15

	local atmosphere: Atmosphere = effect("Atmosphere", "ParkAtmosphere")
	atmosphere.Density = 0.28
	atmosphere.Offset = 0.2
	atmosphere.Glare = 0.3
	atmosphere.Haze = 1.2

	local bloom: BloomEffect = effect("BloomEffect", "ParkBloom")
	-- v11: 전구·네온이 반짝이게 (크리스마스 밤 느낌)
	bloom.Intensity = 0.39
	bloom.Size = 23
	bloom.Threshold = 1.48

	local rays: SunRaysEffect = effect("SunRaysEffect", "ParkSunRays")
	rays.Intensity = 0.035
	rays.Spread = 0.55

	local grade: ColorCorrectionEffect = effect("ColorCorrectionEffect", "ParkGrade")
	-- v11: 색감 진하게 (빨강·초록·금이 또렷하게)
	grade.Saturation = 0.13
	grade.Contrast = 0.085

	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		local s = Instance.new("Sky")
		s.Name = "ParkSky"
		s.SunAngularSize = 14
		s.MoonAngularSize = 9
		s.StarCount = 3000
		s.Parent = Lighting
	end

	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if not clouds then
		local c = Instance.new("Clouds")
		c.Cover = 0.45
		c.Density = 0.6
		c.Color = Color3.fromRGB(255, 250, 245)
		c.Parent = workspace.Terrain
	end
end

function Environment.Start()
	DayClock.InitServer()
	local notify = Remotes.Event(Net.Notify)
	local lastNight: boolean? = nil
	local lastSegment = ""
	task.spawn(function()
		while true do
			local clock, segment = DayClock.Now()
			Lighting.ClockTime = clock
			local night = DayClock.IsNight(clock)
			if night ~= lastNight then
				setLights(night)
				if night and lastNight ~= nil then
					notify:FireAllClients("Notify_NightStart")
				end
				lastNight = night
			end
			if segment ~= lastSegment then
				if segment == "Dusk" and lastSegment ~= "" then
					notify:FireAllClients("Notify_DuskStart")
				end
				lastSegment = segment
			end
			task.wait(1)
		end
	end)
	-- 맵이 늦게 생긴 빛(마네킹 등)도 지금 상태로 맞춘다
	CollectionService:GetInstanceAddedSignal(Kit.NightTag):Connect(function(part: Instance)
		local night = lastNight == true
		for _, child in part:GetChildren() do
			if child:IsA("Light") then
				child.Enabled = night
			end
		end
	end)
end

return Environment
