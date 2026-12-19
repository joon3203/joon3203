--!strict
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
	if shape then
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

local function coasterCar(index: number, per: number): Vehicle
	local list: { Piece } = {}
	local color = CAR_COLORS[(index - 1) % #CAR_COLORS + 1]
	local len = if per == 4 then 5.6 else 3.4
	add(
		list,
		newPart("Chassis", Vector3.new(3.6, 0.6, len), Color3.fromRGB(40, 44, 70), Enum.Material.Metal),
		CFrame.new(0, -0.6, 0)
	)
	add(list, newPart("Body", Vector3.new(3.4, 1.1, len), color), CFrame.new(0, 0.1, 0))
	add(
		list,
		newPart("Stripe", Vector3.new(3.5, 0.25, len + 0.05), Color3.fromRGB(255, 255, 255)),
		CFrame.new(0, 0.5, 0)
	)
	local rows: { number } = if per == 4 then { -1.3, 1.3 } else { 0 }
	for _, z in rows do
		add(
			list,
			newPart("SeatBack", Vector3.new(3.2, 1.8, 0.4), Color3.fromRGB(30, 30, 40)),
			CFrame.new(0, 1.4, z + 0.9)
		)
		add(
			list,
			newPart("LapBar", Vector3.new(3, 0.25, 0.25), Color3.fromRGB(230, 230, 236), Enum.Material.Metal),
			CFrame.new(0, 1.5, z - 0.6)
		)
	end
	if index == 1 then
		add(list, newPart("Nose", Vector3.new(3.4, 1.2, 1.4), color), CFrame.new(0, 0.1, -len / 2 - 0.6))
		add(
			list,
			newPart("Headlight", Vector3.new(2.4, 0.3, 0.2), Color3.fromRGB(255, 250, 220), Enum.Material.Neon),
			CFrame.new(0, 0.3, -len / 2 - 1.3)
		)
	end
	return { pieces = list }
end

local function rocketCar(index: number): Vehicle
	local list: { Piece } = {}
	local color = if index % 2 == 1 then Color3.fromRGB(230, 236, 250) else Color3.fromRGB(120, 200, 255)
	add(list, newPart("Hull", Vector3.new(3.4, 1.3, 3.8), color, Enum.Material.Metal), CFrame.new(0, 0, 0))
	add(list, newPart("Nose", Vector3.new(3, 1.1, 1.4), Color3.fromRGB(255, 90, 110)), CFrame.new(0, 0, -2.4))
	add(list, newPart("SeatBack", Vector3.new(3, 1.6, 0.4), Color3.fromRGB(20, 22, 40)), CFrame.new(0, 1.2, 1.2))
	for _, sx in { -1.9, 1.9 } do
		add(list, newPart("Fin", Vector3.new(0.3, 1.4, 1.6), Color3.fromRGB(255, 90, 110)), CFrame.new(sx, 0.4, 1.4))
	end
	add(
		list,
		newPart("Thruster", Vector3.new(1.4, 0.8, 0.3), Color3.fromRGB(110, 200, 255), Enum.Material.Neon),
		CFrame.new(0, 0, 2.05)
	)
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
	-- 풍선 (공 + 줄무늬)
	add(
		list,
		newPart("Envelope", Vector3.new(11, 12.4, 11), scheme[1], Enum.Material.SmoothPlastic, Enum.PartType.Ball),
		CFrame.new(0, 14.6, 0)
	)
	for k = 1, 6 do
		local a = k / 6 * math.pi * 2
		add(
			list,
			newPart(
				"Stripe",
				Vector3.new(5, 12.3, 5),
				if k % 2 == 0 then scheme[2] else scheme[1],
				Enum.Material.SmoothPlastic,
				Enum.PartType.Ball
			),
			CFrame.new(math.cos(a) * 3.2, 14.6, math.sin(a) * 3.2)
		)
	end
	add(list, newPart("Neck", Vector3.new(4, 2.4, 4), scheme[1]), CFrame.new(0, 8.6, 0))
	local burner = newPart("Burner", Vector3.new(1.2, 0.8, 1.2), Color3.fromRGB(255, 170, 60), Enum.Material.Neon)
	add(list, burner, CFrame.new(0, 7.6, 0))
	return { pieces = list }
end

-- 회전목마 말: ReplicatedStorage.ParkClientAssets.CarouselHorse (메시 말, 정면 = -Z, 기준점 = 발굽 바닥)
-- 말마다 몸·갈기·안장 색을 바꿔 파스텔 회전목마처럼. 에셋이 없으면 블록 말로 대신한다.
local HORSE_SCALE = 0.8
local HORSE_DROP = -5.0 -- 앉은 사람 HRP 기준 발굽 높이
local HORSE_COATS = {
	{ Color3.fromRGB(252, 250, 246), Color3.fromRGB(236, 196, 110), Color3.fromRGB(214, 70, 104) }, -- 하양·금갈기·장미 안장
	{ Color3.fromRGB(255, 226, 236), Color3.fromRGB(250, 240, 250), Color3.fromRGB(150, 110, 210) }, -- 벚꽃 분홍
	{ Color3.fromRGB(232, 222, 255), Color3.fromRGB(255, 214, 236), Color3.fromRGB(90, 150, 220) }, -- 라벤더
	{ Color3.fromRGB(255, 244, 222), Color3.fromRGB(210, 160, 90), Color3.fromRGB(40, 120, 110) }, -- 크림
	{ Color3.fromRGB(224, 244, 255), Color3.fromRGB(236, 236, 248), Color3.fromRGB(230, 120, 160) }, -- 하늘
	{ Color3.fromRGB(70, 56, 64), Color3.fromRGB(240, 200, 120), Color3.fromRGB(200, 40, 70) }, -- 흑마
}
local horseTemplate: Model? = nil
local function getHorseTemplate(): Model?
	if horseTemplate then
		return horseTemplate
	end
	local folder = ReplicatedStorage:FindFirstChild("ParkClientAssets")
	local src = folder and folder:FindFirstChild("CarouselHorse")
	if src and src:IsA("Model") then
		local m = src:Clone()
		m:PivotTo(CFrame.new())
		m:ScaleTo(m:GetScale() * HORSE_SCALE)
		horseTemplate = m
	end
	return horseTemplate
end

local function carouselHorse(index: number): Vehicle
	local list: { Piece } = {}
	local coat = HORSE_COATS[(index - 1) % #HORSE_COATS + 1]
	local template = getHorseTemplate()
	if template then
		local base = CFrame.new(0, HORSE_DROP, -0.4)
		for _, d in template:GetDescendants() do
			if d:IsA("BasePart") then
				local p = d:Clone()
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = true
				if d.Name == "Body" then
					p.Color = coat[1]
				elseif d.Name == "Mane" or d.Name == "Tail" or d.Name == "Feet" then
					p.Color = coat[2]
				elseif d.Name == "Saddle" then
					p.Color = coat[3]
				end
				p.Material = Enum.Material.SmoothPlastic
				p.Reflectance = 0.04
				p.Parent = localFolder
				add(list, p, base * d.CFrame)
			end
		end
	else
		local body = coat[1]
		add(list, newPart("Body", Vector3.new(1.6, 1.6, 3.6), body), CFrame.new(0, -2.2, 0))
		add(list, newPart("Head", Vector3.new(1.1, 1.1, 2), body), CFrame.new(0, -0.3, -2.4))
		add(list, newPart("Saddle", Vector3.new(1.8, 0.4, 1.6), coat[3]), CFrame.new(0, -1.35, 0.2))
	end
	-- 금색 기둥 (오르내리지 않음, 매 프레임 따로 놓음)
	add(
		list,
		newPart("Pole", Vector3.new(0.32, 18, 0.32), Color3.fromRGB(255, 210, 90), Enum.Material.Metal),
		CFrame.new(0, 2.1, -0.2)
	)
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
	local list: { Piece } = {}
	local color = if index % 2 == 1 then Color3.fromRGB(180, 40, 70) else Color3.fromRGB(40, 110, 150)
	add(list, newPart("Hull", Vector3.new(3.8, 1.2, 6.2), color), CFrame.new(0, 0.1, 0))
	add(
		list,
		newPart("Trim", Vector3.new(3.9, 0.3, 6.3), Color3.fromRGB(240, 200, 90), Enum.Material.Metal),
		CFrame.new(0, 0.7, 0)
	)
	add(
		list,
		newPart("Prow", Vector3.new(0.8, 3, 0.8), Color3.fromRGB(240, 200, 90), Enum.Material.Metal),
		CFrame.new(0, 1.6, -3.4)
	)
	add(
		list,
		newPart("Lamp", Vector3.new(0.7, 0.9, 0.7), Color3.fromRGB(255, 170, 70), Enum.Material.Neon),
		CFrame.new(0, 3.3, -3.4)
	)
	return { pieces = list }
end

local function monorailCar(index: number, total: number): Vehicle
	local list: { Piece } = {}
	add(list, newPart("Body", Vector3.new(3.6, 2, 5.2), Color3.fromRGB(245, 245, 250)), CFrame.new(0, 0.3, 0))
	add(list, newPart("Band", Vector3.new(3.7, 0.5, 5.3), Color3.fromRGB(60, 150, 230)), CFrame.new(0, -0.3, 0))
	add(
		list,
		newPart("Skirt", Vector3.new(2.2, 1, 5), Color3.fromRGB(70, 74, 90), Enum.Material.Metal),
		CFrame.new(0, -1.1, 0)
	)
	add(list, newPart("Canopy", Vector3.new(3.4, 0.3, 4.6), Color3.fromRGB(60, 150, 230)), CFrame.new(0, 4.4, 0))
	for _, x in { -1.6, 1.6 } do
		for _, z in { -2.3, 2.3 } do
			add(
				list,
				newPart("Post", Vector3.new(0.2, 3, 0.2), Color3.fromRGB(230, 230, 236), Enum.Material.Metal),
				CFrame.new(x, 2.9, z)
			)
		end
	end
	if index == 1 or index == total then
		add(
			list,
			newPart("Nose", Vector3.new(3.4, 1.8, 1.2), Color3.fromRGB(60, 150, 230)),
			CFrame.new(0, 0.3, if index == 1 then -3.2 else 3.2)
		)
	end
	return { pieces = list }
end

local function galleon(arm: number): Vehicle
	local list: { Piece } = {}
	local wood = Color3.fromRGB(130, 82, 48)
	local dark = Color3.fromRGB(80, 50, 30)
	-- 오프셋 기준 = 배 바닥 가운데 (SwingBoat). 길이 = 로컬 X
	add(list, newPart("Hull", Vector3.new(16, 2.4, 6), wood, Enum.Material.WoodPlanks), CFrame.new(0, 1.2, 0))
	for _, sx in { -1, 1 } do
		add(
			list,
			newPart("Stern", Vector3.new(3, 3.6, 6), dark, Enum.Material.Wood),
			CFrame.new(sx * 8.6, 2.6, 0) * CFrame.Angles(0, 0, math.rad(sx * -20))
		)
		add(list, newPart("Bench", Vector3.new(0.8, 1, 5.4), dark, Enum.Material.Wood), CFrame.new(sx * 3, 2.6, 0))
		add(list, newPart("Bench", Vector3.new(0.8, 1.6, 5.4), dark, Enum.Material.Wood), CFrame.new(sx * 6, 3.2, 0))
	end
	add(
		list,
		newPart("Rail", Vector3.new(16, 0.4, 0.4), Color3.fromRGB(240, 200, 90), Enum.Material.Metal),
		CFrame.new(0, 3.6, -3)
	)
	add(
		list,
		newPart("Rail", Vector3.new(16, 0.4, 0.4), Color3.fromRGB(240, 200, 90), Enum.Material.Metal),
		CFrame.new(0, 3.6, 3)
	)
	add(list, newPart("Mast", Vector3.new(0.6, 9, 0.6), dark, Enum.Material.Wood), CFrame.new(0, 7, 0))
	add(
		list,
		newPart("Sail", Vector3.new(6, 5, 0.2), Color3.fromRGB(250, 244, 230), Enum.Material.Fabric),
		CFrame.new(0, 8, 0)
	)
	add(
		list,
		newPart("Flag", Vector3.new(2, 1.2, 0.1), Color3.fromRGB(30, 30, 34), Enum.Material.Fabric),
		CFrame.new(1, 11.2, 0)
	)
	add(
		list,
		newPart("ArmF", Vector3.new(0.8, arm, 0.8), Color3.fromRGB(60, 40, 30), Enum.Material.Wood),
		CFrame.new(0, arm / 2 + 0.5, -3.2)
	)
	add(
		list,
		newPart("ArmB", Vector3.new(0.8, arm, 0.8), Color3.fromRGB(60, 40, 30), Enum.Material.Wood),
		CFrame.new(0, arm / 2 + 0.5, 3.2)
	)
	return { pieces = list }
end

local function cometPod(i: number): Vehicle
 local list: { Piece } = {}
 local colors={Color3.fromRGB(238,89,127),Color3.fromRGB(29,177,181),Color3.fromRGB(135,104,214),Color3.fromRGB(237,154,65)}
 local tint=colors[(i-1)%4+1]
 local dark=Color3.fromRGB(33,30,71)
 local glow=Color3.fromRGB(255,224,149)
 local v=Vector3.new
 local cf=CFrame.new
 local function disc(y:number,h:number,d:number,col:Color3,mat:Enum.Material)
  add(list,newPart("Saucer",v(h,d,d),col,mat,Enum.PartType.Cylinder),cf(0,y,0)*CFrame.Angles(0,0,math.pi/2))
 end
 disc(0,0.8,5.8,tint,Enum.Material.Metal)
 disc(0.32,0.14,5.95,glow,Enum.Material.Neon)
 disc(0.46,0.18,5.4,dark,Enum.Material.SmoothPlastic)
 add(list,newPart("Cushion",v(4.5,0.55,1.9),tint),cf(0,0.82,0))
 add(list,newPart("SeatBack",v(4.6,2,0.55),tint),cf(0,1.72,1))
 add(list,newPart("Trim",v(4.6,0.14,0.56),glow,Enum.Material.Neon),cf(0,2.75,1))
 for side=-1,1,2 do
  add(list,newPart("Side",v(0.28,1.15,2.6),tint),cf(side*2.3,1.12,-0.15))
 end
 add(list,newPart("Bar",v(4.85,0.23,0.23),glow,Enum.Material.Metal),cf(0,1.74,-1.35))
 return {pieces=list}
end

local function buildView(def: RideDefs.RideDef): RideView
 if def.Kind=="Comet" then
  local pods: { Vehicle } = {}
  for i=1,(def.Cars or 8) do table.insert(pods, cometPod(i)) end
  return {def=def, folder=nil, vehicles=pods}
 end
	local view: RideView = { def = def, folder = nil, vehicles = {} }
	if def.Kind == "Swing" then
		table.insert(view.vehicles, galleon(def.Arm or 11.5))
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
				Color3.fromRGB(250, 230, 236),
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
				Color3.fromRGB(255, 120, 160),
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

local function update()
	table.clear(parts)
	table.clear(cframes)
	for _, view in views do
		local def = view.def
		local t = elapsed(view)
  -- Comet pods follow the same transforms as the seated characters.
  if def.Kind=="Comet" then
   for car,v in view.vehicles do
    local cf=RideDefs.CometCar(t,car)
    for _,piece in v.pieces do place(piece,cf) end
   end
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
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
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
	local gui = Ui.ScreenGui("ParkRideHud", 8)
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
	local me = Players.LocalPlayer
	local wasRiding = false
	RunService.Heartbeat:Connect(function()
		local id = me:GetAttribute("Park_Ride")
		local character = me.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if type(id) ~= "string" then
			if wasRiding and humanoid then
				humanoid.Sit = false
				humanoid.JumpHeight = 7.2
			end
			wasRiding = false
			-- 대기 중이면 순서·예상 시간 표시
			local qid = me:GetAttribute("Park_QueueRide")
			local qdef = if type(qid) == "string" then RideDefs.Get(qid) else nil
			if qdef then
				local pos = me:GetAttribute("Park_QueuePos")
				local etaSec = me:GetAttribute("Park_QueueEta")
				local fast = me:GetAttribute("Park_QueueFast") == true
				bar.Visible = true
				leave.Visible = true
				Ui.SetButtonText(leave, Text.Format("Queue_Leave"))
				label.Text = Text.Format(if fast then "Queue_StatusFast" else "Queue_Status", {
					ride = if Ui.IsKorean() then qdef.Ko else qdef.En,
					pos = if type(pos) == "number" then pos else "-",
					min = if type(etaSec) == "number" then math.max(1, math.ceil(etaSec / 60)) else "-",
				})
			else
				bar.Visible = false
			end
			return
		end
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
			return
		end
		local name = if Ui.IsKorean() then def.Ko else def.En
		bar.Visible = true
		if folder:GetAttribute("Phase") == "Boarding" then
			local boardEnd = folder:GetAttribute("BoardEnd")
			local sec = if type(boardEnd) == "number"
				then math.max(0, math.ceil(boardEnd - workspace:GetServerTimeNow()))
				else 0
			label.Text = Text.Format("Ride_Departs", { ride = name, sec = sec })
			leave.Visible = true
		else
			label.Text = Text.Format("Ride_Running", { ride = name })
			leave.Visible = false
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
			ride = if Ui.IsKorean() then b.def.Ko else b.def.En,
			n = count,
			min = math.max(1, math.ceil((wait :: number) / 60)),
		})
	end
end

-- 놀이기구 투명벽: 내 화면에서는 카메라·클릭 레이에 안 걸리게 (부딪힘은 그대로)
local function softenBlock(d: Instance)
	if d:IsA("BasePart") and d:GetAttribute("Park_RideBlock") then
		d.CanQuery = false
	end
end

function RideClient.Start()
	for _, d in workspace:GetDescendants() do
		softenBlock(d)
	end
	workspace.DescendantAdded:Connect(softenBlock)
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
