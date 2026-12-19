local Pixel=require(script.Parent.PixelRenderer)
local C=require(game:GetService('ReplicatedStorage').Aquarium.Catalog)
local Backdrop=require(game:GetService('ReplicatedStorage').Aquarium.BackdropData)
local Assets=require(game:GetService('ReplicatedStorage').Aquarium.AssetConfig)
local Art=require(script.Parent.ItemArt)
local R=Pixel.rect
local S={}
function S.build(parent,tank)
 local seed=1743
 for i=1,#tank.id do seed=seed+string.byte(tank.id,i)*i end
 local rng=Random.new(seed)
 local root=R(parent,0,0,960,540,'071e28',1)
 local back=R(root,0,76,960,420,'082f34',2)
 local palette={};for i,hex in ipairs(Backdrop.palette) do palette[i]=Color3.fromHex(hex) end
 for _,r in ipairs(Backdrop.rects) do R(back,r[1]*10,r[2]*10,r[3]*10,r[4]*10,palette[r[5]],2) end
 if Assets.Background~='' then
  local image=Instance.new('ImageLabel');image.BackgroundTransparency=1;image.Position=UDim2.fromOffset(0,76);image.Size=UDim2.fromOffset(960,420)
  image.Image=Assets.Background;image.ResampleMode=Enum.ResamplerMode.Pixelated;image.ZIndex=2;image.Visible=false;image.Parent=root
  local function loaded() image.Visible=image.IsLoaded;back.Visible=not image.IsLoaded end
  image:GetPropertyChangedSignal('IsLoaded'):Connect(loaded);loaded()
 end
 local rays={}
 local substrate=C.Substrates[tank.substrate]
 R(root,0,459,960,37,substrate.color,8)
 for x=0,956,4 do
  local h=rng:NextInteger(0,6);R(root,x,459-h,4,h+3,substrate.color,8)
 end
 for _=1,320 do
  local x,y=rng:NextInteger(0,956),rng:NextInteger(462,494)
  local col=Color3.fromHex(substrate.color):Lerp(Color3.fromHex('c2c2a2'),rng:NextNumber(.04,.4))
  R(root,x,y,rng:NextInteger(2,5),2,col,9)
 end
 local plants={};local objects={}
 for _,o in ipairs(tank.decor) do
  local art=Art.make(root,'Decor',o.kind,o.kind=='wood' and 2.3 or 1.7,7)
  local x,y=o.x*960,o.y*440+50
  art.root.AnchorPoint=Vector2.new(.5,1);art.root.Position=UDim2.fromOffset(x,y)
  objects[#objects+1]={id=o.id,category='Decor',kind=o.kind,x=x,y=y,art=art}
 end
 for _,o in ipairs(tank.plants) do
  local size=(o.kind=='vallis' or o.kind=='rotala') and 2 or 1.25
  size=size*(.7+math.floor(o.growth*8)/8*.3)
  local art=Art.make(root,'Plants',o.kind,size,11)
  local x,y=o.x*960,o.attached and o.y*440+50 or 459
  art.root.AnchorPoint=Vector2.new(.5,1);art.root.Position=UDim2.fromOffset(x,y)
  plants[#plants+1]=art;objects[#objects+1]={id=o.id,category='Plants',kind=o.kind,x=x,y=y,art=art}
 end
 -- Equipment silhouette and bubbles correspond to the installed equipment.
 if tank.equipment.filter then
  if tank.equipment.filter=='sponge' then
   R(root,888,390,40,61,'183334',10);R(root,900,330,9,72,'477c72',10)
   for i=1,7 do R(root,890,392+i*7,36,2,'2a4b43',11) end
  else
   R(root,904,94,8,305,'3e6765',10,.1);R(root,897,391,22,38,'213e3c',10)
   for i=1,5 do R(root,900,393+i*5,16,2,'507068',11) end
  end
 end
 if tank.equipment.heater then R(root,27,270,9,160,'364e4c',10);R(root,29,278,3,115,'a1a48a',11);R(root,29,410,4,4,'d28d5d',12) end
 local surface={};for i=1,24 do surface[i]=R(root,(i-1)*41,79,27,2,'c9e6c8',17,.5) end
 R(root,0,76,960,2,'c3e3cc',17,.35);R(root,8,82,2,403,'c3e4d6',17,.8);R(root,949,82,3,403,'c3e4d6',17,.85)
 R(root,20,90,5,330,'b1d5c8',17,.97)
 local bubbles={}
 if tank.equipment.air or tank.equipment.filter=='sponge' then
  for i=1,14 do
   local b=R(root,0,0,4,5,'c1e5d6',14,.6);R(b,1,1,2,2,'42766d',14,.5)
   bubbles[i]={root=b,phase=i/14}
  end
 end
 local dust={};for i=1,20 do dust[i]={root=R(root,rng:NextInteger(30,920),rng:NextInteger(110,430),1,1,'d4ddba',5,.65),x=rng:NextInteger(30,920),y=rng:NextInteger(110,430),phase=i*.61} end
 local algae={greenSpot={},filament={},diatom={}}
 for kind,list in pairs(algae) do
  for _=1,28 do
   local x,y=rng:NextInteger(15,945),rng:NextInteger(150,470)
   local a=R(root,x,y,kind=='filament' and 2 or 4,kind=='filament' and 21 or 3,kind=='diatom' and '97764f' or '7a9a50',16,1)
   list[#list+1]=a
  end
 end
 return {root=root,plants=plants,objects=objects,surface=surface,bubbles=bubbles,dust=dust,rays=rays,algae=algae,
  haze=R(root,0,76,960,420,'81966c',18,1),night=R(root,0,76,960,420,'071833',18,1)}
end
function S.water(scene,t)
 scene.night.BackgroundTransparency=1-(1-t.light)*.65
 scene.haze.BackgroundTransparency=1-math.min(.55,t.water.turbidity*.55)
 for kind,list in pairs(scene.algae) do
  for i,a in ipairs(list) do a.BackgroundTransparency=1-math.clamp(t.water[kind]*#list-i+1,0,1)*.65 end
 end
end
function S.animate(scene,time,reduced)
 local t=reduced and 0 or time
 for _,plant in ipairs(scene.plants) do Art.animate(plant,t,reduced) end
 for i,b in ipairs(scene.bubbles) do b.root.Position=UDim2.fromOffset(905+math.floor(math.sin(t+i)*6),450-((t*.065+b.phase)%1)*365) end
 for i,s in ipairs(scene.surface) do s.Position=UDim2.fromOffset((i-1)*41+math.floor(math.sin(t+i)*5),79+math.floor(math.sin(t*1.4+i)*2)) end
 for _,d in ipairs(scene.dust) do d.root.Position=UDim2.fromOffset(d.x+math.floor(math.sin(t*.3+d.phase)*12),d.y+math.floor(math.sin(t*.15+d.phase)*8)) end
end
return S
