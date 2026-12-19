--!strict
-- v13f: 정상 완주한 승객만 도장을 받는다.
--[[
	RideService — 좌석 놀이기구 운행 + 대기줄 (v6, 2026-12-04).

	대기줄 (QueueLanes가 지은 "QueueZone" 구역)
	  일반 줄 구역 안에 서 있으면 대기열에 들어간다. 구역 밖으로 3초 넘게 나가 있으면 빠진다.
	  패스트 레인 구역은 드림패스(FastPass) 보유자만: 순서가 일반 줄보다 항상 앞. 없으면 줄 입구로 돌려보내고 구매 창.
	  순서 = (패스트 먼저) + 들어온 시각 순.
	운행 주기: Idle → 대기열에 사람이 있으면 Boarding(BoardSeconds) — 맨 앞부터 좌석 수만큼 탑승 → Running → 하차 → 반복
	상태 (모두에게 복제)
	  workspace.ParkRides.<Id> Attribute: Phase, Start, BoardEnd, QueueCount, WaitSec(지금 줄 서면 예상 대기 초)
	  Player Attribute: Park_Ride/Park_Seat (탑승 중), Park_QueueRide/Park_QueuePos/Park_QueueEta/Park_QueueFast (대기 중)
	탄 사람의 HumanoidRootPart는 서버가 Anchored로 고정하고, 모든 클라이언트(RideClient)가 같은 시각 계산으로 좌석에 그린다.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Config = require(ReplicatedStorage.Game.Config)
local Net = require(ReplicatedStorage.Game.Net)
local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Commerce = require(ServerScriptService.Game.Shop.Commerce)
local SnackService = require(script.Parent.Parent.Social.SnackService)

local RideService = {}

local TAG = "Ride"
local ATTR_RIDE = "Park_Ride"
local ATTR_SEAT = "Park_Seat"
local LEAVE_GRACE = 3

type Entry = { player: Player, at: number, fast: boolean, seen: number }
type Zone = { part: BasePart, lane: string }
type RideState = {
	def: RideDefs.RideDef,
	folder: Configuration,
	phase: string,
	seats: { [number]: Player },
	queue: { Entry },
	zones: { Zone },
	boardEnd: number,
	runEnd: number,
	seatCount: number,
	duration: number,
	restUntil: number?, -- v11: 운행 끝나고 잠깐 쉼 (쉬지 않고 계속 도는 것처럼 보이지 않게)
}

local rides: { [string]: RideState } = {}
local notifyRemote: RemoteEvent = nil :: any

local function now(): number
	return workspace:GetServerTimeNow()
end

local function setPhase(r: RideState, phase: string)
	r.phase = phase
	r.folder:SetAttribute("Phase", phase)
end

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function inside(part: BasePart, pos: Vector3): boolean
	local rel = part.CFrame:PointToObjectSpace(pos)
	local half = part.Size / 2
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y + 2 and math.abs(rel.Z) <= half.Z
end

local function seatOf(r: RideState, player: Player): number?
	for i, p in r.seats do
		if p == player then
			return i
		end
	end
	return nil
end

local function queueIndex(r: RideState, player: Player): number?
	for i, e in r.queue do
		if e.player == player then
			return i
		end
	end
	return nil
end

local function clearQueueAttrs(player: Player)
	player:SetAttribute("Park_QueueRide", nil)
	player:SetAttribute("Park_QueuePos", nil)
	player:SetAttribute("Park_QueueEta", nil)
	player:SetAttribute("Park_QueueFast", nil)
end

local function removeFromQueue(r: RideState, player: Player)
	local i = queueIndex(r, player)
	if i then
		table.remove(r.queue, i)
	end
	if player.Parent and player:GetAttribute("Park_QueueRide") == r.def.Id then
		clearQueueAttrs(player)
	end
end

-- 좌석에서 내려 Exit 근처로
-- v11: 내릴 때 우웩 확률 (끝까지 탔을 때만)
local SICK_CHANCE: { [string]: number } = { NightLoop = 0.12, PirateShip = 0.15, StarCruiser = 0.08 }

-- v12: 롤러코스터 안전벨트 — 탈 때 "안전벨트 매기" 버튼(Park_Belt)을 안 누르고 출발하면
--      이 초가 지난 뒤(큰 낙하·회전 구간) 좌석에서 튕겨 날아간다. 클라이언트가 Park_Eject 속도로 날림
local BELT_EJECT_AT: { [string]: number } = { NightLoop = 15, StarCruiser = 7, CometSpin = 5 }

local function unseat(r: RideState, player: Player, finished: boolean?)
	local seat = seatOf(r, player)
	if seat then
		r.seats[seat] = nil
	end
	-- v10: 캐릭터는 클라이언트 소유라 서버가 옮기면 클라이언트의 마지막 좌석 위치와 싸워 튕긴다(텔포 글리치).
	--      내릴 자리를 Attribute로 먼저 알려주고, 클라이언트(RideClient)가 고정을 풀면서 직접 그 자리에 선다.
	local exit = RideDefs.World(r.def, r.def.Exit) + Vector3.new(math.random() * 4 - 2, 0, math.random() * 4 - 2)
	player:SetAttribute("Park_ExitAt", exit)
	-- v11: 센 놀이기구에서 내리면 랜덤으로 우웩 (배부르면 확률 ↑)
	local sick = SICK_CHANCE[r.def.Id]
	if sick and finished then
		local chance = sick + (if SnackService.Fullness(player) >= 2 then 0.3 else 0)
		if math.random() < chance then
			task.delay(1.6, function()
				if player.Parent then
					SnackService.Vomit(player, "Ride_Sick")
				end
			end)
		end
	end
	player:SetAttribute("Park_HandsUp", nil)
	player:SetAttribute("Park_Belt", nil)
	player:SetAttribute(ATTR_RIDE, nil)
	player:SetAttribute(ATTR_SEAT, nil)
	local root = rootOf(player)
	if root then
		root.Anchored = false
		-- 고정을 풀면 움직임 권한을 바로 그 사람에게 돌려준다 (클라이언트·서버 위치가 어긋나는 것 방지)
		pcall(function()
			root:SetNetworkOwner(player)
		end)
	end
end

local function freeSeat(r: RideState): number?
	for i = 1, r.seatCount do
		if not r.seats[i] then
			return i
		end
	end
	return nil
end

local function seat(r: RideState, player: Player): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	local index = freeSeat(r)
	if not index then
		return false
	end
	removeFromQueue(r, player)
	r.seats[index] = player
	player:SetAttribute(ATTR_RIDE, r.def.Id)
	player:SetAttribute(ATTR_SEAT, index)
	if BELT_EJECT_AT[r.def.Id] then
		player:SetAttribute("Park_Belt", false)
	end
	root.Anchored = true
	local character = player.Character :: Model
	character:PivotTo(RideDefs.SeatCFrame(r.def.Id, 0, index))
	return true
end

local function riderCount(r: RideState): number
	local n = 0
	for _ in r.seats do
		n += 1
	end
	return n
end

local function sortQueue(r: RideState)
	table.sort(r.queue, function(a: Entry, b: Entry): boolean
		if a.fast ~= b.fast then
			return a.fast
		end
		return a.at < b.at
	end)
end

-- 대기열 맨 앞부터 빈 좌석에 태운다 (탑승 단계일 때만)
local function boardFromQueue(r: RideState)
	while #r.queue > 0 and freeSeat(r) do
		local e = r.queue[1]
		if not seat(r, e.player) then
			table.remove(r.queue, 1)
			clearQueueAttrs(e.player)
		end
	end
end

local function startBoarding(r: RideState)
	setPhase(r, "Boarding")
	r.boardEnd = now() + r.def.BoardSeconds
	r.folder:SetAttribute("BoardEnd", r.boardEnd)
	boardFromQueue(r)
end

local function finishRun(r: RideState)
	local riders: { Player } = {}
	for _, p in r.seats do
		table.insert(riders, p)
	end
	for _, p in riders do
		-- v13f: 정상 완주만 접속 중에 한 번 기록한다.
		if p.Parent and p:GetAttribute(ATTR_RIDE)==r.def.Id then
			p:SetAttribute("Stamp_"..r.def.Id,true)
		end
		unseat(r, p, true)
	end
	r.restUntil = now() + 6
	setPhase(r, "Idle")
end

-- 지금 position번째(1부터)로 서 있는 사람의 예상 대기 초
-- v13g: 실제 다음 출발 시각까지 남은 운행·휴식·탑승 시간을 모두 합산한다.
local function eta(r: RideState, position: number): number
	local board = r.def.BoardSeconds
	local rest = 6
	local cycle = board + r.duration + rest
	local t = now()
	local current = 0
	if r.phase == "Boarding" then
		local free = r.seatCount - riderCount(r)
		local left = math.max(0, r.boardEnd - t)
		if position <= free then return left end
		current = left + r.duration + rest + board
		position = position - free
	elseif r.phase == "Running" then
		current = math.max(0, r.runEnd - t) + rest + board
	else
		current = math.max(0, (r.restUntil or 0) - t) + board
	end
	return current + math.floor((position - 1) / r.seatCount) * cycle
end

-- 패스트 레인 앞으로 보내기 / 줄 입구로 돌려보내기
local function laneEntrance(r: RideState, fast: boolean): CFrame?
	local q = r.def.Queue
	if not q then
		return nil
	end
	local base = CFrame.lookAt(q.Center, q.Center + Vector3.new(q.Facing.X, 0, q.Facing.Z))
	-- v11: 똑바른 한 줄 (폭 5, 길이 D + 4) — QueueLanes와 같은 치수
	local d = q.D + 4
	local x = if fast then 5 / 2 + 1.8 else 0
	local z = if fast then -d / 2 + 2 else -d / 2 - 3
	return base * CFrame.new(x, 3.2, z) * CFrame.Angles(0, math.pi, 0)
end

local function promptFastPass(player: Player)
	local passId = Commerce.PassId("FastPass")
	if passId ~= 0 then
		MarketplaceService:PromptGamePassPurchase(player, passId)
	else
		notifyRemote:FireClient(player, "Queue_NeedPass")
	end
end

local nagged: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(player: Player)
	nagged[player] = nil
end)

local function scanZones()
	local t = now()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(ATTR_RIDE) then
			continue
		end
		local root = rootOf(player)
		if not root then
			continue
		end
		local pos = root.Position
		for _, r in rides do
			for _, z in r.zones do
				if inside(z.part, pos) then
					local fast = z.lane == "Fast"
					if fast and not Commerce.Owns(player, "FastPass") then
						-- 패스 없음: 줄에 안 넣고 안내만 (v10: 순간이동으로 돌려보내지 않음, 안내는 20초에 한 번)
						if t - (nagged[player] or 0) > 20 then
							nagged[player] = t
							notifyRemote:FireClient(player, "Queue_NeedPass")
							promptFastPass(player)
						end
						continue
					end
					-- 다른 놀이기구 줄에 있었으면 거기서 빠짐
					local other = player:GetAttribute("Park_QueueRide")
					if type(other) == "string" and other ~= r.def.Id and rides[other] then
						removeFromQueue(rides[other], player)
					end
					local i = queueIndex(r, player)
					if i then
						local e = r.queue[i]
						e.seen = t
						if fast and not e.fast then
							e.fast = true
						end
					else
						local entry: Entry = { player = player, at = t, fast = fast == true, seen = t }
						table.insert(r.queue, entry)
						player:SetAttribute("Park_QueueRide", r.def.Id)
					end
				end
			end
		end
	end
	-- 줄 밖으로 나간 지 오래된 사람 정리
	for _, r in rides do
		for i = #r.queue, 1, -1 do
			local e = r.queue[i]
			if not e.player.Parent or t - e.seen > LEAVE_GRACE then
				table.remove(r.queue, i)
				if e.player.Parent then
					clearQueueAttrs(e.player)
				end
			end
		end
		sortQueue(r)
	end
end

-- 일반 줄 대기가 길 때 "바로 타기" 작은 제안 (놀이기구마다 접속당 1번, 패스 있으면 안 함). docs/16 참고
local offered: { [Player]: { [string]: boolean } } = {}
Players.PlayerRemoving:Connect(function(player: Player)
	offered[player] = nil
end)

local function maybeOffer(r: RideState, e: Entry, wait: number)
	if e.fast or wait < Config.Game.Shop.QueueOfferEta then
		return
	end
	local o = offered[e.player]
	if not o then
		o = {}
		offered[e.player] = o
	end
	if o[r.def.Id] or Commerce.Owns(e.player, "FastPass") then
		return
	end
	o[r.def.Id] = true
	notifyRemote:FireClient(e.player, "Shop_QueueOffer", { ride = r.def.Id, eta = math.floor(wait) })
end

local function publish(r: RideState)
	for i, e in r.queue do
		local p = e.player
		maybeOffer(r, e, eta(r, i))
		p:SetAttribute("Park_QueueRide", r.def.Id)
		p:SetAttribute("Park_QueuePos", i)
		p:SetAttribute("Park_QueueEta", math.floor(eta(r, i)))
		p:SetAttribute("Park_QueueFast", e.fast)
	end
	r.folder:SetAttribute("QueueCount", #r.queue)
	r.folder:SetAttribute("WaitSec", math.floor(eta(r, #r.queue + 1)))
end

local function tick(r: RideState)
	-- 떠난 사람·죽은 사람 정리
	for i, p in r.seats do
		if not p.Parent or not rootOf(p) or p:GetAttribute(ATTR_RIDE) ~= r.def.Id then
			r.seats[i] = nil
			if p.Parent then
				p:SetAttribute(ATTR_RIDE, nil)
				p:SetAttribute(ATTR_SEAT, nil)
			end
		end
	end
	local t = now()
	if r.phase == "Idle" then
		if #r.queue > 0 and t >= (r.restUntil or 0) then
			startBoarding(r)
		end
	elseif r.phase == "Boarding" then
		boardFromQueue(r)
		if riderCount(r) == 0 and #r.queue == 0 then
			setPhase(r, "Idle")
		elseif t >= r.boardEnd and riderCount(r) > 0 then
			setPhase(r, "Running")
			r.folder:SetAttribute("Start", t)
			r.runEnd = t + r.duration
			local ejectAt = BELT_EJECT_AT[r.def.Id]
			if ejectAt then
				for _, p in r.seats do
					if p:GetAttribute("Park_Belt") ~= true then
						notifyRemote:FireClient(p, "Ride_NoBelt")
						task.delay(ejectAt, function()
							RideService.Eject(r.def.Id, p, t)
						end)
					end
				end
			end
		end
	elseif r.phase == "Running" then
		if t >= r.runEnd then
			finishRun(r)
		end
	end
	publish(r)
end

function RideService.Leave(player: Player)
	local id = player:GetAttribute(ATTR_RIDE)
	if type(id) ~= "string" then
		for _, r in rides do
			removeFromQueue(r, player)
		end
		return
	end
	local r = rides[id]
	if r then
		-- v10: 운행 중에도 내릴 수 있다 (출구로)
		unseat(r, player)
	end
end

-- v12: 안전벨트 매기 (탑승해서 출발 전까지)
function RideService.Belt(player: Player)
	local id = player:GetAttribute(ATTR_RIDE)
	local r = if type(id) == "string" then rides[id] else nil
	if r and BELT_EJECT_AT[r.def.Id] and r.phase == "Boarding" then
		player:SetAttribute("Park_Belt", true)
	end
end

-- v12: 안전벨트 안 맨 사람을 좌석에서 날려 보냄 (그 운행이 아직 계속 중일 때만)
function RideService.Eject(id: string, player: Player, startedAt: number)
	local r = rides[id]
	if not r or r.phase ~= "Running" or r.folder:GetAttribute("Start") ~= startedAt then
		return
	end
	local index = seatOf(r, player)
	if not index or player:GetAttribute("Park_Belt") == true then
		return
	end
	local cf = RideDefs.SeatCFrame(id, now() - startedAt, index)
	local fling = cf.LookVector * 45 + cf.UpVector * 25 + Vector3.new(0, 55, 0)
	player:SetAttribute("Park_EjectFrom", cf.Position + Vector3.new(0, 2, 0))
	player:SetAttribute("Park_Eject", fling)
	notifyRemote:FireClient(player, "Ride_Ejected")
	unseat(r, player)
	task.delay(4, function()
		if player.Parent then
			player:SetAttribute("Park_Eject", nil)
			player:SetAttribute("Park_EjectFrom", nil)
		end
	end)
end

function RideService.IsRiding(player: Player): boolean
	return player:GetAttribute(ATTR_RIDE) ~= nil
end

-- 프롬프트: 패스트 레인 입구 (패스 있으면 패스트 레인으로, 없으면 구매 창)
function RideService.OnPrompt(prompt: ProximityPrompt, player: Player)
	if prompt:GetAttribute("Park_Prompt") ~= "FastPass" then
		return
	end
	local id = prompt:GetAttribute("Park_RideId")
	local r = if type(id) == "string" then rides[id] else nil
	if not r then
		return
	end
	if Commerce.Owns(player, "FastPass") then
		local cf = laneEntrance(r, true)
		if cf and player.Character then
			(player.Character :: Model):PivotTo(cf)
		end
	else
		promptFastPass(player)
	end
end

function RideService.Init()
	notifyRemote = Remotes.Event(Net.Notify)
	local root = Instance.new("Folder")
	root.Name = "ParkRides"
	root.Parent = workspace
	for _, def in RideDefs.List do
		local folder = Instance.new("Configuration")
		folder.Name = def.Id
		folder:SetAttribute("Phase", "Idle")
		folder:SetAttribute("Start", 0)
		folder:SetAttribute("BoardEnd", 0)
		folder:SetAttribute("QueueCount", 0)
		folder:SetAttribute("WaitSec", 0)
		folder.Parent = root
		rides[def.Id] = {
			def = def,
			folder = folder,
			phase = "Idle",
			seats = {},
			queue = {},
			zones = {},
			boardEnd = 0,
			runEnd = 0,
			seatCount = RideDefs.SeatCount(def),
			duration = RideDefs.Duration(def.Id),
		}
		Log.Info(TAG, "%s seats=%d duration=%.1fs", def.Id, RideDefs.SeatCount(def), RideDefs.Duration(def.Id))
	end
	-- 대기줄 구역 모으기 (맵은 Init 전에 지어져 있음)
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "QueueZone" then
			local id = d:GetAttribute("Park_QueueRide")
			local lane = d:GetAttribute("Park_QueueLane")
			if type(id) == "string" and rides[id] then
				table.insert(rides[id].zones, { part = d, lane = if lane == "Fast" then "Fast" else "Regular" })
			end
		end
	end
	ProximityPromptService.PromptTriggered:Connect(RideService.OnPrompt)
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, r in rides do
			local s = seatOf(r, player)
			if s then
				r.seats[s] = nil
			end
			local i = queueIndex(r, player)
			if i then
				table.remove(r.queue, i)
			end
		end
	end)
	task.spawn(function()
		while true do
			scanZones()
			for _, r in rides do
				tick(r)
			end
			task.wait(0.4)
		end
	end)
end

return RideService
