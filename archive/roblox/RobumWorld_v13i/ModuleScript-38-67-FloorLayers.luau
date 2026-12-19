--!strict
-- v13i: 회전한 바닥의 실제 네 축을 검사한다. 구조물과 상호작용 앵커는 높이를 고정한다.
local FloorLayers = {}

local THIN = 0.3 -- 이 두께 이하만 "덮여서 안 보이면 지우기" 대상
local MOVABLE = 1.2 -- 이 두께 이하 판은 살짝 올릴 수 있음 (낮은 길·데크·턱 포함)
local STEP = 0.032
local MAX_RAISE = 0.16
local surface: {[string]: boolean} = {}
for _, name in {"BrickPath","PathEdge","Path","InnerPath","InnerEdge","CarpetRim","Carpet","FastCarpet","PlazaIn","PlazaRing","AxisPath","EastPath","NorthPath","RingPath","WestPath","TileBand","TileBandW","FloorTile","LobbyTileEdge","PhotoMark","MicSpotRing","Terrazzo","Inlay"} do
	surface[name] = true
end
local CELL = 16

type Item = {
	part: BasePart,
	index: number,
	thin: boolean,
	movable: boolean,
	top: number,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	done: boolean,
	dead: boolean,
	round: boolean, -- v13: 세운 원판(원기둥) — 덮였는지 판단에서는 뺌 (바깥 사각형이 실제보다 큼)
}

local EMPTY: { Item } = {}

local function key(i: number, j: number): number
	return (i + 4096) * 8192 + (j + 4096)
end

local function extent(o: Item, axis: Vector3): number
	local p = o.part
	if o.round then return math.min(p.Size.Y,p.Size.Z)/2 end
	return (math.abs(axis:Dot(p.CFrame.RightVector))*p.Size.X + math.abs(axis:Dot(p.CFrame.LookVector))*p.Size.Z)/2
end

local function overlaps(a: Item, b: Item): boolean
	local delta = b.part.Position - a.part.Position
	local ca,cb = a.part.CFrame,b.part.CFrame
	for _, axis in {ca.RightVector,ca.LookVector,cb.RightVector,cb.LookVector} do
		if math.abs(delta:Dot(axis)) >= extent(a,axis) + extent(b,axis) - 0.015 then return false end
	end
	return true
end

local function contains(o: Item, it: Item): boolean
	local cf = o.part.CFrame
	local delta = it.part.Position - o.part.Position
	for _, axis in {cf.RightVector,cf.LookVector} do
		if math.abs(delta:Dot(axis)) + extent(it,axis) > extent(o,axis) + 0.001 then return false end
	end
	return true
end

function FloorLayers.Run(root: Instance): (number, number)
	local items: { Item } = {}
	local grid: { [number]: { Item } } = {}
	for _, d in root:GetDescendants() do
		if not d:IsA("Part") or d.Transparency >= 0.95 then
			continue
		end
		local allowed = surface[d.Name] == true and not d.CanCollide and d.Anchored and #d:GetChildren() == 0
		local cf = d.CFrame
		local s = d.Size
		local p = cf.Position
		local it: Item
		if d.Shape == Enum.PartType.Block then
			if cf.UpVector.Y < 0.9995 then
				continue
			end
			local hx = math.abs(cf.RightVector.X) * s.X / 2 + math.abs(cf.LookVector.X) * s.Z / 2
			local hz = math.abs(cf.RightVector.Z) * s.X / 2 + math.abs(cf.LookVector.Z) * s.Z / 2
			it = {
				part = d, index = #items + 1,
				thin = allowed and s.Y <= THIN,
				movable = allowed and s.Y <= MOVABLE,
				top = p.Y + s.Y / 2,
				x0 = p.X - hx,
				x1 = p.X + hx,
				z0 = p.Z - hz,
				z1 = p.Z + hz,
				done = false,
				dead = false,
				round = false,
			}
		elseif d.Shape == Enum.PartType.Cylinder then
			-- v13: 바닥에 눕혀 깐 원판 (축이 세로 = RightVector가 위). 바닥 원형 무늬·사진 자리 표시 등
			if math.abs(cf.RightVector.Y) < 0.9995 or s.X > MOVABLE then
				continue
			end
			local r = math.min(s.Y, s.Z) / 2
			it = {
				part = d, index = #items + 1,
				thin = false,
				movable = allowed,
				top = p.Y + s.X / 2,
				x0 = p.X - r,
				x1 = p.X + r,
				z0 = p.Z - r,
				z1 = p.Z + r,
				done = false,
				dead = false,
				round = true,
			}
		else
			continue
		end
		table.insert(items, it)
		for i = math.floor(it.x0 / CELL), math.floor(it.x1 / CELL) do
			for j = math.floor(it.z0 / CELL), math.floor(it.z1 / CELL) do
				local k = key(i, j)
				local list = grid[k]
				if not list then
					list = {}
					grid[k] = list
				end
				table.insert(list, it)
			end
		end
	end

	local function neighbours(it: Item): { Item }
		local seen: { [Item]: boolean } = {}
		local out: { Item } = {}
		for i = math.floor(it.x0 / CELL), math.floor(it.x1 / CELL) do
			for j = math.floor(it.z0 / CELL), math.floor(it.z1 / CELL) do
				local cell: { Item } = grid[key(i, j)] or EMPTY
				for _, o in cell do
					if o ~= it and not seen[o] and not o.dead then
						seen[o] = true
						if
							o.x0 < it.x1 - 0.05
							and it.x0 < o.x1 - 0.05
							and o.z0 < it.z1 - 0.05
							and it.z0 < o.z1 - 0.05 and math.abs(it.top-o.top) < 0.55 and overlaps(it,o)
						then
							table.insert(out, o)
						end
					end
				end
			end
		end
		return out
	end

	-- 1) 완전히 덮인 얇은 판 지우기
	local removed = 0
	for _, it in items do
		if not it.thin then
			continue
		end
		for _, o in neighbours(it) do
			local covers = not o.round and contains(o,it)
				and o.part.Transparency == 0
				and o.top >= it.top - 0.001
				and o.top - it.top < 0.5
				and o.top - o.part.Size.Y <= it.top + 0.001
				and o.x0 <= it.x0 + 0.02
				and o.x1 >= it.x1 - 0.02
				and o.z0 <= it.z0 + 0.02
				and o.z1 >= it.z1 - 0.02
				and not (o.top == it.top and o.part.Size.Y <= it.part.Size.Y and o.thin) -- 같은 판끼리 서로 지우지 않게
			if covers then
				it.dead = true
				removed += 1
				it.part:Destroy()
				break
			end
		end
	end

	-- 2) 아래부터 차례로 겹친 판 위로 살짝 올리기
	local order: {Item} = {}
	for _, it in items do
		if not it.dead then
			table.insert(order, it)
		end
	end
	table.sort(order, function(a, b)
		if a.movable ~= b.movable then return not a.movable end
		if a.top == b.top then
			local areaA, areaB = a.part.Size.X * a.part.Size.Z, b.part.Size.X * b.part.Size.Z
			if areaA == areaB then return a.index < b.index end
			return areaA > areaB
		end
		return a.top < b.top
	end)
	local raised = 0
	for _, it in order do
		if it.movable then
			-- 먼저 놓인 판 중 겹치고 높이가 STEP 안쪽인 게 있으면 그 위로 (올린 뒤 또 걸리면 반복)
			local start = it.top
			local near = neighbours(it)
			for _ = 1, 12 do
				local need = it.top
				for _, o in near do
					if o.done and o.top > it.top - STEP + 0.001 and o.top < it.top + STEP - 0.001 then
						need = math.max(need, o.top + STEP)
					end
				end
				if need <= it.top + 0.001 then
					break
				end
				it.top = need
			end
			local dy = it.top - start
			if dy > 0.001 and dy <= MAX_RAISE then
				it.part.CFrame = it.part.CFrame + Vector3.new(0, dy, 0)
				raised += 1
			else
				it.top = start
			end
		end
		it.done = true
	end
	return removed, raised
end

return FloorLayers
