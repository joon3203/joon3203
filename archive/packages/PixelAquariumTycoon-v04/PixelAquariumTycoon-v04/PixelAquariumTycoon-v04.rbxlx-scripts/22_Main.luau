local Players=game:GetService('Players')
local Run=game:GetService('RunService')
local Input=game:GetService('UserInputService')
local StarterGui=game:GetService('StarterGui')
local RS=game:GetService('ReplicatedStorage')
local HTTP=game:GetService('HttpService')
local shared=RS:WaitForChild('Aquarium')
local C=require(shared.Catalog);local W=require(shared.World);local Layout=require(shared.Layout)
local U=require(script.Parent.Widgets);local Pixel=require(script.Parent.PixelRenderer);local Scenery=require(script.Parent.Scenery)
local remotes=shared:WaitForChild('Remotes')
local Command=remotes:WaitForChild('Command');local Snapshot=remotes:WaitForChild('Snapshot');local Notice=remotes:WaitForChild('Notice')
local player=Players.LocalPlayer
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All,false) end)
local gui=Instance.new('ScreenGui');gui.Name='PixelAquarium';gui.ResetOnSpawn=false;gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets;gui.ZIndexBehavior=Enum.ZIndexBehavior.Global;gui.Parent=player:WaitForChild('PlayerGui')
local base=U.frame(gui,0,0,960,540,U.colors.ink,1);base.Size=UDim2.fromScale(1,1)
local view=U.frame(base,12,76,936,360,'0b242a',1);view.ClipsDescendants=true
local canvas=U.frame(view,0,0,960,540,U.colors.ink,1)
local worldScale=Instance.new('UIScale');worldScale.Parent=canvas
local header=U.frame(base,0,0,960,76,U.colors.ink,21)
local brand=U.text(header,'PIXEL AQUARIUM',18,8,300,28,22,nil,23)
local subtitle=U.text(header,'L I V I N G   W A T E R',19,37,290,22,10,U.colors.muted,23)
local money=U.text(header,'…',330,12,210,24,18,U.colors.gold,23)
local tankTitle=U.text(header,'',330,39,420,22,12,U.colors.muted,23)
local status=U.text(base,'Connecting…',18,450,800,32,13,U.colors.muted,25)
local panel=U.frame(base,528,82,408,410,U.colors.panel,30);panel.Visible=false
local panelTitle=U.text(panel,'',16,8,320,40,20,nil,32)
local content=Instance.new('ScrollingFrame');content.BackgroundTransparency=1;content.BorderSizePixel=0;content.ScrollBarThickness=4;content.ScrollingDirection=Enum.ScrollingDirection.Y;content.ZIndex=31;content.Parent=panel
local bar=Instance.new('ScrollingFrame');bar.BackgroundColor3=Color3.fromHex('0b242b');bar.BorderSizePixel=0;bar.ScrollBarThickness=3;bar.ScrollingDirection=Enum.ScrollingDirection.X;bar.ZIndex=25;bar.Parent=base
local profile,active,latest,page,scene,sceneKey,placement=nil,nil,nil,nil,nil,nil,nil
local ko=false;local reduced=false;local seq=0;local views={};local pellets={};local eggViews={};local noticeUntil=0;local selection=1;local category='Species';local metrics=nil;local render,fit
local function T(en,kr) return ko and kr or en end
local function name(d) return ko and d.ko or d.name end
local function current() return profile and W.tank(profile,active) end
local function send(a)
 if not profile then return end
 seq=seq+1;a.seq=seq;a.tank=a.tank or active;Command:FireServer(a)
end
local function close() page=nil;panel.Visible=false;if fit then fit() end end
local function open(p) placement=nil;page=p;panel.Visible=true;fit();render() end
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
for i,tab in ipairs({{'feed','Feed','급이'},{'shop','Shop','상점'},{'space','Layout','공간'},{'water','Water','수질'},{'stock','Livestock','생물'},{'plants','Scape','조경'},{'gear','Equipment','장비'},{'breed','Breeding','번식'},{'settings','Settings','설정'},{'premium','Premium','프리미엄'}}) do
 local item=tab
 local b=U.button(bar,item[2],10+(i-1)*106,8,98,function()
  if item[1]=='feed' then close();send({kind='feed',x=480}) elseif page==item[1] then close() else open(item[1]) end
 end,48)
 navigation[i]={button=b,en=item[2],ko=item[3]}
end
bar.CanvasSize=UDim2.fromOffset(1070,0)
fit=function()
 local size=base.AbsoluteSize;if size.X<=0 or size.Y<=0 then return end
 metrics=Layout.measure(size.X,size.Y,panel.Visible)
 header.Size=UDim2.fromOffset(size.X,metrics.header)
 view.Position=UDim2.fromOffset(12,metrics.header)
 view.Size=UDim2.fromOffset(metrics.viewWidth,metrics.viewHeight)
 worldScale.Scale=metrics.zoom;canvas.Position=UDim2.fromOffset(metrics.worldX,metrics.worldY)
 bar.Position=UDim2.fromOffset(0,size.Y-76);bar.Size=UDim2.fromOffset(size.X,76)
 status.Position=UDim2.fromOffset(18,size.Y-115);status.Size=UDim2.fromOffset(size.X-36,36)
 panel.Position=UDim2.fromOffset(size.X-metrics.panelWidth-12,metrics.header)
 panel.Size=UDim2.fromOffset(metrics.panelWidth,math.max(100,size.Y-metrics.header-84))
 panelTitle.Size=UDim2.fromOffset(metrics.panelWidth-76,44)
 for _,child in ipairs(panel:GetChildren()) do if child:IsA('TextButton') then child.Position=UDim2.fromOffset(metrics.panelWidth-52,6) end end
 content.Position=UDim2.fromOffset(12,58);content.Size=UDim2.new(1,-24,1,-70)
 if metrics.compact then
  brand.TextSize=18;brand.Size=UDim2.fromOffset(size.X-180,26)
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
local function place(kind,item,id)
 placement={kind=kind,item=item,id=id};close();noticeUntil=os.clock()+120
 status.Text=T('Tap water to place · Cancel with Esc or open a menu','수조를 눌러 배치 · Esc 또는 메뉴로 취소')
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
 panelTitle.Text=({shop=T('Collection','상점'),space=T('Your floor plan','수조 배치'),water=T('Water laboratory','수질 분석'),stock=T('Inhabitants','생물 관리'),plants=T('Aquascaping','아쿠아스케이핑'),gear=T('Equipment','장비'),research=T('Research','연구'),breed=T('Breeding journal','브리딩'),settings=T('Settings','설정'),premium=T('Premium','프리미엄')})[page] or T('Specimen','개체 정보')
 if page=='shop' then
  local categories={'Species','Plants','Equipment','Substrates','Decor'}
  local c=card(60)
  U.button(c,'‹',6,8,44,function() for i,k in ipairs(categories) do if k==category then category=categories[(i-2)%#categories+1];break end end;render() end)
  U.text(c,({Species=T('Livestock','생물'),Plants=T('Plants','수초'),Equipment=T('Equipment','장비'),Substrates=T('Substrate','바닥재'),Decor=T('Hardscape','장식')})[category],62,8,width-124,44,17)
  U.button(c,'›',width-50,8,44,function() for i,k in ipairs(categories) do if k==category then category=categories[i%#categories+1];break end end;render() end)
  for _,id in ipairs(C.Order[category]) do
   local def=C[category][id];local box=card(132)
   U.text(box,name(def),12,8,width-24,26,17)
   local detail=category=='Species' and def.scientific or category=='Equipment' and string.format('%d L · %d W',def.capacity,def.power) or category=='Plants' and def.propagation or ''
   U.text(box,detail,12,36,width-24,34,12,U.colors.muted)
   U.button(box,tostring(def.price)..' Coins',12,78,width-24,function()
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
   U.text(box,name(C.Species[f.species])..' · '..f.id..' · '..f.sex,12,8,width-24,28,16)
   U.text(box,string.format(T('Health %.0f · Stress %.0f · Satiety %.0f%%','건강 %.0f · 스트레스 %.0f · 포만도 %.0f%%'),f.health,f.stress,f.satiety*100),12,40,width-24,38,12,U.colors.muted)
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
   note(name(d)..'\n'..d.scientific,84)
   note(string.format(T('%.1f cm adult · %s\n%s · %s\nAge %.1f / %.0f h','성체 %.1fcm · %s\n%s · %s\n성장 %.1f / %.0f시간'),d.adultCm,d.diet,d.behavior,d.breeding,f.age,d.matureHours),116)
   note(string.format('%.0f–%.0f°C · pH %.1f–%.1f\nGH %.0f–%.0f · KH %.0f–%.0f',d.temp[1],d.temp[2],d.ph[1],d.ph[2],d.gh[1],d.gh[2],d.kh[1],d.kh[2]),76)
   note(string.format(T('Grade %d · Pattern %d · Color %.0f%%\nGeneration %d · Parents: %s','등급 %d · 패턴 %d · 발색 %.0f%%\n%d세대 · 부모: %s'),f.grade,f.pattern,f.color*100,f.generation,table.concat(f.lineage,', ')),92)
   if selling then action(T('Confirm sale for Coins','Coins 판매 확정'),function() send({kind='sellFish',id=f.id});open('stock') end) end
   note(T('Care bands and inheritance are game models, not husbandry or genetic predictions.','사육 범위와 유전은 게임 모델이며 실제 사육·유전 예측이 아닙니다.'),84)
  end
  action(T('Back to livestock','생물 목록으로'),function() open('stock') end)
 elseif page=='plants' then
  for _,p in ipairs(tank.plants) do
   local f=card(178);U.text(f,name(C.Plants[p.kind])..string.format(' · %.0f%%',p.growth*100),12,8,width-24,28,16)
   U.button(f,T('Move','이동'),12,44,width-24,function() place('moveObject',nil,p.id) end)
   U.button(f,T('Trim / sell','트리밍·판매'),12,100,(width-32)/2,function() send({kind='trim',id=p.id}) end)
   U.button(f,T('Propagate','증식'),20+(width-32)/2,100,(width-32)/2,function() place('propagate',nil,p.id) end)
  end
  for _,d in ipairs(tank.decor) do action(name(C.Decor[d.kind])..T(' · Move',' · 이동'),function() place('moveObject',nil,d.id) end) end
  action(T('Plant shop','수초 상점'),function() category='Plants';open('shop') end)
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
  note(T('Storage: ','저장: ')..tostring(latest and latest.save)..'\nv0.4 · '..T('Studio resets on Stop','Studio는 정지하면 초기화'),84)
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
local catcher=Instance.new('TextButton');catcher.Text='';catcher.BackgroundTransparency=1;catcher.Size=UDim2.fromScale(1,1);catcher.ZIndex=20;catcher.Parent=view
catcher.Activated:Connect(function(input)
 if not profile or (panel.Visible and metrics.compact) then return end
 local x,y=480,250
 if input then x,y=Layout.toWorld(input.Position.X,input.Position.Y,canvas.AbsolutePosition.X,canvas.AbsolutePosition.Y,worldScale.Scale) end
 if x<36 or x>924 or y<76 or y>462 then return end
 if placement then send({kind=placement.kind,item=placement.item,id=placement.id,x=math.clamp(x/960,.04,.96),y=math.clamp((y-50)/440,.25,.9)});placement=nil;noticeUntil=0;return end
 local closest=nil;local distance=(24/math.max(.5,worldScale.Scale))^2
 for id,v in pairs(views) do local d=(x-v.x)^2+(y-v.y)^2;if d<distance then closest=id;distance=d end end
 if closest then open('detail:'..closest) else send({kind='feed',x=x}) end
end)
Input.InputBegan:Connect(function(input,processed)
 if input.KeyCode==Enum.KeyCode.Escape then close();placement=nil;noticeUntil=0 end
 if not processed and input.KeyCode==Enum.KeyCode.F then send({kind='feed',x=480}) end
end)
local reasons={coins={'Not enough Coins','Coins 부족'},space={'Tank overlap or outside the plot','수조 겹침 또는 공간 초과'},capacity={'Insufficient safe capacity','안전 수용량 부족'},compatibility={'Incompatible inhabitants','합사 불가'},cooldown={'Please wait before feeding again','다음 급이까지 기다려 주세요'},growth={'Requires 110% plant growth','수초 성장 110% 필요'},protected={'Paid livestock cannot be sold','유료 생물은 판매할 수 없음'},attach={'Place wood or stone first','먼저 유목·돌을 배치하세요'},transfer={'Choose a destination tank with space','여유 있는 이전 수조를 선택하세요'},lastTank={'Keep at least one tank','수조를 하나 이상 유지하세요'},owned={'Already installed','이미 설치됨'},tool={'Buy a scraper first','스크래퍼 구매 필요'},saving={'Saving; please wait','저장 중입니다'},save_failed={'Save failed; retrying safely','저장 실패·안전하게 재시도 중'},invalid={'Check the entered values','입력값을 확인하세요'},fed={'Food added — watch the inhabitants','먹이를 주었습니다. 생물을 관찰하세요'}}
Notice.OnClientEvent:Connect(function(ok,reason)
 local m=reasons[reason];status.Text=m and T(m[1],m[2]) or ok and T('Aquarium updated','수족관을 갱신했습니다') or tostring(reason)
 noticeUntil=os.clock()+4;status.Visible=true;status.BackgroundTransparency=0;status.BackgroundColor3=Color3.fromHex(U.colors.ink);status.ZIndex=45
end)
Snapshot.OnClientEvent:Connect(function(data)
 local switched=active~=data.active;active=data.active;latest=data;seq=math.max(seq,data.seq or 0)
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
 for _,v in pairs(views) do
  local f=v.target;local blend=1-math.exp(-dt*12)
  v.x=v.x+(f.x-v.x)*blend;v.y=v.y+(f.y-v.y)*blend
  if v.direction~=f.facing then v.turn=math.max(.25,v.turn-dt*5);if v.turn<=.25 then v.direction=f.facing end else v.turn=math.min(1,v.turn+dt*4) end
  local bob=C.Species[f.species].behavior=='graze' and 0 or reduced and 0 or math.sin(time*2+f.phase)*1.2
  v.root.Position=UDim2.fromOffset(math.floor(v.x),math.floor(v.y+bob))
  Pixel.pose(v,v.direction,reduced and 0 or time+f.phase,v.turn,v.domain,f.mode)
 end
 if art>=1/15 and scene then Scenery.animate(scene,time,reduced);art=0 end
 if ui>=.3 and profile then
  ui=0;local t=current();money.Text=string.format('%s COINS',math.floor(profile.coins))
  tankTitle.Text=string.format('%s · %.0f L · %d %s',t.id,W.volume(t),#W.creatures(profile,t.id),T('inhabitants','마리'))
  lang.Text=ko and 'EN' or metrics.compact and 'KO' or '한국어'
  for _,n in ipairs(navigation) do n.button.Text=ko and n.ko or n.en end
  status.Visible=not panel.Visible or os.clock()<noticeUntil
  status.BackgroundTransparency=os.clock()<noticeUntil and 0 or 1
  if os.clock()>noticeUntil then
   local unsafe=t.water.ammonia>=.25 or t.water.nitrite>=.3 or t.water.oxygen<=4
   status.Text=unsafe and T('Water needs attention · Open Water','수질 관리가 필요합니다 · 수질 메뉴 확인') or T('Tap water to feed · Tap an inhabitant to inspect','빈 물 공간을 눌러 급이 · 생물을 눌러 상세 확인')
  end
 end
end)
fit()
task.spawn(function() while not profile do Command:FireServer({kind='ready'});task.wait(1) end end)
print('[Aquarium v04] responsive client ready')
