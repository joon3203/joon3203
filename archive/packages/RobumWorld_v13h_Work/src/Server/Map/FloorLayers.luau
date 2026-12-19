--!strict
--[[
	FloorLayers — 바닥 깜빡임(z-fighting) 없애기 (v11, 2026-12-06).

	맵을 다 지은 뒤 한 번. 바닥 위에 얇게 겹쳐 깐 판(줄눈·카펫·길 테두리·타일·문턱 등, 두께 ≤ 0.3)이
	거의 같은 높이에 겹치면 멀리서 볼 때 번갈아 깜빡인다. 그래서:
	  1) 다른 판에 완전히 덮여 안 보이는 얇은 판은 지운다 (예: 퍼레이드 길 밑에 깔린 줄눈)
	  2) 남은 낮은 판(두께 ≤ 1.2)은 아래부터 차례로, 먼저 놓인 겹친 판과 높이 차가 최소 STEP(0.08)이 되도록 살짝 올린다
	     (최대 MAX_RAISE까지 — 그 이상은 그대로 둠)
	기울어진 판·공·원기둥·쐐기는 건드리지 않는다. 돌려 놓은 판(옆으로 회전)은 바깥 사각형으로 계산.
]]

local FloorLayers = {}

local THIN = 0.3 -- 이 두께 이하만 "덮여서 안 보이면 지우기" 대상
local MOVABLE = 1.2 -- 이 두께 이하 판은 살짝 올릴 수 있음 (낮은 길·데크·턱 포함)
local STEP = 0.1 -- v13: 0.08은 멀리서 여전히 깜빡였음
local MAX_RAISE = 0.7 -- v13: 길이 여러 개 겹치는 교차점은 0.45로 모자랐음
local CELL = 16

type Item = {
	part: BasePart,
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

function FloorLayers.Run(root: Instance): (number, number)
	local items: { Item } = {}
	local grid: { [number]: { Item } } = {}
	for _, d in root:GetDescendants() do
		if not d:IsA("Part") or d.Transparency >= 0.95 then
			continue
		end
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
				part = d,
				thin = s.Y <= THIN,
				movable = s.Y <= MOVABLE
					and not string.find(d.Name, "Rail", 1, true)
					and not string.find(d.Name, "Track", 1, true),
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
				part = d,
				thin = false,
				movable = true,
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
							and it.z0 < o.z1 - 0.05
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
			local covers = not o.round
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
	local order = {}
	for _, it in items do
		if not it.dead then
			table.insert(order, it)
		end
	end
	table.sort(order, function(a, b)
		if a.top == b.top then
			return a.part.Size.X * a.part.Size.Z > b.part.Size.X * b.part.Size.Z -- 넓은 판이 아래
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
					if o.done and o.top > it.top - 0.35 and o.top < it.top + STEP - 0.001 then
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
