--!strict
-- v13e: 분수와 겹치는 스폰을 옮기고 스튜디오에서 해질녘으로 시작한다.
--[[
	Config — 로범월드(게임 E)의 수치.

	Core = 공통 코어가 읽는 값 (형식: Core/Shared/Types.luau의 CoreConfig)
	Game = 이 게임만 쓰는 값

	교복·머리띠 목록 → Shared/Looks.luau
	Phase E1: 맵 + 하루 주기 + 이름표(국기·언어·상태 메시지) + 교복 대여점. 놀이기구는 E2부터.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Types = require(ReplicatedStorage.Core.Shared.Types)

local IS_STUDIO = RunService:IsStudio()

local Core: Types.CoreConfig = {
	Debug = {
		Verbose = true,
		ForceLanguage = nil, -- "ko"로 바꾸면 무조건 한국어
	},

	Data = {
		StoreName = "ParkData_v1", -- 출시 후 절대 바꾸지 말 것
		Version = 1,
		AutosaveSeconds = 120,
		MaxRetries = 4,
		LockExpireSeconds = 300,
		LockWaitSeconds = 5,
		LockMaxWaits = 6,
		StudioMemoryFallback = true,
		GameTemplate = {
			Outfit = { Uniform = "", Headband = "" }, -- Looks의 Id ("" = 내 원래 아바타)
			ShowFlag = true, -- 이름표에 국기 표시
			Status = "", -- 상태 메시지 (필터링된 문장)
			StatusPreset = "", -- 미리 정한 상태 키 (Strings "Status_<키>")
			Donated = 0, -- 누적 후원 로벅스
			FastUntil = 0, -- 1일 패스트 레인 끝나는 시각 (os.time)
			Album = {}, -- v11: 포토존 추억 카드 { Spot, Time, People } 최대 40장
		},
		Migrate = nil,
	},

	Currency = { MaxCoins = 1000000000 },
	Shop = { Items = {} },
	-- 상품 Id: 2026-12-05 universe 10781373697에 만듦 (docs/16 §4). Id = 0이면 "출시 후 열려요"
	Monetization = {
		GamePasses = {
			FastPass = { Id = 2107904213, CoinBonus = 0 }, -- 드림패스: 모든 놀이기구 패스트 레인
			PremiumUniforms = { Id = 2110960144, CoinBonus = 0 }, -- 특별 교복 컬렉션
			RomanceBundle = { Id = 2111120000, CoinBonus = 0 }, -- 로범 세트: 드림패스 + 특별 교복 + 골드 서포터 배지 (묶음 할인)
		},
		Products = {
			FastDay = { Id = 3740104135, Kind = "Custom" }, -- 1일 패스트 레인 (첫 구매용 저가 상품)
			Donate10 = { Id = 3740104136, Kind = "Custom" },
			Donate50 = { Id = 3740104138, Kind = "Custom" },
			Donate100 = { Id = 3740104139, Kind = "Custom" },
			Donate500 = { Id = 3740104140, Kind = "Custom" },
			Donate1000 = { Id = 3740104142, Kind = "Custom" },
		},
	},
	Boosts = {},
	Daily = { Rewards = { 50 } },
	Leaderboard = { WeeklyStoreName = "ParkWeekly", TopCount = 10, RefreshSeconds = 60 },

	RateLimits = {
		Park_Request = { PerSecond = 4, Burst = 8 },
	},
}

local Game = {
	Debug = {
		IsStudio = IS_STUDIO,
	},

	-- 하루 주기: 한 바퀴 = 각 구간 Seconds의 합. Clock은 Lighting.ClockTime (0~24)
	-- 낮을 길게, 해질녘(노을 사진 타임)과 밤(불꽃놀이)을 짧고 진하게
	DayCycle = {
		Enabled = true,
		Segments = {
			{ Name = "Day", From = 7.0, To = 16.5, Seconds = 14 * 60 },
			{ Name = "Dusk", From = 16.5, To = 19.5, Seconds = 4 * 60 },
			{ Name = "Night", From = 19.5, To = 31.0, Seconds = 6 * 60 }, -- 31 = 다음날 7시
		},
		NightFrom = 18.6, -- 이 시각부터 조명 켬
		NightTo = 6.4, -- 이 시각에 조명 끔
		StudioStartClock = 18.95 :: number?, -- Studio 테스트용: 숫자를 넣으면 그 시각에서 시작 (예: 18)
	},

	NameTag = {
		MaxDistance = 90, -- 이 거리 넘으면 이름표 숨김
		StatusMaxLength = 40,
		StatusCooldown = 6, -- 초
		-- 미리 정한 상태 (번역됨): Strings "Status_<키>"
		Presets = { "Friends", "RideBuddy", "Photo", "Chill", "NewHere", "Korean", "English" },
	},

	-- 배경음악: 로블록스 라이선스 음원 (APMOfficial / DistrokidOfficial = 모든 체험에서 사용 가능), 2026-12-02 검색
	-- 배경음악: 로블록스 라이선스 음원(APMOfficial / DistrokidOfficial 공식 업로드, 체험 안 사용 허가)만.
	-- 실제 롯데월드 음악·기존 가수 곡(커버 포함)은 저작권 때문에 쓰지 않음 → 밝은 K-pop풍 + 테마파크풍 오리지널 곡.
	-- v13h: 업로드 전에도 같은 악보로 합주한다. 승인된 녹음만 AssetId에 연결한다.
	Scores = {
		{ AssetId = 0, Bpm = 112,
			Notes = { 76, 0, 0, 74, 72, 76, 79, 0, 81, 0, 79, 0, 76, 0, 0, 0, 74, 0, 0, 76, 77, 74, 79, 0, 76, 0, 74, 72, 0, 0, 0, 0, 81, 0, 0, 79, 77, 76, 77, 0, 79, 0, 76, 0, 74, 0, 72, 0, 74, 0, 76, 0, 77, 0, 81, 83, 84, 0, 0, 0, 79, 0, 0, 0, 84, 0, 83, 0, 81, 79, 0, 76, 77, 0, 81, 0, 79, 0, 0, 0, 76, 0, 0, 74, 72, 76, 79, 0, 81, 0, 0, 79, 74, 76, 0, 0, 77, 0, 76, 0, 74, 72, 74, 81, 79, 0, 0, 76, 79, 0, 84, 0, 83, 0, 81, 79, 77, 0, 76, 74, 72, 0, 0, 0, 0, 0, 0, 0 },
			Bass = { 60, 57, 55, 60, 53, 62, 55, 55, 60, 57, 53, 60, 62, 55, 55, 60 } },
		{ AssetId = 0, Bpm = 132,
			Notes = { 81, 0, 72, 76, 0, 79, 0, 76, 77, 0, 0, 76, 0, 74, 0, 0, 79, 0, 74, 0, 79, 81, 83, 0, 84, 0, 79, 0, 76, 0, 0, 0, 81, 0, 72, 81, 0, 76, 0, 79, 77, 0, 81, 0, 84, 0, 81, 0, 83, 0, 79, 0, 74, 0, 76, 79, 81, 0, 0, 0, 0, 0, 0, 0, 84, 0, 0, 83, 81, 79, 0, 76, 81, 0, 0, 79, 77, 76, 0, 77, 79, 0, 83, 0, 84, 0, 79, 0, 76, 0, 72, 0, 74, 0, 0, 0, 77, 0, 81, 0, 76, 0, 72, 0, 74, 0, 77, 0, 81, 0, 84, 0, 83, 0, 79, 0, 74, 83, 0, 79, 81, 0, 0, 0, 0, 0, 0, 0 },
			Bass = { 57, 53, 55, 60, 57, 53, 55, 57, 57, 53, 52, 60, 53, 62, 55, 57 } },
	},
	Music = {
		Volume = 0.3,
		Tracks = {
			121416896999522, -- K-pop Cute Crush — Dance Pop (DistrokidOfficial)
			135361546383974, -- K-Pop Party (DistrokidOfficial)
			115408466589902, -- KPOP ROMANCE (DistrokidOfficial)
			139473515150944, -- Intro-Retro KPOP (DistrokidOfficial)
			115873221260760, -- Park Adventures (Happy Theme) (DistrokidOfficial)
			1836505617, -- Fun Theme Park (APMOfficial)
			-- 75434151963438 (카페풍): v10 Studio 로그에 '권한 없음'으로 안 불러와져서 뺌
			85697521963259, -- (기존) 로파이
		},
		-- 회전목마 근처: 왈츠 오르골 (3D 소리, 가까이 가면 배경음악이 작아짐)
		Carousel = { 1844633008, 1838892145 }, -- Carousel Waltz / Old Merry Go Round (APMOfficial)
		CarouselVolume = 0.7,
		CarouselNear = 30, -- 이 거리 안이면 배경음악 거의 꺼짐
		CarouselFar = 85, -- 이 거리부터 회전목마 음악 안 들림
	},

	-- v10 효과음: 로블록스 라이선스 효과음 (ProSoundEffects·Roblox 공식 업로드)만. 2026-12-05 Studio에서 불러와지는 것 확인
	Sfx = {
		Scream = { 9114775783, 9114775785, 9114775800 }, -- Happy Yells Excited (ProSoundEffects)
		CrowdScream = 9114015257, -- Crowd Whoops And Screams 1
		Slurp = { 9113861348, 9113861674 }, -- Comic Slurp 1·6 (아이스크림 핥기 "옴뇸뇸")
		Crunch = 9113734831, -- Celery Breaks 2 (바삭한 간식 한 입)
		ElevatorDing = 9114301515, -- Elevator Bell Synth Chimes 2
		PhoneRing = 17208308857, -- Roblox GUI - Ringtone (Roblox)
		PhoneRingOld = 9117305259, -- Phone Ring Electronic 1
		Whoosh = 9119467553, -- Spirit Pass Bys Fast Whooshes 4 (회전·낙하)
		Skate = 9114868847, -- Ice Skates 1 (반복)
		Pop = 15675055424, -- Roblox_UI_Cute_Pop
	},

	-- v13h: 상점은 Roblox에서 가격을 읽는다. Donations의 수치는 후원 점수로만 쓴다.
	Shop = {
		FastDaySeconds = 86400,
		TrialSeconds = 60, -- 특별 교복 무료 입어보기 시간 (교복마다 접속당 1회)
		Donations = {
			{ Key = "Donate10", Robux = 10 },
			{ Key = "Donate50", Robux = 50 },
			{ Key = "Donate100", Robux = 100 },
			{ Key = "Donate500", Robux = 500 },
			{ Key = "Donate1000", Robux = 1000 },
		},
		DonorBoardSize = 10,
		DonorStore = "ParkDonors_v1",
	},

	Venues = {
		KaraokeSeconds = 240, -- 한 사람이 마이크를 잡을 수 있는 최대 시간
		KaraokeLeaveDistance = 22, -- 마이크에서 이만큼 멀어지면 노래 끝
		MicGain = 1.45, -- v10: 노래방 마이크 볼륨 배수 (AudioFader.Volume, 최대 3)
		MicRange = 120, -- v10: 스피커 소리가 들리는 최대 거리
		ClawCooldown = 4,
		ClawWinChance = 0.3,
	},

	Wardrobe = {
		Cooldown = 1.2, -- 옷 갈아입기 최소 간격 (ApplyDescription이 무거움)
	},

	-- 맵 치수 (스터드). Map 모듈과 클라이언트(엘리베이터)가 같이 쓴다
	Map = {
		-- v6 (2026-12-04): 레퍼런스 사진처럼 넓은 1층 광장 + 가운데 작은 링크 구덩이 + 벽쪽 회랑만
		Dome = {
			HalfX = 280,
			HalfZ = 200,
			-- 예전 2~4층 아트리움 가장자리 (v13부터 층은 전부 꽉 찬 바닥 — 기둥 줄·모노레일 기준선으로만 씀)
			AtriumHalfX = 228,
			AtriumHalfZ = 148,
			-- 층마다 가운데 구멍 (맨 아래 B4 아이스링크까지 뚫린 통로)
			PitHalfX = 78,
			PitHalfZ = 50,
			PitChamfer = 18,
			-- v13 (2026-12-09): 층 구도 — 예전 1F(놀이기구 거리)가 정문과 같은 높이의 맨 위층(1F),
			--   예전 2F·3F·4F가 그 밑 지하 B1·B2·B3 (1F와 같은 넓이의 꽉 찬 바닥), 맨 아래 B4 = 아이스링크·언더랜드.
			--   번호(인덱스)는 콘텐츠 묶음 그대로: [1] 놀이기구 거리, [2] 나이트루프 쪽 (지금은 범퍼카 층), [3] 모노레일 층, [4] 스타 크루저 층, [0] 링크
			FloorY = { 0, -24, -48, -72 },
			B1Y = -96, -- 링크 층 (B4) 바닥 윗면
			GroundY = 0, -- 바깥 땅 = 1F
			FloorNames = { [0] = "B4", [1] = "1F", [2] = "B1", [3] = "B2", [4] = "B3" } :: { [number]: string },
			-- 위에서 아래 순서 (엘리베이터·지도·에스컬레이터)
			FloorOrder = { 1, 2, 3, 4, 0 },
			WallTop = 106,
			RoofTop = 164,
		},
		Lake = { Z1 = -232, Z2 = -720, X1 = -460, X2 = 460, WaterTop = -4 },
		Island = { Center = Vector3.new(0, 0, -482), Radius = 150 },
		Spawn = Vector3.new(0, 0, 283),
		-- v10: 유리 엘리베이터 2대 (남쪽 회랑). 칸이 실제로 오르내림 (ElevatorService·ElevatorClient). Dome이 승강로를 짓는다
		Elevators = {
			Half = 6,
			DoorHalf = 3.4,
			DoorH = 8.6,
			Speed = 16,
			List = { { X = -60, Z = 176 }, { X = 60, Z = 176 } },
		},
		Rink = { HalfX = 60, HalfZ = 34 }, -- 지하 1층 아이스링크 (스케이트 구역)
		Bumper = { X1 = 40, X2 = 112, Z1 = -184, Z2 = -152, Y = -24 }, -- B1 북쪽 범퍼카 (v13)
		Mummy = { X1 = 160, X2 = 204, Z1 = 156, Z2 = 192, Y = -72 }, -- v13: B3 -- 4F 남동 회랑 이집트 체험관 (v10: 정면 기둥이 4F 난간 밖 허공에 떠 있어서 6 뒤로)
	},
}

return {
	Core = Core,
	Game = Game,
}
