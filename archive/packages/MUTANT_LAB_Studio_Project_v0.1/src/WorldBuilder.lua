-- MUTANT LAB: runtime-generated 3D world, no external models/assets required.
local WorldBuilder = {}

local function part(parent, name, size, cf, color, material, transparency, shape)
    local p = Instance.new("Part")
    p.Name = name
    p.Anchored = true
    p.CanCollide = true
    p.CastShadow = true
    p.Size = size
    p.CFrame = cf
    p.Color = color
    p.Material = material or Enum.Material.SmoothPlastic
    p.Transparency = transparency or 0
    if shape then p.Shape = shape end
    p.Parent = parent
    return p
end

local function neon(parent, name, size, cf, color)
    return part(parent, name, size, cf, color, Enum.Material.Neon)
end

local function glow(partObj, color, range, brightness)
    local light = Instance.new("PointLight")
    light.Color = color
    light.Range = range or 15
    light.Brightness = brightness or 1
    light.Parent = partObj
end

local function sign(parent, adornee, title, subtitle, color, width)
    local gui = Instance.new("BillboardGui")
    gui.Name = "Sign"
    gui.Adornee = adornee
    gui.AlwaysOnTop = false
    gui.Size = UDim2.fromOffset(width or 260, 75)
    gui.StudsOffsetWorldSpace = Vector3.new(0, adornee.Size.Y / 2 + 4, 0)
    gui.MaxDistance = 140
    gui.Parent = parent
    local a = Instance.new("TextLabel")
    a.BackgroundTransparency = 1
    a.Text = title
    a.Size = UDim2.fromScale(1, 0.6)
    a.TextScaled = true
    a.Font = Enum.Font.GothamBlack
    a.TextColor3 = color
    a.TextStrokeTransparency = 0.5
    a.Parent = gui
    local b = Instance.new("TextLabel")
    b.BackgroundTransparency = 1
    b.Position = UDim2.fromScale(0, 0.60)
    b.Size = UDim2.fromScale(1, 0.35)
    b.Text = subtitle or ""
    b.TextScaled = true
    b.Font = Enum.Font.GothamBold
    b.TextColor3 = Color3.fromRGB(235, 246, 255)
    b.TextStrokeTransparency = 0.4
    b.Parent = gui
end

local function cylinder(parent, name, radius, height, pos, color, material)
    return part(parent, name, Vector3.new(height, radius * 2, radius * 2),
        CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2), color, material, 0, Enum.PartType.Cylinder)
end

local function ring(parent, center, radius, color, segments, y, thickness)
    segments = segments or 28
    for i=1, segments do
        local a = i * 2 * math.pi / segments
        local p = center + Vector3.new(math.cos(a)*radius, y or 0, math.sin(a)*radius)
        local cf = CFrame.new(p) * CFrame.Angles(0, -a-math.pi/2, 0)
        neon(parent,"RingSegment",Vector3.new(2*math.pi*radius/segments+0.2, thickness or 0.5, 0.7),cf,color)
    end
end

local function prompt(parent, action, text, distance)
    local p = Instance.new("ProximityPrompt")
    p.ActionText = action
    p.ObjectText = text
    p.MaxActivationDistance = distance or 13
    p.RequiresLineOfSight = false
    p.HoldDuration = 0.15
    p.KeyboardKeyCode = Enum.KeyCode.E
    p.Parent = parent
    return p
end

local function crystal(parent, at, color, scale, title, onTrigger)
    local base = cylinder(parent,"CrystalStand",2.6*scale,0.65,at + Vector3.new(0,0.3,0),Color3.fromRGB(30,41,57),Enum.Material.Metal)
    local shaft = part(parent,"DNA Crystal",Vector3.new(2.0,3.6,2.0)*scale,
        CFrame.new(at + Vector3.new(0,2.8*scale,0))* CFrame.Angles(math.rad(10),0,math.rad(45)), color, Enum.Material.Neon)
    shaft.CanCollide = false
    glow(shaft,color,12*scale,0.9)
    sign(parent,shaft,title,"E / 터치 : DNA 추출",color,180)
    prompt(base,"DNA 추출",title,12).Triggered:Connect(onTrigger)
end

local function drawStation(parent, at, index, config, onHatch)
    local offset = at + Vector3.new(0, 1.1, 0)
    local color = config.color
    local floor = cylinder(parent,"EggStation"..index,6,1,offset,Color3.fromRGB(37,45,70),Enum.Material.Metal)
    cylinder(parent,"EggGlow",5.6,0.16,offset+Vector3.new(0,0.65,0),color,Enum.Material.Neon)
    local egg = part(parent,"MutantCapsule",Vector3.new(4,5.2,4),CFrame.new(at + Vector3.new(0,5.5,0)),color,Enum.Material.Glass,0.12,Enum.PartType.Ball)
    egg.CanCollide = false
    glow(egg,color,18,1.6)
    ring(parent,at + Vector3.new(0,6,0),4,color,16,0,0.35)
    sign(parent,egg,config.name,config.cost .. " DNA / 무료 뽑기",color,230)
    prompt(floor,"캡슐 개봉",config.name,15).Triggered:Connect(function(player)
        onHatch(player,config.id)
    end)
end

local function portal(parent, at, zone, onTravel)
    local base = cylinder(parent,"PortalBase",5.3,1,at,Color3.fromRGB(31,45,60),Enum.Material.Metal)
    cylinder(parent,"PortalDisk",4.8,0.16,at+Vector3.new(0,0.6,0),zone.color,Enum.Material.Neon)
    local orb = part(parent,"PortalCore",Vector3.new(3.6,3.6,3.6),CFrame.new(at+Vector3.new(0,3.5,0)),zone.color,Enum.Material.ForceField,0.2,Enum.PartType.Ball)
    orb.CanCollide=false
    glow(orb,zone.color,20,2)
    sign(parent,orb,zone.name,zone.cost == 0 and "무료 입장" or tostring(zone.cost).." DNA 해금",zone.color,210)
    prompt(base,"지역 이동","포탈",14).Triggered:Connect(function(player) onTravel(player,zone.id) end)
end

function WorldBuilder.Build(Config, handlers)
    local existing = workspace:FindFirstChild("MUTANT_LAB_WORLD")
    if existing then existing:Destroy() end
    local root = Instance.new("Folder")
    root.Name = "MUTANT_LAB_WORLD"
    root.Parent = workspace

    local lighting = game:GetService("Lighting")
    lighting.ClockTime = 20
    lighting.Brightness = 2.8
    lighting.Ambient = Color3.fromRGB(45,67,97)
    lighting.OutdoorAmbient = Color3.fromRGB(36,45,77)
    lighting.EnvironmentDiffuseScale = 0.4
    lighting.EnvironmentSpecularScale = 0.8
    lighting.GlobalShadows = true
    local bloom = Instance.new("BloomEffect")
    bloom.Intensity = 0.75
    bloom.Size = 29
    bloom.Threshold = 1.25
    bloom.Parent = lighting
    local atmosphere = Instance.new("Atmosphere")
    atmosphere.Density = 0.21
    atmosphere.Color = Color3.fromRGB(111,150,233)
    atmosphere.Decay = Color3.fromRGB(52,40,104)
    atmosphere.Haze = 1
    atmosphere.Parent = lighting

    local below = part(root,"DeepSpace",Vector3.new(1300,3,1300),CFrame.new(0,-35,0),Color3.fromRGB(8,11,27),Enum.Material.SmoothPlastic)
    below.CanCollide=false
    for zoneIndex,zone in ipairs(Config.Zones) do
        local center = zone.position
        local zoneRoot = Instance.new("Folder")
        zoneRoot.Name = zone.id
        zoneRoot.Parent = root
        cylinder(zoneRoot,zone.name.."Platform",73,3,center+Vector3.new(0,-2,0),Color3.fromRGB(18,28,44),Enum.Material.Metal)
        cylinder(zoneRoot,"PlatformInset",69,0.22,center+Vector3.new(0,-0.35,0),Color3.fromRGB(25,36,57),Enum.Material.Slate)
        ring(zoneRoot,center,69,zone.color,46,-0.1,0.6)
        ring(zoneRoot,center,52,Color3.fromRGB(44,78,101),38,-0.05,0.23)
        for col=1,12 do
            local t=col*2*math.pi/12
            local at=center+Vector3.new(math.cos(t)*60,0,math.sin(t)*60)
            local pyl=part(zoneRoot,"ReactorPillar",Vector3.new(3,15,3),CFrame.new(at+Vector3.new(0,7.6,0)),Color3.fromRGB(33,44,67),Enum.Material.Metal)
            neon(zoneRoot,"PillarLED",Vector3.new(3.4,1,3.4),pyl.CFrame * CFrame.new(0,5,0),zone.color)
        end
        local central=cylinder(zoneRoot,"CentralCore",12,1.2,center+Vector3.new(0,0.4,0),Color3.fromRGB(35,52,69),Enum.Material.Metal)
        cylinder(zoneRoot,"CenterNeon",11.3,0.18,center+Vector3.new(0,1.08,0),zone.color,Enum.Material.Neon)
        local reactor = part(zoneRoot,"DNA_REACTOR",Vector3.new(5,9,5),CFrame.new(center+Vector3.new(0,6,0)),zone.color,Enum.Material.Glass,0.22,Enum.PartType.Ball)
        reactor.CanCollide=false
        glow(reactor,zone.color,26,1.6)
        ring(zoneRoot,center+Vector3.new(0,6,0),7,zone.color,22,0,0.42)
        sign(zoneRoot,reactor,zone.name, "DNA RESEARCH FACILITY / "..zone.id,zone.color,300)
        prompt(central,"DNA 추출",zone.name.." 원자로",17).Triggered:Connect(function(player)
            handlers.Harvest(player,zone.id,"REACTOR")
        end)
        for j=1,9 do
            local t = j*2*math.pi/9 + (zoneIndex*0.36)
            local d = j%2==0 and 37 or 46
            local pos = center + Vector3.new(math.cos(t)*d,0,math.sin(t)*d)
            crystal(zoneRoot,pos,zone.color,0.9+(j%3)*0.12,"DNA 결정체",function(player)
                handlers.Harvest(player,zone.id,tostring(j))
            end)
        end
        -- Raised laboratory pods.
        for j=1,4 do
            local t=(j*math.pi/2)+(math.pi/4)
            local p=center+Vector3.new(math.cos(t)*57,0,math.sin(t)*57)
            cylinder(zoneRoot,"Pod",5,3,p+Vector3.new(0,1,0),Color3.fromRGB(32,43,64),Enum.Material.Metal)
            cylinder(zoneRoot,"PodGlass",4,8,p+Vector3.new(0,6,0),zone.color,Enum.Material.Glass).Transparency=0.75
            neon(zoneRoot,"PodStrip",Vector3.new(0.3,8,0.3),CFrame.new(p+Vector3.new(3,5,0)),zone.color)
        end
    end

    local center=Config.Zones[1].position
    local spawn = Instance.new("SpawnLocation")
    spawn.Name="Start_Spawn"
    spawn.Neutral=true
    spawn.Anchored=true
    spawn.Size=Vector3.new(12,1.1,12)
    spawn.CFrame=CFrame.new(center+Vector3.new(0,1,28))
    spawn.Material=Enum.Material.Neon
    spawn.Color=Color3.fromRGB(45,209,197)
    spawn.Parent=root
    sign(root,spawn,"MUTANT LAB","COLLECT  •  HATCH  •  EVOLVE",Color3.fromRGB(102,255,230),390)

    for i, egg in ipairs(Config.Eggs) do
        drawStation(root,center+Vector3.new((i-2.5)*17,0,-28),i,egg,handlers.Hatch)
    end
    for i, zone in ipairs(Config.Zones) do
        portal(root,center+Vector3.new((i-2)*19,0,48),zone,handlers.Travel)
    end
    local fuseBase=cylinder(root,"FusionStation",5.5,1,center+Vector3.new(34,1,26),Color3.fromRGB(48,36,67),Enum.Material.Metal)
    local fuseBall=part(root,"FusionCore",Vector3.new(5,5,5),CFrame.new(center+Vector3.new(34,5,26)),Color3.fromRGB(255,116,198),Enum.Material.Neon,0,Enum.PartType.Ball)
    fuseBall.CanCollide=false
    glow(fuseBall,Color3.fromRGB(255,116,198),25,1.8)
    sign(root,fuseBall,"FUSION 3→1","같은 실험체 3개 → 다음 등급",Color3.fromRGB(255,135,219),290)
    prompt(fuseBase,"융합실 열기","실험체 융합",15).Triggered:Connect(function(player)
        handlers.Open(player,"PETS")
    end)

    local shopBase=cylinder(root,"ShopStation",5,1,center+Vector3.new(-35,1,26),Color3.fromRGB(50,44,65),Enum.Material.Metal)
    local shopOrb=part(root,"StyleShopCore",Vector3.new(4.5,4.5,4.5),CFrame.new(center+Vector3.new(-35,4.8,26)),Color3.fromRGB(255,202,92),Enum.Material.Neon,0,Enum.PartType.Ball)
    shopOrb.CanCollide=false
    glow(shopOrb,Color3.fromRGB(255,192,75),23,1.6)
    sign(root,shopOrb,"STYLE STORE","확정형 꾸미기만 판매",Color3.fromRGB(255,223,132),260)
    prompt(shopBase,"상점 열기","스타일 스토어",15).Triggered:Connect(function(player)
        handlers.Open(player,"SHOP")
    end)
    return root
end
return WorldBuilder
