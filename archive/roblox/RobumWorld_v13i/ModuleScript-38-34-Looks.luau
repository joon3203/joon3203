--!strict
--[[
	Looks — 교복 대여점 / 머리띠 가게 목록.

	교복 = 클래식 Shirt + Pants 카탈로그 에셋. 머리띠 = 모자/머리 액세서리 카탈로그 에셋.
	게임 안에서 HumanoidDescription으로 "입혀 보는" 것은 소유하지 않아도 된다 (Brookhaven 등과 같은 방식).
	"아바타용 구매" 버튼은 MarketplaceService:PromptPurchase → 로블록스 정상 구매 (게임은 판매 수수료를 받음).

	ID 출처: catalog.roblox.com 검색 API (2026-12-01), 썸네일을 직접 보고 고름.
	실존 IP(아이돌·애니·디즈니 캐릭터) 이름이 붙은 상품은 뺐다.
	카탈로그 상품은 제작자가 내리면 사라질 수 있다 → 적용 실패해도 게임은 멈추지 않는다 (WardrobeService).
]]

export type Uniform = {
	Id: string,
	Ko: string,
	En: string,
	Shirt: number,
	Pants: number,
	Accent: Color3, -- 카드 색
	Premium: boolean?, -- true면 게임패스 PremiumUniforms 필요
}

export type Headband = {
	Id: string,
	Ko: string,
	En: string,
	Asset: number,
	Accent: Color3,
	Glow: boolean?, -- 밤에 빛나는 효과 (E4)
}

local Looks = {}

Looks.Uniforms = {
	{
		Id = "navy_blazer",
		Ko = "남색 블레이저",
		En = "Navy Blazer",
		Shirt = 7382556340,
		Pants = 7201362780,
		Accent = Color3.fromRGB(52, 66, 122),
	},
	{
		Id = "black_blazer",
		Ko = "블랙 블레이저",
		En = "Black Blazer",
		Shirt = 10703033501,
		Pants = 6678278989,
		Accent = Color3.fromRGB(40, 40, 48),
	},
	{
		Id = "redtie_skirt",
		Ko = "빨간 넥타이 교복",
		En = "Red Tie Uniform",
		Shirt = 11796993899,
		Pants = 6186468598,
		Accent = Color3.fromRGB(170, 46, 56),
	},
	{
		Id = "brown_blazer",
		Ko = "브라운 블레이저",
		En = "Brown Blazer",
		Shirt = 11176679401,
		Pants = 7806405535,
		Accent = Color3.fromRGB(140, 98, 62),
	},
	{
		Id = "red_blazer",
		Ko = "와인 블레이저",
		En = "Wine Blazer",
		Shirt = 7297535863,
		Pants = 9086920043,
		Accent = Color3.fromRGB(128, 30, 44),
	},
	{
		Id = "cream_vest",
		Ko = "크림 니트조끼",
		En = "Cream Knit Vest",
		Shirt = 7050266026,
		Pants = 7050268950,
		Accent = Color3.fromRGB(226, 206, 160),
	},
	{
		Id = "black_vest",
		Ko = "블랙 니트조끼",
		En = "Black Knit Vest",
		Shirt = 6690756336,
		Pants = 7201362780,
		Accent = Color3.fromRGB(60, 60, 66),
	},
	{
		Id = "summer",
		Ko = "하복",
		En = "Summer Uniform",
		Shirt = 9617007337,
		Pants = 7201362780,
		Accent = Color3.fromRGB(150, 196, 236),
	},
	{
		Id = "sailor",
		Ko = "세일러",
		En = "Sailor",
		Shirt = 7396596876,
		Pants = 6441557001,
		Accent = Color3.fromRGB(40, 54, 100),
	},
	{
		Id = "pink_sailor",
		Ko = "핑크 세일러",
		En = "Pink Sailor",
		Shirt = 5603970812,
		Pants = 7298760322,
		Accent = Color3.fromRGB(240, 160, 180),
	},
	{
		Id = "cardigan",
		Ko = "회색 가디건",
		En = "Gray Cardigan",
		Shirt = 9885851213,
		Pants = 9891294616,
		Accent = Color3.fromRGB(150, 150, 160),
	},
	{
		Id = "gym",
		Ko = "체육복",
		En = "Gym Uniform",
		Shirt = 96961006569467,
		Pants = 1727179914,
		Accent = Color3.fromRGB(46, 70, 150),
	},
	-- 특별 교복 (게임패스 PremiumUniforms). 2026-12-04 카탈로그에서 고름, IP 이름 상품 제외
	{
		Id = "royal_white",
		Ko = "로열 화이트",
		En = "Royal White",
		Shirt = 131358541754773,
		Pants = 81406838897159,
		Accent = Color3.fromRGB(240, 220, 160),
		Premium = true,
	},
	{
		Id = "royal_red",
		Ko = "로열 레드",
		En = "Royal Red",
		Shirt = 91461955289900,
		Pants = 5535034894,
		Accent = Color3.fromRGB(200, 50, 60),
		Premium = true,
	},
	{
		Id = "black_gold",
		Ko = "블랙 골드",
		En = "Black Gold",
		Shirt = 128220856949875,
		Pants = 12069475504,
		Accent = Color3.fromRGB(190, 150, 70),
		Premium = true,
	},
	{
		Id = "gentle_vest",
		Ko = "젠틀 베스트",
		En = "Gentle Vest",
		Shirt = 15363652305,
		Pants = 12069475504,
		Accent = Color3.fromRGB(60, 60, 70),
		Premium = true,
	},
	{
		Id = "academy_black",
		Ko = "아카데미 블랙",
		En = "Academy Black",
		Shirt = 124231862672049,
		Pants = 6464461898,
		Accent = Color3.fromRGB(80, 70, 90),
		Premium = true,
	},
	{
		Id = "violet_knight",
		Ko = "바이올렛 나이트",
		En = "Violet Knight",
		Shirt = 4859093526,
		Pants = 11641716291,
		Accent = Color3.fromRGB(150, 80, 230),
		Premium = true,
	},
} :: { Uniform }

Looks.Headbands = {
	{
		Id = "cat_pink",
		Ko = "핑크 고양이",
		En = "Pink Cat",
		Asset = 16619846209,
		Accent = Color3.fromRGB(246, 190, 210),
	},
	{
		Id = "cat_white",
		Ko = "하얀 고양이",
		En = "White Cat",
		Asset = 77269208461644,
		Accent = Color3.fromRGB(235, 235, 240),
	},
	{
		Id = "bunny_pink",
		Ko = "핑크 토끼",
		En = "Pink Bunny",
		Asset = 16884894133,
		Accent = Color3.fromRGB(246, 180, 200),
	},
	{
		Id = "bunny_white",
		Ko = "하얀 토끼",
		En = "White Bunny",
		Asset = 17843131783,
		Accent = Color3.fromRGB(240, 240, 244),
	},
	{
		Id = "bear_pink",
		Ko = "핑크 곰돌이",
		En = "Pink Bear",
		Asset = 7961474839,
		Accent = Color3.fromRGB(240, 186, 196),
	},
	{
		Id = "bear_black",
		Ko = "블랙 곰돌이",
		En = "Black Bear",
		Asset = 12851543144,
		Accent = Color3.fromRGB(50, 50, 56),
	},
	{
		Id = "bow_mint",
		Ko = "민트 리본",
		En = "Mint Bow",
		Asset = 7961080389,
		Accent = Color3.fromRGB(150, 226, 210),
	},
	{
		Id = "bow_pink",
		Ko = "레이스 리본",
		En = "Lace Bow",
		Asset = 74538169579067,
		Accent = Color3.fromRGB(250, 200, 220),
	},
	{
		Id = "pearl",
		Ko = "진주 리본",
		En = "Pearl Ribbon",
		Asset = 15813823988,
		Accent = Color3.fromRGB(250, 230, 236),
	},
	{
		Id = "red_ribbon",
		Ko = "빨간 리본끈",
		En = "Red Ribbons",
		Asset = 14031006032,
		Accent = Color3.fromRGB(160, 30, 40),
	},
	{
		Id = "devil_pink",
		Ko = "핑크 악마뿔",
		En = "Pink Horns",
		Asset = 10151113645,
		Accent = Color3.fromRGB(230, 110, 150),
	},
	{
		Id = "devil_spiky",
		Ko = "가시 악마뿔",
		En = "Spiky Horns",
		Asset = 7485846887,
		Accent = Color3.fromRGB(60, 60, 64),
	},
	{
		Id = "stars",
		Ko = "보라 별",
		En = "Purple Stars",
		Asset = 5270565571,
		Accent = Color3.fromRGB(140, 90, 220),
		Glow = true,
	},
	{
		Id = "gold_star",
		Ko = "금빛 별",
		En = "Golden Stars",
		Asset = 14974794879,
		Accent = Color3.fromRGB(220, 180, 90),
		Glow = true,
	},
	{
		Id = "frog_spring",
		Ko = "개구리 스프링",
		En = "Frog Springs",
		Asset = 6475633177,
		Accent = Color3.fromRGB(130, 200, 110),
	},
	{ Id = "frog", Ko = "개구리", En = "Frog", Asset = 6717151885, Accent = Color3.fromRGB(110, 180, 90) },
	{ Id = "fox", Ko = "여우 귀", En = "Fox Ears", Asset = 13885116019, Accent = Color3.fromRGB(220, 90, 50) },
	{ Id = "wolf", Ko = "늑대 귀", En = "Wolf Ears", Asset = 10006375284, Accent = Color3.fromRGB(80, 80, 90) },
} :: { Headband }

local uniformById: { [string]: Uniform } = {}
for _, u in Looks.Uniforms do
	uniformById[u.Id] = u
end
local headbandById: { [string]: Headband } = {}
for _, h in Looks.Headbands do
	headbandById[h.Id] = h
end

function Looks.GetUniform(id: string): Uniform?
	return uniformById[id]
end

function Looks.GetHeadband(id: string): Headband?
	return headbandById[id]
end

return Looks
