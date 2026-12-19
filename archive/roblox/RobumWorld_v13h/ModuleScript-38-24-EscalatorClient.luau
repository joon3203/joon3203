--!strict
--[[
	EscalatorClient — 에스컬레이터 디딤판이 실제로 흘러가는 모습 (v11, 2026-12-06).

	  서버 Dome이 레인마다 Folder "EscLane"을 만들고 Attribute를 붙인다:
	    Park_EscA (출발점) → Park_EscB (도착점), Park_EscWidth (디딤판 폭)
	  여기서 레인마다 디딤판(철판 + 노란 안전선)을 2.2스터드 간격으로 만들어
	  A→B 방향으로 계속 흘려 보낸다 (끝에 닿으면 처음으로). 속도는 서버 컨베이어와 같은 7.
	  사람을 실어 나르는 건 서버 경사면(WedgePart.AssemblyLinearVelocity)이고, 이건 보이는 것만.
	  화면에서 멀리 있는 레인(120스터드 밖)은 움직이지 않는다.
]]

local RunService = game:GetService("RunService")

local EscalatorClient = {}

local SPEED = 7
local GAP = 2.2
local FAR = 120

type Lane = { a: Vector3, b: Vector3, len: number, cf: CFrame, steps: { BasePart }, center: Vector3 }

local lanes: { Lane } = {}
local folder: Folder = nil :: any
local clock = 0
local parts: { BasePart } = {}
local cframes: { CFrame } = {}

local function step(name: string, size: Vector3, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Parent = folder
	return p
end

local function addLane(f: Instance)
	local a = f:GetAttribute("Park_EscA")
	local b = f:GetAttribute("Park_EscB")
	local w = f:GetAttribute("Park_EscWidth")
	if typeof(a) ~= "Vector3" or typeof(b) ~= "Vector3" or type(w) ~= "number" then
		return
	end
	local len = (b - a).Magnitude
	local lane: Lane = {
		a = a,
		b = b,
		len = len,
		cf = CFrame.lookAt(a, b),
		steps = {},
		center = (a + b) / 2,
	}
	for _ = 1, math.floor(len / GAP) do
		local plate =
			step("EscStep", Vector3.new(w, 0.12, GAP - 0.25), Color3.fromRGB(70, 72, 82), Enum.Material.DiamondPlate)
		table.insert(lane.steps, plate)
		local line =
			step("EscStepLine", Vector3.new(w, 0.14, 0.18), Color3.fromRGB(230, 190, 60), Enum.Material.SmoothPlastic) -- v12: 빛나지 않게
		table.insert(lane.steps, line)
	end
	table.insert(lanes, lane)
end

local function update(dt: number)
	clock += dt
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	table.clear(parts)
	table.clear(cframes)
	for _, lane in lanes do
		if (lane.center - camPos).Magnitude > FAR + lane.len / 2 then
			continue
		end
		local n = #lane.steps / 2
		local shift = (clock * SPEED) % GAP
		for i = 1, n do
			local d = ((i - 1) * GAP + shift) % (n * GAP)
			local base = lane.cf * CFrame.new(0, 0, -d)
			table.insert(parts, lane.steps[i * 2 - 1])
			table.insert(cframes, base)
			table.insert(parts, lane.steps[i * 2])
			table.insert(cframes, base * CFrame.new(0, 0.02, GAP / 2 - 0.2))
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function EscalatorClient.Start()
	folder = Instance.new("Folder")
	folder.Name = "ParkEscSteps"
	folder.Parent = workspace
	task.spawn(function()
		local map = workspace:WaitForChild("ParkMap", 60)
		if not map then
			return
		end
		-- 맵이 다 복제될 때까지 잠깐 기다렸다가 레인을 모은다
		task.wait(3)
		for _, d in map:GetDescendants() do
			if d.Name == "EscLane" then
				addLane(d)
			end
		end
		RunService.Heartbeat:Connect(update)
	end)
end

return EscalatorClient
