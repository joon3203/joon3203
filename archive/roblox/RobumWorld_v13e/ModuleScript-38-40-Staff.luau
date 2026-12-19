--!strict
--[[
	Staff — 다람쥐 크루 (v7). 로범월드 오리지널 직원 캐릭터 (다람쥐 귀·꼬리 + 크루 유니폼 + 이름표).
	곳곳에 서서 짧고 귀엽게 안내한다. 서버(StaffService)가 R15 모형을 세우고, 클라이언트(StaffClient)가 말풍선을 띄운다.
	  - 가까이 가면 가끔 혼잣말 (Idle 줄 중 하나)
	  - [말 걸기] 누르면 손 흔들고 안내 줄을 차례로
	위치: Pos(바닥 높이는 서버가 아래로 쏴서 맞춤), Facing(보는 방향). Near = "Wardrobe"면 교복 대여점 입구 옆에 자동 배치.
	외부 에셋: 카탈로그 공개 액세서리 Squirrel Ears 9605385206 / Squirrel Tail 9605389273 (같은 제작자 세트), 무료 머리(로블록스 제작).
]]

export type Line = { Ko: string, En: string }

export type Crew = {
	Id: string,
	Ko: string,
	En: string,
	Pos: Vector3,
	Facing: Vector3,
	Near: string?,
	Hair: number,
	Uniform: string, -- Looks.Uniforms Id
	Lines: { Line },
}

local Staff = {}

Staff.Ears = 9605385206
Staff.Tail = 9605389273
Staff.Skin = Color3.fromRGB(255, 226, 206)

local function L(ko: string, en: string): Line
	return { Ko = ko, En = en }
end

Staff.List = {
	{
		Id = "coco",
		Ko = "코코",
		En = "Coco",
		Pos = Vector3.new(7, 0, 284),
		Facing = Vector3.new(0, 0, 1),
		Hair = 451220849,
		Uniform = "red_blazer",
		Lines = {
			L("어서와요! 로범월드예요 🐿️", "Welcome to Robum World! 🐿️"),
			L("교복 갈아입고 놀아요~", "Change into a uniform and play~"),
			L("줄 서서 타는 놀이기구가 8개!", "8 rides — just get in line!"),
			L("전 세계 친구들이 와 있어요 🌏", "Friends from all over the world! 🌏"),
		},
	},
	{
		Id = "momo",
		Ko = "모모",
		En = "Momo",
		Pos = Vector3.new(-157, 0, 141), -- v10: 회전목마가 정문 쪽 남서 광장으로 옮겨짐
		Facing = Vector3.new(0, 0, 1),
		Hair = 62724852,
		Uniform = "cream_vest",
		Lines = {
			L("회전목마는 사진 맛집이에요 📸", "The carousel is THE photo spot 📸"),
			L("말 타고 돌면 꼭 손 흔들기!", "Wave while you ride!"),
			L("앞쪽 하트 스폿에서 찰칵~", "Snap a photo at the heart spot~"),
		},
	},
	{
		Id = "dotori",
		Ko = "도토리",
		En = "Dotori",
		Pos = Vector3.new(-103, 0, 72),
		Facing = Vector3.new(1, 0, 0),
		Hair = 376548738,
		Uniform = "red_blazer",
		Lines = {
			L("츄러스는 설탕 듬뿍이 진리!", "Churros = extra sugar!"),
			L("간식은 공짜예요, 골라봐요 🍿", "Snacks are free — pick one 🍿"),
			L("들고 클릭하면 냠냠 💗", "Hold it and click to munch 💗"),
		},
	},
	{
		Id = "bori",
		Ko = "보리",
		En = "Bori",
		Pos = Vector3.new(104, 0, 72),
		Facing = Vector3.new(-1, 0, 0),
		Hair = 63690008,
		Uniform = "cream_vest",
		Lines = {
			L("솜사탕 들고 사진 찍어봐요 🍭", "Take a pic with cotton candy 🍭"),
			L("탕후루 반짝반짝 예쁘죠?", "Isn't the tanghulu so shiny?"),
			L("친구 거도 하나 챙겨줘요~", "Grab one for your friend too~"),
		},
	},
	{
		Id = "hodu",
		Ko = "호두",
		En = "Hodu",
		Pos = Vector3.new(13, 0, -52), -- v10: 해적선 360이 1F 북쪽 가운데로
		Facing = Vector3.new(0, 0, 1),
		Hair = 376548738,
		Uniform = "red_blazer",
		Lines = {
			L("해적선 360 줄은 여기예요 🏴‍☠️", "Galleon 360 line starts here 🏴‍☠️"),
			L(
				"진짜로 한 바퀴 돌아요! 무서우면 '내리기' 버튼",
				"It really loops! Scared? Hit 'Leave'"
			),
			L("금색 줄은 ⚡패스트 레인!", "The gold lane is ⚡Fast Lane!"),
		},
	},
	{
		Id = "bamtol",
		Ko = "밤톨",
		En = "Bamtol",
		Pos = Vector3.new(0, 0, 0),
		Facing = Vector3.new(0, 0, -1),
		Near = "Wardrobe",
		Hair = 451220849,
		Uniform = "cream_vest",
		Lines = {
			L("교복은 전부 무료예요 👔", "All uniforms are free 👔"),
			L("머리띠까지 하면 완벽!", "Add a headband — perfect!"),
			L("👑 특별 교복은 입어보기도 돼요", "👑 You can try on special ones too"),
		},
	},
	{
		Id = "kuki",
		Ko = "쿠키",
		En = "Kuki",
		Pos = Vector3.new(66, 0, 160),
		Facing = Vector3.new(0, 0, -1),
		Hair = 62724852,
		Uniform = "red_blazer",
		Lines = {
			L("응원 덕분에 매일 업데이트해요 💛", "Your support keeps updates coming 💛"),
			L("후원자 이름은 여기 반짝반짝 ✨", "Supporters shine on this board ✨"),
			L("새 놀이기구 만드는 중이에요!", "New rides are on the way!"),
		},
	},
} :: { Crew }

return Staff
