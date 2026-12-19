--!strict
--[[
	PhotoStudio — v12 (2026-12-09) 셀프 사진관 "찰칵 스튜디오" (지금 B4 = 링크 층 서쪽). 예전 작은 부스 3개를 크게.

	  x -212 ~ -150, z 8 ~ 64. 정면(링크 쪽, +X)은 유리 + 가운데 넓은 입구
	  뒷벽: 촬영 부스 4개 (커튼·색 배경·링 조명·카메라 화면) — 프롬프트 "Photo" (VenueClient 카운트다운 촬영)
	  남쪽 벽: 전구 테두리 큰 거울 3개 + 화장대·의자 (꾸미고 찍기)
	  북쪽 벽: 머리띠 벽걸이 (프롬프트 "Headband" → 옷장 머리띠 탭에서 바로 착용) + 위에 사진 띠 벽
	  가운데: 소품 테이블, 대기 소파, 네온 "SMILE"
	이름·로고는 오리지널.
]]

local Kit = require(script.Parent.Kit)

local PhotoStudio = {}

local PINK = Color3.fromRGB(255, 170, 200)
local WHITE = Color3.fromRGB(252, 250, 252)
local DARK = Color3.fromRGB(40, 36, 46)

local function prompt(parent: Instance, at: Vector3, kind: string, distance: number): BasePart
	local anchor = Kit.Invisible(parent, "PromptAnchor", Vector3.new(1, 1, 1), CFrame.new(at))
	anchor.CanCollide = false
	local p = Instance.new("ProximityPrompt")
	p.ActionText = kind
	p.HoldDuration = 0
	p.MaxActivationDistance = distance
	p.RequiresLineOfSight = false
	p:SetAttribute("Park_Prompt", kind)
	p.Parent = anchor
	return anchor
end

local function booth(parent: Instance, base: CFrame, color: Color3, index: number)
	local m = Kit.Model(parent, "PhotoBooth")
	-- 색 배경 + 흰 옆벽 + 지붕
	Kit.Part(m, "BoothBack", Vector3.new(10, 11, 0.6), base * CFrame.new(0, 5.5, 8), color, Enum.Material.SmoothPlastic)
	for _, sx in { -5, 5 } do
		Kit.Part(
			m,
			"BoothSide",
			Vector3.new(0.6, 11, 8),
			base * CFrame.new(sx, 5.5, 4),
			WHITE,
			Enum.Material.SmoothPlastic
		)
	end
	Kit.Part(
		m,
		"BoothRoof",
		Vector3.new(10.6, 0.6, 8.6),
		base * CFrame.new(0, 11.3, 4),
		WHITE,
		Enum.Material.SmoothPlastic
	)
	-- 커튼 (한쪽만 쳐져 있음)
	for k = 0, 3 do
		Kit.Deco(
			m,
			"Curtain",
			Vector3.new(0.9, 9, 0.25),
			base * CFrame.new(-4.4 + k * 0.85, 5.6, 0.3 + (k % 2) * 0.2),
			color:Lerp(Color3.new(0, 0, 0), 0.25),
			Enum.Material.Fabric
		)
	end
	-- 링 조명 + 카메라 화면 (부스 안 앞쪽 위)
	local ring = Kit.Deco(
		m,
		"RingLight",
		Vector3.new(0.3, 3, 3),
		base * CFrame.new(0, 7.4, 1) * CFrame.Angles(0, math.rad(90), 0),
		WHITE,
		Enum.Material.Neon
	)
	Kit.Shape(ring, Enum.PartType.Cylinder)
	local l = Instance.new("SurfaceLight")
	l.Face = Enum.NormalId.Left
	l.Range = 12
	l.Brightness = 1.2
	l.Parent = ring
	Kit.Part(m, "CamScreen", Vector3.new(2.6, 1.8, 0.3), base * CFrame.new(0, 5, 1.2), DARK, Enum.Material.Glass)
	-- 배경 반짝이
	for k = 1, 6 do
		Kit.Deco(
			m,
			"Sparkle",
			Vector3.new(0.6, 0.6, 0.2),
			base * CFrame.new(-4 + k * 1.15, 8 + (k % 2), 7.6) * CFrame.Angles(0, 0, math.rad(45)),
			WHITE,
			Enum.Material.Neon
		)
	end
	local sign = Kit.Deco(m, "BoothSign", Vector3.new(8, 1.4, 0.2), base * CFrame.new(0, 12.4, 0), color)
	Kit.Text(sign, "📸 BOOTH " .. index, { Face = Enum.NormalId.Back, Light = true })
	local stand = base * CFrame.new(0, 3, 5)
	local anchor = prompt(m, stand.Position, "Photo", 7)
	anchor:SetAttribute("Park_PhotoStand", stand.Position)
	anchor:SetAttribute("Park_PhotoCam", (base * CFrame.new(0, 4.6, -3)).Position)
	anchor:SetAttribute("Park_PhotoName", "찰칵 스튜디오")
end

local function mirror(parent: Instance, center: Vector3, faceDir: Vector3)
	local cf = Kit.Face(center, faceDir)
	Kit.Part(
		parent,
		"MirrorFrame",
		Vector3.new(6.2, 8.2, 0.4),
		cf * CFrame.new(0, 0, 0.3),
		WHITE,
		Enum.Material.SmoothPlastic
	)
	Kit.Part(
		parent,
		"Mirror",
		Vector3.new(5.4, 7.4, 0.2),
		cf * CFrame.new(0, 0, 0.05),
		Color3.fromRGB(214, 222, 230),
		Enum.Material.Glass,
		{ Reflect = 0.85, Shadow = false }
	)
	-- 전구 테두리 (화장대 거울)
	for i = 0, 6 do
		for _, sx in { -3.3, 3.3 } do
			local b = Kit.Deco(
				parent,
				"Bulb",
				Vector3.new(0.45, 0.45, 0.45),
				cf * CFrame.new(sx, -3.6 + i * 1.2, -0.2),
				Color3.fromRGB(255, 240, 200),
				Enum.Material.Neon
			)
			Kit.Shape(b, Enum.PartType.Ball)
		end
	end
	for i = 0, 4 do
		local b = Kit.Deco(
			parent,
			"Bulb",
			Vector3.new(0.45, 0.45, 0.45),
			cf * CFrame.new(-2.4 + i * 1.2, 4.3, -0.2),
			Color3.fromRGB(255, 240, 200),
			Enum.Material.Neon
		)
		Kit.Shape(b, Enum.PartType.Ball)
	end
	local light = Kit.Invisible(parent, "MirrorLight", Vector3.new(1, 1, 1), cf * CFrame.new(0, 2, -2))
	light.CanCollide = false
	local pl = Instance.new("PointLight")
	pl.Range = 10
	pl.Brightness = 0.8
	pl.Color = Color3.fromRGB(255, 236, 210)
	pl.Parent = light
	-- 화장대
	Kit.Part(
		parent,
		"VanityDesk",
		Vector3.new(6, 0.4, 2.4),
		cf * CFrame.new(0, -3.3, -1.4),
		WHITE,
		Enum.Material.Marble
	)
	return light
end

function PhotoStudio.Build(parent: Instance, y0: number): Model
	local m = Kit.Model(parent, "PhotoStudio")
	local X1, X2, Z1, Z2, H = -212, -150, 8, 64, 14
	-- 바닥 (반짝이는 분홍·흰 체크)
	Kit.Box(
		m,
		"StudioFloor",
		X1,
		X2,
		y0,
		y0 + 0.2,
		Z1,
		Z2,
		Color3.fromRGB(250, 236, 242),
		Enum.Material.Marble,
		{ Reflect = 0.05 }
	)
	for x = X1, X2 - 4, 8 do
		for z = Z1, Z2 - 4, 8 do
			if ((x - X1) / 8 + (z - Z1) / 8) % 2 == 0 then
				Kit.Deco(
					m,
					"FloorTile",
					Vector3.new(4, 0.04, 4),
					CFrame.new(x + 2, y0 + 0.22, z + 2),
					PINK,
					Enum.Material.Marble
				)
			end
		end
	end
	-- 벽: 뒤(서), 남, 북 + 정면(동) 유리 (입구 z 28~44)
	Kit.Box(m, "StudioWall", X1 - 1, X1, y0, y0 + H, Z1, Z2, WHITE, Enum.Material.SmoothPlastic)
	Kit.Box(m, "StudioWall", X1 - 1, X2, y0, y0 + H, Z1 - 1, Z1, WHITE, Enum.Material.SmoothPlastic)
	Kit.Box(m, "StudioWall", X1 - 1, X2, y0, y0 + H, Z2, Z2 + 1, WHITE, Enum.Material.SmoothPlastic)
	for _, seg in { { Z1, 28 }, { 44, Z2 } } do
		Kit.Box(m, "FrontBase", X2 - 1, X2, y0, y0 + 2, seg[1], seg[2], PINK, Enum.Material.SmoothPlastic)
		Kit.Part(
			m,
			"StudioGlass",
			Vector3.new(0.3, 8, seg[2] - seg[1]),
			CFrame.new(X2 - 0.5, y0 + 6, (seg[1] + seg[2]) / 2),
			Color3.fromRGB(230, 220, 240),
			Enum.Material.Glass,
			{ Transparency = 0.55, Shadow = false }
		)
	end
	Kit.Box(m, "FrontHeader", X2 - 1, X2, y0 + 10, y0 + H, Z1, Z2, PINK, Enum.Material.SmoothPlastic)
	Kit.Box(m, "StudioRoof", X1 - 1, X2 + 0.5, y0 + H, y0 + H + 0.6, Z1 - 1, Z2 + 1, WHITE, Enum.Material.SmoothPlastic)
	Kit.SignBoard(
		m,
		Kit.Face(Vector3.new(X2 + 0.3, y0 + 12, (Z1 + Z2) / 2), Vector3.new(1, 0, 0)),
		30,
		3,
		Color3.fromRGB(255, 120, 170),
		"📸 찰칵 스튜디오  CHALKAK PHOTO STUDIO",
		{ TextColor = Kit.C.White, Light = true }
	)
	-- 천장 조명 판
	for x = X1 + 8, X2 - 8, 14 do
		for z = Z1 + 8, Z2 - 8, 14 do
			local panel = Kit.Deco(
				m,
				"CeilPanel",
				Vector3.new(5, 0.2, 5),
				CFrame.new(x, y0 + H - 0.2, z),
				WHITE,
				Enum.Material.Neon
			)
			local sl = Instance.new("SurfaceLight")
			sl.Face = Enum.NormalId.Bottom
			sl.Range = 16
			sl.Brightness = 0.8
			sl.Parent = panel
		end
	end
	-- 촬영 부스 4개 (뒷벽, 입구가 +X)
	local colors = {
		Color3.fromRGB(255, 150, 190),
		Color3.fromRGB(150, 200, 255),
		Color3.fromRGB(255, 220, 120),
		Color3.fromRGB(190, 160, 255),
	}
	for i, z in { 16, 29, 43, 56 } do
		booth(m, Kit.Face(Vector3.new(X1 + 9, y0 + 0.2, z), Vector3.new(1, 0, 0)), colors[i], i)
	end
	-- 남쪽 벽: 전구 거울 3개 + 화장대
	for _, x in { -190, -178, -166 } do
		mirror(m, Vector3.new(x, y0 + 6.5, Z1 + 0.4), Vector3.new(0, 0, 1))
		Kit.Part(
			m,
			"VanityStool",
			Vector3.new(1.8, 1.8, 1.8),
			CFrame.new(x, y0 + 1.1, Z1 + 4.6),
			PINK,
			Enum.Material.Fabric
		)
	end
	-- 북쪽 벽: 머리띠 벽걸이 (프롬프트로 바로 착용)
	local rackY = y0 + 5
	Kit.Part(
		m,
		"HeadbandWall",
		Vector3.new(30, 7, 0.4),
		CFrame.new(-178, rackY, Z2 - 0.4),
		Color3.fromRGB(255, 228, 238),
		Enum.Material.SmoothPlastic
	)
	local bandColors = {
		Color3.fromRGB(255, 90, 140),
		Color3.fromRGB(255, 200, 60),
		Color3.fromRGB(120, 200, 255),
		Color3.fromRGB(170, 120, 255),
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(90, 210, 150),
	}
	for row = 0, 1 do
		for i = 0, 8 do
			local p = Vector3.new(-190 + i * 3, rackY - 1.4 + row * 3, Z2 - 0.9)
			Kit.Rod(m, "Hook", p + Vector3.new(0, 0.9, 0.4), p + Vector3.new(0, 0.9, -0.2), 0.06, Kit.C.Gold)
			local band = Kit.Deco(
				m,
				"Headband",
				Vector3.new(0.25, 1.9, 1.9),
				CFrame.new(p) * CFrame.Angles(0, math.rad(90), 0),
				bandColors[(i + row) % #bandColors + 1],
				Enum.Material.SmoothPlastic
			)
			Kit.Shape(band, Enum.PartType.Cylinder)
			-- 귀 장식 두 개
			for _, sx in { -0.6, 0.6 } do
				local ear = Kit.Deco(
					m,
					"Ear",
					Vector3.new(0.6, 0.6, 0.3),
					CFrame.new(p + Vector3.new(sx, 1.0, 0)),
					bandColors[(i + row + 2) % #bandColors + 1],
					Enum.Material.SmoothPlastic
				)
				Kit.Shape(ear, Enum.PartType.Ball)
			end
		end
	end
	local hbSign = Kit.Deco(
		m,
		"HeadbandSign",
		Vector3.new(12, 1.4, 0.2),
		CFrame.new(-178, rackY + 4.4, Z2 - 0.7),
		Color3.fromRGB(255, 120, 170)
	)
	Kit.Text(hbSign, "🎀 머리띠 쓰고 찍기 · TRY HEADBANDS", { Face = Enum.NormalId.Front, Light = true })
	prompt(m, Vector3.new(-178, y0 + 3, Z2 - 3), "Headband", 12)
	-- 사진 띠 벽 (머리띠 위)
	for i = 0, 13 do
		local strip = Kit.Deco(
			m,
			"PhotoStrip",
			Vector3.new(1.4, 3.6, 0.1),
			CFrame.new(-196 + i * 2.6, y0 + 11 + (i % 2) * 0.4, Z2 - 0.25)
				* CFrame.Angles(0, 0, math.rad((i % 3 - 1) * 6)),
			colors[i % #colors + 1]:Lerp(WHITE, 0.4),
			Enum.Material.SmoothPlastic
		)
		strip.CastShadow = false
	end
	-- 네온 SMILE (뒷벽 부스 위)
	local neon = Kit.Deco(
		m,
		"NeonSign",
		Vector3.new(0.2, 2, 14),
		CFrame.new(X1 + 0.2, y0 + 12.6, (Z1 + Z2) / 2),
		Color3.fromRGB(255, 120, 200),
		Enum.Material.Neon
	)
	Kit.Text(neon, "SMILE :)", { Face = Enum.NormalId.Right, TextColor = Kit.C.White, Light = true })
	-- 가운데 소품 테이블 + 대기 소파
	Kit.Shape(
		Kit.Part(
			m,
			"PropTable",
			Vector3.new(0.4, 6, 6),
			CFrame.new(-176, y0 + 3, 36) * CFrame.Angles(0, 0, math.rad(90)),
			WHITE,
			Enum.Material.Marble
		),
		Enum.PartType.Cylinder
	)
	Kit.Pillar(m, "PropTableLeg", 0.4, 2.8, Vector3.new(-176, y0, 36), DARK, Enum.Material.Metal, true)
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		local p = Vector3.new(-176 + math.cos(a) * 1.8, y0 + 3.5, 36 + math.sin(a) * 1.8)
		local prop = Kit.Deco(
			m,
			"Prop",
			Vector3.new(0.8, 0.8, 0.8),
			CFrame.new(p),
			bandColors[k + 1],
			Enum.Material.SmoothPlastic
		)
		Kit.Shape(prop, Enum.PartType.Ball)
	end
	for _, z in { 22, 50 } do
		Kit.Part(
			m,
			"Sofa",
			Vector3.new(3, 1.6, 8),
			CFrame.new(-158, y0 + 1, z),
			Color3.fromRGB(255, 200, 220),
			Enum.Material.Fabric
		)
		Kit.Part(
			m,
			"SofaBack",
			Vector3.new(1, 3, 8),
			CFrame.new(-156.8, y0 + 2.4, z),
			Color3.fromRGB(240, 160, 190),
			Enum.Material.Fabric
		)
		local s = Instance.new("Seat")
		s.Name = "Seat"
		s.Anchored = true
		s.Transparency = 1
		s.CanCollide = false
		s.Size = Vector3.new(2, 0.2, 2)
		s.CFrame = CFrame.lookAt(Vector3.new(-158.4, y0 + 1.9, z), Vector3.new(-170, y0 + 1.9, z))
		s.Parent = m
	end
	return m
end

return PhotoStudio
