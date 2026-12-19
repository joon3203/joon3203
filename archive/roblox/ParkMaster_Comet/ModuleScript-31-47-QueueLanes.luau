--!strict
--[[
	QueueLanes — 놀이기구 입구 대기줄 (RideDefs.Queue 기준).

	  일반 줄: 빨간 벨벳 로프 지그재그 3줄 + 붉은 카펫. 안에 들어가면 대기열 등록 (RideService가 구역 검사)
	  패스트 레인: 옆의 금색 로프 한 줄 (드림패스 보유자만, 아니면 RideService가 구매 창 + 밖으로)
	  입구 간판: "대기 N명 · 약 M분" (클라이언트가 workspace.ParkRides.<Id> Attribute로 갱신)

	구역 파트(투명): Name "QueueZone", Attribute Park_QueueRide = Id, Park_QueueLane = "Regular" | "Fast"
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RideDefs = require(ReplicatedStorage.Game.RideDefs)
local Kit = require(script.Parent.Kit)

local QueueLanes = {}

local ROPE = Color3.fromRGB(170, 24, 44)
local GOLD = Kit.C.Gold
local CARPET = Color3.fromRGB(150, 40, 50)

local function stanchionLine(parent: Instance, a: Vector3, b: Vector3, rope: Color3)
	local len = (b - a).Magnitude
	local n = math.max(1, math.floor(len / 4))
	local prev: Vector3? = nil
	for k = 0, n do
		local p = a:Lerp(b, k / n)
		Kit.Part(
			parent,
			"Stanchion",
			Vector3.new(0.35, 3.2, 0.35),
			CFrame.new(p + Vector3.new(0, 1.6, 0)),
			GOLD,
			Enum.Material.Metal
		)
		Kit.Shape(
			Kit.Deco(
				parent,
				"StanchionBase",
				Vector3.new(0.2, 1.2, 1.2),
				CFrame.new(p + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				GOLD,
				Enum.Material.Metal
			),
			Enum.PartType.Cylinder
		)
		if prev then
			local q = prev :: Vector3
			-- 처진 로프 (가운데가 살짝 내려감)
			local mid = (q + p) / 2 + Vector3.new(0, 2.5, 0)
			Kit.Rod(parent, "Rope", q + Vector3.new(0, 2.9, 0), mid, 0.12, rope)
			Kit.Rod(parent, "Rope", mid, p + Vector3.new(0, 2.9, 0), 0.12, rope)
		end
		prev = p
	end
	-- 사람이 줄을 넘지 않게 투명 벽
	local mid = (a + b) / 2
	Kit.Invisible(
		parent,
		"LaneBlock",
		Vector3.new(0.4, 5, len),
		CFrame.lookAt(mid + Vector3.new(0, 2.5, 0), b + Vector3.new(0, 2.5, 0))
	)
end

local function lane(parent: Instance, def: RideDefs.RideDef)
	local q = def.Queue :: RideDefs.Queue
	local m = Kit.Model(parent, "Queue_" .. def.Id)
	local base = Kit.Face(q.Center, q.Facing) -- 정면(LookVector) = 입구 쪽
	local w, d = q.W, q.D
	local function at(x: number, z: number): Vector3
		return (base * CFrame.new(x, 0, z)).Position
	end
	-- 카펫 바닥
	Kit.Deco(m, "Carpet", Vector3.new(w, 0.12, d), base * CFrame.new(0, 0.08, 0), CARPET, Enum.Material.Fabric)
	-- 바깥 테두리 (입구 = 정면 오른쪽 끝, 탑승구 = 뒤쪽 왼쪽 끝)
	stanchionLine(m, at(-w / 2, -d / 2), at(w / 2 - 3, -d / 2), ROPE)
	stanchionLine(m, at(-w / 2, d / 2), at(w / 2, d / 2), ROPE)
	stanchionLine(m, at(-w / 2, -d / 2), at(-w / 2, d / 2 - 3), ROPE)
	stanchionLine(m, at(w / 2, -d / 2), at(w / 2, d / 2), ROPE)
	-- 안쪽 지그재그 2줄 (번갈아 한쪽 끝을 비움)
	stanchionLine(m, at(-w / 2 + 3, -d / 6), at(w / 2, -d / 6), ROPE)
	stanchionLine(m, at(-w / 2, d / 6), at(w / 2 - 3, d / 6), ROPE)
	local zone = Kit.Invisible(m, "QueueZone", Vector3.new(w, 8, d), base * CFrame.new(0, 4, 0))
	zone.CanCollide = false
	zone:SetAttribute("Park_QueueRide", def.Id)
	zone:SetAttribute("Park_QueueLane", "Regular")
	-- 패스트 레인 (오른쪽 옆 한 줄, 금색 로프)
	local fx = w / 2 + 1.8
	Kit.Deco(
		m,
		"FastCarpet",
		Vector3.new(3.2, 0.12, d),
		base * CFrame.new(fx, 0.08, 0),
		Color3.fromRGB(240, 190, 70),
		Enum.Material.Fabric
	)
	stanchionLine(m, at(fx + 1.8, -d / 2), at(fx + 1.8, d / 2), GOLD)
	local fast = Kit.Invisible(m, "QueueZone", Vector3.new(3.2, 8, d), base * CFrame.new(fx, 4, 0))
	fast.CanCollide = false
	fast:SetAttribute("Park_QueueRide", def.Id)
	fast:SetAttribute("Park_QueueLane", "Fast")
	-- 패스트 레인 입구 프롬프트 (패스 없으면 구매 창)
	local gate = Kit.Invisible(m, "FastGate", Vector3.one, base * CFrame.new(fx, 3, -d / 2 - 1.5))
	gate.CanCollide = false
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "FastPass"
	p.HoldDuration = 0
	p.MaxActivationDistance = 8
	p.RequiresLineOfSight = false
	p:SetAttribute("Park_Prompt", "FastPass")
	p:SetAttribute("Park_RideId", def.Id)
	p.Parent = gate
	-- 입구 아치 간판 (대기 인원·시간은 클라이언트가 채움)
	local signCf = base * CFrame.new(0, 7.5, -d / 2 - 0.6)
	for _, sx in { -w / 2 - 0.4, w / 2 + 3.6 } do
		Kit.Part(
			m,
			"ArchPost",
			Vector3.new(0.7, 8.8, 0.7),
			base * CFrame.new(sx, 4.4, -d / 2 - 0.6),
			GOLD,
			Enum.Material.Metal
		)
	end
	Kit.Part(
		m,
		"ArchBeam",
		Vector3.new(w + 4.6, 0.7, 0.7),
		base * CFrame.new(1.6, 8.9, -d / 2 - 0.6),
		GOLD,
		Enum.Material.Metal
	)
	local board = Kit.Deco(
		m,
		"QueueBoard",
		Vector3.new(w + 3, 2.4, 0.3),
		signCf * CFrame.new(1.6, -0.3, 0),
		Color3.fromRGB(40, 24, 50)
	)
	board:SetAttribute("Park_QueueBoard", def.Id)
	local fastSign = Kit.Deco(
		m,
		"FastSign",
		Vector3.new(3.6, 1.2, 0.2),
		base * CFrame.new(fx, 5.6, -d / 2 - 0.7),
		Color3.fromRGB(240, 190, 70),
		Enum.Material.Neon
	)
	Kit.Text(fastSign, "⚡ FAST", { Face = Enum.NormalId.Back, TextColor = Color3.fromRGB(60, 30, 10) })
	Kit.Text(fastSign, "⚡ FAST", { Face = Enum.NormalId.Front, TextColor = Color3.fromRGB(60, 30, 10) })
	return m
end

function QueueLanes.Build(parent: Instance)
	local folder = Kit.Folder(parent, "QueueLanes")
	for _, def in RideDefs.List do
		if def.Queue then
			lane(folder, def)
		end
	end
	return folder
end

return QueueLanes
