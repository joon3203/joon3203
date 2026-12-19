--!strict
--[[
	ParkMap — 맵 전체를 코드로 짓는다 (Workspace.ParkMap).
	이미 있으면(Studio에서 저장한 place) 다시 짓지 않는다.

	구성: Outdoor(땅·정문 광장·호수·다리·스카이라인) → Dome(실내 4층) → Island(성·스카이 드롭)
]]

local Log = require(game:GetService("ReplicatedStorage").Core.Shared.Log)
local Dome = require(script.Parent.Dome)
local Island = require(script.Parent.Island)
local RideClearance = require(script.Parent.RideClearance)
local Solidify = require(script.Parent.Solidify)
local ZoneTidy = require(script.Parent.ZoneTidy)
local FloorLayers = require(script.Parent.FloorLayers)
local Christmas = require(script.Parent.Christmas)
local Config = require(game:GetService("ReplicatedStorage").Game.Config)
local Kit = require(script.Parent.Kit)
local Outdoor = require(script.Parent.Outdoor)
local GroundLift = require(script.Parent.GroundLift)
local DesertVoyage = require(script.Parent.DesertVoyage)
local HallDecor = require(script.Parent.HallDecor)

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
	-- v12: 바깥 구역은 나중에 GroundLift로 통째로 올린다 → Terrain 물은 미리 그 높이로
	Kit.TerrainLift = Config.Game.Map.Dome.GroundY
	Outdoor.Build(root)
	Kit.TerrainLift = 0
	Dome.Build(root)
	Kit.TerrainLift = Config.Game.Map.Dome.GroundY
	Island.Build(root)
	Kit.TerrainLift = 0
	-- v11: 크리스마스 테마 (트리·지팡이·리스·눈 바닥)
	Christmas.Apply(root, Config.Game.Map.Dome.HalfZ)
	-- v13: 닫힌 사막의 모험 궁전 안에 들어간 장식(눈사람·눈밭·광장 섬 등) 치우기
	Log.Info("ParkMap", "DesertVoyage: %d stray decor removed", DesertVoyage.ClearInside(root))
	-- v12: 층 구도 뒤집기 — 바깥을 맨 위층 높이로 올려 정문 층이 맨 위, 나머지는 지하처럼
	Log.Info("ParkMap", "GroundLift: %d outdoor groups raised", GroundLift.Run(root))
	-- v13: 1F와 같은 넓이가 된 지하층 빈 바닥 채우기 (B1·B2·B3)
	local dome = root:FindFirstChild("DreamDome") or root
	for f = 2, 4 do
		local n = HallDecor.FillFloor(root, dome, Config.Game.Map.Dome.FloorY[f], 900 + f)
		Log.Info("ParkMap", "FloorFill %s: %d islands", Config.Game.Map.Dome.FloorNames[f], n)
	end
	-- v11: 놀이기구 레일을 막는 장식 치우기 (구조물은 로그)
	RideClearance.Run(root)
	-- v13d: 놀이기구 구역을 꿰뚫는 돔 기둥·끼어든 가로등/나무 정리
	local tidyCols, tidyDecor = ZoneTidy.Run(root)
	Log.Info("ParkMap", "ZoneTidy: %d columns cut, %d decor removed", tidyCols, tidyDecor)
	-- v12: 자잘한 장식도 전부 부딪히게 (v11 Declutter의 충돌 끄기는 없앰)
	Log.Info("ParkMap", "Solidify: %d props made solid", Solidify.Run(root))
	-- v11: 바닥에 겹쳐 깐 얇은 판 깜빡임 없애기
	local removed, raised = FloorLayers.Run(root)
	Log.Info("ParkMap", "FloorLayers: %d hidden removed, %d lifted", removed, raised)
	Log.Info("ParkMap", "Built %d parts in %.2fs", countParts(root), os.clock() - started)
	return root
end

return ParkMap
