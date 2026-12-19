--!strict
--[[
	RideDefs — 좌석이 있는 놀이기구 정의 + 움직임 계산 (서버·클라이언트 공용).

	종류
	  Train    : 닫힌 레일(Spline)을 한 바퀴 도는 열차. 코스터·다크 코스터·열기구가 모두 이 방식.
	             Profile.Mode = "Gravity"(체인 리프트 후 높이에 따라 빨라짐) | "Constant"(일정 속도)
	  Carousel : 가운데 축을 도는 원판 + 오르내리는 말

	운행 주기 (RideService): Idle → Boarding(BoardSeconds) → Running(Duration) → 하차 → Idle
	서버는 "언제 출발했는지"(Start)만 알리고, 모든 클라이언트가 같은 함수로 같은 위치를 계산한다.
	  RideDefs.SeatCFrame(id, t, seat) — 출발 t초 뒤 seat번 좌석에 앉은 사람의 HumanoidRootPart 위치

	좌표는 Config.Game.Map.Dome 기준 (층 바닥 Y 0/24/48/72).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Spline = require(ReplicatedStorage.Game.Spline)

local RideDefs = {}

export type Profile = {
	Mode: string,
	Speed: number, -- Constant 순항 속도 / Gravity 최저 속도
	LiftFrom: number?, -- Gravity: 리프트 시작 (출발점부터 거리)
	LiftTo: number?,
	LiftSpeed: number?,
	Gravity: number?,
	Friction: number?, -- 거리당 v² 감소량
	BrakeLen: number, -- 마지막 이 거리 동안 감속해 정지
	SlopeBoost: number?, -- Constant: 내리막 기울기 × 이 값만큼 빨라짐 (후룸 낙하)
}

export type Queue = { Center: Vector3, Facing: Vector3, W: number, D: number }

export type RideDef = {
	Id: string,
	Kind: string, -- "Train" | "Carousel"
	Ko: string,
	En: string,
	BoardSeconds: number,
	Prompt: Vector3, -- 탑승 프롬프트 위치 (Offset 적용 전 좌표)
	Exit: Vector3, -- 하차 위치 (Offset 적용 전 좌표)
	Queue: Queue?, -- 대기줄 (Center = 바닥 가운데, Facing = 입구가 보는 방향, W×D 크기)
	Offset: Vector3?, -- v6: 옛 배치에서 지은 놀이기구를 통째로 옮기는 이동량 (RideMap도 같은 값으로 모델을 옮김)
	-- Train
	Points: { Vector3 }?,
	Cars: number?,
	SeatsPerCar: number?, -- 2 (옆으로) 또는 4 (2열)
	CarSpacing: number?,
	CarLift: number?, -- 레일 중심선 위로 차체 높이
	SeatHeight: number?, -- 차체 기준 앉은 사람 HRP 높이
	Upright: boolean?, -- true면 차체가 기울지 않음 (열기구)
	Vehicle: string?, -- "Coaster" | "Rocket" | "Balloon"
	Profile: Profile?,
	-- Carousel
	Center: Vector3?,
	Rings: { { number } }?, -- { 반지름, 말 수 }
	RunSeconds: number?,
	MaxSpin: number?, -- rad/s
	-- Swing (해적선)
	Pivot: Vector3?, -- 회전축 중심
	Arm: number?, -- 축에서 배 바닥까지
	MaxAngle: number?, -- 라디안
	Period: number?, -- 한 번 왕복 초
	Rows: { number }?, -- 배 길이 방향(로컬 X) 줄 위치
	PerRow: { number }?, -- 줄마다 좌석 위치(로컬 Z)
}

local B1 = -24
local F1 = 0
local F2 = 24
local F3 = 48
local F4 = 72
local D = F4 -- 스타 크루저 = 4F

-- 회전목마 (2F 남쪽 회랑 가운데)
local carousel: RideDef = {
	Queue = { Center = Vector3.new(0, F1, -64), Facing = Vector3.new(0, 0, 1), W = 16, D = 14 },
	Id = "Carousel",
	Kind = "Carousel",
	Ko = "기사의 회전목마",
	En = "Knight's Carousel",
	BoardSeconds = 15,
	Center = Vector3.new(0, F1, -104),
	Rings = { { 8, 8 }, { 12.5, 12 }, { 17, 16 } },
	RunSeconds = 70,
	MaxSpin = 0.55,
	Prompt = Vector3.new(0, F1 + 3, -72),
	Exit = Vector3.new(-24, F1 + 3, -66),
}

-- 나이트 루프: 3F 동쪽 회랑 승강장 → 리프트 → 아트리움으로 낙하 → 아이스링크 위 → 세로 루프 → 복귀
local nightLoop: RideDef = {
	-- v9: 승강장을 2F 동쪽 회랑 남쪽(z 78~124)으로 옮김 — 예전 자리는 1F→2F 에스컬레이터 도착 구멍 위였음
	Queue = { Center = Vector3.new(264, F2, 60), Facing = Vector3.new(0, 0, 1), W = 12, D = 14 },
	Id = "NightLoop",
	Kind = "Train",
	Ko = "나이트 루프",
	En = "Night Loop",
	BoardSeconds = 15,
	Points = {
		Vector3.new(254, 25, 124),
		Vector3.new(254, 25, 108),
		Vector3.new(254, 25, 92),
		Vector3.new(254, 25, 78),
		Vector3.new(250, 26, 64),
		Vector3.new(238, 28, 54),
		Vector3.new(222, 32, 46),
		-- 리프트 (아트리움 동쪽, 회랑·에스컬레이터와 떨어져서)
		Vector3.new(206, 44, 28),
		Vector3.new(192, 60, 0),
		Vector3.new(178, 76, -30),
		Vector3.new(164, 90, -58),
		Vector3.new(146, 100, -82),
		Vector3.new(124, 94, -74),
		Vector3.new(100, 52, -60),
		-- v9: 링크 구덩이 안 낙하 구간을 빙판 위(z -20) → 북쪽 잔디 띠 위(z -43)로 옮김 (기둥이 빙판에 서 있던 문제)
		Vector3.new(70, 8, -44),
		Vector3.new(36, -7, -43),
		Vector3.new(0, -8, -43),
		Vector3.new(-36, -6, -43),
		Vector3.new(-62, 16, -41), -- 후룸 오르막 위로 넉넉히 (v9: 4.5스터드까지 붙어 있었음)
		Vector3.new(-94, 26, -30),
		Vector3.new(-110, 14, -18),
		Vector3.new(-124.0, 14.0, -14.0),
		Vector3.new(-142.4, 21.6, -12.8),
		Vector3.new(-150.0, 40.0, -11.5),
		Vector3.new(-142.4, 58.4, -10.2),
		Vector3.new(-124.0, 66.0, -9.0),
		Vector3.new(-105.6, 58.4, -7.8),
		Vector3.new(-98.0, 40.0, -6.5),
		Vector3.new(-105.6, 21.6, -5.2),
		Vector3.new(-124.0, 14.0, -4.0),
		Vector3.new(-138, 13, 0),
		Vector3.new(-150, 18, 12),
		Vector3.new(-140, 30, 74),
		Vector3.new(-110, 40, 104),
		Vector3.new(-50, 44, 96),
		Vector3.new(0, 46, 92),
		Vector3.new(50, 44, 96),
		Vector3.new(110, 40, 104),
		Vector3.new(170, 36, 116),
		Vector3.new(210, 32, 134),
		Vector3.new(236, 28, 142),
		Vector3.new(250, 26, 136),
	},
	Cars = 4,
	SeatsPerCar = 4,
	CarSpacing = 6.4,
	CarLift = 1.2,
	SeatHeight = 1.7,
	Vehicle = "Coaster",
	Profile = {
		Mode = "Gravity",
		Speed = 8,
		LiftFrom = 50,
		LiftTo = 244, -- v9: 승강장 이동 후 리프트 꼭대기 y≈100.5까지 거리 (Studio에서 잼)
		LiftSpeed = 12,
		Gravity = 30, -- v8: 낙차가 커져서 최고 속도 조절 (42면 95스터드/초)
		Friction = 0.9,
		BrakeLen = 46,
	},
	Prompt = Vector3.new(262, F2 + 3, 92),
	Exit = Vector3.new(262, F2 + 3, 112),
}

-- 스타 크루저: 4F 북쪽 우주 건물 안을 도는 다크 코스터 (바깥 큰 타원 올라가며 → 안쪽 작은 타원 내려오며)
local function starPoints(): { Vector3 }
	local c = Vector3.new(0, 0, -86)
	local pts: { Vector3 } = {
		Vector3.new(-18, D + 1.5, -70),
		Vector3.new(-4, D + 1.5, -70),
		Vector3.new(8, D + 1.5, -70),
	}
	-- 바깥 타원 (rx 26, rz 16): 앞(z = -70)에서 시작해 한 바퀴, 높이 49.5 → 62
	for k = 1, 11 do
		local phi = (k / 12) * math.pi * 2 + 0.45
		local y = D + 1.5 + 12.5 * (k / 11)
		table.insert(pts, Vector3.new(c.X + 26 * math.sin(phi), y, c.Z + 16 * math.cos(phi)))
	end
	-- 안쪽 타원 (rx 15, rz 8): 내려오며 한 바퀴
	for k = 0, 10 do
		local phi = (k / 11) * math.pi * 2 + 0.3
		local y = D + 14 - 10 * (k / 10)
		table.insert(pts, Vector3.new(c.X + 15 * math.sin(phi), y, c.Z + 8 * math.cos(phi)))
	end
	table.insert(pts, Vector3.new(-14, D + 2.5, -77))
	table.insert(pts, Vector3.new(-24, D + 1.8, -73))
	return pts
end

local starCruiser: RideDef = {
	Queue = { Center = Vector3.new(46, F4, -154), Facing = Vector3.new(1, 0, 0), W = 10, D = 16 },
	Id = "StarCruiser",
	Kind = "Train",
	Ko = "스타 크루저",
	En = "Star Cruiser",
	BoardSeconds = 12,
	Points = starPoints(),
	Cars = 3,
	SeatsPerCar = 2,
	CarSpacing = 5.2,
	CarLift = 1,
	SeatHeight = 1.7,
	Vehicle = "Rocket",
	Offset = Vector3.new(0, 0, -94),
	Profile = { Mode = "Constant", Speed = 17, BrakeLen = 16 },
	Prompt = Vector3.new(-6, D + 3, -63.5),
	Exit = Vector3.new(6, D + 3, -60),
}

-- 열기구 여행: 4F 서쪽 승강장에서 떠올라 아트리움 위를 한 바퀴 (바구니 위치 = 레일). 북쪽은 스타 크루저 건물을 피해 아트리움 안쪽
local balloon: RideDef = {
	Queue = { Center = Vector3.new(-234, F4, 14), Facing = Vector3.new(1, 0, 0), W = 12, D = 10 },
	Id = "Balloon",
	Kind = "Train",
	Ko = "열기구 여행",
	En = "Balloon Voyage",
	BoardSeconds = 15,
	Points = {
		Vector3.new(-246, 73, 22),
		Vector3.new(-246, 73, 0),
		Vector3.new(-246, 73, -22),
		Vector3.new(-236, 78, -50),
		Vector3.new(-210, 86, -80),
		Vector3.new(-150, 94, -104),
		Vector3.new(-60, 98, -112),
		Vector3.new(60, 98, -112),
		Vector3.new(150, 94, -104),
		Vector3.new(210, 88, -80),
		Vector3.new(234, 86, -40),
		Vector3.new(238, 86, 0),
		Vector3.new(234, 86, 40),
		Vector3.new(210, 88, 80),
		Vector3.new(150, 94, 104),
		Vector3.new(60, 98, 112),
		Vector3.new(-60, 98, 112),
		Vector3.new(-150, 94, 104),
		Vector3.new(-210, 86, 80),
		Vector3.new(-236, 78, 50),
	},
	Cars = 4,
	SeatsPerCar = 4,
	CarSpacing = 12,
	CarLift = 0,
	SeatHeight = 2.2,
	Upright = true,
	Vehicle = "Balloon",
	Profile = { Mode = "Constant", Speed = 9, BrakeLen = 20 },
	Prompt = Vector3.new(-237, F4 + 3, 0),
	Exit = Vector3.new(-236, F4 + 3, -12),
}

-- 해적선 (1F 남서쪽 항구): 진자 스윙
local pirateShip: RideDef = {
	Queue = { Center = Vector3.new(-170, F1, 10), Facing = Vector3.new(0, 0, -1), W = 16, D = 14 },
	Id = "PirateShip",
	Kind = "Swing",
	Ko = "해적선 그란데",
	En = "Grand Galleon",
	BoardSeconds = 15,
	Pivot = Vector3.new(-170, F1 + 16, 40),
	Arm = 13.5,
	MaxAngle = math.rad(68),
	Period = 5.6,
	RunSeconds = 56,
	Rows = { -6, -3, 3, 6 },
	PerRow = { -2.4, -0.8, 0.8, 2.4 },
	Prompt = Vector3.new(-170, F1 + 3, 19.5),
	Exit = Vector3.new(-196, F1 + 3, 18),
}

-- 정글 후룸: 지하 링크 서쪽 승강장 → 리프트로 1층 북서 정글까지 → 굽이굽이 → 아트리움으로 낙하 → 물보라
local flume: RideDef = {
	-- v9: 대기줄을 막힌 링크 구덩이 안에서 지하 홀(구덩이 서쪽 바깥)로 옮김. 대기줄 좌표는 실제 좌표(Offset 안 받음)
	Queue = { Center = Vector3.new(-106, B1, 26), Facing = Vector3.new(1, 0, 0), W = 12, D = 14 },
	Id = "Flume",
	Kind = "Train",
	Ko = "정글 후룸",
	En = "Jungle Flume",
	BoardSeconds = 12,
	Points = {
		Vector3.new(-90, B1 + 1, 36),
		Vector3.new(-90, B1 + 1, 24),
		Vector3.new(-90, B1 + 1, 12),
		Vector3.new(-90, B1 + 5, -2),
		Vector3.new(-90, B1 + 18, -18),
		Vector3.new(-90, B1 + 30, -32),
		Vector3.new(-93, F1 + 12, -46),
		Vector3.new(-106, F1 + 13, -64),
		Vector3.new(-132, F1 + 13, -74),
		Vector3.new(-158, F1 + 12.5, -82),
		Vector3.new(-164, F1 + 12, -98),
		Vector3.new(-144, F1 + 11.5, -106),
		Vector3.new(-118, F1 + 11, -98),
		Vector3.new(-104, F1 + 10.5, -82),
		Vector3.new(-90, F1 + 9, -64),
		Vector3.new(-80, F1 + 4, -50),
		Vector3.new(-78, B1 + 14, -30),
		Vector3.new(-78, B1 + 2, -10),
		Vector3.new(-78, B1 + 1, 10),
		Vector3.new(-78, B1 + 1, 32),
		Vector3.new(-80, B1 + 1, 46),
		Vector3.new(-86, B1 + 1, 50),
	},
	Cars = 3,
	SeatsPerCar = 2,
	CarSpacing = 6,
	CarLift = 0.6,
	SeatHeight = 1.6,
	Vehicle = "Log",
	Offset = Vector3.new(14, 0, 0),
	Profile = { Mode = "Constant", Speed = 12, BrakeLen = 14, SlopeBoost = 46 },
	Prompt = Vector3.new(-112, B1 + 3, 14),
	Exit = Vector3.new(-118, B1 + 3, -12), -- 실제 (-104, -12): 구덩이 서쪽 바깥 산책로 옆
}

-- 사막의 모험: 1F 북동쪽 아라비안 궁전 안을 도는 보트 다크라이드
local desertBoat: RideDef = {
	Queue = { Center = Vector3.new(140, F1, -66), Facing = Vector3.new(0, 0, 1), W = 16, D = 14 },
	Id = "DesertBoat",
	Kind = "Train",
	Ko = "사막의 모험",
	En = "Desert Voyage",
	BoardSeconds = 12,
	Points = {
		Vector3.new(112, F1 + 1, -66),
		Vector3.new(126, F1 + 1, -66),
		Vector3.new(140, F1 + 1, -66),
		Vector3.new(158, F1 + 1, -70),
		Vector3.new(168, F1 + 1, -86),
		Vector3.new(160, F1 + 1, -102),
		Vector3.new(140, F1 + 1, -100),
		Vector3.new(128, F1 + 1, -86),
		Vector3.new(114, F1 + 1, -96),
		Vector3.new(104, F1 + 1, -84),
		Vector3.new(104, F1 + 1, -70),
	},
	Cars = 3,
	SeatsPerCar = 4,
	CarSpacing = 7,
	CarLift = 0.6,
	SeatHeight = 1.6,
	Vehicle = "Boat",
	Offset = Vector3.new(12, 0, -15),
	Profile = { Mode = "Constant", Speed = 6, BrakeLen = 10 },
	Prompt = Vector3.new(128, F1 + 3, -60.5),
	Exit = Vector3.new(100, F1 + 3, -62),
}

-- 3F 모노레일: 회랑 가장자리를 따라 한 바퀴 (빔 위를 달림)
local monorail: RideDef = {
	Queue = { Center = Vector3.new(-40, F3, 168), Facing = Vector3.new(0, 0, -1), W = 20, D = 14 },
	Id = "Monorail",
	Kind = "Train",
	Ko = "월드 모노레일",
	En = "Skyline Monorail",
	BoardSeconds = 12,
	Points = {
		Vector3.new(-64, 56, 158),
		Vector3.new(-40, 56, 158),
		Vector3.new(-16, 56, 158),
		Vector3.new(60, 56, 158),
		Vector3.new(200, 56, 158),
		Vector3.new(230, 56, 150),
		Vector3.new(238, 56, 120),
		Vector3.new(238, 56, 0),
		Vector3.new(238, 56, -120),
		Vector3.new(230, 56, -150),
		Vector3.new(200, 56, -158),
		Vector3.new(0, 56, -158),
		Vector3.new(-200, 56, -158),
		Vector3.new(-230, 56, -150),
		Vector3.new(-238, 56, -120),
		Vector3.new(-238, 56, 0),
		Vector3.new(-238, 56, 120),
		Vector3.new(-230, 56, 150),
		Vector3.new(-200, 56, 158),
		Vector3.new(-100, 56, 158),
	},
	Cars = 4,
	SeatsPerCar = 2,
	CarSpacing = 5.6,
	CarLift = 1.4,
	SeatHeight = 1.7,
	Vehicle = "Monorail",
	Profile = { Mode = "Constant", Speed = 16, BrakeLen = 24 },
	Prompt = Vector3.new(-40, F3 + 3, 151),
	Exit = Vector3.new(-30, F3 + 3, 150),
}

local cometCenter = require(ReplicatedStorage.Game.Config).Game.Map.Island.Center + Vector3.new(-100,0,48)
local comet: RideDef = {
 Id="CometSpin", Kind="Comet", Ko="코멧 스핀", En="Comet Spin",
 BoardSeconds=12, RunSeconds=42, MaxSpin=math.pi*8/36,
 Center=cometCenter, Cars=8, SeatsPerCar=2,
 Queue={Center=cometCenter+Vector3.new(0,0.8,-25), Facing=Vector3.new(0,0,-1), W=14, D=12},
 Prompt=cometCenter+Vector3.new(0,3,-19), Exit=cometCenter+Vector3.new(16,4,-24),
}
RideDefs.List = { comet, carousel, pirateShip, flume, desertBoat, nightLoop, monorail, starCruiser, balloon } :: { RideDef }

local byId: { [string]: RideDef } = {}
for _, d in RideDefs.List do
	byId[d.Id] = d
end

-- Offset 적용
function RideDefs.World(def: RideDef, v: Vector3): Vector3
	return v + (def.Offset or Vector3.zero)
end

function RideDefs.Get(id: string): RideDef?
	return byId[id]
end

function RideDefs.SeatCount(def: RideDef): number
	if def.Kind == "Swing" then
		return #(def.Rows :: { number }) * #(def.PerRow :: { number })
	end
	if def.Kind == "Carousel" then
		local n = 0
		for _, r in def.Rings :: { { number } } do
			n += r[2]
		end
		return n
	end
	return (def.Cars :: number) * (def.SeatsPerCar :: number)
end

------------------------------------------------------------------------
-- 열차: 곡선 + 시간→거리 표 (한 번만 만들고 캐시)
------------------------------------------------------------------------

type TrainData = { spline: Spline.Spline, times: { number }, duration: number, park: number }
local trains: { [string]: TrainData } = {}
local RATE = 30 -- 표 해상도 (초당)

local function buildProfile(def: RideDef, spline: Spline.Spline, park: number): ({ number }, number)
	local p = def.Profile :: Profile
	local L = spline.Length
	local s, v = 0, 0
	local out = { 0 }
	local dt = 1 / RATE
	local brakeIn: number? = nil
	local liftTopY = if p.LiftTo then spline:Y(park + (p.LiftTo :: number)) else 0
	for _ = 1, RATE * 600 do
		local target: number
		if p.Mode == "Gravity" then
			if s < (p.LiftFrom :: number) then
				target = p.Speed
			elseif s < (p.LiftTo :: number) then
				target = p.LiftSpeed :: number
			else
				local y = spline:Y(park + s)
				local lift = p.LiftSpeed :: number
				local e = lift * lift
					+ 2 * (p.Gravity :: number) * (liftTopY - y)
					- (p.Friction :: number) * (s - (p.LiftTo :: number))
				target = math.sqrt(math.max(p.Speed * p.Speed, e))
			end
		else
			target = p.Speed
			if p.SlopeBoost then
				local dy = spline:Y(park + s + 1) - spline:Y(park + s)
				target += math.max(0, -dy) * (p.SlopeBoost :: number)
			end
		end
		-- 마지막 구간 감속
		local left = L - s
		if left < p.BrakeLen then
			brakeIn = brakeIn or math.max(v, 4)
			target = math.min(target, math.max(2.5, (brakeIn :: number) * left / p.BrakeLen))
		end
		-- 가속 한계 (출발·리프트 진입이 부드럽게). 중력 구간은 바로 따라감
		local maxAcc = if p.Mode == "Gravity" and s >= (p.LiftTo or math.huge) then 200 else 6
		if target > v then
			v = math.min(target, v + maxAcc * dt)
		else
			v = math.max(target, v - 30 * dt)
		end
		s += v * dt
		if s >= L then
			table.insert(out, L)
			break
		end
		table.insert(out, s)
	end
	return out, (#out - 1) / RATE
end

local function train(def: RideDef): TrainData
	local cached = trains[def.Id]
	if cached then
		return cached
	end
	local off = def.Offset or Vector3.zero
	local pts: { Vector3 } = {}
	for _, p in def.Points :: { Vector3 } do
		table.insert(pts, p + off)
	end
	local spline = Spline.new(pts, true, 1)
	-- 정차 위치: 첫 제어점 근처에 맨 앞 차가 서도록, 열차 길이만큼 앞에서 시작
	local park = (def.CarSpacing :: number) * ((def.Cars :: number) - 1) + 4
	local times, duration = buildProfile(def, spline, park)
	local data: TrainData = { spline = spline, times = times, duration = duration, park = park }
	trains[def.Id] = data
	return data
end

-- 옮기기 전(옛 배치) 좌표의 곡선: RideMap이 옛 좌표로 지은 뒤 모델째 Offset만큼 옮길 때 쓴다
function RideDefs.LocalSpline(id: string): Spline.Spline?
	local def = byId[id]
	if not def or def.Kind ~= "Train" then
		return nil
	end
	return Spline.new(def.Points :: { Vector3 }, true, 1)
end

function RideDefs.Spline(id: string): Spline.Spline?
	local def = byId[id]
	if not def or def.Kind ~= "Train" then
		return nil
	end
	return train(def).spline
end

-- 운행 시간 (초)
function RideDefs.Duration(id: string): number
	local def = byId[id]
	if not def then
		return 0
	end
	if def.Kind == "Comet" or def.Kind == "Carousel" or def.Kind == "Swing" then
		return def.RunSeconds :: number
	end
	return train(def).duration
end

-- 맨 앞 차의 곡선 위치 s (출발 t초 뒤)
local function leadS(data: TrainData, t: number): number
	local f = math.clamp(t, 0, data.duration) * RATE
	local i = math.floor(f)
	local a = data.times[math.min(i + 1, #data.times)]
	local b = data.times[math.min(i + 2, #data.times)]
	return data.park + a + (b - a) * (f - i)
end

-- k번째 차(1부터)의 차체 CFrame
function RideDefs.CarCFrame(id: string, t: number, car: number): CFrame
	local def = byId[id] :: RideDef
	local data = train(def)
	local s = leadS(data, t) - (car - 1) * (def.CarSpacing :: number)
	local cf = data.spline:At(s)
	if def.Upright then
		local look = cf.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		cf = if flat.Magnitude > 1e-3 then CFrame.lookAt(cf.Position, cf.Position + flat) else CFrame.new(cf.Position)
	end
	return cf * CFrame.new(0, def.CarLift :: number, 0)
end

-- 회전목마 원판 각도 (출발 t초 뒤): 6초 가속, 6초 감속
function RideDefs.CarouselAngle(def: RideDef, t: number): number
	local run = def.RunSeconds :: number
	local w = def.MaxSpin :: number
	local ramp = 6
	t = math.clamp(t, 0, run)
	if t < ramp then
		return 0.5 * w / ramp * t * t
	end
	local a1 = 0.5 * w * ramp
	if t < run - ramp then
		return a1 + w * (t - ramp)
	end
	local cruise = a1 + w * (run - 2 * ramp)
	local td = t - (run - ramp)
	return cruise + w * td - 0.5 * w / ramp * td * td
end

-- 회전목마 말 k번 (반지름, 기준 각도)
function RideDefs.CarouselHorse(def: RideDef, seat: number): (number, number, number)
	local idx = 0
	for ringIndex, r in def.Rings :: { { number } } do
		for k = 1, r[2] do
			idx += 1
			if idx == seat then
				return r[1], (k - 1) / r[2] * math.pi * 2 + ringIndex * 0.4, ringIndex
			end
		end
	end
	return 0, 0, 1
end

-- 해적선 각도 (출발 t초 뒤): 18초 동안 점점 크게 → 유지 → 마지막 16초 동안 잦아듦
function RideDefs.SwingAngle(def: RideDef, t: number): number
	local run = def.RunSeconds :: number
	t = math.clamp(t, 0, run)
	local amp: number
	if t < 18 then
		amp = t / 18
	elseif t > run - 16 then
		amp = math.max(0, (run - t) / 16)
	else
		amp = 1
	end
	return (def.MaxAngle :: number) * amp * math.sin(t / (def.Period :: number) * math.pi * 2)
end

-- 해적선 배 CFrame (축 기준 회전 후 팔 길이만큼 아래)
function RideDefs.SwingBoat(def: RideDef, t: number): CFrame
	return CFrame.new(def.Pivot :: Vector3)
		* CFrame.Angles(0, 0, RideDefs.SwingAngle(def, t))
		* CFrame.new(0, -(def.Arm :: number), 0)
end

function RideDefs.CometTrack(a: number): Vector3
 return cometCenter + Vector3.new(13*math.cos(a), 5.6 + 2.6*math.sin(2*a), 13*math.sin(a))
end

function RideDefs.CometCar(t: number, car: number): CFrame
 local spin = RideDefs.CarouselAngle(comet,t)
 local a = (car-1)*math.pi/4 - spin
 local p = RideDefs.CometTrack(a) + Vector3.new(0,0.85,0)
 local turn = spin*0.5 + 0.23*math.sin(spin*3)
 return CFrame.lookAt(p,p+Vector3.new(math.sin(a),0,-math.cos(a))) * CFrame.Angles(0,turn,0)
end
-- 앉은 사람 HRP 위치
function RideDefs.SeatCFrame(id: string, t: number, seat: number): CFrame
	local def = byId[id] :: RideDef
 if def.Kind == "Comet" then
  return RideDefs.CometCar(t,math.ceil(seat/2)) * CFrame.new((seat%2*2-1)*1.25,2.15,0)
 end
 if def.Kind == "Swing" then
		local rows = def.Rows :: { number }
		local per = def.PerRow :: { number }
		local row = math.floor((seat - 1) / #per) + 1
		local col = (seat - 1) % #per + 1
		local x = rows[row]
		-- 배 가운데를 보고 앉음
		local look = if x < 0 then CFrame.Angles(0, -math.pi / 2, 0) else CFrame.Angles(0, math.pi / 2, 0)
		return RideDefs.SwingBoat(def, t) * CFrame.new(x, 2.6 + math.abs(x) * 0.25, per[col]) * look
	end
	if def.Kind == "Carousel" then
		local center = def.Center :: Vector3
		local radius, base, ring = RideDefs.CarouselHorse(def, seat)
		local angle = base - RideDefs.CarouselAngle(def, t)
		local bob = math.sin(RideDefs.CarouselAngle(def, t) * 3 + seat * 1.7) * 0.7
		local pos = center + Vector3.new(math.cos(angle) * radius, 8.3 + bob + ring * 0.05, math.sin(angle) * radius)
		-- 진행 방향(반시계 → 각도 감소 방향)을 봄
		local forward = Vector3.new(math.sin(angle), 0, -math.cos(angle))
		return CFrame.lookAt(pos, pos + forward)
	end
	local per = def.SeatsPerCar :: number
	local car = math.floor((seat - 1) / per) + 1
	local slot = (seat - 1) % per
	local x = if slot % 2 == 0 then -1.1 else 1.1
	local z = 0
	if per == 4 then
		z = if slot < 2 then -1.3 else 1.3
	end
	return RideDefs.CarCFrame(id, t, car) * CFrame.new(x, def.SeatHeight :: number, z)
end

return RideDefs
