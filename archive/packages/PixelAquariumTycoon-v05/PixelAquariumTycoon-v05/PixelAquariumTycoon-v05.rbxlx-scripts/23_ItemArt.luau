-- The SAME pixel illustration is used in the aquarium, shop, selection cards and move preview.
local Pixel=require(script.Parent.PixelRenderer)
local C=require(game:GetService('ReplicatedStorage').Aquarium.Catalog)
local Art={Width=64,Height=80}
function Art.make(parent,category,id,scale,z)
 scale=scale or 1;z=z or 11
 local root=Pixel.rect(parent,0,0,64*scale,80*scale,'ffffff',z,1)
 local moving={}
 local function r(x,y,w,h,col) return Pixel.rect(root,x*scale,y*scale,w*scale,h*scale,col,z) end
 local function leaf(x,y,w,h,col,shine)
  r(x+2,y,w-4,h,col);r(x,y+2,w,h-4,col)
  r(x+3,y+2,math.max(2,w-7),2,shine or 'badc86')
 end
 if category=='Plants' then
  if id=='vallis' or id=='hairgrass' then
   local count=id=='vallis' and 6 or 15
   for i=1,count do
    local x=10+i*(44/count);local h=id=='vallis' and 48+(i%3)*8 or 16+(i%5)*4
    local stem=Pixel.rect(root,x*scale,(74-h)*scale,1,1,'ffffff',z,1)
    for j=0,math.floor(h/5) do
     local bend=math.floor(math.sin(j*.4+i)*3)
     Pixel.rect(stem,bend*scale,j*5*scale,(id=='vallis' and 4 or 2)*scale,6*scale,i%2==0 and '7eb875' or '428d67',z)
     if id=='vallis' then Pixel.rect(stem,bend*scale,j*5*scale,scale,5*scale,'b8d991',z) end
    end
    moving[#moving+1]={root=stem,x=x*scale,y=(74-h)*scale,phase=i*.7}
   end
  elseif id=='rotala' then
   for i=1,5 do
    local x=8+i*8;local h=40+i%3*10
    r(x,74-h,2,h,'698655')
    for j=1,math.floor(h/8) do
     local y=74-j*8
     leaf(x-9,y,9,5,'dc8d89','f4c6a4');leaf(x+1,y-4,9,5,'b97380','e9b59b')
    end
   end
  elseif id=='moss' or id=='monte' then
   for i=1,22 do
    local x=5+(i*17)%48;local y=56+(i*11)%17
    if id=='moss' then r(x,y,3,9,'4c996b');r(x-2,y+2,7,3,'80b876');r(x,y,2,2,'b8d88c')
    else leaf(x,y,8,6,'6dae74','bee795') end
   end
  elseif id=='anubias' or id=='buce' then
   r(14,69,38,5,'42704f')
   for i=1,7 do
    local x=9+(i*11)%40;local y=30+(i*7)%30
    r(x+5,y+8,2,72-y-8,'4d8559')
    leaf(x,y,id=='anubias' and 17 or 13,id=='anubias' and 13 or 10,id=='buce' and '478677' or '5d9d68',id=='buce' and 'a5c9af' or 'b0d58a')
   end
  else -- Cryptocoryne: pointed, bronze-green blades.
   for i=1,7 do
    local x=7+i*6;local h=28+i%3*10
    for j=0,math.floor(h/5) do
     local w=math.max(2,8-math.abs(j-h/10));local xx=x+math.floor(math.sin(j*.7+i)*2)
     r(xx,72-j*5,w,6,i%2==0 and '988b60' or '648960');r(xx+1,72-j*5,2,4,'bac18a')
    end
   end
  end
 elseif category=='Decor' then
  if id=='wood' then
   for i=0,10 do r(4+i*5,65-i*3,12,9,'725346');r(5+i*5,65-i*3,10,2,'b19065') end
   for i=0,6 do r(25+i*3,54-i*5,6,8,'806046');r(26+i*3,54-i*5,2,6,'be9a6c') end
   r(8,72,42,3,'4c4435')
  elseif id=='background' then r(5,13,54,60,'28666a');r(9,17,46,4,'77b8a5');r(9,22,46,46,'174b59')
  else
   local color=id=='lava' and '70594e' or id=='dragon' and 'b29c71' or '81958c'
   for j=0,8 do local inset=math.max(0,12-j*2);r(5+inset,29+j*5,54-inset*2,6,color) end
   r(20,35,18,3,'d4c9a3');r(16,51,12,3,'a2ad93');r(43,55,8,14,'536e63')
   if id=='hide' then r(23,55,20,21,'254c48');r(27,51,12,5,'254c48') end
   if id=='dragon' or id=='lava' then for i=1,9 do r(12+(i*7)%36,40+(i*11)%29,4,4,'685d4b') end end
  end
 elseif category=='Substrates' then
  local color=C.Substrates[id].color
  r(5,45,54,29,color)
  for i=1,32 do r(6+(i*13)%50,48+(i*7)%23,3,2,i%3==0 and 'd3c89f' or '899278') end
 elseif category=='Equipment' then
  local slot=C.Equipment[id].slot
  if slot=='light' then r(5,23,54,8,'5b8b84');r(10,31,44,5,'f5d98f');r(7,31,3,35,'89a89b');r(54,31,3,35,'89a89b')
  elseif slot=='heater' or slot=='test' then r(26,12,12,58,'6b9d91');r(29,20,6,42,'d8e5c6');r(29,50,6,12,'efad80')
  elseif slot=='scraper' or slot=='siphon' then r(29,12,5,48,'84b9ae');r(16,58,30,11,'5a8275');r(18,61,26,4,'d8dfbd')
  else r(17,30,32,42,'547c70');r(23,12,7,32,'95b6a5');r(22,35,22,4,'bad2a4');r(22,46,22,3,'2e6257');r(22,56,22,3,'2e6257');r(36,18,5,5,'a5d5c0') end
 end
 return {root=root,moving=moving,scale=scale,category=category,id=id,width=64*scale,height=80*scale}
end
function Art.animate(art,time,reduced)
 for _,p in ipairs(art.moving) do p.root.Position=UDim2.fromOffset(p.x+(reduced and 0 or math.floor(math.sin(time+p.phase)*2*art.scale)),p.y) end
 -- Broad-leaf plants sway as a cluster, only one root property changes.
 if #art.moving==0 and art.category=='Plants' then art.root.Rotation=reduced and 0 or math.sin(time*.8+art.id:len())*1.2 end
end
return Art
