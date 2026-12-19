--!strict
--[[
	Text — UI 문자열 포맷 도우미.

	문장은 게임별 Strings 모듈에 키로 저장하고, {이름} 자리표시자를 쓴다.
		Strings.en["Shop.NotEnoughCoins"] = "Not enough coins. You need {need} more."
		Text.Format("Shop.NotEnoughCoins", { need = 30 })

	규칙: 문자열 연결(..)로 문장을 만들지 않는다. 언어마다 어순이 다르기 때문.
	키가 없으면 영어 → 키 이름 순으로 대체하고 경고를 한 번 남긴다.
]]

local Types = require(script.Parent.Types)

local Text = {}

local FALLBACK = "en"
local tables: Types.StringTables = {}
local currentLanguage = FALLBACK
local warnedMissing: { [string]: boolean } = {}

function Text.Init(stringTables: Types.StringTables)
	tables = stringTables
end

-- "ko-kr" -> "ko". 지원하지 않는 언어면 "en"
function Text.LanguageFromLocale(localeId: string): string
	local lang = string.lower(string.sub(localeId, 1, 2))
	if tables[lang] then
		return lang
	end
	return FALLBACK
end

function Text.SetLanguage(lang: string)
	if tables[lang] then
		currentLanguage = lang
	else
		currentLanguage = FALLBACK
	end
end

function Text.GetLanguage(): string
	return currentLanguage
end

local function lookup(lang: string, key: string): string
	local langTable = tables[lang]
	if langTable and langTable[key] then
		return langTable[key]
	end
	local fallbackTable = tables[FALLBACK]
	if fallbackTable and fallbackTable[key] then
		return fallbackTable[key]
	end
	if not warnedMissing[key] then
		warnedMissing[key] = true
		warn(string.format("[Text] Missing string key '%s' (lang=%s)", key, lang))
	end
	return key
end

function Text.FormatLang(lang: string, key: string, args: Types.FormatArgs?): string
	local template = lookup(lang, key)
	if args == nil then
		return template
	end
	local values: Types.FormatArgs = args
	local result = string.gsub(template, "{(%w+)}", function(name: string): string
		local value = values[name]
		if value == nil then
			return "{" .. name .. "}"
		end
		return tostring(value)
	end)
	return result
end

function Text.Format(key: string, args: Types.FormatArgs?): string
	return Text.FormatLang(currentLanguage, key, args)
end

-- 1234567 -> "1,234,567"
function Text.Number(n: number): string
	local s = tostring(math.floor(n))
	local sign = ""
	if string.sub(s, 1, 1) == "-" then
		sign = "-"
		s = string.sub(s, 2)
	end
	local reversed = string.gsub(string.reverse(s), "(%d%d%d)", "%1,")
	local formatted = string.reverse(reversed)
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return sign .. formatted
end

return Text
