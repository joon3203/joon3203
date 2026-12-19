--!strict
--[[
	GroundLift — v12 (2026-12-09) 층 구도 뒤집기.

	바깥(정문 광장·호숫가·구름다리·로범 아일랜드·바깥 크리스마스 장식)을 Config.Game.Map.Dome.GroundY만큼
	통째로 올린다. 정문이 돔의 맨 위층(예전 4F = 이제 1F)에 붙고, 돔 안 나머지 층은 그 아래 지하처럼 된다.
	돔 안 좌표·놀이기구·엘리베이터는 그대로라 런타임 코드는 바꿀 게 없다.

	Terrain 물(호수·분수)은 옮길 수 없어서 Outdoor/Island를 지을 때 Kit.TerrainLift로 미리 높여 채운다.
]]

local Config = require(game:GetService("ReplicatedStorage").Game.Config)
local Kit = require(script.Parent.Kit)

local GroundLift = {}

local D = Config.Game.Map.Dome

local function outsideDome(p: Vector3): boolean
	return math.abs(p.X) > D.HalfX + 1.5 or math.abs(p.Z) > D.HalfZ + 1.5
end

local function lift(inst: Instance, dy: number)
	if inst:IsA("Model") then
		inst:PivotTo(inst:GetPivot() + Vector3.new(0, dy, 0))
	elseif inst:IsA("BasePart") then
		inst.CFrame += Vector3.new(0, dy, 0)
	elseif inst:IsA("Folder") then
		for _, c in inst:GetChildren() do
			lift(c, dy)
		end
	end
end

local function pivotOf(inst: Instance): Vector3?
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

function GroundLift.Run(root: Instance): number
	local dy = D.GroundY
	local n = 0
	if dy == 0 then
		return 0 -- v13: 바깥 땅이 다시 1F 높이(0) → 올릴 것 없음
	end
	for _, name in { "Outdoor", "RomanceIsland" } do
		local m = root:FindFirstChild(name)
		if m then
			lift(m, dy)
			n += 1
		end
	end
	-- 크리스마스 장식: 돔 밖에 있는 것만
	local xmas = root:FindFirstChild("Christmas")
	if xmas then
		for _, c in xmas:GetChildren() do
			local p = pivotOf(c)
			if p and outsideDome(p) then
				lift(c, dy)
				n += 1
			end
		end
	end
	-- 북문 → 구름다리 머리까지 바깥 길 (북문이 스타 크루저 건물 옆 x = -84로 옮겨짐)
	local walk = Kit.Folder(root, "NorthWalk")
	local a = Vector3.new(-84, dy, -D.HalfZ - 2)
	local b = Vector3.new(0, dy, Config.Game.Map.Lake.Z1 + 4)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	Kit.Part(
		walk,
		"NorthPath",
		Vector3.new(14, 0.4, len + 14),
		CFrame.lookAt(mid, b) * CFrame.new(0, 0.2, 0),
		Color3.fromRGB(214, 200, 186),
		Enum.Material.Cobblestone
	)
	return n
end

return GroundLift
