--!strict
--[[
	Foods — 로범월드 먹거리 목록 (v7).

	가게(메뉴)마다 고를 수 있는 음식. 실제 모양은 ServerStorage.ParkAssets 의 메시 에셋(Asset)을
	손에 들 크기(Hold, 가장 긴 변 스터드)로 줄여 쓴다. Asset이 nil이면 SnackService가 Part로 만든다(츄러스·솜사탕·탕후루·풍선).
	간판의 기존 간식 Id(Park_Snack)는 그 간식이 대표인 메뉴로 연결된다 (Churros → Street 등).
]]

export type Food = {
	Id: string,
	Ko: string,
	En: string,
	Emoji: string,
	Asset: string?,
	Hold: number,
	Ko2: string, -- 짧은 한 줄 소개 (메뉴 카드)
	En2: string,
	Bites: number?, -- v10: 한 입 수 (기본 5, 0 = 먹는 게 아님: 풍선)
	Sound: string?, -- v10: "Slurp"(핥기·마시기) | "Crunch"(바삭) — 먹는 소리
}

export type Menu = {
	Id: string,
	Ko: string,
	En: string,
	Items: { string },
	Color: Color3,
}

local Foods = {}

Foods.List = {
	-- v13h: 메뉴 표시는 Strings에서 가져온다.
	{ Id = "Cocoa", Ko = "눈꽃 코코아", En = "Snow Cocoa", Emoji = "☕", Hold = 1.36, Ko2 = "바닐라 눈사람", En2 = "Vanilla snowman", Bites = 4, Sound = "Slurp" },
	{
		Id = "Churros",
		Ko = "츄러스",
		En = "Churros",
		Emoji = "🥖",
		Asset = nil, -- 메시 에셋의 텍스처가 안 실려서 Part로 (별모양 홈 + 설탕 + 줄무늬 종이)
		Hold = 1.9,
		Ko2 = "설탕 듬뿍, 바삭한 별모양",
		En2 = "Crispy star churro with sugar",
	},
	{
		Id = "Popcorn",
		Ko = "카라멜 팝콘",
		En = "Caramel Popcorn",
		Emoji = "🍿",
		Asset = "FoodPopcorn",
		Hold = 1.4,
		Ko2 = "줄 서면서 나눠먹기 딱",
		En2 = "Perfect to share in line",
	},
	{
		Id = "HotDog",
		Ko = "칠리 핫도그",
		En = "Chili Hot Dog",
		Emoji = "🌭",
		Asset = "FoodHotDog",
		Hold = 1.5,
		Ko2 = "든든한 한 손 간식",
		En2 = "A hearty one-hand snack",
	},
	{
		Id = "CottonCandy",
		Ko = "구름 솜사탕",
		En = "Cloud Cotton Candy",
		Emoji = "🍭",
		Asset = nil,
		Hold = 2.6,
		Ko2 = "분홍·보라 두 가지 맛",
		En2 = "Pink & lavender swirl",
		Bites = 5,
		Sound = "Slurp",
	},
	{
		Id = "Tanghulu",
		Ko = "딸기 탕후루",
		En = "Strawberry Tanghulu",
		Emoji = "🍓",
		Asset = nil,
		Hold = 2.2,
		Ko2 = "반짝반짝 설탕 코팅",
		En2 = "Glossy sugar-coated berries",
	},
	{
		Id = "IceCream",
		Ko = "소프트 아이스크림",
		En = "Soft Ice Cream",
		Emoji = "🍦",
		Asset = "FoodIceCream",
		Hold = 1.6,
		Ko2 = "녹기 전에 사진 먼저!",
		En2 = "Photo first, before it melts!",
		Bites = 6,
		Sound = "Slurp",
	},
	{
		Id = "Macaron",
		Ko = "파스텔 마카롱",
		En = "Pastel Macarons",
		Emoji = "🧁",
		Asset = "FoodMacaron",
		Hold = 1.4,
		Ko2 = "알록달록 네 가지 맛",
		En2 = "Four pastel flavors",
	},
	{
		Id = "Cupcake",
		Ko = "딸기 컵케이크",
		En = "Strawberry Cupcake",
		Emoji = "🧁",
		Asset = "FoodCupcake",
		Hold = 1.1,
		Ko2 = "생크림 위에 딸기 한 알",
		En2 = "Cream topped with a berry",
	},
	{
		Id = "Cake",
		Ko = "딸기 케이크 조각",
		En = "Strawberry Cake Slice",
		Emoji = "🍰",
		Asset = "FoodCake",
		Hold = 1.0,
		Ko2 = "분홍빛 생크림 케이크",
		En2 = "Pink cream layer cake",
	},
	{
		Id = "Pancake",
		Ko = "블루베리 팬케이크",
		En = "Blueberry Pancakes",
		Emoji = "🥞",
		Asset = "FoodWaffle",
		Hold = 1.6,
		Ko2 = "시럽 촉촉, 버터 한 조각",
		En2 = "Syrup, butter and berries",
	},
	{
		Id = "BubbleTea",
		Ko = "블루 버블티",
		En = "Blue Bubble Tea",
		Emoji = "🧋",
		Asset = "FoodBubbleTea",
		Hold = 1.6,
		Ko2 = "쫀득한 타피오카 펄",
		En2 = "Chewy tapioca pearls",
		Bites = 6,
		Sound = "Sip",
	},
	{
		Id = "Balloon",
		Ko = "풍선",
		En = "Balloon",
		Emoji = "🎈",
		Asset = nil,
		Hold = 6,
		Ko2 = "손목에 묶는 하트 풍선",
		En2 = "A balloon for your wrist",
		Bites = 0,
	},
} :: { Food }

Foods.Menus = {
	{
		Id = "Street",
		Ko = "길거리 간식",
		En = "Street Snacks",
		Items = { "Churros", "Popcorn", "HotDog" },
		Color = Color3.fromRGB(226, 70, 90),
	},
	{
		Id = "Sweets",
		Ko = "달콤 간식",
		En = "Sweets",
		Items = { "CottonCandy", "Tanghulu", "IceCream" },
		Color = Color3.fromRGB(240, 120, 190),
	},
	{
		Id = "Dessert",
		Ko = "디저트 카페",
		En = "Dessert Café",
		Items = { "IceCream", "Macaron", "Cupcake", "Cake" },
		Color = Color3.fromRGB(150, 130, 230),
	},
	{
		Id = "Cafe",
		Ko = "티 & 브런치",
		En = "Tea & Brunch",
		Items = { "Cocoa", "BubbleTea", "Pancake", "Macaron" },
		Color = Color3.fromRGB(90, 170, 200),
	},
	{
		Id = "Balloon",
		Ko = "풍선 가게",
		En = "Balloons",
		Items = { "Balloon" },
		Color = Color3.fromRGB(255, 90, 120),
	},
} :: { Menu }

-- 간판의 예전 간식 Id → 메뉴
Foods.CounterMenu = {
	Churros = "Street",
	CottonCandy = "Sweets",
	IceCream = "Dessert",
	BubbleTea = "Cafe",
	Balloon = "Balloon",
} :: { [string]: string }

local byId: { [string]: Food } = {}
for _, f in Foods.List do
	byId[f.Id] = f
end
local menuById: { [string]: Menu } = {}
for _, m in Foods.Menus do
	menuById[m.Id] = m
end

function Foods.Get(id: string): Food?
	return byId[id]
end

function Foods.GetMenu(id: string): Menu?
	return menuById[id]
end

-- 간판 Id(Park_Snack)로 메뉴 찾기
function Foods.MenuForCounter(snackId: string): Menu?
	local key = Foods.CounterMenu[snackId]
	return if key then menuById[key] else nil
end

function Foods.MenuHas(menu: Menu, foodId: string): boolean
	return table.find(menu.Items, foodId) ~= nil
end

return Foods
