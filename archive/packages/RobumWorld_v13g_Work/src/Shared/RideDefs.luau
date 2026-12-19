--!strict
-- v13f: 관람차 대기열과 수평 객실의 공용 궤적을 정의한다.
-- v13e: 기존 대기열에 자유낙하 탑을 연결한다.
--[[
	RideDefs — 좌석이 있는 놀이기구 정의 + 움직임 계산 (서버·클라이언트 공용).

	종류
	  Train    : 닫힌 레일(Spline)을 한 바퀴 도는 열차. 코스터·다크 코스터·열기구가 모두 이 방식.
	             Profile.Mode = "Gravity"(체인 리프트 후 높이에 따라 빨라짐) | "Constant"(일정 속도)
	  Carousel : 가운데 축을 도는 원판 + 오르내리는 말

	운행 주기 (RideService): Idle → Boarding(BoardSeconds) → Running(Duration) → 하차 → Idle
	서버는 "언제 출발했는지"(Start)만 알리고, 모든 클라이언트가 같은 함수로 같은 위치를 계산한다.
	  RideDefs.SeatCFrame(id, t, seat) — 출발 t초 뒤 seat번 좌석에 앉은 사람의 HumanoidRootPart 위치

	좌표는 Config.Game.Map.Dome 기준 (v13 층 바닥 Y: 1F 0, B1 -24, B2 -48, B3 -72, 링크 -96).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Spline = require(ReplicatedStorage.Game.Spline)
local Config = require(ReplicatedStorage.Game.Config)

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
	MaxAngle: number?, -- 라디안 (Loops가 아니면 최대 흔들림)
	Period: number?, -- 한 번 왕복 초
	Loops: boolean?, -- v10: true면 진자 물리로 점점 세게 → 360° 회전 몇 바퀴 → 멈춤
	HullLength: number?,
	HullWidth: number?,
	FloorY: number?, -- 배 아래 바닥 높이
	Rows: { number }?, -- 배 길이 방향(로컬 X) 줄 위치
	PerRow: { number }?, -- 줄마다 좌석 위치(로컬 Z)
}

-- v13: 층 높이는 Config에서 (1F 0, B1 -24, B2 -48, B3 -72, 링크 B4 -96)
local FY = Config.Game.Map.Dome.FloorY
local F1 = FY[1]
local F3 = FY[3]
local F4 = FY[4]
local D = F4 -- 스타 크루저 = B3

-- 회전목마 (v10: 1F 정문 쪽 남서 광장 — 들어오자마자 보이는 자리. 대기줄은 정문 쪽(+z)을 봄)
local CAROUSEL_C = Vector3.new(-170, F1, 92)
local carousel: RideDef = {
	Queue = { Center = CAROUSEL_C + Vector3.new(0, 0, 40), Facing = Vector3.new(0, 0, 1), W = 16, D = 14 },
	Id = "Carousel",
	Kind = "Carousel",
	Ko = "기사의 회전목마",
	En = "Knight's Carousel",
	BoardSeconds = 15,
	Center = CAROUSEL_C,
	Rings = { { 10.5, 6 }, { 17, 10 } }, -- v11: 36마리 → 16마리 (말을 크게·고급으로, 간격 넉넉히)
	RunSeconds = 45, -- v11: 70초 → 45초 (너무 오래 돎)
	MaxSpin = 0.8, -- v12: 0.55 → 0.8 (모든 놀이기구 빠르게)
	Prompt = CAROUSEL_C + Vector3.new(0, 3, 32),
	Exit = CAROUSEL_C + Vector3.new(-24, 3, 38),
}

-- 나이트 루프: 3F 동쪽 회랑 승강장 → 리프트 → 아트리움으로 낙하 → 아이스링크 위 → 세로 루프 → 복귀
local nightLoop: RideDef = {
	-- v9: 승강장을 2F 동쪽 회랑 남쪽(z 78~124)으로 옮김 — 예전 자리는 1F→2F 에스컬레이터 도착 구멍 위였음
	-- v12: 줄 방향을 뒤집음 — 입구가 에스컬레이터 도착 쪽(남쪽→북쪽으로 걸어옴), 줄 끝이 바로 승강장(z 76)에 붙음
	Queue = { Center = Vector3.new(257, F1, 62), Facing = Vector3.new(0, 0, -1), W = 12, D = 14 },
	Id = "NightLoop",
	Kind = "Train",
	Ko = "나이트 루프",
	En = "Night Loop",
	BoardSeconds = 15,
	-- v13: 승강장이 맨 위층(1F, 정문 층)으로 — 아래층이 지하가 되면서 지붕까지 뚫린 1F 홀 위를 달림
	Points = {
		Vector3.new(254, F1 + 1, 124),
		Vector3.new(254, F1 + 1, 108),
		Vector3.new(254, F1 + 1, 92),
		Vector3.new(254, F1 + 1, 78),
		Vector3.new(250, F1 + 2, 64),
		Vector3.new(238, F1 + 4, 54),
		Vector3.new(222, F1 + 8, 46),
		-- 리프트
		Vector3.new(206, 24, 28),
		Vector3.new(192, 46, 0),
		Vector3.new(178, 68, -30),
		Vector3.new(164, 88, -58),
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
		Vector3.new(160, 36, 114),
		Vector3.new(200, 26, 130),
		Vector3.new(226, 12, 142),
		Vector3.new(246, F1 + 3, 140),
	},
	Cars = 4,
	SeatsPerCar = 4,
	CarSpacing = 6.4,
	CarLift = 1.2,
	SeatHeight = 1.7,
	Vehicle = "Coaster",
	Profile = {
		Mode = "Gravity",
		Speed = 12, -- v12: 8 → 12
		LiftFrom = 60,
		LiftTo = 279, -- v13: 1F 승강장에서 리프트 꼭대기 y≈100.7까지 거리 (Studio에서 잼)
		LiftSpeed = 18, -- v12: 12 → 18
		Gravity = 40, -- v12: 30 → 40 -- v8: 낙차가 커져서 최고 속도 조절 (42면 95스터드/초)
		Friction = 0.9,
		BrakeLen = 46,
	},
	Prompt = Vector3.new(262, F1 + 3, 92),
	Exit = Vector3.new(262, F1 + 3, 112),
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
		local y = D + 1.5 + 9.5 * (k / 11) -- v13: 위층 바닥 밑(+22)에 닿지 않게
		table.insert(pts, Vector3.new(c.X + 26 * math.sin(phi), y, c.Z + 16 * math.cos(phi)))
	end
	-- 안쪽 타원 (rx 15, rz 8): 내려오며 한 바퀴
	for k = 0, 10 do
		local phi = (k / 11) * math.pi * 2 + 0.3
		local y = D + 11 - 7 * (k / 10)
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
	Profile = { Mode = "Constant", Speed = 24, BrakeLen = 16 }, -- v12: 17 → 24
	Prompt = Vector3.new(-6, D + 3, -63.5),
	Exit = Vector3.new(6, D + 3, -60),
}

-- 열기구 여행: 4F 서쪽 승강장에서 떠올라 아트리움 위를 한 바퀴 (바구니 위치 = 레일). 북쪽은 스타 크루저 건물을 피해 아트리움 안쪽
local balloon: RideDef = {
	Queue = { Center = Vector3.new(-228, F1, 14), Facing = Vector3.new(1, 0, 0), W = 12, D = 10 },
	Id = "Balloon",
	Kind = "Train",
	Ko = "열기구 여행",
	En = "Balloon Voyage",
	BoardSeconds = 15,
	-- v13: 맨 위층(1F) 서쪽 승강장에서 떠올라 1F 홀 높은 곳(86~98) 한 바퀴
	Points = {
		Vector3.new(-240, F1 + 1, 22),
		Vector3.new(-240, F1 + 1, 0),
		Vector3.new(-240, F1 + 1, -22),
		-- 기둥(x ±229.6, z 0·±74)을 피해서 올라감
		Vector3.new(-236, 16, -46),
		Vector3.new(-206, 48, -62),
		Vector3.new(-170, 78, -92),
		Vector3.new(-150, 86, -104),
		Vector3.new(-60, 98, -112),
		Vector3.new(60, 98, -112),
		Vector3.new(150, 94, -104),
		Vector3.new(200, 88, -84),
		Vector3.new(212, 86, -40),
		Vector3.new(214, 86, 0),
		Vector3.new(212, 86, 40),
		Vector3.new(200, 88, 84),
		Vector3.new(150, 94, 104),
		Vector3.new(60, 98, 112),
		Vector3.new(-60, 98, 112),
		Vector3.new(-150, 94, 104),
		Vector3.new(-176, 74, 92),
		Vector3.new(-206, 46, 64),
		Vector3.new(-236, 18, 46),
	},
	Cars = 4,
	SeatsPerCar = 4,
	CarSpacing = 24, -- v10: 12 → 24 (열기구끼리 넓게)
	CarLift = 0,
	SeatHeight = 2.2,
	Upright = true,
	Vehicle = "Balloon",
	Profile = { Mode = "Constant", Speed = 13, BrakeLen = 20 }, -- v12: 9 → 13
	Prompt = Vector3.new(-231, F1 + 3, 0),
	Exit = Vector3.new(-230, F1 + 3, -12),
}

-- 해적선 (v10: 1F 북쪽 가운데, 예전 회전목마 자리. 대형 + 360° 회전) — 진자 물리 표를 미리 계산 (SwingAngle)
local pirateShip: RideDef = {
	-- v12: 줄 끝을 해적선 울타리 입구(z -87.5)에 바로 붙임 (예전엔 15스터드 떨어져 있었음)
	Queue = { Center = Vector3.new(0, F1, -78), Facing = Vector3.new(0, 0, 1), W = 16, D = 14 },
	Id = "PirateShip",
	Kind = "Swing",
	Ko = "해적선 그란데 360",
	En = "Grand Galleon 360",
	BoardSeconds = 15,
	Pivot = Vector3.new(0, F1 + 26, -104),
	Arm = 22,
	HullLength = 28,
	HullWidth = 9,
	FloorY = F1,
	Period = 5.0, -- v12: 6.2 → 5.0 (더 빠르게) -- 작은 흔들림 한 번 왕복 (≈ 2π·√(L/g))
	RunSeconds = 62,
	Loops = true,
	Rows = { -11, -7, -3, 3, 7, 11 },
	PerRow = { -3, -1, 1, 3 },
	Prompt = Vector3.new(0, F1 + 3, -66),
	Exit = Vector3.new(-26, F1 + 3, -66),
}

-- 사막의 모험: v13 1F 북동쪽 거대한 닫힌 아라비안 궁전(DesertVoyage, x 94~265 z -198~-64) 안을 한 바퀴 도는 보트
--   승강장(z -80) → 동쪽 모래언덕·피라미드 → 북쪽 오아시스 → 기둥 사이 시장 → 서쪽 보물 동굴 → 승강장
--   돔 기둥 (114,-150) (171,-150) (228,-150) (229.6,-74) 사이로만 지나감
local desertBoat: RideDef = {
	Queue = { Center = Vector3.new(180, F1, -54), Facing = Vector3.new(0, 0, 1), W = 16, D = 14 },
	Id = "DesertBoat",
	Kind = "Train",
	Ko = "사막의 모험",
	En = "Desert Voyage",
	BoardSeconds = 12,
	Points = {
		Vector3.new(112, F1 + 1, -80),
		Vector3.new(132, F1 + 1, -80),
		Vector3.new(152, F1 + 1, -80),
		Vector3.new(176, F1 + 1, -82),
		Vector3.new(200, F1 + 1, -86),
		Vector3.new(220, F1 + 1, -94),
		Vector3.new(244, F1 + 1, -106),
		Vector3.new(254, F1 + 1, -128),
		Vector3.new(250, F1 + 1, -156),
		Vector3.new(236, F1 + 1, -178),
		Vector3.new(212, F1 + 1, -186),
		Vector3.new(192, F1 + 1, -174),
		Vector3.new(198, F1 + 1, -150),
		Vector3.new(206, F1 + 1, -126),
		Vector3.new(186, F1 + 1, -112),
		Vector3.new(162, F1 + 1, -120),
		Vector3.new(146, F1 + 1, -136),
		Vector3.new(142, F1 + 1, -152),
		Vector3.new(150, F1 + 1, -170),
		Vector3.new(136, F1 + 1, -186),
		Vector3.new(114, F1 + 1, -184),
		Vector3.new(104, F1 + 1, -164),
		Vector3.new(104, F1 + 1, -136),
		Vector3.new(106, F1 + 1, -112),
		Vector3.new(104, F1 + 1, -92),
	},
	Cars = 3,
	SeatsPerCar = 4,
	CarSpacing = 7,
	CarLift = 0.6,
	SeatHeight = 1.6,
	Vehicle = "Boat",
	Profile = { Mode = "Constant", Speed = 10, BrakeLen = 10 },
	Prompt = Vector3.new(180, F1 + 3, -46),
	Exit = Vector3.new(156, F1 + 3, -50), -- 궁전 정문 앞 광장
}

------------------------------------------------------------------------
-- v13 지하 새 놀이기구 (지하는 층 높이 24 → 천장 밑 ~22 안에 들어가게 낮게)
------------------------------------------------------------------------
local B1 = FY[2]
local B2 = FY[3]
local B3 = F4

-- B1 서쪽: 폭풍 바이킹 (흔들배, 360° 아님)
local VIKING_P = Vector3.new(-155, B1 + 15, -100)
local stormViking: RideDef = {
	Queue = { Center = Vector3.new(VIKING_P.X + 6, B1, VIKING_P.Z + 23), Facing = Vector3.new(0, 0, 1), W = 12, D = 10 },
	Id = "StormViking",
	Kind = "Swing",
	Ko = "폭풍 바이킹",
	En = "Storm Viking",
	BoardSeconds = 12,
	Pivot = VIKING_P,
	Arm = 10,
	HullLength = 18,
	HullWidth = 8,
	FloorY = B1,
	MaxAngle = math.rad(52), -- 천장(바닥+22) 아래로
	Period = 4.2,
	RunSeconds = 40,
	Loops = false,
	Rows = { -6, -2, 2, 6 },
	PerRow = { -2.4, -0.8, 0.8, 2.4 },
	Prompt = Vector3.new(VIKING_P.X - 6, B1 + 3, VIKING_P.Z + 20),
	Exit = Vector3.new(VIKING_P.X - 20, B1 + 3, VIKING_P.Z + 24),
}

-- B1 동쪽: 구름 회전목마 (지붕 낮은 실내형)
local CLOUD_C = Vector3.new(160, B1, -100)
local cloudCarousel: RideDef = {
	Queue = { Center = CLOUD_C + Vector3.new(0, 0, 40), Facing = Vector3.new(0, 0, 1), W = 16, D = 12 },
	Id = "CloudCarousel",
	Kind = "Carousel",
	Ko = "구름 회전목마",
	En = "Cloud Carousel",
	BoardSeconds = 12,
	Center = CLOUD_C,
	Rings = { { 8, 6 }, { 13.5, 8 } },
	RunSeconds = 40,
	MaxSpin = 0.8,
	Prompt = CLOUD_C + Vector3.new(0, 3, 32),
	Exit = CLOUD_C + Vector3.new(-24, 3, 38),
}

-- B2 동쪽: 네온 러시 (긴 8자 실내 코스터, 가운데에서 위·아래로 엇갈림)
local NEON_C = Vector3.new(150, B2, 0)
local function neonPoints(): { Vector3 }
	local pts: { Vector3 } = {}
	local N = 40
	for k = 0, N - 1 do
		local t = math.pi + k / N * math.pi * 2
		local z = NEON_C.Z + 90 * math.sin(t)
		local x = NEON_C.X + 60 * math.sin(t) * math.cos(t)
		local h = math.max(2.6, 7 + 6 * math.cos(t))
		table.insert(pts, Vector3.new(x, B2 + h, z))
	end
	return pts
end
local neonRush: RideDef = {
	Queue = { Center = Vector3.new(NEON_C.X + 46, B2, NEON_C.Z), Facing = Vector3.new(1, 0, 0), W = 12, D = 10 },
	Id = "NeonRush",
	Kind = "Train",
	Ko = "네온 러시",
	En = "Neon Rush",
	BoardSeconds = 12,
	Points = neonPoints(),
	Cars = 3,
	SeatsPerCar = 4,
	CarSpacing = 6.4,
	CarLift = 1.2,
	SeatHeight = 1.7,
	Vehicle = "Coaster",
	Profile = { Mode = "Constant", Speed = 17, BrakeLen = 12 },
	Prompt = Vector3.new(NEON_C.X + 52, B2 + 3, NEON_C.Z - 8),
	Exit = Vector3.new(NEON_C.X + 46, B2 + 3, NEON_C.Z + 16),
}

-- B3 서쪽: 꼬마 드래곤 (낮고 느린 타원 코스터, 작은 언덕 3개)
local DRAGON_C = Vector3.new(-148, B3, 0)
local function dragonPoints(): { Vector3 }
	local pts: { Vector3 } = {}
	local N = 32
	for k = 0, N - 1 do
		local t = math.pi / 2 + k / N * math.pi * 2
		local x = DRAGON_C.X + 42 * math.cos(t)
		local z = DRAGON_C.Z + 70 * math.sin(t)
		local h = 2.8 + 3.2 * (1 + math.sin(3 * t + math.pi / 2)) / 2
		table.insert(pts, Vector3.new(x, B3 + h, z))
	end
	return pts
end
local dragonCoaster: RideDef = {
	Queue = { Center = Vector3.new(DRAGON_C.X, B3, DRAGON_C.Z + 92), Facing = Vector3.new(0, 0, 1), W = 12, D = 10 },
	Id = "DragonCoaster",
	Kind = "Train",
	Ko = "꼬마 드래곤",
	En = "Little Dragon",
	BoardSeconds = 12,
	Points = dragonPoints(),
	Cars = 3,
	SeatsPerCar = 4,
	CarSpacing = 6.4,
	CarLift = 1.2,
	SeatHeight = 1.7,
	Vehicle = "Coaster",
	Profile = { Mode = "Constant", Speed = 11, BrakeLen = 10 },
	Prompt = Vector3.new(DRAGON_C.X, B3 + 3, DRAGON_C.Z + 98),
	Exit = Vector3.new(DRAGON_C.X - 22, B3 + 3, DRAGON_C.Z + 96),
}

-- v12: 3F 모노레일 — 곧은 사각 한 바퀴 대신 기둥 사이로 안쪽·바깥쪽을 번갈아 꺾어 도는 S자 코스 (더 길고 회랑 쪽으로 붙음)
--   기둥(아트리움 모서리 x = -228 + 57k, z = ±149.6 / x = ±229.6, z = -74·0·74)은 두 기둥 사이 가운데에서만 지나감
--   빔 높이 F3 + 6 (예전 + 8): 덜 튀어나오게. 동쪽 리프트(나이트 루프 x ≤ 206)·동서 에스컬레이터(x 234~262, z -38~14) 피함
local function monorailPoints(): { Vector3 }
	local y = F3 + 13 -- v13: 꽉 찬 바닥 위를 지나가니 머리 위로 (빔 밑 ≈ 바닥 + 11)
	local OUT_Z, IN_Z = 160, 140
	local OUT_X, IN_X, ESC_X = 244, 218, 221
	local pts: { Vector3 } = {}
	local function add(x: number, z: number)
		table.insert(pts, Vector3.new(x, y, z))
	end
	-- 승강장 (남쪽 x -64 → -16 곧게)
	add(-64, OUT_Z)
	add(-40, OUT_Z)
	add(-16, OUT_Z)
	-- 남쪽: 기둥 x 0(바깥) 57(안) 114(바깥) 171(안)
	add(0, OUT_Z)
	add(57, IN_Z)
	add(114, OUT_Z)
	add(171, IN_Z)
	-- 남동 모서리 (모서리 기둥 바깥으로)
	add(204, OUT_Z + 2)
	add(232, OUT_Z + 2)
	add(OUT_X, OUT_Z - 10)
	add(OUT_X, 120)
	-- 동쪽: 기둥 z 74(안) 0(바깥) -74(안)
	add(IN_X, 74)
	-- 에스컬레이터 구멍(x 234~262, z -38~14) 위를 지나지 않게 안쪽(x 221)으로 (v12 스샷: 머리 위 빔·LED가 에스컬레이터 끝에 걸렸음)
	add(ESC_X, 30)
	add(ESC_X, 0)
	add(ESC_X, -30)
	add(IN_X, -74)
	add(OUT_X, -120)
	-- 북동 모서리
	add(OUT_X, -(OUT_Z - 10))
	add(232, -(OUT_Z + 2))
	add(204, -(OUT_Z + 2))
	-- 북쪽: 171(안) 114(바깥) 57(안) 0(바깥) -57(안) -114(바깥) -171(안)
	add(171, -IN_Z)
	add(114, -OUT_Z)
	add(57, -IN_Z)
	add(0, -OUT_Z)
	add(-57, -IN_Z)
	add(-114, -OUT_Z)
	add(-171, -IN_Z)
	-- 북서 모서리
	add(-204, -(OUT_Z + 2))
	add(-232, -(OUT_Z + 2))
	add(-OUT_X, -(OUT_Z - 10))
	add(-OUT_X, -120)
	-- 서쪽: -74(안) 0(바깥) 74(안)
	add(-IN_X, -74)
	add(-ESC_X, -30)
	add(-ESC_X, 0)
	add(-ESC_X, 30)
	add(-IN_X, 74)
	add(-OUT_X, 120)
	-- 남서 모서리
	add(-OUT_X, OUT_Z - 10)
	add(-232, OUT_Z + 2)
	add(-204, OUT_Z + 2)
	-- 남쪽 서편: -171(안) -114(바깥) → 승강장으로
	add(-171, IN_Z)
	add(-114, OUT_Z)
	add(-88, OUT_Z)
	return pts
end

-- 3F 모노레일: 회랑 가장자리를 따라 한 바퀴 (빔 위를 달림)
local monorail: RideDef = {
	Queue = { Center = Vector3.new(-40, F3, 168), Facing = Vector3.new(0, 0, -1), W = 20, D = 14 },
	Id = "Monorail",
	Kind = "Train",
	Ko = "월드 모노레일",
	En = "Skyline Monorail",
	BoardSeconds = 12,
	Points = monorailPoints(),
	Cars = 4,
	SeatsPerCar = 2,
	CarSpacing = 5.6,
	CarLift = 1.4,
	SeatHeight = 1.7,
	Vehicle = "Monorail",
	Profile = { Mode = "Constant", Speed = 24, BrakeLen = 24 }, -- v12: 16 → 24
	Prompt = Vector3.new(-40, F3 + 3, 151),
	Exit = Vector3.new(-30, F3 + 3, 150),
}

-- v12 (2026-12-09): 로범 아일랜드의 "COMING SOON" 자리 두 곳에 새 놀이기구 (바깥이 GroundY만큼 올라간 높이)
local ISLAND_TOP = Config.Game.Map.Dome.GroundY + 0.6 -- 섬 잔디 윗면 (Island TOP 0.6 + 바깥 땅 높이)
local ISLAND_C = Vector3.new(0, 0, -482)

-- 썬더 스윙: 섬 북쪽 큰 그네 (진자, 360° 없이 크게 흔들림)
local SWING_C = ISLAND_C + Vector3.new(42, 0, -112)
local thunderSwing: RideDef = {
	Queue = {
		Center = Vector3.new(SWING_C.X + 6, ISLAND_TOP, SWING_C.Z + 23),
		Facing = Vector3.new(0, 0, 1),
		W = 12,
		D = 10,
	},
	Id = "ThunderSwing",
	Kind = "Swing",
	Ko = "썬더 스윙",
	En = "Thunder Swing",
	BoardSeconds = 12,
	Pivot = Vector3.new(SWING_C.X, ISLAND_TOP + 20, SWING_C.Z),
	Arm = 16,
	HullLength = 18,
	HullWidth = 8,
	FloorY = ISLAND_TOP,
	MaxAngle = math.rad(82),
	Period = 4.4,
	RunSeconds = 40,
	Loops = false,
	Rows = { -6, -2, 2, 6 },
	PerRow = { -2.4, -0.8, 0.8, 2.4 },
	Prompt = Vector3.new(SWING_C.X - 6, ISLAND_TOP + 3, SWING_C.Z + 20),
	Exit = Vector3.new(SWING_C.X - 20, ISLAND_TOP + 3, SWING_C.Z + 24),
}

-- 코멧 스핀: 섬 서쪽 8자 코스터 (가운데 교차점에서 위·아래로 엇갈림, 높이 차 11)
local COMET_C = ISLAND_C + Vector3.new(-100, 0, 48)
local function cometPoints(): { Vector3 }
	local pts: { Vector3 } = {}
	local N = 28
	for k = 0, N - 1 do
		local t = math.pi * 1.5 + k / N * math.pi * 2
		local x = COMET_C.X + 18 * math.cos(t) -- 8자(제로노 곡선): t = 3π/2 가운데 교차점(낮은 쪽)에서 +x로 출발
		local z = COMET_C.Z + 28 * math.sin(t) * math.cos(t)
		local h = math.max(2.6, 8 + 5.5 * math.sin(t))
		table.insert(pts, Vector3.new(x, ISLAND_TOP + h, z))
	end
	return pts
end
local cometSpin: RideDef = {
	Queue = {
		Center = Vector3.new(COMET_C.X, ISLAND_TOP, COMET_C.Z + 26),
		Facing = Vector3.new(0, 0, 1),
		W = 12,
		D = 10,
	},
	Id = "CometSpin",
	Kind = "Train",
	Ko = "코멧 스핀",
	En = "Comet Spin",
	BoardSeconds = 12,
	Points = cometPoints(),
	Cars = 2,
	SeatsPerCar = 4,
	CarSpacing = 6.4,
	CarLift = 1.2,
	SeatHeight = 1.7,
	Vehicle = "Coaster",
	Profile = { Mode = "Constant", Speed = 15, BrakeLen = 10 },
	Prompt = Vector3.new(COMET_C.X + 8, ISLAND_TOP + 3, COMET_C.Z + 20),
	Exit = Vector3.new(COMET_C.X - 26, ISLAND_TOP + 3, COMET_C.Z + 24),
}

-- 탑승 링과 모든 좌석이 같은 서버 시각을 사용한다.
local labels = require(ReplicatedStorage.Game.Strings)
local dropBase = ISLAND_C + Vector3.new(-86,ISLAND_TOP,-52)
local skyDrop: RideDef = {
	Id="SkyDrop", Kind="Drop", Ko=labels.ko.ExpressDrop, En=labels.en.ExpressDrop,
	BoardSeconds=14, RunSeconds=36, Center=dropBase,
	Queue={Center=dropBase+Vector3.new(0,0.2,33), Facing=Vector3.new(0,0,1), W=5,D=10},
	Prompt=dropBase+Vector3.new(0,3,26), Exit=dropBase+Vector3.new(-12,3.6,33),
}
local function smooth(u:number):number
	u=math.clamp(u,0,1)
	return u*u*(3-2*u)
end
function RideDefs.DropHeight(t:number):number
	if t<18 then return 200*smooth(t/18) end
	if t<21 then return 200 end
	-- 가속 1.8초와 제동 1.2초의 경계에서 속도를 맞춘다.
	if t<22.8 then return 200-60*(t-21)^2/1.8 end
	if t<24 then return 20+60*(24-t)^2/1.2 end
	if t<27 then return 20+40*smooth((t-24)/3) end
	if t<29 then return 60-48*smooth((t-27)/2) end
	return 12*(1-smooth((t-29)/7))
end
function RideDefs.DropFrame(t:number):CFrame
	return CFrame.new(dropBase+Vector3.new(0,3.4+RideDefs.DropHeight(t),0))
end
function RideDefs.DropSlot(i:number):CFrame
	local a=(i-0.5)*math.pi/8
	local n=Vector3.new(math.cos(a),0,math.sin(a))
	return CFrame.lookAt(n*11.2,n*12.2)
end

-- v13f: 관람차의 축과 좌석을 한 좌표계로 계산해 기구가 회전해도 객실 바닥은 수평을 유지한다.
local wheelCenter = Vector3.new(-152, 70, -292)
local wheel: RideDef = {
	Id = "AuroraWheel",
	Kind = "Wheel",
	Ko = labels.ko.Wheel_Name,
	En = labels.en.Wheel_Name,
	Center = wheelCenter,
	BoardSeconds = 12,
	RunSeconds = 66,
	Cars = 12,
	SeatsPerCar = 2,
	Queue = { Center = Vector3.new(-152, 0.45, -258), Facing = Vector3.new(0, 0, 1), W = 5, D = 14 },
	Prompt = Vector3.new(-152, 3.5, -268),
	Exit = Vector3.new(-140, 4, -263),
}

function RideDefs.WheelAngle(t: number): number
	local u = math.clamp(t, 0, 66)
	if u < 6 then
		return math.pi * u * u / 360
	elseif u > 60 then
		return math.pi * 2 - math.pi * (66 - u)^2 / 360
	end
	return math.pi * (u - 3) / 30
end

function RideDefs.WheelCabin(t: number, index: number): CFrame
	local a = RideDefs.WheelAngle(t) + (index - 1) * math.pi / 6
	return CFrame.new(wheelCenter + Vector3.new(58 * math.sin(a), -58 * math.cos(a) - 7, 0))
end

RideDefs.List = {
	wheel,
	skyDrop,
	carousel,
	pirateShip,
	desertBoat,
	nightLoop,
	monorail,
	starCruiser,
	balloon,
	thunderSwing,
	cometSpin,
	stormViking,
	cloudCarousel,
	neonRush,
	dragonCoaster,
} :: { RideDef }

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
	if def.Kind=="Drop" then return 16 end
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
	if def.Kind == "Wheel" or def.Kind == "Drop" or def.Kind == "Carousel" or def.Kind == "Swing" then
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

-- 360° 해적선: 진자 + 에너지 조절 모터. 표를 한 번 만들어 서버·클라이언트가 똑같이 쓴다
local loopTables: { [string]: { number } } = {}
local LOOP_RATE = 60

local function loopTable(def: RideDef): { number }
	local cached = loopTables[def.Id]
	if cached then
		return cached
	end
	local run = def.RunSeconds :: number
	local w0 = math.pi * 2 / (def.Period :: number)
	local k = w0 * w0 -- g/L
	local eTop = 2 * k -- 꼭대기까지 올라가는 데 필요한 에너지
	local eLoop = eTop * 1.45 -- 회전 중 유지 에너지 (꼭대기에서도 충분히 빠르게)
	local dt = 1 / LOOP_RATE
	local th, om = 0, 0.35
	local out = { 0 }
	for i = 1, math.ceil(run * LOOP_RATE) do
		local t = i * dt
		local target: number
		if t < 24 then
			target = eLoop * math.clamp((t - 2) / 22, 0.05, 1) -- 점점 세게 (≈16초쯤 첫 360°)
		elseif t < run - 22 then
			target = eLoop
		else
			target = eLoop * math.max(0, (run - 4 - t) / 18) -- 잦아듦
		end
		local e = 0.5 * om * om + k * (1 - math.cos(th))
		local dir = if om >= 0 then 1 else -1
		local motor = math.clamp((target - e) * 0.9, -0.9, 0.7) * dir
		local acc = -k * math.sin(th) + motor
		if t > run - 4 then
			acc -= 1.6 * om -- 마지막 브레이크
		end
		om += acc * dt
		th += om * dt
		table.insert(out, th)
	end
	-- 끝은 정확히 바닥(2π의 배수)으로 부드럽게 맞춘다
	local final = out[#out]
	local goal = math.floor(final / (math.pi * 2) + 0.5) * math.pi * 2
	local blend = 3 * LOOP_RATE
	for i = math.max(1, #out - blend), #out do
		local a = 1 - (#out - i) / blend
		a = a * a * (3 - 2 * a)
		out[i] = out[i] + (goal - final) * a
	end
	loopTables[def.Id] = out
	return out
end

-- 해적선 각도 (출발 t초 뒤)
function RideDefs.SwingAngle(def: RideDef, t: number): number
	local run = def.RunSeconds :: number
	t = math.clamp(t, 0, run)
	if def.Loops then
		local tab = loopTable(def)
		local f = t * LOOP_RATE
		local i = math.floor(f)
		local a = tab[math.min(i + 1, #tab)]
		local b = tab[math.min(i + 2, #tab)]
		return a + (b - a) * (f - i)
	end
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

-- 앉은 사람 HRP 위치
function RideDefs.SeatCFrame(id: string, t: number, seat: number): CFrame
	if id == "AuroraWheel" then
		local x = if seat%2==1 then -1.53 else 1.53
		return RideDefs.WheelCabin(t,math.ceil(seat/2))*CFrame.new(x,2.24,0.55)
	end
	if id=="SkyDrop" then return RideDefs.DropFrame(t)*RideDefs.DropSlot(seat)*CFrame.new(0,1.15,0) end
	local def = byId[id] :: RideDef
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
