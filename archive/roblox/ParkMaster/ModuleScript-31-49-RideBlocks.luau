--!strict
--[[
	RideBlocks — 놀이기구 안으로 못 들어가게 막는 투명벽 (v8).

	  레일 놀이기구(코스터·후룸·보트·로켓·열기구·모노레일): 레일을 따라 4스터드마다 투명 상자
	    (레일 기준 가로 7, 위로 8 — 차량과 탄 사람이 지나가는 공간 전체). 탄 사람은 서버가 고정(Anchored)해 두므로 부딪히지 않는다.
	  회전목마: 원판 둘레 투명 원통벽 / 해적선: 배가 흔들리는 범위 전체 상자.
	  모든 상자: Attribute Park_RideBlock = 놀이기구 Id.
	    - 클라이언트는 이 파트들의 CanQuery를 끈다 (카메라가 투명벽에 걸려 확 당겨지지 않게)
	    - 서버(RideService)는 누가 이 위에 올라서면 그 놀이기구 출구로 보낸다 (투명벽 위를 걷는 것 방지)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Kit = require(script.Parent.Kit)

local RideBlocks = {}

local STEP = 4
local WIDTH = 7
local HEIGHT = 8.5

local function block(parent: Instance, id: string, size: Vector3, cf: CFrame)
	local p = Kit.Invisible(parent, "RideBlock", size, cf)
	p.CanCollide = true
	p.CanQuery = true -- 서버 감지용 (클라이언트가 끈다)
	p:SetAttribute("Park_RideBlock", id)
end

local function trackBlocks(parent: Instance, def: RideDefs.RideDef)
	local spline = RideDefs.Spline(def.Id)
	if not spline then
		return
	end
	local len = spline.Length
	local n = math.max(2, math.floor(len / STEP))
	-- 승하차장(출구·대기줄) 근처는 비워 둔다: 사람이 걸어 들어가 타는 곳
	local exit = RideDefs.World(def, def.Exit)
	local q = def.Queue
	local qc = if q then q.Center else nil -- 대기줄 좌표는 실제 좌표
	local function nearStation(p: Vector3): boolean
		if (p - exit).Magnitude < 10 then
			return true
		end
		if q and qc then
			local half = math.max(q.W, q.D) / 2 + 3
			local d = p - qc
			return math.abs(d.X) < half and math.abs(d.Z) < half and math.abs(d.Y) < 10
		end
		return false
	end
	for i = 0, n - 1 do
		local a = spline:At(i / n * len)
		local b = spline:At((i + 1) / n * len)
		local seg = (b.Position - a.Position).Magnitude
		if seg > 0.05 and not nearStation((a.Position + b.Position) / 2) then
			-- 레일 방향은 두 점 사이, 위쪽은 레일 자세(RMF)의 위
			local mid = (a.Position + b.Position) / 2
			local up = a.UpVector
			local cf = CFrame.lookAt(mid, b.Position, up)
			block(parent, def.Id, Vector3.new(WIDTH, HEIGHT, seg + 0.6), cf * CFrame.new(0, HEIGHT / 2 - 0.5, 0))
		end
	end
end

local function carouselWall(parent: Instance, def: RideDefs.RideDef)
	local center = def.Center :: Vector3
	local radius = 0
	for _, ring in def.Rings :: { { number } } do
		radius = math.max(radius, ring[1])
	end
	radius += 4.5 -- 바깥 말 + 기둥 여유
	local sides = 32
	local seg = 2 * math.pi * radius / sides + 0.4
	for k = 0, sides - 1 do
		local a = k / sides * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * radius, 7, math.sin(a) * radius)
		block(parent, def.Id, Vector3.new(seg, 14, 0.8), CFrame.lookAt(p, Vector3.new(center.X, p.Y, center.Z)))
	end
	-- 위에서 뛰어들지 못하게 뚜껑
	block(parent, def.Id, Vector3.new(radius * 2, 0.6, radius * 2), CFrame.new(center + Vector3.new(0, 14.3, 0)))
end

local function swingBox(parent: Instance, def: RideDefs.RideDef)
	-- 한 주기 동안 배가 지나가는 자리 전체 (배 크기 여유 9)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	local period = def.Period or 8
	for k = 0, 40 do
		local t = 6 + k / 40 * period * 2
		local cf = RideDefs.SwingBoat(def, t)
		for _, c in { Vector3.new(9, 0, 5), Vector3.new(-9, 0, 5), Vector3.new(9, 0, -5), Vector3.new(-9, 0, -5) } do
			local p = (cf * CFrame.new(c)).Position
			lo = lo:Min(p)
			hi = hi:Max(p)
		end
	end
	local floorY = (def.Pivot :: Vector3).Y - (def.Arm :: number) - 6
	lo = Vector3.new(lo.X - 2, floorY, lo.Z - 2)
	hi = Vector3.new(hi.X + 2, hi.Y + 8, hi.Z + 2)
	block(parent, def.Id, hi - lo, CFrame.new((lo + hi) / 2))
end

function RideBlocks.Build(parent: Instance)
	local folder = Kit.Folder(parent, "RideBlocks")
	for _, def in RideDefs.List do
		if def.Kind == "Train" then
			trackBlocks(folder, def)
		elseif def.Kind == "Carousel" then
			carouselWall(folder, def)
		elseif def.Kind == "Swing" then
			swingBox(folder, def)
		end
	end
	return folder
end

return RideBlocks
