--!strict
-- v13h: 회전목마와 바이킹의 바닥 경계만 보이는 난간으로 만든다.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Kit = require(script.Parent.Kit)

local RideBlocks = {}

local STEP = 4
local WIDTH = 7
local REACH = 7 -- 레일이 바닥에서 이 높이 안이면 걸어서 닿는다
local WALL_H = 18

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function block(parent: Instance, id: string, size: Vector3, cf: CFrame)
	local foot = cf * CFrame.new(0, -size.Y / 2, 0)
	local w, d = math.min(size.X, if size.X <= 1 then 0.24 else size.X), math.min(size.Z, if size.Z <= 1 then 0.24 else size.Z)
	local p = Kit.Part(parent, "RideBlock", Vector3.new(w, 3.2, d), foot * CFrame.new(0, 1.6, 0), Kit.C.Glass, Enum.Material.Glass, {Transparency = 0.58, Shadow = false})
	Kit.Deco(parent, "RideRim", Vector3.new(w + 0.08, 0.18, d + 0.08), foot * CFrame.new(0, 3.18, 0), Kit.C.Gold, Enum.Material.Metal)
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = false
	p:SetAttribute("Park_RideBlock", id)
end

-- p 바로 아래 걸을 수 있는 바닥 높이 (없으면 nil)
local function floorBelow(p: Vector3): number?
	local hit = workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -60, 0), rayParams)
	return if hit then hit.Position.Y else nil
end

local function _trackBlocks(parent: Instance, def: RideDefs.RideDef)
	local spline = RideDefs.Spline(def.Id)
	if not spline then
		return
	end
	local len = spline.Length
	local n = math.max(2, math.floor(len / STEP))
	-- 승하차장(출구·대기줄) 근처는 비워 둔다: 사람이 걸어 들어가 타는 곳
	local exit = RideDefs.World(def, def.Exit)
	local q = def.Queue
	local qc = if q then q.Center else nil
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
		local a = spline:At(i / n * len).Position
		local b = spline:At((i + 1) / n * len).Position
		local mid = (a + b) / 2
		if nearStation(mid) then
			continue
		end
		local floorY = floorBelow(Vector3.new(mid.X, math.min(a.Y, b.Y), mid.Z))
		if not floorY or mid.Y - floorY > REACH then
			continue
		end
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local horiz = flat.Magnitude
		local look = if horiz > 0.05 then flat.Unit else Vector3.new(0, 0, 1)
		local top = math.max(floorY + WALL_H, mid.Y + 10)
		local h = top - floorY
		local center = Vector3.new(mid.X, floorY + h / 2, mid.Z)
		block(parent, def.Id, Vector3.new(WIDTH, h, math.max(horiz, 1) + 0.8), CFrame.lookAt(center, center + look))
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
		local p = center + Vector3.new(math.cos(a) * radius, WALL_H / 2, math.sin(a) * radius)
		block(parent, def.Id, Vector3.new(seg, WALL_H, 0.8), CFrame.lookAt(p, Vector3.new(center.X, p.Y, center.Z)))
	end
end

local function swingBox(parent: Instance, def: RideDefs.RideDef)
	-- 360° 회전: 축을 중심으로 (팔 + 배 높이) 반지름 원 전체. 4면 벽 (뚜껑 없음, 벽이 축보다 높다)
	local pivot = def.Pivot :: Vector3
	local reach = (def.Arm :: number) + 6
	local halfLen = (def.HullLength or 16) / 2 + 3
	local floorY = def.FloorY or (pivot.Y - (def.Arm :: number) - 4)
	local side = math.max(reach, halfLen) + 2
	local x1, x2 = pivot.X - side, pivot.X + side
	local z1, z2 = pivot.Z - (def.HullWidth or 6) / 2 - 4, pivot.Z + (def.HullWidth or 6) / 2 + 4
	local top = pivot.Y + reach + 6
	local h = top - floorY
	local y = floorY + h / 2
	block(parent, def.Id, Vector3.new(x2 - x1, h, 1), CFrame.new((x1 + x2) / 2, y, z1))
	block(parent, def.Id, Vector3.new(x2 - x1, h, 1), CFrame.new((x1 + x2) / 2, y, z2))
	block(parent, def.Id, Vector3.new(1, h, z2 - z1), CFrame.new(x1, y, (z1 + z2) / 2))
	block(parent, def.Id, Vector3.new(1, h, z2 - z1), CFrame.new(x2, y, (z1 + z2) / 2))
end

function RideBlocks.Build(parent: Instance)
	local folder = Kit.Folder(parent, "RideBlocks")
	rayParams.FilterDescendantsInstances = { parent }
	for _, def in RideDefs.List do
		-- v11: 투명벽은 놀이기구가 있는 자리(회전목마 원판·해적선 회전 범위)에만.
		--      기차형 레일을 따라 세우던 벽은 길을 막아서 뺐다 (레일 옆 길막 → RideClearance가 레일 쪽 장식을 치움)
		if def.Kind == "Carousel" then
			carouselWall(folder, def)
		elseif def.Kind == "Swing" then
			swingBox(folder, def)
		end
	end
	return folder
end

return RideBlocks
