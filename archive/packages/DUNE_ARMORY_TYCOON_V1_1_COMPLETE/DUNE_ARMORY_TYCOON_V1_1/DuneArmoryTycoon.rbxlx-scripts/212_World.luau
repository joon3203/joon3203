-- World construction: an original, script-built desert industrial environment.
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
World.ANIMATED = {}
World.Elapsed = 0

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
    table.clear(World.ANIMATED)
    World.Elapsed=0
    local base = make(w,"SaharaExpanse",Vector3.new(1350,6,1350),CFrame.new(0,-3,0),sand,Enum.Material.Sand)
    -- Distant mountains help establish scale and hide the edge of the playable desert.
    for i=1,28 do
        local a=i*math.pi/14
        local r=610+(i%4)*18
        local peak=40+(i%5)*14
        local pos=Vector3.new(math.cos(a)*r,peak/2-5,math.sin(a)*r)
        local mesa=make(w,"CanyonHorizon",Vector3.new(36+(i%4)*8,peak,48),CFrame.new(pos)*CFrame.Angles(0,a,0),
            Color3.fromRGB(151+(i%3)*12,102+(i%4)*7,72+(i%2)*9),Enum.Material.Sandstone)
        mesa.CanCollide=false
    end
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
        table.insert(World.ANIMATED,{kind="pump",beam=root:FindFirstChild("PumpCrossbeam"),head=root:FindFirstChild("PumpHead"),origin=p,phase=#World.ANIMATED*.7})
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
    -- Characterful architecture, roof pipes and moving shipping crates.
    for i=-2,2 do
        local pipe=localPart(m,o,"IndustrialRoofDuct",Vector3.new(3,2.4,52),Vector3.new(i*8,29,0),steel,Enum.Material.Metal)
        pipe.CanCollide=false
    end
    for i=1,4 do
        localPart(m,o,"VentStack",Vector3.new(2,8,2),Vector3.new(-20+i*9,32,19),rust,Enum.Material.Metal)
    end
    local belt=localPart(m,o,"AutomatedShippingBelt",Vector3.new(36,.5,5),Vector3.new(0,3,-23),Color3.fromRGB(25,33,37),Enum.Material.DiamondPlate)
    belt.CanCollide=false
    for i=1,3 do
        local crate=localPart(m,o,"MovingCargoCrate",Vector3.new(4,3,3.8),Vector3.new(-15+(i-1)*11,5,-23),Color3.fromRGB(150,118,73),Enum.Material.WoodPlanks)
        crate.CanCollide=false
        table.insert(World.ANIMATED,{kind="cargo",part=crate,origin=o+Vector3.new(0,5,-23),phase=(i-1)*.33})
    end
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
        local gunLength=({knife=1.8,pistol=1.8,smg=3.3,rifle=4.5,sniper=6,lmg=5.1,launcher=4.4,grenade=4.1})[weapon.id] or 3.7
        local gunWidth=(weapon.id=="launcher" or weapon.id=="grenade") and 1.3 or .65
        local part=localPart(model,position,"PrimaryWeapon_"..weapon.id,Vector3.new(gunWidth,.65,gunLength),Vector3.new(1.45,3.4,-gunLength*.45),black,Enum.Material.Metal)
        if weapon.id=="sniper" then
            localPart(model,position,"SniperScope",Vector3.new(.35,.5,1.5),Vector3.new(1.45,4.1,-1.7),Color3.fromRGB(24,29,33),Enum.Material.Metal)
        elseif weapon.id=="lmg" then
            localPart(model,position,"AmmoBox",Vector3.new(1.1,1.1,.9),Vector3.new(1.45,2.8,-1.5),Color3.fromRGB(130,116,82),Enum.Material.Metal)
        elseif weapon.id=="knife" then
            part.Color=Color3.fromRGB(184,189,192)
        end
        if armor.id=="heavy" then
            for side=-1,1,2 do
                localPart(model,position,"ReinforcedPauldron",Vector3.new(1.6,1.5,2),Vector3.new(side*1.7,4.6,0),steel,Enum.Material.DiamondPlate)
            end
        end
        if loadout.support=="medic" then
            local med=localPart(model,position,"MedicalPack",Vector3.new(2.4,2.8,1),Vector3.new(0,3.7,1.35),Color3.fromRGB(238,236,221),Enum.Material.Fabric)
            localPart(model,position,"MedicalMark",Vector3.new(1.5,.35,.12),Vector3.new(0,4,1.94),Color3.fromRGB(195,67,67),Enum.Material.Neon)
        elseif loadout.support=="scout" or loadout.support=="command" then
            localPart(model,position,"TacticalAntenna",Vector3.new(.25,3,.25),Vector3.new(0,7.5,1),tint,Enum.Material.Neon)
        end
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
        if chassis.id=="truck" then
            localPart(model,position,"CargoBed",Vector3.new(width-.7,.6,length*.50),Vector3.new(0,6,length*.20),Color3.fromRGB(106,100,79),Enum.Material.WoodPlanks)
            for side=-1,1,2 do
                localPart(model,position,"CargoSideRail",Vector3.new(.35,3,length*.5),Vector3.new(side*(width*.48),7,length*.21),Color3.fromRGB(89,88,68),Enum.Material.Metal)
            end
            localPart(model,position,"FrontWindow",Vector3.new(width-2,.95,.2),Vector3.new(0,8.3,-length*.36),Color3.fromRGB(48,104,112),Enum.Material.Glass)
        elseif chassis.id=="apc" then
            localPart(model,position,"RemoteWeaponMount",Vector3.new(4,1.3,4),Vector3.new(0,9,-1.8),steel,Enum.Material.Metal)
            localPart(model,position,"APCAutocannon",Vector3.new(.9,.9,6),Vector3.new(0,9,-6),black,Enum.Material.Metal)
            for side=-1,1,2 do
                localPart(model,position,"SmokeLauncher",Vector3.new(1.4,1.3,2),Vector3.new(side*3.5,8.6,-1),rust,Enum.Material.Metal)
            end
        else
            localPart(model,position,"TankTurret",Vector3.new(width*.64,3.1,length*.43),Vector3.new(0,9.1,-2),Color3.fromRGB(81,105,86),Enum.Material.Metal)
            localPart(model,position,"TankMainGun",Vector3.new(1.2,1.2,length*.6),Vector3.new(0,9.3,-length*.47),black,Enum.Material.Metal)
            localPart(model,position,"CommanderHatch",Vector3.new(3,.6,3),Vector3.new(1.5,11.1,-1),Color3.fromRGB(48,59,56),Enum.Material.DiamondPlate)
            for side=-1,1,2 do
                localPart(model,position,"ReactiveArmor",Vector3.new(1.1,2.5,6),Vector3.new(side*width*.45,6,1),steel,Enum.Material.DiamondPlate)
            end
        end
        localPart(model,position,"DivisionBadge",Vector3.new(3,.2,2),Vector3.new(0,6.8,length*.28),tint,Enum.Material.Neon)
    end
    for _,desc in ipairs(model:GetDescendants()) do
        if desc:IsA("BasePart") then desc.CanCollide=false end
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

function World.BuildResearch(plot,level)
    if level<=0 then return end
    -- One physical antenna for each of the first 20 research levels; further levels
    -- evolve the central tower's light and nameplate without creating unlimited parts.
    local existing=plot.buildings:FindFirstChild("ENDGAME_RESEARCH_COMPLEX")
    if not existing then
        existing=Instance.new("Model")
        existing.Name="ENDGAME_RESEARCH_COMPLEX"
        existing.Parent=plot.buildings
        local base=plot.position+Vector3.new(0,0,78)
        local platform=make(existing,"ResearchPlatform",Vector3.new(34,2,19),CFrame.new(base+Vector3.new(0,2,0)),black,Enum.Material.DiamondPlate)
        make(existing,"ResearchTower",Vector3.new(6,57,6),CFrame.new(base+Vector3.new(0,32,0)),steel,Enum.Material.Metal)
        local beacon=make(existing,"ResearchBeacon",Vector3.new(9,8,9),CFrame.new(base+Vector3.new(0,64,0)),Color3.fromRGB(176,99,255),Enum.Material.Neon,Enum.PartType.Ball)
        glow(beacon,3.5,Color3.fromRGB(185,112,255))
        local title=textBillboard(beacon,"ADVANCED R&D  /  LV 1",13,Color3.fromRGB(235,187,255),270)
        title.Name="ResearchTitle"
        local disk=make(existing,"OrbitingCore",Vector3.new(1,22,22),CFrame.new(base+Vector3.new(0,56,0))*CFrame.Angles(0,0,math.rad(90)),Color3.fromRGB(143,120,244),Enum.Material.Neon,Enum.PartType.Cylinder)
        disk.CanCollide=false
        table.insert(World.ANIMATED,{kind="research",part=disk,origin=base+Vector3.new(0,56,0)})
    end
    local beacon=existing:FindFirstChild("ResearchBeacon")
    if beacon then
        local ui=beacon:FindFirstChild("Nameplate")
        local label=ui and ui:FindFirstChild("ResearchTitle")
        if label then label.Text="ADVANCED R&D  /  LV "..level.."\nPRODUCTION +"..math.floor(Config.Multiplier(level)*100-100).."%" end
        beacon.Color=Color3.fromHSV((level%20)/30+.55,.52,1)
    end
    if level<=20 then
        local a=level*math.pi*.61
        local pivot=plot.position+Vector3.new(0,0,78)
        local pillar=make(existing,"ResonanceArray_"..level,Vector3.new(2,9+level*.4,2),CFrame.new(pivot+Vector3.new(math.cos(a)*12,7+level*.2,math.sin(a)*6)),Color3.fromRGB(157,121,241),Enum.Material.Neon)
        pillar.CanCollide=false
    end
end
function World.PlayUpgradeEffect(plot, index)
    local upgrade=Config.UPGRADES[index]
    if not upgrade then return end
    local o=plot.position+wingOffsets[upgrade.tier]
    local spark=make(World.Folder,"FactoryConstructionPulse",Vector3.new(3,3,3),CFrame.new(o+Vector3.new(0,30,0)),Config.TIERS[upgrade.tier].accent,Enum.Material.Neon,Enum.PartType.Ball)
    spark.CanCollide=false
    spark.CanQuery=false
    local t=game:GetService("TweenService"):Create(spark,TweenInfo.new(1.1,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
        Transparency=1,Size=Vector3.new(48,48,48)})
    t:Play()
    game:GetService("Debris"):AddItem(spark,1.3)
end
function World.Animate(dt)
    World.Elapsed+=math.min(dt,.2)
    local t=World.Elapsed
    for i=#World.ANIMATED,1,-1 do
        local a=World.ANIMATED[i]
        if a.kind=="pump" then
            if a.beam and a.beam.Parent then
                a.beam.CFrame=CFrame.new(a.origin+Vector3.new(0,25,2))*CFrame.Angles(0,0,math.rad(-12)+math.sin(t*1.3+a.phase)*.16)
                if a.head and a.head.Parent then
                    a.head.CFrame=CFrame.new(a.origin+Vector3.new(-10,23+math.sin(t*1.3+a.phase)*2,2))
                end
            end
        elseif not a.part or not a.part.Parent then
            table.remove(World.ANIMATED,i)
        elseif a.kind=="cargo" then
            local u=(t*.15+a.phase)%1
            a.part.CFrame=CFrame.new(a.origin+Vector3.new(-14+u*28,0,0))
        elseif a.kind=="research" then
            a.part.CFrame=CFrame.new(a.origin)*CFrame.Angles(0,0,math.rad(90))*CFrame.Angles(0,t*.38,0)
        end
    end
end
return World
