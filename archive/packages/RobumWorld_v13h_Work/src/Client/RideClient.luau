--!strict
-- v13f: 회전 축과 객실의 움직임을 분리하고 멀리 있는 관람차의 화면 갱신을 줄인다.
-- v13e: 탑승 링을 동기화하고 멈춘 차체의 반복 이동을 생략한다.
--[[
	RideClient — 움직이는 놀이기구를 이 화면에서 직접 만들고 매 프레임 움직인다.

	서버가 주는 것: workspace.ParkRides.<Id> Attribute (Phase, Start, BoardEnd), Player Attribute (Park_Ride, Park_Seat)
	이 모듈이 하는 것:
	  - 차량(코스터 차·로켓·열기구·회전목마 원판과 말)을 Part로 만든다 (클라이언트에만 존재)
	  - 출발 후 경과 시간 t로 RideDefs가 계산한 위치에 차량과 "탄 사람 전원"을 놓는다
	    (탄 사람 HRP는 서버가 Anchored로 고정해 두었으므로 여기서 옮겨도 서버와 싸우지 않는다)
	  - 내가 타고 있으면 화면 아래 안내 (출발까지 n초 · 내리기)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)
local Social = require(script.Parent.Social)

local RideClient = {}

type Piece = { part: BasePart, offset: CFrame }
type Vehicle = { pieces: { Piece } } -- 한 차체(또는 말 하나)에 붙은 조각들
type RideView = {
	def: RideDefs.RideDef,
	folder: Configuration?,
	vehicles: { Vehicle }, -- Train: 차 순서 / Carousel: 말 순서
	disc: { Piece }?, -- 회전목마 원판 (가운데 기준)
}

local views: { RideView } = {}
local localFolder: Folder = nil :: any

local function newPart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if shape == Enum.PartType.Ball and (math.abs(size.X - size.Y) > 0.02 or math.abs(size.Y - size.Z) > 0.02) then
		-- v11: 타원 공은 구 메시로 (Ball 모양은 정구로 강제됨)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	elseif shape then
		p.Shape = shape
	end
	p.Parent = localFolder
	return p
end

local function add(list: { Piece }, part: BasePart, offset: CFrame)
	table.insert(list, { part = part, offset = offset })
end

------------------------------------------------------------------------
-- 차량 모양
------------------------------------------------------------------------

local CAR_COLORS = {
	Color3.fromRGB(255, 70, 140),
	Color3.fromRGB(80, 160, 255),
	Color3.fromRGB(255, 190, 40),
	Color3.fromRGB(140, 90, 255),
}

local CHROME = Color3.fromRGB(226, 230, 238)
local GOLD = Color3.fromRGB(240, 196, 92)
local DARK = Color3.fromRGB(28, 30, 40)

-- v11 차량 고급화 도우미: 광택 칠, 쐐기, Z축 원통
local function gloss(p: BasePart, r: number?): BasePart
	p.Reflectance = r or 0.12
	return p
end
local function newWedge(name: string, size: Vector3, color: Color3, material: Enum.Material?): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.Color = color
	w.Material = material or Enum.Material.SmoothPlastic
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.Parent = localFolder
	return w
end
local ALONG_Z = CFrame.Angles(0, math.pi / 2, 0) -- 원통(축 X)을 앞뒤(Z)로 눕힘
local ALONG_X = CFrame.new()
local function wheelSet(list: { Piece }, halfW: number, zs: { number }, y: number)
	for _, z in zs do
		for _, sx in { -1, 1 } do
			add(
				list,
				newPart("Wheel", Vector3.new(0.4, 0.9, 0.9), DARK, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder),
				CFrame.new(sx * halfW, y, z) * ALONG_X
			)
			add(
				list,
				gloss(
					newPart("Hub", Vector3.new(0.42, 0.45, 0.45), CHROME, Enum.Material.Metal, Enum.PartType.Cylinder),
					0.3
				),
				CFrame.new(sx * (halfW + 0.02), y, z) * ALONG_X
			)
		end
	end
end

local function coasterCar(index: number, per: number): Vehicle
	-- v11: 둥근 옆면 + 광택 칠 + 크롬 띠 + 바퀴 + 쿠션 머리받이 + 첫 칸 조각 코·쌍 헤드라이트, 끝 칸 미등
	local list: { Piece } = {}
	local color = CAR_COLORS[(index - 1) % #CAR_COLORS + 1]
	local len = if per == 4 then 5.6 else 3.4
	add(
		list,
		newPart("Chassis", Vector3.new(3.2, 0.5, len - 0.2), Color3.fromRGB(40, 44, 70), Enum.Material.Metal),
		CFrame.new(0, -0.65, 0)
	)
	wheelSet(list, 1.45, { -len / 2 + 0.7, len / 2 - 0.7 }, -0.85)
	add(list, gloss(newPart("Body", Vector3.new(2.6, 1.1, len), color)), CFrame.new(0, 0.1, 0))
	for _, sx in { -1, 1 } do
		-- 둥근 옆구리 (눕힌 원통)
		add(
			list,
			gloss(
				newPart("Side", Vector3.new(len, 1.2, 1.2), color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			),
			CFrame.new(sx * 1.25, 0.1, 0) * ALONG_Z
		)
		add(
			list,
			gloss(newPart("Chrome", Vector3.new(0.12, 0.18, len + 0.05), CHROME, Enum.Material.Metal), 0.35),
			CFrame.new(sx * 1.86, 0.25, 0)
		)
		-- 옆 번호판 (빛남)
		add(
			list,
			newPart("Number", Vector3.new(0.06, 0.5, 0.9), Color3.fromRGB(255, 244, 200), Enum.Material.Neon),
			CFrame.new(sx * 1.87, -0.15, 0)
		)
	end
	add(list, newPart("Stripe", Vector3.new(2.62, 0.22, len + 0.04), Color3.new(1, 1, 1)), CFrame.new(0, 0.55, 0))
	local rows: { number } = if per == 4 then { -1.3, 1.3 } else { 0 }
	for _, z in rows do
		add(
			list,
			newPart("Cushion", Vector3.new(3, 0.35, 1.4), Color3.fromRGB(36, 36, 52), Enum.Material.Fabric),
			CFrame.new(0, 0.75, z + 0.1)
		)
		add(
			list,
			newPart("SeatBack", Vector3.new(3.1, 1.6, 0.35), Color3.fromRGB(36, 36, 52), Enum.Material.Fabric),
			CFrame.new(0, 1.45, z + 0.9) * CFrame.Angles(math.rad(-8), 0, 0)
		)
		for _, hx in { -0.75, 0.75 } do
			add(
				list,
				newPart("Headrest", Vector3.new(1.0, 0.8, 0.4), color, Enum.Material.Fabric, Enum.PartType.Ball),
				CFrame.new(hx, 2.35, z + 1.0)
			)
		end
		add(
			list,
			gloss(
				newPart("LapBar", Vector3.new(2.9, 0.26, 0.26), CHROME, Enum.Material.Metal, Enum.PartType.Cylinder),
				0.35
			),
			CFrame.new(0, 1.55, z - 0.6)
		)
		for _, sx in { -1.35, 1.35 } do
			add(
				list,
				gloss(newPart("LapArm", Vector3.new(0.18, 0.9, 0.18), CHROME, Enum.Material.Metal), 0.35),
				CFrame.new(sx, 1.15, z - 0.45) * CFrame.Angles(math.rad(-25), 0, 0)
			)
		end
	end
	if index == 1 then
		-- 조각 코 (쐐기 2장) + 별 엠블럼 + 쌍 헤드라이트
		add(
			list,
			gloss(newWedge("Nose", Vector3.new(3.6, 1.1, 1.8), color)),
			CFrame.new(0, 0.1, -len / 2 - 0.9) * CFrame.Angles(0, math.pi, 0)
		)
		add(list, newPart("NoseChin", Vector3.new(3.6, 0.5, 1.8), color), CFrame.new(0, -0.65, -len / 2 - 0.9))
		add(
			list,
			newPart("Emblem", Vector3.new(0.7, 0.7, 0.1), GOLD, Enum.Material.Neon, Enum.PartType.Ball),
			CFrame.new(0, 0.25, -len / 2 - 1.0)
		)
		for _, sx in { -1.2, 1.2 } do
			add(
				list,
				newPart(
					"Headlight",
					Vector3.new(0.2, 0.55, 0.55),
					Color3.fromRGB(255, 250, 220),
					Enum.Material.Neon,
					Enum.PartType.Cylinder
				),
				CFrame.new(sx, -0.35, -len / 2 - 1.82) * ALONG_Z
			)
		end
	else
		add(
			list,
			newPart("Coupler", Vector3.new(0.5, 0.4, 1.2), CHROME, Enum.Material.Metal),
			CFrame.new(0, -0.6, -len / 2 - 0.4)
		)
	end
	if index == 4 then
		for _, sx in { -1.1, 1.1 } do
			add(
				list,
				newPart("TailLight", Vector3.new(0.6, 0.3, 0.1), Color3.fromRGB(255, 40, 60), Enum.Material.Neon),
				CFrame.new(sx, 0.2, len / 2 + 0.05)
			)
		end
	end
	return { pieces = list }
end

local function rocketCar(index: number): Vehicle
	-- v11: 둥근 동체 + 원뿔 코 + 유리 캐노피 + 지느러미 3장 + 엔진 노즐·불꽃 + 창문 띠
	local list: { Piece } = {}
	local color = if index % 2 == 1 then Color3.fromRGB(236, 240, 252) else Color3.fromRGB(120, 200, 255)
	local red = Color3.fromRGB(230, 50, 80)
	add(
		list,
		gloss(
			newPart("Hull", Vector3.new(4.4, 2.2, 2.2), color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder),
			0.2
		),
		CFrame.new(0, 0, 0.2) * ALONG_Z
	)
	add(list, gloss(newPart("Deck", Vector3.new(3.2, 0.8, 4), color), 0.15), CFrame.new(0, 0.3, 0.2))
	-- 원뿔 코: 크기를 줄여 가며 공 3개
	for k, d in { 2.0, 1.5, 0.9 } do
		add(
			list,
			gloss(
				newPart("Nose", Vector3.new(d, d, d * 1.1), red, Enum.Material.SmoothPlastic, Enum.PartType.Ball),
				0.2
			),
			CFrame.new(0, 0, -2.0 - k * 0.55)
		)
	end
	add(
		list,
		newPart("NoseTip", Vector3.new(0.3, 0.3, 0.3), CHROME, Enum.Material.Metal, Enum.PartType.Ball),
		CFrame.new(0, 0, -3.95)
	)
	-- 캐노피 유리
	local glass = newPart(
		"Canopy",
		Vector3.new(2.6, 1.4, 1.8),
		Color3.fromRGB(150, 210, 255),
		Enum.Material.Glass,
		Enum.PartType.Ball
	)
	glass.Transparency = 0.45
	glass.Reflectance = 0.3
	add(list, glass, CFrame.new(0, 1.0, -1.3))
	add(list, newPart("SeatBack", Vector3.new(3, 1.6, 0.4), DARK, Enum.Material.Fabric), CFrame.new(0, 1.3, 1.3))
	-- 지느러미 3장 (좌·우·위)
	for _, a in { -math.pi / 2, math.pi / 2, 0 } do
		local cf = CFrame.new(0, 0, 1.9) * CFrame.Angles(0, 0, a) * CFrame.new(0, 1.35, 0)
		add(list, gloss(newWedge("Fin", Vector3.new(0.2, 1.3, 1.8), red), 0.15), cf)
	end
	-- 창문 띠
	for _, sx in { -1, 1 } do
		for k = 0, 2 do
			add(
				list,
				newPart(
					"Window",
					Vector3.new(0.1, 0.4, 0.4),
					Color3.fromRGB(140, 220, 255),
					Enum.Material.Neon,
					Enum.PartType.Ball
				),
				CFrame.new(sx * 1.08, 0.05, -0.6 + k * 0.8)
			)
		end
	end
	-- 엔진 노즐 + 불꽃
	add(
		list,
		gloss(newPart("Nozzle", Vector3.new(0.6, 1.6, 1.6), CHROME, Enum.Material.Metal, Enum.PartType.Cylinder), 0.3),
		CFrame.new(0, 0, 2.6) * ALONG_Z
	)
	local flame = newPart(
		"Thruster",
		Vector3.new(1.2, 1.1, 1.1),
		Color3.fromRGB(110, 200, 255),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	flame.Transparency = 0.2
	add(list, flame, CFrame.new(0, 0, 3.1))
	return { pieces = list }
end

local BALLOON_SCHEMES = {
	{ Color3.fromRGB(255, 120, 150), Color3.fromRGB(255, 230, 120) },
	{ Color3.fromRGB(120, 190, 255), Color3.fromRGB(255, 255, 255) },
	{ Color3.fromRGB(170, 120, 255), Color3.fromRGB(255, 170, 220) },
	{ Color3.fromRGB(110, 210, 160), Color3.fromRGB(255, 240, 190) },
}

local function balloonCar(index: number): Vehicle
	local list: { Piece } = {}
	local scheme = BALLOON_SCHEMES[(index - 1) % #BALLOON_SCHEMES + 1]
	-- 바구니 (바닥 + 낮은 벽 4장)
	local wood = Color3.fromRGB(150, 104, 64)
	add(list, newPart("BasketFloor", Vector3.new(5.6, 0.4, 5.6), wood, Enum.Material.WoodPlanks), CFrame.new(0, 0.2, 0))
	local wallCf =
		{ CFrame.new(0, 1.4, -2.8), CFrame.new(0, 1.4, 2.8), CFrame.new(-2.8, 1.4, 0), CFrame.new(2.8, 1.4, 0) }
	local wallSize = {
		Vector3.new(5.6, 2.4, 0.3),
		Vector3.new(5.6, 2.4, 0.3),
		Vector3.new(0.3, 2.4, 5.6),
		Vector3.new(0.3, 2.4, 5.6),
	}
	for i = 1, 4 do
		add(list, newPart("BasketWall", wallSize[i], wood, Enum.Material.WoodPlanks), wallCf[i])
	end
	add(
		list,
		newPart("BasketRim", Vector3.new(6, 0.3, 6), Color3.fromRGB(110, 70, 40), Enum.Material.Wood),
		CFrame.new(0, 2.7, 0)
	)
	-- 밧줄 4개
	for _, c in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		local a = c * 2.6 + Vector3.new(0, 2.8, 0)
		local b = c * 2 + Vector3.new(0, 8.6, 0)
		local mid = (a + b) / 2
		local rope = newPart("Rope", Vector3.new(0.12, 0.12, (b - a).Magnitude), Color3.fromRGB(90, 60, 40))
		add(list, rope, CFrame.lookAt(mid, b))
	end
	-- 풍선 (v11): 타원 몸체 + 아래로 좁아지는 목 + 세로 줄무늬(얇은 타원 6장 → 12줄) + 꼭대기 원
	add(
		list,
		gloss(
			newPart("Envelope", Vector3.new(12, 13, 12), scheme[1], Enum.Material.SmoothPlastic, Enum.PartType.Ball),
			0.05
		),
		CFrame.new(0, 15.2, 0)
	)
	add(
		list,
		newPart("EnvelopeLow", Vector3.new(8.4, 7, 8.4), scheme[1], Enum.Material.SmoothPlastic, Enum.PartType.Ball),
		CFrame.new(0, 11, 0)
	)
	for k = 0, 5 do
		add(
			list,
			newPart("Gore", Vector3.new(0.9, 13.06, 12.06), scheme[2], Enum.Material.SmoothPlastic, Enum.PartType.Ball),
			CFrame.new(0, 15.2, 0) * CFrame.Angles(0, k / 6 * math.pi, 0)
		)
	end
	add(
		list,
		newPart("Crown", Vector3.new(0.6, 3.4, 3.4), scheme[2], Enum.Material.SmoothPlastic, Enum.PartType.Cylinder),
		CFrame.new(0, 21.55, 0) * CFrame.Angles(0, 0, math.pi / 2)
	)
	add(
		list,
		newPart(
			"Skirt",
			Vector3.new(2.6, 3.4, 3.4),
			Color3.fromRGB(240, 236, 226),
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		),
		CFrame.new(0, 8.4, 0) * CFrame.Angles(0, 0, math.pi / 2)
	)
	local burner = newPart("Burner", Vector3.new(1.2, 0.8, 1.2), Color3.fromRGB(255, 170, 60), Enum.Material.Neon)
	add(list, burner, CFrame.new(0, 7.6, 0))
	-- v11: 바구니 테두리 크리스마스 갈런드 + 전구, 모래주머니, 버너 불빛
	for k = 0, 23 do
		local t = k / 24 * 4
		local side = math.floor(t)
		local f = t - side
		local pts = { Vector3.new(-3, 0, -3), Vector3.new(3, 0, -3), Vector3.new(3, 0, 3), Vector3.new(-3, 0, 3) }
		local p = pts[side + 1]:Lerp(pts[(side + 1) % 4 + 1], f) + Vector3.new(0, 2.85, 0)
		add(
			list,
			newPart(
				"Garland",
				Vector3.new(0.7, 0.7, 0.7),
				Color3.fromRGB(30, 110, 60),
				Enum.Material.Grass,
				Enum.PartType.Ball
			),
			CFrame.new(p)
		)
		if k % 2 == 0 then
			add(
				list,
				newPart(
					"GarlandBulb",
					Vector3.new(0.28, 0.28, 0.28),
					if k % 4 == 0 then Color3.fromRGB(255, 70, 80) else Color3.fromRGB(255, 220, 120),
					Enum.Material.Neon,
					Enum.PartType.Ball
				),
				CFrame.new(p + Vector3.new(0, 0.3, 0))
			)
		end
	end
	for _, c in { Vector3.new(3.1, 0, 0), Vector3.new(-3.1, 0, 0), Vector3.new(0, 0, 3.1), Vector3.new(0, 0, -3.1) } do
		add(
			list,
			newPart(
				"Sandbag",
				Vector3.new(0.8, 1, 0.8),
				Color3.fromRGB(200, 170, 120),
				Enum.Material.Fabric,
				Enum.PartType.Ball
			),
			CFrame.new(c + Vector3.new(0, 1.6, 0))
		)
	end
	return { pieces = list }
end

-- 회전목마 말 (v11 HD): ReplicatedStorage.ParkClientAssets.CarouselHorseHD
--   전통 회전목마 도약 자세 말 (굴레·고삐·장식 안장·등자·방울·금 발굽, 파트 230여 개), 정면 = -Z, 기준점 = 기둥 축 · 발굽 바닥
--   Attribute Park_SaddleTop(발굽→안장 높이), Park_SaddleZ(기둥→안장 거리), 파트별 Park_Tint = Coat/Trim/Gold
--   말마다 털색(Coat)·마구 색(Trim)을 바꾸고, 광택 코팅(SmoothPlastic + 반사)으로 칠한 목마처럼.
--   HD 에셋이 없으면 예전 CarouselHorse → 그것도 없으면 블록 말.
local HORSE_COATS = {
	{ Color3.fromRGB(250, 249, 246), Color3.fromRGB(196, 24, 44) }, -- 순백 + 크리스마스 빨강
	{ Color3.fromRGB(70, 50, 44), Color3.fromRGB(214, 170, 60) }, -- 흑갈색 + 금
	{ Color3.fromRGB(244, 228, 200), Color3.fromRGB(20, 110, 64) }, -- 크림 + 상록 초록
	{ Color3.fromRGB(196, 200, 210), Color3.fromRGB(40, 70, 160) }, -- 회백(dapple) + 로열 블루
	{ Color3.fromRGB(226, 172, 100), Color3.fromRGB(150, 20, 60) }, -- 팔로미노 + 와인
	{ Color3.fromRGB(255, 228, 236), Color3.fromRGB(120, 70, 170) }, -- 벚꽃 분홍 + 보라
}
local HORSE_DROP = -5.0 -- 앉은 사람 HRP 기준 발굽 높이 (옛 말)
local horseTemplate: Model? = nil
local horseHD = false
local function getHorseTemplate(): Model?
	if horseTemplate then
		return horseTemplate
	end
	local folder = ReplicatedStorage:FindFirstChild("ParkClientAssets")
	local hd = folder and folder:FindFirstChild("CarouselHorseHD")
	local src = hd or (folder and folder:FindFirstChild("CarouselHorse"))
	if src and src:IsA("Model") then
		local m = src:Clone()
		m:PivotTo(CFrame.new())
		if not hd then
			m:ScaleTo(m:GetScale() * 0.8)
		end
		horseHD = hd ~= nil
		horseTemplate = m
	end
	return horseTemplate
end

-- 금 기둥 + 띠 고리 + 꼭대기 장식 (기둥 조각은 이름 "Pole" → 오르내리지 않음)
local POLE_GOLD = Color3.fromRGB(240, 196, 92)
local function addPole(list: { Piece }, z: number)
	local function pole(size: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType?, cf: CFrame)
		local p = newPart("Pole", size, color, mat, shape)
		p.Reflectance = if mat == Enum.Material.Metal then 0.25 else 0
		add(list, p, CFrame.new(0, 2.1, z) * cf)
	end
	-- 몸통 (위아래 끝 = ±9)
	pole(Vector3.new(0.34, 18, 0.34), POLE_GOLD, Enum.Material.Metal, Enum.PartType.Block, CFrame.new())
	-- 띠 고리 (번갈아 금·크림, 기둥에 딱 붙게)
	for k = 0, 15 do
		pole(
			Vector3.new(0.22, 0.46, 0.46),
			if k % 2 == 0 then Color3.fromRGB(255, 236, 180) else Color3.fromRGB(214, 160, 60),
			Enum.Material.Metal,
			Enum.PartType.Cylinder,
			CFrame.new(0, -7.5 + k, 0) * CFrame.Angles(0, 0, math.pi / 2)
		)
	end
	-- 위·아래 금 고리 + 꼭대기 크리스털 장식
	for _, y in { -8.6, 7.6, 8.4 } do
		pole(
			Vector3.new(0.3, 0.7, 0.7),
			POLE_GOLD,
			Enum.Material.Metal,
			Enum.PartType.Cylinder,
			CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2)
		)
	end
	pole(
		Vector3.one * 0.62,
		Color3.fromRGB(255, 120, 140),
		Enum.Material.Glass,
		Enum.PartType.Ball,
		CFrame.new(0, 8.95, 0)
	)
end

local function carouselHorse(index: number): Vehicle
	local list: { Piece } = {}
	local coat = HORSE_COATS[(index - 1) % #HORSE_COATS + 1]
	local template = getHorseTemplate()
	local poleZ = -0.2
	if template then
		local drop = HORSE_DROP
		local zOff = -0.4
		if horseHD then
			local top = template:GetAttribute("Park_SaddleTop")
			local sz = template:GetAttribute("Park_SaddleZ")
			drop = -((if type(top) == "number" then top else 3.4) + 1.6)
			zOff = -(if type(sz) == "number" then sz else 0.72)
			poleZ = zOff
		end
		local base = CFrame.new(0, drop, zOff)
		for _, d in template:GetDescendants() do
			if d:IsA("BasePart") then
				local p = d:Clone()
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = true
				local tint = d:GetAttribute("Park_Tint")
				if horseHD then
					if tint == "Coat" then
						p.Color = coat[1]
						p.Material = Enum.Material.SmoothPlastic
						p.Reflectance = 0.06
					elseif tint == "Trim" then
						p.Color = coat[2]
						p.Material = Enum.Material.SmoothPlastic
						p.Reflectance = 0.08
					elseif tint == "Gold" then
						p.Color = POLE_GOLD
						p.Material = Enum.Material.Metal
						p.Reflectance = 0.3
					end
				else
					if d.Name == "Body" then
						p.Color = coat[1]
					elseif d.Name == "Mane" or d.Name == "Tail" or d.Name == "Feet" then
						p.Color = POLE_GOLD
					elseif d.Name == "Saddle" then
						p.Color = coat[2]
					end
					p.Material = Enum.Material.SmoothPlastic
				end
				p.Parent = localFolder
				add(list, p, base * d.CFrame)
			end
		end
	else
		local body = coat[1]
		add(list, newPart("Body", Vector3.new(1.6, 1.6, 3.6), body), CFrame.new(0, -2.2, 0))
		add(list, newPart("Head", Vector3.new(1.1, 1.1, 2), body), CFrame.new(0, -0.3, -2.4))
		add(list, newPart("Saddle", Vector3.new(1.8, 0.4, 1.6), coat[2]), CFrame.new(0, -1.35, 0.2))
	end
	addPole(list, poleZ)
	return { pieces = list }
end

local function logBoat(index: number): Vehicle
	local list: { Piece } = {}
	local log = Color3.fromRGB(140, 92, 54)
	add(list, newPart("Hull", Vector3.new(3.4, 1.4, 5.4), log, Enum.Material.Wood), CFrame.new(0, 0.2, 0))
	add(
		list,
		newPart("Bow", Vector3.new(3, 1.6, 1.4), log:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Wood),
		CFrame.new(0, 0.6, -3)
	)
	add(
		list,
		newPart("Seat", Vector3.new(2.8, 0.4, 3.6), Color3.fromRGB(90, 60, 36), Enum.Material.Wood),
		CFrame.new(0, 0.7, 0.2)
	)
	if index == 1 then
		add(
			list,
			newPart("Face", Vector3.new(2.4, 1.2, 0.3), Color3.fromRGB(255, 220, 120), Enum.Material.Neon),
			CFrame.new(0, 0.9, -3.8)
		)
	end
	return { pieces = list }
end

local function palaceBoat(index: number): Vehicle
	-- v11: 아라비안 궁전 배 — 휘어 올라간 뱃머리·고물(쐐기), 금 소용돌이 띠, 쿠션, 네 기둥 차양 + 양파 지붕, 등불
	local list: { Piece } = {}
	local color = if index % 2 == 1 then Color3.fromRGB(170, 34, 64) else Color3.fromRGB(32, 100, 146)
	local cushion = if index % 2 == 1 then Color3.fromRGB(250, 200, 90) else Color3.fromRGB(240, 120, 160)
	add(list, gloss(newPart("Hull", Vector3.new(3.8, 1.2, 5.6), color)), CFrame.new(0, 0.1, 0))
	add(list, newPart("Keel", Vector3.new(2.4, 0.6, 5), color:Lerp(Color3.new(0, 0, 0), 0.3)), CFrame.new(0, -0.7, 0))
	-- 뱃머리·고물: 위로 휘어 오르는 쐐기 2단
	for _, dir in { -1, 1 } do
		local rot = if dir < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.new()
		add(list, gloss(newWedge("Bow", Vector3.new(3.8, 1.6, 1.6), color)), CFrame.new(0, 0.3, dir * 3.6) * rot)
		add(list, gloss(newWedge("BowTip", Vector3.new(1.2, 1.8, 1.2), color)), CFrame.new(0, 1.6, dir * 4.1) * rot)
		add(
			list,
			gloss(newPart("Scroll", Vector3.new(0.5, 0.9, 0.9), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder), 0.3),
			CFrame.new(0, 2.6, dir * 4.4)
		)
	end
	for _, sx in { -1, 1 } do
		add(
			list,
			gloss(newPart("Trim", Vector3.new(0.2, 0.3, 5.8), GOLD, Enum.Material.Metal), 0.3),
			CFrame.new(sx * 1.92, 0.65, 0)
		)
		for k = -2, 2 do
			add(
				list,
				newPart("Medallion", Vector3.new(0.12, 0.45, 0.45), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder),
				CFrame.new(sx * 1.93, 0.15, k * 1.05)
			)
		end
	end
	add(list, newPart("Cushion", Vector3.new(3.2, 0.5, 4.6), cushion, Enum.Material.Fabric), CFrame.new(0, 0.85, 0))
	for _, z in { -1.6, 1.6 } do
		add(
			list,
			newPart(
				"Pillow",
				Vector3.new(0.7, 0.7, 0.7),
				Color3.fromRGB(255, 240, 220),
				Enum.Material.Fabric,
				Enum.PartType.Ball
			),
			CFrame.new(-1.3, 1.3, z)
		)
		add(
			list,
			newPart(
				"Pillow",
				Vector3.new(0.7, 0.7, 0.7),
				Color3.fromRGB(255, 240, 220),
				Enum.Material.Fabric,
				Enum.PartType.Ball
			),
			CFrame.new(1.3, 1.3, z)
		)
	end
	-- 차양: 금 기둥 4개 + 줄무늬 천 + 양파 지붕
	for _, sx in { -1.7, 1.7 } do
		for _, z in { -2.4, 2.4 } do
			add(
				list,
				gloss(newPart("Post", Vector3.new(0.18, 4.2, 0.18), GOLD, Enum.Material.Metal), 0.3),
				CFrame.new(sx, 2.9, z)
			)
		end
	end
	add(
		list,
		newPart("Awning", Vector3.new(3.8, 0.25, 5.2), Color3.fromRGB(255, 244, 226), Enum.Material.Fabric),
		CFrame.new(0, 5.0, 0)
	)
	for k = -2, 2 do
		add(
			list,
			newPart("AwningStripe", Vector3.new(3.82, 0.27, 0.45), color, Enum.Material.Fabric),
			CFrame.new(0, 5.0, k * 1.05)
		)
	end
	add(
		list,
		gloss(newPart("Dome", Vector3.new(1.8, 1.6, 1.8), GOLD, Enum.Material.Metal, Enum.PartType.Ball), 0.3),
		CFrame.new(0, 5.7, 0)
	)
	add(list, newPart("Spire", Vector3.new(0.15, 1, 0.15), GOLD, Enum.Material.Metal), CFrame.new(0, 6.9, 0))
	add(
		list,
		newPart(
			"Lamp",
			Vector3.new(0.6, 0.8, 0.6),
			Color3.fromRGB(255, 170, 70),
			Enum.Material.Neon,
			Enum.PartType.Ball
		),
		CFrame.new(0, 3.3, -4.4)
	)
	return { pieces = list }
end

local function monorailCar(index: number, total: number): Vehicle
	-- v11: 유선형 미래 열차 — 둥근 지붕, 통유리 창 띠, 문 테두리, 하늘색 띠, 대차 덮개, 앞·뒤 둥근 코 + 헤드라이트
	local list: { Piece } = {}
	local white = Color3.fromRGB(246, 247, 252)
	local blue = Color3.fromRGB(50, 140, 230)
	add(list, gloss(newPart("Body", Vector3.new(3.6, 1.6, 5.2), white), 0.15), CFrame.new(0, 0.1, 0))
	add(list, gloss(newPart("Band", Vector3.new(3.66, 0.45, 5.24), blue), 0.15), CFrame.new(0, -0.35, 0))
	add(
		list,
		newPart("Skirt", Vector3.new(2.4, 1, 4.8), Color3.fromRGB(70, 74, 90), Enum.Material.Metal),
		CFrame.new(0, -1.1, 0)
	)
	-- 통유리 창 (양옆) + 창틀
	for _, sx in { -1, 1 } do
		local glass = newPart("Window", Vector3.new(0.12, 1.5, 4.6), Color3.fromRGB(120, 190, 240), Enum.Material.Glass)
		glass.Transparency = 0.5
		glass.Reflectance = 0.35
		add(list, glass, CFrame.new(sx * 1.74, 1.7, 0))
		for _, z in { -2.35, 0, 2.35 } do
			add(list, gloss(newPart("Frame", Vector3.new(0.16, 1.6, 0.18), white), 0.15), CFrame.new(sx * 1.76, 1.7, z))
		end
		add(
			list,
			newPart("DoorLine", Vector3.new(0.05, 1.4, 0.05), Color3.fromRGB(180, 186, 200)),
			CFrame.new(sx * 1.82, 0.2, 0)
		)
	end
	-- 둥근 지붕 (눕힌 원통) + 하늘색 지붕선
	add(
		list,
		gloss(
			newPart("Roof", Vector3.new(5.2, 1.2, 3.6), white, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder),
			0.15
		),
		CFrame.new(0, 2.5, 0) * ALONG_Z * CFrame.Angles(0, 0, 0)
	)
	add(list, newPart("RoofLine", Vector3.new(0.6, 0.2, 5.3), blue), CFrame.new(0, 3.08, 0))
	add(list, newPart("Canopy", Vector3.new(3.4, 0.3, 4.6), white), CFrame.new(0, 2.45, 0))
	add(list, newPart("SeatBack", Vector3.new(3, 1.4, 0.3), blue, Enum.Material.Fabric), CFrame.new(0, 1.3, 1.6))
	if index == 1 or index == total then
		local dir = if index == 1 then -1 else 1
		add(
			list,
			gloss(
				newPart("Nose", Vector3.new(3.6, 3.0, 2.6), white, Enum.Material.SmoothPlastic, Enum.PartType.Ball),
				0.15
			),
			CFrame.new(0, 1.0, dir * 2.7)
		)
		local wind = newPart(
			"Windshield",
			Vector3.new(2.8, 1.3, 1.6),
			Color3.fromRGB(80, 140, 200),
			Enum.Material.Glass,
			Enum.PartType.Ball
		)
		wind.Transparency = 0.3
		wind.Reflectance = 0.4
		add(list, wind, CFrame.new(0, 1.7, dir * 3.0))
		for _, sx in { -0.9, 0.9 } do
			add(
				list,
				newPart(
					"Headlight",
					Vector3.new(0.5, 0.3, 0.2),
					if dir < 0 then Color3.fromRGB(255, 250, 220) else Color3.fromRGB(255, 50, 70),
					Enum.Material.Neon
				),
				CFrame.new(sx, 0.2, dir * 3.95)
			)
		end
	end
	return { pieces = list }
end

local function galleon(def: RideDefs.RideDef): Vehicle
	-- v10: 대형 360° 배. 오프셋 기준 = 배 바닥 가운데 (SwingBoat). 길이 = 로컬 X, 축은 (0, Arm, 0)
	local list: { Piece } = {}
	local arm = def.Arm or 13.5
	local L = def.HullLength or 16
	local W = def.HullWidth or 6
	local wood = Color3.fromRGB(130, 70, 40)
	local dark = Color3.fromRGB(70, 40, 26)
	local gold = Color3.fromRGB(240, 200, 90)
	add(list, newPart("Hull", Vector3.new(L, 1, W), wood, Enum.Material.WoodPlanks), CFrame.new(0, 0.5, 0))
	add(list, newPart("Keel", Vector3.new(L * 0.8, 1.6, W * 0.6), dark, Enum.Material.Wood), CFrame.new(0, -0.6, 0))
	for _, sz in { -1, 1 } do
		add(
			list,
			newPart("Side", Vector3.new(L, 3, 0.6), wood, Enum.Material.WoodPlanks),
			CFrame.new(0, 2, sz * (W / 2 - 0.3))
		)
		add(
			list,
			newPart("Trim", Vector3.new(L, 0.4, 0.8), gold, Enum.Material.Metal),
			CFrame.new(0, 3.6, sz * (W / 2 - 0.3))
		)
		-- 팔 (배 → 축)
		add(
			list,
			newPart("Arm", Vector3.new(1.2, arm, 1.2), Color3.fromRGB(60, 50, 80), Enum.Material.Metal),
			CFrame.new(0, arm / 2 + 1, sz * (W / 2 + 0.9))
		)
		for _, ax in { -1, 1 } do
			add(
				list,
				newPart("Strut", Vector3.new(0.6, arm * 0.9, 0.6), Color3.fromRGB(60, 50, 80), Enum.Material.Metal),
				CFrame.new(ax * L * 0.18, arm / 2 + 1, sz * (W / 2 + 0.9)) * CFrame.Angles(0, 0, ax * math.rad(-14))
			)
		end
	end
	for _, sx in { -1, 1 } do
		-- 뱃머리·꼬리 (높이 올라간 끝)
		add(
			list,
			newPart("Stern", Vector3.new(3, 5, W), dark, Enum.Material.Wood),
			CFrame.new(sx * (L / 2 + 0.8), 3, 0) * CFrame.Angles(0, 0, math.rad(sx * -18))
		)
		add(
			list,
			newPart("Figure", Vector3.new(1.2, 2.4, 1.2), gold, Enum.Material.Metal),
			CFrame.new(sx * (L / 2 + 2.4), 6, 0)
		)
	end
	-- 줄마다 의자 + 안전바 (거꾸로 돌아도 꽉)
	for _, x in (def.Rows or {}) :: { number } do
		local y = 2.6 + math.abs(x) * 0.25
		local back = if x < 0 then -1 else 1
		add(list, newPart("Bench", Vector3.new(1.4, 0.6, W - 1.4), dark, Enum.Material.Wood), CFrame.new(x, y - 1.3, 0))
		add(
			list,
			newPart("SeatBack", Vector3.new(0.5, 2.4, W - 1.4), dark, Enum.Material.Wood),
			CFrame.new(x + back * 0.9, y - 0.2, 0)
		)
		add(
			list,
			newPart("LapBar", Vector3.new(0.3, 0.3, W - 1.6), gold, Enum.Material.Metal),
			CFrame.new(x - back * 1.1, y - 0.2, 0)
		)
	end
	add(
		list,
		newPart("Flag", Vector3.new(3, 1.6, 0.1), Color3.fromRGB(30, 30, 34), Enum.Material.Fabric),
		CFrame.new(0, 5, 0)
	)
	-- v11: 옆구리 방패 줄 + 양끝 등불 + 선체 금 테두리 장식
	for _, sz in { -1, 1 } do
		for k = -3, 3 do
			local x = k * L / 8
			add(
				list,
				newPart(
					"Shield",
					Vector3.new(0.3, 1.3, 1.3),
					if k % 2 == 0 then Color3.fromRGB(190, 30, 50) else Color3.fromRGB(240, 236, 226),
					Enum.Material.SmoothPlastic,
					Enum.PartType.Cylinder
				),
				CFrame.new(x, 2.2, sz * (W / 2 + 0.35)) * CFrame.Angles(0, math.pi / 2, 0)
			)
			add(
				list,
				newPart("ShieldBoss", Vector3.new(0.35, 0.45, 0.45), gold, Enum.Material.Metal, Enum.PartType.Cylinder),
				CFrame.new(x, 2.2, sz * (W / 2 + 0.45)) * CFrame.Angles(0, math.pi / 2, 0)
			)
		end
	end
	for _, sx in { -1, 1 } do
		add(
			list,
			newPart("Lantern", Vector3.new(0.9, 1.2, 0.9), Color3.fromRGB(255, 180, 80), Enum.Material.Neon),
			CFrame.new(sx * (L / 2 - 0.4), 5.2, 0)
		)
		add(
			list,
			newPart("LanternCap", Vector3.new(1.1, 0.3, 1.1), gold, Enum.Material.Metal),
			CFrame.new(sx * (L / 2 - 0.4), 5.95, 0)
		)
	end
	return { pieces = list }
end

local function skyCar(): Vehicle
	local pieces: { Piece }={}
	local navy=Color3.fromRGB(24,36,64)
	local gold=Color3.fromRGB(255,200,112)
	local red=Color3.fromRGB(199,50,75)
	local v=Vector3.new
	for i=1,16 do
		local slot=RideDefs.DropSlot(i)
		local function piece(name:string,size:Vector3,offset:CFrame,c:Color3,mat:Enum.Material)
			add(pieces,newPart(name,size,c,mat),slot*offset)
		end
		piece("Chassis",v(4.1,1.25,1.4),CFrame.new(0,0.25,1.35),navy,Enum.Material.Metal)
		piece("Crest",v(4.12,0.28,1.45),CFrame.new(0,0.98,1.35),gold,Enum.Material.Neon)
		piece("Shell",v(2.85,3.8,0.52),CFrame.new(0,1.55,0.95),red,Enum.Material.SmoothPlastic)
		piece("Seat",v(2.85,0.6,2.3),CFrame.new(0,-0.3,0),navy,Enum.Material.SmoothPlastic)
		for side=-1,1,2 do
			piece("Guard",v(0.23,1.9,0.27),CFrame.new(side*1.13,1.72,-0.73)*CFrame.Angles(0.22,0,0),navy,Enum.Material.Metal)
		end
		piece("Trim",v(2.55,0.24,0.32),CFrame.new(0,0.85,-0.97),gold,Enum.Material.Metal)
		piece("Light",v(2.6,0.16,0.23),CFrame.new(0,-0.33,-1.14),gold,Enum.Material.Neon)
	end
	return {pieces=pieces}
end

-- v13f: 앞뒤 두 겹 테두리와 별 무늬 살은 축을 따라 회전하고 12개 객실은 수평으로 매단다.
local function buildWheel(view: RideView)
	local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
	local brass = Color3.fromRGB(214, 161, 84)
	local pearl = Color3.fromRGB(255, 228, 160)
	local ink = Color3.fromRGB(25, 44, 73)
	local palette = {
		Color3.fromRGB(52, 175, 175), Color3.fromRGB(218, 81, 109),
		Color3.fromRGB(106, 110, 210), Color3.fromRGB(235, 151, 54),
	}
	local metal, glow = Enum.Material.Metal, Enum.Material.Neon
	local disc: { Piece } = {}
	view.disc = disc
	local function line(a: Vector3, b: Vector3, w: number, tint: Color3, mat: Enum.Material)
		local len = (a - b).Magnitude
		add(disc, newPart("WheelRim", v(w, w, len + 0.09), tint, mat), CFrame.lookAt((a+b)/2, b, Vector3.zAxis))
	end
	local function radial(i: number, r: number, z: number): Vector3
		local a = i * math.pi / 12
		return v(r * math.sin(a), -r * math.cos(a), z)
	end
	for side = -1, 1, 2 do
		local z = side * 4.8
		for k = 0, 23 do
			local tint = palette[math.floor(k/2)%4+1]
			line(radial(k,58,z), radial(k+1,58,z), 0.95, brass, metal)
			line(radial(k,56.8,z), radial(k+1,56.8,z), 0.42, pearl:Lerp(tint,0.5), glow)
			local spoke = if k%2==0 then 32 else 18
			local nextR = 50-spoke
			line(radial(k,spoke,z), radial(k+1,nextR,z), 0.56, pearl, glow)
			if k%2==0 then
				line(radial(k,2,z), radial(k,58,z), 0.56, ink, metal)
				line(radial(k,18,z), radial(k+2,58,z), 0.24, brass, metal)
				add(disc,newPart("Jewel",v(1.9,1.9,1.9),tint,glow,Enum.PartType.Ball),cf(radial(k,58,z)))
			end
		end
	end
	for i = 1, 12 do
		local pieces: { Piece } = {}
		local tint = palette[(i-1)%4+1]
		local function box(name: string, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material)
			add(pieces, newPart(name,size,color,material), cf(pos))
		end
		box("Axle",v(0.48,0.48,10.5),v(0,7,0),brass,metal)
		box("Pendant",v(0.75,1.1,0.75),v(0,6.55,0),ink,metal)
		box("Roof",v(8.6,0.74,7.3),v(0,5.98,0),tint,metal)
		box("Eave",v(8.65,0.2,7.35),v(0,5.58,0),pearl,glow)
		box("Keel",v(7.8,0.7,6.4),v(0,-0.32,0),ink,metal)
		box("Stripe",v(7.9,0.18,6.5),v(0,0,0),pearl,glow)
		box("Cushion",v(6.6,0.62,1.9),v(0,0.78,0.55),tint,Enum.Material.Fabric)
		box("Back",v(6.6,2.05,0.55),v(0,1.55,1.55),ink,Enum.Material.Fabric)
		for side = -1, 1, 2 do
			box("Panel",v(7.7,1.28,0.18),v(0,0.75,side*3.1),tint,metal)
			box("Handrail",v(7.8,0.16,0.3),v(0,1.48,side*3.1),brass,metal)
			box("Door",v(0.21,1.52,6.1),v(side*3.73,0.8,0),tint,metal)
			for s = -1, 1, 2 do
				box("Post",v(0.23,4.3,0.23),v(side*3.7,3.45,s*3.06),brass,metal)
			end
		end
		table.insert(view.vehicles,{pieces=pieces})
	end
end

local function buildView(def: RideDefs.RideDef): RideView
	local view: RideView = { def = def, folder = nil, vehicles = {} }
	if def.Kind == "Wheel" then
		buildWheel(view)
		return view
	end
	if def.Kind=="Drop" then
		table.insert(view.vehicles,skyCar())
		return view
	end
	if def.Kind == "Swing" then
		table.insert(view.vehicles, galleon(def))
		return view
	end
	if def.Kind == "Carousel" then
		local maxR = 0
		for _, r in def.Rings :: { { number } } do
			maxR = math.max(maxR, r[1])
		end
		local dia = (maxR + 5) * 2
		local disc: { Piece } = {}
		add(
			disc,
			newPart(
				"Disc",
				Vector3.new(0.8, dia, dia),
				Color3.fromRGB(150, 92, 52), -- v11: 크리스마스 — 진한 나무 바닥
				Enum.Material.WoodPlanks,
				Enum.PartType.Cylinder
			),
			CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0, math.rad(90))
		)
		add(
			disc,
			newPart(
				"DiscEdge",
				Vector3.new(1, dia + 0.6, dia + 0.6),
				Color3.fromRGB(214, 168, 62), -- 금색 테두리
				Enum.Material.SmoothPlastic,
				Enum.PartType.Cylinder
			),
			CFrame.new(0, 2.3, 0) * CFrame.Angles(0, 0, math.rad(90))
		)
		view.disc = disc
		for seat = 1, RideDefs.SeatCount(def) do
			table.insert(view.vehicles, carouselHorse(seat))
		end
	else
		for car = 1, def.Cars :: number do
			local cars = def.Cars :: number
			local v = if def.Vehicle == "Rocket"
				then rocketCar(car)
				elseif def.Vehicle == "Balloon" then balloonCar(car)
				elseif def.Vehicle == "Log" then logBoat(car)
				elseif def.Vehicle == "Boat" then palaceBoat(car)
				elseif def.Vehicle == "Monorail" then monorailCar(car, cars)
				else coasterCar(car, def.SeatsPerCar :: number)
			table.insert(view.vehicles, v)
		end
	end
	return view
end

------------------------------------------------------------------------
-- 매 프레임
------------------------------------------------------------------------

local function elapsed(view: RideView): number
	local folder = view.folder
	if not folder then
		local root = workspace:FindFirstChild("ParkRides")
		local f = root and root:FindFirstChild(view.def.Id)
		if f and f:IsA("Configuration") then
			view.folder = f
			folder = f
		else
			return 0
		end
	end
	local cfg = folder :: Configuration
	if cfg:GetAttribute("Phase") ~= "Running" then
		return 0
	end
	local start = cfg:GetAttribute("Start")
	if type(start) ~= "number" then
		return 0
	end
	return math.max(0, workspace:GetServerTimeNow() - start)
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

local function place(piece: Piece, base: CFrame)
	table.insert(parts, piece.part)
	table.insert(cframes, base * piece.offset)
end

local renderedTime: {[string]:number} = {}
local function update()
	table.clear(parts)
	table.clear(cframes)
	for _, view in views do
		local def = view.def
		local t = elapsed(view)
		if def.Kind=="Wheel" and renderedTime[def.Id]~=nil and t>0 then
			local camera = workspace.CurrentCamera
			if camera and Players.LocalPlayer:GetAttribute("Park_Ride")~=def.Id then
				local distance = (camera.CFrame.Position-(def.Center :: Vector3)).Magnitude
				local interval = if distance>530 then 0.25 elseif distance>210 then 0.08 elseif Ui.IsTouch() then 0.033 else 0
				if math.abs(t-renderedTime[def.Id])<interval then continue end
			end
		end
		if renderedTime[def.Id]==t then continue end
		renderedTime[def.Id]=t
		if def.Kind == "Wheel" then
			local axle = CFrame.new(def.Center :: Vector3)*CFrame.Angles(0,0,RideDefs.WheelAngle(t))
			for _, piece in view.disc :: { Piece } do place(piece,axle) end
			for i, car in view.vehicles do
				local cab = RideDefs.WheelCabin(t,i)
				for _, piece in car.pieces do place(piece,cab) end
			end
		elseif def.Kind=="Drop" then
			local cf=RideDefs.DropFrame(t)
			for _,piece in view.vehicles[1].pieces do place(piece,cf) end
		elseif def.Kind == "Swing" then
			local boat = RideDefs.SwingBoat(def, t)
			for _, piece in view.vehicles[1].pieces do
				place(piece, boat)
			end
		elseif def.Kind == "Carousel" then
			local center = def.Center :: Vector3
			local angle = RideDefs.CarouselAngle(def, t)
			local spin = CFrame.new(center) * CFrame.Angles(0, -angle, 0)
			for _, piece in view.disc :: { Piece } do
				place(piece, spin)
			end
			for seat, v in view.vehicles do
				local cf = RideDefs.SeatCFrame(def.Id, t, seat)
				for _, piece in v.pieces do
					if piece.part.Name == "Pole" then
						-- 기둥은 오르내리지 않음: 말 위치의 수평만 따라감
						place(piece, CFrame.new(cf.Position.X, center.Y + 8.3, cf.Position.Z) * cf.Rotation)
					else
						place(piece, cf)
					end
				end
			end
		else
			for car, v in view.vehicles do
				local cf = RideDefs.CarCFrame(def.Id, t, car)
				for _, piece in v.pieces do
					place(piece, cf)
				end
			end
		end
	end
	if #parts>0 then workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged) end
	-- 탄 사람 전원
	for _, player in Players:GetPlayers() do
		local id = player:GetAttribute("Park_Ride")
		local seat = player:GetAttribute("Park_Seat")
		local character = player.Character
		if type(id) == "string" and type(seat) == "number" and character then
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and root.Anchored then
				local view: RideView? = nil
				for _, v in views do
					if v.def.Id == id then
						view = v
					end
				end
				if view then
					root.CFrame = RideDefs.SeatCFrame(id, elapsed(view), seat)
				end
			end
		end
	end
end

------------------------------------------------------------------------
-- 내 탑승 안내
------------------------------------------------------------------------

local function buildHud()
	local gui = Ui.ScreenGui("ParkRideHud", 8, Ui.IsTouch())
	local bar = Ui.Frame(gui, UDim2.fromOffset(420, 54), UDim2.new(0.5, -210, 1, -130), Ui.Colors.White, 0.05)
	Ui.Corner(bar, 0.5, 0)
	Ui.Stroke(bar, Ui.Colors.Pink, 2)
	bar.Visible = false
	local label = Ui.Text(
		bar,
		"",
		UDim2.new(1, -150, 0, 26),
		UDim2.fromOffset(22, 14),
		{ Font = Ui.FontBold, Align = Enum.TextXAlignment.Left }
	)
	local leave = Ui.Button(
		bar,
		Text.Format("Ride_Leave"),
		UDim2.fromOffset(110, 38),
		UDim2.new(1, -120, 0, 8),
		Ui.Colors.Pink,
		Ui.Colors.Lavender,
		function()
			Store.Send("LeaveRide")
		end
	)
	-- v12: 롤러코스터 안전벨트 버튼 (탑승해서 출발 전까지). 안 누르고 출발하면 중간에 날아간다
	local belt = Ui.Button(
		gui,
		Text.Format("Ride_Belt"),
		UDim2.fromOffset(240, 52),
		UDim2.new(0.5, -120, 1, -256), -- 손들기·소리 지르기 줄(-188) 위
		Color3.fromRGB(255, 196, 80),
		Color3.fromRGB(240, 120, 60),
		function()
			Store.Send("Belt")
		end
	)
	if Ui.IsTouch() then
		local function resize()
			local w,bottom = Ui.RideLayout(gui.AbsoluteSize.X,gui.AbsoluteSize.Y)
			bar.Size = UDim2.fromOffset(w,50)
			bar.Position = UDim2.new(0.5,-w/2,1,-bottom-50)
			label.Size = UDim2.new(1,-111,0,34)
			label.Position = UDim2.fromOffset(12,8)
			leave.Size = UDim2.fromOffset(86,44)
			leave.Position = UDim2.new(1,-90,0,3)
			belt.Size = UDim2.fromOffset(210,44)
			belt.Position = UDim2.new(0.5,-105,1,-bottom-152)
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
		resize()
	end
	belt.Visible = false
	-- v13h: 탑승 중 다섯 번의 별 잡기. 한 구간에 한 번만 인정한다.
	local me = Players.LocalPlayer
	local stars, window, taken = 0, 0, 0
	local startAt, duration = -1, 1
	local catch: TextButton
	local function grab()
		if catch.Visible and window > taken then
			taken = window
			stars += 1
			catch.Visible = false
			Social.Chime(1 + stars * 0.15)
		end
	end
	catch = Ui.Button(gui, "★", UDim2.fromOffset(128, 46), UDim2.new(0.5, -64, 0.28, 0), Color3.fromRGB(255, 180, 56), Color3.fromRGB(208, 78, 92), grab)
	catch.Visible = false
	game:GetService("UserInputService").InputBegan:Connect(function(key: InputObject, processed: boolean)
		if not processed and key.KeyCode == Enum.KeyCode.F then grab() end
	end)
	local wasRiding = false
	-- v12: 줄에 서면 그 자리에 고정 — 조작을 막고 내 순서 칸으로 걸어가게 한다 (줄 나가기 버튼으로 빠짐)
	local controls: any = nil
	local locked = false
	local function getControls(): any
		if controls == nil then
			local ok, pm = pcall(function()
				local ps = me:WaitForChild("PlayerScripts", 5)
				local mod = ps and ps:WaitForChild("PlayerModule", 5)
				return if mod then (require :: any)(mod) else nil
			end)
			controls = if ok and pm then pm:GetControls() else false
		end
		return controls
	end
	local function setLocked(on: boolean)
		if on == locked then
			return
		end
		locked = on
		local c = getControls()
		if c then
			if on then
				c:Disable()
			else
				c:Enable()
			end
		end
	end
	local function queueSlot(def: RideDefs.RideDef, pos: number, fast: boolean): Vector3?
		local q = def.Queue
		if not q then
			return nil
		end
		local base = CFrame.lookAt(q.Center, q.Center + Vector3.new(q.Facing.X, 0, q.Facing.Z))
		local d = q.D + 4 -- QueueLanes와 같은 치수 (앞 = 입구, 뒤 = 탑승 쪽)
		local z = math.max(d / 2 - 1.6 - (pos - 1) * 2.4, -d / 2 + 1.2)
		local x = if fast then 5 / 2 + 1.8 else 0
		return (base * CFrame.new(x, 0, z)).Position + Vector3.new(0, 3, 0)
	end
	RunService.Heartbeat:Connect(function()
		local id = me:GetAttribute("Park_Ride")
		local character = me.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if type(id) ~= "string" then
			catch.Visible = false
			belt.Visible = false
			if wasRiding and humanoid then
				humanoid.Sit = false
				humanoid.JumpHeight = 7.2
				-- v10: 내리는 자리는 내가 직접 선다 (서버가 옮기면 내 마지막 좌석 위치와 싸워 튕김)
				local exitAt = me:GetAttribute("Park_ExitAt")
				local root = character and character:FindFirstChild("HumanoidRootPart")
				-- v12: 안전벨트 안 매서 튕겨 나감 → 좌석 자리에서 날아감
				local eject = me:GetAttribute("Park_Eject")
				local from = me:GetAttribute("Park_EjectFrom")
				if
					typeof(eject) == "Vector3"
					and typeof(from) == "Vector3"
					and root
					and root:IsA("BasePart")
					and character
				then
					root.Anchored = false
					character:PivotTo(CFrame.new(from) * (root.CFrame - root.CFrame.Position))
					root.AssemblyLinearVelocity = eject
					root.AssemblyAngularVelocity = Vector3.new(5, 2, 4)
					humanoid:ChangeState(Enum.HumanoidStateType.FallingDown)
				elseif typeof(exitAt) == "Vector3" and root and root:IsA("BasePart") and character then
					root.Anchored = false
					root.AssemblyLinearVelocity = Vector3.zero
					local look = root.CFrame.LookVector
					local flat = Vector3.new(look.X, 0, look.Z)
					local dir = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, 1)
					character:PivotTo(CFrame.lookAt(exitAt, exitAt + dir))
					humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				end
			end
			wasRiding = false
			-- 대기 중이면 순서·예상 시간 표시
			local qid = me:GetAttribute("Park_QueueRide")
			local qdef = if type(qid) == "string" then RideDefs.Get(qid) else nil
			if qdef then
				local pos = me:GetAttribute("Park_QueuePos")
				local etaSec = me:GetAttribute("Park_QueueEta")
				local fast = me:GetAttribute("Park_QueueFast") == true
				local slot = if type(pos) == "number" then queueSlot(qdef, pos, fast) else nil
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if slot and humanoid and root and root:IsA("BasePart") then
					setLocked(true)
					local flat = Vector3.new(slot.X - root.Position.X, 0, slot.Z - root.Position.Z)
					if flat.Magnitude > 0.8 then
						humanoid:MoveTo(Vector3.new(slot.X, root.Position.Y, slot.Z))
					end
				end
				bar.Visible = true
				leave.Visible = true
				Ui.SetButtonText(leave, Text.Format("Queue_Leave"))
				label.Text = Text.Format(if fast then "Queue_StatusFast" else "Queue_Status", {
					ride = if qdef.Id=="AuroraWheel" then Text.Format("Wheel_Name") elseif qdef.Id=="SkyDrop" then Text.Format("ExpressDrop") elseif Ui.IsKorean() then qdef.Ko else qdef.En,
					pos = if type(pos) == "number" then pos else "-",
					min = if type(etaSec) == "number" then math.max(1, math.ceil(etaSec / 60)) else "-",
				})
			else
				bar.Visible = false
				setLocked(false)
			end
			return
		end
		setLocked(false)
		Ui.SetButtonText(leave, Text.Format("Ride_Leave"))
		wasRiding = true
		if humanoid then
			if not humanoid.Sit then
				humanoid.Sit = true
			end
			humanoid.JumpHeight = 0
		end
		local def = RideDefs.Get(id)
		local root = workspace:FindFirstChild("ParkRides")
		local folder = root and root:FindFirstChild(id)
		if not def or not folder then
			catch.Visible = false
			return
		end
		local name = if def.Id=="AuroraWheel" then Text.Format("Wheel_Name") elseif def.Id=="SkyDrop" then Text.Format("ExpressDrop") elseif Ui.IsKorean() then def.Ko else def.En
		bar.Visible = true
		if folder:GetAttribute("Phase") == "Boarding" then
			catch.Visible = false
			local boardEnd = folder:GetAttribute("BoardEnd")
			local sec = if type(boardEnd) == "number"
				then math.max(0, math.ceil(boardEnd - workspace:GetServerTimeNow()))
				else 0
			label.Text = Text.Format("Ride_Departs", { ride = name, sec = sec })
			leave.Visible = true
			local buckled = me:GetAttribute("Park_Belt")
			belt.Visible = buckled ~= nil
			Ui.SetButtonText(belt, Text.Format(if buckled == true then "Ride_Belted" else "Ride_Belt"))
		else
			local showCatch = false
			local epoch = folder:GetAttribute("Start")
			if type(epoch) == "number" and folder:GetAttribute("Phase") == "Running" then
				if startAt ~= epoch then
					startAt, stars, taken = epoch, 0, 0
					duration = math.max(1, RideDefs.Duration(id))
					Social.Chime(0.95, true)
				end
				local t = workspace:GetServerTimeNow() - epoch
				window = math.floor(t * 5 / duration) + 1
				local delta = t - (window - 0.5) * duration / 5
				if window > taken and window <= 5 and math.abs(delta) <= math.min(1.3, duration / 14) then
					showCatch = true
					local h = gui.AbsoluteSize.Y
					local _, bottom = Ui.RideLayout(gui.AbsoluteSize.X, h)
					local y = if Ui.IsTouch() then math.max(4, math.min(h * 0.28, h - bottom - 155)) else h * 0.28
					catch.Position = UDim2.new(0.5 + 0.095 * ((window % 3) - 1), -64, 0, y)
					Ui.SetButtonText(catch, Text.Format("RideBeat", {n = stars}) .. Ui.KeyHint(" [F]"))
				end
			end
			catch.Visible = showCatch
			label.Text = Text.Format("Ride_Running", { ride = name }) .. "  " .. Text.Format("RideScore", {n = stars})
			leave.Visible = true -- v10: 운행 중에도 중간에 내리기
			belt.Visible = false
		end
	end)
end

-- 대기줄 입구 안내판: "OO · 대기 N명 · 약 M분"
local boards: { { label: TextLabel, def: RideDefs.RideDef } } = {}

local function watchBoard(d: Instance)
	if not d:IsA("BasePart") then
		return
	end
	local id = d:GetAttribute("Park_QueueBoard")
	local def = if type(id) == "string" then RideDefs.Get(id) else nil
	if not def then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.Parent = d
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.96, 0.9)
	label.Position = UDim2.fromScale(0.02, 0.05)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(255, 226, 150)
	label.TextWrapped = true
	label.TextScaled = true
	label.Parent = gui
	table.insert(boards, { label = label, def = def })
end

local function updateBoards()
	local root = workspace:FindFirstChild("ParkRides")
	for _, b in boards do
		local folder = root and root:FindFirstChild(b.def.Id)
		local count = folder and folder:GetAttribute("QueueCount") or 0
		local wait = folder and folder:GetAttribute("WaitSec") or 0
		b.label.Text = Text.Format("Queue_Board", {
			ride = if b.def.Id=="AuroraWheel" then Text.Format("Wheel_Name") elseif b.def.Id=="SkyDrop" then Text.Format("ExpressDrop") elseif Ui.IsKorean() then b.def.Ko else b.def.En,
			n = count,
			min = math.max(1, math.ceil((wait :: number) / 60)),
		})
	end
end

function RideClient.Start()
	localFolder = Instance.new("Folder")
	localFolder.Name = "ParkRideVehicles"
	localFolder.Parent = workspace
	for _, def in RideDefs.List do
		table.insert(views, buildView(def))
	end
	RunService.RenderStepped:Connect(update)
	buildHud()
	for _, d in workspace:GetDescendants() do
		watchBoard(d)
	end
	workspace.DescendantAdded:Connect(watchBoard)
	task.spawn(function()
		while true do
			updateBoards()
			task.wait(1)
		end
	end)
end

return RideClient
