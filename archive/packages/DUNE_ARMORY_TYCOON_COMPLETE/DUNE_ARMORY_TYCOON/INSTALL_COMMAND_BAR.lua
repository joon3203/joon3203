-- Paste the ENTIRE file into Roblox Studio > View > Command Bar. (Edit mode only.)
-- Installs DUNE ARMORY TYCOON. Existing Dune scripts/preview will be replaced.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SP = game:GetService("StarterPlayer")
local function folder(parent, name) local f = parent:FindFirstChild(name) or Instance.new("Folder") f.Name=name f.Parent=parent return f end
local function scriptObj(parent, className, name, code)
  local old=parent:FindFirstChild(name); if old then old:Destroy() end
  local x=Instance.new(className); x.Name=name; x.Source=code; x.Parent=parent; return x
end
local shared=folder(RS,"Shared")
scriptObj(shared,"ModuleScript","Config",[==[-- DUNE ARMORY TYCOON | Shared, server-authoritative rules
local Config = {}
Config.VERSION = "0.9.0"
Config.START_CASH = 2400
Config.BASE_INCOME = 18
Config.OIL_SELL_PRICE = 28
Config.MAX_BASE_UNITS = 12
Config.MAX_PREMIUM_UNITS = 4
Config.SAVE_INTERVAL = 60
Config.MAX_RECEIPTS = 300

-- Create these products/passes on YOUR published experience; replace zero IDs.
Config.PASSES = {
    DOUBLE_PRODUCTION = 0, -- 2x factory cash income, permanent
    ELITE_LOGISTICS = 0, -- +4 max active units, permanent
}
Config.PRODUCTS = {
    CASH_SUPPLY = 0, -- +25,000 game cash, repeatable
    OIL_SUPPLY = 0, -- +750 oil barrels, repeatable
    AIRSTRIKE_TOKENS = 0, -- +3 tactical airstrike charges, repeatable
}
Config.PRODUCT_REWARDS = {
    CASH_SUPPLY = {cash = 25000},
    OIL_SUPPLY = {oil = 750},
    AIRSTRIKE_TOKENS = {airstrikes = 3},
}

Config.TIERS = {
    { name = "기초 인프라", title = "FOUNDATION", accent = Color3.fromRGB(90, 203, 190), items = {
        "발전기 점화", "전력 배전반", "철재 바닥", "원자재 저장고", "냉각 배관", "압축기 설치", "제어실 구축", "화물 리프트", "보안 게이트", "산업용 송전탑"
    }},
    { name = "화기 생산동", title = "ARMS MANUFACTURING", accent = Color3.fromRGB(252, 176, 77), items = {
        "단조 프레스", "총열 절삭기", "권총 조립라인", "탄약 컨베이어", "소총 생산라인", "자동 검사대", "고속 사출기", "중화기 시험대", "저격 총열 설비", "총기 대량 생산센터"
    }},
    { name = "방호 장비동", title = "PROTECTION LAB", accent = Color3.fromRGB(85, 164, 238), items = {
        "전술 헬멧 작업대", "방탄 플레이트 제조", "방패 성형장치", "방탄복 재단대", "섬유 프레스", "보강 금속 코팅", "의무 보급라인", "복합 장갑 설비", "기동복 실험실", "방호 연구본부"
    }},
    { name = "기갑 생산동", title = "ARMORED ASSEMBLY", accent = Color3.fromRGB(228, 118, 86), items = {
        "차량 프레임 지그", "군용 수송트럭", "차축 절삭 공정", "장갑차 조립라인", "엔진 시험 장치", "무한궤도 조립기", "기갑 포탑 프레스", "전차 생산라인", "전차 정비 크레인", "기갑 종합 격납고"
    }},
    { name = "병력 운용본부", title = "TACTICAL COMMAND", accent = Color3.fromRGB(151, 208, 104), items = {
        "신병 훈련장", "용병 연락본부", "무기고 확장", "전술 통신실", "부대 장비 보급", "무인 정찰장치", "지휘 관제서버", "전투 의무실", "기동 지원부", "전술 통합 본부"
    }},
    { name = "전략 시설", title = "STRATEGIC COMPLEX", accent = Color3.fromRGB(209, 112, 237), items = {
        "연료 저장 타워", "대형 미사일 지그", "전략 폭탄 격납고", "정밀 레이더", "중앙 사령부 확장", "탄도 시험 설비", "대형 발사 사일로", "전술 타격 통제실", "위성 통신 첨탑", "완전 자동화 군수도시"
    }},
}

Config.UPGRADES = {}
for tierIndex, tier in ipairs(Config.TIERS) do
    for step, name in ipairs(tier.items) do
        local index = (tierIndex - 1) * 10 + step
        local basePrice = 250 * (1.165 ^ (index - 1))
        local baseIncome = 10 * (1.113 ^ (index - 1))
        Config.UPGRADES[index] = {
            id = index,
            tier = tierIndex,
            step = step,
            name = name,
            cost = math.floor(basePrice / 10 + 0.5) * 10,
            income = math.max(10, math.floor(baseIncome)),
            label = tier.name,
        }
    end
end

Config.WEAPONS = {
    {id="knife", name="전술 단검", price=0, damage=22, range=8, interval=0.85, upgrade=0, color="MELEE"},
    {id="pistol", name="권총", price=160, damage=11, range=49, interval=1.1, upgrade=0, color="SIDEARM"},
    {id="smg", name="기관단총", price=350, damage=9, range=61, interval=0.5, upgrade=13, color="SMG"},
    {id="rifle", name="돌격소총", price=600, damage=18, range=87, interval=0.8, upgrade=15, color="AR"},
    {id="sniper", name="저격소총", price=1150, damage=45, range=138, interval=2.5, upgrade=19, color="DMR"},
    {id="lmg", name="경기관총", price=1550, damage=14, range=105, interval=0.33, upgrade=20, color="LMG"},
    {id="launcher", name="폭발물 발사기", price=2500, damage=68, range=111, interval=2.8, upgrade=28, color="HE"},
}
Config.ARMORS = {
    {id="uniform", name="기본 전투복", price=0, hp=90, speed=21, upgrade=0},
    {id="vest", name="경량 방탄복", price=390, hp=145, speed=19, upgrade=23},
    {id="shield", name="진압 방패", price=660, hp=195, speed=16, upgrade=23},
    {id="heavy", name="중장갑 외골격", price=1450, hp=275, speed=13, upgrade=29},
}
Config.SUPPORTS = {
    {id="basic", name="일반 보급", price=0, regen=0, capture=1.0, upgrade=0},
    {id="medic", name="의무 지원", price=350, regen=3, capture=1.0, upgrade=27},
    {id="scout", name="정찰 장비", price=290, regen=0, capture=1.45, upgrade=46},
    {id="command", name="지휘 통신기", price=700, regen=2, capture=1.75, upgrade=47},
}
Config.CHASSIS = {
    {id="infantry", name="보병", price=200, hpFactor=1, damageFactor=1, speedFactor=1, upgrade=0},
    {id="truck", name="수송 트럭", price=1700, hpFactor=2.6, damageFactor=1.3, speedFactor=1.55, upgrade=32},
    {id="apc", name="장갑차", price=4900, hpFactor=5.2, damageFactor=1.7, speedFactor=1.15, upgrade=34},
    {id="tank", name="주력 전차", price=11000, hpFactor=11, damageFactor=3.0, speedFactor=0.8, upgrade=38},
}

Config.ZONES = {
    {id="ALPHA", name="알파 유전", pos=Vector3.new(-130,0,0), oil=3},
    {id="BRAVO", name="브라보 유전", pos=Vector3.new(130,0,0), oil=3},
    {id="CHARLIE", name="찰리 유전", pos=Vector3.new(0,0,-134), oil=4},
    {id="DELTA", name="델타 유전", pos=Vector3.new(0,0,134), oil=4},
    {id="OMEGA", name="오메가 정유소", pos=Vector3.new(0,0,0), oil=8},
}

function Config.Find(list, id)
    if type(id) ~= "string" then return nil end
    for _, item in ipairs(list) do if item.id == id then return item end end
    return nil
end
function Config.LoadoutCost(loadout, mercenary)
    local w = Config.Find(Config.WEAPONS, loadout.weapon)
    local a = Config.Find(Config.ARMORS, loadout.armor)
    local s = Config.Find(Config.SUPPORTS, loadout.support)
    local c = Config.Find(Config.CHASSIS, loadout.chassis)
    if not (w and a and s and c) then return nil end
    local price = w.price + a.price + s.price + c.price
    if mercenary then price = math.floor(price * 1.65) end
    return price, w, a, s, c
end
function Config.Income(upgradeCount)
    local value = Config.BASE_INCOME
    for i = 1, math.min(upgradeCount, #Config.UPGRADES) do
        value += Config.UPGRADES[i].income
    end
    return value
end
function Config.Format(value)
    value = math.floor(tonumber(value) or 0)
    if value >= 1e9 then return string.format("%.2fB", value/1e9) end
    if value >= 1e6 then return string.format("%.2fM", value/1e6) end
    if value >= 1e4 then return string.format("%.1fK", value/1e3) end
    return tostring(value)
end
return Config
]==])
scriptObj(SSS,"ModuleScript","World",[==[-- World construction: an original, script-built desert industrial environment.
local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")
local Config = require(game.ReplicatedStorage.Shared.Config)
local World = {}
local sand = Color3.fromRGB(194, 150, 95)
local rust = Color3.fromRGB(142, 89, 62)
local steel = Color3.fromRGB(54, 67, 76)
local black = Color3.fromRGB(27, 34, 41)
local yellow = Color3.fromRGB(245, 175, 68)
local glass = Color3.fromRGB(117, 200, 211)
local rng = Random.new(16092026)
World.PLOT_POSITIONS = {
    Vector3.new(-283, 0, -283), Vector3.new(283, 0, -283),
    Vector3.new(-283, 0, 283), Vector3.new(283, 0, 283),
}
World.PLOTS = {}
World.ZONES = {}

-- Optional curated Creator Store MeshPart/Model overrides. Unknown scripts are stripped.
local function prefab(name, parent, target)
    local folder = ServerStorage:FindFirstChild("DunePrefabs")
    local source = folder and folder:FindFirstChild(name)
    if not (source and source:IsA("Model") and source:FindFirstChildWhichIsA("BasePart",true)) then return nil end
    local clone=source:Clone()
    for _,obj in ipairs(clone:GetDescendants()) do
        if obj:IsA("LuaSourceContainer") then obj:Destroy()
        elseif obj:IsA("BasePart") then obj.Anchored=true obj.CanCollide=false end
    end
    clone.Parent=parent
    clone:PivotTo(CFrame.new(target))
    return clone
end

local function make(parent, name, size, cf, color, material, shape)
    local p = Instance.new("Part")
    p.Name = name
    p.Anchored = true
    p.CanCollide = true
    p.Material = material or Enum.Material.Metal
    p.Color = color or steel
    p.Size = size
    p.CFrame = cf
    if shape then p.Shape = shape end
    p.TopSurface = Enum.SurfaceType.Smooth
    p.BottomSurface = Enum.SurfaceType.Smooth
    p.Parent = parent
    return p
end
World.Part = make
local function localPart(folder, origin, name, size, offset, color, material, shape, rotation)
    return make(folder, name, size, CFrame.new(origin + offset) * (rotation or CFrame.new()), color, material, shape)
end
local function glow(parent, strength, color)
    local light = Instance.new("PointLight")
    light.Brightness = strength or 1.5
    light.Range = 19
    light.Color = color or yellow
    light.Shadows = false
    light.Parent = parent
end
local function textBillboard(parent, text, yOffset, tint, width)
    local gui = Instance.new("BillboardGui")
    gui.Name = "Nameplate"
    gui.AlwaysOnTop = true
    gui.Size = UDim2.fromOffset(width or 240, 72)
    gui.StudsOffsetWorldSpace = Vector3.new(0, yOffset or 8, 0)
    gui.MaxDistance = 240
    gui.Parent = parent
    local label = Instance.new("TextLabel")
    label.Name = "Title"
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundColor3 = Color3.fromRGB(15, 26, 34)
    label.BackgroundTransparency = 0.15
    label.TextColor3 = tint or Color3.new(1,1,1)
    label.TextStrokeTransparency = 0.7
    label.Font = Enum.Font.GothamBold
    label.TextScaled = true
    label.Text = text
    label.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = label
    return label
end

function World.CreateEnvironment()
    local old = workspace:FindFirstChild("DuneWorld")
    if old then old:Destroy() end
    local preview = workspace:FindFirstChild("DunePreview")
    if preview then preview:Destroy() end
    local w = Instance.new("Folder")
    w.Name = "DuneWorld"
    w.Parent = workspace
    World.Folder = w
    local base = make(w,"SaharaExpanse",Vector3.new(1350,6,1350),CFrame.new(0,-3,0),sand,Enum.Material.Sand)
    base.CastShadow = false
    for _, child in ipairs(workspace:GetChildren()) do
        if child.Name == "Baseplate" and child:IsA("BasePart") then child:Destroy() end
    end
    local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
    atmosphere.Density = 0.3
    atmosphere.Offset = 0.06
    atmosphere.Color = Color3.fromRGB(255, 204, 148)
    atmosphere.Decay = Color3.fromRGB(122, 112, 100)
    atmosphere.Glare = 0.17
    atmosphere.Haze = 1.5
    atmosphere.Parent = Lighting
    Lighting.ClockTime = 16.3
    Lighting.Brightness = 2.8
    Lighting.EnvironmentDiffuseScale = 0.55
    Lighting.EnvironmentSpecularScale = 0.75
    Lighting.OutdoorAmbient = Color3.fromRGB(130, 110, 94)
    Lighting.Ambient = Color3.fromRGB(90, 85, 78)
    local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
    bloom.Intensity = 0.16
    bloom.Threshold = 1.75
    bloom.Size = 25
    bloom.Parent = Lighting
    local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
    grade.Contrast = 0.11
    grade.Saturation = -0.06
    grade.TintColor = Color3.fromRGB(255, 235, 206)
    grade.Parent = Lighting
    -- Tarmac connecting every factory to the central contest area.
    make(w,"WesternHighway",Vector3.new(970,.3,30),CFrame.new(0,.1,0),Color3.fromRGB(71,66,59),Enum.Material.Asphalt)
    make(w,"NorthernHighway",Vector3.new(30,.3,970),CFrame.new(0,.11,0),Color3.fromRGB(71,66,59),Enum.Material.Asphalt)
    for n = -19, 19 do
        if math.abs(n*23) > 35 then
            make(w,"RoadStripeX",Vector3.new(9,.08,0.6),CFrame.new(n*23,.32,0),Color3.fromRGB(228,200,123),Enum.Material.SmoothPlastic)
            make(w,"RoadStripeZ",Vector3.new(.6,.08,9),CFrame.new(0,.32,n*23),Color3.fromRGB(228,200,123),Enum.Material.SmoothPlastic)
        end
    end
    -- Dunes are deliberately kept away from strategic travel corridors.
    for i = 1, 115 do
        local x = rng:NextNumber(-650,650)
        local z = rng:NextNumber(-650,650)
        local plotDist = math.min(
            (Vector3.new(x,0,z)-World.PLOT_POSITIONS[1]).Magnitude,
            (Vector3.new(x,0,z)-World.PLOT_POSITIONS[2]).Magnitude,
            (Vector3.new(x,0,z)-World.PLOT_POSITIONS[3]).Magnitude,
            (Vector3.new(x,0,z)-World.PLOT_POSITIONS[4]).Magnitude
        )
        if plotDist > 147 and math.abs(x)>42 and math.abs(z)>42 then
            local scale=rng:NextNumber(7,30)
            local hill = make(w,"WindSweptDune",Vector3.new(scale*2,rng:NextNumber(3,9),scale),CFrame.new(x,-1,z)*CFrame.Angles(0,rng:NextNumber(0,math.pi),0),
                Color3.fromRGB(200+rng:NextInteger(-12,7),153+rng:NextInteger(-10,12),96+rng:NextInteger(-10,10)),Enum.Material.Sand,Enum.PartType.Ball)
            hill.CanCollide = false
        end
    end
    for i = 1, 95 do
        local x=rng:NextNumber(-640,640)
        local z=rng:NextNumber(-640,640)
        if math.abs(x)>80 and math.abs(z)>80 then
            local size = rng:NextNumber(2,10)
            local rock = make(w,"DesertBoulder",Vector3.new(size,size*.75,size*1.3),CFrame.new(x,size*.26,z)*CFrame.Angles(rng:NextNumber(-0.3,0.3),rng:NextNumber(0,6),rng:NextNumber(-0.3,0.3)),
                Color3.fromRGB(rng:NextInteger(119,156),rng:NextInteger(93,116),rng:NextInteger(73,88)),Enum.Material.Slate,Enum.PartType.Ball)
            rock.CanCollide=false
        end
    end
    -- Perimeter boulders and atmospheric skyline towers.
    for i=1,22 do
        local a=i*math.pi/11
        local r=575+rng:NextNumber(-30,40)
        local pos=Vector3.new(math.cos(a)*r,0,math.sin(a)*r)
        local height=rng:NextNumber(28,85)
        make(w,"MesaSpire",Vector3.new(rng:NextNumber(20,44),height,rng:NextNumber(18,40)),CFrame.new(pos+Vector3.new(0,height/2-2,0)),rust,Enum.Material.Sandstone)
    end
    -- Zone pads and pumpjacks.
    for _,cfg in ipairs(Config.ZONES) do
        local root = Instance.new("Model")
        root.Name = "ZONE_"..cfg.id
        root.Parent = w
        local p = cfg.pos
        local ring = make(root,"CapturePad",Vector3.new(.5,73,73),CFrame.new(p+Vector3.new(0,.37,0))*CFrame.Angles(0,0,math.rad(90)),Color3.fromRGB(82,79,70),Enum.Material.Concrete,Enum.PartType.Cylinder)
        ring.CanCollide = false
        local inner = make(root,"ControlCircle",Vector3.new(.55,57,57),CFrame.new(p+Vector3.new(0,.64,0))*CFrame.Angles(0,0,math.rad(90)),Color3.fromRGB(51,70,75),Enum.Material.Metal,Enum.PartType.Cylinder)
        inner.CanCollide=false
        for k=1,12 do
            local a=k*math.pi/6
            local xx,zz=math.cos(a)*34,math.sin(a)*34
            make(root,"HazardLamp",Vector3.new(2,1.2,4),CFrame.new(p+Vector3.new(xx,1,zz))*CFrame.Angles(0,-a,0),yellow,Enum.Material.Neon)
        end
        local deck = make(root,"OilExtractionDeck",Vector3.new(23,1.3,14),CFrame.new(p+Vector3.new(0,2,0)),black,Enum.Material.DiamondPlate)
        for k=-1,1,2 do
            make(root,"OilDerrickSupport",Vector3.new(2,24,2),CFrame.new(p+Vector3.new(k*8,14,2)),steel,Enum.Material.Metal)
        end
        make(root,"PumpCrossbeam",Vector3.new(22,3,3),CFrame.new(p+Vector3.new(0,25,2))*CFrame.Angles(0,0,math.rad(-17)),rust,Enum.Material.Metal)
        make(root,"PumpHead",Vector3.new(5,6,5),CFrame.new(p+Vector3.new(-10,23,2)),black,Enum.Material.Metal)
        make(root,"OilWell",Vector3.new(4,7,7),CFrame.new(p+Vector3.new(0,4,-5))*CFrame.Angles(0,0,math.rad(90)),Color3.fromRGB(37,41,40),Enum.Material.Metal,Enum.PartType.Cylinder)
        local refined=prefab("OilPump",root,p+Vector3.new(0,2,0))
        if refined then
            for _,part in ipairs(root:GetChildren()) do
                if part:IsA("BasePart") and (part.Name=="OilDerrickSupport" or part.Name=="PumpCrossbeam" or part.Name=="PumpHead" or part.Name=="OilWell") then part:Destroy() end
            end
        end
        local lamp=make(root,"ZoneBeacon",Vector3.new(2,5,2),CFrame.new(p+Vector3.new(0,28,2)),yellow,Enum.Material.Neon)
        glow(lamp,1.2,yellow)
        local title=textBillboard(lamp,cfg.id.." | 중립 거점\n+"..cfg.oil.." OIL / sec",10,yellow,300)
        World.ZONES[cfg.id]={model=root,label=title,config=cfg,position=p}
    end
    for index,position in ipairs(World.PLOT_POSITIONS) do
        World.PLOTS[index] = World.CreatePlot(index,position)
    end
end

function World.CreatePlot(index, origin)
    local model=Instance.new("Model")
    model.Name="FACTORY_SLOT_"..index
    model.Parent=World.Folder
    local root=make(model,"PlotRoot",Vector3.new(1,1,1),CFrame.new(origin+Vector3.new(0,1,0)),black,Enum.Material.Metal)
    root.Transparency=1
    root.CanCollide=false
    model.PrimaryPart=root
    local deck=make(model,"FactoryFoundation",Vector3.new(168,1,186),CFrame.new(origin+Vector3.new(0,.3,0)),Color3.fromRGB(67,68,64),Enum.Material.Concrete)
    for x=-1,1 do
        local accent=make(model,"LoadingRail",Vector3.new(2,.17,167),CFrame.new(origin+Vector3.new(x*53,.91,0)),Color3.fromRGB(244,178,79),Enum.Material.Neon)
        accent.CanCollide=false
    end
    for z=-1,1 do
        make(model,"SecurityFence",Vector3.new(165,6,1.6),CFrame.new(origin+Vector3.new(0,3.7,z*93)),steel,Enum.Material.Metal)
    end
    for x=-1,1 do
        make(model,"SecurityFence",Vector3.new(1.6,6,182),CFrame.new(origin+Vector3.new(x*84,3.7,0)),steel,Enum.Material.Metal)
    end
    local gate=make(model,"TroopDeploymentGate",Vector3.new(31,1.2,10),CFrame.new(origin+Vector3.new(0,1,-87)),yellow,Enum.Material.Neon)
    local label=textBillboard(gate,"빈 군수 기지 #"..index,18,yellow,360)
    local touch=make(model,"CommandConsole",Vector3.new(9,5,6),CFrame.new(origin+Vector3.new(-69,3,-80)),Color3.fromRGB(25,40,46),Enum.Material.Metal)
    local screen=make(model,"ConsoleDisplay",Vector3.new(8,3,.25),CFrame.new(origin+Vector3.new(-69,4,-83.2)),glass,Enum.Material.Neon)
    glow(screen,.6,glass)
    local prompt=Instance.new("ProximityPrompt")
    prompt.ActionText="다음 공장 업그레이드 구매"
    prompt.ObjectText="DUNE INDUSTRIES"
    prompt.HoldDuration=0.4
    prompt.MaxActivationDistance=16
    prompt.Parent=touch
    local buildings=Instance.new("Folder")
    buildings.Name="PurchasedBuildings"
    buildings.Parent=model
    return {slot=index,position=origin,model=model,buildings=buildings,prompt=prompt,label=label,console=touch,gate=gate,ownerId=0}
end

function World.AssignPlot(plot, player)
    plot.ownerId=player.UserId
    plot.label.Text=string.upper(player.DisplayName).."\nMILITARY INDUSTRIES"
    plot.model:SetAttribute("OwnerId",player.UserId)
    plot.gate.Color=Color3.fromRGB(102,207,172)
end
function World.ClearPlot(plot)
    plot.ownerId=0
    plot.label.Text="빈 군수 기지 #"..plot.slot
    plot.gate.Color=yellow
    plot.model:SetAttribute("OwnerId",0)
    plot.buildings:ClearAllChildren()
end

local wingOffsets={
    Vector3.new(-56,0,-40), Vector3.new(0,0,-40), Vector3.new(56,0,-40),
    Vector3.new(-56,0,44), Vector3.new(0,0,44), Vector3.new(56,0,44),
}
local function buildWing(plot,tier)
    local o=plot.position+wingOffsets[tier]
    local m=Instance.new("Model")
    m.Name=string.format("T%d_COMPLETE_PRODUCTION_HALL",tier)
    m.Parent=plot.buildings
    local tint=Config.TIERS[tier].accent
    localPart(m,o,"DedicatedFloor",Vector3.new(49,.6,62),Vector3.new(0,1,0),Color3.fromRGB(48,57,62),Enum.Material.DiamondPlate)
    for sx=-1,1,2 do
        for sz=-1,1,2 do
            localPart(m,o,"SteelPillar",Vector3.new(2,24,2),Vector3.new(sx*23,13,sz*30),steel)
            localPart(m,o,"PillarWarningStrip",Vector3.new(2.1,1,2.1),Vector3.new(sx*23,3,sz*30),tint,Enum.Material.Neon)
        end
        localPart(m,o,"NorthSouthGirder",Vector3.new(2,2,62),Vector3.new(sx*23,25,0),steel)
    end
    for sz=-1,1,2 do
        localPart(m,o,"EastWestGirder",Vector3.new(49,2,2),Vector3.new(0,25,sz*30),steel)
    end
    local roof=localPart(m,o,"IndustrialRoof",Vector3.new(47,1.2,57),Vector3.new(0,27,0),Color3.fromRGB(36,48,57),Enum.Material.Metal)
    roof.Transparency=.18
    for i=-2,2 do
        localPart(m,o,"Skylight",Vector3.new(5,.22,54),Vector3.new(i*8,27.68,0),Color3.fromRGB(63,104,120),Enum.Material.Glass)
    end
    localPart(m,o,"SafetyWalkway",Vector3.new(46,.18,3),Vector3.new(0,1.48,0),tint,Enum.Material.Neon)
    local panel=localPart(m,o,"ProductionHallSign",Vector3.new(25,4,1),Vector3.new(0,23,-30.6),black,Enum.Material.Metal)
    local surface=Instance.new("SurfaceGui")
    surface.Face=Enum.NormalId.Front
    surface.Parent=panel
    local label=Instance.new("TextLabel")
    label.Size=UDim2.fromScale(1,1)
    label.BackgroundTransparency=1
    label.TextColor3=tint
    label.Font=Enum.Font.GothamBlack
    label.TextScaled=true
    label.Text="0"..tier.." / "..Config.TIERS[tier].title
    label.Parent=surface
    local beacon=localPart(m,o,"FactoryPowerBeacon",Vector3.new(2,4,2),Vector3.new(19,29,-20),tint,Enum.Material.Neon)
    glow(beacon,.7,tint)
    -- A new hall changes the facility silhouette and its visible roof-line.
    if tier==4 then
        for x=-1,1,2 do
            localPart(m,o,"HeavyLiftGantry",Vector3.new(2,10,2),Vector3.new(x*18,31,0),rust)
        end
        localPart(m,o,"GantryBeam",Vector3.new(39,2,2),Vector3.new(0,36,0),yellow)
    elseif tier==6 then
        localPart(m,o,"StrategicCommunicationsMast",Vector3.new(2,43,2),Vector3.new(0,49,17),steel)
        for i=1,3 do
            localPart(m,o,"RadarBracket",Vector3.new(13,.7,1),Vector3.new(0,38+i*7,17),tint,Enum.Material.Neon,nil,CFrame.Angles(0,i*1.05,0))
        end
    end
end

function World.BuildUpgrade(plot,index)
    local data=Config.UPGRADES[index]
    if not data then return end
    local tier,step=data.tier,data.step
    if step==1 then buildWing(plot,tier) end
    local anchor=plot.position+wingOffsets[tier]
    local col=(step-1)%5
    local row=math.floor((step-1)/5)
    local o=anchor+Vector3.new(-18+col*9,0,-15+row*31)
    local m=Instance.new("Model")
    m.Name=string.format("UPGRADE_%02d_%s",index,data.name)
    m.Parent=plot.buildings
    local accent=Config.TIERS[tier].accent
    localPart(m,o,"EquipmentPlatform",Vector3.new(7.8,.9,13.5),Vector3.new(0,2,0),Color3.fromRGB(45,55,61),Enum.Material.DiamondPlate)
    localPart(m,o,"WarningPanel",Vector3.new(7.6,.1,1),Vector3.new(0,2.55,-6),accent,Enum.Material.Neon)
    local frame=localPart(m,o,"MachineHousing",Vector3.new(6.5,5,6.5),Vector3.new(0,5,0),Color3.fromRGB(73,86,90),Enum.Material.Metal)
    localPart(m,o,"ControlPanel",Vector3.new(3,.2,2.6),Vector3.new(0,7,-3.4),black,Enum.Material.Metal,nil,CFrame.Angles(math.rad(28),0,0))
    for j=-1,1,2 do
        localPart(m,o,"SignalLED",Vector3.new(.4,.4,.25),Vector3.new(j,7.15,-3.58),accent,Enum.Material.Neon)
    end
    local stageStyle=(step-1)%4
    if tier==1 then
        localPart(m,o,"PowerCylinder",Vector3.new(7.2,4,4),Vector3.new(0,10,1),Color3.fromRGB(70,110,119),Enum.Material.Metal,Enum.PartType.Cylinder,CFrame.Angles(0,0,math.rad(90)))
        localPart(m,o,"ArcElectrode",Vector3.new(3,1,3),Vector3.new(0,13.8,1),accent,Enum.Material.Neon)
        for j=-1,1,2 do
            localPart(m,o,"ConduitPipe",Vector3.new(7,1.2,1.2),Vector3.new(j*2.3,10,-1.9),rust,Enum.Material.Metal,Enum.PartType.Cylinder,CFrame.Angles(0,0,math.rad(90)))
        end
    elseif tier==2 then
        for j=1,3 do
            localPart(m,o,"MachinedBarrel",Vector3.new(8.5,.9,.9),Vector3.new((j-2)*1.9,9,-1),black,Enum.Material.Metal,Enum.PartType.Cylinder,CFrame.Angles(0,math.rad(90),0))
        end
        localPart(m,o,"IndustrialRoboticArm",Vector3.new(1.4,6,1.4),Vector3.new(2.2,9.5,2),accent,Enum.Material.Metal,nil,CFrame.Angles(0,0,math.rad(32)))
        localPart(m,o,"GunPressHead",Vector3.new(4,2,4),Vector3.new(0,11,2),steel)
    elseif tier==3 then
        for j=-1,1 do
            localPart(m,o,"CompositeArmorPlate",Vector3.new(1.5,7,5),Vector3.new(j*2.2,10,0),Color3.fromRGB(62+step*2,82+step,92),Enum.Material.Metal,nil,CFrame.Angles(0,0,math.rad(22)))
        end
        localPart(m,o,"PressureHydraulicRam",Vector3.new(4,1.5,4),Vector3.new(0,13,0),accent,Enum.Material.Metal)
    elseif tier==4 then
        localPart(m,o,"ConveyorTracks",Vector3.new(6,1.2,9),Vector3.new(0,8,0),black,Enum.Material.Metal)
        for j=-1,1,2 do
            localPart(m,o,"VehicleTread",Vector3.new(1.2,2.5,9),Vector3.new(j*2.7,9.7,0),rust,Enum.Material.Metal)
        end
        localPart(m,o,"ArmoredHull",Vector3.new(5,2,7),Vector3.new(0,10,0),steel,Enum.Material.Metal)
        localPart(m,o,"Turret",Vector3.new(3,1.8,3),Vector3.new(0,12,0),Color3.fromRGB(72,95,88),Enum.Material.Metal)
        localPart(m,o,"TurretBarrel",Vector3.new(5,.6,.6),Vector3.new(0,12,-3),black,Enum.Material.Metal,Enum.PartType.Cylinder,CFrame.Angles(0,math.rad(90),0))
    elseif tier==5 then
        localPart(m,o,"EquipmentRack",Vector3.new(6,7,1),Vector3.new(0,10,2.5),steel)
        for j=-1,1 do
            localPart(m,o,"TrainingRifle",Vector3.new(.5,5,.5),Vector3.new(j*1.7,10,1.8),black,Enum.Material.Metal)
        end
        localPart(m,o,"ServerBlock",Vector3.new(4,4,3),Vector3.new(0,9,-1),Color3.fromRGB(42,52,64),Enum.Material.Metal)
        localPart(m,o,"CommDisplay",Vector3.new(3,.1,2),Vector3.new(0,11.1,-1),accent,Enum.Material.Neon)
    else
        local height=7+(step*1.4)
        localPart(m,o,"ReinforcedSilo",Vector3.new(height,4,4),Vector3.new(0,5+height/2,0),steel,Enum.Material.Metal,Enum.PartType.Cylinder,CFrame.Angles(0,0,math.rad(90)))
        localPart(m,o,"WarheadNose",Vector3.new(2.8,4.5,2.8),Vector3.new(0,6+height,0),rust,Enum.Material.Metal,Enum.PartType.Ball)
        for j=1,3 do
            localPart(m,o,"SiloFin",Vector3.new(1,.6,3.5),Vector3.new(0,6+j*2,1.4),accent,Enum.Material.Neon)
        end
    end
    if stageStyle==0 then
        local cylinder=localPart(m,o,"AirVent",Vector3.new(4,2,2),Vector3.new(2.4,10.5,3.5),black,Enum.Material.Metal,Enum.PartType.Cylinder,CFrame.Angles(0,0,math.rad(90)))
        local smoke=Instance.new("ParticleEmitter")
        smoke.Name="CoolantVapor"
        smoke.Color=ColorSequence.new(Color3.fromRGB(204,217,218))
        smoke.Transparency=NumberSequence.new(.45,1)
        smoke.Size=NumberSequence.new(1.5,4)
        smoke.Lifetime=NumberRange.new(.8,1.4)
        smoke.Rate=2
        smoke.Speed=NumberRange.new(1,3)
        smoke.Parent=cylinder
    end
    localPart(m,o,"EquipmentID",Vector3.new(2,.15,1),Vector3.new(0,2.62,5),accent,Enum.Material.Neon)
    local refined=prefab("Machine_T"..tier,m,o+Vector3.new(0,3,0))
    if refined then
        for _,child in ipairs(m:GetChildren()) do
            if child:IsA("BasePart") and child.Name~="EquipmentPlatform" and child.Name~="WarningPanel" then child:Destroy() end
        end
    end
    return m
end

function World.CreateUnitVisual(unitId, ownerId, position, loadout, weapon, armor, chassis, mercenary)
    local model=Instance.new("Model")
    model.Name=(mercenary and "MERC_" or "UNIT_")..unitId
    model:SetAttribute("OwnerId",ownerId)
    model:SetAttribute("HP",1)
    model.Parent=World.Folder
    local root=make(model,"Root",Vector3.new(1,1,1),CFrame.new(position),black,Enum.Material.Metal)
    root.Transparency=1
    root.CanCollide=false
    model.PrimaryPart=root
    local mappedName=({infantry="Infantry",truck="Truck",apc="APC",tank="Tank"})[chassis.id]
    local imported=prefab(mappedName,model,position)
    if imported then return model end
    local tint=mercenary and Color3.fromRGB(233,173,70) or Color3.fromRGB(78,180,161)
    if chassis.id=="infantry" then
        local body=localPart(model,position,"CombatVest",Vector3.new(3,3,1.8),Vector3.new(0,3.6,0),Color3.fromRGB(62,81,74),Enum.Material.Fabric)
        localPart(model,position,"Helmet",Vector3.new(2,1.7,2),Vector3.new(0,6.2,0),Color3.fromRGB(81,101,89),Enum.Material.Metal,Enum.PartType.Ball)
        localPart(model,position,"Visor",Vector3.new(1.4,.5,.25),Vector3.new(0,6.35,-1),Color3.fromRGB(23,34,38),Enum.Material.Glass)
        for j=-1,1,2 do
            localPart(model,position,"Leg",Vector3.new(.9,2.2,1),Vector3.new(j*.7,1.1,0),black,Enum.Material.Fabric)
            localPart(model,position,"Arm",Vector3.new(.8,2.8,.9),Vector3.new(j*2,3.5,0),Color3.fromRGB(70,83,76),Enum.Material.Fabric)
        end
        localPart(model,position,"PrimaryWeapon",Vector3.new(.6,.55,3.7),Vector3.new(1.45,3.4,-1.75),black,Enum.Material.Metal)
        if armor.id=="shield" then
            localPart(model,position,"BallisticShield",Vector3.new(3.3,4,.6),Vector3.new(-.8,3.4,-1.6),Color3.fromRGB(59,73,78),Enum.Material.DiamondPlate)
        end
        localPart(model,position,"FactionStripe",Vector3.new(2.8,.25,.15),Vector3.new(0,4.5,-.98),tint,Enum.Material.Neon)
    else
        local width=chassis.id=="tank" and 12 or (chassis.id=="apc" and 10 or 8)
        local length=chassis.id=="tank" and 19 or (chassis.id=="apc" and 16 or 13)
        localPart(model,position,"VehicleHull",Vector3.new(width,4.5,length),Vector3.new(0,4.4,0),Color3.fromRGB(72,89,77),Enum.Material.Metal)
        localPart(model,position,"ArmoredCabin",Vector3.new(width-2,3,length*.52),Vector3.new(0,7,2),Color3.fromRGB(48,70,66),Enum.Material.Metal)
        for side=-1,1,2 do
            localPart(model,position,"RunningGear",Vector3.new(1.7,3,length),Vector3.new(side*(width/2+.3),2.5,0),black,Enum.Material.DiamondPlate)
            for k=-2,2 do
                localPart(model,position,"Roadwheel",Vector3.new(.6,2.3,2.3),Vector3.new(side*(width/2+1.25),2.2,k*(length/5)),Color3.fromRGB(42,47,47),Enum.Material.Metal,Enum.PartType.Cylinder)
            end
        end
        localPart(model,position,"Turret",Vector3.new(width*.55,2.6,length*.33),Vector3.new(0,9,-2),Color3.fromRGB(81,105,86),Enum.Material.Metal)
        localPart(model,position,"MainGun",Vector3.new(length*.55,1.2,1.2),Vector3.new(0,9,-length*.43),black,Enum.Material.Metal,Enum.PartType.Cylinder,CFrame.Angles(0,math.rad(90),0))
        localPart(model,position,"DivisionBadge",Vector3.new(3,.2,2),Vector3.new(0,6.8,length*.28),tint,Enum.Material.Neon)
    end
    return model
end

function World.SetZoneOwner(zoneId, ownerName, ownerId, progress, oilRate)
    local zone=World.ZONES[zoneId]
    if not zone then return end
    local color=ownerId and Color3.fromRGB(105,239,183) or yellow
    local prefix=ownerId and (ownerName.." 지배") or "중립 거점"
    zone.label.Text=zoneId.." | "..prefix.."\n"..math.floor(progress).."% • +"..oilRate.." OIL/s"
    zone.label.TextColor3=color
end

return World
]==])
scriptObj(SP:WaitForChild("StarterPlayerScripts"),"LocalScript","Client",[==[-- DUNE ARMORY TYCOON | responsive industrial command HUD
local Players=game:GetService("Players")
local TweenService=game:GetService("TweenService")
local UserInputService=game:GetService("UserInputService")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local Config=require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local remote=ReplicatedStorage:WaitForChild("DuneRemotes"):WaitForChild("GameEvent")

local UI={bg=Color3.fromRGB(14,23,31),panel=Color3.fromRGB(22,34,44),card=Color3.fromRGB(30,44,53),border=Color3.fromRGB(55,76,82),mint=Color3.fromRGB(87,220,187),amber=Color3.fromRGB(248,188,90),muted=Color3.fromRGB(158,173,179),white=Color3.fromRGB(235,245,245),red=Color3.fromRGB(252,127,119),blue=Color3.fromRGB(99,188,242)}
local gui=Instance.new("ScreenGui")
gui.Name="DUNE_CommandInterface"
gui.ResetOnSpawn=false
gui.IgnoreGuiInset=false
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
gui.DisplayOrder=17
gui.Parent=player:WaitForChild("PlayerGui")
local scale=Instance.new("UIScale")
scale.Parent=gui
local function resize()
    local camera=workspace.CurrentCamera
    if not camera then return end
    local v=camera.ViewportSize
    scale.Scale=math.clamp(math.min(v.X/1280,v.Y/800),.63,1.2)
end
resize()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    resize()
    if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
end)
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end

local function corner(parent,r)
    local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 9) c.Parent=parent return c
end
local function stroke(parent,color,thickness)
    local s=Instance.new("UIStroke") s.Color=color or UI.border s.Thickness=thickness or 1 s.Transparency=.25 s.Parent=parent return s
end
local function pad(parent,l,t,r,b)
    local p=Instance.new("UIPadding")
    p.PaddingLeft=UDim.new(0,l or 0) p.PaddingTop=UDim.new(0,t or 0)
    p.PaddingRight=UDim.new(0,r or l or 0) p.PaddingBottom=UDim.new(0,b or t or 0)
    p.Parent=parent return p
end
local function text(parent,str,size,color,bold,position,dimensions)
    local t=Instance.new("TextLabel")
    t.BackgroundTransparency=1
    t.Text=str
    t.TextColor3=color or UI.white
    t.Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham
    t.TextSize=size or 15
    t.TextWrapped=true
    t.TextXAlignment=Enum.TextXAlignment.Left
    t.TextYAlignment=Enum.TextYAlignment.Center
    t.Position=position or UDim2.new(0,0,0,0)
    t.Size=dimensions or UDim2.new(1,0,0,28)
    t.Parent=parent
    return t
end
local function panel(parent,pos,size,color)
    local f=Instance.new("Frame")
    f.BackgroundColor3=color or UI.panel
    f.BorderSizePixel=0
    f.Position=pos
    f.Size=size
    f.Parent=parent
    corner(f,11) stroke(f)
    return f
end
local function button(parent,label,height,accent)
    local b=Instance.new("TextButton")
    b.Name="Action_"..label
    b.AutoButtonColor=true
    b.BackgroundColor3=accent or UI.card
    b.TextColor3=UI.white
    b.Text=label
    b.TextSize=15
    b.Font=Enum.Font.GothamBold
    b.TextWrapped=true
    b.BorderSizePixel=0
    b.Size=UDim2.new(1,0,0,height or 44)
    b.Parent=parent
    corner(b,8) stroke(b,UI.border)
    return b
end
local function listFrame(parent)
    local frame=Instance.new("Frame")
    frame.Size=UDim2.new(1,0,0,0)
    frame.BackgroundTransparency=1
    frame.AutomaticSize=Enum.AutomaticSize.Y
    frame.Parent=parent
    local layout=Instance.new("UIListLayout")
    layout.FillDirection=Enum.FillDirection.Vertical
    layout.Padding=UDim.new(0,9)
    layout.HorizontalAlignment=Enum.HorizontalAlignment.Center
    layout.SortOrder=Enum.SortOrder.LayoutOrder
    layout.Parent=frame
    return frame
end
local function bodyLabel(parent,content)
    local line=text(parent,content,13,UI.muted,false,UDim2.new(),UDim2.new(1,0,0,0))
    line.AutomaticSize=Enum.AutomaticSize.Y
    line.TextYAlignment=Enum.TextYAlignment.Top
    return line
end
local function section(parent,header,sub)
    local wrapper=listFrame(parent)
    text(wrapper,header,16,UI.amber,true,UDim2.new(),UDim2.new(1,0,0,26))
    if sub then bodyLabel(wrapper,sub) end
    return wrapper
end
local function divider(parent)
    local f=Instance.new("Frame")
    f.Size=UDim2.new(1,0,0,1)
    f.BackgroundColor3=UI.border
    f.BorderSizePixel=0
    f.Parent=parent
end

local top=panel(gui,UDim2.new(0,16,0,14),UDim2.new(1,-32,0,74),UI.bg)
pad(top,22,11,22,11)
text(top,"DUNE  /  ARMORY",22,UI.amber,true,UDim2.new(),UDim2.new(0,300,0,31))
text(top,"DESERT INDUSTRIAL WARFARE  •  CONTROL DECK",10,UI.muted,false,UDim2.new(0,1,0,34),UDim2.new(0,340,0,16))
local stats={}
local names={{"cash","CASH"},{"oil","OIL BARRELS"},{"rate","PRODUCTION / SEC"},{"units","ACTIVE FORCES"}}
for i,entry in ipairs(names) do
    local box=Instance.new("Frame")
    box.Name=entry[1]
    box.BackgroundTransparency=1
    box.Position=UDim2.new(1,-i*177+20,0,0)
    box.Size=UDim2.fromOffset(163,53)
    box.Parent=top
    local name=text(box,entry[2],10,UI.muted,true,UDim2.new(0,0,0,0),UDim2.new(1,0,0,18))
    name.TextXAlignment=Enum.TextXAlignment.Right
    local value=text(box,"...",21,i==1 and UI.mint or UI.white,true,UDim2.new(0,0,0,18),UDim2.new(1,0,0,32))
    value.TextXAlignment=Enum.TextXAlignment.Right
    stats[entry[1]]=value
end

local sidebar=panel(gui,UDim2.new(0,16,0,101),UDim2.fromOffset(188,447),UI.bg)
pad(sidebar,12,18,12,12)
text(sidebar,"OPERATIONS",11,UI.muted,true,UDim2.new(0,2,0,0),UDim2.new(1,-4,0,23))
local nav=Instance.new("Frame")
nav.BackgroundTransparency=1
nav.Position=UDim2.new(0,0,0,37)
nav.Size=UDim2.new(1,0,1,-41)
nav.Parent=sidebar
local navLayout=Instance.new("UIListLayout")
navLayout.Padding=UDim.new(0,10)
navLayout.Parent=nav
local navItems={{id="factory",label="01   FACTORY  /  공장"},{id="units",label="02   ARMORY  /  병과"},{id="war",label="03   WAR ROOM  /  작전"},{id="shop",label="04   ROBUX  /  보급"},{id="help",label="05   INTEL  /  안내"}}
local navButtons={}
for _,entry in ipairs(navItems) do
    local b=button(nav,entry.label,59,UI.panel)
    b.TextXAlignment=Enum.TextXAlignment.Left
    pad(b,13,0,3,0)
    navButtons[entry.id]=b
end
local main=panel(gui,UDim2.new(0,218,0,101),UDim2.fromOffset(490,655),UI.bg)
local title=text(main,"FACTORY  /  기지 확장",23,UI.white,true,UDim2.new(0,20,0,17),UDim2.new(1,-40,0,34))
local subtitle=text(main,"60단계 모듈형 군수 산업단지",12,UI.muted,false,UDim2.new(0,20,0,56),UDim2.new(1,-40,0,25))
local scroll=Instance.new("ScrollingFrame")
scroll.Name="ModuleContent"
scroll.BackgroundTransparency=1
scroll.BorderSizePixel=0
scroll.Position=UDim2.new(0,17,0,98)
scroll.Size=UDim2.new(1,-34,1,-112)
scroll.ScrollBarThickness=4
scroll.ScrollBarImageColor3=UI.amber
scroll.CanvasSize=UDim2.new()
scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y
scroll.Parent=main
local contents=Instance.new("Frame")
contents.Size=UDim2.new(1,-8,0,0)
contents.AutomaticSize=Enum.AutomaticSize.Y
contents.BackgroundTransparency=1
contents.Parent=scroll
local contentLayout=Instance.new("UIListLayout")
contentLayout.Padding=UDim.new(0,13)
contentLayout.SortOrder=Enum.SortOrder.LayoutOrder
contentLayout.Parent=contents

local statusPanel=panel(gui,UDim2.new(1,-260,1,-107),UDim2.fromOffset(242,87),UI.bg)
pad(statusPanel,14,13,14,10)
local statusTitle=text(statusPanel,"TACTICAL STATUS",12,UI.amber,true,UDim2.new(),UDim2.new(1,0,0,20))
local statusBody=text(statusPanel,"거점 및 출고 대기",12,UI.white,false,UDim2.new(0,0,0,23),UDim2.new(1,0,0,44))

local toast=panel(gui,UDim2.new(.5,-205,0,104),UDim2.fromOffset(410,78),UI.panel)
toast.Visible=false
toast.ZIndex=50
local toastLabel=text(toast,"",16,UI.white,true,UDim2.new(0,16,0,6),UDim2.new(1,-32,1,-12))
toastLabel.TextXAlignment=Enum.TextXAlignment.Center
toastLabel.ZIndex=51
local toastIndex=0
local function showToast(message,kind)
    toastIndex+=1
    local idx=toastIndex
    toastLabel.Text=tostring(message)
    toastLabel.TextColor3=kind=="error" and UI.red or (kind=="success" and UI.mint or UI.amber)
    toast.Visible=true
    toast.BackgroundTransparency=.05
    task.delay(3.5,function()
        if idx==toastIndex then
            local tween=TweenService:Create(toast,TweenInfo.new(.4),{BackgroundTransparency=1})
            tween:Play()
            tween.Completed:Wait()
            if idx==toastIndex then toast.Visible=false end
        end
    end)
end
local data={cash=0,oil=0,upgrades=0,rate=0,zones={},zone="OMEGA",units=0,unitCap=12,airstrikes=0}
local selected={weapon="pistol",armor="uniform",support="basic",chassis="infantry"}
local isMercenary=false
local activeTab="factory"
local renderedUpgrade=-1
local renderedZone=""
local renderedOwned=-1

local function clearContents()
    for _,item in ipairs(contents:GetChildren()) do
        if item~=contentLayout then item:Destroy() end
    end
end
local function available(spec) return spec.upgrade<=(data.upgrades or 0) end
local function findCurrent(list,id)
    return Config.Find(list,id) or list[1]
end
local function showFactory()
    local topSection=section(contents,"CONSTRUCTION QUEUE","시설을 하나씩 매입하면 10단계마다 새로운 건물이 생성됩니다. 공장 각 설비도 개별적으로 보강됩니다.")
    local index=data.upgrades+1
    local current=Config.UPGRADES[index]
    if current then
        local progress=button(topSection,"다음 업그레이드 구매  ·  $"..Config.Format(current.cost).."\n"..string.format("%02d  %s  /  +$%s/s",index,current.name,Config.Format(current.income)),68,UI.card)
        progress.TextColor3=UI.mint
        progress.MouseButton1Click:Connect(function() remote:FireServer("BUY_UPGRADE") end)
    else
        local done=button(topSection,"60/60  ALL FACTORIES ONLINE  ✓",66,UI.card)
        done.TextColor3=UI.mint
    end
    divider(contents)
    local grid=section(contents,"UPGRADE CATALOGUE   /   60 MODULES","기초 인프라 → 총기 → 방호 장비 → 기갑 → 병영 → 전략 시설")
    for _,spec in ipairs(Config.UPGRADES) do
        local unlocked=spec.id<=data.upgrades
        local nextOne=spec.id==data.upgrades+1
        local b=button(grid,string.format("%02d   %s    %s\n%s  /  +$%s/s",spec.id,spec.name,unlocked and "✓ 건설 완료" or (nextOne and "◆ 건설 가능" or "🔒 순차 해금"),Config.Format(spec.cost),Config.Format(spec.income)),53,nextOne and Color3.fromRGB(38,73,65) or UI.panel)
        b.TextSize=13
        b.TextXAlignment=Enum.TextXAlignment.Left
        pad(b,9,0,9,0)
        b.TextColor3=unlocked and UI.muted or (nextOne and UI.mint or UI.white)
        b.MouseButton1Click:Connect(function()
            if nextOne then remote:FireServer("BUY_UPGRADE")
            elseif unlocked then showToast("이미 건설된 설비입니다.","info")
            else showToast("이전 업그레이드부터 순서대로 건설하세요.","error") end
        end)
    end
end
local function showUnits()
    local intro=section(contents,"BUILD YOUR OWN DIVISION","장비 하나하나에 가격이 붙습니다. 용병은 더 비싸지만 전투 성능이 높습니다. 보병·수송트럭·장갑차·전차가 모두 실제 전장 유닛으로 출고됩니다.")
    local specs={{list=Config.CHASSIS,key="chassis",label="기체 / 병종"},{list=Config.WEAPONS,key="weapon",label="주무장"},{list=Config.ARMORS,key="armor",label="방호 장비"},{list=Config.SUPPORTS,key="support",label="보조 장비"}}
    for _,entry in ipairs(specs) do
        local holder=section(contents,string.upper(entry.label),"선택 버튼을 누르면 해당 장비를 순환합니다.")
        local function labelValue()
            local item=findCurrent(entry.list,selected[entry.key])
            return item.name.."   /  $"..Config.Format(item.price)..(available(item) and "" or "   ["..item.upgrade.."단계 필요]")
        end
        local b=button(holder,"◀  "..labelValue().."  ▶",52,UI.panel)
        b.MouseButton1Click:Connect(function()
            local i=1
            for j,it in ipairs(entry.list) do if it.id==selected[entry.key] then i=j break end end
            i=i%#entry.list+1
            selected[entry.key]=entry.list[i].id
            b.Text="◀  "..labelValue().."  ▶"
            -- Update the order summary when the player changes an equipment slot.
            if _G.__DUNE_UPDATE_ORDER then _G.__DUNE_UPDATE_ORDER() end
        end)
    end
    divider(contents)
    local order=section(contents,"UNIT MANUFACTURING","생산 병력은 기본 가격, 용병은 +65% 가격으로 출고됩니다.")
    local mode=button(order,"모드 : 자체 병력 생산  /  눌러서 용병 전환",48)
    local summary=text(order,"계산 중",14,UI.mint,true,UDim2.new(),UDim2.new(1,0,0,58))
    summary.TextWrapped=true
    _G.__DUNE_UPDATE_ORDER=function()
        local price=Config.LoadoutCost(selected,isMercenary)
        summary.Text="출고 비용  $"..Config.Format(price or 0).."\n운용 한도  "..data.units.." / "..data.unitCap
        mode.Text=isMercenary and "모드 : 용병 계약  /  눌러서 자체 생산 전환" or "모드 : 자체 병력 생산  /  눌러서 용병 전환"
    end
    mode.MouseButton1Click:Connect(function() isMercenary=not isMercenary _G.__DUNE_UPDATE_ORDER() end)
    _G.__DUNE_UPDATE_ORDER()
    local buy=button(order,"부대 출고 / DEPLOY SELECTED CLASS",64,Color3.fromRGB(32,98,77))
    buy.TextColor3=UI.mint
    buy.MouseButton1Click:Connect(function()
        remote:FireServer("DEPLOY",{loadout={weapon=selected.weapon,armor=selected.armor,support=selected.support,chassis=selected.chassis},mercenary=isMercenary})
    end)
    bodyLabel(order,"출고 후 부대는 WAR ROOM에서 선택한 거점을 향해 자동 이동하며 적 부대와 교전합니다. 차량은 현재 AI 전투 유닛이며 직접 운전 기능은 아직 없습니다.")
end
local function showWar()
    section(contents,"THE OIL WAR","전장에 5개의 유전·정유 거점이 있습니다. 한 거점에 병력을 집중시키면 점령 속도가 빨라지고, 점령한 거점은 매초 원유를 생산합니다.")
    local zoneHolder=section(contents,"OBJECTIVE SELECTION","목표를 누르면 내가 출고한 부대 전체의 행군 목적지가 변경됩니다.")
    for _,z in ipairs(data.zones or {}) do
        local chosen=(data.zone==z.id)
        local b=button(zoneHolder,string.format("%s  %s  /  +%s OIL/s\n지배: %s  ·  진행: %s%%",chosen and "◆" or "◇",z.name,z.oil,z.ownerName,z.progress),64,chosen and Color3.fromRGB(42,85,73) or UI.panel)
        b.MouseButton1Click:Connect(function() remote:FireServer("TARGET_ZONE",z.id) end)
    end
    divider(contents)
    local oil=section(contents,"OIL EXPORT CONTRACTS","유전에서 확보한 원유는 한번에 판매할 수 있습니다. 배럴당 $"..Config.OIL_SELL_PRICE..".")
    local sell=button(oil,"현재 원유 전량 출하 / SELL ALL",53,Color3.fromRGB(49,84,89))
    sell.TextColor3=UI.mint
    sell.MouseButton1Click:Connect(function() remote:FireServer("SELL_OIL") end)
    local strike=section(contents,"TACTICAL STRIKE COMMAND","전술 공습: 구매한 이용권 1개 소비. 전략 타격: 57단계 이후 $18,000 + 원유 1,800, 재사용 180초.")
    local air=button(strike,"전술 공습  /  TARGET "..data.zone.."   ["..(data.airstrikes or 0).." CHARGES]",58,UI.card)
    air.MouseButton1Click:Connect(function() remote:FireServer("AIRSTRIKE",data.zone) end)
    local nuke=button(strike,"핵 전략 타격  /  TARGET "..data.zone.."",58,UI.card)
    nuke.TextColor3=UI.amber
    nuke.MouseButton1Click:Connect(function() remote:FireServer("NUKE",data.zone) end)
    bodyLabel(strike,"안전 구역인 플레이어 기지 내부는 PvP 피해에서 제외됩니다. 전투 피해는 전장에 있는 부대와 플레이어에게만 적용됩니다.")
end
local function showShop()
    section(contents,"ROBLOX PREMIUM SUPPLY","구매를 하면 실제 전투/성장 우위를 얻습니다. 랜덤 상자나 확률형 아이템은 없습니다. 실제 로벅스 가격은 Roblox 공식 결제 화면에서 확인하세요.")
    local products={
        {kind="PASS",key="DOUBLE_PRODUCTION",name="2X PRODUCTION",detail="영구적으로 공장 현금 생산량 2배",owned=data.doubleProduction},
        {kind="PASS",key="ELITE_LOGISTICS",name="ELITE LOGISTICS",detail="영구적으로 동시 출격 부대 +4",owned=data.eliteLogistics},
        {kind="PRODUCT",key="CASH_SUPPLY",name="25,000 CASH",detail="즉시 게임머니 $25,000 지급"},
        {kind="PRODUCT",key="OIL_SUPPLY",name="750 OIL BARRELS",detail="즉시 원유 750배럴 지급"},
        {kind="PRODUCT",key="AIRSTRIKE_TOKENS",name="3 AIRSTRIKE TOKENS",detail="거점 전술 공습 3회 추가"},
    }
    for _,p in ipairs(products) do
        local wrapper=section(contents,p.name,p.detail)
        local id=(p.kind=="PASS" and Config.PASSES[p.key] or Config.PRODUCTS[p.key])
        local caption=p.owned and "보유 중 / OWNED" or (id==0 and "구매 준비 중 · 상품 ID 등록 필요" or "로벅스로 구매 / ROBLOX CHECKOUT")
        local b=button(wrapper,caption,51,p.owned and UI.panel or Color3.fromRGB(46,78,70))
        b.TextColor3=p.owned and UI.muted or UI.mint
        b.MouseButton1Click:Connect(function()
            if p.owned then showToast("이미 보유한 영구 상품입니다.","info")
            elseif id==0 then showToast("개발자 상품 ID가 아직 연결되지 않았습니다.","alert")
            else remote:FireServer("PURCHASE",{kind=p.kind,key=p.key}) end
        end)
    end
    bodyLabel(contents,"유료 아이템 지급은 서버가 Roblox 구매 영수증을 검증한 후에만 처리합니다. 현금/원유/공습권은 게임 내 자원이며 실제 돈으로 환전할 수 없습니다.")
end
local function showHelp()
    local s=section(contents,"THE DUNE DOCTRINE","사막 한복판에서 맨손으로 시작해 전략 군수산업을 장악하십시오.")
    bodyLabel(s,"① FACTORY: 생산동 6개와 설비 60개를 순차 해금합니다. 건설하면 생산 속도가 영구적으로 증가하고, 내 기지에 새로운 구조물이 생깁니다.")
    bodyLabel(s,"② ARMORY: 병종(보병/트럭/장갑차/전차), 주무장, 방호 장비, 보조 장비를 조합합니다. 용병을 계약하면 병력 전투 효율을 높일 수 있습니다.")
    bodyLabel(s,"③ WAR ROOM: 목표 유전을 선택합니다. 출고한 병력이 자동으로 진군하고 근거리 적 부대와 싸우며 유전을 점령합니다.")
    bodyLabel(s,"④ ECONOMY: 기지에서 현금이 자동 생산됩니다. 유전에서 얻은 원유는 판매해 빠르게 공장을 확장할 수 있습니다.")
    bodyLabel(s,"⑤ BATTLEFIELD: 내 기지 바깥에서 마우스 왼쪽 클릭으로 지휘관의 기본 개인화기를 발사할 수 있습니다.")
    bodyLabel(s,"⑥ PREMIUM: 게임패스는 영구 혜택, 개발자 상품은 중복 구매 가능한 보급품입니다. 별도 상품 ID와 공개된 가격이 필요합니다.")
    divider(contents)
    local performance=section(contents,"PERFORMANCE / BETA NOTES","현재 서버당 공장 4곳, 중앙 거점 5곳, 자체 제작 전투 유닛, 기본 저장 시스템을 지원합니다.")
    bodyLabel(performance,"[ ] 맵은 절차적 Part 건축 기반입니다. 로고/전차/캐릭터를 Creator Store 검증 모델로 교체하면 완성도를 더 끌어올릴 수 있습니다.")
    bodyLabel(performance,"[ ] 직접 차량 운전, 정교한 보병 애니메이션, 타격별 음향·VFX, 모바일 UI 품질 검수는 다음 제작 단계입니다.")
    bodyLabel(performance,"[ ] 저장 상태는 게임을 공개한 뒤 설정 메뉴에서 Studio API 접근을 허용해야 테스트할 수 있습니다. 운영 중인 실제 게임과 별도 테스트 버전 사용을 권장합니다.")
    if game:GetService("RunService"):IsStudio() then
        local test=button(performance,"STUDIO ONLY: 전체 60단계 건설 및 자금 지급",57,Color3.fromRGB(64,59,91))
        test.MouseButton1Click:Connect(function() remote:FireServer("DEV_COMPLETE") end)
    end
end
local titles={factory={"FACTORY  /  기지 확장","60단계 모듈형 군수 산업단지"},units={"ARMORY  /  병과 설계","무장 × 방호 × 지원 × 차량"},war={"WAR ROOM  /  전략 지휘","거점 점령 · 원유 시장 · 전술 타격"},shop={"PREMIUM SUPPLY","성장 및 전장 우위용 로벅스 보급"},help={"INTELLIGENCE  /  작전 설명","플레이 가이드 및 구현 범위"}}
local function render(tab,keepScroll)
    local oldY=scroll.CanvasPosition.Y
    activeTab=tab or activeTab
    clearContents()
    title.Text=titles[activeTab][1]
    subtitle.Text=titles[activeTab][2]
    for key,b in pairs(navButtons) do
        b.BackgroundColor3=key==activeTab and Color3.fromRGB(41,86,75) or UI.panel
        b.TextColor3=key==activeTab and UI.mint or UI.white
    end
    if activeTab=="factory" then showFactory()
    elseif activeTab=="units" then showUnits()
    elseif activeTab=="war" then showWar()
    elseif activeTab=="shop" then showShop()
    elseif activeTab=="help" then showHelp() end
    scroll.CanvasPosition=Vector2.new(0,keepScroll and oldY or 0)
    renderedUpgrade=data.upgrades
    renderedZone=data.zone
    renderedOwned=data.owned
end
for _,entry in ipairs(navItems) do
    navButtons[entry.id].MouseButton1Click:Connect(function() render(entry.id,false) end)
end
local function setData(nextData)
    local oldUpgrades=data.upgrades
    local oldZone=data.zone
    local oldUnits=data.units
    local oldOwned=data.owned
    data=nextData
    stats.cash.Text="$"..Config.Format(data.cash)
    stats.oil.Text=Config.Format(data.oil)
    stats.rate.Text="$"..Config.Format(data.rate)
    stats.units.Text=data.units.." / "..data.unitCap
    statusBody.Text="업그레이드  "..data.upgrades.." / 60\n거점  "..data.owned.." / 5  ·  공습권  "..data.airstrikes
    if activeTab=="factory" and oldUpgrades~=data.upgrades then render(activeTab,true)
    elseif activeTab=="units" and oldUnits~=data.units and _G.__DUNE_UPDATE_ORDER then _G.__DUNE_UPDATE_ORDER()
    elseif activeTab=="war" and (oldZone~=data.zone or oldOwned~=data.owned) then render(activeTab,true)
    elseif activeTab=="shop" and (oldUpgrades~=data.upgrades) then render(activeTab,true) end
end
remote.OnClientEvent:Connect(function(event,payload)
    if event=="STATE" then setData(payload)
    elseif event=="TOAST" then showToast(payload.message,payload.kind)
    elseif event=="UPGRADE_FX" then
        if payload.step==1 then showToast("새로운 생산동 가동  /  TIER "..payload.tier,"success")
        else showToast("공장 장비 가동 완료  /  "..payload.step.." of 10","success") end
    end
end)
render("factory",false)
remote:FireServer("REQUEST_STATE")
-- Click on the battlefield (not a menu) to use the commander's basic weapon.
local mouse=player:GetMouse()
UserInputService.InputBegan:Connect(function(input,processed)
    if processed or input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
    local character=player.Character
    local root=character and character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    remote:FireServer("SHOOT",mouse.Hit.Position)
end)
print("[DUNE COMMAND INTERFACE] Mounted")
]==])
scriptObj(SSS,"Script","Game",[==[-- DUNE ARMORY TYCOON | authoritative economy, persistent progress, AI armies, PvP, capture, monetization
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))

local remotes = Instance.new("Folder")
remotes.Name = "DuneRemotes"
remotes.Parent = ReplicatedStorage
local remote = Instance.new("RemoteEvent")
remote.Name = "GameEvent"
remote.Parent = remotes
local states = {}
local plotByPlayer = {}
local lastAction = {}
local units = {}
local nextUnitId = 0
local saveLocks = {}
local pendingSaves = {}
local zones = {}
local initialized = false
local store = DataStoreService:GetDataStore("DUNE_ARMORY_V1")
local zonesById = {}
for _, z in ipairs(Config.ZONES) do
    zonesById[z.id] = z
    zones[z.id] = {ownerId=0, contenderId=0, progress=0, lastSeen=0}
end

local function announce(player,message,kind)
    if player and player.Parent==Players then remote:FireClient(player,"TOAST",{message=message,kind=kind or "info"}) end
end
local function broadcast(message)
    for player in pairs(states) do announce(player,message,"alert") end
end
local function fresh()
    return {cash=Config.START_CASH,oil=0,upgrades=0,kills=0,airstrikes=0,receipts={},selectedZone="OMEGA",doubleProduction=false,eliteLogistics=false,lastNuke=0,loaded=false,saveEnabled=false}
end
local function deserialize(result)
    local d=fresh()
    if type(result)~="table" then return d end
    d.cash=math.clamp(math.floor(tonumber(result.Cash) or d.cash),0,2e12)
    d.oil=math.clamp(math.floor(tonumber(result.Oil) or 0),0,1e11)
    d.upgrades=math.clamp(math.floor(tonumber(result.Upgrades) or 0),0,#Config.UPGRADES)
    d.kills=math.max(0,math.floor(tonumber(result.Kills) or 0))
    d.airstrikes=math.clamp(math.floor(tonumber(result.Airstrikes) or 0),0,100000)
    if type(result.Receipts)=="table" then
        for key, value in pairs(result.Receipts) do
            if type(key)=="string" and value==true then d.receipts[key]=true end
        end
    end
    return d
end
local function serialize(state)
    local receiptCopy={}
    for k,v in pairs(state.receipts) do if v then receiptCopy[k]=true end end
    return {Cash=state.cash,Oil=state.oil,Upgrades=state.upgrades,Kills=state.kills,Airstrikes=state.airstrikes,Receipts=receiptCopy,Revision=Config.VERSION,Updated=os.time()}
end
local function withLock(userId, callback)
    while saveLocks[userId] do task.wait(0.1) end
    saveLocks[userId]=true
    local success, result = pcall(callback)
    saveLocks[userId]=nil
    return success,result
end
local function save(player)
    local s=states[player]
    if not s or not s.saveEnabled then return false end
    local snapshot=serialize(s)
    local ok,err=withLock(player.UserId,function()
        return store:UpdateAsync("p_"..player.UserId,function(old)
            old=type(old)=="table" and old or {}
            local mergedReceipts=old.Receipts or {}
            for k,v in pairs(snapshot.Receipts) do if v then mergedReceipts[k]=true end end
            snapshot.Receipts=mergedReceipts
            return snapshot
        end)
    end)
    if not ok then warn("[Dune] save failed",player.Name,err) end
    return ok
end
local function getOwnedPass(player,id)
    if type(id)~="number" or id<=0 then return false end
    local ok, result=pcall(function() return MarketplaceService:UserOwnsGamePassAsync(player.UserId,id) end)
    if not ok then warn("[Dune] pass check failed",result) end
    return ok and result==true
end
local function passUpdate(player)
    local s=states[player]
    if not s then return end
    s.doubleProduction=getOwnedPass(player,Config.PASSES.DOUBLE_PRODUCTION)
    s.eliteLogistics=getOwnedPass(player,Config.PASSES.ELITE_LOGISTICS)
end
local function getMaxUnits(s)
    return Config.MAX_BASE_UNITS+(s.eliteLogistics and Config.MAX_PREMIUM_UNITS or 0)
end
local function aliveUnits(ownerId)
    local count=0
    for _, u in pairs(units) do if u.ownerId==ownerId then count+=1 end end
    return count
end
local function snapshotFor(player)
    local s=states[player]
    if not s then return nil end
    local owned=0
    local ownedList={}
    for _,cfg in ipairs(Config.ZONES) do
        if zones[cfg.id].ownerId==player.UserId then owned+=1 end
        local z=zones[cfg.id]
        table.insert(ownedList,{id=cfg.id,name=cfg.name,ownerId=z.ownerId,ownerName=(Players:GetPlayerByUserId(z.ownerId) and Players:GetPlayerByUserId(z.ownerId).DisplayName) or "중립",progress=math.floor(z.progress),oil=cfg.oil})
    end
    return {cash=math.floor(s.cash),oil=math.floor(s.oil),upgrades=s.upgrades,rate=Config.Income(s.upgrades)*(s.doubleProduction and 2 or 1),kills=s.kills,airstrikes=s.airstrikes,zone=s.selectedZone,zones=ownedList,owned=owned,units=aliveUnits(player.UserId),unitCap=getMaxUnits(s),doubleProduction=s.doubleProduction,eliteLogistics=s.eliteLogistics,saveEnabled=s.saveEnabled}
end
local function sync(player)
    local data=snapshotFor(player)
    if data and player.Parent==Players then remote:FireClient(player,"STATE",data) end
end
local function rateLimited(player,key,cooldown)
    local now=os.clock()
    lastAction[player]=lastAction[player] or {}
    local last=lastAction[player][key] or -100
    if now-last<(cooldown or .2) then return true end
    lastAction[player][key]=now
    return false
end
local function buyUpgrade(player)
    local s=states[player]
    local plot=plotByPlayer[player]
    if not s or not plot then return end
    local index=s.upgrades+1
    local spec=Config.UPGRADES[index]
    if not spec then announce(player,"모든 60개 시설 업그레이드를 완료했습니다!","success") return end
    if s.cash<spec.cost then announce(player,"자금 부족: $"..Config.Format(spec.cost).." 필요","error") return end
    s.cash-=spec.cost
    s.upgrades=index
    World.BuildUpgrade(plot,index)
    announce(player,string.format("%02d/60 %s 건설 완료 · 생산 수익 +$%s/s",index,spec.name,Config.Format(spec.income)),"success")
    remote:FireClient(player,"UPGRADE_FX",{tier=spec.tier,step=spec.step})
    if spec.step==1 then
        broadcast("새로운 생산 구역 가동: "..player.DisplayName.." / "..spec.label)
    elseif spec.step==10 then
        announce(player,"생산동 완공! 다음 제조 단계가 열렸습니다.","alert")
    end
    sync(player)
end
local function sellOil(player)
    local s=states[player]
    if not s then return end
    local count=math.floor(s.oil)
    if count<=0 then announce(player,"판매할 원유가 없습니다. 거점을 먼저 점령하세요.","error") return end
    s.oil=0
    local amount=count*Config.OIL_SELL_PRICE
    s.cash+=amount
    announce(player,string.format("원유 %s배럴 출하 · $%s 수익",Config.Format(count),Config.Format(amount)),"success")
    sync(player)
end
local function safeArea(position)
    for _,plot in ipairs(World.PLOTS) do
        if (Vector3.new(position.X,0,position.Z)-plot.position).Magnitude<105 then return true end
    end
    return false
end
local function removeUnit(u)
    if not units[u.id] then return end
    units[u.id]=nil
    if u.model then u.model:Destroy() end
end
local function awardKill(killerId)
    local owner=Players:GetPlayerByUserId(killerId)
    if owner and states[owner] then
        states[owner].kills+=1
        states[owner].cash+=90
    end
end
local function damageUnit(target,damage,killerId)
    if not target or not units[target.id] then return end
    target.hp-=damage
    target.model:SetAttribute("HP",math.max(0,math.floor(target.hp)))
    if target.hp<=0 then
        if killerId~=target.ownerId then awardKill(killerId) end
        removeUnit(target)
    end
end
local function tracer(a,b,color,thickness)
    local distance=(b-a).Magnitude
    if distance<.2 then return end
    local p=Instance.new("Part")
    p.Name="CombatTracer"
    p.Anchored=true
    p.CanCollide=false
    p.CanTouch=false
    p.CanQuery=false
    p.Material=Enum.Material.Neon
    p.Color=color or Color3.fromRGB(255,216,114)
    p.Size=Vector3.new(thickness or .18,thickness or .18,distance)
    p.CFrame=CFrame.lookAt((a+b)/2,b)
    p.Parent=World.Folder
    Debris:AddItem(p,.16)
end
local function spawnUnit(player,loadout,mercenary)
    local s=states[player]
    local plot=plotByPlayer[player]
    if not s or not plot then return end
    if type(loadout)~="table" then return end
    local keys={"weapon","armor","support","chassis"}
    for _,key in ipairs(keys) do if type(loadout[key])~="string" or #loadout[key]>30 then return end end
    local cost,w,a,support,chassis=Config.LoadoutCost(loadout,mercenary)
    if not cost then announce(player,"잘못된 장비 편성입니다.","error") return end
    for _,item in ipairs({w,a,support,chassis}) do
        if item.upgrade>s.upgrades then
            announce(player,"이 장비는 공장 업그레이드 "..item.upgrade.."단계에 해금됩니다.","error")
            return
        end
    end
    if aliveUnits(player.UserId)>=getMaxUnits(s) then announce(player,"현역 부대 상한에 도달했습니다.","error") return end
    if s.cash<cost then announce(player,"병력 생산 예산이 부족합니다.","error") return end
    s.cash-=cost
    nextUnitId+=1
    local spawnOffset=(nextUnitId%5)*5-10
    local at=plot.position+Vector3.new(spawnOffset,1,-110)
    local visual=World.CreateUnitVisual(nextUnitId,player.UserId,at,loadout,w,a,chassis,mercenary)
    local bonus=mercenary and 1.32 or 1.0
    local u={id=nextUnitId,ownerId=player.UserId,model=visual,position=at,hp=a.hp*chassis.hpFactor*bonus,maxHp=a.hp*chassis.hpFactor*bonus,
        speed=a.speed*chassis.speedFactor*(mercenary and 1.14 or 1),damage=w.damage*chassis.damageFactor*bonus,range=w.range,interval=w.interval,
        regen=support.regen,capture=support.capture,weapon=w.id,chassis=chassis.id,lastAttack=0}
    visual:SetAttribute("HP",math.floor(u.hp))
    units[u.id]=u
    announce(player,(mercenary and "용병 고용 완료" or "자체 생산 병력 출고").." · "..chassis.name.." / "..w.name,"success")
    sync(player)
end
local function commanderShot(player,target)
    if typeof(target)~="Vector3" then return end
    local s=states[player]
    local char=player.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    if not s or not root or not hum or hum.Health<=0 or safeArea(root.Position) then return end
    if target.X~=target.X or target.Y~=target.Y or target.Z~=target.Z then return end
    local origin=root.Position+Vector3.new(0,1.4,0)
    local travel=target-origin
    if travel.Magnitude<1 or travel.Magnitude>10000 then return end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={char}
    local result=workspace:Raycast(origin,travel.Unit*135,params)
    local hitPos=result and result.Position or origin+travel.Unit*135
    tracer(origin,hitPos,Color3.fromRGB(255,218,125),.16)
    if not result then return end
    for _,unit in pairs(units) do
        if unit.ownerId~=player.UserId and result.Instance:IsDescendantOf(unit.model) then
            damageUnit(unit,18,player.UserId)
            return
        end
    end
    local targetPlayer=Players:GetPlayerFromCharacter(result.Instance:FindFirstAncestorOfClass("Model"))
    if targetPlayer and targetPlayer~=player and not safeArea(hitPos) then
        local otherHum=targetPlayer.Character and targetPlayer.Character:FindFirstChildOfClass("Humanoid")
        if otherHum then otherHum:TakeDamage(12) end
    end
end

local function deployStrike(player,zoneId,nuclear)
    local s=states[player]
    local cfg=zonesById[zoneId]
    if not s or not cfg then return end
    local now=os.clock()
    if nuclear then
        if s.upgrades<57 then announce(player,"핵 전략 타격은 57단계 사일로부터 가능합니다.","error") return end
        if now-s.lastNuke<180 then announce(player,"전략 타격 재정비 중입니다.","error") return end
        if s.cash<18000 or s.oil<1800 then announce(player,"전략 타격 비용: $18,000 + 원유 1,800","error") return end
        s.cash-=18000
        s.oil-=1800
        s.lastNuke=now
    else
        if s.airstrikes<1 then announce(player,"전술 공습 이용권이 없습니다. 상점에서 구매할 수 있습니다.","error") return end
        s.airstrikes-=1
    end
    local origin=cfg.pos+Vector3.new(0,3,0)
    local radius=nuclear and 103 or 69
    local explosion=Instance.new("Part")
    explosion.Name=nuclear and "StrategicBlast" or "TacticalAirburst"
    explosion.Shape=Enum.PartType.Ball
    explosion.Anchored=true
    explosion.CanCollide=false
    explosion.CanQuery=false
    explosion.CanTouch=false
    explosion.Material=Enum.Material.Neon
    explosion.Color=nuclear and Color3.fromRGB(244,157,69) or Color3.fromRGB(255,214,110)
    explosion.Transparency=.18
    explosion.Size=Vector3.new(2,2,2)
    explosion.CFrame=CFrame.new(origin)
    explosion.Parent=World.Folder
    TweenService:Create(explosion,TweenInfo.new(.95,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),{Size=Vector3.new(radius*2,radius*2,radius*2),Transparency=1}):Play()
    Debris:AddItem(explosion,1.05)
    for _,unit in pairs(units) do
        if unit.ownerId~=player.UserId and (unit.position-origin).Magnitude<radius then
            damageUnit(unit,nuclear and 520 or 185,player.UserId)
        end
    end
    for other in pairs(states) do
        if other~=player and other.Character then
            local hrp=other.Character:FindFirstChild("HumanoidRootPart")
            local hum=other.Character:FindFirstChildOfClass("Humanoid")
            if hrp and hum and not safeArea(hrp.Position) and (hrp.Position-origin).Magnitude<radius then
                hum:TakeDamage(nuclear and 130 or 65)
            end
        end
    end
    broadcast((nuclear and "전략 핵탄두" or "전술 공습").." 발사! "..player.DisplayName.." → "..cfg.name)
    sync(player)
end
local function combatTick(dt)
    local now=os.clock()
    for _,u in pairs(units) do
        if units[u.id] then
            local nearest,nearestDistance=nil,math.huge
            local enemyPlayer=nil
            for _,other in pairs(units) do
                if other.id~=u.id and other.ownerId~=u.ownerId then
                    local distance=(other.position-u.position).Magnitude
                    if distance<nearestDistance then nearest=other nearestDistance=distance enemyPlayer=nil end
                end
            end
            for player in pairs(states) do
                if player.UserId~=u.ownerId and player.Character then
                    local hrp=player.Character:FindFirstChild("HumanoidRootPart")
                    local hum=player.Character:FindFirstChildOfClass("Humanoid")
                    if hrp and hum and hum.Health>0 and not safeArea(hrp.Position) then
                        local distance=(hrp.Position-u.position).Magnitude
                        if distance<nearestDistance then nearest=hrp nearestDistance=distance enemyPlayer=hum end
                    end
                end
            end
            local owner=Players:GetPlayerByUserId(u.ownerId)
            local s=owner and states[owner]
            local targetPos=zonesById[s and s.selectedZone or "OMEGA"].pos+Vector3.new(12,1,11)
            if nearest and nearestDistance<math.max(100,u.range*1.15) then
                targetPos=(typeof(nearest)=="Instance") and nearest.Position or nearest.position
            else
                nearest=nil
                enemyPlayer=nil
            end
            local toTarget=Vector3.new(targetPos.X-u.position.X,0,targetPos.Z-u.position.Z)
            local dist=toTarget.Magnitude
            if nearest and nearestDistance<=u.range then
                if now-u.lastAttack>=u.interval then
                    u.lastAttack=now
                    local from=u.position+Vector3.new(0,u.chassis=="infantry" and 4 or 9,0)
                    local to=(typeof(nearest)=="Instance" and nearest.Position or nearest.position)+Vector3.new(0,3,0)
                    tracer(from,to,u.weapon=="launcher" and Color3.fromRGB(255,120,66) or Color3.fromRGB(245,201,107),u.weapon=="launcher" and .55 or .14)
                    if enemyPlayer then enemyPlayer:TakeDamage(u.damage)
                    elseif nearest then damageUnit(nearest,u.damage,u.ownerId) end
                end
            elseif dist>5 then
                local move=math.min(u.speed*dt,dist-4)
                local toward=toTarget.Unit
                local nextPos=u.position+toward*move
                u.position=Vector3.new(nextPos.X,1,nextPos.Z)
                u.model:PivotTo(CFrame.lookAt(u.position,u.position+toward))
            end
            if u.regen>0 then u.hp=math.min(u.maxHp,u.hp+u.regen*dt) end
        end
    end
end
local function captureTick()
    for _,cfg in ipairs(Config.ZONES) do
        local z=zones[cfg.id]
        local strength={}
        for _,u in pairs(units) do
            if (Vector3.new(u.position.X,0,u.position.Z)-cfg.pos).Magnitude<=37 then
                strength[u.ownerId]=(strength[u.ownerId] or 0)+u.capture
            end
        end
        local contenders=0
        local winningId=0
        local power=0
        for uid,num in pairs(strength) do
            if num>0 then contenders+=1 winningId=uid power=num end
        end
        if contenders==1 then
            if z.ownerId==winningId then
                z.progress=100
                z.contenderId=0
            elseif z.ownerId~=0 then
                z.progress=math.max(0,z.progress-math.min(22,5.5*power))
                if z.progress<=0 then z.ownerId=0 z.contenderId=winningId end
            else
                if z.contenderId~=winningId then z.contenderId=winningId z.progress=0 end
                z.progress=math.min(100,z.progress+math.min(22,7.2*power))
                if z.progress>=100 then
                    z.ownerId=winningId
                    z.contenderId=0
                    local victor=Players:GetPlayerByUserId(winningId)
                    if victor then
                        announce(victor,cfg.name.." 점령 성공! 원유 +"..cfg.oil.."/초","success")
                        broadcast(victor.DisplayName.." 군이 "..cfg.name.."을 점령했습니다.")
                    end
                end
            end
        end
        if z.ownerId~=0 then
            local owner=Players:GetPlayerByUserId(z.ownerId)
            if owner and states[owner] then states[owner].oil+=cfg.oil end
        end
        local owner=Players:GetPlayerByUserId(z.ownerId)
        World.SetZoneOwner(cfg.id,owner and owner.DisplayName or "",z.ownerId~=0 and z.ownerId or nil,z.progress,cfg.oil)
    end
end

local function onPlayerAdded(player)
    local plot
    for _,choice in ipairs(World.PLOTS) do if choice.ownerId==0 then plot=choice break end end
    if not plot then
        player:Kick("현재 전장에는 4개의 공장만 배치할 수 있습니다. 다른 서버에 접속해 주세요.")
        return
    end
    plotByPlayer[player]=plot
    World.AssignPlot(plot,player)
    local state=fresh()
    states[player]=state
    local loadedOk,loaded=pcall(function() return store:GetAsync("p_"..player.UserId) end)
    if loadedOk then
        state=deserialize(loaded)
        state.saveEnabled=true
        states[player]=state
    else
        warn("[Dune] DataStore unavailable. Session will NOT persist for",player.Name,loaded)
    end
    for i=1,state.upgrades do World.BuildUpgrade(plot,i) end
    task.spawn(function()
        passUpdate(player)
        sync(player)
        if not state.saveEnabled then announce(player,"데이터 저장 비활성: Studio API 설정을 확인하세요.","alert") end
    end)
    local function spawnCharacter(character)
        task.wait(.1)
        local root=character:WaitForChild("HumanoidRootPart",8)
        if root then root.CFrame=CFrame.new(plot.position+Vector3.new(0,5,-67)) end
    end
    player.CharacterAdded:Connect(spawnCharacter)
    if player.Character then task.spawn(spawnCharacter,player.Character) end
end
local function onPlayerRemoving(player)
    save(player)
    for _,u in pairs(units) do if u.ownerId==player.UserId then removeUnit(u) end end
    for _,z in pairs(zones) do
        if z.ownerId==player.UserId then z.ownerId=0 z.contenderId=0 z.progress=0 end
        if z.contenderId==player.UserId then z.contenderId=0 z.progress=0 end
    end
    local plot=plotByPlayer[player]
    if plot then World.ClearPlot(plot) end
    states[player]=nil
    plotByPlayer[player]=nil
    lastAction[player]=nil
end

local function purchaseRequest(player,kind,key)
    if type(key)~="string" then return end
    if kind=="PASS" then
        local id=Config.PASSES[key]
        if not id or id<=0 then announce(player,"패스 상품 ID가 설정되지 않았습니다.","alert") return end
        local ok,err=pcall(function() MarketplaceService:PromptGamePassPurchase(player,id) end)
        if not ok then announce(player,"상점 연결 실패: "..tostring(err),"error") end
    elseif kind=="PRODUCT" then
        local id=Config.PRODUCTS[key]
        if not id or id<=0 then announce(player,"개발자 상품 ID가 설정되지 않았습니다.","alert") return end
        local ok,err=pcall(function() MarketplaceService:PromptProductPurchase(player,id) end)
        if not ok then announce(player,"상품 구매 연결 실패: "..tostring(err),"error") end
    end
end

local function processReceipt(receipt)
    local player=Players:GetPlayerByUserId(receipt.PlayerId)
    if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
    local s=states[player]
    if not s or not s.saveEnabled then return Enum.ProductPurchaseDecision.NotProcessedYet end
    local reward=nil
    for key,id in pairs(Config.PRODUCTS) do
        if id>0 and receipt.ProductId==id then reward=Config.PRODUCT_REWARDS[key] break end
    end
    if not reward then
        warn("[Dune] Unknown product ID in receipt:",receipt.ProductId)
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end
    local purchaseId=tostring(receipt.PurchaseId)
    if s.receipts[purchaseId] then return Enum.ProductPurchaseDecision.PurchaseGranted end
    local before=serialize(s)
    local ok,result=withLock(player.UserId,function()
        return store:UpdateAsync("p_"..player.UserId,function(old)
            old=type(old)=="table" and old or before
            local receipts=old.Receipts or {}
            if receipts[purchaseId] then return old end
            local updated=serialize(s)
            for k,v in pairs(receipts) do if v then updated.Receipts[k]=true end end
            updated.Cash+=reward.cash or 0
            updated.Oil+=reward.oil or 0
            updated.Airstrikes+=reward.airstrikes or 0
            updated.Receipts[purchaseId]=true
            return updated
        end)
    end)
    if not ok or type(result)~="table" or not (result.Receipts and result.Receipts[purchaseId]) then
        warn("[Dune] Receipt processing retry:",receipt.PurchaseId,result)
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end
    local updated=deserialize(result)
    s.cash=updated.cash
    s.oil=updated.oil
    s.airstrikes=updated.airstrikes
    s.receipts=updated.receipts
    announce(player,"로벅스 상품 지급이 완료되었습니다.","success")
    sync(player)
    return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function initialize()
    if initialized then return end
    initialized=true
    World.CreateEnvironment()
    for _,plot in ipairs(World.PLOTS) do
        plot.prompt.Triggered:Connect(function(player)
            if plot.ownerId~=player.UserId then announce(player,"본인 공장에서만 업그레이드할 수 있습니다.","error") return end
            if rateLimited(player,"BUY_UPGRADE",.25) then return end
            buyUpgrade(player)
        end)
    end
    remote.OnServerEvent:Connect(function(player,action,payload)
        if not states[player] or type(action)~="string" then return end
        if rateLimited(player,action,.18) then return end
        if action=="REQUEST_STATE" then sync(player)
        elseif action=="BUY_UPGRADE" then buyUpgrade(player)
        elseif action=="SELL_OIL" then sellOil(player)
        elseif action=="DEPLOY" then
            if type(payload)~="table" then return end
            spawnUnit(player,payload.loadout,payload.mercenary==true)
        elseif action=="DEV_COMPLETE" then
            if RunService:IsStudio() then
                local st=states[player]
                local pt=plotByPlayer[player]
                if st and pt then
                    for i=st.upgrades+1,#Config.UPGRADES do World.BuildUpgrade(pt,i) end
                    st.upgrades=#Config.UPGRADES
                    st.cash=100000000
                    st.oil=10000
                    st.airstrikes=5
                    announce(player,"Studio 개발 테스트: 60개 시설이 열렸습니다.","success")
                    sync(player)
                end
            end
        elseif action=="SHOOT" then
            if not rateLimited(player,"COMMANDER_SHOOT",.34) then commanderShot(player,payload) end
        elseif action=="TARGET_ZONE" then
            if type(payload)=="string" and zonesById[payload] then
                states[player].selectedZone=payload
                announce(player,"부대 진격 목표: "..zonesById[payload].name,"info")
                sync(player)
            end
        elseif action=="AIRSTRIKE" or action=="NUKE" then
            if type(payload)=="string" and zonesById[payload] then deployStrike(player,payload,action=="NUKE") end
        elseif action=="PURCHASE" then
            if type(payload)=="table" and type(payload.kind)=="string" and type(payload.key)=="string" then
                purchaseRequest(player,payload.kind,payload.key)
            end
        end
    end)
    MarketplaceService.ProcessReceipt=processReceipt
    MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player,passId,wasPurchased)
        if not wasPurchased or not states[player] then return end
        if passId==Config.PASSES.DOUBLE_PRODUCTION or passId==Config.PASSES.ELITE_LOGISTICS then
            task.spawn(function() passUpdate(player) sync(player) end)
        end
    end)
    Players.PlayerAdded:Connect(onPlayerAdded)
    Players.PlayerRemoving:Connect(onPlayerRemoving)
    for _,p in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded,p) end
    task.spawn(function()
        while task.wait(.2) do
            local dt=.2
            combatTick(dt)
        end
    end)
    local counter=0
    task.spawn(function()
        while task.wait(1) do
            counter+=1
            captureTick()
            for player,s in pairs(states) do
                s.cash+=Config.Income(s.upgrades)*(s.doubleProduction and 2 or 1)
                if counter%2==0 then sync(player) end
                if counter%Config.SAVE_INTERVAL==0 then task.spawn(save,player) end
            end
        end
    end)
    game:BindToClose(function()
        local threads={}
        for player in pairs(states) do
            table.insert(threads,task.spawn(function() save(player) end))
        end
        task.wait(2)
    end)
    print("[DUNE ARMORY] 60 upgrades / 5 oilfields / PvP / class workshop / purchases loaded")
end
initialize()
]==])
print("[DUNE ARMORY] Installed successfully. Press Play to generate the desert world.")
