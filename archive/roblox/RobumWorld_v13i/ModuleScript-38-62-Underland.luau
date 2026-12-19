--!strict
--[[
	Underland — 지하 1층(언더랜드) 길 찾기 (v9, 2026-12-05)

	문제: 링크 구덩이 벽이 문 없이 막혀 있었고, 넓은 지하 바닥에 노래방·쉼터·사진관·푸드코트가 흩어져 있어
	      "어디로 가야 하는지" 알 수 없었다.
	정리:
	  - 링크 둘레 산책로(팔각 고리) + 산책로에서 뻗는 길: 남(카페·쉼터·엘리베이터), 북(노래방),
	    서(사진관·후룸·서쪽 에스컬레이터), 동(동쪽 에스컬레이터)
	  - 구덩이 벽 남·북 출입문(Hall.pitWall이 뚫음) 장식 + 간판, 문에서 링크 펜스 출입구까지 안쪽 길
	  - 갈림길마다 방향 표지판 (화살표 + 한/영)
	  - 남쪽 문 바로 앞 "링크사이드 카페" 간판·차양 (계산대·테이블은 Venues)
	Underland.Clear(x, z, r): 장식(HallDecor)이 길·카페·대기줄을 막지 않는지 검사
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Game.Config)
local Kit = require(script.Parent.Kit)

local Underland = {}

local D = Config.Game.Map.Dome
local PX, PZ, PC = D.PitHalfX, D.PitHalfZ, D.PitChamfer
local B1 = D.B1Y
local RING = 8 -- 구덩이 벽에서 산책로 가운데까지
local RX, RZ = PX + RING, PZ + RING

local PATH = Color3.fromRGB(236, 200, 182)
local PATH_EDGE = Color3.fromRGB(196, 142, 120)
local SIGN = Color3.fromRGB(46, 58, 104)
local GOLD_TEXT = Color3.fromRGB(255, 226, 150)

type Seg = { a: Vector2, b: Vector2, w: number }

-- 길 목록 (x, z) — 폭 w
local function seg(ax: number, az: number, bx: number, bz: number, w: number): Seg
	return { a = Vector2.new(ax, az), b = Vector2.new(bx, bz), w = w }
end

local PATHS: { Seg } = {}
do
	-- 링크 둘레 팔각 고리
	local c = PC + RING * 0.4
	local ring = {
		Vector2.new(RX - c, RZ),
		Vector2.new(-RX + c, RZ),
		Vector2.new(-RX, RZ - c),
		Vector2.new(-RX, -RZ + c),
		Vector2.new(-RX + c, -RZ),
		Vector2.new(RX - c, -RZ),
		Vector2.new(RX, -RZ + c),
		Vector2.new(RX, RZ - c),
	}
	for i = 1, #ring do
		local a, b = ring[i], ring[i % #ring + 1]
		table.insert(PATHS, { a = a, b = b, w = 10 })
	end
	-- 남: 카페·쉼터를 지나 엘리베이터까지
	table.insert(PATHS, seg(0, RZ, 0, 164, 10))
	table.insert(PATHS, seg(-60, 164, 60, 164, 8))
	-- 북: 노래방
	table.insert(PATHS, seg(0, -RZ, 0, -78, 10))
	-- 서: 서쪽 에스컬레이터(발판 x -240, z 12~) + 사진관 갈래
	table.insert(PATHS, seg(-RX, 0, -222, 0, 9))
	table.insert(PATHS, seg(-222, 0, -222, 26, 9))
	table.insert(PATHS, seg(-222, 26, -240, 26, 9))
	table.insert(PATHS, seg(-140, 0, -140, 36, 7))
	table.insert(PATHS, seg(-152, 36, -140, 36, 8)) -- v12: 찰칵 스튜디오 입구 (x -150, z 28~44)
	-- 동: 동쪽 에스컬레이터
	table.insert(PATHS, seg(RX, 0, 222, 0, 9))
	table.insert(PATHS, seg(222, 0, 222, 26, 9))
	table.insert(PATHS, seg(222, 26, 240, 26, 9))
end

-- 장식을 두면 안 되는 사각형 (x1, x2, z1, z2)
local KEEP_OUT: { { number } } = {
	{ -214, -148, 6, 66 }, -- v12: 찰칵 스튜디오 (셀프 사진관)
	{ -50, 68, 56, 98 }, -- 링크사이드 카페 (v12: 동쪽은 카페 건물 x 12~66, z 58~96)
	{ -120, -92, 10, 42 }, -- (옛 후룸 대기줄 자리, v11 철거)
	{ -116, -92, -20, -4 }, -- (옛 후룸 출구)
}

local function distToSeg(p: Vector2, s: Seg): number
	local ab = s.b - s.a
	local t = math.clamp((p - s.a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (p - (s.a + ab * t)).Magnitude
end

-- (x, z)에 반지름 r 장식을 둬도 되는지
function Underland.Clear(x: number, z: number, r: number): boolean
	local p = Vector2.new(x, z)
	for _, s in PATHS do
		if distToSeg(p, s) < s.w / 2 + r + 2 then
			return false
		end
	end
	for _, k in KEEP_OUT do
		if x + r > k[1] and x - r < k[2] and z + r > k[3] and z - r < k[4] then
			return false
		end
	end
	-- 구덩이 벽 바로 옆 (산책로 바깥 여유)
	if math.abs(x) < RX + 6 + r and math.abs(z) < RZ + 6 + r then
		return false
	end
	return true
end

------------------------------------------------------------------------
-- 바닥 길
------------------------------------------------------------------------

local function drawPath(parent: Instance, s: Seg)
	local a = Vector3.new(s.a.X, 0, s.a.Y)
	local b = Vector3.new(s.b.X, 0, s.b.Y)
	local len = (b - a).Magnitude
	if len < 0.1 then
		return
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b)
	-- 테두리(아래, 조금 넓게) + 길(위). 이음매는 같은 색끼리 겹쳐서 안 보임
	Kit.Deco(
		parent,
		"PathEdge",
		Vector3.new(s.w + 1.2, 0.04, len + s.w + 1.2),
		cf + Vector3.new(0, B1 + 0.105, 0),
		PATH_EDGE,
		Enum.Material.SmoothPlastic
	).CastShadow =
		false
	Kit.Deco(
		parent,
		"Path",
		Vector3.new(s.w, 0.04, len + s.w),
		cf + Vector3.new(0, B1 + 0.165, 0),
		PATH,
		Enum.Material.SmoothPlastic
	).CastShadow =
		false
end

------------------------------------------------------------------------
-- 방향 표지판
------------------------------------------------------------------------

type Arm = { text: string, dir: Vector3 }

local function signpost(parent: Instance, at: Vector3, arms: { Arm })
	local m = Kit.Model(parent, "Signpost", true)
	local h = 4.5 + #arms * 1.6
	Kit.Pillar(m, "Pole", 0.22, h, at, Color3.fromRGB(60, 64, 90), Enum.Material.Metal, true)
	Kit.Shape(
		Kit.Deco(
			m,
			"Cap",
			Vector3.new(0.9, 0.9, 0.9),
			CFrame.new(at + Vector3.new(0, h + 0.3, 0)),
			Kit.C.Gold,
			Enum.Material.Metal
		),
		Enum.PartType.Ball
	)
	for i, arm in arms do
		local d = Vector3.new(arm.dir.X, 0, arm.dir.Z).Unit
		local y = h - 0.9 - (i - 1) * 1.6
		local len = 7.5
		local center = at + Vector3.new(0, y, 0) + d * (len / 2 + 0.3)
		-- 판의 X축이 목적지 방향
		local cf = CFrame.fromMatrix(center, d, Vector3.yAxis)
		local board = Kit.Deco(m, "Arm", Vector3.new(len, 1.3, 0.25), cf, SIGN, Enum.Material.SmoothPlastic)
		Kit.Part(
			m,
			"ArmTip",
			Vector3.new(0.25, 1.3, 1),
			cf * CFrame.new(len / 2 + 0.5, 0, 0) * CFrame.Angles(0, math.rad(90), 0),
			SIGN,
			Enum.Material.SmoothPlastic,
			{ Class = "WedgePart", Collide = false, Shadow = false }
		)
		-- 앞면(-Z)에서 보면 목적지가 왼쪽, 뒷면(+Z)에서 보면 오른쪽
		Kit.Text(board, "◀ " .. arm.text, { Face = Enum.NormalId.Front, TextColor = GOLD_TEXT, Light = true })
		Kit.Text(board, arm.text .. " ▶", { Face = Enum.NormalId.Back, TextColor = GOLD_TEXT, Light = true })
	end
end

local function toward(from: Vector3, x: number, z: number): Vector3
	return Vector3.new(x - from.X, 0, z - from.Z)
end

------------------------------------------------------------------------
-- 구덩이 출입문 장식
------------------------------------------------------------------------

local function gate(parent: Instance, sz: number)
	-- sz = 1 (남쪽 문, 바깥이 +Z) / -1 (북쪽)
	local m = Kit.Model(parent, if sz > 0 then "RinkGateS" else "RinkGateN", true)
	local outZ = sz * (PZ + 1.5)
	local out = Vector3.new(0, 0, sz)
	-- 바깥 문틀 (금색 기둥 + 위 보)
	for _, x in { -8.7, 8.7 } do
		Kit.Part(
			m,
			"GatePost",
			Vector3.new(1.4, 10.6, 1),
			CFrame.new(x, B1 + 5.3, outZ),
			Kit.C.Gold,
			Enum.Material.Metal
		)
	end
	Kit.Part(m, "GateBeam", Vector3.new(18.8, 1.2, 1), CFrame.new(0, B1 + 10.6, outZ), Kit.C.Gold, Enum.Material.Metal)
	-- 바깥 간판 (문 위)
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(0, B1 + 13.4, outZ + sz * 0.2), out),
		16,
		3,
		Color3.fromRGB(40, 110, 190),
		"❄ 아이스링크 ICE RINK",
		{ TextColor = Kit.C.White, Light = true }
	)
	-- 안쪽 간판 (문 위, 링크 쪽에서 보이게)
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(0, B1 + 11, sz * (PZ - 0.3)), -out),
		14,
		1.5,
		SIGN,
		if sz > 0 then "출구 · 카페 · 쉼터 · 엘리베이터" else "출구 · 노래방",
		{ TextColor = GOLD_TEXT, Light = true }
	)
	-- 문 양옆 화분 (바깥)
	for _, x in { -12, 12 } do
		Kit.Pot(m, Vector3.new(x, B1, sz * (PZ + 3.2)), Color3.fromRGB(255, 214, 226))
	end
	-- 안쪽 길: 문 → 링크 펜스 출입구 (잔디 위 돌길)
	local rinkZ = Config.Game.Map.Rink.HalfZ
	local z0, z1 = sz * rinkZ, sz * PZ
	Kit.Deco(
		m,
		"InnerPath",
		Vector3.new(9, 0.06, math.abs(z1 - z0)),
		CFrame.new(0, B1 + 0.22, (z0 + z1) / 2),
		PATH,
		Enum.Material.SmoothPlastic
	)
	for _, x in { -4.8, 4.8 } do
		Kit.Deco(
			m,
			"InnerEdge",
			Vector3.new(0.6, 0.1, math.abs(z1 - z0)),
			CFrame.new(x, B1 + 0.24, (z0 + z1) / 2),
			PATH_EDGE,
			Enum.Material.SmoothPlastic
		)
	end
end

------------------------------------------------------------------------
-- 링크사이드 카페 (간판·차양·바닥) — 계산대·테이블은 Venues
------------------------------------------------------------------------

local function cafe(parent: Instance)
	local m = Kit.Model(parent, "RinksideCafe", true)
	-- 카페 바닥 (나무 데크) 두 곳: 서쪽 테이블 / 동쪽 계산대 앞
	for _, r in { { -40, -8, 62, 82 } } do -- v12: 동쪽은 Cafe 건물 바닥
		Kit.Box(
			m,
			"CafeDeck",
			r[1],
			r[2],
			B1 + 0.05,
			B1 + 0.13,
			r[3],
			r[4],
			Color3.fromRGB(196, 150, 112),
			Enum.Material.WoodPlanks,
			{ Collide = false, Shadow = false }
		)
	end
	-- v12: 계산대 쪽 간판·차양은 Cafe 건물이 직접 가짐
	-- 테이블 쪽 간판 (작게)
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(-24, B1 + 8, 86.5), Vector3.new(0, 0, -1)),
		14,
		1.6,
		Color3.fromRGB(120, 70, 50),
		"카페 테이블 · 링크가 보여요",
		{ TextColor = Color3.fromRGB(255, 240, 210), Light = true }
	)
	-- 데크 둘레 화분
	for _, x in { -40, -8 } do
		Kit.Pot(m, Vector3.new(x, B1, 61), Color3.fromRGB(214, 236, 255))
	end
	-- v11: 카페와 정글 후룸 사이 산울타리 (x -46, 길이 닿지 않는 z 63~90) + 가로등
	local hedge = Kit.Part(
		m,
		"CafeHedge",
		Vector3.new(2.4, 3.4, 27),
		CFrame.new(-46, B1 + 1.7, 76.5),
		Color3.fromRGB(70, 140, 70),
		Enum.Material.Grass
	)
	hedge.CastShadow = false
	for _, z in { 66, 76, 86 } do
		Kit.Deco(
			m,
			"HedgeBerry",
			Vector3.new(2.6, 0.6, 1.2),
			CFrame.new(-46, B1 + 3.5, z),
			Color3.fromRGB(220, 40, 60),
			Enum.Material.SmoothPlastic
		)
	end
	Kit.LampPost(m, Vector3.new(-46, B1, 92))
end

------------------------------------------------------------------------
-- v11: 정글 후룸 입구 문 (대기줄 앞, 카페와 확실히 다른 정글 느낌)
------------------------------------------------------------------------

------------------------------------------------------------------------

function Underland.Build(parent: Instance): Folder
	local folder = Kit.Folder(parent, "Underland")
	local paths = Kit.Folder(folder, "Paths")
	-- v13i: 길 모서리는 같은 단면을 공유하고 갈림길만 위에 둔다.
	local loop: {Vector3} = {}
	for i, s in PATHS do
		if i <= 8 then
			table.insert(loop,Vector3.new(s.a.X,0,s.a.Y))
		else
			drawPath(paths,s)
		end
	end
	Kit.Promenade(paths,loop,B1,10,PATH,PATH_EDGE)
	gate(folder, 1)
	gate(folder, -1)
	cafe(folder)

	local signs = Kit.Folder(folder, "Signs")
	local function at(x: number, z: number): Vector3
		return Vector3.new(x, B1, z)
	end
	-- 남쪽 문 앞
	local p = at(16, RZ + 9)
	signpost(signs, p, {
		{ text = "아이스링크 ICE RINK", dir = toward(p, 0, PZ) },
		{ text = "카페 CAFÉ", dir = toward(p, 42, 72) },
		{ text = "쉼터·엘리베이터", dir = Vector3.new(0, 0, 1) },
		{ text = "에스컬레이터 1F (동)", dir = Vector3.new(1, 0, 0) },
	})
	-- 북쪽 문 앞
	p = at(16, -RZ - 9)
	signpost(signs, p, {
		{ text = "아이스링크 ICE RINK", dir = toward(p, 0, -PZ) },
		{ text = "노래방 KARAOKE", dir = Vector3.new(0, 0, -1) },
		{ text = "에스컬레이터 1F (서)", dir = Vector3.new(-1, 0, 0) },
	})
	-- 서쪽 (후룸·사진관·에스컬레이터)
	p = at(-RX - 9, -8)
	signpost(signs, p, {
		{ text = "에스컬레이터 1F", dir = Vector3.new(-1, 0, 0) },
		{ text = "사진관 PHOTO", dir = toward(p, -140, 30) },
		{ text = "아이스링크 · 카페", dir = toward(p, -40, RZ) },
	})
	-- 동쪽
	p = at(RX + 9, -8)
	signpost(signs, p, {
		{ text = "에스컬레이터 1F", dir = Vector3.new(1, 0, 0) },
		{ text = "아이스링크 · 카페", dir = toward(p, 40, RZ) },
		{ text = "노래방", dir = toward(p, 40, -RZ) },
	})
	-- 에스컬레이터에서 내려온 자리 (서·동)
	for _, sx in { -1, 1 } do
		p = at(sx * 212, 36)
		signpost(signs, p, {
			{ text = "아이스링크 · 카페", dir = Vector3.new(-sx, 0, 0) },
			{ text = "노래방 · 사진관", dir = Vector3.new(-sx, 0, -0.6) },
		})
	end
	-- 엘리베이터 앞 갈림길
	p = at(10, 156)
	signpost(signs, p, {
		{ text = "아이스링크 · 카페", dir = Vector3.new(0, 0, -1) },
		{ text = "엘리베이터 (서)", dir = Vector3.new(-1, 0, 0) },
		{ text = "엘리베이터 (동)", dir = Vector3.new(1, 0, 0) },
	})
	return folder
end

return Underland
