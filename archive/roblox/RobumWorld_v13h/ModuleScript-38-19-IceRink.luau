--!strict
--[[
	IceRink — 얼음 위 스케이트 날 자국 + 얼음 가루 (v11, 2026-12-05). 각 클라이언트가 모든 스케이터 것을 그린다.

	  날 자국: 스케이터(Park_Skating)가 미끄러지면 두 발 아래 얼음에 가는 하얀 선이 남는다.
	          12초 뒤부터 4초에 걸쳐 사라짐, 한 번에 최대 700조각 (넘으면 오래된 것부터 지움)
	  얼음 가루: 급하게 멈추거나 크게 꺾을 때, 트리플 악셀 착지 때 발밑에서 하얀 가루가 튐
	얼음 높이는 링크 가운데를 한 번 레이캐스트해서 잡는다 (B1 바닥 + 링크 두께).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Game.Config)

local IceRink = {}

local MAP = Config.Game.Map
local EVERY = 0.07
local LIFE = 12
local FADE = 4
local MAX = 700
local MARK = Color3.fromRGB(236, 246, 255)

type Foot = { last: Vector3? }
type Skater = { r: Foot, l: Foot, speed: number, dir: Vector3, wasAir: boolean }

local folder: Folder = nil :: any
local marks: { { part: Part, born: number } } = {}
local skaters: { [Player]: Skater } = {}
local iceY: number? = nil
local spray: ParticleEmitter = nil :: any
local sprayAtt: Attachment = nil :: any
local acc = 0

local function findIce(): number?
	local params = RaycastParams.new()
	local chars = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(chars, p.Character)
		end
	end
	params.FilterDescendantsInstances = chars
	local hit = workspace:Raycast(Vector3.new(0, MAP.Dome.B1Y + 10, 0), Vector3.new(0, -20, 0), params)
	return if hit then hit.Position.Y else nil
end

local function onIce(p: Vector3): boolean
	return math.abs(p.X) < MAP.Rink.HalfX and math.abs(p.Z) < MAP.Rink.HalfZ
end

local function addMark(a: Vector3, b: Vector3, width: number)
	local len = (b - a).Magnitude
	if len < 0.15 or len > 6 then
		return
	end
	local p = Instance.new("Part")
	p.Name = "BladeMark"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = MARK
	p.Transparency = 0.35
	p.Size = Vector3.new(width, 0.02, len + 0.05)
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
	p.Parent = folder
	table.insert(marks, { part = p, born = os.clock() })
	if #marks > MAX then
		local old = table.remove(marks, 1)
		if old then
			old.part:Destroy()
		end
	end
end

local function burst(at: Vector3, n: number)
	sprayAtt.WorldPosition = at
	spray:Emit(n)
end

local function update(dt: number)
	acc += dt
	if acc < EVERY then
		return
	end
	local step = acc
	acc = 0
	if not iceY then
		iceY = findIce()
		if not iceY then
			return
		end
	end
	local y = (iceY :: number) + 0.03
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		local humanoid = c and c:FindFirstChildOfClass("Humanoid")
		if player:GetAttribute("Park_Skating") ~= true or not root or not root:IsA("BasePart") or not humanoid then
			skaters[player] = nil
			continue
		end
		local sk = skaters[player]
		if not sk then
			sk = { r = { last = nil }, l = { last = nil }, speed = 0, dir = Vector3.zero, wasAir = false }
			skaters[player] = sk
		end
		local pos = root.Position
		local airborne = humanoid.FloorMaterial == Enum.Material.Air or pos.Y - y > 5
		local v = root.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		local speed = flat.Magnitude
		local right = root.CFrame.RightVector
		local feet = {
			{ foot = sk.r, at = Vector3.new(pos.X, y, pos.Z) + right * 0.5 },
			{ foot = sk.l, at = Vector3.new(pos.X, y, pos.Z) - right * 0.5 },
		}
		if airborne or not onIce(pos) then
			sk.r.last = nil
			sk.l.last = nil
		else
			-- 착지 (트리플 악셀 등)
			if sk.wasAir then
				burst(Vector3.new(pos.X, y + 0.2, pos.Z), 26)
			end
			if speed > 4 then
				for _, f in feet do
					if f.foot.last then
						addMark(f.foot.last :: Vector3, f.at, if speed > 18 then 0.14 else 0.1)
					end
					f.foot.last = f.at
				end
			else
				sk.r.last = nil
				sk.l.last = nil
			end
			-- 급정지·급커브 가루
			local decel = (sk.speed - speed) / step
			local turn = if sk.dir.Magnitude > 0 and speed > 6 then 1 - sk.dir:Dot(flat.Unit) else 0
			if decel > 40 or turn > 0.08 then
				burst(Vector3.new(pos.X, y + 0.2, pos.Z) + flat.Unit * 0.8, 10)
			end
		end
		sk.wasAir = airborne
		sk.speed = speed
		sk.dir = if speed > 1 then flat.Unit else sk.dir
	end
	-- 오래된 자국 흐려지기
	local now = os.clock()
	local i = 1
	while i <= #marks do
		local m = marks[i]
		local age = now - m.born
		if age > LIFE + FADE then
			m.part:Destroy()
			table.remove(marks, i)
		else
			if age > LIFE then
				m.part.Transparency = 0.35 + 0.65 * (age - LIFE) / FADE
			end
			i += 1
		end
	end
end

function IceRink.Start()
	folder = Instance.new("Folder")
	folder.Name = "ParkBladeMarks"
	folder.Parent = workspace
	local anchor = Instance.new("Part")
	anchor.Name = "IceSprayAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Parent = folder
	sprayAtt = Instance.new("Attachment")
	sprayAtt.Parent = anchor
	spray = Instance.new("ParticleEmitter")
	spray.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	spray.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 230, 255))
	spray.LightEmission = 0.4
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	spray.Lifetime = NumberRange.new(0.35, 0.7)
	spray.Speed = NumberRange.new(6, 12)
	spray.SpreadAngle = Vector2.new(70, 70)
	spray.Acceleration = Vector3.new(0, -40, 0)
	spray.EmissionDirection = Enum.NormalId.Top
	spray.Rate = 0
	spray.Parent = sprayAtt
	RunService.Heartbeat:Connect(update)
	Players.PlayerRemoving:Connect(function(p: Player)
		skaters[p] = nil
	end)
end

return IceRink
