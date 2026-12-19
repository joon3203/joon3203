--!strict
--[[
	ElevatorService — 진짜 엘리베이터처럼 타는 시설 (v11, 2026-12-06). 고정·순간이동·층 선택 창 없음.

	서버가 하는 일: 호출 버튼 · 칸 안 층 버튼 받기 → 어느 층으로 갈지 정하고 칸 높이·문 상태를 Attribute로 알림.
	사람은 건드리지 않는다. 각 화면(ElevatorClient)에서 칸 바닥·벽이 진짜로 부딪히고, 칸이 움직인 만큼
	안에 서 있는 내 캐릭터를 같이 옮긴다 → 안에서 자유롭게 걸어 다니고, 떨어지는 동작 없이 같이 오르내림.

	  호출 버튼(문 옆 ▲▼)  Net "ElevatorCall"(index, 층)   그 층 문 앞(16스터드 안)에 있어야 함
	  층 버튼(칸 안)        Net "ElevatorGo"(index, 층)     칸 안에 서 있어야 함 (움직이는 중에도 누를 수 있음)
	  문: 도착하면 열림 → 4초 (버튼 누르면 조금 더) → 닫힘. 문 자리 보이지 않는 벽(LandingBlock)은 열린 층만 꺼짐.
	상태 (모두에게 복제): workspace.ParkElevators.E<i> Attribute
	  FromY, ToY, T0, Dur  = 칸 바닥 높이 이동 (smoothstep), Floor = 마지막으로 선 층
	  DoorFloor (-1 = 닫힘), DoorT = 문 열린/닫힌 시각, Dest = 가는 층(-1 = 없음), Lit = 눌린 층 ("0,3")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Game.Config)

local ElevatorService = {}

local E = Config.Game.Map.Elevators
local D = Config.Game.Map.Dome
local NEAR = 16
local DOOR_OPEN = 4
local DOOR_MOVE = 0.9

type Lift = {
	index: number,
	x: number,
	z: number,
	folder: Configuration,
	floor: number,
	stops: { [number]: boolean }, -- 칸 안에서 눌린 층
	calls: { [number]: number }, -- 호출된 층 → 호출 시각
	doorsOpen: boolean,
	holdUntil: number,
	blocks: { [number]: BasePart },
}

local lifts: { Lift } = {}

local function levelY(f: number): number
	return if f == 0 then D.B1Y else D.FloorY[f]
end

local function landing(l: Lift, f: number): Vector3
	return Vector3.new(l.x, levelY(f) + 3.2, l.z - E.Half - 4)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- 지금 칸 바닥 높이 (클라이언트와 같은 식)
local function cabY(l: Lift): number
	local f = l.folder
	local fromY = f:GetAttribute("FromY") :: number
	local toY = f:GetAttribute("ToY") :: number
	local t0 = f:GetAttribute("T0") :: number
	local dur = math.max(0.1, f:GetAttribute("Dur") :: number)
	return fromY + (toY - fromY) * smooth((workspace:GetServerTimeNow() - t0) / dur)
end

-- 칸 안에 서 있나 (클라이언트 위치가 조금 늦게 와도 받게 넉넉히)
local function inCab(l: Lift, root: BasePart): boolean
	local p = root.Position
	local inner = E.Half - 0.2
	local y = cabY(l)
	return math.abs(p.X - l.x) < inner and math.abs(p.Z - l.z) < inner and p.Y > y - 2 and p.Y < y + 12
end

local function setLit(l: Lift)
	local list = {}
	for f = 0, 4 do
		if l.stops[f] then
			table.insert(list, tostring(f))
		end
	end
	l.folder:SetAttribute("Lit", table.concat(list, ","))
end

local function findBlocks(l: Lift)
	if next(l.blocks) then
		return
	end
	local map = workspace:FindFirstChild("ParkMap")
	local model = map and map:FindFirstChild("Elevator" .. l.index, true)
	if not model then
		return
	end
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d.Name == "LandingBlock" then
			local f = d:GetAttribute("Park_ElevFloor")
			if type(f) == "number" then
				l.blocks[f] = d
			end
		end
	end
end

local function setDoorWall(l: Lift, f: number, open: boolean)
	findBlocks(l)
	local b = l.blocks[f]
	if b then
		b.CanCollide = not open
	end
end

local function move(l: Lift, to: number)
	if to == l.floor then
		return
	end
	local fromY, toY = levelY(l.floor), levelY(to)
	local dur = 1.6 + math.abs(toY - fromY) / E.Speed
	l.folder:SetAttribute("Dest", to)
	l.folder:SetAttribute("FromY", fromY)
	l.folder:SetAttribute("ToY", toY)
	l.folder:SetAttribute("T0", workspace:GetServerTimeNow())
	l.folder:SetAttribute("Dur", dur)
	task.wait(dur)
	l.floor = to
	l.folder:SetAttribute("Floor", to)
	l.folder:SetAttribute("Dest", -1)
end

-- 다음에 설 층: 눌린 층 중 가까운 곳, 없으면 가장 먼저 호출된 층
local function nextStop(l: Lift): number?
	local best: number? = nil
	for f in l.stops do
		-- v13: 층 번호 순서 ≠ 높이 순서 (링크 0이 맨 아래) → 높이 차로 비교
		if not best or math.abs(levelY(f) - levelY(l.floor)) < math.abs(levelY(best :: number) - levelY(l.floor)) then
			best = f
		end
	end
	if best then
		return best
	end
	local oldest, at = nil, math.huge
	for f, t in l.calls do
		if t < at then
			oldest, at = f, t
		end
	end
	return oldest
end

local function serveFloor(l: Lift)
	local f = l.floor
	l.calls[f] = nil
	l.stops[f] = nil
	setLit(l)
	l.doorsOpen = true
	l.holdUntil = os.clock() + DOOR_MOVE + DOOR_OPEN
	l.folder:SetAttribute("DoorFloor", f)
	l.folder:SetAttribute("DoorT", workspace:GetServerTimeNow())
	setDoorWall(l, f, true)
	while os.clock() < l.holdUntil do
		task.wait(0.1)
	end
	l.doorsOpen = false
	l.folder:SetAttribute("DoorFloor", -1)
	l.folder:SetAttribute("DoorT", workspace:GetServerTimeNow())
	task.wait(DOOR_MOVE)
	setDoorWall(l, f, false)
	-- 닫히는 동안 이 층이 또 눌리거나 호출됐으면 다음 바퀴에 다시 연다 (nextStop이 같은 층을 줌)
end

local function run(l: Lift)
	task.wait(1)
	for f = 0, 4 do
		setDoorWall(l, f, false)
	end
	while true do
		local stop = nextStop(l)
		if stop then
			local ok, err = pcall(function()
				move(l, stop)
				serveFloor(l)
			end)
			if not ok then
				warn("[Elevator] " .. tostring(err))
				task.wait(1)
			end
		else
			task.wait(0.15)
		end
	end
end

-- 문 옆 호출 버튼
function ElevatorService.Call(player: Player, index: any, floor: any)
	local l = lifts[if type(index) == "number" then index else 0]
	if not l or type(floor) ~= "number" then
		return
	end
	floor = math.floor(floor)
	if floor < 0 or floor > 4 then
		return
	end
	local root = rootOf(player)
	if not root or (root.Position - landing(l, floor)).Magnitude > NEAR then
		return
	end
	if l.doorsOpen and l.floor == floor then
		l.holdUntil = math.max(l.holdUntil, os.clock() + 2.5) -- 열린 문 다시 누르면 조금 더 열어 둠
		return
	end
	if not l.calls[floor] then
		l.calls[floor] = os.clock()
	end
end

-- 칸 안 층 버튼
function ElevatorService.Go(player: Player, index: any, to: any)
	local l = lifts[if type(index) == "number" then index else 0]
	if not l or type(to) ~= "number" then
		return
	end
	to = math.floor(to)
	if to < 0 or to > 4 then
		return
	end
	local root = rootOf(player)
	if not root or not inCab(l, root) then
		return
	end
	if to == l.floor and l.doorsOpen then
		l.holdUntil = math.max(l.holdUntil, os.clock() + 2)
		return
	end
	l.stops[to] = true
	if l.doorsOpen then
		-- 층을 눌렀으면 문을 너무 오래 열어 두지 않는다 (탄 사람이 다 누를 시간만)
		l.holdUntil = math.min(l.holdUntil, os.clock() + 2.2)
	end
	setLit(l)
end

function ElevatorService.Init()
	local root = Instance.new("Folder")
	root.Name = "ParkElevators"
	root.Parent = workspace
	for i, e in E.List do
		local folder = Instance.new("Configuration")
		folder.Name = "E" .. i
		folder:SetAttribute("X", e.X)
		folder:SetAttribute("Z", e.Z)
		folder:SetAttribute("Floor", 1)
		folder:SetAttribute("FromY", levelY(1))
		folder:SetAttribute("ToY", levelY(1))
		folder:SetAttribute("T0", 0)
		folder:SetAttribute("Dur", 1)
		folder:SetAttribute("DoorFloor", -1)
		folder:SetAttribute("DoorT", 0)
		folder:SetAttribute("Dest", -1)
		folder:SetAttribute("Lit", "")
		folder.Parent = root
		local l: Lift = {
			index = i,
			x = e.X,
			z = e.Z,
			folder = folder,
			floor = 1,
			stops = {},
			calls = {},
			doorsOpen = false,
			holdUntil = 0,
			blocks = {},
		}
		lifts[i] = l
		task.spawn(run, l)
	end
end

return ElevatorService
