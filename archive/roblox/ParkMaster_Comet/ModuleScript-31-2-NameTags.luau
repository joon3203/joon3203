--!strict
--[[
	NameTags — 머리 위 이름표 (각 클라이언트가 직접 그림).

	   🇰🇷 · 한국어
	  [ 표시 이름 ]
	  "친구 구해요!"   ← 상태 메시지 (미리 정한 상태는 보는 사람 언어로 번역)

	정보는 Player Attribute (Net.Attr)에서 읽는다. 로블록스 기본 이름 표시는 끈다.
	내 이름표는 보이지 않게 (화면을 가리지 않도록).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Config = require(ReplicatedStorage.Game.Config)
local Net = require(ReplicatedStorage.Game.Net)
local Ui = require(script.Parent.Ui)

local NameTags = {}

local LANG_NAMES: { [string]: string } = {
	ko = "한국어",
	en = "English",
	ja = "日本語",
	zh = "中文",
	es = "Español",
	pt = "Português",
	fr = "Français",
	de = "Deutsch",
	id = "Bahasa",
	th = "ไทย",
	vi = "Tiếng Việt",
	tr = "Türkçe",
	ru = "Русский",
	it = "Italiano",
	pl = "Polski",
	ar = "العربية",
}

local function flagEmoji(code: string): string
	if #code ~= 2 then
		return ""
	end
	local a = string.byte(code, 1) - 65
	local b = string.byte(code, 2) - 65
	if a < 0 or a > 25 or b < 0 or b > 25 then
		return ""
	end
	return utf8.char(0x1F1E6 + a, 0x1F1E6 + b)
end

local function attrString(player: Player, name: string): string
	local v = player:GetAttribute(name)
	return if type(v) == "string" then v else ""
end

type Tag = {
	gui: BillboardGui,
	top: TextLabel,
	name: TextLabel,
	status: TextLabel,
	bubble: Frame,
}

local tags: { [Player]: Tag } = {}

local function refresh(player: Player)
	local tag = tags[player]
	if not tag then
		return
	end
	local parts: { string } = {}
	if player:GetAttribute(Net.Attr.ShowFlag) ~= false then
		local flag = flagEmoji(attrString(player, Net.Attr.Country))
		if flag ~= "" then
			table.insert(parts, flag)
		end
	end
	local lang = LANG_NAMES[attrString(player, Net.Attr.Lang)]
	if lang then
		table.insert(parts, lang)
	end
	tag.top.Text = table.concat(parts, "  ·  ")
	-- 서포터 배지: 💛(패스·후원) / 👑(낭만 세트·큰 후원) — 눈에 보이는 감사 표시
	local supporter = player:GetAttribute("Park_Supporter")
	local badge = if supporter == "Gold" then "👑 " elseif supporter == "Heart" then "💛 " else ""
	tag.name.Text = (if player:GetAttribute("Park_Singing") then "🎤 " else "") .. badge .. player.DisplayName
	local preset = attrString(player, Net.Attr.StatusPreset)
	local status = attrString(player, Net.Attr.Status)
	if preset ~= "" then
		status = Text.Format("Status_" .. preset)
	end
	tag.status.Text = status
	tag.bubble.Visible = status ~= ""
end

local function build(player: Player, character: Model)
	local head = character:WaitForChild("Head", 10)
	if not head or not head:IsA("BasePart") then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local old = tags[player]
	if old then
		old.gui:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "ParkNameTag"
	gui.Size = UDim2.fromOffset(220, 86)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	gui.MaxDistance = Config.Game.NameTag.MaxDistance
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Adornee = head
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local top = Ui.Text(gui, "", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 0), {
		Color = Ui.Colors.White,
		Font = Ui.FontBold,
		Stroke = Color3.fromRGB(70, 50, 90),
	})
	local plate = Ui.Frame(gui, UDim2.new(0, 0, 0, 28), UDim2.new(0.5, 0, 0, 20), Color3.fromRGB(255, 255, 255), 0.08)
	plate.AnchorPoint = Vector2.new(0.5, 0)
	plate.AutomaticSize = Enum.AutomaticSize.X
	Ui.Corner(plate, 0.5, 0)
	Ui.Stroke(plate, Ui.Colors.PinkLight, 2)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = plate
	local name = Ui.Text(plate, player.DisplayName, UDim2.new(0, 0, 1, 0), UDim2.fromOffset(0, 0), {
		Color = Ui.Colors.Ink,
		Font = Ui.FontTitle,
		Scaled = false,
		Size = 18,
	})
	name.AutomaticSize = Enum.AutomaticSize.X
	local bubble = Ui.Frame(gui, UDim2.new(0, 0, 0, 24), UDim2.new(0.5, 0, 0, 54), Ui.Colors.Pink, 0.05)
	bubble.AnchorPoint = Vector2.new(0.5, 0)
	bubble.AutomaticSize = Enum.AutomaticSize.X
	Ui.Corner(bubble, 0.5, 0)
	Ui.Gradient(bubble, Ui.Colors.Pink, Ui.Colors.Lavender, 0)
	local pad2 = Instance.new("UIPadding")
	pad2.PaddingLeft = UDim.new(0, 10)
	pad2.PaddingRight = UDim.new(0, 10)
	pad2.Parent = bubble
	local status = Ui.Text(bubble, "", UDim2.new(0, 0, 1, 0), UDim2.fromOffset(0, 0), {
		Color = Ui.Colors.White,
		Font = Ui.FontBold,
		Scaled = false,
		Size = 14,
	})
	status.AutomaticSize = Enum.AutomaticSize.X
	tags[player] = { gui = gui, top = top, name = name, status = status, bubble = bubble }
	refresh(player)
end

local function track(player: Player)
	if player == Players.LocalPlayer then
		-- 내 기본 이름표만 끈다
		player.CharacterAdded:Connect(function(character: Model)
			local humanoid = character:WaitForChild("Humanoid", 10)
			if humanoid and humanoid:IsA("Humanoid") then
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
		end)
		return
	end
	player.CharacterAdded:Connect(function(character: Model)
		build(player, character)
	end)
	if player.Character then
		task.spawn(build, player, player.Character)
	end
	player:GetAttributeChangedSignal("Park_Singing"):Connect(function()
		refresh(player)
	end)
	player:GetAttributeChangedSignal("Park_Supporter"):Connect(function()
		refresh(player)
	end)
	for _, attr: string in Net.Attr :: { [string]: string } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			refresh(player)
		end)
	end
end

function NameTags.Start()
	Players.PlayerAdded:Connect(track)
	for _, p in Players:GetPlayers() do
		track(p)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		local tag = tags[p]
		if tag then
			tag.gui:Destroy()
			tags[p] = nil
		end
	end)
end

-- 미리보기용 (설정 창에서 내 이름표 모양 보여 줄 때)
NameTags.FlagEmoji = flagEmoji
NameTags.LangName = function(code: string): string
	return LANG_NAMES[code] or code
end

return NameTags
