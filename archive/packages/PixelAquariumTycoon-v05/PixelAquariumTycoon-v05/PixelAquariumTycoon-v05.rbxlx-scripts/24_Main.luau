local Players=game:GetService('Players')
local Run=game:GetService('RunService')
local Input=game:GetService('UserInputService')
local StarterGui=game:GetService('StarterGui')
local RS=game:GetService('ReplicatedStorage')
local HTTP=game:GetService('HttpService')
local shared=RS:WaitForChild('Aquarium')
local C=require(shared.Catalog);local W=require(shared.World);local Layout=require(shared.Layout);local E=require(shared.Experience)
local Art=require(script.Parent.ItemArt)
local U=require(script.Parent.Widgets);local Pixel=require(script.Parent.PixelRenderer);local Scenery=require(script.Parent.Scenery)
local remotes=shared:WaitForChild('Remotes')
local Command=remotes:WaitForChild('Command');local Snapshot=remotes:WaitForChild('Snapshot');local Notice=remotes:WaitForChild('Notice')
local player=Players.LocalPlayer
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All,false) end)
local gui=Instance.new('ScreenGui');gui.Name='PixelAquarium';gui.ResetOnSpawn=false;gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets;gui.ZIndexBehavior=Enum.ZIndexBehavior.Global;gui.Parent=player:WaitForChild('PlayerGui')
local base=U.frame(gui,0,0,960,540,U.colors.ink,1);base.Size=UDim2.fromScale(1,1)
local view=U.frame(base,12,76,936,360,'0b242a',1);view.ClipsDescendants=true
local canvas=U.frame(view,0,0,960,540,U.colors.ink,1)
canvas.Name='AquariumWorld'
local worldScale=Instance.new('UIScale');worldScale.Parent=canvas
local header=U.frame(base,0,0,960,76,U.colors.ink,21)
local brand=U.text(header,'PIXEL AQUARIUM',18,8,300,28,22,nil,23)
local subtitle=U.text(header,'A LITTLE WORLD TO LOVE',19,37,290,22,10,U.colors.muted,23)
local money=U.text(header,'…',330,12,210,24,18,U.colors.gold,23)
local tankTitle=U.text(header,'',330,39,420,22,12,U.colors.muted,23)
local status=U.text(base,'Connecting…',18,450,800,32,13,U.colors.muted,25)
local panel=U.frame(base,528,82,408,410,U.colors.panel,30);panel.Visible=false
local panelTitle=U.text(panel,'',16,8,320,40,20,nil,32)
local content=Instance.new('ScrollingFrame');content.BackgroundTransparency=1;content.BorderSizePixel=0;content.ScrollBarThickness=4;content.ScrollingDirection=Enum.ScrollingDirection.Y;content.ZIndex=31;content.Parent=panel
local bar=Instance.new('ScrollingFrame');bar.BackgroundColor3=Color3.fromHex('e8e4d3');bar.BorderSizePixel=0;bar.ScrollBarThickness=3;bar.ScrollingDirection=Enum.ScrollingDirection.X;bar.ZIndex=25;bar.Parent=base
local profile,active,latest,page,scene,sceneKey,placement=nil,nil,nil,nil,nil,nil,nil
local selectedId=nil;local tool='inspect';local ghost=nil;local dragging=nil;local hoverTime=0
local ko=false;local reduced=false;local seq=0;local views={};local pellets={};local eggViews={};local noticeUntil=0;local selection=1;local category='Species';local metrics=nil;local render,fit,place,clearPlacement,setPreview
local function T(en,kr) return ko and kr or en end
local function name(d) return ko and d.ko or d.name end
local function current() return profile and W.tank(profile,active) end
local function send(a)
 if not profile then return end
 seq=seq+1;a.seq=seq;a.tank=a.tank or active;Command:FireServer(a)
end
local function close() page=nil;panel.Visible=false;if fit then fit() end end
local function open(p) if clearPlacement then clearPlacement() end;tool='inspect';page=p;panel.Visible=true;fit();render() end
U.button(panel,'×',350,6,44,close)
local lang=U.button(header,'한국어',866,12,76,function() ko=not ko;send({kind='preference',key='language',value=ko and 'ko' or 'en'});if page then render() end end)
local function cycle(d)
 if not profile then return end
 local i=1;for j,t in ipairs(profile.tanks) do if t.id==active then i=j end end
 i=((i-1+d)%#profile.tanks)+1;send({kind='select',tank=profile.tanks[i].id})
end
local previous=U.button(header,'‹',760,12,44,function() cycle(-1) end)
local nextTank=U.button(header,'›',810,12,44,function() cycle(1) end)
local navigation={}
for i,tab in ipairs({{'feed','Snack','간식'},{'stock','Friends','친구들'},{'plants','Decorate','꾸미기'},{'shop','Shop','상점'},{'care','Care','돌보기'},{'more','More','더 보기'}}) do
 local item=tab
 local b=U.button(bar,item[2],10+(i-1)*106,8,98,function()
  if item[1]=='feed' then
   if clearPlacement then clearPlacement() end;close();tool='feed';noticeUntil=os.clock()+120
   status.Text=T('Tap the water to drop a snack · 2 Coins','간식을 떨어뜨릴 곳을 눌러주세요 · 2 Coins')
  elseif page==item[1] then close() else open(item[1]) end
 end,48)
 navigation[i]={button=b,en=item[2],ko=item[3],page=item[1]}
end
local editBar=U.frame(base,0,450,960,76,U.colors.panel,40);editBar.Visible=false
local editName=U.text(editBar,'',12,4,300,26,14,nil,42)
local confirm
confirm=U.button(editBar,'Place here',12,32,160,function()
 if not placement or placement.pending or not placement.valid then return end
 placement.pending=true;placement.pendingAt=os.clock()
 send({kind=placement.kind,item=placement.item,id=placement.id,x=placement.x,y=placement.y})
 confirm.Text=T('Placing…','놓는 중…')
end)
local cancel=U.button(editBar,'Cancel',184,32,120,function() if clearPlacement then clearPlacement() end end)
confirm.ZIndex=45;cancel.ZIndex=45
local selectionBox=Pixel.rect(canvas,0,0,80,80,'ffffff',22,1);selectionBox.Visible=false
local borders={}
for i=1,4 do borders[i]=Pixel.rect(selectionBox,0,0,2,2,'f8da8e',22) end
local function outline(x,y,w,h,color)
 selectionBox.Visible=true;selectionBox.Position=UDim2.fromOffset(x-w/2-4,y-h-4);selectionBox.Size=UDim2.fromOffset(w+8,h+8)
 borders[1].Size=UDim2.fromOffset(w+8,2);borders[2].Position=UDim2.fromOffset(0,h+6);borders[2].Size=UDim2.fromOffset(w+8,2)
 borders[3].Size=UDim2.fromOffset(2,h+8);borders[4].Position=UDim2.fromOffset(w+6,0);borders[4].Size=UDim2.fromOffset(2,h+8)
 for _,b in ipairs(borders) do b.BackgroundColor3=Color3.fromHex(color or 'f8da8e') end
end
fit=function()
 local size=base.AbsoluteSize;if size.X<=0 or size.Y<=0 then return end
 metrics=Layout.measure(size.X,size.Y,panel.Visible)
 header.Size=UDim2.fromOffset(size.X,metrics.header)
 view.Position=UDim2.fromOffset(12,metrics.header)
 view.Size=UDim2.fromOffset(metrics.viewWidth,metrics.viewHeight)
 worldScale.Scale=metrics.zoom;canvas.Position=UDim2.fromOffset(metrics.worldX,metrics.worldY)
 bar.Position=UDim2.fromOffset(0,size.Y-metrics.bottom);bar.Size=UDim2.fromOffset(size.X,metrics.bottom)
 bar.CanvasSize=UDim2.fromOffset(0,0)
 for i,n in ipairs(navigation) do
  local columns=metrics.compact and 3 or 6;local w=(size.X-16-(columns-1)*8)/columns
  n.button.Position=UDim2.fromOffset(8+((i-1)%columns)*(w+8),8+math.floor((i-1)/columns)*56)
  n.button.Size=UDim2.fromOffset(w,48)
 end
 editBar.Position=UDim2.fromOffset(0,size.Y-metrics.bottom);editBar.Size=UDim2.fromOffset(size.X,metrics.bottom)
 editName.Size=UDim2.fromOffset(size.X-24,28)
 confirm.Position=UDim2.fromOffset(12,metrics.compact and 58 or 30);confirm.Size=UDim2.fromOffset((size.X-36)/2,44)
 cancel.Position=UDim2.fromOffset(24+(size.X-36)/2,metrics.compact and 58 or 30);cancel.Size=UDim2.fromOffset((size.X-36)/2,44)
 status.Position=UDim2.fromOffset(18,size.Y-metrics.bottom-39);status.Size=UDim2.fromOffset(size.X-36,36)
 panel.Position=UDim2.fromOffset(size.X-metrics.panelWidth-12,metrics.header)
 panel.Size=UDim2.fromOffset(metrics.panelWidth,math.max(100,size.Y-metrics.header-metrics.bottom-8))
 panelTitle.Size=UDim2.fromOffset(metrics.panelWidth-76,44)
 for _,child in ipairs(panel:GetChildren()) do if child:IsA('TextButton') then child.Position=UDim2.fromOffset(metrics.panelWidth-52,6) end end
 content.Position=UDim2.fromOffset(12,58);content.Size=UDim2.new(1,-24,1,-70)
 if metrics.compact then
  brand.TextSize=size.X<360 and 14 or 18;brand.Size=UDim2.fromOffset(size.X-180,26)
  subtitle.Visible=false;money.Position=UDim2.fromOffset(18,39);money.Size=UDim2.fromOffset(size.X-180,22)
  tankTitle.Position=UDim2.fromOffset(18,66);tankTitle.Size=UDim2.fromOffset(size.X-36,24)
  previous.Position=UDim2.fromOffset(size.X-150,8);nextTank.Position=UDim2.fromOffset(size.X-100,8)
  lang.Position=UDim2.fromOffset(size.X-50,8);lang.Size=UDim2.fromOffset(44,44)
 else
  brand.TextSize=22;brand.Size=UDim2.fromOffset(300,28);subtitle.Visible=true
  money.Position=UDim2.fromOffset(330,12);money.Size=UDim2.fromOffset(210,24)
  tankTitle.Position=UDim2.fromOffset(330,39);tankTitle.Size=UDim2.fromOffset(size.X-500,22)
  previous.Position=UDim2.fromOffset(size.X-194,12);nextTank.Position=UDim2.fromOffset(size.X-144,12)
  lang.Position=UDim2.fromOffset(size.X-94,12);lang.Size=UDim2.fromOffset(76,44)
 end
end
base:GetPropertyChangedSignal('AbsoluteSize'):Connect(function() fit();if page then render() end end)
local function chooseTarget()
 local list={};for _,t in ipairs(profile.tanks) do if t.id~=active then table.insert(list,t) end end
 if #list==0 then return nil end
 selection=((selection-1)%#list)+1;return list[selection]
end
clearPlacement=function()
 placement=nil;tool='inspect';editBar.Visible=false;bar.Visible=true;selectionBox.Visible=false
 if ghost then ghost.root:Destroy();ghost=nil end
 noticeUntil=0
end
setPreview=function(x,y)
 if not placement or placement.pending then return end
 local t=current();local nx,ny=math.clamp(x/960,.04,.96),math.clamp((y-50)/440,.25,.9)
 local valid=x>=36 and x<=924 and y>=76 and y<=470
 local hint=valid and T('Move the picture, then confirm · No cost until placed','그림을 옮긴 뒤 놓기를 눌러주세요 · 확정 전에는 비용이 들지 않아요') or T('Keep it inside the water','수조 안쪽에 놓아주세요')
 if placement.category=='Plants' then
  local def=C.Plants[placement.visualId]
  if not def.attach then ny=.9;y=459
  else
   local near=false
   for _,o in ipairs(t.decor) do
    if (o.kind=='wood' or o.kind=='seiryu' or o.kind=='lava' or o.kind=='dragon') and (nx-o.x)^2+(ny-o.y)^2<.20^2 then near=true end
   end
   valid=valid and near
   if not near then hint=T('This plant grows on wood or stone · move it closer','유목이나 돌에 붙는 수초예요 · 가까이 옮겨주세요') end
  end
 end
 if placement.kind=='plant' or placement.kind=='decorate' then
  local cost=C[placement.category][placement.visualId].price
  local room=#(placement.category=='Plants' and t.plants or t.decor)<24
  valid=valid and profile.coins>=cost and room
  if profile.coins<cost then hint=T('Not enough Coins for this item','이 아이템을 사기에는 Coins가 부족해요') elseif not room then hint=T('This tank has no more decoration slots','이 수조에 더 놓을 자리가 없어요') end
 end
 if placement.kind=='propagate' and placement.id then
  for _,p in ipairs(t.plants) do if p.id==placement.id and p.growth<1.1 then valid=false;hint=T('Let this plant grow to 110% before dividing','110%까지 자라면 나눌 수 있어요') end end
 end
 status.Text=hint;noticeUntil=os.clock()+120
 placement.x=nx;placement.y=ny;placement.valid=valid
 local displayY=placement.category=='Plants' and not C.Plants[placement.visualId].attach and 459 or ny*440+50
 ghost.root.Position=UDim2.fromOffset(nx*960,displayY)
 outline(nx*960,displayY,ghost.width,ghost.height,valid and 'bce3aa' or 'ed9994')
 confirm.Text=valid and T('Place here','여기에 놓기') or T('Choose another spot','다른 위치를 골라주세요')
 confirm.BackgroundColor3=Color3.fromHex(valid and 'b5d7a3' or 'e4cbc0')
end
place=function(kind,item,id)
 clearPlacement();local cat=kind=='decorate' and 'Decor' or 'Plants';local visual=item;local object=nil
 if id then
  for _,list in ipairs({current().plants,current().decor}) do for _,o in ipairs(list) do if o.id==id then object=o;visual=o.kind;cat=list==current().plants and 'Plants' or 'Decor' end end end
 end
 if not visual then return end
 placement={kind=kind,item=item,id=id,category=cat,visualId=visual,valid=false}
 close();tool='place';bar.Visible=false;editBar.Visible=true
 local size=cat=='Plants' and ((visual=='vallis' or visual=='rotala') and 2 or 1.25) or (visual=='wood' and 2.3 or 1.7)
 ghost=Art.make(canvas,cat,visual,size,21);ghost.root.AnchorPoint=Vector2.new(.5,1)
 editName.Text=name(C[cat][visual])..T(' · Preview only',' · 아직 놓지 않았어요')
 cancel.Text=T('Cancel','취소')
 setPreview(object and object.x*960 or 480,object and object.y*440+50 or 445)
 noticeUntil=os.clock()+120
end
local function thumbnail(parent,cat,id,x,y,size)
 local frame=U.frame(parent,x,y,size,size,'e3ead4',32)
 if cat=='Species' then
  local fish=Pixel.sprite(frame,id,size/38);fish.root.Position=UDim2.fromOffset(size/2,size/2);Pixel.pose(fish,1,0,1)
  for _,node in ipairs(fish.root:GetChildren()) do if node:IsA('Frame') then node.ZIndex=34 end end
 else
  local icon=Art.make(frame,cat,id,size/84,34);icon.root.Position=UDim2.fromOffset((size-icon.width)/2,0)
 end
 return frame
end
render=function()
 for _,child in ipairs(content:GetChildren()) do child:Destroy() end
 local tank=current();if not tank or not metrics then return end
 local width=metrics.panelWidth-30;local y=0
 local function card(height)
  local f=U.frame(content,0,y,width,height,U.colors.card,31);y=y+height+10;return f
 end
 local function note(text,height)
  local f=card(height or 66);U.text(f,text,12,8,width-24,(height or 66)-16,13,U.colors.muted);return f
 end
 local function action(text,callback)
  local f=card(56);return U.button(f,text,6,6,width-12,callback)
 end
 local function target()
  local dest=chooseTarget()
  action(T('Destination: ','이동 대상: ')..(dest and dest.id or T('create another tank','다른 수조 필요')),function() selection=selection+1;render() end)
 end
 panelTitle.Text=({shop=T('Collection','상점'),space=T('Your floor plan','수조 배치'),water=T('Water details','자세한 수질'),care=T('A little care','오늘의 돌보기'),more=T('More things to do','더 할 수 있는 것'),stock=T('Little friends','우리 친구들'),plants=T('Make it yours','내 취향으로 꾸미기'),gear=T('Equipment','장비'),research=T('Research','연구'),breed=T('Breeding journal','브리딩'),settings=T('Settings','설정'),premium=T('Premium','프리미엄')})[page] or T('Specimen','개체 정보')
 if page=='more' then
  for _,tab in ipairs({{'space','Arrange tanks','수조 배치'},{'breed','Breeding journal','브리딩 일지'},{'gear','Equipment & research','장비와 연구'},{'settings','Settings','설정'},{'premium','Premium','프리미엄'}}) do
   action(T(tab[2],tab[3]),function() open(tab[1]) end)
  end
 elseif page=='care' then
  local plan=E.plan(profile,tank)
  note(T(plan.title[1],plan.title[2]),76)
  for _,v in ipairs({{T('Water','물 상태'),plan.water=='good' and T('Looking good','좋아요') or T('Needs a water change','환수해 주세요')},{T('Appetite','배고픔'),plan.satiety>.7 and T('Tummies are full','배가 든든해요') or plan.satiety>.4 and T('A snack later','조금 뒤에 간식') or T('Snack time','간식 시간이에요')},{T('Friends','친구들'),plan.health>70 and T('Feeling comfortable','편안해요') or T('Need some gentle care','조금 더 돌봐주세요')}}) do
   note(v[1]..' · '..v[2],60)
  end
  if plan.action then action(T('Help now','지금 돌보기')..' · '..plan.cost..' Coins',function() local a=W.copy(plan.action);send(a) end) end
  local goal=E.goal(profile)
  action(T(goal.en,goal.ko),function() if goal.page=='feed' then close();tool='feed';noticeUntil=0 else if goal.category then category=goal.category end;open(goal.page) end end)
  action(T('Advanced water details','자세한 수질 보기'),function() open('water') end)
 elseif page=='shop' then
  local categories={'Species','Plants','Equipment','Substrates','Decor'}
  local c=card(112)
  for i,key in ipairs(categories) do
   local item=key;local labels={Species=T('Fish & shrimp','물고기·새우'),Plants=T('Plants','수초'),Equipment=T('Tools','도구'),Substrates=T('Sand','바닥재'),Decor=T('Decor','장식')}
   local w=(width-24)/3
   local b=U.button(c,labels[key],6+((i-1)%3)*(w+6),6+math.floor((i-1)/3)*52,w,function() category=item;render() end)
   if key==category then b.BackgroundColor3=Color3.fromHex('94c49e') end
  end
  for _,id in ipairs(C.Order[category]) do
   local def=C[category][id];local box=card(164)
   thumbnail(box,category,id,10,10,82)
   U.text(box,name(def),104,8,width-114,34,17)
   local detail=category=='Plants' and E.Plants[id][ko and 2 or 1] or category=='Species' and (def.behavior=='graze' and T('A tiny bottom explorer','바닥을 탐험하는 작은 친구') or def.behavior=='school' and T('Happiest with a group','친구들과 함께 있으면 좋아요') or T('A new little companion','새로운 작은 친구')) or category=='Equipment' and string.format('%d L · %d W',def.capacity,def.power) or T('Make your aquarium feel like home','수족관을 내 취향으로 꾸며요')
   U.text(box,detail,104,44,width-114,48,12,U.colors.muted)
   if category=='Plants' then U.text(box,E.Plants[id][ko and 4 or 3],12,96,width-24,24,12,U.colors.muted) end
   U.button(box,(category=='Plants' or category=='Decor') and T('Try it in the tank','수조에 미리 놓아보기')..' · '..def.price..' Coins' or (category=='Species' and T('Welcome home','데려오기') or T('Buy & install','구매·설치'))..' · '..def.price..' Coins',12,116,width-24,function()
    if category=='Plants' then place('plant',id) elseif category=='Decor' then place('decorate',id)
    else send({kind=category=='Species' and 'buyFish' or category=='Equipment' and 'buyEquipment' or 'substrate',item=id}) end
   end)
  end
 elseif page=='water' then
  local w=tank.water
  for _,v in ipairs({{'°C',w.temp},{'pH',w.ph},{'GH',w.gh},{'KH',w.kh},{'NH₃ / NH₄',w.ammonia},{'NO₂',w.nitrite},{'NO₃',w.nitrate},{'O₂',w.oxygen},{'TDS',w.tds},{T('Bacteria A %','박테리아 A %'),w.bacteriaA*100},{T('Bacteria B %','박테리아 B %'),w.bacteriaB*100},{T('Green spot %','녹점이끼 %'),w.greenSpot*100},{T('Filament %','실이끼 %'),w.filament*100},{T('Diatom %','규조 %'),w.diatom*100},{T('Turbidity %','탁도 %'),w.turbidity*100},{T('Bio load','생물 부하'),w.load}}) do
   local f=card(48);U.text(f,v[1],12,6,width*.58,36,14);U.text(f,string.format('%.2f',v[2]),width*.64,6,width*.3,36,18,U.colors.mint)
  end
  action(T('Change 25% · 12 Coins','25% 환수 · 12 Coins'),function() send({kind='waterChange',ratio=.25}) end)
  action(T('Change 50% · 12 Coins','50% 환수 · 12 Coins'),function() send({kind='waterChange',ratio=.5}) end)
  action(T('Scrape algae · 5 Coins','이끼 청소 · 5 Coins'),function() send({kind='clean'}) end)
  note(T('Game approximation, not a real water-quality predictor. Fresh water: 23°C / pH 7.2 / GH 8 / KH 4.','실제 수질 예측 도구가 아닌 게임 근사 모델. 새 물: 23°C / pH 7.2 / GH 8 / KH 4.'),92)
 elseif page=='space' then
  note(string.format(T('%d / %d cells occupied · 1 cell = 30×30 cm','점유 %d / %d칸 · 1칸 = 30×30cm'),W.occupied(profile),profile.plotWidth*5))
  local cell=(width-16)/profile.plotWidth;local f=card(5*cell+16)
  for yy=0,4 do for xx=0,profile.plotWidth-1 do
   local owner=nil;for _,t in ipairs(profile.tanks) do if xx>=t.x and xx<t.x+t.w and yy>=t.y and yy<t.y+t.h then owner=t.id end end
   local tile=U.frame(f,8+xx*cell,8+yy*cell,cell-2,cell-2,owner==active and '8ba976' or owner and '3e6865' or '0c262c',32)
   if owner and cell>=26 then U.text(tile,owner,0,0,cell-2,cell-2,10) end
  end end
  f=card(178);local half=(width-36)/2
  local x=U.field(f,T('Column','열'),tank.x+1,12,8,half);local yy=U.field(f,T('Row','행'),tank.y+1,24+half,8,half)
  local ww=U.field(f,T('Width','가로 칸'),tank.w,12,94,half);local hh=U.field(f,T('Depth','세로 칸'),tank.h,24+half,94,half)
  local function rect(kind) send({kind=kind,x=(tonumber(x.Text) or -99)-1,y=(tonumber(yy.Text) or -99)-1,w=tonumber(ww.Text),h=tonumber(hh.Text)}) end
  action(T('Create tank','수조 생성'),function() rect('create') end)
  action(T('Move / resize current tank','현재 수조 이동·크기 변경'),function() rect('resize') end)
  target();action(T('Safely transfer & demolish','안전 이전 후 철거'),function() local d=chooseTarget();send({kind='demolish',target=d and d.id}) end)
  note(T('Build 100 + 15 Coins/cell. Fixed height 30cm, 10% displacement. Occupied tanks need a destination.','설치 100 + 칸당 15 Coins. 높이 30cm, 여유 공간 10%. 생물이 있으면 이전 대상이 필요합니다.'),100)
 elseif page=='stock' or page=='breed' then
  target()
  if page=='breed' then action(tank.breeding and T('Breeding ON · tap to pause','번식 켜짐 · 눌러서 정지') or T('Breeding OFF · tap to enable','번식 꺼짐 · 눌러서 시작'),function() send({kind='breeding',value=not tank.breeding}) end) end
  if page=='breed' then
   for _,egg in ipairs(profile.clutches or {}) do if egg.tank==active then
    note(string.format(T('%s eggs · %d remaining\nIncubation %.1f h · %s × %s','%s 알 · %d개\n부화까지 %.1f시간 · %s × %s'),name(C.Species[egg.species]),egg.count,egg.remaining,egg.mother.id,egg.father.id),90)
   end end
  end
  for _,f in ipairs(profile.creatures) do if f.tank==active or f.recovery then
   local box=card(page=="breed" and 274 or 218)
   thumbnail(box,'Species',f.species,10,8,60)
   U.text(box,E.nickname(f,ko,name(C.Species[f.species])),82,8,width-94,30,17)
   U.text(box,f.recovery and T('Resting in recovery','회복실에서 쉬고 있어요') or f.satiety<.4 and T('Hoping for a snack','간식을 기다리고 있어요') or T('Feeling at home','편안하게 지내고 있어요'),82,40,width-94,36,12,U.colors.muted)
   U.text(box,string.format(T('Grade %d · Gen %d · Brood %.1fh','등급 %d · %d세대 · 부화까지 %.1f시간'),f.grade,f.generation,f.brood),12,80,width-24,26,12,U.colors.gold)
   if f.recovery then U.button(box,T('Recover here','현재 수조로 회복'),12,114,width-24,function() send({kind='recover',id=f.id}) end)
   else
    U.button(box,T('Move','이동'),12,114,(width-32)/2,function() local d=chooseTarget();send({kind='transfer',id=f.id,target=d and d.id}) end)
    U.button(box,T('Sell','판매'),20+(width-32)/2,114,(width-32)/2,function() open('sell:'..f.id) end)
   end
   if page=='breed' then U.button(box,f.selected==false and T('Excluded · enable breeder','번식 제외 · 선택하기') or T('Selected breeder · exclude','번식 선택됨 · 제외하기'),12,220,width-24,function() send({kind='selectBreeder',id=f.id,value=f.selected==false}) end) end
   local more=U.button(box,T('Details / lineage','상세·혈통'),12,168,width-24,function() open('detail:'..f.id) end,44);more.TextSize=13
  end end
 elseif page:sub(1,7)=='detail:' or page:sub(1,5)=='sell:' then
  local selling=page:sub(1,5)=='sell:';local id=page:sub(selling and 6 or 8);local f=nil
  for _,a in ipairs(profile.creatures) do if a.id==id then f=a end end
  if f then
   local d=C.Species[f.species]
   local portrait=card(112);thumbnail(portrait,'Species',f.species,10,8,96);U.text(portrait,E.nickname(f,ko,name(d)),118,12,width-130,42,20);U.text(portrait,name(d),118,60,width-130,34,12,U.colors.muted)
   note(string.format(T('Bond · %d / 100 · grows when they eat','친밀도 · %d / 100 · 먹이를 먹으면 자라요'),f.affection or 0),54)
   action(T('Choose a nickname','애칭 지어주기'),function() open('name:'..f.id) end)
   note(string.format(T('%.1f cm adult · %s\n%s · %s\nAge %.1f / %.0f h','성체 %.1fcm · %s\n%s · %s\n성장 %.1f / %.0f시간'),d.adultCm,d.diet,d.behavior,d.breeding,f.age,d.matureHours),116)
   note(string.format('%.0f–%.0f°C · pH %.1f–%.1f\nGH %.0f–%.0f · KH %.0f–%.0f',d.temp[1],d.temp[2],d.ph[1],d.ph[2],d.gh[1],d.gh[2],d.kh[1],d.kh[2]),76)
   note(string.format(T('Grade %d · Pattern %d · Color %.0f%%\nGeneration %d · Parents: %s','등급 %d · 패턴 %d · 발색 %.0f%%\n%d세대 · 부모: %s'),f.grade,f.pattern,f.color*100,f.generation,table.concat(f.lineage,', ')),92)
   if selling then action(T('Confirm sale for Coins','Coins 판매 확정'),function() send({kind='sellFish',id=f.id});open('stock') end) end
   note(T('Care bands and inheritance are game models, not husbandry or genetic predictions.','사육 범위와 유전은 게임 모델이며 실제 사육·유전 예측이 아닙니다.'),84)
  end
  action(T('Back to livestock','생물 목록으로'),function() open('stock') end)
 elseif page:sub(1,5)=='name:' then
  local id=page:sub(6)
  note(T('Pick a little name · Your first naming earns 25 Coins','작은 친구의 애칭을 골라요 · 첫 이름 짓기 +25 Coins'),78)
  for i,n in ipairs(E.Names) do action(T(n[1],n[2]),function() send({kind='nickname',id=id,value=i});open('detail:'..id) end) end
 elseif page=='plants' then
  note(T('Pick by picture — or tap a plant in your tank. Drag it, then choose Place here.','그림으로 고르거나 수조 속 수초를 눌러보세요. 옮긴 뒤 놓기를 누르면 돼요.'),84)
  for _,spec in ipairs({{tank.plants,'Plants'},{tank.decor,'Decor'}}) do
   for _,o in ipairs(spec[1]) do
    local cat=spec[2];local box=card(148)
    thumbnail(box,cat,o.kind,10,8,88)
    U.text(box,name(C[cat][o.kind]),110,8,width-120,36,17)
    U.text(box,cat=='Plants' and E.Plants[o.kind][ko and 2 or 1] or T('Hardscape','장식물'),110,48,width-120,44,12,U.colors.muted)
    U.button(box,T('Find / move this one',cat=='Plants' and '이 수초 찾기·옮기기' or '이 장식 찾기·옮기기'),10,100,width-20,function() selectedId=o.id;open('object:'..o.id) end)
   end
  end
  action(T('Add a new plant','새 수초 고르기'),function() category='Plants';open('shop') end)
  action(T('Add a decoration','새 장식 고르기'),function() category='Decor';open('shop') end)
 elseif page:sub(1,7)=='object:' then
  local id=page:sub(8);local object=nil;local cat=nil
  for _,spec in ipairs({{tank.plants,'Plants'},{tank.decor,'Decor'}}) do for _,o in ipairs(spec[1]) do if o.id==id then object=o;cat=spec[2] end end end
  if object then
   selectedId=id
   local box=card(162);thumbnail(box,cat,object.kind,(width-144)/2,8,144)
   note(name(C[cat][object.kind])..(cat=='Plants' and '\n'..E.Plants[object.kind][ko and 4 or 3] or ''),72)
   action(T('Show me in the tank','수조에서 어디 있는지 보기'),function() close();noticeUntil=0 end)
   action(T('Move this one','이 아이 옮기기'),function() place('moveObject',nil,id) end)
   if cat=='Plants' then
    note(string.format(T('Growth %d%% · Trim or divide at 110%%','성장 %d%% · 110%%가 되면 다듬거나 나눌 수 있어요'),math.floor(object.growth*100)),70)
    action(T('Trim and sell cuttings','다듬고 잘라낸 수초 팔기'),function() send({kind='trim',id=id}) end)
    action(T('Make another little plant','나눠서 새 수초 만들기'),function() place('propagate',nil,id) end)
   end
  end
 elseif page=='research' then
  note(T('Permanent Coins upgrades. Max level 3. Purchased equipment and safe water still matter.','Coins 영구 연구. 최대 3단계. 장비 설치와 안정된 수질은 여전히 필요합니다.'),94)
  for _,spec in ipairs({{'filtration','Filter capacity +10% / level','단계별 여과 용량 +10%'},{'plants','Plant growth +10% / level','단계별 수초 성장 +10%'},{'breeding','Incubation speed +5% / level','단계별 부화 속도 +5%'}}) do
   local level=(profile.research or {})[spec[1]] or 0
   note(T(spec[2],spec[3])..' · '..level..'/3')
   if level<3 then action(string.format('%d Coins',200*(level+1)^2),function() send({kind='research',item=spec[1]}) end) end
  end
 elseif page=='gear' then
  action(T('Research upgrades','연구 업그레이드'),function() open('research') end)
  for _,slot in ipairs({'filter','heater','fan','light','co2','air','feeder','test','scraper','siphon'}) do
   local id=tank.equipment[slot];local d=id and C.Equipment[id]
   note(slot..' · '..(d and name(d) or T('not installed','미설치'))..(d and string.format('\n%d L / %d Lh / %d W',d.capacity,d.flow,d.power) or ''),76)
  end
  local f=card(130);local temp=U.field(f,T('Target °C','목표 수온 °C'),tank.setTemp,12,8,width-24)
  U.button(f,T('Set heater','히터 설정'),12,80,width-24,function() send({kind='temperature',value=tonumber(temp.Text)}) end)
  f=card(130);local light=U.field(f,T('Light 0–100%','조명 0–100%'),math.floor(tank.light*100),12,8,width-24)
  U.button(f,T('Set light','조명 설정'),12,80,width-24,function() send({kind='light',value=(tonumber(light.Text) or -100)/100}) end)
  action(T('Equipment shop','장비 상점'),function() category='Equipment';open('shop') end)
 elseif page=='settings' then
  action(profile.preferences.gentle~=false and T('Gentle care: ON · change to Classic','쉬운 돌보기: 켜짐 · 일반으로 변경') or T('Classic care · enable Gentle','일반 돌보기 · 쉬운 모드 켜기'),function() send({kind='preference',key='gentle',value=profile.preferences.gentle==false}) end)
  note(T('Gentle care slows health loss from mistakes by 65%. Water quality and breeding still matter.','쉬운 모드에서는 관리 실수로 건강이 줄어드는 속도가 65% 느려요. 수질과 번식 조건은 그대로예요.'),96)
  note(T('Storage: ','저장: ')..tostring(latest and latest.save)..'\nv0.5 · '..T('Studio resets on Stop','Studio는 정지하면 초기화'),84)
  action(T('Save now','지금 저장'),function() send({kind='save'}) end)
  action(reduced and T('Enable ambient animation','환경 애니메이션 켜기') or T('Reduce ambient animation','환경 애니메이션 줄이기'),function() send({kind='preference',key='motion',value=reduced}) end)
  note(T('Online 60×. Offline capped at 8 real hours → 2 game hours. No offline deaths.','접속 중 60배속. 오프라인 현실 8시간 → 게임 2시간 한도. 오프라인 사망 없음.'),100)
  if profile.offlineSummary then note(string.format(T('Offline catch-up: %.1f game minutes','오프라인 정산: 게임 %.1f분'),profile.offlineSummary.gameSeconds/60)) end
 elseif page=='premium' then
  note(T('Not on sale. Fixed premium livestock and permanent space expansion are planned.','아직 판매하지 않습니다. 고정 상품 생물과 영구 공간 확장을 준비 중입니다.'),100)
  note(T('No paid random draws. Paid animals use a recovery sanctuary. Products and prices require owner approval and purchase QA.','유료 확률형 뽑기 없음. 유료 생물은 회복 보관소로 보호합니다. 상품과 가격은 오너 승인·결제 검증이 필요합니다.'),140)
 end
 content.CanvasSize=UDim2.fromOffset(0,y)
end
local function pickObject(x,y)
 local best=nil;local distance=math.huge
 for _,o in ipairs(scene and scene.objects or {}) do
  if x>=o.x-o.art.width/2 and x<=o.x+o.art.width/2 and y>=o.y-o.art.height and y<=o.y then
   local d=(x-o.x)^2+(y-(o.y-o.art.height*.5))^2
   if d<distance then best=o;distance=d end
  end
 end
 return best
end
local function pointer(input)
 return Layout.toWorld(input.Position.X,input.Position.Y,canvas.AbsolutePosition.X,canvas.AbsolutePosition.Y,worldScale.Scale)
end
local catcher=Instance.new('TextButton');catcher.Name='AquariumTouch';catcher.Text='';catcher.BackgroundTransparency=1;catcher.Size=UDim2.fromScale(1,1);catcher.ZIndex=20;catcher.Parent=view
catcher.Activated:Connect(function(input)
 if not profile or (panel.Visible and metrics.compact) then return end
 local x,y=480,250;if input then x,y=pointer(input) end
 if placement then setPreview(x,y);return end
 if x<36 or x>924 or y<76 or y>470 then return end
 if tool=='feed' then send({kind='feed',x=x});return end
 local closest=nil;local distance=(24/math.max(.5,worldScale.Scale))^2
 for id,v in pairs(views) do local d=(x-v.x)^2+(y-v.y)^2;if d<distance then closest=id;distance=d end end
 if closest then selectedId=nil;open('detail:'..closest);return end
 local o=pickObject(x,y)
 if o then selectedId=o.id;open('object:'..o.id) else selectedId=nil;selectionBox.Visible=false;close() end
end)
catcher.InputBegan:Connect(function(input)
 if placement or tool~='inspect' or not profile then return end
 if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
 local x,y=pointer(input);local o=pickObject(x,y)
 if o then dragging={id=o.id,x=input.Position.X,y=input.Position.Y} end
end)
Input.InputChanged:Connect(function(input)
 if input.UserInputType~=Enum.UserInputType.MouseMovement and input.UserInputType~=Enum.UserInputType.Touch then return end
 if dragging and not placement and (input.Position.X-dragging.x)^2+(input.Position.Y-dragging.y)^2>64 then place('moveObject',nil,dragging.id) end
 if placement then local x,y=pointer(input);if x>=0 and x<=960 and y>=76 and y<=490 then setPreview(x,y) end end
end)
Input.InputEnded:Connect(function(input)
 if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then dragging=nil end
end)
Input.InputBegan:Connect(function(input,processed)
 if input.KeyCode==Enum.KeyCode.Escape then close();clearPlacement();selectedId=nil end
 if not processed and input.KeyCode==Enum.KeyCode.F then clearPlacement();close();tool='feed';noticeUntil=0 end
end)
local reasons={coins={'Not enough Coins','Coins 부족'},space={'Tank overlap or outside the plot','수조 겹침 또는 공간 초과'},capacity={'Insufficient safe capacity','안전 수용량 부족'},compatibility={'Incompatible inhabitants','합사 불가'},cooldown={'Please wait before feeding again','다음 급이까지 기다려 주세요'},growth={'Requires 110% plant growth','수초 성장 110% 필요'},protected={'Paid livestock cannot be sold','유료 생물은 판매할 수 없음'},attach={'Place wood or stone first','먼저 유목·돌을 배치하세요'},transfer={'Choose a destination tank with space','여유 있는 이전 수조를 선택하세요'},lastTank={'Keep at least one tank','수조를 하나 이상 유지하세요'},owned={'Already installed','이미 설치됨'},tool={'Buy a scraper first','스크래퍼 구매 필요'},saving={'Saving; please wait','저장 중입니다'},save_failed={'Save failed; retrying safely','저장 실패·안전하게 재시도 중'},invalid={'Check the entered values','입력값을 확인하세요'},fed={'Food added — watch the inhabitants','먹이를 주었습니다. 생물을 관찰하세요'}}
Notice.OnClientEvent:Connect(function(ok,reason)
 if placement and placement.pending then
  if ok then clearPlacement() else placement.pending=false;confirm.Text=T('Try another spot','다른 위치에 놓기') end
 end
 local m=reasons[reason];status.Text=m and T(m[1],m[2]) or ok and T('Aquarium updated','수족관을 갱신했습니다') or tostring(reason)
 noticeUntil=os.clock()+4;status.Visible=true;status.BackgroundTransparency=0;status.BackgroundColor3=Color3.fromHex(U.colors.ink);status.ZIndex=45
end)
Snapshot.OnClientEvent:Connect(function(data)
 local switched=active~=data.active;if switched and clearPlacement then clearPlacement();selectedId=nil end;active=data.active;latest=data;seq=math.max(seq,data.seq or 0)
 if data.profile then
  profile=data.profile;ko=profile.preferences.language=='ko';reduced=profile.preferences.motion==false
  local tank=current();local key=tank.id..tank.substrate..HTTP:JSONEncode(tank.decor)..HTTP:JSONEncode(tank.equipment)
  for _,p in ipairs(tank.plants) do key=key..p.id..p.kind..p.x..p.y..math.floor(p.growth*8) end
  if key~=sceneKey then if scene then scene.root:Destroy() end;scene=Scenery.build(canvas,tank);sceneKey=key end
  Scenery.water(scene,tank)
  for _,egg in ipairs(eggViews) do egg:Destroy() end;eggViews={}
  local index=0
  for _,clutch in ipairs(profile.clutches or {}) do if clutch.tank==active then
   index=index+1
   for i=1,clutch.count do
    local egg=Pixel.rect(canvas,220+(index%10)*36+i*5,454,3,4,'e6d5a2',15)
    table.insert(eggViews,egg)
   end
  end end
  -- Rebuild only after a command ack / selection change; do not steal text focus or scroll every 2s.
  if page and not Input:GetFocusedTextBox() and (switched or data.seq~=(gui:GetAttribute('RenderedSeq') or -1)) then
   local pos=content.CanvasPosition;render();content.CanvasPosition=pos;gui:SetAttribute('RenderedSeq',data.seq)
  end
 end
 if not profile then return end
 if switched then for _,v in pairs(views) do v.root:Destroy() end;views={};for _,p in pairs(pellets) do p:Destroy() end;pellets={} end
 local domains={};for _,f in ipairs(profile.creatures) do domains[f.id]=f end
 local alive={}
 for _,f in ipairs(data.simulation.fish) do
  alive[f.id]=true;local v=views[f.id]
  if not v then v=Pixel.sprite(canvas,f.species,C.Species[f.species].size);v.x=f.x;v.y=f.y;v.direction=f.facing;v.turn=1;views[f.id]=v end
  if v.target and f.bites>v.target.bites then v.reaction=os.clock() end
  v.target=f;v.domain=domains[f.id]
 end
 for id,v in pairs(views) do if not alive[id] then v.root:Destroy();views[id]=nil end end
 local food={}
 for _,p in ipairs(data.simulation.pellets) do
  food[p.id]=true;if not pellets[p.id] then pellets[p.id]=Pixel.rect(canvas,p.x,p.y,3,3,'dfbc7d',16) end
  pellets[p.id].Position=UDim2.fromOffset(p.x,p.y)
 end
 for id,p in pairs(pellets) do if not food[id] then p:Destroy();pellets[id]=nil end end
end)
local time=0;local art=0;local ui=0
Run.RenderStepped:Connect(function(dt)
 time=time+dt;art=art+dt;ui=ui+dt
 if selectedId and not placement and scene then
  local found=false
  for _,o in ipairs(scene.objects) do if o.id==selectedId then outline(o.x,o.y,o.art.width,o.art.height,'f8da8e');found=true end end
  if not found then selectionBox.Visible=false end
 end
 for _,v in pairs(views) do
  local f=v.target;local blend=1-math.exp(-dt*12)
  v.x=v.x+(f.x-v.x)*blend;v.y=v.y+(f.y-v.y)*blend
  if v.direction~=f.facing then v.turn=math.max(.25,v.turn-dt*5);if v.turn<=.25 then v.direction=f.facing end else v.turn=math.min(1,v.turn+dt*4) end
  local bob=C.Species[f.species].behavior=='graze' and 0 or reduced and 0 or math.sin(time*2+f.phase)*1.2
  v.root.Position=UDim2.fromOffset(math.floor(v.x),math.floor(v.y+bob))
  v.accessibilityScale=metrics and metrics.compact and 1.5 or 1
  Pixel.pose(v,v.direction,reduced and 0 or time+f.phase,v.turn,v.domain,f.mode)
 end
 if art>=1/15 and scene then Scenery.animate(scene,time,reduced);art=0 end
 if ui>=.3 and profile then
  ui=0;local t=current();money.Text=string.format('%s COINS',math.floor(profile.coins))
  tankTitle.Text=string.format('%s · %.0f L · %d %s',t.id,W.volume(t),#W.creatures(profile,t.id),T('inhabitants','마리'))
  lang.Text=ko and 'EN' or metrics.compact and 'KO' or '한국어'
  for _,n in ipairs(navigation) do n.button.Text=ko and n.ko or n.en;n.button.BackgroundColor3=Color3.fromHex((page==n.page or n.page=='feed' and tool=='feed') and '8dbb9c' or 'c0dcb2') end
  status.Visible=not panel.Visible or os.clock()<noticeUntil
  status.BackgroundTransparency=os.clock()<noticeUntil and 0 or 1
  if os.clock()>noticeUntil then
   local plan=E.plan(profile,t);local goal=E.goal(profile)
   status.Text=tool=='feed' and T('Tap water to give a snack · 2 Coins','간식을 떨어뜨릴 곳을 눌러주세요 · 2 Coins') or plan.action and T(plan.title[1],plan.title[2]) or T(goal.en,goal.ko)
  end
 end
end)
fit()
task.spawn(function() while not profile do Command:FireServer({kind='ready'});task.wait(1) end end)
print('[Aquarium v05] responsive client ready')
