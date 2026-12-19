local shared=game:GetService('ReplicatedStorage').Aquarium
local Data=require(shared.SpriteData);local C=require(shared.Catalog)
local Motion=require(shared.Motion);local Assets=require(shared.AssetConfig)
local Pixel={};local colors={}
for k,v in pairs(Data.palette) do colors[k]=Color3.fromHex(v) end
function Pixel.rect(parent,x,y,w,h,color,z,alpha)
 local r=Instance.new('Frame');r.BorderSizePixel=0;r.Position=UDim2.fromOffset(x,y);r.Size=UDim2.fromOffset(w,h)
 r.BackgroundColor3=type(color)=='string' and Color3.fromHex(color) or color
 r.BackgroundTransparency=alpha or 0;r.ZIndex=z or 1;r.Parent=parent;return r
end
function Pixel.sprite(parent,species,scale)
 local root=Pixel.rect(parent,0,0,32*scale,16*scale,'ffffff',12,1);root.AnchorPoint=Vector2.new(.5,.5)
 local growth=Instance.new('UIScale');growth.Parent=root
 local d=C.Species[species];local spans={}
 for y,row in ipairs(Data[d.sprite]) do
  local x=1
  while x<=#row do
   local color=row:sub(x,x);local finish=x
   -- At most four pixels per span; anatomical deformation stays local.
   while finish<#row and finish-x<3 and row:sub(finish+1,finish+1)==color do finish=finish+1 end
   if color~='.' then
    local f=Pixel.rect(root,(x-1)*scale,(y-1)*scale,(finish-x+1)*scale,scale,d.tint and d.tint[color] or colors[color],12)
    table.insert(spans,{frame=f,x=x-1,y=y-1,w=finish-x+1})
   end
   x=finish+1
  end
 end
 local eggs={}
 if d.behavior=='graze' then for i=1,5 do eggs[i]=Pixel.rect(root,(11+i*2)*scale,12*scale,scale,scale,'d4bc7d',13);eggs[i].Visible=false end end
 local heart=Pixel.rect(root,11*scale,-7*scale,10*scale,8*scale,'ffffff',14,1);heart.Visible=false
 for _,r in ipairs({{0,1,4,3},{5,1,4,3},{1,3,7,3},{3,6,3,2}}) do Pixel.rect(heart,r[1]*scale,r[2]*scale,r[3]*scale,r[4]*scale,'ef9caa',14) end
 local atlas=nil;local index=0
 for i,id in ipairs(C.Order.Species) do if id==species then index=i-1 end end
 if Assets.SpriteAtlas~='' then
  atlas=Instance.new('ImageLabel');atlas.BackgroundTransparency=1;atlas.Image=Assets.SpriteAtlas
  atlas.ResampleMode=Enum.ResamplerMode.Pixelated;atlas.ImageRectSize=Vector2.new(32,16)
  atlas.Size=UDim2.fromOffset(32*scale,16*scale);atlas.ZIndex=12;atlas.Visible=false;atlas.Parent=root
 end
 return {root=root,heart=heart,spans=spans,scale=scale,behavior=d.behavior,frame=-1,eggs=eggs,growth=growth,atlas=atlas,index=index}
end
function Pixel.pose(s,facing,time,turn,domain,mode)
 if s.reaction then
  local age=os.clock()-s.reaction;s.heart.Visible=age<1.6
  s.heart.Position=UDim2.fromOffset(11*s.scale,(-7-age*6)*s.scale)
 end
 local phase=math.floor(time*(s.behavior=='graze' and 5 or s.behavior=='school' and 10 or 8))%8
 local squash=math.max(.25,turn or 1)
 if domain then
  local def=C.Species[domain.species]
  s.growth.Scale=(.48+.52*math.min(1,domain.age/def.matureHours))*(s.accessibilityScale or 1)
  for _,egg in ipairs(s.eggs) do egg.Visible=domain.brood>0 end
 end
 local useAtlas=s.atlas and s.atlas.IsLoaded
 if s.facing==facing and s.frame==phase and s.squash==squash and s.useAtlas==useAtlas then return end
 s.facing=facing;s.frame=phase;s.squash=squash;s.useAtlas=useAtlas
 if s.atlas then
  s.atlas.Visible=useAtlas
  s.atlas.ImageRectOffset=Vector2.new(phase*32,(s.index*2+(facing==1 and 0 or 1))*16)
  s.atlas.Size=UDim2.fromOffset(32*s.scale*squash,16*s.scale)
  s.atlas.Position=UDim2.fromOffset(16*s.scale*(1-squash),0)
 end
 for _,span in ipairs(s.spans) do
  span.frame.Visible=not useAtlas
  if not useAtlas then
   local dx,dy=Motion.offset(s.behavior,span.x,span.y,phase)
   local x=facing==1 and span.x+dx or 32-span.x-span.w-dx
   span.frame.Position=UDim2.fromOffset((16+(x-16)*squash)*s.scale,(span.y+dy)*s.scale)
   span.frame.Size=UDim2.fromOffset(span.w*s.scale*squash,s.scale)
  end
 end
 for i,egg in ipairs(s.eggs) do
  local x=facing==1 and 11+i*2 or 32-(11+i*2)
  egg.Position=UDim2.fromOffset((16+(x-16)*squash)*s.scale,12*s.scale)
 end
end
return Pixel
