--!strict
--[[
	DayClock — 서버 시각(workspace:GetServerTimeNow)만으로 지금 공원 시각을 계산한다.
	서버와 모든 클라이언트가 같은 함수를 쓰므로 따로 동기화할 필요가 없다.

	DayClock.Now() → clock(0~24), segmentName("Day" | "Dusk" | "Night"), segmentProgress(0~1)
	DayClock.IsNight(clock) → 조명 켤 시간인지
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Game.Config)

local DayClock = {}

local cfg = Config.Game.DayCycle
local total = 0
for _, s in cfg.Segments do
	total += s.Seconds
end

-- Studio에서 시작 시각을 고정하고 싶을 때: 서버가 오프셋을 계산해 workspace Attribute로 알린다
-- (클라이언트마다 require 시각이 달라서 각자 계산하면 어긋난다)
local OFFSET_ATTR = "Park_ClockOffset"

function DayClock.InitServer()
	local offset = 0
	if RunService:IsStudio() and cfg.StudioStartClock then
		local target = cfg.StudioStartClock :: number
		local acc = 0
		for _, s in cfg.Segments do
			local t = target
			if t < s.From then
				t += 24
			end
			if t >= s.From and t < s.To then
				offset = acc + (t - s.From) / (s.To - s.From) * s.Seconds
				break
			end
			acc += s.Seconds
		end
		offset -= workspace:GetServerTimeNow() % total
	end
	workspace:SetAttribute(OFFSET_ATTR, offset)
end

function DayClock.CycleSeconds(): number
	return total
end

function DayClock.Now(): (number, string, number)
	if not cfg.Enabled then
		return 14, "Day", 0.5
	end
	local offset = workspace:GetAttribute(OFFSET_ATTR)
	local t = (workspace:GetServerTimeNow() + (if type(offset) == "number" then offset else 0)) % total
	for _, s in cfg.Segments do
		if t < s.Seconds then
			local p = t / s.Seconds
			local clock = (s.From + (s.To - s.From) * p) % 24
			return clock, s.Name, p
		end
		t -= s.Seconds
	end
	return 12, "Day", 0
end

function DayClock.IsNight(clock: number): boolean
	return clock >= cfg.NightFrom or clock < cfg.NightTo
end

return DayClock
