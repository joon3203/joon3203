--!strict
--[[
	Shops — 돔 안 벽을 따라 늘어선 "유럽 동화 마을 거리" (v2, 2026-12-01 비주얼 재작업).

	Shops.Build(parent, base, width, height, style)
	  base: 가게 정면 가운데 바닥 (LookVector = 손님 쪽). 가게 안쪽은 base 뒤(로컬 +Z)로 Depth만큼.
	  한 가게 칸을 폭 11~15짜리 "집" 여러 채로 나눠, 집마다 색·양식·지붕선이 다르게 → 마을 거리 리듬.
	  집 양식: "Timber"(목조 골조) / "Stucco"(파스텔 회벽 + 발코니) / "Brick"(붉은 벽돌 + 흰 창틀) / "Stone"(크림 석조 + 아치창)
	  (상호작용 없는 진열 소품은 두지 않는다 — 사용자 요청 2026-12-01)
  아래층 = 가게 진열창·문·차양·돌출 간판, 위층 = 창·덧창·화분, 맨 위 = 기와 처마 (천장 슬래브 바로 아래).
	  style.Open = true면 첫 집에 들어갈 수 있는 가게 안이 있다.
	  style.Roof = true면 (4층 = 위가 트인 하늘 정원) 진짜 박공지붕을 얹는다.

	파트 예산: 집 1채 약 25개, 열린 가게 안 +10개.
]]

local Kit = require(script.Parent.Kit)

local Shops = {}

Shops.Depth = 12

export type Style = {
	Name: string,
	Wall: Color3,
	Awning: Color3,
	Open: boolean,
	Kind: string?, -- "Food" | "Goods" | "Toys" | "Cafe" | "Photo"
	Roof: boolean?,
}

local WALLS = {
	Color3.fromRGB(255, 214, 222), -- 핑크
	Color3.fromRGB(255, 236, 190), -- 버터
	Color3.fromRGB(206, 232, 255), -- 하늘
	Color3.fromRGB(214, 242, 214), -- 민트
	Color3.fromRGB(234, 220, 255), -- 라벤더
	Color3.fromRGB(255, 222, 196), -- 살구
	Color3.fromRGB(250, 246, 236), -- 크림
}
local BRICK = Color3.fromRGB(196, 104, 84)
local TIMBER = Color3.fromRGB(92, 58, 40)
local ROOFS = {
	Color3.fromRGB(200, 84, 64), -- 테라코타
	Color3.fromRGB(70, 96, 150), -- 슬레이트 블루
	Color3.fromRGB(64, 140, 130), -- 청록
	Color3.fromRGB(150, 70, 90), -- 와인
}
local STYLES = { "Timber", "Stucco", "Brick", "Stone" }
local WARM = Color3.fromRGB(255, 222, 160)

local houseCounter = 0

-- 위층 창 하나: 틀 + 따뜻한 유리 (+ 덧창, 화분은 양식에 따라)
local function window(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	frame: Color3,
	shutters: Color3?,
	flowers: boolean,
	arched: boolean
)
	Kit.Deco(parent, "WinFrame", Vector3.new(w + 0.6, h + 0.6, 0.3), cf, frame)
	local glass =
		Kit.Deco(parent, "WinGlass", Vector3.new(w, h, 0.2), cf * CFrame.new(0, 0, -0.12), WARM, Enum.Material.Neon)
	glass.Transparency = 0.25
	if arched then
		local top = Kit.Shape(
			Kit.Deco(
				parent,
				"WinArch",
				Vector3.new(0.3, w + 0.6, w + 0.6),
				cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.rad(90), 0),
				frame
			),
			Enum.PartType.Cylinder
		)
		top.CastShadow = false
	end
	Kit.Deco(parent, "WinBar", Vector3.new(w, 0.2, 0.25), cf * CFrame.new(0, 0, -0.2), frame)
	if shutters then
		for _, sx in { -1, 1 } do
			Kit.Deco(
				parent,
				"Shutter",
				Vector3.new(w * 0.5, h + 0.4, 0.2),
				cf * CFrame.new(sx * (w * 0.75 + 0.4), 0, -0.05),
				shutters,
				Enum.Material.Wood
			)
		end
	end
	if flowers then
		local box = Kit.Deco(
			parent,
			"FlowerBox",
			Vector3.new(w + 1, 0.9, 1),
			cf * CFrame.new(0, -h / 2 - 0.5, -0.5),
			Kit.Pick(Kit.C.Bright),
			Enum.Material.SmoothPlastic
		)
		box.Name = "FlowerBox"
		-- 사실적인 덤불 메시 (에셋 없으면 공)
		Kit.Bush(parent, (cf * CFrame.new(0, -h / 2 - 0.1, -0.6)).Position, 1.4)
	end
end

-- 집 한 채. base = 이 집 정면 가운데 바닥
local function house(parent: Instance, base: CFrame, w: number, h: number, style: Style, sign: string?, open: boolean)
	houseCounter += 1
	local idx = houseCounter
	local look = STYLES[(idx % #STYLES) + 1]
	local wall = if look == "Brick"
		then BRICK
		elseif look == "Stone" then Color3.fromRGB(240, 228, 206)
		else WALLS[(idx * 3 % #WALLS) + 1]
	local trim = if look == "Brick" or look == "Stone" then Kit.C.White else Color3.fromRGB(255, 255, 255)
	local roofColor = ROOFS[(idx % #ROOFS) + 1]
	local wallMat = if look == "Brick"
		then Enum.Material.Brick
		elseif look == "Stone" then Enum.Material.Limestone
		else Enum.Material.Plaster
	local groundH = 10
	local eaveY = h - 3.4

	-- 위층 벽 (가게층 위 ~ 처마)
	Kit.Part(
		parent,
		"Wall",
		Vector3.new(w, eaveY - groundH, 1),
		base * CFrame.new(0, groundH + (eaveY - groundH) / 2, 0.5),
		wall,
		wallMat
	)
	-- 처마 위 (천장까지) 어두운 띠
	Kit.Part(
		parent,
		"Frieze",
		Vector3.new(w, h - eaveY, 1),
		base * CFrame.new(0, eaveY + (h - eaveY) / 2, 0.5),
		wall:Lerp(Color3.new(0, 0, 0), 0.25),
		wallMat
	)
	-- 기와 처마 (앞으로 튀어나온 경사)
	local eave = Kit.Part(
		parent,
		"Eave",
		Vector3.new(w + 0.6, 1.8, 2.6),
		base * CFrame.new(0, eaveY + 0.4, -1.1) * CFrame.Angles(0, math.pi, 0),
		roofColor,
		Enum.Material.Slate,
		{ Class = "WedgePart", Shadow = true }
	)
	eave.CanCollide = false
	Kit.Deco(
		parent,
		"EaveEdge",
		Vector3.new(w + 0.8, 0.35, 0.4),
		base * CFrame.new(0, eaveY - 0.5, -2.3),
		roofColor:Lerp(Color3.new(0, 0, 0), 0.3)
	)

	-- 집 사이 기둥 (양쪽)
	for _, sx in { -1, 1 } do
		Kit.Part(
			parent,
			"Corner",
			Vector3.new(0.9, h, 1.4),
			base * CFrame.new(sx * (w / 2 - 0.45), h / 2, 0.3),
			if look == "Timber" then TIMBER else trim,
			if look == "Timber" then Enum.Material.Wood else Enum.Material.SmoothPlastic
		)
	end

	-- 양식별 위층 장식
	local upperMid = groundH + (eaveY - groundH) / 2
	local winCount = if w >= 13 then 2 else 1
	if look == "Timber" then
		Kit.Deco(
			parent,
			"Beam",
			Vector3.new(w, 0.5, 0.3),
			base * CFrame.new(0, upperMid, -0.05),
			TIMBER,
			Enum.Material.Wood
		)
		Kit.Beam(
			parent,
			"Brace",
			(base * CFrame.new(-w / 2 + 0.8, groundH + 0.6, -0.05)).Position,
			(base * CFrame.new(-w / 2 + 3, upperMid, -0.05)).Position,
			0.4,
			0.4,
			TIMBER,
			Enum.Material.Wood
		)
		Kit.Beam(
			parent,
			"Brace",
			(base * CFrame.new(w / 2 - 0.8, groundH + 0.6, -0.05)).Position,
			(base * CFrame.new(w / 2 - 3, upperMid, -0.05)).Position,
			0.4,
			0.4,
			TIMBER,
			Enum.Material.Wood
		)
	end
	for i = 1, winCount do
		local x = -w / 2 + w * (i - 0.5) / winCount
		local cf = base * CFrame.new(x, upperMid + 0.3, -0.2)
		if look == "Timber" then
			window(parent, cf, 2.4, 3.4, TIMBER, nil, true, false)
		elseif look == "Stucco" then
			window(parent, cf, 2.4, 3.6, trim, Kit.Pick(ROOFS), true, false)
		elseif look == "Brick" then
			window(parent, cf, 2.6, 3.6, trim, nil, false, true)
		else
			window(parent, cf, 2.6, 3.2, Kit.C.Gold, nil, true, true)
		end
	end
	if look == "Stucco" then
		-- 철제 난간 발코니
		Kit.Deco(parent, "Balcony", Vector3.new(w * 0.6, 0.4, 1.8), base * CFrame.new(0, groundH + 0.9, -1), trim)
		Kit.Deco(
			parent,
			"BalconyRail",
			Vector3.new(w * 0.6, 1.6, 0.2),
			base * CFrame.new(0, groundH + 1.9, -1.8),
			Kit.C.MetalDark,
			Enum.Material.Metal
		).Transparency =
			0.2
	end
	-- 가게층/위층 사이 띠
	Kit.Deco(parent, "Belt", Vector3.new(w, 0.7, 1.4), base * CFrame.new(0, groundH, 0.1), trim)

	-- 아래층: 가게 정면 (진열창 + 문)
	local doorW = 4.2
	local doorX = w / 2 - 1 - doorW / 2
	local winX1, winX2 = -w / 2 + 0.9, doorX - doorW / 2 - 0.5
	local winW = winX2 - winX1
	local winCX = (winX1 + winX2) / 2
	local shopColor = if look == "Brick"
		then Color3.fromRGB(46, 70, 60)
		elseif look == "Stone" then Color3.fromRGB(56, 58, 96)
		else wall:Lerp(Color3.new(0, 0, 0), 0.45)
	Kit.Part(
		parent,
		"Plinth",
		Vector3.new(w, 2.2, 1),
		base * CFrame.new(winCX - (w / 2 - winW / 2 - 0.9) * 0, 1.1, 0.5),
		shopColor,
		Enum.Material.Wood
	)
	Kit.Part(
		parent,
		"Window",
		Vector3.new(winW, groundH - 3.4, 0.3),
		base * CFrame.new(winCX, 2.2 + (groundH - 3.4) / 2, 0.5),
		Kit.C.Glass,
		Enum.Material.Glass,
		{
			Transparency = 0.5,
			Shadow = false,
		}
	)
	Kit.Deco(
		parent,
		"WinSplit",
		Vector3.new(0.3, groundH - 3.4, 0.4),
		base * CFrame.new(winCX, 2.2 + (groundH - 3.4) / 2, 0.35),
		shopColor
	)
	Kit.Part(
		parent,
		"Fascia",
		Vector3.new(w - 1.8, 1.2, 1.2),
		base * CFrame.new(0, groundH - 0.6, 0.4),
		shopColor,
		Enum.Material.Wood
	)
	Kit.Part(
		parent,
		"DoorPier",
		Vector3.new(0.6, groundH, 1),
		base * CFrame.new(doorX - doorW / 2 - 0.3, groundH / 2, 0.5),
		shopColor,
		Enum.Material.Wood
	)
	Kit.Part(
		parent,
		"DoorHead",
		Vector3.new(doorW, 1.4, 1),
		base * CFrame.new(doorX, groundH - 1.9, 0.5),
		shopColor,
		Enum.Material.Wood
	)
	if not open then
		local door = Kit.Part(
			parent,
			"Door",
			Vector3.new(doorW, groundH - 2.6, 0.3),
			base * CFrame.new(doorX, (groundH - 2.6) / 2, 0.6),
			shopColor:Lerp(Color3.new(1, 1, 1), 0.15),
			Enum.Material.Wood
		)
		door.CastShadow = false
		local dw = Kit.Deco(
			parent,
			"DoorGlass",
			Vector3.new(doorW - 1.4, 3, 0.2),
			base * CFrame.new(doorX, groundH - 5, 0.4),
			WARM,
			Enum.Material.Neon
		)
		dw.Transparency = 0.3
		-- 닫힌 가게: 진열창 뒤를 따뜻한 빛 판으로 (안을 짓지 않음)
		local glow = Kit.Deco(
			parent,
			"ShopGlow",
			Vector3.new(winW, groundH - 3.4, 0.2),
			base * CFrame.new(winCX, 2.2 + (groundH - 3.4) / 2, 2.4),
			Color3.fromRGB(255, 236, 200),
			Enum.Material.Neon
		)
		glow.Transparency = 0.45
	end
	-- 차양 (줄무늬 2색 판 2장)
	local awningW = w - 1.6
	local tilt = math.rad(26)
	local len = 3.4
	for i, c in { style.Awning, Kit.C.White } do
		local half = awningW / 2
		Kit.Deco(
			parent,
			"Awning",
			Vector3.new(half, 0.25, len),
			base
				* CFrame.new((i - 1.5) * half, groundH - 1.4 - math.sin(tilt) * len / 2, -len / 2 * math.cos(tilt))
				* CFrame.Angles(-tilt, 0, 0),
			c,
			Enum.Material.Fabric
		)
	end
	Kit.Deco(
		parent,
		"Valance",
		Vector3.new(awningW, 0.8, 0.2),
		base * CFrame.new(0, groundH - 1.4 - math.sin(tilt) * len - 0.4, -len * math.cos(tilt)),
		style.Awning,
		Enum.Material.Fabric
	)
	-- 벽등 (낮에도 은은하게 켜진 네온 + 밤 조명)
	local lamp = Kit.Deco(
		parent,
		"Lantern",
		Vector3.new(0.8, 1.2, 0.8),
		base * CFrame.new(-w / 2 + 1.6, groundH + 1.8, -0.7),
		WARM,
		Enum.Material.Neon
	)
	Kit.Deco(
		parent,
		"LanternCap",
		Vector3.new(1, 0.3, 1),
		base * CFrame.new(-w / 2 + 1.6, groundH + 2.55, -0.7),
		Kit.C.MetalDark,
		Enum.Material.Metal
	)
	Kit.Light(lamp, 14, 0.9)

	-- 간판: 가게 첫 집 = 처마 띠 위 큰 간판, 나머지 집 = 돌출 간판(브래킷) 일부
	if sign then
		Kit.SignBoard(parent, base * CFrame.new(0, groundH - 0.6, -0.4), math.min(w - 2.4, 11), 1.1, shopColor, sign, {
			TextColor = Kit.C.Gold,
			Light = true,
		})
	end
	if idx % 3 == 0 then
		local arm = base * CFrame.new(w / 2 - 1.4, groundH + 3.6, -1.6)
		Kit.Deco(parent, "SignArm", Vector3.new(0.2, 0.2, 3.2), arm, Kit.C.MetalDark, Enum.Material.Metal)
		local hang = Kit.Deco(
			parent,
			"HangSign",
			Vector3.new(0.3, 2.2, 2.2),
			arm * CFrame.new(0, -1.4, -0.6),
			Kit.Pick(Kit.C.Bright)
		)
		hang.CastShadow = false
		local icons = { "☕", "🍦", "🎀", "🧸", "🍭", "📷", "🎈", "🍩" }
		local icon = icons[(idx % #icons) + 1]
		Kit.Text(hang, icon, { Face = Enum.NormalId.Right, Font = Enum.Font.GothamBold })
		Kit.Text(hang, icon, { Face = Enum.NormalId.Left, Font = Enum.Font.GothamBold })
	end

	-- 4층: 진짜 박공지붕 (위가 트임)
	if style.Roof then
		local ridgeH = 7
		local frontL = (base * CFrame.new(-w / 2, h, -0.6)).Position
		local frontR = (base * CFrame.new(w / 2, h, -0.6)).Position
		local apex = (base * CFrame.new(0, h + ridgeH, -0.6)).Position
		Kit.Triangle(parent, frontL, frontR, apex, wall, wallMat, 0.6)
		local backApex = (base * CFrame.new(0, h + ridgeH, Shops.Depth)).Position
		local backL = (base * CFrame.new(-w / 2, h, Shops.Depth)).Position
		local backR = (base * CFrame.new(w / 2, h, Shops.Depth)).Position
		Kit.Beam(
			parent,
			"RoofL",
			(frontL + backL) / 2 + Vector3.new(0, 0, 0),
			(apex + backApex) / 2,
			0.6,
			Shops.Depth + 1.4,
			roofColor,
			Enum.Material.Slate,
			true
		)
		Kit.Beam(
			parent,
			"RoofR",
			(frontR + backR) / 2,
			(apex + backApex) / 2,
			0.6,
			Shops.Depth + 1.4,
			roofColor,
			Enum.Material.Slate,
			true
		)
	end
end

function Shops.Build(parent: Instance, base: CFrame, w: number, h: number, style: Style): Model
	local m = Kit.Model(parent, "Shop_" .. style.Name, true)
	local kind = style.Kind or "Goods"
	local count = math.max(1, math.floor(w / 12))
	local hw = w / count
	for i = 1, count do
		local x = -w / 2 + hw * (i - 0.5)
		house(m, base * CFrame.new(x, 0, 0), hw, h, style, if i == 1 then style.Name else nil, style.Open and i == 1)
	end
	-- 빈 뒤쪽은 벽으로 막음 (닫힌 집 뒤가 비어 보이지 않게)
	Kit.Part(
		m,
		"BackWall",
		Vector3.new(w, h, 1),
		base * CFrame.new(0, h / 2, Shops.Depth + 0.5),
		Color3.fromRGB(236, 226, 212),
		Enum.Material.Plaster
	)

	if style.Open then
		-- 첫 집 안: 바닥·천장·옆벽·뒷벽·조명·계산대·진열대
		local x = -w / 2 + hw * 0.5
		local inner = base * CFrame.new(x, 0, Shops.Depth / 2 + 1)
		local groundH = 10
		Kit.Part(
			m,
			"Floor",
			Vector3.new(hw - 1.8, 0.2, Shops.Depth),
			inner * CFrame.new(0, 0.1, 0),
			Color3.fromRGB(190, 140, 96),
			Enum.Material.WoodPlanks
		)
		Kit.Part(m, "Ceiling", Vector3.new(hw, 0.6, Shops.Depth), inner * CFrame.new(0, groundH - 0.3, 0), Kit.C.White)
		for _, sx in { -1, 1 } do
			Kit.Part(
				m,
				"Side",
				Vector3.new(0.8, groundH, Shops.Depth),
				inner * CFrame.new(sx * (hw / 2 - 0.4), groundH / 2, 0),
				style.Wall:Lerp(Kit.C.White, 0.4),
				Enum.Material.Plaster
			)
		end
		local glow = Kit.Deco(
			m,
			"CeilingLight",
			Vector3.new(hw * 0.6, 0.2, 2.4),
			inner * CFrame.new(0, groundH - 0.7, 0),
			Color3.fromRGB(255, 244, 220),
			Enum.Material.Neon
		)
		local light = Instance.new("SurfaceLight")
		light.Face = Enum.NormalId.Bottom
		light.Range = 14
		light.Brightness = 1.4
		light.Color = Color3.fromRGB(255, 236, 210)
		light.Parent = glow
		Kit.Part(
			m,
			"Counter",
			Vector3.new(math.min(7, hw * 0.5), 3.4, 2),
			inner * CFrame.new(-hw / 6, 1.7, 2.4),
			Kit.C.Wood,
			Enum.Material.Wood
		)
		Kit.Deco(
			m,
			"CounterTop",
			Vector3.new(math.min(7, hw * 0.5) + 0.4, 0.3, 2.4),
			inner * CFrame.new(-hw / 6, 3.5, 2.4),
			Kit.C.White,
			Enum.Material.Marble
		)
		-- 간식 가게면 계산대에서 간식 받기 (SnackService가 Attribute를 보고 프롬프트 처리)
		local snack = if kind == "Food"
			then "Churros"
			elseif kind == "Cafe" then "BubbleTea"
			elseif kind == "Toys" then "Balloon"
			else nil
		if snack then
			local anchor = Kit.Invisible(m, "SnackCounter", Vector3.new(1, 1, 1), inner * CFrame.new(-hw / 6, 4.2, 1))
			anchor.CanCollide = false
			anchor:SetAttribute("Park_Snack", snack)
		end
	end
	return m
end

------------------------------------------------------------------------
-- 성곽 마을 벽 (상호작용 없는 벽면: 상점처럼 보이는 문·진열창·간판 없이 건축만)
------------------------------------------------------------------------

local function townHouse(parent: Instance, base: CFrame, w: number, h: number, roof: boolean)
	houseCounter += 1
	local idx = houseCounter
	local look = STYLES[(idx % #STYLES) + 1]
	local wall = if look == "Brick"
		then BRICK
		elseif look == "Stone" then Color3.fromRGB(240, 228, 206)
		else WALLS[(idx * 3 % #WALLS) + 1]
	local wallMat = if look == "Brick"
		then Enum.Material.Brick
		elseif look == "Stone" then Enum.Material.Limestone
		else Enum.Material.Plaster
	local trim = Color3.fromRGB(255, 252, 245)
	local roofColor = ROOFS[(idx % #ROOFS) + 1]
	local eaveY = h - 3.4
	Kit.Part(parent, "Wall", Vector3.new(w, eaveY, 1), base * CFrame.new(0, eaveY / 2, 0.5), wall, wallMat)
	Kit.Part(
		parent,
		"Frieze",
		Vector3.new(w, h - eaveY, 1),
		base * CFrame.new(0, eaveY + (h - eaveY) / 2, 0.5),
		wall:Lerp(Color3.new(0, 0, 0), 0.25),
		wallMat
	)
	local eave = Kit.Part(
		parent,
		"Eave",
		Vector3.new(w + 0.6, 1.8, 2.6),
		base * CFrame.new(0, eaveY + 0.4, -1.1) * CFrame.Angles(0, math.pi, 0),
		roofColor,
		Enum.Material.Slate,
		{ Class = "WedgePart" }
	)
	eave.CanCollide = false
	Kit.Part(
		parent,
		"Plinth",
		Vector3.new(w, 1.6, 1.4),
		base * CFrame.new(0, 0.8, 0.3),
		Kit.C.StoneDark,
		Enum.Material.Limestone
	)
	Kit.Deco(parent, "Belt", Vector3.new(w, 0.6, 1.3), base * CFrame.new(0, 10, 0.1), trim)
	for _, sx in { -1, 1 } do
		Kit.Deco(
			parent,
			"Corner",
			Vector3.new(0.8, eaveY, 1.3),
			base * CFrame.new(sx * (w / 2 - 0.4), eaveY / 2, 0.3),
			if look == "Timber" then TIMBER else trim,
			if look == "Timber" then Enum.Material.Wood else Enum.Material.SmoothPlastic
		)
	end
	-- 아래층: 아치형 높은 창 2개 (불 켜진 집 안 느낌)
	local winCount = if w >= 11 then 2 else 1
	for i = 1, winCount do
		local x = -w / 2 + w * (i - 0.5) / winCount
		window(parent, base * CFrame.new(x, 5.2, -0.2), 2.6, 5, trim, nil, i == 1, true)
		-- 위층 창
		local upper = base * CFrame.new(x, (10 + eaveY) / 2 + 0.3, -0.2)
		if look == "Timber" then
			window(parent, upper, 2.2, 3.2, TIMBER, nil, true, false)
		elseif look == "Stucco" then
			window(parent, upper, 2.2, 3.4, trim, Kit.Pick(ROOFS), true, false)
		else
			window(parent, upper, 2.4, 3.2, trim, nil, false, true)
		end
	end
	if look == "Timber" then
		Kit.Deco(
			parent,
			"Beam",
			Vector3.new(w, 0.45, 0.3),
			base * CFrame.new(0, (10 + eaveY) / 2 - 2.2, -0.05),
			TIMBER,
			Enum.Material.Wood
		)
	end
	local lamp = Kit.Deco(
		parent,
		"Lantern",
		Vector3.new(0.8, 1.2, 0.8),
		base * CFrame.new(w / 2 - 1.2, 8.2, -0.7),
		WARM,
		Enum.Material.Neon
	)
	Kit.Light(lamp, 12, 0.7)
	if roof then
		local ridgeH = 7
		local frontL = (base * CFrame.new(-w / 2, h, -0.6)).Position
		local frontR = (base * CFrame.new(w / 2, h, -0.6)).Position
		local apex = (base * CFrame.new(0, h + ridgeH, -0.6)).Position
		Kit.Triangle(parent, frontL, frontR, apex, wall, wallMat, 0.6)
		local back = Shops.Depth
		local backL = (base * CFrame.new(-w / 2, h, back)).Position
		local backR = (base * CFrame.new(w / 2, h, back)).Position
		local backApex = (base * CFrame.new(0, h + ridgeH, back)).Position
		Kit.Beam(
			parent,
			"RoofL",
			(frontL + backL) / 2,
			(apex + backApex) / 2,
			0.6,
			back + 1.4,
			roofColor,
			Enum.Material.Slate,
			true
		)
		Kit.Beam(
			parent,
			"RoofR",
			(frontR + backR) / 2,
			(apex + backApex) / 2,
			0.6,
			back + 1.4,
			roofColor,
			Enum.Material.Slate,
			true
		)
	end
end

-- 원형 탑 (벽에 반쯤 박힘). 위가 트인 곳(roof)은 높이 솟고 원뿔 지붕
local function townTower(parent: Instance, base: CFrame, h: number, roof: boolean)
	houseCounter += 1
	local r = 4.2
	local height = if roof then h + 16 else h - 0.4
	local stone = Color3.fromRGB(244, 236, 222)
	local center = base * CFrame.new(0, 0, 0.6)
	Kit.Part(
		parent,
		"Tower",
		Vector3.new(height, r * 2, r * 2),
		center * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		stone,
		Enum.Material.Limestone,
		{ Shape = Enum.PartType.Cylinder }
	)
	for y = 10, height - 2, 10 do
		Kit.Shape(
			Kit.Deco(
				parent,
				"TowerBand",
				Vector3.new(0.6, r * 2 + 0.3, r * 2 + 0.3),
				center * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)),
				Kit.C.Gold,
				Enum.Material.Metal
			),
			Enum.PartType.Cylinder
		)
	end
	for y = 5, height - 4, 10 do
		local slit = Kit.Deco(
			parent,
			"Slit",
			Vector3.new(0.9, 2.6, 0.3),
			center * CFrame.new(0, y, -r - 0.05),
			WARM,
			Enum.Material.Neon
		)
		slit.Transparency = 0.2
	end
	if roof then
		local top = (center * CFrame.new(0, height, 0)).Position
		Kit.Shape(
			Kit.Deco(
				parent,
				"Eave",
				Vector3.new(1, r * 2 + 1.6, r * 2 + 1.6),
				CFrame.new(top) * CFrame.Angles(0, 0, math.rad(90)),
				Kit.C.Gold,
				Enum.Material.Metal
			),
			Enum.PartType.Cylinder
		)
		Kit.Cone(
			parent,
			top + Vector3.new(0, 0.5, 0),
			r + 1.2,
			11,
			14,
			ROOFS[(houseCounter % #ROOFS) + 1],
			Enum.Material.Slate
		)
		Kit.Pillar(parent, "Finial", 0.2, 3, top + Vector3.new(0, 11.4, 0), Kit.C.Gold, Enum.Material.Metal, false)
	end
end

function Shops.TownWall(parent: Instance, base: CFrame, length: number, h: number, roof: boolean): Model
	local m = Kit.Model(parent, "TownWall", true)
	-- 탑 간격 ~36, 사이를 폭 10~14 집으로 채움
	local towers = math.max(0, math.floor(length / 36))
	local towerW = 8
	local houseLen = length - towers * towerW
	local slots = towers + 1
	local perSlot = houseLen / slots
	local x = -length / 2
	for slot = 1, slots do
		local count = math.max(1, math.floor(perSlot / 12))
		local hw = perSlot / count
		for _ = 1, count do
			townHouse(m, base * CFrame.new(x + hw / 2, 0, 0), hw, h, roof)
			x += hw
		end
		if slot <= towers then
			-- 탑 뒤 벽도 막음
			Kit.Part(
				m,
				"TowerWall",
				Vector3.new(towerW, h, 1),
				base * CFrame.new(x + towerW / 2, h / 2, 0.5),
				Color3.fromRGB(226, 214, 196),
				Enum.Material.Limestone
			)
			townTower(m, base * CFrame.new(x + towerW / 2, 0, 0), h, roof)
			x += towerW
		end
	end
	-- 뒤쪽 막음 벽
	Kit.Part(
		m,
		"BackWall",
		Vector3.new(length, h, 1),
		base * CFrame.new(0, h / 2, Shops.Depth + 0.5),
		Color3.fromRGB(236, 226, 212),
		Enum.Material.Plaster
	)
	return m
end

------------------------------------------------------------------------
-- 바위 절벽 벽 (2~4층 동굴 회랑 / 지하 숲: 공식 가이드맵의 갈색 절벽 테마)
------------------------------------------------------------------------

local ROCKS = {
	Color3.fromRGB(132, 102, 78),
	Color3.fromRGB(118, 90, 68),
	Color3.fromRGB(146, 116, 88),
	Color3.fromRGB(104, 80, 62),
}
local MOSS = Color3.fromRGB(92, 140, 70)

-- base = 벽 앞면 가운데 바닥. moss = 지하 숲(이끼 많음), peaks = 위가 트여 봉우리가 솟음(4층)
function Shops.CliffWall(
	parent: Instance,
	base: CFrame,
	length: number,
	h: number,
	moss: boolean,
	peaks: boolean
): Model
	local m = Kit.Model(parent, "CliffWall", true)
	-- 뒤판 (빈틈 가림)
	Kit.Part(m, "CliffBack", Vector3.new(length, h, 2), base * CFrame.new(0, h / 2, 4), ROCKS[2], Enum.Material.Rock)
	-- 바위 덩어리: 3단(아래·중간·위)으로 크기와 튀어나옴을 섞어 쌓음
	local x = -length / 2
	local i = 0
	while x < length / 2 - 1 do
		i += 1
		local w = math.min(Kit.R(6, 13), length / 2 - x)
		local cx = x + w / 2
		local tiers = { { 0, Kit.R(7, 10) }, { 7, Kit.R(7, 10) }, { 14, h - 14 } }
		for t, tier in tiers do
			local y0, th = tier[1], tier[2]
			if th > 1 then
				local depth = Kit.R(3, 6)
				local out = Kit.R(-1.2, 1.2) + (if t == 1 then 0.8 else 0)
				local rock = Kit.Part(
					m,
					"Rock",
					Vector3.new(w + Kit.R(0.5, 2), th + Kit.R(0, 2), depth),
					base
						* CFrame.new(cx, y0 + th / 2, depth / 2 - out)
						* CFrame.Angles(math.rad(Kit.R(-5, 5)), math.rad(Kit.R(-6, 6)), math.rad(Kit.R(-4, 4))),
					Kit.Pick(ROCKS),
					Enum.Material.Rock
				)
				rock.CanCollide = t == 1
			end
		end
		-- 이끼·풀 덮인 턱
		if moss or i % 3 == 0 then
			local ledgeY = Kit.Pick({ 7, 14, h - 1 })
			Kit.Deco(
				m,
				"Moss",
				Vector3.new(w * 0.8, 0.8, 2.4),
				base * CFrame.new(cx, ledgeY, -1.4),
				MOSS,
				Enum.Material.Grass
			)
		end
		-- 동굴 입구 (어두운 굴 + 따뜻한 등불)
		if i % 4 == 2 and w > 8 then
			Kit.Deco(
				m,
				"Cave",
				Vector3.new(w * 0.55, 8, 0.4),
				base * CFrame.new(cx, 4, -1.2),
				Color3.fromRGB(30, 22, 18)
			)
			local lamp = Kit.Deco(
				m,
				"CaveLamp",
				Vector3.new(0.8, 1.2, 0.8),
				base * CFrame.new(cx + w * 0.3, 8.5, -2),
				Color3.fromRGB(255, 190, 110),
				Enum.Material.Neon
			)
			Kit.Light(lamp, 14, 0.9, Color3.fromRGB(255, 180, 110))
		end
		-- 작은 폭포
		if i % 9 == 5 then
			local fall = Kit.Deco(
				m,
				"Waterfall",
				Vector3.new(3, h - 2, 0.4),
				base * CFrame.new(cx, (h - 2) / 2, -1.8),
				Color3.fromRGB(150, 210, 240),
				Enum.Material.Glass
			)
			fall.Transparency = 0.35
			Kit.Deco(
				m,
				"Pool",
				Vector3.new(6, 0.5, 3),
				base * CFrame.new(cx, 0.3, -3.2),
				Color3.fromRGB(90, 170, 210),
				Enum.Material.Glass
			).Transparency =
				0.3
		end
		-- 덩굴 (나무 숲 느낌)
		if moss and i % 2 == 0 then
			Kit.Deco(
				m,
				"Vine",
				Vector3.new(0.5, Kit.R(6, 12), 0.5),
				base * CFrame.new(cx + Kit.R(-w / 3, w / 3), h - 5, -1.6),
				Color3.fromRGB(70, 120, 60),
				Enum.Material.Grass
			)
		end
		-- 4층: 지붕 위로 솟은 봉우리
		if peaks and i % 2 == 1 then
			local ph = Kit.R(8, 18)
			Kit.Part(
				m,
				"Peak",
				Vector3.new(w * 0.9, ph, 6),
				base * CFrame.new(cx, h + ph / 2 - 1, 3) * CFrame.Angles(0, 0, math.rad(Kit.R(-8, 8))),
				Kit.Pick(ROCKS),
				Enum.Material.Rock
			)
		end
		x += w
	end
	return m
end

return Shops
