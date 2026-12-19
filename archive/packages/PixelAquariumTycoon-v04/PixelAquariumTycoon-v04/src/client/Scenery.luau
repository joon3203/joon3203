local Pixel=require(script.Parent.PixelRenderer)
local C=require(game:GetService('ReplicatedStorage').Aquarium.Catalog)
local Backdrop=require(game:GetService('ReplicatedStorage').Aquarium.BackdropData)
local Assets=require(game:GetService('ReplicatedStorage').Aquarium.AssetConfig)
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
 -- Reusable layered hardscape with fractures and highlights.
 local function rock(x,y,w,h,color)
  for j=0,math.floor(h/4) do
   local inset=math.floor((1-j/math.max(1,h/4))*w*.32/4)*4
   local edge=(j%4==0 and 3 or 0)
   R(root,x+inset+edge,y+j*4,w-inset*2-edge,4,color,6)
   if j%3==0 then R(root,x+inset+5,y+j*4,math.max(2,(w-inset*2)*.3),2,'87958a',7,.15) end
   if j>2 and j%4==0 then R(root,x+w*.6-j*.3,y+j*4,w*.18,2,'273f40',7) end
  end
 end
 for _,o in ipairs(tank.decor) do
  local x,y=o.x*960,o.y*440+50
  if o.kind=='wood' then
   for i=0,20 do
    local xx=x-85+i*7;local yy=y-i*2
    R(root,xx,yy,22,13,'302d27',7)
    R(root,xx+2,yy+1,18,3,'84694d',8)
    R(root,xx+4,yy+7,17,2,'564331',8)
    if i>10 then R(root,xx+3,yy-(i-10)*5,5,(i-10)*5+8,'574a37',7) end
    if i<7 then R(root,xx-10,yy+5,24,3,'443a2c',7) end
   end
  elseif o.kind=='hide' then rock(x-35,y-36,70,36,'53675c');R(root,x-12,y-18,24,19,'0c252c',8)
  elseif o.kind=='background' then R(root,0,76,960,380,'102336',3,.3)
  else rock(x-40,y-50,80,50,o.kind=='lava' and '584b49' or o.kind=='dragon' and '847352' or '4d6260') end
 end
 local plants={}
 for _,o in ipairs(tank.plants) do
  local x,base=o.x*960,o.attached and o.y*440+50 or 459
  local tier=math.floor(o.growth*8)/8
  local tint=o.kind=='rotala' and {'4d4b3e','a36d63','d7a17e'} or {'214e40','4a8051','8bb376'}
  local stemCount=(o.kind=='hairgrass' or o.kind=='monte' or o.kind=='moss') and 9 or 5
  local height=(o.kind=='vallis' and 200 or o.kind=='rotala' and 150 or o.kind=='crypt' and 95 or 68)*(.5+tier*.5)
  if o.kind=='moss' then height=38 end
  if o.kind=='monte' or o.kind=='hairgrass' then height=32 end
  for stem=1,stemCount do
   local h=height*(.7+stem%3*.11);local sx=x+(stem-(stemCount+1)/2)*8
   local segments={};local count=math.max(2,math.floor(h/12))
   for j=1,count do
    local g=R(root,sx,base-j*12,1,1,'ffffff',11,1)
    if o.kind=='vallis' or o.kind=='hairgrass' then
     R(g,0,0,o.kind=='vallis' and 4 or 2,13,tint[2],11)
     R(g,0,0,1,12,tint[3],11)
    elseif o.kind=='buce' or o.kind=='anubias' or o.kind=='crypt' then
     R(g,0,0,2,13,tint[1],11)
     if j%2==0 then
      local side=j%4==0 and -1 or 1;local w=o.kind=='anubias' and 18 or 12
      R(g,side<0 and -w or 2,0,w,4,tint[1],11)
      R(g,side<0 and -w+2 or 4,-3,w-4,4,tint[2],11)
      R(g,side<0 and -w+4 or 6,-5,w-8,3,tint[3],11)
     end
    else
     R(g,0,0,2,13,tint[1],11)
     local w=o.kind=='monte' and 5 or 8
     R(g,-w,0,w,3,tint[2],11);R(g,2,6,w,3,tint[2],11)
     R(g,-w+2,-2,math.max(2,w-2),2,tint[3],11);R(g,3,4,math.max(2,w-2),2,tint[3],11)
    end
    table.insert(segments,{root=g,x=sx,y=base-j*12,amount=j/count})
   end
   table.insert(plants,{segments=segments,phase=stem*.4+o.x*13})
  end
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
 return {root=root,plants=plants,surface=surface,bubbles=bubbles,dust=dust,rays=rays,algae=algae,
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
 for _,plant in ipairs(scene.plants) do
  for _,seg in ipairs(plant.segments) do seg.root.Position=UDim2.fromOffset(seg.x+math.floor(math.sin(t*.9+plant.phase)*seg.amount*4),seg.y) end
 end
 for i,b in ipairs(scene.bubbles) do b.root.Position=UDim2.fromOffset(905+math.floor(math.sin(t+i)*6),450-((t*.065+b.phase)%1)*365) end
 for i,s in ipairs(scene.surface) do s.Position=UDim2.fromOffset((i-1)*41+math.floor(math.sin(t+i)*5),79+math.floor(math.sin(t*1.4+i)*2)) end
 for _,d in ipairs(scene.dust) do d.root.Position=UDim2.fromOffset(d.x+math.floor(math.sin(t*.3+d.phase)*12),d.y+math.floor(math.sin(t*.15+d.phase)*8)) end
end
return S
