--!strict
--[[
	Log — 모든 로그를 "[태그] 메시지" 형식으로 출력한다.

	에러가 나면 Output 창에서 [태그]가 붙은 줄과 그 앞뒤 10줄을 복사해서 보내주면 된다.

	사용 예:
		Log.Info("Data", "Loaded uid=%d coins=%d", 123, 40)   -- Verbose일 때만 출력
		Log.Warn("Shop", "Unknown item %s", itemId)            -- 항상 출력 (노란색)
		Log.Error("Data", "Save failed: %s", err)              -- 항상 출력 + 호출 위치(스택)
]]

local Log = {}

local verbose = true
local lastThrottled: { [string]: number } = {}

-- fmt 포맷이 틀려도(%d에 문자열을 넣는 등) 로그 자체는 남긴다
local function build(tag: string, fmt: string, ...: any): string
	local ok, formatted = pcall(string.format, fmt, ...)
	if ok then
		return string.format("[%s] %s", tag, tostring(formatted))
	end
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, tostring((select(i, ...))))
	end
	return string.format("[%s] %s | args: %s", tag, fmt, table.concat(parts, ", "))
end

function Log.SetVerbose(on: boolean)
	verbose = on
end

function Log.Info(tag: string, fmt: string, ...: any)
	if verbose then
		print(build(tag, fmt, ...))
	end
end

function Log.Warn(tag: string, fmt: string, ...: any)
	warn(build(tag, fmt, ...))
end

function Log.Error(tag: string, fmt: string, ...: any)
	warn(build(tag, fmt, ...) .. "\n" .. debug.traceback("", 2))
end

-- 같은 key의 경고는 intervalSeconds 동안 한 번만 출력한다 (스팸 방지)
function Log.WarnThrottled(key: string, intervalSeconds: number, tag: string, fmt: string, ...: any)
	local now = os.clock()
	local last = lastThrottled[key]
	if last and now - last < intervalSeconds then
		return
	end
	lastThrottled[key] = now
	warn(build(tag, fmt, ...))
end

return Log
