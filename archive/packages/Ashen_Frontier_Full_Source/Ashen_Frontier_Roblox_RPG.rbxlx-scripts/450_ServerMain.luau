-- ASHEN FRONTIER | 서버 게임 로직 및 월드 생성 | Roblox Luau
-- ServerScriptService에 넣는 Script (RunContext = Legacy)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local RNG = Random.new(20261027)
local COLORS = {
 grass = Color3.fromRGB(42,48,48), darkGrass = Color3.fromRGB(35,40,43),
 stone = Color3.fromRGB(70,73,79), wood = Color3.fromRGB(48,39,38),
 roof = Color3.fromRGB(31,34,43), sand = Color3.fromRGB(69,65,60),
 gold = Color3.fromRGB(207,159,93), fire = Color3.fromRGB(238,112,48),
 water = Color3.fromRGB(32,53,60), pine = Color3.fromRGB(27,37,39),
}

local oldWorld = workspace:FindFirstChild("AshenFrontierWorld")
if oldWorld then oldWorld:Destroy() end
local world = Instance.new("Folder")
world.Name = "AshenFrontierWorld"
world.Parent = workspace

local remotes = ReplicatedStorage:FindFirstChild("AshenFrontierRemotes")
if remotes then remotes:Destroy() end
remotes = Instance.new("Folder")
remotes.Name = "AshenFrontierRemotes"
remotes.Parent = ReplicatedStorage
local combat = Instance.new("RemoteEvent")
combat.Name = "Combat"
combat.Parent = remotes
local notices = Instance.new("RemoteEvent")
notices.Name = "Notice"
notices.Parent = remotes

local function part(parent, name, size, pos, color, material, collide, shape)
 local p = Instance.new("Part")
 p.Name = name
 p.Size = size
 p.Position = pos
 p.Anchored = true
 p.CanCollide = collide ~= false
 p.Material = material or Enum.Material.SmoothPlastic
 p.Color = color
 if shape then p.Shape = shape end
 p.CastShadow = true
 p.TopSurface = Enum.SurfaceType.Smooth
 p.BottomSurface = Enum.SurfaceType.Smooth
 p.Parent = parent
 return p
end
local function v(x,y,z) return Vector3.new(x,y,z) end
local function disk(parent, name, pos, diameter, color)
 local p = part(parent, name, v(0.35, diameter, diameter), pos, color, Enum.Material.Slate, false, Enum.PartType.Cylinder)
 p.CFrame = CFrame.new(pos)*CFrame.Angles(0,0,math.pi/2)
 return p
end
local function badge(parent, line1, line2, color, offset)
 local a = Instance.new("BillboardGui")
 a.Name = "Title"
 a.Size = UDim2.fromOffset(240, 65)
 a.StudsOffsetWorldSpace = v(0, offset or 4.5, 0)
 a.AlwaysOnTop = false
 a.MaxDistance = 42
 a.Parent = parent
 local t = Instance.new("TextLabel")
 t.BackgroundTransparency = 1
 t.Size = UDim2.fromScale(1, 0.6)
 t.Text = line1
 t.TextColor3 = color
 t.Font = Enum.Font.GothamBold
 t.TextScaled = true
 t.TextStrokeTransparency = 0.5
 t.Parent = a
 local s = Instance.new("TextLabel")
 s.BackgroundTransparency = 1
 s.Position = UDim2.fromScale(0, 0.58)
 s.Size = UDim2.fromScale(1, 0.36)
 s.Text = line2
 s.TextColor3 = Color3.fromRGB(240, 231, 211)
 s.Font = Enum.Font.Gotham
 s.TextScaled = true
 s.TextStrokeTransparency = 0.45
 s.Parent = a
 return a
end
local function prompt(parent, title, noun)
 local p = Instance.new("ProximityPrompt")
 p.ActionText = title
 p.ObjectText = noun
 p.HoldDuration = 0.3
 p.MaxActivationDistance = 9
 p.RequiresLineOfSight = false
 p.KeyboardKeyCode = Enum.KeyCode.E
 p.Parent = parent
 return p
end

-- 🌍 주변 환경: 마을, 성채, 숲길, 강, 다리, 망령 야영지
Lighting.ClockTime = 0.7
Lighting.Brightness = 1.6
Lighting.Ambient = Color3.fromRGB(48,53,68)
Lighting.OutdoorAmbient = Color3.fromRGB(67,76,93)
Lighting.FogColor = Color3.fromRGB(58,70,83)
Lighting.FogStart = 90
Lighting.FogEnd = 330
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
atmosphere.Density = 0.36
atmosphere.Color = Color3.fromRGB(130,149,167)
atmosphere.Decay = Color3.fromRGB(52,61,78)
atmosphere.Parent = Lighting
local grade=Lighting:FindFirstChild("AshenGrade") or Instance.new("ColorCorrectionEffect")
grade.Name="AshenGrade" grade.Saturation=-0.32 grade.Contrast=0.12 grade.Brightness=0.02
grade.TintColor=Color3.fromRGB(213,224,244) grade.Parent=Lighting
local bloom=Lighting:FindFirstChild("AshenBloom") or Instance.new("BloomEffect")
bloom.Name="AshenBloom" bloom.Intensity=0.22 bloom.Size=24 bloom.Threshold=1.4 bloom.Parent=Lighting

part(world, "Distant grassland", v(440, 4, 320), v(15,-2,0), COLORS.grass, Enum.Material.Grass)
part(world, "Village square", v(88,0.4,75), v(-30,0.18,0), COLORS.stone, Enum.Material.Cobblestone)
part(world, "Main road", v(265,0.3,13), v(67,0.28,0), COLORS.sand, Enum.Material.Ground)
part(world, "Old eastern road", v(75,0.31,10), v(-74,0.28,0), COLORS.sand, Enum.Material.Ground)
for i=0,27 do
 local x = -85 + i*9
 disk(world,"Cobbled path",v(x,0.49,RNG:NextNumber(-1.8,1.8)),RNG:NextNumber(2,4.5),COLORS.stone)
end
-- river with walkable bridge above
part(world,"River",v(14,0.3,310),v(71,0.2,0),COLORS.water,Enum.Material.Glass,false).Transparency = 0.2
part(world,"Stone bridge",v(19,1.0,14),v(71,0.6,0),COLORS.stone,Enum.Material.Cobblestone)
for z=-1,1,2 do
 local side=z*7
 part(world,"Bridge parapet",v(19,2.5,1),v(71,2.3,side),COLORS.stone,Enum.Material.Slate)
end

local function house(x,z,w,h,d,roofColor)
 local dir = z>0 and -1 or 1
 local base = part(world,"Cottage",v(w,h,d),v(x,h/2,z),Color3.fromRGB(77,75,73),Enum.Material.Brick)
 part(world,"Timber frame",v(w+0.3,0.8,d+0.3),v(x,h-1.3,z),COLORS.wood,Enum.Material.Wood)
 for side=-1,1,2 do
  part(world,"House post",v(0.75,h,0.8),v(x+side*(w/2-0.4),h/2,z+dir*(d/2+0.1)),COLORS.wood,Enum.Material.Wood)
 end
 local door=part(world,"Oak door",v(3.1,5.2,0.25),v(x,2.6,z+dir*(d/2+0.18)),Color3.fromRGB(58,42,33),Enum.Material.Wood,false)
 part(world,"Door handle",v(0.3,0.3,0.35),door.Position+v(1.05,0,dir*0.12),COLORS.gold,Enum.Material.Metal,false,Enum.PartType.Ball)
 local roof = part(world,"Slate roof",v(w+3,1.1,d+3),v(x,h+1.0,z),roofColor,Enum.Material.Slate)
 roof.Transparency=1
 roof.CanCollide=false
 roof.CFrame = CFrame.new(roof.Position) * CFrame.Angles(0,0, math.rad((z>0 and 1 or -1)*9))
 for side=-1,1,2 do
  part(world,"Window",v(1.6,1.7,0.25),v(x+side*w*0.28,5.8,z+dir*(d/2+0.22)),Color3.fromRGB(210,139,69),Enum.Material.Glass,false)
 end
 return base
end
house(-52,35,18,12,15,Color3.fromRGB(71,63,72))
house(-19,34,16,10,13,Color3.fromRGB(80,61,56))
house(12,32,15,11,15,Color3.fromRGB(58,67,76))
house(-55,-35,16,12,16,Color3.fromRGB(91,70,65))
house(-23,-36,18,10,15,Color3.fromRGB(72,70,80))
house(10,-32,15,11,15,Color3.fromRGB(62,61,68))

-- village gate / watch towers
for z=-1,1,2 do
 part(world,"Village tower",v(11,19,11),v(35,9.5,z*22),COLORS.stone,Enum.Material.Cobblestone)
 part(world,"Tower cap",v(14,1.3,14),v(35,19.5,z*22),COLORS.roof,Enum.Material.Slate)
 part(world,"Tower banner",v(0.4,8,3),v(41,14,z*22),Color3.fromRGB(142,43,46),Enum.Material.Fabric,false)
end
part(world,"Gate arch",v(4,7,48),v(36,17,0),COLORS.stone,Enum.Material.Slate,false)
part(world,"Gate left column",v(4,13,4),v(36,6.5,-11),COLORS.stone,Enum.Material.Slate)
part(world,"Gate right column",v(4,13,4),v(36,6.5,11),COLORS.stone,Enum.Material.Slate)

-- keep silhouette to west
part(world,"Citadel",v(35,26,42),v(-105,13,0),Color3.fromRGB(58,61,70),Enum.Material.Cobblestone)
for z=-1,1,2 do
 part(world,"Keep turret",v(13,39,13),v(-109,19.5,z*23),COLORS.stone,Enum.Material.Brick)
 part(world,"Battlement",v(15,2,15),v(-109,40,z*23),Color3.fromRGB(66,65,74),Enum.Material.Slate)
end
part(world,"Keep roof",v(40,3,46),v(-105,27.5,0),COLORS.roof,Enum.Material.Slate)

local function tree(x,z,r)
 local y=RNG:NextNumber(8.5,12.5)
 part(world,"Pine trunk",v(1.9,y,1.9),v(x,y/2,z),COLORS.wood,Enum.Material.Wood)
 for side=-1,1,2 do
  local branch=part(world,"Dead branch",v(0.65,6,0.65),v(x+side*1.7,y-1,z),COLORS.wood,Enum.Material.Wood,false)
  branch.CFrame=CFrame.new(branch.Position)*CFrame.Angles(0,0,side*0.62)
  local twig=part(world,"Dead twig",v(0.35,4,0.35),v(x+side*3,y+1,z+1),COLORS.wood,Enum.Material.Wood,false)
  twig.CFrame=CFrame.new(twig.Position)*CFrame.Angles(0.4,0,side*0.35)
 end
end
for i=1,98 do
 local x,z = RNG:NextNumber(-190,206), RNG:NextNumber(-145,145)
 local inVillage = (x>-85 and x<46 and math.abs(z)<64)
 local inRoad = (x>-90 and x<183 and math.abs(z)<17)
 local inCamp = (x>92 and x<159 and math.abs(z)<51)
 local inRiver = math.abs(x-71)<13
 if not inVillage and not inRoad and not inCamp and not inRiver then tree(x,z,RNG:NextNumber(6,11)) end
end
for i=1,52 do
 local x,z=RNG:NextNumber(-170,190),RNG:NextNumber(-140,140)
 if math.abs(z)>24 or x>175 or x<-130 then
  local rock=part(world,"Fieldstone",v(RNG:NextNumber(2,5),RNG:NextNumber(1,3),RNG:NextNumber(2,5)),v(x,0.7,z),Color3.fromRGB(105,105,99),Enum.Material.Rock)
  rock.CFrame = CFrame.new(rock.Position) * CFrame.Angles(0,math.rad(RNG:NextInteger(0,179)),0)
 end
end
-- village decoration
for i=-4,3 do
 for z=-1,1,2 do
  part(world,"Fence post",v(0.8,3,0.8),v(-67+i*11,1.5,z*57),COLORS.wood,Enum.Material.Wood)
 end
end
for x=-65,10,11 do
 for sign=-1,1,2 do
  part(world,"Fence rail",v(11,0.55,0.55),v(x+5.5,2.3,sign*57),COLORS.wood,Enum.Material.Wood)
 end
end
local lantern=part(world,"Lantern",v(1.7,2,1.7),v(-11,7,3),COLORS.gold,Enum.Material.Neon,false)
part(world,"Lantern pole",v(0.5,7,0.5),v(-11,3.5,3),COLORS.wood,Enum.Material.Wood)
local pt=Instance.new("PointLight") pt.Range=20 pt.Brightness=1.9 pt.Color=COLORS.gold pt.Parent=lantern

-- bandit camp east of bridge
for z=-1,1,2 do
 local tent=part(world,"Bandit tent",v(16,7,15),v(126,3.6,z*25),Color3.fromRGB(52,36,41),Enum.Material.Fabric)
 tent.CFrame = CFrame.new(tent.Position)*CFrame.Angles(0,0,math.rad(z*5))
 part(world,"Tent front",v(2.5,4,0.3),v(126,2,z*25-7.7),Color3.fromRGB(47,33,29),Enum.Material.Fabric,false)
end
part(world,"Bandit camp central ground",v(52,0.45,70),v(126,0.24,0),Color3.fromRGB(48,44,47),Enum.Material.Ground)
local fire=part(world,"Campfire",v(3,1,3),v(124,1.0,0),COLORS.fire,Enum.Material.Neon,false,Enum.PartType.Ball)
local fl=Instance.new("PointLight") fl.Range=17 fl.Brightness=2.6 fl.Color=COLORS.fire fl.Parent=fire
for i=1,7 do
 local ang = i*math.pi/3.5
 local log = part(world,"Log",v(5,1.1,1.2),v(124+math.cos(ang)*5,0.6,math.sin(ang)*5),COLORS.wood,Enum.Material.Wood)
 log.CFrame=CFrame.new(log.Position)*CFrame.Angles(0,-ang,0)
end
for i=1,8 do
 local x = 100+(i%4)*17
 local z = -43+math.floor((i-1)/4)*86
 part(world,"Camp spike",v(1.2,5,1.2),v(x,2.5,z),COLORS.wood,Enum.Material.Wood)
end
part(world,"Ancient ruin",v(26,5,2),v(174,2.5,36),COLORS.stone,Enum.Material.Slate)
part(world,"Broken ancient pillar",v(4,15,4),v(174,7.5,28),COLORS.stone,Enum.Material.Slate)
part(world,"Broken ancient pillar",v(4,9,4),v(192,4.5,28),COLORS.stone,Enum.Material.Slate)


-- Gothic architecture / authored scene additions
do local p=part(world,"Gothic pier",v(2.0000,15.0000,2.0000),v(-75.0000,7.5000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-75.0000,0.5000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,7.2000,2.1000),v(-72.5000,17.3000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,15.0000,2.0000),v(-65.0000,7.5000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-65.0000,0.5000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,7.2000,2.1000),v(-67.5000,17.3000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,15.0000,2.0000),v(-75.0000,7.5000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-75.0000,0.5000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,7.2000,2.1000),v(-72.5000,17.3000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,15.0000,2.0000),v(-65.0000,7.5000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-65.0000,0.5000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,7.2000,2.1000),v(-67.5000,17.3000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,15.0000,2.0000),v(-52.0000,7.5000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-52.0000,0.5000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,7.2000,2.1000),v(-49.5000,17.3000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,15.0000,2.0000),v(-42.0000,7.5000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-42.0000,0.5000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,7.2000,2.1000),v(-44.5000,17.3000,-18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,15.0000,2.0000),v(-52.0000,7.5000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-52.0000,0.5000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,7.2000,2.1000),v(-49.5000,17.3000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,15.0000,2.0000),v(-42.0000,7.5000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-42.0000,0.5000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,7.2000,2.1000),v(-44.5000,17.3000,18.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,23.0000,2.0000),v(-44.0000,11.5000,-72.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-44.0000,0.5000,-72.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,15.8400,2.1000),v(-38.5000,28.0600,-72.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,23.0000,2.0000),v(-22.0000,11.5000,-72.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-22.0000,0.5000,-72.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,15.8400,2.1000),v(-27.5000,28.0600,-72.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,23.0000,2.0000),v(-44.0000,11.5000,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-44.0000,0.5000,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,15.8400,2.1000),v(-38.5000,28.0600,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.79000)
end
do local p=part(world,"Gothic pier",v(2.0000,23.0000,2.0000),v(-22.0000,11.5000,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pier footing",v(3.3000,1.0000,3.3000),v(-22.0000,0.5000,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Pointed arch",v(1.4000,15.8400,2.1000),v(-27.5000,28.0600,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.79000)
end
do local p=part(world,"Cathedral buttress",v(3.0000,18.0000,4.0000),v(-45.0000,9.0000,-80.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Cathedral plinth",v(5.0000,1.4000,6.0000),v(-45.0000,0.7000,-80.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Buttress crown",v(1.5000,7.0000,1.5000),v(-45.0000,21.0000,-80.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.14000)
end
do local p=part(world,"Cathedral buttress",v(3.0000,18.0000,4.0000),v(-45.0000,9.0000,-90.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Cathedral plinth",v(5.0000,1.4000,6.0000),v(-45.0000,0.7000,-90.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Buttress crown",v(1.5000,7.0000,1.5000),v(-45.0000,21.0000,-90.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.14000)
end
do local p=part(world,"Cathedral buttress",v(3.0000,18.0000,4.0000),v(-45.0000,9.0000,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Cathedral plinth",v(5.0000,1.4000,6.0000),v(-45.0000,0.7000,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Buttress crown",v(1.5000,7.0000,1.5000),v(-45.0000,21.0000,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.14000)
end
do local p=part(world,"Cathedral buttress",v(3.0000,18.0000,4.0000),v(-21.0000,9.0000,-80.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Cathedral plinth",v(5.0000,1.4000,6.0000),v(-21.0000,0.7000,-80.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Buttress crown",v(1.5000,7.0000,1.5000),v(-21.0000,21.0000,-80.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.14000)
end
do local p=part(world,"Cathedral buttress",v(3.0000,18.0000,4.0000),v(-21.0000,9.0000,-90.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Cathedral plinth",v(5.0000,1.4000,6.0000),v(-21.0000,0.7000,-90.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Buttress crown",v(1.5000,7.0000,1.5000),v(-21.0000,21.0000,-90.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.14000)
end
do local p=part(world,"Cathedral buttress",v(3.0000,18.0000,4.0000),v(-21.0000,9.0000,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Cathedral plinth",v(5.0000,1.4000,6.0000),v(-21.0000,0.7000,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Buttress crown",v(1.5000,7.0000,1.5000),v(-21.0000,21.0000,-100.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.14000)
end
do local p=part(world,"Sanctuary floor",v(32.0000,0.5000,42.0000),v(-33.0000,0.3000,-88.0000),Color3.fromRGB(52,54,60),Enum.Material.Cobblestone,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Altar",v(9.0000,3.0000,4.0000),v(-33.0000,1.8000,-100.0000),Color3.fromRGB(43,45,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Altar ember",v(1.0000,2.0000,1.0000),v(-33.0000,4.0000,-100.0000),Color3.fromRGB(227,128,62),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Gravestone",v(2.3000,3.0406,0.9000),v(92.0000,1.5203,61.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.13007,0.00819)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(92.0000,0.2000,58.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(92.0000,2.2406,61.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,4.7965,0.9000),v(92.0000,2.3983,73.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.10498,-0.00170)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(92.0000,0.2000,70.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(92.0000,3.9965,73.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,3.0056,0.9000),v(92.0000,1.5028,85.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.03116,0.03983)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(92.0000,0.2000,82.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(92.0000,2.2056,85.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,4.7464,0.9000),v(102.0000,2.3732,61.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00894,-0.09228)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(102.0000,0.2000,58.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(102.0000,3.9464,61.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,4.6824,0.9000),v(102.0000,2.3412,73.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.14368,0.01389)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(102.0000,0.2000,70.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(102.0000,3.8824,73.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,4.1563,0.9000),v(102.0000,2.0781,85.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.09368,0.03208)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(102.0000,0.2000,82.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(102.0000,3.3563,85.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,3.7262,0.9000),v(112.0000,1.8631,61.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.07209,-0.00385)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(112.0000,0.2000,58.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(112.0000,2.9262,61.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,3.1199,0.9000),v(112.0000,1.5600,73.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.12896,-0.08258)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(112.0000,0.2000,70.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(112.0000,2.3199,73.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,4.1904,0.9000),v(112.0000,2.0952,85.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.09961,-0.08444)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(112.0000,0.2000,82.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(112.0000,3.3904,85.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,4.0512,0.9000),v(132.0000,2.0256,61.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.02818,-0.03893)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(132.0000,0.2000,58.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(132.0000,3.2512,61.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,3.8848,0.9000),v(132.0000,1.9424,73.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.04071,-0.00308)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(132.0000,0.2000,70.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(132.0000,3.0848,73.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,3.8133,0.9000),v(132.0000,1.9067,85.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.02333,-0.09110)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(132.0000,0.2000,82.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(132.0000,3.0133,85.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,4.4756,0.9000),v(142.0000,2.2378,61.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00670,0.07024)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(142.0000,0.2000,58.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(142.0000,3.6756,61.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,3.3124,0.9000),v(142.0000,1.6562,73.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.14944,0.09390)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(142.0000,0.2000,70.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(142.0000,2.5124,73.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,4.0832,0.9000),v(142.0000,2.0416,85.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.11058,-0.00834)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(142.0000,0.2000,82.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(142.0000,3.2832,85.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,3.8959,0.9000),v(152.0000,1.9479,61.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.15536,0.05849)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(152.0000,0.2000,58.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(152.0000,3.0959,61.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,3.7525,0.9000),v(152.0000,1.8762,73.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.12092,0.02559)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(152.0000,0.2000,70.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(152.0000,2.9525,73.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Gravestone",v(2.3000,3.3267,0.9000),v(152.0000,1.6633,85.0000),Color3.fromRGB(74,77,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.12192,0.04844)
end
do local p=part(world,"Grave slab",v(3.2000,0.3000,5.0000),v(152.0000,0.2000,82.4000),Color3.fromRGB(46,49,53),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Grave cross",v(3.0000,0.5000,0.9500),v(152.0000,2.5267,85.0000),Color3.fromRGB(89,89,88),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(-114.0000,42.0000,-23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(-109.0000,42.0000,-23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(-104.0000,42.0000,-23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Iron spire",v(2.0000,14.0000,2.0000),v(-109.0000,48.0000,-23.0000),Color3.fromRGB(34,36,43),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(30.0000,22.0000,-23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(35.0000,22.0000,-23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(40.0000,22.0000,-23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Iron spire",v(2.0000,14.0000,2.0000),v(35.0000,29.0000,-23.0000),Color3.fromRGB(34,36,43),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(-114.0000,42.0000,23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(-109.0000,42.0000,23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(-104.0000,42.0000,23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Iron spire",v(2.0000,14.0000,2.0000),v(-109.0000,48.0000,23.0000),Color3.fromRGB(34,36,43),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(30.0000,22.0000,23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(35.0000,22.0000,23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Tower merlon",v(2.4000,3.0000,2.4000),v(40.0000,22.0000,23.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Iron spire",v(2.0000,14.0000,2.0000),v(35.0000,29.0000,23.0000),Color3.fromRGB(34,36,43),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Oathbreaker arena",v(44.0000,0.6500,46.0000),v(181.0000,0.4000,0.0000),Color3.fromRGB(45,45,53),Enum.Material.Cobblestone,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ruined colonnade",v(3.0000,7.4571,3.0000),v(199.1865,3.7286,11.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Broken capital",v(4.0000,1.0000,4.0000),v(199.1865,7.4571,11.0000),Color3.fromRGB(85,82,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ruined colonnade",v(3.0000,15.9745,3.0000),v(191.5000,7.9872,19.0526),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Broken capital",v(4.0000,1.0000,4.0000),v(191.5000,15.9745,19.0526),Color3.fromRGB(85,82,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ruined colonnade",v(3.0000,15.5495,3.0000),v(181.0000,7.7747,22.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Broken capital",v(4.0000,1.0000,4.0000),v(181.0000,15.5495,22.0000),Color3.fromRGB(85,82,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ruined colonnade",v(3.0000,16.4487,3.0000),v(170.5000,8.2243,19.0526),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Broken capital",v(4.0000,1.0000,4.0000),v(170.5000,16.4487,19.0526),Color3.fromRGB(85,82,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ruined colonnade",v(3.0000,14.0256,3.0000),v(162.8135,7.0128,11.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Broken capital",v(4.0000,1.0000,4.0000),v(162.8135,14.0256,11.0000),Color3.fromRGB(85,82,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ruined colonnade",v(3.0000,7.9378,3.0000),v(162.8135,3.9689,-11.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Broken capital",v(4.0000,1.0000,4.0000),v(162.8135,7.9378,-11.0000),Color3.fromRGB(85,82,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ruined colonnade",v(3.0000,11.7503,3.0000),v(170.5000,5.8752,-19.0526),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Broken capital",v(4.0000,1.0000,4.0000),v(170.5000,11.7503,-19.0526),Color3.fromRGB(85,82,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ruined colonnade",v(3.0000,12.4562,3.0000),v(181.0000,6.2281,-22.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Broken capital",v(4.0000,1.0000,4.0000),v(181.0000,12.4562,-22.0000),Color3.fromRGB(85,82,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ruined colonnade",v(3.0000,11.7572,3.0000),v(191.5000,5.8786,-19.0526),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Broken capital",v(4.0000,1.0000,4.0000),v(191.5000,11.7572,-19.0526),Color3.fromRGB(85,82,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ruined colonnade",v(3.0000,13.5946,3.0000),v(199.1865,6.7973,-11.0000),Color3.fromRGB(65,68,76),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Broken capital",v(4.0000,1.0000,4.0000),v(199.1865,13.5946,-11.0000),Color3.fromRGB(85,82,80),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(-67.0000,2.0000,-10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(-67.0000,4.0000,-10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(-67.0000,4.8000,-10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(-67.0000,2.0000,10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(-67.0000,4.0000,10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(-67.0000,4.8000,10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(-34.0000,2.0000,-10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(-34.0000,4.0000,-10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(-34.0000,4.8000,-10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(-34.0000,2.0000,10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(-34.0000,4.0000,10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(-34.0000,4.8000,10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(0.0000,2.0000,-10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(0.0000,4.0000,-10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(0.0000,4.8000,-10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(0.0000,2.0000,10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(0.0000,4.0000,10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(0.0000,4.8000,10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(37.0000,2.0000,-10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(37.0000,4.0000,-10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(37.0000,4.8000,-10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(37.0000,2.0000,10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(37.0000,4.0000,10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(37.0000,4.8000,10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(63.0000,2.0000,-10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(63.0000,4.0000,-10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(63.0000,4.8000,-10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(63.0000,2.0000,10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(63.0000,4.0000,10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(63.0000,4.8000,10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(81.0000,2.0000,-10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(81.0000,4.0000,-10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(81.0000,4.8000,-10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(81.0000,2.0000,10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(81.0000,4.0000,10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(81.0000,4.8000,10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(101.0000,2.0000,-10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(101.0000,4.0000,-10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(101.0000,4.8000,-10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(101.0000,2.0000,10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(101.0000,4.0000,10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(101.0000,4.8000,10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(151.0000,2.0000,-10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(151.0000,4.0000,-10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(151.0000,4.8000,-10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(151.0000,2.0000,10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(151.0000,4.0000,10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(151.0000,4.8000,10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(169.0000,2.0000,-10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(169.0000,4.0000,-10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(169.0000,4.8000,-10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(169.0000,2.0000,10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(169.0000,4.0000,10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(169.0000,4.8000,10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(199.0000,2.0000,-10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(199.0000,4.0000,-10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(199.0000,4.8000,-10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Brazier pedestal",v(1.2000,4.0000,1.2000),v(199.0000,2.0000,10.0000),Color3.fromRGB(33,34,40),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Brazier bowl",v(2.2000,0.6000,2.2000),v(199.0000,4.0000,10.0000),Color3.fromRGB(64,54,44),Enum.Material.Metal,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Living ember",v(0.8000,1.3000,0.8000),v(199.0000,4.8000,10.0000),Color3.fromRGB(240,134,66),Enum.Material.Neon,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
local l=Instance.new("PointLight") l.Color=p.Color l.Range=16 l.Brightness=1.5 l.Shadows=false l.Parent=p
end
do local p=part(world,"Basalt escarpment",v(23.4717,23.0649,15.3734),v(-205.0000,9.5324,-148.4323),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.01916,-0.13253)
end
do local p=part(world,"Basalt escarpment",v(19.3544,43.6067,19.0482),v(-205.0000,19.8033,149.1198),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.07129,0.03659)
end
do local p=part(world,"Basalt escarpment",v(25.2494,22.4644,22.8037),v(-187.0000,9.2322,-143.5771),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00888,0.01813)
end
do local p=part(world,"Basalt escarpment",v(24.1747,28.0250,19.9112),v(-187.0000,12.0125,144.9136),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.27617,0.08393)
end
do local p=part(world,"Basalt escarpment",v(25.2100,27.9150,19.3231),v(-169.0000,11.9575,-145.6902),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.48494,0.05374)
end
do local p=part(world,"Basalt escarpment",v(22.4438,47.6487,21.1654),v(-169.0000,21.8243,151.0682),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.33349,-0.01748)
end
do local p=part(world,"Basalt escarpment",v(24.5321,37.9627,17.7303),v(-151.0000,16.9814,-148.6411),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.31463,0.01989)
end
do local p=part(world,"Basalt escarpment",v(21.6760,22.6524,26.1482),v(-151.0000,9.3262,149.4651),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.39335,0.16937)
end
do local p=part(world,"Basalt escarpment",v(24.7701,31.8854,19.9807),v(-133.0000,13.9427,-147.8047),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.14192,-0.16984)
end
do local p=part(world,"Basalt escarpment",v(18.3956,39.4523,22.8127),v(-133.0000,17.7262,146.2316),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.29329,-0.03147)
end
do local p=part(world,"Basalt escarpment",v(22.6049,46.6352,21.7328),v(-115.0000,21.3176,-148.0032),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.40693,0.16003)
end
do local p=part(world,"Basalt escarpment",v(25.0787,23.2618,18.0579),v(-115.0000,9.6309,155.8211),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.28369,-0.04727)
end
do local p=part(world,"Basalt escarpment",v(19.4483,27.1578,18.1358),v(-97.0000,11.5789,-143.6303),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.17591,-0.15424)
end
do local p=part(world,"Basalt escarpment",v(24.0416,39.4936,21.0998),v(-97.0000,17.7468,143.0137),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.29296,-0.01713)
end
do local p=part(world,"Basalt escarpment",v(24.6498,26.0602,21.3077),v(-79.0000,11.0301,-152.7709),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.48496,-0.13766)
end
do local p=part(world,"Basalt escarpment",v(19.7256,23.3778,16.1747),v(-79.0000,9.6889,149.9654),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.38862,-0.17096)
end
do local p=part(world,"Basalt escarpment",v(22.3336,36.0860,18.4385),v(-61.0000,16.0430,-153.1422),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.20236,0.16159)
end
do local p=part(world,"Basalt escarpment",v(19.0330,54.4578,21.0087),v(-61.0000,25.2289,151.9854),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.23852,0.00256)
end
do local p=part(world,"Basalt escarpment",v(18.2409,54.1988,17.4137),v(-43.0000,25.0994,-146.6100),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.42023,-0.03710)
end
do local p=part(world,"Basalt escarpment",v(22.4305,39.4575,15.2144),v(-43.0000,17.7287,149.3649),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.11440,0.09737)
end
do local p=part(world,"Basalt escarpment",v(17.0517,44.4281,19.4636),v(-25.0000,20.2141,-154.2893),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.36189,0.06258)
end
do local p=part(world,"Basalt escarpment",v(21.7229,54.2337,20.4709),v(-25.0000,25.1169,152.6796),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.08092,0.09387)
end
do local p=part(world,"Basalt escarpment",v(18.1240,48.3559,20.0804),v(-7.0000,22.1779,-144.2085),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.47999,-0.09086)
end
do local p=part(world,"Basalt escarpment",v(17.9258,48.7024,15.9051),v(-7.0000,22.3512,153.9189),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.18030,0.08926)
end
do local p=part(world,"Basalt escarpment",v(21.9758,26.1603,20.9793),v(11.0000,11.0801,-144.7376),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.30869,-0.10774)
end
do local p=part(world,"Basalt escarpment",v(24.9134,24.7673,18.4452),v(11.0000,10.3836,145.8240),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.20588,-0.13353)
end
do local p=part(world,"Basalt escarpment",v(22.3021,24.8889,17.0724),v(29.0000,10.4445,-149.1059),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.10087,0.08279)
end
do local p=part(world,"Basalt escarpment",v(17.4337,28.6016,23.8504),v(29.0000,12.3008,152.6450),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.40488,0.17232)
end
do local p=part(world,"Basalt escarpment",v(19.1503,24.1441,25.7072),v(47.0000,10.0721,-145.4525),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.26116,-0.11242)
end
do local p=part(world,"Basalt escarpment",v(21.8223,53.3313,25.5510),v(47.0000,24.6656,153.0543),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.15884,0.13020)
end
do local p=part(world,"Basalt escarpment",v(18.9644,37.5382,21.5494),v(65.0000,16.7691,-152.9070),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.34387,0.06523)
end
do local p=part(world,"Basalt escarpment",v(23.3116,22.8508,18.2372),v(65.0000,9.4254,143.6198),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.40124,-0.11536)
end
do local p=part(world,"Basalt escarpment",v(20.7487,36.9678,24.9471),v(83.0000,16.4839,-154.2888),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.21913,-0.10890)
end
do local p=part(world,"Basalt escarpment",v(18.9483,25.6353,21.1699),v(83.0000,10.8176,143.5723),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.19418,0.04127)
end
do local p=part(world,"Basalt escarpment",v(23.1158,32.0566,22.0752),v(101.0000,14.0283,-145.1514),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.36913,-0.08364)
end
do local p=part(world,"Basalt escarpment",v(19.9147,35.4404,26.8090),v(101.0000,15.7202,147.6657),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.31018,-0.07425)
end
do local p=part(world,"Basalt escarpment",v(19.1471,51.2106,17.9956),v(119.0000,23.6053,-148.9513),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.10467,-0.16022)
end
do local p=part(world,"Basalt escarpment",v(23.2016,27.2877,24.2289),v(119.0000,11.6439,145.0954),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.29839,-0.03058)
end
do local p=part(world,"Basalt escarpment",v(19.0026,31.5371,15.1602),v(137.0000,13.7686,-154.4141),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.43972,-0.14135)
end
do local p=part(world,"Basalt escarpment",v(25.5500,50.5382,19.8365),v(137.0000,23.2691,149.3429),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.14715,-0.10520)
end
do local p=part(world,"Basalt escarpment",v(22.4383,27.1712,23.1158),v(155.0000,11.5856,-150.2353),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.45913,0.13620)
end
do local p=part(world,"Basalt escarpment",v(24.0292,37.7666,18.6406),v(155.0000,16.8833,149.9564),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.40158,0.17349)
end
do local p=part(world,"Basalt escarpment",v(21.0743,35.1698,25.6507),v(173.0000,15.5849,-151.5753),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.38652,0.16597)
end
do local p=part(world,"Basalt escarpment",v(24.3321,31.9496,23.7963),v(173.0000,13.9748,148.7598),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.08903,0.02450)
end
do local p=part(world,"Basalt escarpment",v(24.4551,40.2648,20.4882),v(191.0000,18.1324,-154.0768),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.47313,0.10725)
end
do local p=part(world,"Basalt escarpment",v(18.7228,33.8815,24.4255),v(191.0000,14.9408,155.2346),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.24897,-0.09503)
end
do local p=part(world,"Basalt escarpment",v(21.9100,45.2932,17.0343),v(209.0000,20.6466,-151.8008),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,-0.41795,-0.14797)
end
do local p=part(world,"Basalt escarpment",v(20.6065,44.5123,17.6875),v(209.0000,20.2562,150.0319),Color3.fromRGB(40,45,54),Enum.Material.Rock,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.43766,-0.13053)
end
do local p=part(world,"Steep slate roof",v(11.5200,1.0000,18.0000),v(-56.3200,14.0000,35.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.55000)
end
do local p=part(world,"Steep slate roof",v(11.5200,1.0000,18.0000),v(-47.6800,14.0000,35.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.55000)
end
do local p=part(world,"Chimney",v(2.0000,7.0000,2.0000),v(-46.6000,15.0000,37.0000),Color3.fromRGB(61,61,65),Enum.Material.Brick,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ridge beam",v(1.0000,0.8000,18.0000),v(-52.0000,16.6000,35.0000),Color3.fromRGB(47,42,44),Enum.Material.Wood,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Steep slate roof",v(10.2400,1.0000,16.0000),v(-22.8400,12.0000,34.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.55000)
end
do local p=part(world,"Steep slate roof",v(10.2400,1.0000,16.0000),v(-15.1600,12.0000,34.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.55000)
end
do local p=part(world,"Chimney",v(2.0000,7.0000,2.0000),v(-14.2000,13.0000,36.0000),Color3.fromRGB(61,61,65),Enum.Material.Brick,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ridge beam",v(1.0000,0.8000,16.0000),v(-19.0000,14.6000,34.0000),Color3.fromRGB(47,42,44),Enum.Material.Wood,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Steep slate roof",v(9.6000,1.0000,18.0000),v(8.4000,13.0000,32.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.55000)
end
do local p=part(world,"Steep slate roof",v(9.6000,1.0000,18.0000),v(15.6000,13.0000,32.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.55000)
end
do local p=part(world,"Chimney",v(2.0000,7.0000,2.0000),v(16.5000,14.0000,34.0000),Color3.fromRGB(61,61,65),Enum.Material.Brick,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ridge beam",v(1.0000,0.8000,18.0000),v(12.0000,15.6000,32.0000),Color3.fromRGB(47,42,44),Enum.Material.Wood,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Steep slate roof",v(10.2400,1.0000,19.0000),v(-58.8400,14.0000,-35.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.55000)
end
do local p=part(world,"Steep slate roof",v(10.2400,1.0000,19.0000),v(-51.1600,14.0000,-35.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.55000)
end
do local p=part(world,"Chimney",v(2.0000,7.0000,2.0000),v(-50.2000,15.0000,-33.0000),Color3.fromRGB(61,61,65),Enum.Material.Brick,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ridge beam",v(1.0000,0.8000,19.0000),v(-55.0000,16.6000,-35.0000),Color3.fromRGB(47,42,44),Enum.Material.Wood,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Steep slate roof",v(11.5200,1.0000,18.0000),v(-27.3200,12.0000,-36.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.55000)
end
do local p=part(world,"Steep slate roof",v(11.5200,1.0000,18.0000),v(-18.6800,12.0000,-36.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.55000)
end
do local p=part(world,"Chimney",v(2.0000,7.0000,2.0000),v(-17.6000,13.0000,-34.0000),Color3.fromRGB(61,61,65),Enum.Material.Brick,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ridge beam",v(1.0000,0.8000,18.0000),v(-23.0000,14.6000,-36.0000),Color3.fromRGB(47,42,44),Enum.Material.Wood,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Steep slate roof",v(9.6000,1.0000,18.0000),v(6.4000,13.0000,-32.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.55000)
end
do local p=part(world,"Steep slate roof",v(9.6000,1.0000,18.0000),v(13.6000,13.0000,-32.0000),Color3.fromRGB(34,36,45),Enum.Material.Slate,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,-0.55000)
end
do local p=part(world,"Chimney",v(2.0000,7.0000,2.0000),v(14.5000,14.0000,-30.0000),Color3.fromRGB(61,61,65),Enum.Material.Brick,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end
do local p=part(world,"Ridge beam",v(1.0000,0.8000,18.0000),v(10.0000,15.6000,-32.0000),Color3.fromRGB(47,42,44),Enum.Material.Wood,true)
p.CFrame=CFrame.new(p.Position)*CFrame.Angles(0,0.00000,0.00000)
end

-- spawn and interactive NPCs
local spawn=Instance.new("SpawnLocation")
spawn.Name="Dawnwatch Spawn"
spawn.Size=v(8,1,8)
spawn.Position=v(-32,0.7,0)
spawn.Anchored=true
spawn.Neutral=true
spawn.Duration=0
spawn.CanCollide=true
spawn.Material=Enum.Material.Slate
spawn.Color=Color3.fromRGB(122,104,79)
spawn.Transparency=0.1
spawn.Parent=world

local function humanoidStatue(name, x,z,bodyColor, headColor, role, subtitle)
 local m=Instance.new("Model") m.Name=name m.Parent=world
 part(m,"Body",v(3.1,3.3,1.7),v(x,3.25,z),bodyColor,Enum.Material.Fabric,false)
 part(m,"Head",v(2,2,2),v(x,6.0,z),headColor,Enum.Material.SmoothPlastic,false,Enum.PartType.Ball)
 part(m,"LeftArm",v(0.8,3,0.9),v(x-2,3.1,z),bodyColor,Enum.Material.Fabric,false)
 part(m,"RightArm",v(0.8,3,0.9),v(x+2,3.1,z),bodyColor,Enum.Material.Fabric,false)
 for side=-1,1,2 do part(m,"Boot",v(0.9,1.65,0.9),v(x+side*0.8,0.83,z),Color3.fromRGB(45,39,39),Enum.Material.Fabric,false) end
 local head=m.Head
 badge(head,role,subtitle,COLORS.gold,2.5)
 return head
end
local captain = humanoidStatue("Captain Erwen",-14,-13,Color3.fromRGB(55,67,82),Color3.fromRGB(208,175,143),"잔불의 기사 에르웬","E · 퀘스트")
local merchant = humanoidStatue("Blacksmith Mara",-14,13,Color3.fromRGB(101,63,42),Color3.fromRGB(208,169,133),"대장장이 마라","E · 검 업그레이드")
local healer=humanoidStatue("Shrine Keeper",14,13,Color3.fromRGB(111,101,140),Color3.fromRGB(219,198,159),"잔불 성소","E · 체력 회복")
local questPrompt=prompt(captain,"대화하기","잔불의 기사 에르웬")
local shopPrompt=prompt(merchant,"검 구입 (100 G)","대장장이 마라")
local healPrompt=prompt(healer,"회복하기","잔불 성소")

local function message(p,txt,kind)
 if p and p.Parent==Players then notices:FireClient(p,txt,kind or "info") end
end
local function livingPlayerNear(p,position,maxDistance)
 local c=p.Character
 local root=c and c:FindFirstChild("HumanoidRootPart")
 local h=c and c:FindFirstChildOfClass("Humanoid")
 return root and h and h.Health>0 and (root.Position-position).Magnitude<=maxDistance
end
local function stats(p)
 local s=p:FindFirstChild("leaderstats")
 if not s then return nil end
 return s:FindFirstChild("Gold"),s:FindFirstChild("Level"),s:FindFirstChild("XP")
end
local function addXP(p,amount)
 local _,lvl,xp=stats(p)
 if not lvl or not xp then return end
 xp.Value+=amount
 while xp.Value>=lvl.Value*50 do
  xp.Value-=lvl.Value*50
  lvl.Value+=1
  local h=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
  if h then h.MaxHealth=100+(lvl.Value-1)*12;h.Health=h.MaxHealth end
  message(p,"레벨 업! LV."..lvl.Value.." · 공격력과 최대 체력 상승","good")
 end
end
local function sword(p)
 local tool=Instance.new("Tool")
 tool.Name = (p:GetAttribute("IronSword") and "철제 장검" or "낡은 장검")
 tool.ToolTip="클릭 / 터치: 망령 공격"
 tool.CanBeDropped=false
 tool.RequiresHandle=true
 local handle=Instance.new("Part")
 handle.Name="Handle"
 handle.Size=v(0.46,3.4,0.52)
 handle.Material=Enum.Material.Metal
 handle.Color=(p:GetAttribute("IronSword") and Color3.fromRGB(203,215,224) or Color3.fromRGB(132,136,141))
 handle.CanCollide=false
 handle.Massless=true
 handle.Parent=tool
 local a0=Instance.new("Attachment") a0.Position=v(0,1.6,0) a0.Parent=handle
 local a1=Instance.new("Attachment") a1.Position=v(0,-.8,0) a1.Parent=handle
 local trail=Instance.new("Trail") trail.Name="BladeTrail" trail.Attachment0=a0 trail.Attachment1=a1
 trail.Color=ColorSequence.new(COLORS.gold) trail.Lifetime=.12 trail.MinLength=.1
 trail.Transparency=NumberSequence.new(.35,1) trail.Enabled=false trail.Parent=handle
 local grip=Instance.new("Part")
 grip.Name="Hilt"
 grip.Size=v(0.58,1.3,0.61)
 grip.Position=handle.Position-v(0,1.65,0)
 grip.Color=Color3.fromRGB(60,44,37)
 grip.Material=Enum.Material.Wood
 grip.CanCollide=false
 grip.Massless=true
 grip.Parent=tool
 local weld=Instance.new("WeldConstraint") weld.Part0=handle weld.Part1=grip weld.Parent=grip
 local guard=Instance.new("Part")
 guard.Name="Crossguard"
 guard.Size=v(2.25,0.32,0.63)
 guard.Position=handle.Position-v(0,1.08,0)
 guard.Color=COLORS.gold
 guard.Material=Enum.Material.Metal
 guard.CanCollide=false
 guard.Massless=true
 guard.Parent=tool
 local gWeld=Instance.new("WeldConstraint") gWeld.Part0=handle gWeld.Part1=guard gWeld.Parent=guard
 tool.Grip=CFrame.new(0,-1,0)*CFrame.Angles(math.rad(-90),0,0)
 return tool
end
local function giveSword(p)
 local backpack=p:FindFirstChildOfClass("Backpack") or p:WaitForChild("Backpack",5)
 if not backpack then return end
 for _,obj in ipairs(backpack:GetChildren()) do if obj:IsA("Tool") and (obj.Name=="낡은 장검" or obj.Name=="철제 장검") then obj:Destroy() end end
 if p.Character then
  for _,obj in ipairs(p.Character:GetChildren()) do if obj:IsA("Tool") and (obj.Name=="낡은 장검" or obj.Name=="철제 장검") then obj:Destroy() end end
 end
 sword(p).Parent=backpack
end

questPrompt.Triggered:Connect(function(p)
 if not livingPlayerNear(p,captain.Position,13) then return end
 local state=p:GetAttribute("QuestState") or 0
 if state==0 then
  p:SetAttribute("QuestState",1)
  p:SetAttribute("QuestKills",0)
  message(p,"퀘스트 수락: 동쪽 망령 야영지에서 망령 5명 처치!","quest")
 elseif state==1 then
  local count=p:GetAttribute("QuestKills") or 0
  if count>=5 then
   local gold=stats(p)
   if gold then gold.Value+=150 end
   addXP(p,60)
   p:SetAttribute("QuestState",2)
   message(p,"퀘스트 완료! 보상 +150G / +60XP","good")
  else
   message(p,"동쪽 다리를 건너 망령을 처치하라. ("..count.."/5)","quest")
  end
 else
  message(p,"마라에게 검을 강화하고 동쪽 끝의 서약을 잃은 기사를 쓰러뜨려라.","info")
 end
end)
shopPrompt.Triggered:Connect(function(p)
 if not livingPlayerNear(p,merchant.Position,13) then return end
 if p:GetAttribute("IronSword") then message(p,"이미 철제 장검을 소지하고 있다.","info") return end
 local gold=stats(p)
 if not gold then return end
 if gold.Value<100 then message(p,"골드가 부족하다. 철제 장검은 100G이다.","bad") return end
 gold.Value-=100
 p:SetAttribute("IronSword",true)
 giveSword(p)
 message(p,"철제 장검 획득! 공격력 +15","good")
end)
healPrompt.Triggered:Connect(function(p)
 if not livingPlayerNear(p,healer.Position,13) then return end
 local h=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
 if h then h.Health=h.MaxHealth message(p,"체력을 모두 회복했다.","good") end
end)

local enemies={} -- [Model] = AI state
local SPAWNS = {
 v(101,2,17),v(111,2,-24),v(126,2,35),v(144,2,-30),
 v(152,2,15),v(158,2,-13),v(96,2,-16),v(145,2,36),v(183,2,0),
}
local function floatingDamage(root,amount)
 local a=Instance.new("BillboardGui")
 a.Name="Damage"
 a.Size=UDim2.fromOffset(100,52)
 a.StudsOffsetWorldSpace=v(RNG:NextNumber(-1,1),3,0)
 a.AlwaysOnTop=true
 a.MaxDistance=100
 a.Parent=root
 local label=Instance.new("TextLabel")
 label.Size=UDim2.fromScale(1,1)
 label.BackgroundTransparency=1
 label.Text="-"..math.floor(amount)
 label.TextColor3=Color3.fromRGB(255,208,117)
 label.TextStrokeColor3=Color3.new(0,0,0)
 label.TextStrokeTransparency=0.15
 label.TextScaled=true
 label.Font=Enum.Font.GothamBlack
 label.Parent=a
 Debris:AddItem(a,0.65)
end
local spawnEnemy
spawnEnemy=function(index)
 local origin=SPAWNS[index]
 local level = index>=7 and 3 or (index>=4 and 2 or 1)
 local boss=index==9
 local hp = boss and 480 or 55+level*22
 local m=Instance.new("Model")
 m.Name=boss and "서약을 잃은 기사" or "망령 LV."..level
 m.Parent=world
 local root=part(m,"Root",v(2,4,2),origin,Color3.new(1,1,1),Enum.Material.SmoothPlastic,false)
 root.Transparency=1
 m.PrimaryPart=root
 part(m,"Body",v(3,3,1.7),origin+v(0,0.2,0),Color3.fromRGB(47,39,48),Enum.Material.Fabric,false)
 part(m,"Head",v(2,2,2),origin+v(0,2.4,0),Color3.fromRGB(125,131,132),Enum.Material.SmoothPlastic,false,Enum.PartType.Ball)
 part(m,"Bandit hood",v(2.5,0.9,2.4),origin+v(0,3.45,0),Color3.fromRGB(27,29,35),Enum.Material.Fabric,false)
 for side=-1,1,2 do
  part(m,"Arm",v(0.8,2.5,0.8),origin+v(side*1.85,0.2,0),Color3.fromRGB(74,54,49),Enum.Material.Fabric,false)
  part(m,"Leg",v(0.9,1.55,0.9),origin+v(side*0.77,-1.1,0),Color3.fromRGB(49,51,56),Enum.Material.Fabric,false)
 end
 local weapon=part(m,"Rusty blade",v(0.28,3,0.4),origin+v(2.0,-0.7,-0.6),Color3.fromRGB(142,140,134),Enum.Material.Metal,false)
 weapon.CFrame=CFrame.new(weapon.Position)*CFrame.Angles(math.rad(-20),0,0)
 local healthGui=badge(root,boss and "서약을 잃은 기사" or "망령 · LV."..level,"HP "..hp.." / "..hp,Color3.fromRGB(255,130,112),4.1)
 m:SetAttribute("Boss",boss)
 if boss then
  part(m,"Cursed cuirass",v(3.5,2.6,2),origin+v(0,.4,0),Color3.fromRGB(42,44,54),Enum.Material.Metal,false)
  part(m,"Ember heart",v(.7,.7,.2),origin+v(0,.6,-1.1),COLORS.fire,Enum.Material.Neon,false)
  for side=-1,1,2 do
   part(m,"Pauldrons",v(1.5,1.1,2),origin+v(side*1.9,1.5,0),COLORS.stone,Enum.Material.Metal,false)
  end
 end
 m:SetAttribute("HP",hp)
 m:SetAttribute("MaxHP",hp)
 m:SetAttribute("Level",level)
 enemies[m]={origin=origin,lastAttack=0,index=index,speed=boss and 6 or 6.6+level*0.9,healthLabel=healthGui:FindFirstChildOfClass("TextLabel")}
 return m
end
local function damageEnemy(m,damage,p)
 local data=enemies[m]
 if not data then return end
 local hp=(m:GetAttribute("HP") or 0)-damage
 m:SetAttribute("HP",math.max(0,hp))
 floatingDamage(m.PrimaryPart,damage)
 local label=data.healthLabel
 if label then
  local gui=label.Parent
  local sub=gui and gui:GetChildren()
  if sub then
   for _,obj in ipairs(sub) do
    if obj:IsA("TextLabel") and obj~=label then obj.Text="HP "..math.max(0,math.floor(hp)).." / "..m:GetAttribute("MaxHP") end
   end
  end
 end
 if hp>0 then return end
 enemies[m]=nil
 if m:GetAttribute("Boss") and (p:GetAttribute("QuestState") or 0)>=2 and not p:GetAttribute("BossDefeated") then
  p:SetAttribute("BossDefeated",true)
  local reward=stats(p) if reward then reward.Value+=250 end
  addXP(p,160)
  message(p,"서약의 끝 · 폐허의 기사를 쓰러뜨렸다. +250G / +160XP","quest")
 end
 local gold,lvl=stats(p)
 if gold then gold.Value += 13+data.index*2 end
 addXP(p,17+(m:GetAttribute("Level") or 1)*6)
 if (p:GetAttribute("QuestState") or 0)==1 then
  local n=math.min(5,(p:GetAttribute("QuestKills") or 0)+1)
  p:SetAttribute("QuestKills",n)
  if n==5 then message(p,"5/5 망령 처치! 마을의 에르웬에게 돌아가 보상을 받으세요.","quest")
  else message(p,"망령 처치 "..n.."/5","quest") end
 end
 message(p,"망령 처치! 골드와 경험치를 획득했습니다.","good")
 m:Destroy()
 task.delay(data.index==9 and 45 or 16,function() if world.Parent then spawnEnemy(data.index) end end)
end
for i=1,#SPAWNS do spawnEnemy(i) end

local lastAttack={}
local lastDodge={}
local function clearSight(a,b,character,target)
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude
 params.FilterDescendantsInstances={character}
 params.RespectCanCollide=true
 local hit=workspace:Raycast(a,b-a,params)
 return hit==nil or (target~=nil and hit.Instance:IsDescendantOf(target))
end
combat.OnServerEvent:Connect(function(p,action)
 local c=p.Character
 local h=c and c:FindFirstChildOfClass("Humanoid")
 local root=c and c:FindFirstChild("HumanoidRootPart")
 if not h or not root or h.Health<=0 then return end
 local now=os.clock()
 local stamina=p:GetAttribute("Stamina") or 100
 if action=="Sprint" or action=="Walk" then
  p:SetAttribute("Sprinting",action=="Sprint")
  return
 end
 if action=="Dodge" then
  if stamina<28 or now-(lastDodge[p] or -10)<.85 then return end
  lastDodge[p]=now p:SetAttribute("Stamina",stamina-28)
  p:SetAttribute("InvulnerableUntil",now+.32)
  local direction=h.MoveDirection.Magnitude>.1 and h.MoveDirection.Unit or root.CFrame.LookVector
  local params=RaycastParams.new() params.FilterType=Enum.RaycastFilterType.Exclude params.FilterDescendantsInstances={c}
  params.RespectCanCollide=true
  local distance=9
  for _,side in ipairs({-1.5,0,1.5}) do
   local hit=workspace:Raycast(root.Position+root.CFrame.RightVector*side,direction*10,params)
   if hit then distance=math.min(distance,math.max(0,hit.Distance-2)) end
  end
  c:PivotTo(c:GetPivot()+direction*distance)
  notices:FireClient(p,"DODGE","dodge")
  return
 end
 if action~="Attack" then return end
 local tool=c:FindFirstChildOfClass("Tool")
 if not tool or (tool.Name~="철제 장검" and tool.Name~="낡은 장검") then return end
 if stamina<15 then return end
 if now-(lastAttack[p] or -10)<0.55 then return end
 lastAttack[p]=now
 p:SetAttribute("Stamina",stamina-15)
 local _,level=stats(p)
 local damage=(p:GetAttribute("IronSword") and 35 or 20)+((level and level.Value or 1)-1)*4
 local forward=root.CFrame.LookVector
 local targets={}
 for m,_ in pairs(enemies) do
  local enemyRoot=m.PrimaryPart
  if enemyRoot then
   local offset=enemyRoot.Position-root.Position
   local planar=v(offset.X,0,offset.Z)
   local dist=planar.Magnitude
   if dist<9.5 and dist>0.05 and forward:Dot(planar.Unit)>0.15 and clearSight(root.Position,enemyRoot.Position,c) then
    table.insert(targets,{model=m,dist=dist})
   end
  end
 end
 table.sort(targets,function(a,b) return a.dist<b.dist end)
 for i=1,math.min(3,#targets) do damageEnemy(targets[i].model,damage,p) end
end)

-- lightweight enemy AI: server-authoritative pursuit + melee
-- Anchored assembled models avoid fragile procedural Humanoid rigs.
task.spawn(function()
 while world.Parent do
  local dt=task.wait(0.13)
  local now=os.clock()
  for m,data in pairs(enemies) do
   local r=m.PrimaryPart
   if r then
    local pos=r.Position
    local nearestRoot,nearestHumanoid=nil,nil
    local minDist=70
    for _,p in ipairs(Players:GetPlayers()) do
     local c=p.Character
     local hrp=c and c:FindFirstChild("HumanoidRootPart")
     local hum=c and c:FindFirstChildOfClass("Humanoid")
     if hrp and hum and hum.Health>0 then
      local d=(hrp.Position-pos).Magnitude
      if d<minDist then minDist=d nearestRoot=hrp nearestHumanoid=hum end
     end
    end
    local dest=data.origin
    if nearestRoot and minDist<38 and nearestRoot.Position.X>82 and (nearestRoot.Position-data.origin).Magnitude<46 then dest=v(nearestRoot.Position.X,2,nearestRoot.Position.Z) end
    local delta=dest-pos
    local planar=v(delta.X,0,delta.Z)
    if not data.winding and planar.Magnitude>4.0 then
     local step=math.min(planar.Magnitude-4.0,data.speed*math.min(dt,0.25))
     local np=pos+planar.Unit*step
     if clearSight(pos+v(0,1,0),np+v(0,1,0),m) then
      m:PivotTo(CFrame.lookAt(v(np.X,2,np.Z),v(dest.X,2,dest.Z)))
     end
    elseif not data.winding and nearestRoot and nearestRoot.Position.X>82 and minDist<6.5 and now-data.lastAttack>1.9 then
     data.lastAttack=now
     data.winding=true
     local targetRoot,targetHumanoid=nearestRoot,nearestHumanoid
     local targetPlayer=Players:GetPlayerFromCharacter(targetRoot.Parent)
     local warning=Instance.new("Highlight") warning.FillColor=COLORS.fire warning.FillTransparency=.35 warning.OutlineTransparency=1 warning.Parent=m
     task.delay(m:GetAttribute("Boss") and .9 or .65,function()
      warning:Destroy()
      if not enemies[m] or not targetRoot.Parent then data.winding=false return end
      local invulnerable=targetPlayer and (targetPlayer:GetAttribute("InvulnerableUntil") or 0)>os.clock()
      if targetHumanoid.Health>0 and not invulnerable and (targetRoot.Position-r.Position).Magnitude<7 and clearSight(r.Position,targetRoot.Position,m,targetRoot.Parent) then
       targetHumanoid:TakeDamage(m:GetAttribute("Boss") and 28 or 7+(m:GetAttribute("Level") or 1)*3)
      end
      task.delay(.45,function()data.winding=false end)
     end)
    end
   end
  end
 end
end)

task.spawn(function()
 while world.Parent do
  local dt=math.min(task.wait(.1),.25)
  for _,p in ipairs(Players:GetPlayers()) do
   local h=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
   if h then
    local energy=p:GetAttribute("Stamina") or 100
    local running=p:GetAttribute("Sprinting") and h.MoveDirection.Magnitude>.1 and energy>2
    h.WalkSpeed=running and 23 or 15
    if running then energy=math.max(0,energy-dt*18)
    elseif os.clock()-(lastAttack[p] or 0)>.65 and os.clock()-(lastDodge[p] or 0)>.65 then energy=math.min(100,energy+dt*24) end
    p:SetAttribute("Stamina",energy)
    if energy<=2 then p:SetAttribute("Sprinting",false) end
   end
  end
 end
end)
local store
local loaded={}
pcall(function() store=DataStoreService:GetDataStore("AshenFrontier_v1") end)
local function save(p)
 if not store or not loaded[p] then return end
 local gold,level,xp=stats(p)
 if not gold or not level or not xp then return end
 local data={Gold=gold.Value,Level=level.Value,XP=xp.Value,
  QuestState=p:GetAttribute("QuestState") or 0,
  QuestKills=p:GetAttribute("QuestKills") or 0,
  IronSword=p:GetAttribute("IronSword") or false, BossDefeated=p:GetAttribute("BossDefeated") or false}
 local ok,err=pcall(function()store:SetAsync("p_"..p.UserId,data)end)
 if not ok then warn("[Ashen Frontier] 저장 불가: "..tostring(err)) end
end
local function join(p)
 local data={}
 if store then
  local ok,res=pcall(function()return store:GetAsync("p_"..p.UserId)end)
  loaded[p]=ok
  if ok and type(res)=="table" then data=res end
  if not ok then task.delay(3,function()message(p,"저장 데이터를 읽지 못했습니다. 이번 접속의 진행은 저장되지 않습니다.","bad")end) end
 end
 local s=Instance.new("Folder") s.Name="leaderstats" s.Parent=p
 for _,item in ipairs({{"Gold",50},{"Level",1},{"XP",0}}) do
  local iv=Instance.new("IntValue") iv.Name=item[1] iv.Value=math.max(0,math.floor(tonumber(data[item[1]]) or item[2])) iv.Parent=s
 end
 p:SetAttribute("QuestState",math.clamp(tonumber(data.QuestState) or 0,0,2))
 p:SetAttribute("QuestKills",math.clamp(tonumber(data.QuestKills) or 0,0,5))
 p:SetAttribute("IronSword",data.IronSword==true)
 p:SetAttribute("BossDefeated",data.BossDefeated==true)
 p:SetAttribute("Stamina",100)
 local function characterAdded(c)
  local hum=c:WaitForChild("Humanoid",8)
  if hum then
   local _,lv=stats(p)
   hum.MaxHealth=100+((lv and lv.Value or 1)-1)*12
   hum.Health=hum.MaxHealth
   p:SetAttribute("Stamina",100) p:SetAttribute("Sprinting",false)
  end
  task.wait(0.2)
  if p.Parent==Players then giveSword(p) end
 end
 p.CharacterAdded:Connect(characterAdded)
 if p.Character then task.spawn(characterAdded,p.Character) end
 task.delay(2.0,function()message(p,"ASHEN FRONTIER · 마을에서 잔불의 기사 에르웬에게 말을 걸어보세요.","quest")end)
end
Players.PlayerAdded:Connect(join)
for _,p in ipairs(Players:GetPlayers()) do task.spawn(join,p) end
Players.PlayerRemoving:Connect(function(p)save(p) lastAttack[p]=nil lastDodge[p]=nil loaded[p]=nil end)
game:BindToClose(function()
 for _,p in ipairs(Players:GetPlayers()) do task.spawn(save,p) end
 task.wait(2)
end)
print("[Ashen Frontier] 월드/상호작용/전투/퀘스트 준비 완료")
