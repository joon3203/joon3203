--!strict
--[[
	ReportService — 플레이어 오류 신고 (v11, 2026-12-05).

	  Net.Request "Report", 종류("Bug"|"Stuck"|"Other"), 내용(최대 500자), 클라이언트 정보 표
	  → DataStore "ParkBugReports_v1" 에 저장 (키: 시각_유저Id). 개발자만 본다 (다른 플레이어에게 보이지 않음).
	  보는 법: Creator Hub → 체험 → 데이터 스토어(Data Stores Manager) → ParkBugReports_v1
	           또는 Studio 명령줄에서 ReportService 목록 스크립트 (docs/15 v11 참고).
	  남용 방지: 한 사람당 60초에 1번, 서버에 있는 동안 10번까지.
	  자동으로 붙는 것: 위치·층·타고 있던 놀이기구·기기 종류·최근 클라이언트 오류 몇 줄·서버 버전.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ReportService = {}

local STORE = "ParkBugReports_v1"
local COOLDOWN = 60
local MAX_PER_SESSION = 10
local MAX_TEXT = 500

local lastAt: { [Player]: number } = {}
local count: { [Player]: number } = {}
local store: DataStore? = nil
ReportService.Memory = {} :: { any } -- Studio·DataStore 실패 시 확인용

local function clip(s: any, n: number): string
	if type(s) ~= "string" then
		return ""
	end
	if #s > n then
		local cut = utf8.offset(s, n + 1)
		s = if cut then string.sub(s, 1, cut - 1) else string.sub(s, 1, n)
	end
	return (string.gsub(s, "[%c]", " "))
end

-- 반환: 결과 키 ("Report_Sent" | "Report_Wait" | "Report_Limit" | "Report_Empty" | "Report_Failed")
function ReportService.Submit(player: Player, kind: any, text: any, info: any): string
	local now = os.clock()
	if (count[player] or 0) >= MAX_PER_SESSION then
		return "Report_Limit"
	end
	if lastAt[player] and now - (lastAt[player] :: number) < COOLDOWN then
		return "Report_Wait"
	end
	local body = clip(text, MAX_TEXT)
	if #string.gsub(body, "%s", "") < 4 then
		return "Report_Empty"
	end
	lastAt[player] = now
	count[player] = (count[player] or 0) + 1
	local character = player.Character
	local pos = if character then character:GetPivot().Position else Vector3.zero
	local errs = {}
	if type(info) == "table" and type(info.Errors) == "table" then
		for i, e in info.Errors do
			if i > 8 then
				break
			end
			table.insert(errs, clip(e, 200))
		end
	end
	local entry = {
		User = player.UserId,
		Name = player.Name,
		Time = os.time(),
		Kind = if kind == "Bug" or kind == "Stuck" or kind == "Other" then kind else "Other",
		Text = body,
		Pos = string.format("%.0f,%.0f,%.0f", pos.X, pos.Y, pos.Z),
		Ride = tostring(player:GetAttribute("Park_Ride") or ""),
		Device = if type(info) == "table" then clip(info.Device, 40) else "",
		Errors = errs,
		Server = game.JobId,
		PlaceVersion = game.PlaceVersion,
	}
	table.insert(ReportService.Memory, entry)
	print("[Report]", HttpService:JSONEncode(entry))
	if RunService:IsStudio() and not store then
		return "Report_Sent"
	end
	local ok, err = pcall(function()
		local ds = store or DataStoreService:GetDataStore(STORE)
		store = ds;
		(ds :: DataStore):SetAsync(string.format("%d_%d", os.time(), player.UserId), entry)
	end)
	if not ok then
		warn("[Report] save failed:", err)
		return "Report_Failed"
	end
	return "Report_Sent"
end

function ReportService.Init()
	Players.PlayerRemoving:Connect(function(player: Player)
		lastAt[player] = nil
		count[player] = nil
	end)
end

return ReportService
