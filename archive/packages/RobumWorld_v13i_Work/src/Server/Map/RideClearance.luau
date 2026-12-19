--!strict
--[[
	RideClearance — 놀이기구가 맵 물건을 뚫고 지나가는 것 정리 (v11, 2026-12-05).

	맵을 다 지은 뒤 한 번: 기차형 놀이기구(레일)를 1.5스터드마다 따라가며 차+사람이 지나가는 상자
	(폭 6, 레일 위 0.8~7.5) 안에 걸리는 맵 부품을 찾는다.
	  - 작은 장식(가장 긴 변 ≤ 30): 그 장식 묶음(Model, 크기 ≤ 30)째 지운다 → 표지판·나무·화분이 레일을 막던 것
	  - 큰 구조물(바닥·벽·천장): 지우지 않고 로그만 남긴다 (개발자가 위치를 고친다) → ReportStructural
	놀이기구 자체(Rides·RideBlocks·QueueLanes)와 지형은 건드리지 않는다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local RideDefs = require(ReplicatedStorage.Game.RideDefs)

local RideClearance = {}

local STEP = 1.5
local SMALL = 30
RideClearance.Structural = {} :: { string }
RideClearance.Removed = {} :: { string }

local function size(inst: Instance): number
	if inst:IsA("BasePart") then
		return math.max(inst.Size.X, inst.Size.Y, inst.Size.Z)
	elseif inst:IsA("Model") then
		local _, s = inst:GetBoundingBox()
		return math.max(s.X, s.Y, s.Z)
	end
	return math.huge
end

function RideClearance.Run(root: Instance)
	local skip: { Instance } = {}
	for _, d in root:GetDescendants() do
		if d.Name == "Rides" or d.Name == "RideBlocks" or d.Name == "QueueLanes" then
			table.insert(skip, d)
		end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = false
	local removed, structural = 0, {}
	local seenBig: { [BasePart]: boolean } = {}
	for _, def in RideDefs.List do
		if def.Kind ~= "Train" then
			continue
		end
		local spline = RideDefs.Spline(def.Id)
		if not spline then
			continue
		end
		local n = math.floor(spline.Length / STEP)
		for i = 0, n do
			local cf = spline:At(i * STEP)
			local box = cf * CFrame.new(0, 4.15, 0)
			for _, part in workspace:GetPartBoundsInBox(box, Vector3.new(6, 6.7, STEP + 1), params) do
				if not part:IsDescendantOf(root) or not part.Parent then
					continue
				end
				if size(part) <= SMALL then
					-- 같은 장식 묶음째 (너무 크면 부품만)
					local group: Instance = part
					local m = part:FindFirstAncestorOfClass("Model")
					if m and m ~= root and size(m) <= SMALL and not m:FindFirstChildWhichIsA("Folder") then
						group = m
					end
					table.insert(RideClearance.Removed, def.Id .. " : " .. group:GetFullName())
					group:Destroy()
					removed += 1
				elseif not seenBig[part] then
					seenBig[part] = true
					local p = cf.Position
					table.insert(
						structural,
						string.format("%s @ (%.0f, %.0f, %.0f) : %s", def.Id, p.X, p.Y, p.Z, part:GetFullName())
					)
				end
			end
		end
	end
	RideClearance.Structural = structural
	Log.Info("RideClearance", "removed %d decor in ride paths, %d structural hits", removed, #structural)
	for _, line in structural do
		Log.Warn("RideClearance", "%s", line)
	end
end

return RideClearance
