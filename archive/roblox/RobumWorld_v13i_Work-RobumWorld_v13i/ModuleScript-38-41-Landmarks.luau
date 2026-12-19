--!strict
--[[
	Landmarks — 핸드폰 지도·친구 위치("2F · 해적선 근처")에 쓰는 장소 목록 (v10, 2026-12-05).
	놀이기구는 RideDefs 대기줄 위치에서 자동으로, 나머지는 맵 실제 좌표(Studio에서 잰 값).
	층은 높이(Y)로 정한다 (v13i) 1F(0) / B1(-34) / B2(-68) / B3(-102) / B4 링크(-136).
]]

local RideDefs = require(script.Parent.RideDefs)
local Config = require(script.Parent.Config)
-- v13i: 층고가 바뀌어도 지도와 이동 기준은 같다.
local levels = Config.Game.Map.Dome

export type Landmark = { Ko: string, En: string, Icon: string, Pos: Vector3, Big: boolean? }

local Landmarks = {}

Landmarks.List = {
	{ Ko = "네온 스텝", En = "Neon Step", Icon = "♫", Pos = Vector3.new(0, levels.FloorY[2], 92) },
	{ Ko = "별빛 식당차", En = "Star Diner", Icon = "☕", Pos = Vector3.new(-148, levels.FloorY[3], 0) },
	{ Ko = "행성 악단", En = "Planet Ensemble", Icon = "🪐", Pos = Vector3.new(157, levels.FloorY[4], -42) },
	{ Ko = "정문", En = "Main Gate", Icon = "🚪", Pos = Vector3.new(0, 0, 200), Big = true },
	{ Ko = "교복 대여점", En = "Uniform Shop", Icon = "👔", Pos = Vector3.new(-93, 0, 180) },
	{ Ko = "머리띠 가게", En = "Headbands", Icon = "🎀", Pos = Vector3.new(83, 0, 180) },
	{ Ko = "아이스링크", En = "Ice Rink", Icon = "⛸️", Pos = Vector3.new(0, levels.B1Y, 0), Big = true },
	{ Ko = "노래방", En = "Karaoke", Icon = "🎤", Pos = Vector3.new(0, levels.B1Y, -91) },
	{ Ko = "링크 카페", En = "Rink Cafe", Icon = "☕", Pos = Vector3.new(0, levels.B1Y, 80) },
	{ Ko = "포토 스튜디오", En = "Photo Studio", Icon = "📸", Pos = Vector3.new(-180, levels.B1Y, 36) },
	{ Ko = "오락실", En = "Arcade", Icon = "🕹️", Pos = Vector3.new(-244, levels.FloorY[3], 36) },
	{ Ko = "푸드코트", En = "Food Court", Icon = "🍔", Pos = Vector3.new(-40, levels.FloorY[3], -180) },
	{ Ko = "스카이 스테이지", En = "Sky Stage", Icon = "🎶", Pos = Vector3.new(-40, levels.FloorY[4], 167) },
	{ Ko = "가든 스테이지", En = "Garden Stage", Icon = "🎶", Pos = Vector3.new(171, 0, 40) },
	{ Ko = "범퍼카", En = "Bumper Cars", Icon = "🚗", Pos = Vector3.new(76, levels.FloorY[2], -168), Big = true },
	{ Ko = "파라오의 무덤", En = "Pharaoh's Tomb", Icon = "🏺", Pos = Vector3.new(124, levels.FloorY[4], 89), Big = true },
} :: { Landmark }

-- 놀이기구 (대기줄 입구)
for _, def in RideDefs.List do
	local q = def.Queue
	if q then
		table.insert(Landmarks.List, { Ko = def.Ko, En = def.En, Icon = "🎢", Pos = q.Center, Big = true })
	end
end

-- 엘리베이터는 층마다
for _, x in { -60, 60 } do
	for _, y in { 0, levels.FloorY[2], levels.FloorY[3], levels.FloorY[4], levels.B1Y } do
		table.insert(
			Landmarks.List,
			{ Ko = "엘리베이터", En = "Elevator", Icon = "🛗", Pos = Vector3.new(x, y, 166) }
		)
	end
end

function Landmarks.FloorOf(y: number): number
	-- v13: 가장 가까운 층 (위층 바닥보다 2 아래까지는 그 층)
	local D = Config.Game.Map.Dome
	local best, bestY = 1, -math.huge
	for f = 0, 4 do
		local fy = if f == 0 then D.B1Y else D.FloorY[f]
		if y >= fy - 3 and fy > bestY then
			best, bestY = f, fy
		end
	end
	if bestY == -math.huge then
		return 0
	end
	return best
end

function Landmarks.FloorName(f: number): string
	return Config.Game.Map.Dome.FloorNames[f] or "?"
end

-- 같은 층에서 가장 가까운 장소 (돔 밖이면 nil)
function Landmarks.Nearest(pos: Vector3): Landmark?
	local floor = Landmarks.FloorOf(pos.Y)
	local best: Landmark? = nil
	local bestD = math.huge
	for _, l in Landmarks.List do
		if Landmarks.FloorOf(l.Pos.Y) == floor and l.Icon ~= "🛗" then
			local d = (Vector3.new(l.Pos.X, 0, l.Pos.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
			if d < bestD then
				best, bestD = l, d
			end
		end
	end
	return best
end

return Landmarks
