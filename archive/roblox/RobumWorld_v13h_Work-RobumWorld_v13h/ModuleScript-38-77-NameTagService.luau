--!strict
--[[
	NameTagService — 이름표 정보를 Player Attribute로 올린다 (그리는 건 클라이언트 NameTags).

	Park_Country    접속 국가 코드 ("KR"). LocalizationService:GetCountryRegionForPlayerAsync
	Park_Lang       로블록스 언어 ("ko"). Player.LocaleId 앞 두 글자
	Park_ShowFlag   국기 표시 여부 (저장됨)
	Park_Status     상태 메시지 (TextService 필터 통과한 문장, 저장됨)
	Park_StatusPreset 미리 정한 상태 키 (저장됨)

	상태 메시지 필터: GetNonChatStringForBroadcastAsync (모두가 보는 문장용).
	필터 호출이 실패하면 상태를 바꾸지 않는다 (필터 안 된 문장을 절대 보여 주지 않기).
]]

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Config = require(ReplicatedStorage.Game.Config)
local Net = require(ReplicatedStorage.Game.Net)

local NameTagService = {}

local TAG = "NameTag"
local cfg = Config.Game.NameTag
local lastStatusAt: { [Player]: number } = {}

local function onPlayerAdded(player: Player)
	player:SetAttribute(Net.Attr.Lang, string.lower(string.sub(player.LocaleId, 1, 2)))
	task.spawn(function()
		local ok, code = pcall(function()
			return LocalizationService:GetCountryRegionForPlayerAsync(player)
		end)
		if ok and type(code) == "string" and #code == 2 then
			player:SetAttribute(Net.Attr.Country, string.upper(code))
		end
	end)
end

-- 저장된 값으로 Attribute 채우기 (데이터 로드 후)
function NameTagService.Load(player: Player, data: { [string]: any })
	player:SetAttribute(Net.Attr.ShowFlag, data.ShowFlag ~= false)
	player:SetAttribute(Net.Attr.Status, if type(data.Status) == "string" then data.Status else "")
	player:SetAttribute(Net.Attr.StatusPreset, if type(data.StatusPreset) == "string" then data.StatusPreset else "")
end

function NameTagService.SetShowFlag(player: Player, data: { [string]: any }, on: boolean)
	data.ShowFlag = on
	player:SetAttribute(Net.Attr.ShowFlag, on)
end

function NameTagService.IsPreset(key: string): boolean
	return table.find(cfg.Presets, key) ~= nil
end

function NameTagService.SetPreset(player: Player, data: { [string]: any }, key: string)
	data.StatusPreset = key
	data.Status = ""
	player:SetAttribute(Net.Attr.StatusPreset, key)
	player:SetAttribute(Net.Attr.Status, "")
end

-- 반환: "ok" | "filtered" | "cooldown" | "failed"
function NameTagService.SetStatus(player: Player, data: { [string]: any }, raw: string): string
	local now = os.clock()
	if lastStatusAt[player] and now - lastStatusAt[player] < cfg.StatusCooldown then
		return "cooldown"
	end
	lastStatusAt[player] = now
	-- 줄바꿈·앞뒤 공백 제거, 길이 제한 (utf8 글자 수 기준)
	local text = string.gsub(raw, "[%c]", " ")
	text = string.match(text, "^%s*(.-)%s*$") or ""
	local len = utf8.len(text)
	if not len then
		return "failed"
	end
	if len > cfg.StatusMaxLength then
		local cut = utf8.offset(text, cfg.StatusMaxLength + 1)
		if cut then
			text = string.sub(text, 1, cut - 1)
		end
	end
	if text == "" then
		data.Status = ""
		player:SetAttribute(Net.Attr.Status, "")
		return "ok"
	end
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, player.UserId, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if not ok or type(result) ~= "string" then
		Log.Warn(TAG, "Filter failed uid=%d: %s", player.UserId, tostring(result))
		return "failed"
	end
	data.Status = result
	data.StatusPreset = ""
	player:SetAttribute(Net.Attr.Status, result)
	player:SetAttribute(Net.Attr.StatusPreset, "")
	return if result ~= text then "filtered" else "ok"
end

function NameTagService.Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in Players:GetPlayers() do
		onPlayerAdded(p)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		lastStatusAt[p] = nil
	end)
end

return NameTagService
