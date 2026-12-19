--!strict
--[[
	Kit — 로범월드 맵을 코드로 짓는 부품 상자 (Part만 사용, 외부 에셋 없음).

	좌표 규칙 (게임 B Kit과 같음)
	- 건물/가게 함수는 base(CFrame)를 받는다. base 위치 = 바닥 가운데(Y = 바닥 윗면),
	  base의 LookVector(로컬 -Z) = 정면(손님이 보는 쪽). Kit.Face(위치, 정면 방향)로 만든다.
	- 작은 장식은 Kit.Deco (충돌·그림자 없음) → 성능 + 걸려 넘어지지 않게.

	밤 조명: Kit.Light / Kit.Spot으로 만든 빛은 "Park_Night" 태그가 붙고, Environment가 밤에만 켠다.
	디자인 원칙: 실존 테마파크의 건물·로고·캐릭터를 복제하지 않는다. "유럽풍 동화 거리" 일반 요소만.
]]

local CollectionService = game:GetService("CollectionService")

local Kit = {}

Kit.NightTag = "Park_Night"
-- true인 동안 만든 빛은 밤 태그 없이 항상 켜짐 (돔 실내)
Kit.IndoorMode = false
-- v12: 나중에 통째로 올려 둘 바깥 구역을 지을 때, Terrain 물(분수)은 옮길 수 없으니 미리 이만큼 올려서 채운다
Kit.TerrainLift = 0
-- 벤치 에셋을 base 방향에 맞추는 회전: 에셋은 긴 쪽 = X, 등받이 = +Z (레이캐스트로 확인) → base와 같은 방향이라 0
local BENCH_YAW = 0

Kit.C = {
	White = Color3.fromRGB(246, 244, 240),
	Cream = Color3.fromRGB(240, 228, 204),
	Stone = Color3.fromRGB(196, 186, 170),
	StoneDark = Color3.fromRGB(140, 132, 122),
	Paving = Color3.fromRGB(206, 196, 182),
	PavingDark = Color3.fromRGB(168, 156, 142),
	Metal = Color3.fromRGB(232, 234, 238),
	MetalDark = Color3.fromRGB(70, 74, 84),
	Gold = Color3.fromRGB(226, 186, 96),
	Wood = Color3.fromRGB(122, 86, 58),
	DarkWood = Color3.fromRGB(70, 48, 34),
	Glass = Color3.fromRGB(190, 222, 240),
	Grass = Color3.fromRGB(104, 160, 84),
	Leaf = Color3.fromRGB(84, 146, 74),
	LeafDark = Color3.fromRGB(60, 112, 60),
	Blossom = Color3.fromRGB(250, 196, 214),
	Water = Color3.fromRGB(90, 160, 200),
	Ice = Color3.fromRGB(226, 242, 252),
	Lamp = Color3.fromRGB(255, 226, 170),
	Roof = Color3.fromRGB(58, 88, 150),
	RoofDeep = Color3.fromRGB(40, 60, 116),
	-- 가게 파스텔
	Pastel = {
		Color3.fromRGB(250, 206, 214), -- 핑크
		Color3.fromRGB(198, 226, 246), -- 하늘
		Color3.fromRGB(206, 236, 210), -- 민트
		Color3.fromRGB(252, 232, 180), -- 레몬
		Color3.fromRGB(226, 208, 246), -- 라벤더
		Color3.fromRGB(252, 214, 186), -- 살구
		Color3.fromRGB(240, 240, 232), -- 아이보리
	},
	Awning = {
		Color3.fromRGB(226, 70, 90),
		Color3.fromRGB(60, 120, 200),
		Color3.fromRGB(70, 168, 120),
		Color3.fromRGB(240, 160, 60),
		Color3.fromRGB(150, 90, 200),
		Color3.fromRGB(230, 110, 160),
	},
	Bright = {
		Color3.fromRGB(255, 92, 120),
		Color3.fromRGB(255, 184, 64),
		Color3.fromRGB(92, 200, 255),
		Color3.fromRGB(130, 220, 120),
		Color3.fromRGB(196, 120, 255),
		Color3.fromRGB(255, 240, 110),
	},
}

local rng = Random.new(20261201)

function Kit.Seed(seed: number)
	rng = Random.new(seed)
end

function Kit.R(min: number, max: number): number
	return rng:NextNumber(min, max)
end

function Kit.I(min: number, max: number): number
	return rng:NextInteger(min, max)
end

function Kit.Pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

export type PartOpts = {
	Shape: Enum.PartType?,
	Transparency: number?,
	Collide: boolean?,
	Shadow: boolean?,
	Class: string?, -- "Part" | "WedgePart" | "CornerWedgePart"
	Reflect: number?,
}

-- v11: 크기가 고르지 않은 공(타원)은 Ball 모양이면 로블록스가 강제로 정구(가장 작은 변)로 바꿔 버린다
--      → 블록 + 구 SpecialMesh로 진짜 타원체를 그린다 (돔·모래언덕·풍선 등이 찌그러진 공으로 보이던 문제)
local function ellipsoid(p: Part, size: Vector3): boolean
	if math.abs(size.X - size.Y) < 0.02 and math.abs(size.Y - size.Z) < 0.02 then
		return false
	end
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return true
end
Kit.Ellipsoid = ellipsoid

function Kit.Part(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	opts: PartOpts?
): BasePart
	local o: PartOpts = opts or {}
	local p: BasePart
	if o.Class == "WedgePart" then
		p = Instance.new("WedgePart")
	elseif o.Class == "CornerWedgePart" then
		p = Instance.new("CornerWedgePart")
	else
		local part = Instance.new("Part")
		if o.Shape and not (o.Shape == Enum.PartType.Ball and ellipsoid(part, size)) then
			part.Shape = o.Shape
		end
		p = part
	end
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.Transparency then
		p.Transparency = o.Transparency
	end
	if o.Reflect then
		p.Reflectance = o.Reflect
	end
	if o.Collide == false then
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	if o.Shadow == false then
		p.CastShadow = false
	end
	p.Parent = parent
	return p
end

-- 장식용 (충돌·그림자 없음)
function Kit.Deco(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	return Kit.Part(parent, name, size, cframe, color, material, { Collide = false, Shadow = false })
end

-- 모양 바꾸기 (Deco가 BasePart를 돌려주므로 Part로 바꿔서)

function Kit.Shape(part: BasePart, shape: Enum.PartType): Part
	local p = part :: Part
	if shape == Enum.PartType.Ball and ellipsoid(p, p.Size) then
		return p
	end
	p.Shape = shape
	return p
end

-- v13h: 엘리베이터 승강장 안전벽만 충돌하고 나머지는 상호작용 위치다.
function Kit.Invisible(parent: Instance, name: string, size: Vector3, cframe: CFrame): BasePart
	local p = Kit.Part(parent, name, size, cframe, Color3.new(1, 1, 1), nil, { Transparency = 1, Shadow = false, Collide = name == "LandingBlock" })
	p.CanQuery = false
	return p
end

function Kit.Model(parent: Instance, name: string, atomic: boolean?): Model
	local m = Instance.new("Model")
	m.Name = name
	if atomic then
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end
	m.Parent = parent
	return m
end

function Kit.Folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- 위치 + 정면 방향 → base CFrame
function Kit.Face(position: Vector3, front: Vector3): CFrame
	local flat = Vector3.new(front.X, 0, front.Z)
	if flat.Magnitude < 0.001 then
		flat = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(position, position + flat.Unit)
end

-- 사각 블록 (x1~x2, y1~y2, z1~z2)
function Kit.Box(
	parent: Instance,
	name: string,
	x1: number,
	x2: number,
	y1: number,
	y2: number,
	z1: number,
	z2: number,
	color: Color3,
	material: Enum.Material?,
	opts: PartOpts?
): BasePart
	return Kit.Part(
		parent,
		name,
		Vector3.new(math.abs(x2 - x1), math.abs(y2 - y1), math.abs(z2 - z1)),
		CFrame.new((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2),
		color,
		material,
		opts
	)
end

-- 밤에만 켜지는 점광원
function Kit.Light(part: BasePart, range: number, brightness: number, color: Color3?)
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = color or Kit.C.Lamp
	light.Shadows = false
	light.Enabled = Kit.IndoorMode
	light.Parent = part
	if not Kit.IndoorMode then
		CollectionService:AddTag(part, Kit.NightTag)
	end
end

-- 밤에만 켜지는 스포트라이트 (face 방향으로)
function Kit.Spot(part: BasePart, face: Enum.NormalId, range: number, brightness: number, angle: number, color: Color3?)
	local light = Instance.new("SpotLight")
	light.Face = face
	light.Range = range
	light.Brightness = brightness
	light.Angle = angle
	light.Color = color or Kit.C.Lamp
	light.Shadows = false
	light.Enabled = Kit.IndoorMode
	light.Parent = part
	if not Kit.IndoorMode then
		CollectionService:AddTag(part, Kit.NightTag)
	end
end

-- 세로 원기둥
function Kit.Pillar(
	parent: Instance,
	name: string,
	radius: number,
	height: number,
	bottom: Vector3,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): BasePart
	return Kit.Part(
		parent,
		name,
		Vector3.new(height, radius * 2, radius * 2),
		CFrame.new(bottom + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		{ Shape = Enum.PartType.Cylinder, Collide = collide, Shadow = collide ~= false }
	)
end

-- 두 점을 잇는 원기둥 (봉, 케이블)
function Kit.Rod(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	radius: number,
	color: Color3,
	material: Enum.Material?
): BasePart
	local len = (b - a).Magnitude
	-- v13i: 수직 케이블은 진행 방향과 평행하지 않은 기준축을 사용한다.
	local up = if math.abs(b.Y-a.Y)>len*0.98 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt((a+b)/2,b,up)*CFrame.Angles(0,math.rad(90),0)
	return Kit.Part(
		parent,
		name,
		Vector3.new(len, radius * 2, radius * 2),
		cf,
		color,
		material or Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder, Collide = false, Shadow = false }
	)
end

-- 두 점을 잇는 각진 보 (두께 w × h)
function Kit.Beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): BasePart
	local len = (b - a).Magnitude
	local up = Vector3.yAxis
	local dir = (b - a).Unit
	if math.abs(dir:Dot(up)) > 0.98 then
		up = Vector3.xAxis
	end
	local cf = CFrame.lookAt((a + b) / 2, b, up)
	return Kit.Part(
		parent,
		name,
		Vector3.new(w, h, len),
		cf,
		color,
		material or Enum.Material.Metal,
		{ Collide = collide == true, Shadow = collide == true }
	)
end

------------------------------------------------------------------------
-- 삼각형 / 원뿔 (원뿔 지붕, 성 첨탑)
------------------------------------------------------------------------

-- 세 점으로 삼각형 (WedgePart 2개). thickness = 두께
function Kit.Triangle(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	color: Color3,
	material: Enum.Material?,
	thickness: number?,
	collide: boolean?
)
	local t = thickness or 0.4
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab)
	if right.Magnitude < 1e-6 then
		return
	end
	right = right.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local opts: PartOpts = { Class = "WedgePart", Collide = collide == true, Shadow = true }
	local w1 = math.abs(ab:Dot(back))
	local w2 = math.abs(ac:Dot(back))
	if w1 > 0.05 and height > 0.05 then
		Kit.Part(
			parent,
			"Tri",
			Vector3.new(t, height, w1),
			CFrame.fromMatrix((a + b) / 2, right, up, back),
			color,
			material,
			opts
		)
	end
	if w2 > 0.05 and height > 0.05 then
		Kit.Part(
			parent,
			"Tri",
			Vector3.new(t, height, w2),
			CFrame.fromMatrix((a + c) / 2, -right, up, -back),
			color,
			material,
			opts
		)
	end
end

-- 원뿔 지붕: base 중심(바닥 원 가운데), 반지름, 높이, 면 수
-- v13i: 집의 로컬 X축을 따라 경사판을 돌린다. 가로보의 두께와 지붕 깊이가 뒤바뀌던 문제를 없앤다.
-- v13i: 한 바퀴를 동일한 꼭짓점으로 공유한다. 모서리마다 사각판 두 장을 포개지 않는다.
function Kit.Promenade(parent: Instance, ring: {Vector3}, y: number, width: number, color: Color3, edging: Color3)
	local function edge(i: number, offset: number): Vector3
		local p = ring[i]
		local a = (p - ring[(i-2) % #ring + 1]).Unit
		local b = (ring[i % #ring + 1] - p).Unit
		local normal = (a+b):Cross(Vector3.yAxis).Unit
		return p + normal * (offset / normal:Dot(a:Cross(Vector3.yAxis))) + Vector3.new(0,y+0.04,0)
	end
	local half = width / 2
	local cuts = {-half-0.55, -half, half, half+0.55}
	for i = 1, #ring do
		local j = i % #ring + 1
		for k = 1, 3 do
			local a,b = edge(i,cuts[k]),edge(j,cuts[k])
			local c,d = edge(j,cuts[k+1]),edge(i,cuts[k+1])
			local tone = if k == 2 then color else edging
			local mat = if k == 2 then Enum.Material.Limestone else Enum.Material.Marble
			Kit.Triangle(parent,a,b,c,tone,mat,0.08)
			Kit.Triangle(parent,a,c,d,tone,mat,0.08)
		end
	end
end

function Kit.Gable(parent: Instance, base: CFrame, width: number, depth: number, h: number, rise: number, wall: Color3, tint: Color3, overhang: number)
	local v, cf = Vector3.new, CFrame.new
	local half = width / 2
	local angle = math.atan2(rise, half)
	local slope = math.sqrt(half * half + rise * rise)
	local front, back = -0.82, depth + 0.12
	local color = tint:Lerp(Color3.fromRGB(36, 60, 79), 0.47)
	for _, z in {-0.14, depth - 0.14} do
		Kit.Triangle(parent, (base * cf(-half,h,z)).Position, (base * cf(half,h,z)).Position, (base * cf(0,h+rise,z)).Position, wall, Enum.Material.Plaster, 0.3)
	end
	for side = -1, 1, 2 do
		local roll = CFrame.Angles(0, 0, -side * angle)
		local panel = base * cf(0, h + rise, (front+back)/2) * roll * cf(side*(slope+overhang)/2,0,0)
		Kit.Part(parent, "Slate", v(slope+overhang,0.42,back-front), panel, color, Enum.Material.Slate)
		Kit.Deco(parent, "Fascia", v(slope+overhang,0.52,0.26), panel * cf(0,0,-(back-front)/2), Kit.C.Cream, Enum.Material.Wood)
		Kit.Deco(parent, "CopperGutter", v(0.19,0.27,back-front), panel * cf(side*(slope+overhang)/2,0.12,0), Kit.C.Gold, Enum.Material.Metal)
		for k = 1, 2 do
			Kit.Deco(parent, "SlateSeam", v(slope+overhang,0.08,0.11), panel * cf(0,0.23,(k/3-0.5)*(back-front)), color:Lerp(Kit.C.Gold,0.32), Enum.Material.Metal)
		end
	end
	Kit.Deco(parent, "RidgeCap", v(0.55,0.5,back-front+0.32), base * cf(0,h+rise+0.09,(front+back)/2), Kit.C.Gold, Enum.Material.Metal)
end

function Kit.Cone(
	parent: Instance,
	center: Vector3,
	radius: number,
	height: number,
	sides: number,
	color: Color3,
	material: Enum.Material?
)
	local apex = center + Vector3.new(0, height, 0)
	for i = 0, sides - 1 do
		local a1 = (i / sides) * math.pi * 2
		local a2 = ((i + 1) / sides) * math.pi * 2
		local p1 = center + Vector3.new(math.cos(a1) * radius, 0, math.sin(a1) * radius)
		local p2 = center + Vector3.new(math.cos(a2) * radius, 0, math.sin(a2) * radius)
		Kit.Triangle(parent, p1, p2, apex, color, material, 0.3)
	end
	-- 밑면 (틈 가리기)
	Kit.Deco(
		parent,
		"ConeBase",
		Vector3.new(0.4, radius * 2, radius * 2),
		CFrame.new(center + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material
	)
end

-- 피라미드 지붕 (사각): 중심, 가로 w, 세로 d, 높이
function Kit.Pyramid(
	parent: Instance,
	center: Vector3,
	w: number,
	d: number,
	height: number,
	color: Color3,
	material: Enum.Material?
)
	local apex = center + Vector3.new(0, height, 0)
	local hw, hd = w / 2, d / 2
	local c1 = center + Vector3.new(-hw, 0, -hd)
	local c2 = center + Vector3.new(hw, 0, -hd)
	local c3 = center + Vector3.new(hw, 0, hd)
	local c4 = center + Vector3.new(-hw, 0, hd)
	Kit.Triangle(parent, c1, c2, apex, color, material, 0.4)
	Kit.Triangle(parent, c2, c3, apex, color, material, 0.4)
	Kit.Triangle(parent, c3, c4, apex, color, material, 0.4)
	Kit.Triangle(parent, c4, c1, apex, color, material, 0.4)
end

------------------------------------------------------------------------
-- 글자 간판
------------------------------------------------------------------------

export type SignOpts = {
	TextColor: Color3?,
	Font: Enum.Font?,
	Stroke: Color3?,
	Face: Enum.NormalId?,
	Light: boolean?, -- 밤에 간판이 빛남 (LightInfluence 0)
	Pixels: number?, -- 스터드당 픽셀 (기본 40)
}

function Kit.Text(part: BasePart, text: string, opts: SignOpts?)
	local o: SignOpts = opts or {}
	local gui = Instance.new("SurfaceGui")
	gui.Face = o.Face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	-- TextScaled 글자는 최대 100px까지만 커진다 → 큰 간판은 스터드당 픽셀을 낮춰야 판을 꽉 채움 (v8)
	local face = gui.Face
	local faceH = if face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then part.Size.Z else part.Size.Y
	gui.PixelsPerStud = math.max(8, math.min(o.Pixels or 40, 96 / math.max(faceH * 0.84, 0.1)))
	gui.LightInfluence = if o.Light then 0 else 1
	gui.Brightness = if o.Light then 1.6 else 1
	gui.MaxDistance = 260
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.92, 0.84)
	label.Position = UDim2.fromScale(0.04, 0.08)
	-- 한글이 들어간 간판은 Gotham 계열로 (FredokaOne은 한글이 대체 글꼴로 작게 찍혀 영어만 커 보였음, v8)
	local hasHangul = false
	for _, cp in utf8.codes(text) do
		if cp >= 0xAC00 and cp <= 0xD7A3 then
			hasHangul = true
			break
		end
	end
	label.Font = o.Font or (if hasHangul then Enum.Font.GothamBold else Enum.Font.FredokaOne)
	label.Text = text
	label.TextColor3 = o.TextColor or Color3.fromRGB(255, 255, 255)
	label.TextWrapped = true
	label.TextScaled = true
	label.Parent = gui
	if o.Stroke then
		local stroke = Instance.new("UIStroke")
		stroke.Color = o.Stroke
		stroke.Thickness = 3
		stroke.Parent = label
	end
end

-- 간판판 + 글자 (base 정면을 향함)
function Kit.SignBoard(
	parent: Instance,
	cframe: CFrame,
	w: number,
	h: number,
	board: Color3,
	text: string,
	opts: SignOpts?
): BasePart
	local frame = Kit.Deco(
		parent,
		"SignFrame",
		Vector3.new(w + 0.6, h + 0.6, 0.5),
		cframe * CFrame.new(0, 0, 0.15),
		Kit.C.Gold,
		Enum.Material.Metal
	)
	frame.CastShadow = false
	local p = Kit.Deco(parent, "Sign", Vector3.new(w, h, 0.4), cframe * CFrame.new(0, 0, -0.1), board)
	Kit.Text(p, text, opts)
	return p
end

------------------------------------------------------------------------
-- 거리 소품
------------------------------------------------------------------------

-- 유럽풍 가로등 (ground = 바닥 점)
function Kit.LampPost(parent: Instance, ground: Vector3, height: number?, double: boolean?)
	local h = height or 12
	-- 사실적인 빅토리아풍 가로등 에셋 (원래 들어 있던 빛은 지우고 밤/실내 규칙에 맞는 빛을 새로 단다)
	local asset = Kit.PlaceAsset(parent, "LampPost", ground, h + 1.5, 0)
	if asset then
		asset.Name = "LampPost"
		for _, d in asset:GetDescendants() do
			if d:IsA("Light") then
				d:Destroy()
			end
		end
		local cf, size = asset:GetBoundingBox()
		local source = Kit.Invisible(
			asset,
			"LightSource",
			Vector3.one,
			CFrame.new(cf.Position.X, cf.Position.Y + size.Y / 2 - 1.8, cf.Position.Z)
		)
		source.CanCollide = false
		Kit.Light(source, 24, 1.5)
		return
	end
	local m = Kit.Model(parent, "LampPost", true)
	Kit.Part(
		m,
		"Base",
		Vector3.new(1.6, 1, 1.6),
		CFrame.new(ground + Vector3.new(0, 0.5, 0)),
		Kit.C.MetalDark,
		Enum.Material.Metal
	)
	Kit.Pillar(m, "Pole", 0.3, h, ground, Kit.C.MetalDark, Enum.Material.Metal)
	local function head(offset: Vector3)
		local top = ground + Vector3.new(0, h, 0) + offset
		Kit.Deco(
			m,
			"Cap",
			Vector3.new(1.6, 0.4, 1.6),
			CFrame.new(top + Vector3.new(0, 1.4, 0)),
			Kit.C.MetalDark,
			Enum.Material.Metal
		)
		local bulb = Kit.Deco(
			m,
			"Globe",
			Vector3.new(1.3, 1.3, 1.3),
			CFrame.new(top + Vector3.new(0, 0.5, 0)),
			Kit.C.Lamp,
			Enum.Material.Neon
		)
		local ball = bulb :: Part
		ball.Shape = Enum.PartType.Ball
		Kit.Light(bulb, 22, 1.4)
	end
	if double then
		Kit.Deco(
			m,
			"Arm",
			Vector3.new(4.4, 0.3, 0.3),
			CFrame.new(ground + Vector3.new(0, h - 0.2, 0)),
			Kit.C.MetalDark,
			Enum.Material.Metal
		)
		head(Vector3.new(-2, -0.6, 0))
		head(Vector3.new(2, -0.6, 0))
	else
		head(Vector3.zero)
	end
end

-- 둥근 나무 (공원 가로수). kind: "Round" | "Blossom" | "Cone"
-- ServerStorage.ParkAssets (assets/ParkAssets.rbxm: Creator Store 무료 모델, 스크립트 제거·밑동 기준점)
-- 있으면 복제해서 쓰고, 없으면 Part로 만든 대체품
local assetFolder: Instance? = game:GetService("ServerStorage"):FindFirstChild("ParkAssets")

function Kit.Asset(name: string): Model?
	local src = assetFolder and assetFolder:FindFirstChild(name)
	if src and src:IsA("Model") then
		return src:Clone()
	end
	return nil
end

-- 에셋 모델을 바닥 점에 높이 height로 세움 (무작위 방향)
function Kit.PlaceAsset(parent: Instance, name: string, ground: Vector3, height: number, yaw: number?): Model?
	local m = Kit.Asset(name)
	if not m then
		return nil
	end
	local base = m:GetAttribute("Park_Height")
	if type(base) == "number" and base > 0 then
		m:ScaleTo(m:GetScale() * height / base)
	end
	m:PivotTo(CFrame.new(ground) * CFrame.Angles(0, yaw or Kit.R(0, math.pi * 2), 0))
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m.Parent = parent
	return m
end

local function partTree(parent: Instance, ground: Vector3, scale: number?, kind: string?)
	local s = scale or 1
	local m = Kit.Model(parent, "Tree", true)
	local trunkH = 7 * s
	Kit.Pillar(m, "Trunk", 0.6 * s, trunkH, ground, Kit.C.Wood, Enum.Material.Wood)
	local k = kind or "Round"
	if k == "Cone" then
		for i = 0, 3 do
			local r = (5 - i) * 1.1 * s
			local y = trunkH * 0.6 + i * 3.2 * s
			local leaf = Kit.Part(
				m,
				"Leaf",
				Vector3.new(r * 2, 4 * s, r * 2),
				CFrame.new(ground + Vector3.new(0, y, 0)),
				Kit.C.LeafDark,
				Enum.Material.Grass,
				{ Collide = false }
			) :: Part
			leaf.Shape = Enum.PartType.Ball
		end
		return
	end
	local color = if k == "Blossom" then Kit.C.Blossom else Kit.C.Leaf
	local offsets = {
		Vector3.new(0, 0, 0),
		Vector3.new(2.6, -0.8, 1.2),
		Vector3.new(-2.4, -0.6, -1.4),
		Vector3.new(0.6, 1.8, -2),
		Vector3.new(-1.2, 1.2, 2.4),
	}
	local sizes = { 6.5, 4.6, 4.8, 4.2, 4 }
	for i, offset in offsets do
		local pos = ground + Vector3.new(0, trunkH + 2.6 * s, 0) + offset * s
		local tint = if i % 2 == 0 then color:Lerp(Color3.new(1, 1, 1), 0.08) else color
		local leaf = Kit.Part(
			m,
			"Leaf",
			Vector3.one * sizes[i] * s,
			CFrame.new(pos),
			tint,
			if k == "Blossom" then Enum.Material.SmoothPlastic else Enum.Material.Grass,
			{ Collide = false }
		) :: Part
		leaf.Shape = Enum.PartType.Ball
	end
end

-- 나무: kind "Round" | "Blossom" | "Cone" | "Palm". 사실적인 메시 나무 (높이 ≈ 16 × scale)
function Kit.Tree(parent: Instance, ground: Vector3, scale: number?, kind: string?)
	local s = scale or 1
	local k = kind or "Round"
	local name = if k == "Blossom"
		then "TreeBlossom"
		elseif k == "Cone" then "TreePine"
		elseif k == "Palm" then "TreePalm"
		else Kit.Pick({ "TreeOakA", "TreeOakB" })
	local height = (if k == "Cone" then 18 elseif k == "Palm" then 20 else 16) * s * Kit.R(0.9, 1.15)
	if Kit.PlaceAsset(parent, name, ground, height) then
		return
	end
	partTree(parent, ground, scale, kind)
end

-- 덤불 (메시, 없으면 공)
function Kit.Bush(parent: Instance, ground: Vector3, size: number)
	if Kit.PlaceAsset(parent, "Bush", ground, size) then
		return
	end
	Kit.Shape(
		Kit.Deco(
			parent,
			"Bush",
			Vector3.new(size * 1.2, size, size * 1.2),
			CFrame.new(ground + Vector3.new(0, size / 2, 0)),
			Kit.C.Leaf,
			Enum.Material.Grass
		),
		Enum.PartType.Ball
	)
end

-- 원형 화단 (가운데 나무 옵션)
function Kit.Planter(parent: Instance, ground: Vector3, radius: number, withTree: boolean?, kind: string?)
	local m = Kit.Model(parent, "Planter", true)
	Kit.Part(
		m,
		"Rim",
		Vector3.new(2, radius * 2 + 1, radius * 2 + 1),
		CFrame.new(ground + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.Stone,
		Enum.Material.Marble,
		{ Shape = Enum.PartType.Cylinder }
	)
	Kit.Shape(
		Kit.Deco(
			m,
			"Soil",
			Vector3.new(0.4, radius * 2, radius * 2),
			CFrame.new(ground + Vector3.new(0, 2.05, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Kit.C.Grass,
			Enum.Material.Grass
		),
		Enum.PartType.Cylinder
	)
	-- 덤불 (사실적인 메시) 몇 개
	local count = math.clamp(math.floor(radius), 2, 5)
	for i = 1, count do
		local ang = (i / count) * math.pi * 2 + Kit.R(0, 0.5)
		local r = radius * 0.6
		Kit.Bush(m, ground + Vector3.new(math.cos(ang) * r, 2.1, math.sin(ang) * r), Kit.R(2.2, 3.2))
	end
	if withTree then
		Kit.Tree(m, ground + Vector3.new(0, 2.2, 0), radius / 4, kind)
	end
end

-- 공원 벤치 (Seat 2개). base 정면 = 앉는 사람이 보는 방향
local function addBenchSeats(m: Instance, base: CFrame, seatY: number, seatZ: number?)
	for _, x in { -1.4, 1.4 } do
		local seat = Instance.new("Seat")
		seat.Name = "Seat"
		seat.Anchored = true
		seat.Size = Vector3.new(2, 0.2, 1.6)
		seat.CFrame = base * CFrame.new(x, seatY, seatZ or 0) -- Seat 정면(LookVector) = 앉은 사람이 보는 방향 = base 정면
		seat.Transparency = 1
		seat.CanCollide = false
		seat.Parent = m
	end
end

-- 쓰레기통 (에셋, 없으면 생략)
function Kit.Trash(parent: Instance, ground: Vector3)
	Kit.PlaceAsset(parent, "TrashCan", ground, 3.6)
end

function Kit.Bench(parent: Instance, base: CFrame)
	-- 사실적인 주철 벤치 에셋 (긴 쪽이 원래 Z축이라 90도 돌림) + 앉는 자리 2개
	local asset = Kit.Asset("Bench")
	if asset then
		local h = asset:GetAttribute("Park_Height")
		if type(h) == "number" and h > 0 then
			asset:ScaleTo(asset:GetScale() * 3.5 / h)
		end
		asset:PivotTo(base * CFrame.Angles(0, BENCH_YAW, 0))
		asset.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		asset.Parent = parent
		addBenchSeats(asset, base, 1.2, -0.2)
		return
	end
	local m = Kit.Model(parent, "Bench", true)
	for _, x in { -2.4, 2.4 } do
		Kit.Part(
			m,
			"Leg",
			Vector3.new(0.4, 1.8, 2.2),
			base * CFrame.new(x, 0.9, 0),
			Kit.C.MetalDark,
			Enum.Material.Metal
		)
	end
	for i = 0, 2 do
		Kit.Part(
			m,
			"Slat",
			Vector3.new(6, 0.25, 0.6),
			base * CFrame.new(0, 1.9, -0.8 + i * 0.75),
			Kit.C.Wood,
			Enum.Material.Wood
		)
	end
	for i = 0, 1 do
		Kit.Deco(
			m,
			"Back",
			Vector3.new(6, 0.6, 0.2),
			base * CFrame.new(0, 2.8 + i * 0.9, 1.25) * CFrame.Angles(math.rad(-12), 0, 0),
			Kit.C.Wood,
			Enum.Material.Wood
		)
	end
	for _, x in { -1.4, 1.4 } do
		local seat = Instance.new("Seat")
		seat.Name = "Seat"
		seat.Anchored = true
		seat.Size = Vector3.new(2, 0.2, 1.6)
		seat.CFrame = base * CFrame.new(x, 2.05, 0)
		seat.Transparency = 1
		seat.CanCollide = false
		seat.Parent = m
	end
end

-- 유리 난간: from → to (바닥 높이 기준), 높이 3.6
function Kit.GlassRail(parent: Instance, from: Vector3, to: Vector3)
	local len = (to - from).Magnitude
	if len < 0.5 then
		return
	end
	local mid = (from + to) / 2
	local cf = CFrame.lookAt(mid, to)
	Kit.Part(
		parent,
		"RailGlass",
		Vector3.new(0.3, 3.2, len),
		cf * CFrame.new(0, 1.7, 0),
		Kit.C.Glass,
		Enum.Material.Glass,
		{
			Transparency = 0.65,
			Shadow = false,
		}
	)
	Kit.Deco(
		parent,
		"Handrail",
		Vector3.new(0.5, 0.35, len),
		cf * CFrame.new(0, 3.5, 0),
		Kit.C.Gold,
		Enum.Material.Metal
	)
	Kit.Deco(
		parent,
		"Kick",
		Vector3.new(0.45, 0.3, len),
		cf * CFrame.new(0, 0.15, 0),
		Kit.C.MetalDark,
		Enum.Material.Metal
	)
	-- 투명 충돌 (올라타기 방지로 조금 더 높게)
	-- v13h: 유리 자체의 높이까지만 충돌한다.
end

-- 철제 울타리 (야외 산책로)
function Kit.Fence(parent: Instance, from: Vector3, to: Vector3)
	local len = (to - from).Magnitude
	if len < 0.5 then
		return
	end
	local cf = CFrame.lookAt((from + to) / 2, to)
	Kit.Deco(
		parent,
		"FenceTop",
		Vector3.new(0.3, 0.3, len),
		cf * CFrame.new(0, 3.2, 0),
		Kit.C.MetalDark,
		Enum.Material.Metal
	)
	Kit.Deco(
		parent,
		"FenceMid",
		Vector3.new(0.2, 0.2, len),
		cf * CFrame.new(0, 1.6, 0),
		Kit.C.MetalDark,
		Enum.Material.Metal
	)
	local posts = math.max(1, math.floor(len / 6))
	for i = 0, posts do
		local p = from:Lerp(to, i / posts)
		Kit.Deco(
			parent,
			"FencePost",
			Vector3.new(0.35, 3.6, 0.35),
			CFrame.new(p + Vector3.new(0, 1.8, 0)),
			Kit.C.MetalDark,
			Enum.Material.Metal
		)
	end
	-- v12: 놀이기구 울타리는 점프로 못 넘게 보이지 않는 벽을 16 높이까지
	-- v13h: 숨은 16스터드 벽 대신 난간 안쪽에 실제 유리를 끼운다.
	Kit.Part(parent, "FencePane", Vector3.new(0.18, 3.1, len), cf * CFrame.new(0, 1.6, 0), Kit.C.Glass, Enum.Material.Glass, {Transparency = 0.73, Shadow = false})
end

-- 삼각 깃발 줄 (a → b, 처지게)
function Kit.Bunting(parent: Instance, a: Vector3, b: Vector3, count: number, sag: number?)
	local s = sag or 3
	local prev = a
	for i = 1, count do
		local t = i / count
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * s, 0)
		Kit.Rod(parent, "String", prev, p, 0.05, Kit.C.White, Enum.Material.SmoothPlastic)
		if i < count then
			local dir = (p - prev).Unit
			local flagCf = CFrame.lookAt(p, p + dir:Cross(Vector3.yAxis))
			local flag = Kit.Deco(
				parent,
				"Pennant",
				Vector3.new(0.1, 1.6, 1.2),
				flagCf * CFrame.new(0, -0.9, 0) * CFrame.Angles(0, math.rad(90), math.rad(180)),
				Kit.C.Bright[(i % #Kit.C.Bright) + 1]
			)
			local w = Instance.new("SpecialMesh")
			w.MeshType = Enum.MeshType.Wedge
			w.Parent = flag
		end
		prev = p
	end
end

-- 전구 줄 (밤에 빛남)
function Kit.LightString(parent: Instance, a: Vector3, b: Vector3, count: number, sag: number?)
	local s = sag or 2.5
	local prev = a
	for i = 1, count do
		local t = i / count
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * s, 0)
		Kit.Rod(parent, "Wire", prev, p, 0.04, Kit.C.MetalDark)
		if i < count then
			local bulb = Kit.Deco(
				parent,
				"Bulb",
				Vector3.new(0.5, 0.5, 0.5),
				CFrame.new(p - Vector3.new(0, 0.3, 0)),
				Kit.C.Lamp,
				Enum.Material.Neon
			) :: Part
			bulb.Shape = Enum.PartType.Ball
			if i % 4 == 0 then
				Kit.Light(bulb, 10, 0.6)
			end
		end
		prev = p
	end
end

-- 열기구 (장식 / E2에서 놀이기구). center = 풍선 중심
function Kit.Balloon(parent: Instance, center: Vector3, scale: number, colors: { Color3 }): Model
	local m = Kit.Model(parent, "Balloon", true)
	local r = 5 * scale
	-- 풍선: 세로 줄무늬 느낌으로 공 여러 개 겹치기
	local body = Kit.Deco(m, "Envelope", Vector3.new(r * 2, r * 2.3, r * 2), CFrame.new(center), colors[1]) :: Part
	body.Shape = Enum.PartType.Ball
	for i = 1, 6 do
		local a = (i / 6) * math.pi * 2
		local stripe = Kit.Deco(
			m,
			"Stripe",
			Vector3.new(r * 0.9, r * 2.28, r * 0.9),
			CFrame.new(center + Vector3.new(math.cos(a) * r * 0.58, 0, math.sin(a) * r * 0.58)),
			colors[(i % #colors) + 1]
		) :: Part
		stripe.Shape = Enum.PartType.Ball
	end
	local neck = center - Vector3.new(0, r * 1.15, 0)
	Kit.Deco(m, "Neck", Vector3.new(r * 0.8, r * 0.5, r * 0.8), CFrame.new(neck), colors[1])
	local basketTop = neck - Vector3.new(0, r * 0.9, 0)
	Kit.Deco(
		m,
		"Basket",
		Vector3.new(r * 0.9, r * 0.5, r * 0.9),
		CFrame.new(basketTop - Vector3.new(0, r * 0.25, 0)),
		Kit.C.Wood,
		Enum.Material.WoodPlanks
	)
	for _, o in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		Kit.Rod(m, "Rope", basketTop + o * r * 0.4, neck + o * r * 0.35, 0.06 * scale, Kit.C.DarkWood)
	end
	return m
end

-- 분수 (원형 2단)
function Kit.Fountain(parent: Instance, ground: Vector3, radius: number)
	local m = Kit.Model(parent, "Fountain", true)
	local stone = Color3.fromRGB(226, 218, 204)
	local rimH = 2.6
	-- 바닥 (짙은 돌) + 둘레 테두리 (조각 24개: 원기둥 통짜면 물을 가림)
	Kit.Part(
		m,
		"BasinFloor",
		Vector3.new(0.6, radius * 2, radius * 2),
		CFrame.new(ground + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(70, 90, 100),
		Enum.Material.Slate,
		{
			Shape = Enum.PartType.Cylinder,
		}
	)
	for k = 0, 23 do
		local a1 = k / 24 * math.pi * 2
		local a2 = (k + 1) / 24 * math.pi * 2
		local p1 = ground + Vector3.new(math.cos(a1) * radius, rimH / 2, math.sin(a1) * radius)
		local p2 = ground + Vector3.new(math.cos(a2) * radius, rimH / 2, math.sin(a2) * radius)
		Kit.Beam(m, "Rim", p1, p2, 1.6, rimH, stone, Enum.Material.Limestone, true)
		Kit.Beam(
			m,
			"RimCap",
			p1 + Vector3.new(0, rimH / 2 + 0.15, 0),
			p2 + Vector3.new(0, rimH / 2 + 0.15, 0),
			2.2,
			0.35,
			Color3.fromRGB(240, 234, 222),
			Enum.Material.Limestone
		)
	end
	-- 진짜 물 (Terrain Water: 반사·물결)
	workspace.Terrain:FillCylinder(
		CFrame.new(ground + Vector3.new(0, 1.2 + Kit.TerrainLift, 0)),
		1.8,
		radius - 1.2,
		Enum.Material.Water
	)
	-- 가운데 기둥 + 2단 그릇
	Kit.Pillar(m, "Stem", 1.4, 7, ground + Vector3.new(0, 0.4, 0), stone, Enum.Material.Limestone, true)
	local function bowl(y: number, r: number): Vector3
		local c = ground + Vector3.new(0, y, 0)
		Kit.Part(
			m,
			"Bowl",
			Vector3.new(1, r * 2, r * 2),
			CFrame.new(c) * CFrame.Angles(0, 0, math.rad(90)),
			stone,
			Enum.Material.Limestone,
			{ Shape = Enum.PartType.Cylinder }
		)
		local water = Kit.Shape(
			Kit.Deco(
				m,
				"BowlWater",
				Vector3.new(0.2, r * 2 - 0.8, r * 2 - 0.8),
				CFrame.new(c + Vector3.new(0, 0.52, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(110, 170, 200),
				Enum.Material.Glass
			),
			Enum.PartType.Cylinder
		)
		water.Transparency = 0.15
		water.Reflectance = 0.25
		-- 그릇 가장자리에서 떨어지는 물 커튼 (원판 전체에서 아래로 떨어지는 물방울)
		local curtain = Kit.Shape(
			Kit.Deco(
				m,
				"Curtain",
				Vector3.new(0.1, r * 2 + 0.4, r * 2 + 0.4),
				CFrame.new(c - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color3.new(1, 1, 1)
			),
			Enum.PartType.Cylinder
		)
		curtain.Transparency = 1
		local fall = Instance.new("ParticleEmitter")
		fall.Texture = "rbxasset://textures/particles/smoke_main.dds"
		fall.Color = ColorSequence.new(Color3.fromRGB(225, 240, 255))
		fall.LightEmission = 0.25
		fall.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.7) })
		fall.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		fall.Lifetime = NumberRange.new(0.5, 0.8)
		fall.Rate = 90 + r * 20
		fall.Speed = NumberRange.new(0.5, 1)
		fall.EmissionDirection = Enum.NormalId.Bottom
		fall.Shape = Enum.ParticleEmitterShape.Disc
		fall.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		fall.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		fall.Acceleration = Vector3.new(0, -40, 0)
		fall.Parent = curtain
		return c
	end
	bowl(7.4, radius * 0.42)
	Kit.Pillar(m, "Stem2", 0.7, 3.6, ground + Vector3.new(0, 7.8, 0), stone, Enum.Material.Limestone, false)
	local top = bowl(11.4, radius * 0.2)
	-- 가운데 분수 물줄기 + 수면 물안개
	local nozzle = Kit.Deco(
		m,
		"Nozzle",
		Vector3.new(0.6, 0.8, 0.6),
		CFrame.new(top + Vector3.new(0, 0.8, 0)),
		Kit.C.Gold,
		Enum.Material.Metal
	)
	local jet = Instance.new("ParticleEmitter")
	jet.Texture = "rbxasset://textures/particles/smoke_main.dds"
	jet.Color = ColorSequence.new(Color3.fromRGB(235, 246, 255))
	jet.LightEmission = 0.3
	jet.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(0.6, 0.9),
		NumberSequenceKeypoint.new(1, 1.3),
	})
	jet.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	jet.Lifetime = NumberRange.new(1.1, 1.4)
	jet.Rate = 140
	jet.Speed = NumberRange.new(16, 19)
	jet.SpreadAngle = Vector2.new(4, 4)
	jet.Acceleration = Vector3.new(0, -32, 0)
	jet.Parent = nozzle
	local mistPart = Kit.Shape(
		Kit.Deco(
			m,
			"Mist",
			Vector3.new(0.1, radius * 1.6, radius * 1.6),
			CFrame.new(ground + Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.new(1, 1, 1)
		),
		Enum.PartType.Cylinder
	)
	mistPart.Transparency = 1
	local mist = Instance.new("ParticleEmitter")
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(Color3.fromRGB(240, 248, 255))
	mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3) })
	mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(1, 1) })
	mist.Lifetime = NumberRange.new(1.5, 2.5)
	mist.Rate = 14
	mist.Speed = NumberRange.new(0.5, 1.5)
	mist.Shape = Enum.ParticleEmitterShape.Disc
	mist.Parent = mistPart
	-- 밤 수중 조명
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2
		local lamp = Kit.Deco(
			m,
			"UnderLight",
			Vector3.new(0.8, 0.4, 0.8),
			CFrame.new(ground + Vector3.new(math.cos(a) * radius * 0.6, 0.7, math.sin(a) * radius * 0.6)),
			Color3.fromRGB(160, 220, 255),
			Enum.Material.Neon
		)
		Kit.Spot(lamp, Enum.NormalId.Top, 16, 2, 50, Color3.fromRGB(150, 210, 255))
	end
	return m
end

-- 화분 (네모)
function Kit.Pot(parent: Instance, ground: Vector3, color: Color3?)
	if Kit.PlaceAsset(parent, "FlowerPot", ground, 3) then
		return
	end
	local m = Kit.Model(parent, "Pot", true)
	Kit.Part(
		m,
		"Pot",
		Vector3.new(2.2, 2, 2.2),
		CFrame.new(ground + Vector3.new(0, 1, 0)),
		color or Kit.C.White,
		Enum.Material.SmoothPlastic
	)
	Kit.Bush(m, ground + Vector3.new(0, 2, 0), 2.6)
end

return Kit
