--!strict
--[[
	RemoteGuard — 클라이언트 → 서버 요청을 검사하는 문지기.

	모든 RemoteEvent는 RemoteGuard.OnEvent로 연결한다:
		RemoteGuard.OnEvent(remote, function(player, itemId)
			if not RemoteGuard.IsString(itemId, 64) then
				RemoteGuard.Reject(player, remote.Name, "BadType")
				return
			end
			...
		end)

	OnEvent가 자동으로 해 주는 것: ① 레이트 리밋(Config.Core.RateLimits[리모트 이름])
	② 데이터 로드 확인 ③ 핸들러 에러가 서버 전체를 망가뜨리지 않게 감싸고 로그 남기기
	핸들러 안에서 직접 해야 하는 것: 타입·범위 검사, 소유 여부, 쿨다운, 거리 같은 게임 규칙 검사.
	클라이언트가 보낸 값은 "하고 싶은 것"일 뿐이다. 결과(코인, 피해량)는 절대 받지 않는다.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Types = require(ReplicatedStorage.Core.Shared.Types)
local DataService = require(script.Parent.DataService)

local RemoteGuard = {}

local TAG = "Guard"
local DEFAULT_LIMIT: Types.RateLimit = { PerSecond = 2, Burst = 5 }

type Bucket = { Tokens: number, Last: number }
local buckets: { [Player]: { [string]: Bucket } } = {}
local limits: { [string]: Types.RateLimit } = {}

function RemoteGuard.Init(coreConfig: Types.CoreConfig)
	limits = coreConfig.RateLimits
	Players.PlayerRemoving:Connect(function(player: Player)
		buckets[player] = nil
	end)
end

-- 토큰 버킷: 초당 PerSecond개씩 충전, 최대 Burst개까지 연속 허용
function RemoteGuard.CheckRate(player: Player, key: string): boolean
	local limit = limits[key] or DEFAULT_LIMIT
	local now = os.clock()
	local perPlayer = buckets[player]
	if perPlayer == nil then
		perPlayer = {}
		buckets[player] = perPlayer
	end
	local bucket = perPlayer[key]
	if bucket == nil then
		bucket = { Tokens = limit.Burst, Last = now }
		perPlayer[key] = bucket
	end
	bucket.Tokens = math.min(limit.Burst, bucket.Tokens + (now - bucket.Last) * limit.PerSecond)
	bucket.Last = now
	if bucket.Tokens < 1 then
		return false
	end
	bucket.Tokens -= 1
	return true
end

-- 거부 로그. 같은 플레이어·리모트·이유는 10초에 한 번만 출력한다
function RemoteGuard.Reject(player: Player, remoteName: string, reason: string)
	local key = string.format("%s|%s|%d", remoteName, reason, player.UserId)
	Log.WarnThrottled(key, 10, TAG, "%s rejected uid=%d reason=%s", remoteName, player.UserId, reason)
end

export type Handler = (player: Player, ...any) -> ()

-- requireLoaded를 false로 주면 데이터 로드 전에도 받는다 (거의 쓸 일 없음)
function RemoteGuard.OnEvent(remote: RemoteEvent, handler: Handler, requireLoaded: boolean?)
	local name = remote.Name
	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		if not RemoteGuard.CheckRate(player, name) then
			RemoteGuard.Reject(player, name, "RateLimit")
			return
		end
		if requireLoaded ~= false and not DataService.IsLoaded(player) then
			RemoteGuard.Reject(player, name, "NotLoaded")
			return
		end
		-- (:: any) 반환값이 없는 함수라도 실패하면 pcall이 에러 메시지를 두 번째 값으로 준다. 타입 검사기에 그걸 알려 주는 표시
		local ok, err = xpcall(handler :: any, function(e: any): string
			return debug.traceback(tostring(e), 2)
		end, player, ...)
		if not ok then
			Log.Warn(TAG, "Handler error in %s uid=%d:\n%s", name, player.UserId, tostring(err))
		end
	end)
end

------------------------------------------------------------------------
-- 검사 도우미 (typeof 기반)
------------------------------------------------------------------------

function RemoteGuard.IsString(value: any, maxLength: number): boolean
	return typeof(value) == "string" and #value > 0 and #value <= maxLength
end

function RemoteGuard.IsFiniteNumber(value: any): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function RemoteGuard.IsInteger(value: any, min: number, max: number): boolean
	return RemoteGuard.IsFiniteNumber(value) and value % 1 == 0 and value >= min and value <= max
end

function RemoteGuard.IsFiniteVector3(value: any): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	return RemoteGuard.IsFiniteNumber(value.X)
		and RemoteGuard.IsFiniteNumber(value.Y)
		and RemoteGuard.IsFiniteNumber(value.Z)
end

function RemoteGuard.IsOneOf(value: any, options: { any }): boolean
	return table.find(options, value) ~= nil
end

return RemoteGuard
