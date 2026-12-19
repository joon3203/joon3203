--!strict
--[[
	DataService — 플레이어 데이터 로드/저장 (공통 코어)

	핵심 규칙
	1. 로드에 실패한 플레이어의 데이터는 절대 저장하지 않는다 → 안내 메시지와 함께 Kick.
	   (빈 데이터로 기존 데이터를 덮어쓰는 사고를 막기 위함)
	2. 세션 락: 한 플레이어의 데이터는 한 서버만 쓴다.
	   다른 서버의 락이 LockExpireSeconds보다 오래되었으면 그 서버가 죽었다고 보고 락을 가져온다.
	3. 저장 시점: 자동 저장(AutosaveSeconds) / 퇴장 / 서버 종료(BindToClose) / SaveAsync 직접 호출(구매 직후)
	4. Studio에서는 DataStore 이름 뒤에 "_STUDIO"가 붙는다 → 실제 유저 데이터와 분리.
	   API 접근이 꺼져 있으면 "메모리 전용" 모드로 돌아간다 (저장 안 됨, 큰 경고 출력).

	저장 형식: 키 "Player_<UserId>" = { Data = PlayerData, Lock = { JobId, Time }? }
	주의: Data 안에는 Instance, 함수, 숫자/문자 키가 섞인 테이블을 넣지 말 것 (JSON으로 저장된다).

	사용 순서 (게임 서버 init에서):
		DataService.Init(Config.Core)
		... 다른 서비스 Init (OnPlayerLoaded 등록) ...
		DataService.Start()   -- 반드시 마지막에
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Core.Shared
local Log = require(Shared.Log)
local Remotes = require(Shared.Remotes)
local Text = require(Shared.Text)
local Types = require(Shared.Types)

type PlayerData = Types.PlayerData
type Session = {
	Data: PlayerData?,
	Loaded: boolean,
	Released: boolean, -- 마지막 저장(락 해제)까지 끝남 → 더 이상 저장하지 않음
	Saving: boolean,
	Left: boolean, -- PlayerRemoving을 받았음 (로드 중에 나간 경우를 확실히 잡기 위함)
	LeavingRan: boolean, -- OnPlayerLeaving 콜백을 이미 실행함 (퇴장 + 서버 종료가 겹쳐도 한 번만)
	LastPlayTick: number,
}
type LoadResult = "Ok" | "Locked" | "Error"

local DataService = {}

local TAG = "Data"
local MAX_RECEIPTS = 50

local config: Types.CoreConfig = nil :: any
local store: DataStore? = nil
local memoryOnly = false
local shuttingDown = false
local sessions: { [Player]: Session } = {}
local loadedCallbacks: { (Player, PlayerData) -> () } = {}
local leavingCallbacks: { (Player) -> () } = {}
local stateFields: { [string]: (Player) -> any } = {}
local lastStateRequest: { [Player]: number } = {}
local stateRemote: RemoteEvent = nil :: any
local notifyRemote: RemoteEvent = nil :: any

-- Studio에서는 JobId가 빈 문자열이라 임의 ID를 만든다
local jobId = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)

DataService.MAX_RECEIPTS = MAX_RECEIPTS

------------------------------------------------------------------------
-- 기본값 / 보정
------------------------------------------------------------------------

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function makeDefault(): PlayerData
	return {
		Version = config.Data.Version,
		Coins = 0,
		Inventory = {},
		Equipped = {},
		Daily = { LastClaimDay = 0, Streak = 0 },
		Weekly = { Week = 0, Earned = 0 },
		Boosts = {},
		Receipts = {},
		Stats = { TotalCoinsEarned = 0, PlaySeconds = 0 },
		Game = deepCopy(config.Data.GameTemplate),
	}
end

-- 저장된 데이터에 없는 필드를 기본값으로 채운다 (새 기능을 추가했을 때 기존 유저 대응)
local function reconcile(target: { [string]: any }, template: { [string]: any })
	for key, defaultValue in template do
		local current = target[key]
		if current == nil then
			target[key] = deepCopy(defaultValue)
		elseif type(current) == "table" and type(defaultValue) == "table" then
			reconcile(current, defaultValue)
		end
	end
end

local function keyFor(userId: number): string
	return "Player_" .. tostring(userId)
end

local function waitForBudget(requestType: Enum.DataStoreRequestType)
	local waited = 0
	while DataStoreService:GetRequestBudgetForRequestType(requestType) < 1 and waited < 10 do
		task.wait(0.5)
		waited += 0.5
	end
end

local function isLockedByOther(lock: any): boolean
	return type(lock) == "table"
		and lock.JobId ~= jobId
		and type(lock.Time) == "number"
		and os.time() - lock.Time < config.Data.LockExpireSeconds
end

------------------------------------------------------------------------
-- 로드
------------------------------------------------------------------------

-- 데이터를 읽으면서 세션 락을 건다. force=true면 다른 서버의 락을 무시하고 가져온다.
local function tryLoad(userId: number, force: boolean): (LoadResult, { [string]: any }?)
	local activeStore = store
	if activeStore == nil then
		return "Error", nil
	end
	local result: LoadResult = "Error"
	local loaded: { [string]: any }? = nil

	waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
	local ok, err = pcall(function()
		activeStore:UpdateAsync(keyFor(userId), function(old: any)
			local record: { [string]: any } = if type(old) == "table" then old else {}
			if not force and isLockedByOther(record.Lock) then
				result = "Locked"
				return nil, nil -- nil을 반환하면 쓰기가 취소된다
			end
			record.Lock = { JobId = jobId, Time = os.time() }
			loaded = if type(record.Data) == "table" then record.Data else nil
			result = "Ok"
			return record, { userId }
		end)
	end)
	if not ok then
		Log.Warn(TAG, "UpdateAsync(load) failed uid=%d err=%s", userId, tostring(err))
		return "Error", nil
	end
	return result, loaded
end

-- 로드는 성공했는데 그 사이 플레이어가 나간 경우: 락만 풀어준다
local function releaseLockOnly(userId: number)
	local activeStore = store
	if activeStore == nil then
		return
	end
	local ok, err = pcall(function()
		activeStore:UpdateAsync(keyFor(userId), function(old: any)
			if type(old) ~= "table" or type(old.Lock) ~= "table" or old.Lock.JobId ~= jobId then
				return nil, nil
			end
			old.Lock = nil
			return old, { userId }
		end)
	end)
	if not ok then
		Log.Warn(TAG, "Release lock failed uid=%d err=%s", userId, tostring(err))
	end
end

local function loadPlayer(player: Player)
	if sessions[player] then
		return
	end
	local session: Session = {
		Data = nil,
		Loaded = false,
		Released = false,
		Saving = false,
		Left = false,
		LeavingRan = false,
		LastPlayTick = os.clock(),
	}
	sessions[player] = session
	local userId = player.UserId

	local raw: { [string]: any }? = nil
	local success = false

	if memoryOnly then
		success = true
	else
		local errors = 0
		local lockWaits = 0
		while player.Parent ~= nil and not session.Left do
			local force = lockWaits >= config.Data.LockMaxWaits
			if force then
				Log.Warn(TAG, "Lock wait timed out, taking over lock uid=%d", userId)
			end
			local result, data = tryLoad(userId, force)
			if result == "Ok" then
				raw = data
				success = true
				break
			elseif result == "Locked" then
				lockWaits += 1
				Log.Info(
					TAG,
					"Data locked by another server uid=%d wait=%d/%d",
					userId,
					lockWaits,
					config.Data.LockMaxWaits
				)
				task.wait(config.Data.LockWaitSeconds)
			else
				errors += 1
				if errors >= config.Data.MaxRetries then
					break
				end
				task.wait(2 ^ (errors - 1))
			end
		end
	end

	-- 로드하는 동안 플레이어가 나갔다
	if player.Parent == nil or session.Left then
		if success and not memoryOnly then
			releaseLockOnly(userId)
		end
		sessions[player] = nil
		Log.Info(TAG, "Player left during load uid=%d", userId)
		return
	end

	if not success then
		sessions[player] = nil -- 세션이 없으면 어떤 경로로도 저장되지 않는다
		Log.Error(TAG, "Load FAILED uid=%d -> kick (saved data was NOT touched)", userId)
		player:Kick(Text.FormatLang(Text.LanguageFromLocale(player.LocaleId), "Core.DataLoadFailed"))
		return
	end

	-- 여기서부터 yield 없음: 나가기 확인과 Loaded 설정 사이에 끼어들 틈이 없게 한다
	local isNew = raw == nil
	local data: { [string]: any } = if raw then raw else makeDefault() :: any
	local fromVersion = if type(data.Version) == "number" then data.Version else 0
	reconcile(data, makeDefault() :: any)

	if not isNew and fromVersion < config.Data.Version then
		local migrate = config.Data.Migrate
		if migrate then
			migrate(data, fromVersion)
		end
		data.Version = config.Data.Version
		Log.Info(TAG, "Migrated uid=%d v%d -> v%d", userId, fromVersion, config.Data.Version)
	elseif fromVersion > config.Data.Version then
		Log.Warn(
			TAG,
			"uid=%d has NEWER data version %d (server %d). Old server is running?",
			userId,
			fromVersion,
			config.Data.Version
		)
	end

	session.Data = data :: any
	session.Loaded = true
	Log.Info(
		TAG,
		"Loaded uid=%d new=%s coins=%s memoryOnly=%s",
		userId,
		tostring(isNew),
		tostring(data.Coins),
		tostring(memoryOnly)
	)

	local loadedData: PlayerData = data :: any
	for _, callback in loadedCallbacks do
		task.spawn(function()
			-- (:: any) 반환값이 없는 함수라도 실패하면 pcall이 에러 메시지를 두 번째 값으로 준다. 타입 검사기에 그걸 알려 주는 표시
			local ok, err = pcall(callback :: any, player, loadedData)
			if not ok then
				Log.Error(TAG, "OnPlayerLoaded callback error uid=%d: %s", userId, tostring(err))
			end
		end)
	end
	DataService.SendState(player)
end

------------------------------------------------------------------------
-- 저장
------------------------------------------------------------------------

local function saveSession(player: Player, session: Session, release: boolean): boolean
	if not session.Loaded or session.Released then
		return false
	end
	while session.Saving do
		task.wait(0.1)
	end
	if session.Released then
		return false
	end
	local data = session.Data
	if data == nil then
		return false
	end
	session.Saving = true

	-- 플레이 시간 누적
	local elapsed = math.floor(os.clock() - session.LastPlayTick)
	data.Stats.PlaySeconds += elapsed
	session.LastPlayTick += elapsed

	local userId = player.UserId
	local saved = false
	local activeStore = store

	if memoryOnly then
		saved = true
	elseif activeStore == nil then
		Log.Error(TAG, "No DataStore, cannot save uid=%d", userId)
	else
		for attempt = 1, config.Data.MaxRetries do
			waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
			local lockLost = false
			local ok, err = pcall(function()
				activeStore:UpdateAsync(keyFor(userId), function(old: any)
					local record: { [string]: any } = if type(old) == "table" then old else {}
					if isLockedByOther(record.Lock) then
						lockLost = true
						return nil, nil
					end
					record.Data = data
					record.Lock = if release then nil else { JobId = jobId, Time = os.time() }
					return record, { userId }
				end)
			end)
			if ok then
				if lockLost then
					Log.Error(TAG, "Save SKIPPED uid=%d: another server owns the lock", userId)
				else
					saved = true
				end
				break
			end
			Log.Warn(
				TAG,
				"Save failed uid=%d attempt=%d/%d err=%s",
				userId,
				attempt,
				config.Data.MaxRetries,
				tostring(err)
			)
			if attempt < config.Data.MaxRetries then
				task.wait(2 ^ (attempt - 1))
			end
		end
	end

	session.Saving = false
	if release then
		session.Released = true
	end
	if saved then
		Log.Info(TAG, "Saved uid=%d coins=%d release=%s", userId, data.Coins, tostring(release))
	end
	return saved
end

local function runLeavingCallbacks(player: Player, session: Session)
	if session.LeavingRan then
		return
	end
	session.LeavingRan = true
	for _, callback in leavingCallbacks do
		-- (:: any) 반환값이 없는 함수라도 실패하면 pcall이 에러 메시지를 두 번째 값으로 준다. 타입 검사기에 그걸 알려 주는 표시
		local ok, err = pcall(callback :: any, player)
		if not ok then
			Log.Error(TAG, "OnPlayerLeaving callback error uid=%d: %s", player.UserId, tostring(err))
		end
	end
end

local function onPlayerRemoving(player: Player)
	lastStateRequest[player] = nil
	local session = sessions[player]
	if session == nil then
		return
	end
	session.Left = true
	if not session.Loaded then
		return -- 아직 로드 중이면 loadPlayer가 정리한다 (Left를 보고 락만 풀고 끝냄)
	end
	runLeavingCallbacks(player, session)
	saveSession(player, session, true)
	sessions[player] = nil
end

local function autosaveLoop()
	while not shuttingDown do
		task.wait(config.Data.AutosaveSeconds)
		if shuttingDown then
			break
		end
		-- 순회 중에 sessions가 바뀔 수 있으므로 목록을 먼저 복사한다
		local players: { Player } = {}
		for player in sessions do
			table.insert(players, player)
		end
		for _, player in players do
			local session = sessions[player]
			if session and session.Loaded and not session.Released and player.Parent ~= nil and not shuttingDown then
				saveSession(player, session, false)
				task.wait(0.5)
			end
		end
	end
end

local function onClose()
	shuttingDown = true
	local pending = 0
	local players: { Player } = {}
	for player in sessions do
		table.insert(players, player)
	end
	for _, player in players do
		local session = sessions[player]
		if session and session.Loaded and not session.Released then
			local target: Session = session
			pending += 1
			task.spawn(function()
				runLeavingCallbacks(player, target)
				saveSession(player, target, true)
				pending -= 1
			end)
		end
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.25)
	end
	Log.Info(TAG, "BindToClose finished, unsaved=%d", pending)
end

------------------------------------------------------------------------
-- 공개 API
------------------------------------------------------------------------

function DataService.Init(coreConfig: Types.CoreConfig)
	config = coreConfig
	stateRemote = Remotes.Event(Remotes.Names.State)
	notifyRemote = Remotes.Event(Remotes.Names.Notify)

	local isStudio = RunService:IsStudio()
	local storeName = config.Data.StoreName .. (if isStudio then "_STUDIO" else "")
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(storeName)
	end)
	-- Studio에서 퍼블리시 안 된 Place는 흔한 상황이라 아래 경고 한 줄로만 알린다
	if not ok and not isStudio then
		Log.Error(TAG, "GetDataStore('%s') failed: %s", storeName, tostring(err))
	end

	if isStudio then
		local probeOk, probeErr = pcall(function()
			local probeStore = store
			if probeStore == nil then
				error(tostring(err), 0)
			end
			probeStore:GetAsync("__probe")
		end)
		if not probeOk then
			if config.Data.StudioMemoryFallback then
				memoryOnly = true
				Log.Warn(
					TAG,
					"!!! DataStore unavailable in Studio (%s). MEMORY-ONLY mode: NOTHING will be saved. "
						.. "Fix: publish the place, then Game Settings > Security > Enable Studio Access to API Services.",
					tostring(probeErr)
				)
			else
				Log.Error(TAG, "DataStore unavailable in Studio: %s", tostring(probeErr))
			end
		end
	end
	Log.Info(TAG, "Init store=%s memoryOnly=%s jobId=%s", storeName, tostring(memoryOnly), jobId)
end

-- 모든 서비스가 OnPlayerLoaded를 등록한 뒤에 마지막으로 호출한다
function DataService.Start()
	local requestRemote = Remotes.Event(Remotes.Names.RequestState)
	requestRemote.OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		local last = lastStateRequest[player]
		if last and now - last < 1 then
			return
		end
		lastStateRequest[player] = now
		DataService.SendState(player)
	end)

	Players.PlayerAdded:Connect(loadPlayer)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- Studio 테스트에서는 스크립트보다 플레이어가 먼저 들어와 있을 수 있다
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end
	task.spawn(autosaveLoop)
	game:BindToClose(onClose)
end

-- 로드가 끝난 플레이어의 데이터. 로드 전이거나 저장이 끝난 뒤면 nil
function DataService.Get(player: Player): PlayerData?
	local session = sessions[player]
	if session and session.Loaded and not session.Released then
		return session.Data
	end
	return nil
end

function DataService.IsLoaded(player: Player): boolean
	return DataService.Get(player) ~= nil
end

-- 누적 플레이 시간(초) = 저장된 값 + 마지막 저장 이후 이번 접속에서 흐른 시간
function DataService.GetPlaySeconds(player: Player): number
	local session = sessions[player]
	if session == nil or not session.Loaded or session.Released or session.Data == nil then
		return 0
	end
	local data: PlayerData = session.Data :: any
	return data.Stats.PlaySeconds + math.max(0, os.clock() - session.LastPlayTick)
end

function DataService.IsMemoryOnly(): boolean
	return memoryOnly
end

-- 즉시 저장 (구매 직후 등). 성공 여부를 반환한다
function DataService.SaveAsync(player: Player): boolean
	local session = sessions[player]
	if session == nil then
		return false
	end
	return saveSession(player, session, false)
end

function DataService.OnPlayerLoaded(callback: (Player, PlayerData) -> ())
	table.insert(loadedCallbacks, callback)
end

-- 마지막 저장 직전에 호출된다 (데이터를 마지막으로 고칠 기회)
function DataService.OnPlayerLeaving(callback: (Player) -> ())
	table.insert(leavingCallbacks, callback)
end

-- 클라이언트로 보내는 상태에 필드를 추가한다. 예: AddStateField("Passes", function(p) ... end)
function DataService.AddStateField(name: string, getter: (Player) -> any)
	stateFields[name] = getter
end

-- 클라이언트에 현재 상태를 보낸다 (코인, 인벤토리, 장착 + 등록된 필드)
function DataService.SendState(player: Player)
	local data = DataService.Get(player)
	if data == nil then
		return
	end
	local state: { [string]: any } = {
		Coins = data.Coins,
		Inventory = data.Inventory,
		Equipped = data.Equipped,
	}
	for name, getter in stateFields do
		local ok, value = pcall(getter, player)
		if ok then
			state[name] = value
		else
			Log.Warn(TAG, "State field '%s' error: %s", name, tostring(value))
		end
	end
	stateRemote:FireClient(player, state)
end

-- 화면 알림. key는 Strings 키, args는 {이름} 자리표시자 값
function DataService.Notify(player: Player, key: string, args: Types.FormatArgs?)
	notifyRemote:FireClient(player, key, args)
end

return DataService
