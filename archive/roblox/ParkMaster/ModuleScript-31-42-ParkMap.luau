--!strict
--[[
	ParkMap — 맵 전체를 코드로 짓는다 (Workspace.ParkMap).
	이미 있으면(Studio에서 저장한 place) 다시 짓지 않는다.

	구성: Outdoor(땅·정문 광장·호수·다리·스카이라인) → Dome(실내 4층) → Island(성·스카이 드롭)
]]

local Log = require(game:GetService("ReplicatedStorage").Core.Shared.Log)
local Dome = require(script.Parent.Dome)
local Island = require(script.Parent.Island)
local Kit = require(script.Parent.Kit)
local Outdoor = require(script.Parent.Outdoor)

local ParkMap = {}

local function countParts(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

function ParkMap.Build(): Model
	local existing = workspace:FindFirstChild("ParkMap")
	if existing and existing:IsA("Model") then
		return existing
	end
	local started = os.clock()
	local root = Kit.Model(workspace, "ParkMap")
	Outdoor.Build(root)
	Dome.Build(root)
	Island.Build(root)
	Log.Info("ParkMap", "Built %d parts in %.2fs", countParts(root), os.clock() - started)
	return root
end

return ParkMap
