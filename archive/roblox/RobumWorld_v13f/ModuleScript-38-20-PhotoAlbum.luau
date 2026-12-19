--!strict
--[[
	PhotoAlbum — 포토존 사진첩 (v11, 2026-12-05). 핸드폰 📷 앨범 앱으로 연다.

	  찰칵(포토존 카운트다운) → CaptureService로 진짜 화면 사진을 찍어 앨범에 넣는다.
	    - 이번 접속 동안: 찍은 사진 그대로 보기 (크게 보기, 넘기기)
	    - "기기에 저장": 로블록스 캡처 갤러리에 저장 (CaptureService:PromptSaveCapturesToGallery, 플레이어가 허락 창에서 확인)
	  로블록스는 게임 안에서 찍은 사진 파일을 서버에 오래 보관할 수 없다 (사진 Id가 이번 접속에서만 유효).
	  그래서 사진마다 "추억 카드"(장소·날짜·같이 찍힌 사람)를 저장 데이터(Game.Album, 최대 40장)에 남겨
	  다음 접속에도 앨범에 남는다 (사진 자리에는 같이 찍힌 사람들 얼굴 + 장소 이름).
]]

local CaptureService = game:GetService("CaptureService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local PhotoAlbum = {}

type Shot = { image: string?, spot: string, time: number, people: { number } }

local session: { Shot } = {}
local gui: ScreenGui? = nil
local grid: ScrollingFrame = nil :: any
local viewer: Frame = nil :: any
local viewImage: ImageLabel = nil :: any
local viewCaption: TextLabel = nil :: any
local viewSave: TextButton = nil :: any
local viewIndex = 0
local cards: { Shot } = {}

local function dateText(t: number): string
	return os.date("%Y.%m.%d %H:%M", t) :: string
end

local function headshot(userId: number): string
	local ok, url = pcall(function()
		return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
	end)
	return if ok then url else ""
end

local function allShots(): { Shot }
	-- 이번 접속 사진(진짜 이미지) 먼저, 그다음 예전 추억 카드
	local list: { Shot } = {}
	for i = #session, 1, -1 do
		table.insert(list, session[i])
	end
	local seen: { [number]: boolean } = {}
	for _, s in session do
		seen[s.time] = true
	end
	for i = #cards, 1, -1 do
		if not seen[cards[i].time] then
			table.insert(list, cards[i])
		end
	end
	return list
end

local function showViewer(index: number)
	local list = allShots()
	local s = list[index]
	if not s then
		viewer.Visible = false
		return
	end
	viewIndex = index
	viewer.Visible = true
	if s.image then
		viewImage.Image = s.image
	elseif s.people[1] then
		viewImage.Image = headshot(s.people[1])
	else
		viewImage.Image = ""
	end
	viewCaption.Text = string.format("📍 %s  ·  %s  ·  %d / %d", s.spot, dateText(s.time), index, #list)
	viewSave.Visible = s.image ~= nil
end

local function refresh()
	if not grid then
		return
	end
	for _, c in grid:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local list = allShots()
	if #list == 0 then
		Ui.Text(grid, Text.Format("Album_Empty"), UDim2.new(1, 0, 0, 60), UDim2.fromOffset(0, 40), {
			Color = Ui.Colors.InkDim,
		})
		return
	end
	for i, s in list do
		local card = Instance.new("ImageButton")
		card.Size = UDim2.fromOffset(150, 120)
		card.BackgroundColor3 = Color3.fromRGB(255, 250, 244)
		card.ScaleType = Enum.ScaleType.Crop
		card.LayoutOrder = i
		card.Parent = grid
		Ui.Corner(card, 0, 10)
		Ui.Stroke(card, Color3.fromRGB(230, 200, 150), 3)
		if s.image then
			card.Image = s.image
		else
			-- 추억 카드: 같이 찍힌 사람 얼굴
			card.Image = ""
			for k, uid in s.people do
				if k > 3 then
					break
				end
				local face = Instance.new("ImageLabel")
				face.Size = UDim2.fromOffset(44, 44)
				face.Position = UDim2.fromOffset(8 + (k - 1) * 46, 20)
				face.BackgroundTransparency = 1
				face.Image = headshot(uid)
				face.Parent = card
			end
		end
		local tag = Ui.Frame(card, UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 1, -26), Color3.fromRGB(40, 30, 50), 0.35)
		Ui.Text(
			tag,
			(if s.image then "📸 " else "💌 ") .. s.spot,
			UDim2.new(1, -8, 1, -6),
			UDim2.fromOffset(4, 3),
			{
				Color = Color3.new(1, 1, 1),
				Font = Ui.FontBold,
			}
		)
		card.Activated:Connect(function()
			showViewer(i)
		end)
	end
end

local function build()
	local screen = Ui.ScreenGui("ParkAlbum", 31)
	screen.Enabled = false
	gui = screen
	local _, body = Ui.Window(screen, Text.Format("Album_Title"), UDim2.fromOffset(700, 520), function()
		screen.Enabled = false
	end)
	Ui.Text(body, Text.Format("Album_Help"), UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 0), {
		Color = Ui.Colors.InkDim,
		Align = Enum.TextXAlignment.Left,
	})
	local g = Instance.new("ScrollingFrame")
	g.Size = UDim2.new(1, 0, 1, -40)
	g.Position = UDim2.fromOffset(0, 40)
	g.BackgroundTransparency = 1
	g.BorderSizePixel = 0
	g.ScrollBarThickness = 6
	g.AutomaticCanvasSize = Enum.AutomaticSize.Y
	g.CanvasSize = UDim2.new()
	g.Parent = body
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(150, 120)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = g
	grid = g
	-- 크게 보기
	local v = Ui.Frame(screen, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(10, 8, 16), 0.15)
	v.Visible = false
	v.ZIndex = 20
	viewer = v
	local img = Instance.new("ImageLabel")
	img.Size = UDim2.fromScale(0.72, 0.72)
	img.Position = UDim2.fromScale(0.14, 0.08)
	img.BackgroundColor3 = Color3.fromRGB(255, 250, 244)
	img.ScaleType = Enum.ScaleType.Fit
	img.ZIndex = 21
	img.Parent = v
	Ui.Corner(img, 0, 12)
	viewImage = img
	viewCaption = Ui.Text(v, "", UDim2.new(0.8, 0, 0, 30), UDim2.new(0.1, 0, 0.82, 0), {
		Color = Color3.new(1, 1, 1),
		Font = Ui.FontBold,
	})
	viewCaption.ZIndex = 21
	local function btn(text: string, x: number, fn: () -> ()): TextButton
		local b = Ui.Button(
			v,
			text,
			UDim2.fromOffset(150, 44),
			UDim2.new(0.5, x, 0.89, 0),
			Ui.Colors.Pink,
			Ui.Colors.Lavender,
			fn
		)
		b.ZIndex = 22
		for _, d in b:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 23
			end
		end
		return b
	end
	btn("◀", -330, function()
		showViewer(math.max(1, viewIndex - 1))
	end)
	viewSave = btn(Text.Format("Album_SaveDevice"), -160, function()
		local s = allShots()[viewIndex]
		if s and s.image then
			pcall(function()
				CaptureService:PromptSaveCapturesToGallery({ s.image }, function() end)
			end)
		end
	end)
	btn(Text.Format("Album_Close"), 10, function()
		v.Visible = false
	end)
	btn("▶", 180, function()
		showViewer(math.min(#allShots(), viewIndex + 1))
	end)
end

function PhotoAlbum.Open()
	if not gui then
		build()
	end
	refresh();
	(gui :: ScreenGui).Enabled = true
end

function PhotoAlbum.IsOpen(): boolean
	return gui ~= nil and (gui :: ScreenGui).Enabled
end

function PhotoAlbum.Close()
	if gui then
		(gui :: ScreenGui).Enabled = false
	end
end

-- 지금 화면을 찍어 앨범에 넣는다 (UI는 부르는 쪽이 숨긴 상태에서)
function PhotoAlbum.Capture(spot: string, people: { number }, done: (() -> ())?)
	local now = os.time()
	local shot: Shot = { image = nil, spot = spot, time = now, people = people }
	local ok = pcall(function()
		CaptureService:CaptureScreenshot(function(contentId: string)
			shot.image = contentId
			if done then
				done()
			end
		end)
	end)
	if not ok and done then
		done()
	end
	table.insert(session, shot)
	if #session > 40 then
		table.remove(session, 1)
	end
	-- 추억 카드는 서버 저장
	Store.Send("PhotoSave", spot, people, now)
end

function PhotoAlbum.Start()
	Store.OnChanged(function(p: any)
		local album = p.Album
		if type(album) == "table" then
			cards = {}
			for _, a in album do
				if type(a) == "table" and type(a.Spot) == "string" then
					table.insert(cards, {
						image = nil,
						spot = a.Spot,
						time = tonumber(a.Time) or 0,
						people = if type(a.People) == "table" then a.People else {},
					})
				end
			end
			if PhotoAlbum.IsOpen() then
				refresh()
			end
		end
	end)
end

return PhotoAlbum
