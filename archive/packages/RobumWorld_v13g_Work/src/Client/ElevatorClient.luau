--!strict
--[[
	ElevatorClient — 엘리베이터 칸·문을 이 화면에서 그리고 움직인다 (v10, v11 2026-12-06 진짜 엘리베이터식).
	  v11: 문은 가운데에서 양옆으로 갈라져 문틀 뒤로 숨는다 (칸 문 + 층 문이 같이), 열리고 닫힐 때 감속.
	       칸 안 오른쪽 벽 버튼판(B1·1~4층 둥근 버튼)을 클릭/터치로 직접 누른다 → Net "ElevatorGo".
	       눌린 층 버튼은 불이 들어온다 (서버 Lit). 버튼판 위 디지털 층 표시.

	서버(ElevatorService)가 주는 것: workspace.ParkElevators.E<i> Attribute (FromY, ToY, T0, Dur, DoorFloor, DoorT, Dest)
	  - 칸 높이 = FromY → ToY (부드럽게 출발·정지), 탄 사람(Park_Elev = i)은 칸 안 자기 자리(Park_ElevSlot)에 같이 그린다
	  - 층마다 바깥 문 2짝, 칸 문 2짝이 양옆으로 열리고 닫힘. 문 열릴 때 "딩"
	  - 내가 내릴 때: 서버가 준 Park_ElevOut 자리에 내가 직접 선다 (서버가 옮기면 내 위치와 싸워 튕김)
	  - 탄 동안 화면 위에 지금 층 ▲▼ 표시
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Config = require(ReplicatedStorage.Game.Config)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local ElevatorClient = {}

local E = Config.Game.Map.Elevators
local D = Config.Game.Map.Dome
local H = E.Half
local INNER = H * 2 - 1.4
local DOOR_MOVE = 0.9
local OW = E.DoorHalf -- 문 열리는 폭의 절반
local ELEV_DOOR_H = E.DoorH

type Piece = { part: BasePart, offset: CFrame }
type Lift = {
	index: number,
	x: number,
	z: number,
	cab: { Piece },
	doorL: BasePart,
	doorR: BasePart,
	buttons: { [number]: BasePart },
	display: TextLabel?,
	landing: { [number]: { l: BasePart, r: BasePart } },
	lastDoor: number,
	folder: Configuration?,
	lastY: number?,
}

local lifts: { Lift } = {}
local folder: Folder = nil :: any
local me = Players.LocalPlayer

local function levelY(f: number): number
	return if f == 0 then D.B1Y else D.FloorY[f]
end

local function floorName(f: number): string
	return D.FloorNames[f] or "?"
end

-- v11: 칸의 바닥·벽·천장·문은 내 화면에서 진짜로 부딪힌다 (그래서 안에서 걸어 다닐 수 있음)
local SOLID: { [string]: boolean } = {
	CabFloor = true,
	CabCeiling = true,
	CabBack = true,
	CabSide = true,
	CabFront = true,
	CabFrontTop = true,
	CabDoor = true,
	CabPanel = true,
}

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = SOLID[name] == true
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = folder
	return p
end

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function build(index: number, x: number, z: number): Lift
	local cream = Color3.fromRGB(252, 244, 236)
	local gold = Color3.fromRGB(230, 190, 90)
	local cab: { Piece } = {}
	local function add(p: BasePart, off: CFrame)
		table.insert(cab, { part = p, offset = off })
	end
	add(
		part("CabFloor", Vector3.new(INNER, 0.5, INNER), Color3.fromRGB(120, 90, 80), Enum.Material.WoodPlanks),
		CFrame.new(0, -0.25, 0)
	)
	add(part("CabCeiling", Vector3.new(INNER, 0.4, INNER), cream), CFrame.new(0, 9.4, 0))
	add(
		part("CabLight", Vector3.new(INNER - 2, 0.15, INNER - 2), Color3.fromRGB(255, 244, 220), Enum.Material.Neon),
		CFrame.new(0, 9.15, 0)
	)
	add(
		part("CabBack", Vector3.new(INNER, 9.4, 0.3), cream, Enum.Material.SmoothPlastic, 0.35),
		CFrame.new(0, 4.7, INNER / 2)
	)
	for _, sx in { -1, 1 } do
		add(
			part("CabSide", Vector3.new(0.3, 9.4, INNER), cream, Enum.Material.SmoothPlastic, 0.45),
			CFrame.new(sx * INNER / 2, 4.7, 0)
		)
		add(
			part("CabRail", Vector3.new(0.25, 0.25, INNER - 1), gold, Enum.Material.Metal),
			CFrame.new(sx * (INNER / 2 - 0.4), 3.4, 0)
		)
	end
	add(
		part("CabMirror", Vector3.new(INNER - 2, 5, 0.1), Color3.fromRGB(200, 220, 235), Enum.Material.Glass, 0.2),
		CFrame.new(0, 5, INNER / 2 - 0.25)
	)
	-- 칸 정면: 양옆 고정판 (문이 이 뒤로 숨음) + 머리판
	local steel = Color3.fromRGB(200, 204, 212)
	local sideW = INNER / 2 - OW
	for _, sx in { -1, 1 } do
		local front = part("CabFront", Vector3.new(sideW, 9.4, 0.3), steel, Enum.Material.Metal)
		front.Reflectance = 0.2
		add(front, CFrame.new(sx * (OW + sideW / 2), 4.7, -INNER / 2 + 0.05))
	end
	add(
		part("CabFrontTop", Vector3.new(OW * 2, 0.8, 0.3), steel, Enum.Material.Metal),
		CFrame.new(0, 9.0, -INNER / 2 + 0.05)
	)
	local doorL = part("CabDoor", Vector3.new(OW, ELEV_DOOR_H, 0.2), Color3.fromRGB(214, 196, 150), Enum.Material.Metal)
	local doorR = part("CabDoor", Vector3.new(OW, ELEV_DOOR_H, 0.2), Color3.fromRGB(214, 196, 150), Enum.Material.Metal)
	doorL.Reflectance = 0.2
	doorR.Reflectance = 0.2
	-- 버튼판 (오른쪽 벽 앞쪽, 안을 향함) + 층 버튼 B1~4 + 디지털 표시
	local panelCf = CFrame.new(INNER / 2 - 0.2, 4.6, -INNER / 2 + 1.6) * CFrame.Angles(0, math.pi / 2, 0)
	add(part("CabPanel", Vector3.new(1.4, 4.6, 0.12), Color3.fromRGB(120, 124, 134), Enum.Material.Metal), panelCf)
	local screen =
		part("CabDisplay", Vector3.new(1.1, 0.6, 0.05), Color3.fromRGB(10, 10, 14), Enum.Material.SmoothPlastic)
	add(screen, panelCf * CFrame.new(0, 1.85, -0.08))
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.LightInfluence = 0
	sg.PixelsPerStud = 80
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.Parent = screen
	local display = Instance.new("TextLabel")
	display.Size = UDim2.fromScale(1, 1)
	display.BackgroundTransparency = 1
	display.TextScaled = true
	display.Font = Enum.Font.Arcade
	display.TextColor3 = Color3.fromRGB(255, 150, 50)
	display.Text = D.FloorNames[1]
	display.Parent = sg
	local buttons: { [number]: BasePart } = {}
	for pos, f in D.FloorOrder do
		local row = #D.FloorOrder - pos -- v13: 위층(1F)이 맨 위 버튼, 링크(B4)가 맨 아래
		local btn =
			part("FloorButton", Vector3.new(0.14, 0.62, 0.62), Color3.fromRGB(235, 235, 240), Enum.Material.Metal)
		btn.Shape = Enum.PartType.Cylinder
		btn.CanQuery = true -- 클릭 감지
		add(btn, panelCf * CFrame.new(0, -1.7 + row * 0.75, -0.1) * CFrame.Angles(0, math.pi / 2, 0))
		local label = Instance.new("SurfaceGui")
		label.Face = Enum.NormalId.Right
		label.LightInfluence = 0
		label.PixelsPerStud = 100
		label.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		label.Parent = btn
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.TextScaled = true
		t.Font = Enum.Font.GothamBold
		t.TextColor3 = Color3.fromRGB(40, 40, 50)
		t.Text = floorName(f)
		t.Parent = label
		local click = Instance.new("ClickDetector")
		click.MaxActivationDistance = 12
		click.Parent = btn
		click.MouseClick:Connect(function()
			Store.Send("ElevatorGo", index, f)
			btn:SetAttribute("At", workspace:GetServerTimeNow())
			btn.Color = Color3.fromRGB(255, 200, 90)
			btn.Material = Enum.Material.Neon
		end)
		buttons[f] = btn
	end
	local landing: { [number]: { l: BasePart, r: BasePart } } = {}
	for f = 0, 4 do
		local l = part("LandingDoor", Vector3.new(OW + 0.1, ELEV_DOOR_H, 0.2), steel, Enum.Material.Metal)
		local r = part("LandingDoor", Vector3.new(OW + 0.1, ELEV_DOOR_H, 0.2), steel, Enum.Material.Metal)
		l.Reflectance = 0.25
		r.Reflectance = 0.25
		landing[f] = { l = l, r = r }
	end
	return {
		index = index,
		x = x,
		z = z,
		cab = cab,
		doorL = doorL,
		doorR = doorR,
		buttons = buttons,
		display = display,
		landing = landing,
		lastDoor = -1,
		folder = nil,
	}
end

local function attr(f: Configuration, name: string, default: number): number
	local v = f:GetAttribute(name)
	return if type(v) == "number" then v else default
end

local function ding(pos: Vector3)
	local a = Instance.new("Part")
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.Transparency = 1
	a.Size = Vector3.one
	a.Position = pos
	a.Parent = folder
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. Config.Game.Sfx.ElevatorDing
	s.Volume = 0.8
	s.RollOffMaxDistance = 80
	s.Parent = a
	s:Play()
	task.delay(4, function()
		a:Destroy()
	end)
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

local insideLift: number? = nil
local function update()
	table.clear(parts)
	table.clear(cframes)
	local now = workspace:GetServerTimeNow()
	local root = workspace:FindFirstChild("ParkElevators")
	for _, l in lifts do
		if not l.folder then
			local f = root and root:FindFirstChild("E" .. l.index)
			if f and f:IsA("Configuration") then
				l.folder = f
			end
		end
		local f = l.folder
		local cabY = levelY(1)
		local doorFloor, doorT = -1, 0
		if f then
			local fromY, toY = attr(f, "FromY", cabY), attr(f, "ToY", cabY)
			local t0, dur = attr(f, "T0", 0), math.max(0.1, attr(f, "Dur", 1))
			cabY = fromY + (toY - fromY) * smooth((now - t0) / dur)
			doorFloor, doorT = attr(f, "DoorFloor", -1), attr(f, "DoorT", 0)
		end
		if doorFloor >= 0 and l.lastDoor ~= doorFloor then
			ding(Vector3.new(l.x, levelY(doorFloor) + 6, l.z - H - 1))
		end
		local closingFloor = if doorFloor < 0 then l.lastDoor else -1
		if doorFloor >= 0 then
			l.lastDoor = doorFloor
		elseif now - doorT > DOOR_MOVE then
			l.lastDoor = -1
		end
		local base = CFrame.new(l.x, cabY, l.z)
		for _, piece in l.cab do
			table.insert(parts, piece.part)
			table.insert(cframes, base * piece.offset)
		end
		-- 문 열림 정도 (0 닫힘 ~ 1 열림)
		local function openness(floor: number): number
			if doorFloor == floor then
				return smooth((now - doorT) / DOOR_MOVE)
			elseif closingFloor == floor then
				return 1 - smooth((now - doorT) / DOOR_MOVE)
			end
			return 0
		end
		local cabFloor = if doorFloor >= 0 then doorFloor else closingFloor
		local cabOpen = if cabFloor >= 0 then openness(cabFloor) else 0
		-- 가운데에서 갈라져 양옆 고정판 뒤로 (칸 문은 고정판 안쪽 0.25 뒤)
		local slide = cabOpen * (OW - 0.15)
		table.insert(parts, l.doorL)
		table.insert(cframes, base * CFrame.new(-OW / 2 - slide, ELEV_DOOR_H / 2, -INNER / 2 + 0.3))
		table.insert(parts, l.doorR)
		table.insert(cframes, base * CFrame.new(OW / 2 + slide, ELEV_DOOR_H / 2, -INNER / 2 + 0.3))
		for floor, pair in l.landing do
			local o = openness(floor) * (OW - 0.15)
			local y = levelY(floor) + ELEV_DOOR_H / 2
			table.insert(parts, pair.l)
			table.insert(cframes, CFrame.new(l.x - OW / 2 - o, y, l.z - H + 0.3))
			table.insert(parts, pair.r)
			table.insert(cframes, CFrame.new(l.x + OW / 2 + o, y, l.z - H + 0.3))
		end
		-- 눌린 층 버튼 불 + 디지털 층 표시
		if f then
			local lit = tostring(f:GetAttribute("Lit") or "")
			for fl, btn in l.buttons do
				local on = string.find("," .. lit .. ",", "," .. fl .. ",", 1, true) ~= nil
				if on then
					btn.Color = Color3.fromRGB(255, 200, 90)
					btn.Material = Enum.Material.Neon
				elseif btn.Material == Enum.Material.Neon and now - (tonumber(btn:GetAttribute("At")) or 0) > 1.5 then
					btn.Color = Color3.fromRGB(235, 235, 240)
					btn.Material = Enum.Material.Metal
				end
			end
			if l.display then
				local nearest, best = 1, math.huge
				for fl = 0, 4 do
					local d = math.abs(levelY(fl) - cabY)
					if d < best then
						nearest, best = fl, d
					end
				end
				local fromY, toY = attr(f, "FromY", cabY), attr(f, "ToY", cabY)
				local moving = now < attr(f, "T0", 0) + attr(f, "Dur", 1)
				local arrow = if not moving then "" elseif toY > fromY then "▲" else "▼"
				l.display.Text = arrow .. floorName(nearest)
			end
		end
		-- 내 캐릭터가 칸 안에 있으면 칸이 움직인 만큼 같이 옮긴다 (물리 직전, 바닥과 같은 양)
		local dy = if l.lastY then cabY - (l.lastY :: number) else 0
		l.lastY = cabY
		local character = me.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") and not hrp.Anchored then
			local p = hrp.Position
			local inside = math.abs(p.X - l.x) < INNER / 2
				and math.abs(p.Z - l.z) < INNER / 2
				and p.Y > cabY - dy - 1.5
				and p.Y < cabY - dy + 10
			if inside then
				insideLift = l.index
				if math.abs(dy) > 0 and math.abs(dy) < 3 then
					-- 바닥과 똑같이 옮기고 세로 속도는 0으로 → 계속 "서 있는" 상태 (떨어지는/점프 동작 없음)
					hrp.CFrame = hrp.CFrame + Vector3.new(0, dy, 0)
					local v = hrp.AssemblyLinearVelocity
					hrp.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
				end
			elseif insideLift == l.index then
				insideLift = nil
			end
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function ElevatorClient.Start()
	folder = Instance.new("Folder")
	folder.Name = "ParkElevatorCabs"
	folder.Parent = workspace
	for i, e in E.List do
		table.insert(lifts, build(i, e.X, e.Z))
	end
	RunService.PreSimulation:Connect(update) -- v11: 물리 직전에 칸·나를 같이 옮김

	-- 탄 동안 층 표시
	local gui = Ui.ScreenGui("ParkElevatorHud", 8)
	-- v13: 위 시계 칩(y 56~86)과 안 겹치게 y 96
	local box = Ui.Frame(gui, UDim2.fromOffset(260, 46), UDim2.new(0.5, -130, 0, 96), Color3.fromRGB(40, 30, 50), 0.15)
	Ui.Corner(box, 0.5, 0)
	box.Visible = false
	local label = Ui.Text(box, "", UDim2.fromScale(1, 1), UDim2.new(), {
		Font = Ui.FontBold,
		Color = Color3.fromRGB(255, 220, 140),
	})
	RunService.Heartbeat:Connect(function()
		local l = if insideLift then lifts[insideLift :: number] else nil
		if not l or not l.folder then
			box.Visible = false
			return
		end
		local f = l.folder :: Configuration
		local now = workspace:GetServerTimeNow()
		local fromY, toY = attr(f, "FromY", 0), attr(f, "ToY", 0)
		local t0, dur = attr(f, "T0", 0), math.max(0.1, attr(f, "Dur", 1))
		local y = fromY + (toY - fromY) * smooth((now - t0) / dur)
		local nearest, best = 1, math.huge
		for fl = 0, 4 do
			local d = math.abs(levelY(fl) - y)
			if d < best then
				nearest, best = fl, d
			end
		end
		local moving = now < t0 + dur
		local arrow = if not moving then "■" elseif toY > fromY then "▲" else "▼"
		local dest = attr(f, "Dest", -1)
		box.Visible = true
		label.Text = Text.Format("Elevator_Riding", {
			now = arrow .. " " .. floorName(nearest),
			to = if dest >= 0 then floorName(dest) else "-",
		})
	end)
end

return ElevatorClient
