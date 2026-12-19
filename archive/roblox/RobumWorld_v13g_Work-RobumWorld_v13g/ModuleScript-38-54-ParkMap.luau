--!strict
-- v13f: 정문과 관람차를 왕복하는 이동 지점을 둔다.
-- v13e: 이동 경로와 겹치지 않는 겨울 장식을 추가한다.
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

-- v13e: 충돌·층 정리 후에만 광학 장식을 더해 기존 길과 탑승 구역을 보존한다.
local function festival(root: Model)
	local group = Kit.Folder(root, "WinterLights")
	local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
	local gold = Color3.fromRGB(220, 169, 84)
	local ivory = Color3.fromRGB(255, 226, 164)
	local ink = Color3.fromRGB(24, 43, 73)
	local mint = Color3.fromRGB(131, 237, 233)
	local rose = Color3.fromRGB(252, 157, 160)
	local metal, glow = Enum.Material.Metal, Enum.Material.Neon
	local tau = 2 * math.pi
	local function gem(p: Vector3, d: number, color: Color3): BasePart
		local piece = Kit.Deco(group, "Pearl", v(d,d,d), cf(p), color, glow)
		return Kit.Shape(piece, Enum.PartType.Ball)
	end
	local function trim(a: Vector3, b: Vector3, w: number, color: Color3, mat: Enum.Material): BasePart
		return Kit.Beam(group, "Filigree", a, b, w, w, color, mat, false)
	end
	local function star(p: Vector3, r: number)
		for i = 0, 3 do
			local a = i * tau / 8
			local h = if i % 2 == 0 then r else r * 0.6
			local delta = v(math.cos(a),math.sin(a),0) * h
			trim(p-delta,p+delta,0.23,ivory,glow)
		end
		gem(p, r*0.52, ivory)
	end

	-- 양면 천문 시계. 열기구 항로와 떨어진 중앙 용마루에 매단다.
	local pivot = v(0, 92, 0)
	for _, x in { -12, 12 } do
		trim(v(x,108,0),v(x,162,0),0.42,gold,metal)
		trim(v(x,108,0),v(0,135,0),0.31,gold,metal)
	end
	local function dial(d: number, depth: number, color: Color3, mat: Enum.Material)
		Kit.Shape(Kit.Deco(group,"Dial",v(depth,d,d),cf(pivot)*rot(0,math.pi/2,0),color,mat),Enum.PartType.Cylinder)
	end
	dial(42,2.8,gold,metal)
	dial(40.8,3.0,ivory,glow)
	dial(39.6,3.3,ink,metal)
	dial(27,3.5,gold,metal)
	dial(26.3,3.7,Color3.fromRGB(40,84,104),metal)
	for k = 0, 23 do
		local a = k*tau/24
		local n = v(math.sin(a),math.cos(a),0)
		local p = pivot+n*23
		trim(pivot+n*20.8,p,0.34,gold,metal)
		gem(p,if k%3==0 then 2.1 else 0.92,if k%3==0 then ivory else mint)
		for side = -1, 1, 2 do
			local center = pivot+v(0,0,side*1.85)
			local len = if k%2==0 then 3.5 else 1.1
			trim(center+n*(18.4-len),center+n*18.4,0.55,ivory,glow)
		end
	end
	for side = -1, 1, 2 do
		for index = 1, 2 do
			local size = if index==1 then 10.5 else 15.5
			local origin = pivot+v(0,0,side*(2.2+index*0.4))
			local hand = Kit.Deco(group,"AstralHand",v(1.35-index*0.32,size,0.32),cf(origin+v(0,size/2,0)),if index==1 then rose else ivory,glow)
			hand:SetAttribute("DialCenter",origin)
			hand:SetAttribute("DialRate",side*(if index==1 then 1/12 else 1))
		end
		gem(pivot+v(0,0,3*side),2.6,ivory)
	end
	star(v(0,121,0),4)
	for i = -2, 2 do
		local x = i*6
		local y = 54+math.abs(i)*4
		trim(v(x,76,0),v(x,y,0),0.15,gold,metal)
		star(v(x,y,0),if i==0 then 4 else 2.2)
	end

	-- 정문 캐노피부터 개찰구까지. 지면에는 얇은 띠만 두고 아치 아래 13스터드를 비운다.
	for side = -1, 1, 2 do
		local x = 19*side
		Kit.Deco(group,"Inlay",v(0.48,0.04,44),cf(x,0.195,237),gold,metal)
		for i = 0, 4 do
			local z = 216+i*10
			local foot = v(x,0.2,z)
			trim(foot,foot+v(0,16,0),0.7,ink,metal)
			for _, h in { 1, 13, 16 } do
				Kit.Deco(group,"Capital",v(1.28,0.6,1.28),cf(x,h,z),gold,metal)
			end
			gem(v(x,17,z),1.35,ivory)
			if i<4 then
				for j = 0, 5 do
					local function arch(k:number): Vector3
						local a = math.pi*k/6
						return v(x,13+3*math.sin(a),z+5-5*math.cos(a))
					end
					trim(arch(j),arch(j+1),0.36,gold,metal)
				end
			end
		end
	end
	for i = 0, 4 do
		local z = 216+i*10
		for j = 0, 11 do
			local function bow(k:number):Vector3
				local a = math.pi*k/12
				return v(19*math.cos(a),16+6*math.sin(a),z)
			end
			trim(bow(j),bow(j+1),0.33,if i%2==0 then ivory else gold,if i%2==0 then glow else metal)
		end
		trim(v(0,22,z),v(0,19,z),0.14,gold,metal)
		star(v(0,18.7,z),1.55)
	end

	-- 구름다리의 빛 물결과 성의 야간 조명. 낮에는 금색 구조만 강조한다.
	local map = Config.Game.Map
	local island = map.Island.Center
	for i = 0, 4 do
		local t = (i+0.5)/5
		local z = (map.Lake.Z1+2)*(1-t)+(island.Z+map.Island.Radius-4)*t
		local y = 0.2+7*math.sin(t*math.pi)
		local function bow(k:number):Vector3
			local a = math.pi*k/12
			return v(10.3*math.cos(a),y+9+9*math.sin(a),z)
		end
		for j = 0, 11 do
			local beam = trim(bow(j),bow(j+1),0.28,ivory,glow)
			beam:SetAttribute("WavePhase",i*0.95+math.abs(j-5.5)*0.28)
		end
		for side = -1, 1, 2 do
			trim(v(side*10.3,y,z),v(side*10.3,y+9,z),0.52,gold,metal)
		end
		star(v(0,y+18,z),1.7)
	end
	for side = -1, 1, 2 do
		for j = 1, 3 do
			local pos = island+v(side*(j*10+2),6,-25)
			local jewel = gem(pos,1.25,if j==2 then rose else mint)
			Kit.Light(jewel,29,1.65,if j==2 then rose else mint)
		end
	end

	-- B4 기존 팔각 벽의 실제 면과 나란히 양쪽 장식을 붙인다. 유리와 출입문은 그대로 둔다.
	local pit = root:FindFirstChild("RinkPit",true)
	if pit then
		for _, wall in pit:GetDescendants() do
			if not wall:IsA("BasePart") or wall.Name~="PitWall" or wall.Size.Y<11 then continue end
			wall.Color = Color3.fromRGB(63,112,149)
			local length = wall.Size.Z
			local count = math.max(1,math.floor(length/15+0.5))
			for side = -1, 1, 2 do
				local function at(s:number,h:number,depth:number): Vector3
					local p = wall.CFrame:PointToWorldSpace(v(side*(wall.Size.X/2+depth),0,s))
					return v(p.X,map.Dome.B1Y+h,p.Z)
				end
				local endZ = length/2-0.35
				for _,h in {13.2,21.1} do
					trim(at(-endZ,h,0.12),at(endZ,h,0.12),0.22,gold,metal)
				end
				for k = 1, count do
					local s = length*((k-0.5)/count-0.5)
					local w = length/count*0.45
					local drop = if k%2==0 then 15 else 16
					trim(at(s-w,20,0.2),at(s,drop,0.2),0.2,mint,glow)
					trim(at(s,drop,0.2),at(s+w,20,0.2),0.2,mint,glow)
					local p = at(s,18.7,0.28)
					Kit.Deco(group,"Crystal",v(0.19,1.8,1.8),cf(p)*wall.CFrame.Rotation*rot(math.pi/4,0,0),ivory,glow)
				end
			end
		end
	end
	-- v13e: 정문과 탑 사이의 긴 이동을 줄인다. 목적지는 서버가 정하고 대기·탑승 중에는 잠근다.
	local function stop(at: Vector3, direction: Vector3, kind: string, destination: Vector3)
		local base = Kit.Face(at,direction)
		local post = Kit.Deco(group,"ExpressPost",v(0.65,8,0.65),base*cf(0,4,0),ink,metal)
		local board = Kit.Deco(group,"ExpressBoard",v(11,2.7,0.45),base*cf(0,7,0),ink,metal)
		Kit.Deco(group,"ExpressFrame",v(11.5,3.15,0.35),base*cf(0,7,0.15),gold,metal)
		local jewel = gem(at+v(0,9.3,0),1.45,mint)
		Kit.Light(jewel,12,1,mint)
		Kit.Text(board,"",{Light=true,TextColor=ivory,Font=Enum.Font.GothamBold})
		local label = board:FindFirstChildWhichIsA("TextLabel",true)
		if label then label.Name = kind end
		local prompt = Instance.new("ProximityPrompt")
		prompt:SetAttribute("Park_Prompt",kind)
		prompt.MaxActivationDistance = 10
		prompt.HoldDuration = 0.4
		prompt.RequiresLineOfSight = false
		prompt.Parent = board
		prompt.Triggered:Connect(function(player:Player)
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not char or not hrp or not hrp:IsA("BasePart") or hrp.Anchored then return end
			if not hum or hum.Sit or hum.Health<=0 or (hrp.Position-post.Position).Magnitude>13 then return end
			if player:GetAttribute("Park_Ride") or player:GetAttribute("Park_Bumper") or player:GetAttribute("Park_QueueRide") then return end
			hrp.AssemblyLinearVelocity = Vector3.zero
			char:PivotTo(cf(destination))
		end)
	end
	stop(map.Spawn+v(15,0.15,-6),v(-1,0,0.65),"Wheel_Name",v(-152,4,-240))
	stop(v(-138,0.45,-243),v(-1,0,0.65),"ExpressGate",map.Spawn+v(0,4,0))
	stop(map.Spawn+v(-15,0.15,-6),v(1,0,0.65),"ExpressDrop",island+v(-86,4,-6))
	stop(island+v(-99,0.8,-10),v(1,0,0.65),"ExpressGate",map.Spawn+v(0,4,0))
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
	festival(root)
	Log.Info("ParkMap", "Built %d parts in %.2fs", countParts(root), os.clock() - started)
	return root
end

return ParkMap
