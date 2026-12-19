--!strict
--[[
	PhotoSpots — 크리스마스 포토존 (v11, 2026-12-05).

	  PhotoSpots.Build(parent, base, theme)  base = 바닥 기준 CFrame, 정면(LookVector) = 카메라가 있는 쪽
	    서는 자리: base 위치 (바닥 하트 표시), 배경 세트: 뒤쪽(+Z), 카메라: 앞으로 15스터드
	    프롬프트 "Photo" → VenueClient 카운트다운 촬영 → PhotoAlbum에 진짜 사진 저장
	  테마: "Frame"(금 액자 + 트리 + 선물), "Sleigh"(빨간 썰매 + 순록 2), "Snowman"(눈사람 + 눈송이),
	        "Heart"(전구 하트 아치), "Gift"(커다란 선물 상자 + 리본 아치)
	  모두 충돌 없음 (길막 X), 프롬프트 Attribute Park_PhotoName = 앨범에 남는 장소 이름.
]]

local Kit = require(script.Parent.Kit)
local Christmas = require(script.Parent.Christmas)

local PhotoSpots = {}

local RED = Color3.fromRGB(200, 28, 44)
local GREEN = Color3.fromRGB(26, 104, 58)
local GOLD = Color3.fromRGB(255, 206, 86)
local WHITE = Color3.fromRGB(255, 252, 246)
local WARM = Color3.fromRGB(255, 226, 150)

PhotoSpots.Themes = { "Frame", "Sleigh", "Snowman", "Heart", "Gift" }
local NAMES: { [string]: string } = {
	Frame = "메리 크리스마스 액자",
	Sleigh = "산타 썰매",
	Snowman = "눈사람 친구",
	Heart = "반짝 하트 아치",
	Gift = "커다란 선물상자",
}

local function ball(parent: Instance, d: number, cf: CFrame, color: Color3, mat: Enum.Material?)
	local b = Kit.Shape(Kit.Deco(parent, "Ball", Vector3.one * d, cf, color, mat), Enum.PartType.Ball)
	b.CastShadow = false
	return b
end

local function bulbLine(parent: Instance, a: Vector3, b: Vector3, n: number)
	for k = 0, n do
		local p = a:Lerp(b, k / n)
		ball(parent, 0.4, CFrame.new(p), if k % 2 == 0 then WARM else WHITE, Enum.Material.Neon)
	end
end

local function frame(m: Model, base: CFrame)
	local back = base * CFrame.new(0, 0, 4)
	-- 금 액자 (가로 14, 세로 10) + 안쪽 짙은 초록 판 + 글씨
	local w, h = 14, 10
	Kit.Deco(m, "FrameBoard", Vector3.new(w, h, 0.3), back * CFrame.new(0, h / 2 + 1, 0.2), GREEN, Enum.Material.Fabric)
	for _, e in
		{
			{ 0, h + 1, w + 1.2, 0.9 },
			{ 0, 1, w + 1.2, 0.9 },
			{ -w / 2 - 0.15, h / 2 + 1, 0.9, h + 1.2 },
			{ w / 2 + 0.15, h / 2 + 1, 0.9, h + 1.2 },
		}
	do
		Kit.Deco(
			m,
			"FrameGold",
			Vector3.new(e[3], e[4], 0.6),
			back * CFrame.new(e[1], e[2], 0),
			GOLD,
			Enum.Material.Metal
		)
	end
	bulbLine(
		m,
		(back * CFrame.new(-w / 2, h + 1.6, -0.4)).Position,
		(back * CFrame.new(w / 2, h + 1.6, -0.4)).Position,
		18
	)
	local sign = Kit.Deco(
		m,
		"FrameSign",
		Vector3.new(10, 1.8, 0.1),
		back * CFrame.new(0, h - 0.4, -0.05),
		GREEN,
		Enum.Material.SmoothPlastic
	)
	sign.Transparency = 1
	Kit.Text(sign, "Merry Christmas · 로범월드", { Face = Enum.NormalId.Front, TextColor = GOLD, Light = true })
	Christmas.Tree(m, (back * CFrame.new(-w / 2 - 3, 0, 0)).Position, 11)
	Christmas.Tree(m, (back * CFrame.new(w / 2 + 3, 0, 0)).Position, 9)
end

local function sleigh(m: Model, base: CFrame)
	local back = base * CFrame.new(0, 0, 5)
	-- 썰매 몸통 (빨강) + 금 테 + 활주부(곡선 대신 기울인 막대)
	Kit.Deco(m, "SleighBody", Vector3.new(8, 3, 4.4), back * CFrame.new(0, 2.6, 0), RED, Enum.Material.SmoothPlastic)
	Kit.Deco(
		m,
		"SleighBack",
		Vector3.new(1, 4.4, 4.4),
		back * CFrame.new(3.6, 4.2, 0),
		RED,
		Enum.Material.SmoothPlastic
	)
	Kit.Deco(m, "SleighTrim", Vector3.new(8.2, 0.4, 4.6), back * CFrame.new(0, 4.1, 0), GOLD, Enum.Material.Metal)
	for _, z in { -1.9, 1.9 } do
		Kit.Deco(
			m,
			"SleighRunner",
			Vector3.new(9.5, 0.35, 0.35),
			back * CFrame.new(-0.4, 0.4, z),
			GOLD,
			Enum.Material.Metal
		)
		Kit.Rod(
			m,
			"SleighCurl",
			(back * CFrame.new(-5, 0.4, z)).Position,
			(back * CFrame.new(-5.6, 2, z)).Position,
			0.18,
			GOLD
		)
	end
	-- 선물 자루
	ball(m, 2.8, back * CFrame.new(2.2, 5, 0), Color3.fromRGB(150, 90, 50), Enum.Material.Fabric)
	-- 순록 2마리 (몸통 + 다리 + 머리 + 뿔 + 빨간 코)
	for k, x in { -9, -14 } do
		local r = back * CFrame.new(x, 0, if k == 1 then -1.2 else 1.2)
		local brown = Color3.fromRGB(150, 100, 60)
		Kit.Deco(m, "DeerBody", Vector3.new(3.6, 1.8, 1.6), r * CFrame.new(0, 3, 0), brown, Enum.Material.Fabric)
		for _, lp in { { -1.3, -0.5 }, { -1.3, 0.5 }, { 1.3, -0.5 }, { 1.3, 0.5 } } do
			Kit.Deco(
				m,
				"DeerLeg",
				Vector3.new(0.4, 2.2, 0.4),
				r * CFrame.new(lp[1], 1.1, lp[2]),
				brown,
				Enum.Material.Fabric
			)
		end
		Kit.Deco(
			m,
			"DeerNeck",
			Vector3.new(0.7, 1.6, 0.7),
			r * CFrame.new(-1.8, 4.1, 0) * CFrame.Angles(0, 0, math.rad(-25)),
			brown,
			Enum.Material.Fabric
		)
		ball(m, 1.3, r * CFrame.new(-2.4, 5, 0), brown, Enum.Material.Fabric)
		ball(
			m,
			0.42,
			r * CFrame.new(-3.05, 4.9, 0),
			if k == 1 then RED else Color3.fromRGB(40, 30, 30),
			if k == 1 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		)
		for _, z in { -0.4, 0.4 } do
			Kit.Rod(
				m,
				"Antler",
				(r * CFrame.new(-2.3, 5.6, z)).Position,
				(r * CFrame.new(-2, 6.8, z * 2.4)).Position,
				0.1,
				Color3.fromRGB(230, 210, 170)
			)
		end
	end
	bulbLine(m, (back * CFrame.new(-16, 4, 0)).Position, (back * CFrame.new(-4, 4, 0)).Position, 14)
end

local function snowmanBody(m: Model, back: CFrame)
	ball(m, 6, back * CFrame.new(0, 3, 0), WHITE, Enum.Material.Snow)
	ball(m, 4.4, back * CFrame.new(0, 7.4, 0), WHITE, Enum.Material.Snow)
	ball(m, 3.2, back * CFrame.new(0, 10.6, 0), WHITE, Enum.Material.Snow)
	for _, y in { 6.6, 7.6, 8.6 } do
		ball(m, 0.4, back * CFrame.new(0, y, -2.1), Color3.fromRGB(30, 30, 34), Enum.Material.SmoothPlastic)
	end
	for _, x in { -0.55, 0.55 } do
		ball(m, 0.35, back * CFrame.new(x, 11, -1.45), Color3.fromRGB(30, 30, 34), Enum.Material.SmoothPlastic)
	end
	Kit.Rod(
		m,
		"CarrotNose",
		(back * CFrame.new(0, 10.6, -1.5)).Position,
		(back * CFrame.new(0, 10.5, -2.8)).Position,
		0.22,
		Color3.fromRGB(255, 130, 30)
	)
	Kit.Deco(m, "Scarf", Vector3.new(3.6, 0.7, 3.6), back * CFrame.new(0, 9.2, 0), RED, Enum.Material.Fabric)
	Kit.Deco(m, "ScarfTail", Vector3.new(0.8, 2.2, 0.3), back * CFrame.new(0.9, 8.2, -1.7), RED, Enum.Material.Fabric)
	Kit.Shape(
		Kit.Deco(
			m,
			"HatBrim",
			Vector3.new(0.3, 3.4, 3.4),
			back * CFrame.new(0, 12.1, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(30, 30, 34)
		),
		Enum.PartType.Cylinder
	)
	Kit.Shape(
		Kit.Deco(
			m,
			"HatTop",
			Vector3.new(2.2, 2.2, 2.2),
			back * CFrame.new(0, 13.3, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(30, 30, 34)
		),
		Enum.PartType.Cylinder
	)
	for _, side in { -1, 1 } do
		Kit.Rod(
			m,
			"StickArm",
			(back * CFrame.new(side * 2, 7.6, 0)).Position,
			(back * CFrame.new(side * 4.6, 9.4, 0)).Position,
			0.15,
			Color3.fromRGB(110, 70, 40)
		)
	end
end

local function snowman(m: Model, base: CFrame)
	local back = base * CFrame.new(-4, 0, 4)
	-- v11: 고퀄 눈사람 모델 (사진 찍는 쪽 = 칸 앞을 보게 돌림), 없으면 부품으로
	local hd = Christmas.PlaceHD(m, "SnowmanHD", back * CFrame.Angles(0, math.pi, 0), 13)
	if hd then
		hd.Name = "SnowmanHD"
		Christmas.PlaceHD(m, "SnowmanHD", base * CFrame.new(-9.5, 0, 6) * CFrame.Angles(0, math.pi * 0.85, 0), 7)
	else
		snowmanBody(m, back)
	end
	-- 큰 눈송이 장식 2개
	for _, x in { 5, 9 } do
		local c = base * CFrame.new(x, 7 + (x - 5) * 0.6, 5)
		for k = 0, 2 do
			Kit.Deco(
				m,
				"Flake",
				Vector3.new(0.3, 4, 0.3),
				c * CFrame.Angles(0, 0, k * math.pi / 3),
				Color3.fromRGB(200, 230, 255),
				Enum.Material.Neon
			)
		end
	end
end

local function heart(m: Model, base: CFrame)
	-- 전구로 그린 하트 아치 (높이 12)
	local back = base * CFrame.new(0, 0, 2.5)
	local n = 46
	for k = 0, n - 1 do
		local t = k / n * math.pi * 2
		local x = 16 * math.sin(t) ^ 3
		local y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
		ball(
			m,
			0.6,
			back * CFrame.new(x * 0.4, 6.5 + y * 0.4, 0),
			if k % 2 == 0 then Color3.fromRGB(255, 90, 130) else WARM,
			Enum.Material.Neon
		)
	end
	for _, x in { -6.8, 6.8 } do
		Kit.Rod(
			m,
			"HeartPost",
			(back * CFrame.new(x, 0, 0)).Position,
			(back * CFrame.new(x * 0.9, 6, 0)).Position,
			0.2,
			GOLD
		)
	end
	Christmas.Wreath(m, back * CFrame.new(0, 12.4, -0.2), 1.4)
end

local function giant(m: Model, base: CFrame)
	local back = base * CFrame.new(0, 0, 6)
	local s = Vector3.new(9, 7, 7)
	Kit.Deco(
		m,
		"GiantGift",
		s,
		back * CFrame.new(0, s.Y / 2, 0),
		Color3.fromRGB(60, 120, 210),
		Enum.Material.SmoothPlastic
	)
	Kit.Deco(
		m,
		"GiantRibbon",
		Vector3.new(s.X + 0.1, s.Y + 0.1, 1.2),
		back * CFrame.new(0, s.Y / 2, 0),
		GOLD,
		Enum.Material.Fabric
	)
	Kit.Deco(
		m,
		"GiantRibbon",
		Vector3.new(1.2, s.Y + 0.1, s.Z + 0.1),
		back * CFrame.new(0, s.Y / 2, 0),
		GOLD,
		Enum.Material.Fabric
	)
	-- 뚜껑 살짝 열림 + 리본 고리
	Kit.Deco(
		m,
		"GiantLid",
		Vector3.new(s.X + 0.6, 1, s.Z + 0.6),
		back * CFrame.new(0, s.Y + 0.9, 0.6) * CFrame.Angles(math.rad(-14), 0, 0),
		Color3.fromRGB(50, 105, 190),
		Enum.Material.SmoothPlastic
	)
	for _, x in { -1.6, 1.6 } do
		ball(m, 2.2, back * CFrame.new(x, s.Y + 2.4, 0), GOLD, Enum.Material.Fabric)
	end
	-- 앞쪽 리본 아치 (서는 자리 위)
	for k = 0, 12 do
		local a = k / 12 * math.pi
		ball(
			m,
			0.7,
			base * CFrame.new(math.cos(a) * 5, 0.5 + math.sin(a) * 8, 0.5),
			if k % 2 == 0 then RED else WHITE,
			Enum.Material.SmoothPlastic
		)
	end
	for _, x in { -5, 5 } do
		Christmas.CandyCane(m, (base * CFrame.new(x, 0, 0.5)).Position, 5, Vector3.new(-math.sign(x), 0, 0))
	end
end

local BUILD: { [string]: (Model, CFrame) -> () } = {
	Frame = frame,
	Sleigh = sleigh,
	Snowman = snowman,
	Heart = heart,
	Gift = giant,
}

function PhotoSpots.Build(parent: Instance, base: CFrame, theme: string): Model
	local m = Kit.Model(parent, "PhotoSpot_" .. theme, true)
	BUILD[theme](m, base)
	-- 바닥 하트 표시 + 안내판
	local mark = Kit.Shape(
		Kit.Deco(
			m,
			"PhotoMark",
			Vector3.new(0.08, 4.6, 4.6),
			base * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(255, 120, 170),
			Enum.Material.Neon
		),
		Enum.PartType.Cylinder
	)
	mark.Transparency = 0.45
	local board = Kit.Deco(
		m,
		"PhotoBoard",
		Vector3.new(4.6, 1.6, 0.2),
		base * CFrame.new(5, 2.4, -1) * CFrame.Angles(0, math.pi, 0),
		Color3.fromRGB(255, 120, 170),
		Enum.Material.SmoothPlastic
	)
	Kit.Text(board, "📸 PHOTO SPOT", { Face = Enum.NormalId.Front, Light = true })
	Kit.Text(board, "📸 PHOTO SPOT", { Face = Enum.NormalId.Back, Light = true })
	Kit.Rod(
		m,
		"PhotoBoardPost",
		(base * CFrame.new(5, 0, -1)).Position,
		(base * CFrame.new(5, 1.6, -1)).Position,
		0.12,
		GOLD
	)
	local stand = (base * CFrame.new(0, 3, 0)).Position
	local anchor = Kit.Invisible(m, "PhotoAnchor", Vector3.one, CFrame.new(stand))
	anchor.CanCollide = false
	anchor:SetAttribute("Park_PhotoStand", stand)
	anchor:SetAttribute("Park_PhotoCam", (base * CFrame.new(0, 3.6, -15)).Position)
	anchor:SetAttribute("Park_PhotoName", NAMES[theme])
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Photo"
	p.HoldDuration = 0
	p.MaxActivationDistance = 8
	p.RequiresLineOfSight = false
	p:SetAttribute("Park_Prompt", "Photo")
	p.Parent = anchor
	return m
end

return PhotoSpots
