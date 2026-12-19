--!strict
--[[
	ZoneTidy — v13d (2026-12-09) 놀이기구 구역에 끼어든 기둥·장식 정리. 맵을 다 지은 뒤 한 번.

	층 구도를 바꾸면서(v12·v13) 나중에 옮긴 놀이기구 위에 예전 자리 기준으로 지은 것들이 겹쳤음:
	  - 돔 기둥(링크 층부터 지붕까지 한 덩어리)이 사막의 모험 궁전 안·범퍼카 바닥·스타 크루저 대기줄을 꿰뚫음,
	    미라의 무덤 입구 바로 앞을 가림
	  - 지하층 가로등 줄이 범퍼카 경기장 안에, 지팡이 사탕이 바이킹 흔들리는 자리에, 나무·화분·가로등이 무덤 입구 앞에
	→ 기둥은 겹치는 층 구간만 빼고 나머지 구간으로 다시 세움 (위·아래 층에서는 그대로 보임)
	→ 작은 장식(가로등·벤치·화분·나무·사탕 등)은 구역 안(+여유)에 있으면 지움
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Game.Config)

local ZoneTidy = {}

local DECOR: { [string]: boolean } = {
	-- v13i: 무덤 안으로 외부 장식이 들어오지 않게 한다.
	BalloonCart = true,
	LampPost = true,
	Bench = true,
	Planter = true,
	CandyCane = true,
	TreeOakA = true,
	TreeOakB = true,
	TreeBlossom = true,
	TreePine = true,
	TreePalm = true,
	FlowerPot = true,
	TrashCan = true,
	GiftStack = true,
	SnowmanHD = true,
	BearTopiary = true,
	MushroomGrove = true,
	Signpost = true,
}
-- 장식이 원래 있어야 하는 넓은 광장형 구역은 건너뜀
local SKIP_ZONE: { [string]: boolean } = { WorldPlaza = true, PhotoTerrace = true, IceRink = true }

type Box = { cf: CFrame, size: Vector3, name: string }

local function isAttraction(inst: Instance): boolean
	local p = inst.Parent
	if p and (p.Name == "Rides" or p.Name == "RideBlocks" or p.Name == "QueueLanes") then
		return true
	end
	return inst:IsA("Model") and inst:GetAttribute("Park_Zone") ~= nil and not SKIP_ZONE[inst.Name]
end

local function zoneOf(part: Instance, root: Instance): Instance?
	local a: Instance? = part
	while a and a ~= root do
		if isAttraction(a) then
			return a
		end
		a = a.Parent
	end
	return nil
end

-- 설정 상자(X1..Z2, Y) → 여유를 둔 상자
local function cfgBox(name: string, b: { X1: number, X2: number, Z1: number, Z2: number, Y: number }, pad: number): Box
	return {
		cf = CFrame.new((b.X1 + b.X2) / 2, b.Y + 10, (b.Z1 + b.Z2) / 2),
		size = Vector3.new(b.X2 - b.X1 + pad * 2, 20, b.Z2 - b.Z1 + pad * 2),
		name = name,
	}
end

local function inBox(p: Vector3, box: Box): boolean
	local l = box.cf:PointToObjectSpace(p)
	return math.abs(l.X) <= box.size.X / 2 and math.abs(l.Y) <= box.size.Y / 2 and math.abs(l.Z) <= box.size.Z / 2
end

local function zoneBoxes(root: Instance): { Box }
	local boxes: { Box } = {}
	for _, d in root:GetDescendants() do
		-- 대기줄은 입구 양옆 장식(지팡이 사탕 등)이 일부러 놓여 있어서 뺌
		if d:IsA("Model") and isAttraction(d) and not (d.Parent and d.Parent.Name == "QueueLanes") then
			local cf, size = d:GetBoundingBox()
			if size.X * size.Z < 8000 then
				table.insert(boxes, { cf = cf, size = size + Vector3.new(0, 4, 0), name = d.Name })
			end
		end
	end
	local map = Config.Game.Map
	table.insert(boxes, cfgBox("BumperCars", map.Bumper, 3))
	-- 무덤 입구(남쪽 z1 쪽) 앞 광장까지 비움
	table.insert(boxes, cfgBox("MummyTomb", map.Mummy, 14))
	return boxes
end

------------------------------------------------------------------------
-- 기둥
------------------------------------------------------------------------

local function tidyColumns(root: Instance, boxes: { Box }): number
	local dome = root:FindFirstChild("DreamDome")
	local cols = dome and dome:FindFirstChild("Columns")
	if not cols then
		return 0
	end
	local D = Config.Game.Map.Dome
	local floors = D.FloorY -- {0, -24, -48, -72}
	-- 층 구간 (아래 → 위): B4, B3, B2, B1, 1F
	local bands = {
		{ D.B1Y, floors[4] },
		{ floors[4], floors[3] },
		{ floors[3], floors[2] },
		{ floors[2], floors[1] },
		{ floors[1], D.WallTop },
	}
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { cols }
	params.RespectCanCollide = false
	local changed = 0
	for _, col in cols:GetChildren() do
		if col.Name ~= "Column" or not col:IsA("BasePart") then
			continue
		end
		local x, z = col.Position.X, col.Position.Z
		local radius = math.min(col.Size.Y, col.Size.Z) / 2
		local cut: { [number]: number } = {} -- 구간 번호 → 이 높이까지 비움 (그 위는 남김)
		for i, band in bands do
			local lo, hi = band[1], band[2]
			local probe = CFrame.new(x, (lo + hi) / 2, z)
			local size = Vector3.new(radius * 2 - 0.6, hi - lo - 1, radius * 2 - 0.6)
			local top = -math.huge
			local building = true -- 겹친 게 지붕 있는 건물(사막 궁전)뿐일 때만 지붕 위 기둥을 남김
			for _, part in workspace:GetPartBoundsInBox(probe, size, params) do
				local zone = zoneOf(part, root)
				if zone then
					top = math.max(top, part.Position.Y + part.Size.Y / 2)
					if zone.Name ~= "DesertPalace" then
						building = false
					end
				end
			end
			for _, box in boxes do
				if box.name == "MummyTomb" or box.name == "BumperCars" then
					if inBox(Vector3.new(x, (lo + hi) / 2, z), box) then
						top = hi
					end
				end
			end
			if top > -math.huge then
				-- 1F처럼 높은 구간은 겹친 건물 지붕까지만 비우고 그 위는 남김 (지붕 위로 기둥이 이어짐)
				cut[i] = if building and hi - top > 8 then math.min(top + 0.5, hi) else hi
			end
		end
		if next(cut) == nil then
			continue
		end
		changed += 1
		-- 남길 구간들
		local keep: { { number } } = {}
		for i, band in bands do
			local lo, hi = band[1], band[2]
			local c = cut[i]
			if c then
				if c < hi - 0.1 then
					table.insert(keep, { c, hi })
				end
			else
				table.insert(keep, { lo, hi })
			end
		end
		-- 이어진 구간 합치기
		local merged: { { number } } = {}
		for _, k in keep do
			local last = merged[#merged]
			if last and math.abs(last[2] - k[1]) < 0.01 then
				last[2] = k[2]
			else
				table.insert(merged, { k[1], k[2] })
			end
		end
		for _, seg in merged do
			local piece = col:Clone()
			local h = seg[2] - seg[1]
			piece.Size = Vector3.new(h, col.Size.Y, col.Size.Z)
			piece.CFrame = CFrame.new(x, seg[1] + h / 2, z) * CFrame.Angles(0, 0, math.rad(90))
			piece.Parent = cols
		end
		-- 비운 구간 바닥의 금테·받침도 치움
		for _, other in cols:GetChildren() do
			if other ~= col and other:IsA("BasePart") and (other.Name == "Ring" or other.Name == "ColumnBase") then
				local p = other.Position
				if math.abs(p.X - x) < 0.5 and math.abs(p.Z - z) < 0.5 then
					for i, band in bands do
						if cut[i] and p.Y >= band[1] - 0.1 and p.Y < band[1] + 2 then
							other:Destroy()
							break
						end
					end
				end
			end
		end
		col:Destroy()
	end
	return changed
end

------------------------------------------------------------------------
-- 작은 장식
------------------------------------------------------------------------

local function tidyDecor(root: Instance, boxes: { Box }): number
	local victims: { Instance } = {}
	local seen: { [Instance]: boolean } = {}
	for _, d in root:GetDescendants() do
		if not (d:IsA("Model") and DECOR[d.Name]) or seen[d] then
			continue
		end
		-- 가장 바깥 장식 모델만
		local parent = d.Parent
		if parent and parent:IsA("Model") and DECOR[parent.Name] then
			continue
		end
		if zoneOf(d, root) then
			continue -- 놀이기구에 딸린 장식
		end
		local p = d:GetPivot().Position
		for _, box in boxes do
			if inBox(p, box) then
				seen[d] = true
				table.insert(victims, d)
				break
			end
		end
	end
	for _, v in victims do
		v:Destroy()
	end
	return #victims
end

function ZoneTidy.Run(root: Instance): (number, number)
	local boxes = zoneBoxes(root)
	local cols = tidyColumns(root, boxes)
	local decor = tidyDecor(root, boxes)
	return cols, decor
end

return ZoneTidy
