local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local StarterGui=game:GetService("StarterGui")
local Localization=game:GetService("LocalizationService")
local HTTP=game:GetService("HttpService")
local shared=game:GetService("ReplicatedStorage"):WaitForChild("Aquarium")
local C=require(shared.Catalog);local W=require(shared.World)
local Pixel=require(script.Parent.PixelRenderer);local Scenery=require(script.Parent.Scenery)
local remotes=shared:WaitForChild("Remotes")
local Command=remotes:WaitForChild("Command");local Snapshot=remotes:WaitForChild("Snapshot");local Notice=remotes:WaitForChild("Notice")
local player=Players.LocalPlayer
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All,false) end)
local gui=Instance.new("ScreenGui");gui.Name="PixelAquarium";gui.IgnoreGuiInset=true;gui.ResetOnSpawn=false;gui.ZIndexBehavior=Enum.ZIndexBehavior.Global;gui.Parent=player:WaitForChild("PlayerGui")
local R=Pixel.rect
local bg=R(gui,0,0,1,1,"06191f",1);bg.Size=UDim2.fromScale(1,1)
local canvas=R(bg,0,0,960,540,"0c262d",1);canvas.AnchorPoint=Vector2.new(0.5,0.5);canvas.Position=UDim2.fromScale(0.5,0.5);canvas.ClipsDescendants=true
local scale=Instance.new("UIScale");scale.Parent=canvas
local function fit() local size=bg.AbsoluteSize;local v=math.min(size.X/960,size.Y/540);scale.Scale=v>=1 and math.floor(v) or v end
bg:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit);fit()
local ko=Localization.RobloxLocaleId:sub(1,2)=="ko"
local reduced=false;local profile=nil;local active=nil;local latest=nil;local seq=0;local statusUntil=0;local page=nil;local shopCategory="Species"
local views={};local pelletViews={};local scene=nil;local sceneKey=nil;local placement=nil;local refreshPending=false;local targetIndex=1
local function T(en,kr) return ko and kr or en end
local function name(def) return ko and def.ko or def.name end
local function label(parent,text,x,y,w,h,size,color,z)
    local l=Instance.new("TextLabel");l.BackgroundTransparency=1;l.BorderSizePixel=0
    l.Position=UDim2.fromOffset(x,y);l.Size=UDim2.fromOffset(w,h);l.Text=text;l.Font=Enum.Font.GothamMedium;l.TextSize=size or 13
    l.TextColor3=Color3.fromHex(color or "dce8ce");l.TextXAlignment=Enum.TextXAlignment.Left;l.ZIndex=z or 32;l.Parent=parent;return l
end
local function button(parent,text,x,y,w,callback,h)
    local b=Instance.new("TextButton");b.Position=UDim2.fromOffset(x,y);b.Size=UDim2.fromOffset(w,h or 34)
    b.Text=text;b.TextSize=12;b.Font=Enum.Font.GothamMedium;b.TextColor3=Color3.fromHex("e5efd7");b.BackgroundColor3=Color3.fromHex("28554c");b.BorderSizePixel=0;b.ZIndex=35;b.Parent=parent;b.Activated:Connect(callback);return b
end
local function send(a)
    if not profile then return end
    seq=seq+1;a.seq=seq;a.tank=a.tank or active;Command:FireServer(a)
end
local function current() return profile and W.tank(profile,active) end
R(canvas,0,0,960,76,"0b242b",21)
label(canvas,"PIXEL AQUARIUM",28,14,320,26,21,nil,23)
label(canvas,"T Y C O O N   /   L I V I N G   W A T E R",29,44,340,16,9,"8fae9e",23)
local balance=label(canvas,"…",398,14,310,24,17,"d9cf94",23)
local clockLabel=label(canvas,"",398,42,390,20,10,"9bb8a7",23)
local title=label(canvas,"",24,92,600,25,14,"c8ddc1",20)
local status=label(canvas,T("Connecting…","연결 중…"),24,460,910,27,12,"c9ddbd",25)
local lang=button(canvas,"한국어",866,20,70,function() ko=not ko;send({kind="preference",key="language",value=ko and "ko" or "en"});refreshPending=true end)
local function cycleTank(delta)
    if not profile then return end
    local index=1;for i,t in ipairs(profile.tanks) do if t.id==active then index=i end end
    index=((index-1+delta)%#profile.tanks)+1;send({kind="select",tank=profile.tanks[index].id})
end
button(canvas,"‹",772,20,36,function() cycleTank(-1) end)
button(canvas,"›",816,20,36,function() cycleTank(1) end)
R(canvas,0,494,960,46,"0a232a",24)
local modal=R(canvas,24,84,912,402,"102f34",30);modal.Active=true;modal.Visible=false
local modalTitle=label(modal,"",18,10,800,28,18)
local scroll=Instance.new("ScrollingFrame");scroll.Position=UDim2.fromOffset(16,48);scroll.Size=UDim2.fromOffset(880,342);scroll.CanvasSize=UDim2.fromOffset(0,340);scroll.ScrollBarThickness=5;scroll.BackgroundTransparency=1;scroll.BorderSizePixel=0;scroll.ZIndex=31;scroll.Parent=modal
local function close() page=nil;modal.Visible=false end
button(modal,"×",858,8,36,close)
local render
local function open(which) placement=nil;page=which;modal.Visible=true;render() end
local toolbar={}
for i,tab in ipairs({{"feed","Feed","급이"},{"shop","Shop","상점"},{"space","Layout","공간"},{"water","Water","수질"},{"stock","Livestock","생물"},{"plants","Scape","조경"},{"gear","Equipment","장비"},{"breed","Breeding","번식"},{"settings","Settings","설정"},{"premium","Premium","프리미엄"}}) do
    local item=tab
    toolbar[i]=button(canvas,T(item[3] and item[2] or item[1],item[3]),10+(i-1)*95,500,90,function()
        if item[1]=="feed" then send({kind="feed",x=480}) else if page==item[1] then close() else open(item[1]) end end
    end)
    toolbar[i]:SetAttribute("English",item[2]);toolbar[i]:SetAttribute("Korean",item[3])
end
local function line(text,y,color) return label(scroll,text,4,y,840,24,12,color) end
local function field(text,value,x,y,w)
    label(scroll,text,x,y,w,18,11,"a7c6b3")
    local box=Instance.new("TextBox");box.Position=UDim2.fromOffset(x,y+22);box.Size=UDim2.fromOffset(w,32)
    box.BackgroundColor3=Color3.fromHex("1b4143");box.BorderSizePixel=0;box.TextColor3=Color3.fromHex("e5efd7");box.Font=Enum.Font.GothamMedium;box.TextSize=13;box.Text=tostring(value);box.ClearTextOnFocus=false;box.ZIndex=35;box.Parent=scroll
    return box
end
local function beginPlace(kind,item,id)
    placement={kind=kind,item=item,id=id};close();statusUntil=os.clock()+120
    status.Text=T("Tap the aquarium to place. Esc cancels.","수조를 눌러 배치하세요. Esc로 취소합니다.")
end
local function targetTank()
    if not profile then return nil end
    local choices={};for _,t in ipairs(profile.tanks) do if t.id~=active then table.insert(choices,t) end end
    if #choices==0 then return nil end
    targetIndex=((targetIndex-1)%#choices)+1;return choices[targetIndex]
end
local function targetButton(y)
    local target=targetTank()
    button(scroll,T("Transfer destination: ","이동 대상: ")..(target and target.id or T("create a second tank","두 번째 수조 필요")),4,y,410,function() targetIndex=targetIndex+1;render() end)
end
local fields={}
render=function()
    for _,child in ipairs(scroll:GetChildren()) do child:Destroy() end
    scroll.CanvasPosition=Vector2.zero
    local t=current();if not t then modalTitle.Text=T("Loading","불러오는 중");return end
    modalTitle.Text=T("YOUR AQUARIUM / ","내 수족관 / ")..string.upper(page or "").."   ·   "..t.id
    local height=340
    if page=="shop" then
        for i,key in ipairs({"Species","Plants","Equipment","Substrates","Decor"}) do
            local tab=key
            button(scroll,T(({Species="Livestock",Plants="Plants",Equipment="Equipment",Substrates="Substrate",Decor="Decor"})[key],({Species="생물",Plants="수초",Equipment="장비",Substrates="바닥재",Decor="장식"})[key]),4+(i-1)*169,0,160,function() shopCategory=tab;render() end)
        end
        line(T("Prices in Coins · Care ranges are game balance profiles.","Coins 가격 · 사육 범위는 게임용 조정값입니다."),42,"9bb6a7")
        for i,id in ipairs(C.Order[shopCategory]) do
            local def=C[shopCategory][id];local y=76+(i-1)*55
            R(scroll,0,y,856,49,"163a3d",31)
            label(scroll,name(def),12,y+4,280,21,14)
            local detail=shopCategory=="Species" and (def.scientific.." · "..def.behavior) or (shopCategory=="Equipment" and (def.capacity.." L · "..def.power.." W") or (shopCategory=="Plants" and def.propagation or ""))
            label(scroll,detail,12,y+25,610,18,10,"9db9a9")
            button(scroll,tostring(def.price).." Coins",710,y+7,134,function()
                if shopCategory=="Plants" then beginPlace("plant",id)
                elseif shopCategory=="Decor" then beginPlace("decorate",id)
                else send({kind=shopCategory=="Species" and "buyFish" or shopCategory=="Equipment" and "buyEquipment" or "substrate",item=id}) end
            end)
        end
        height=76+#C.Order[shopCategory]*55
    elseif page=="space" then
        line(string.format(T("Space %d / %d cells  ·  1 cell = 30 × 30 cm","점유 %d / %d칸  ·  1칸 = 30 × 30cm"),W.occupied(profile),profile.plotWidth*5),0)
        local cell=math.min(35,350/profile.plotWidth)
        for y=0,4 do for x=0,profile.plotWidth-1 do
            local xx,yy=x,y;local occupant=nil
            for _,other in ipairs(profile.tanks) do if x>=other.x and x<other.x+other.w and y>=other.y and y<other.y+other.h then occupant=other end end
            local b=button(scroll,occupant and occupant.id or "·",4+x*cell,34+y*cell,cell-2,function()
                if fields.x then fields.x.Text=tostring(xx+1);fields.y.Text=tostring(yy+1) end
            end,cell-2)
            b.TextSize=9;b.BackgroundColor3=Color3.fromHex(occupant and (occupant.id==active and "578768" or "325562") or "193a3d")
        end end
        fields={x=field(T("Column","열"),t.x+1,396,34,96),y=field(T("Row","행"),t.y+1,504,34,96),w=field(T("Width cells","가로 칸"),t.w,612,34,106),h=field(T("Depth cells","세로 칸"),t.h,730,34,106)}
        local function rect(kind)
            send({kind=kind,x=(tonumber(fields.x.Text) or -100)-1,y=(tonumber(fields.y.Text) or -100)-1,w=tonumber(fields.w.Text),h=tonumber(fields.h.Text)})
        end
        button(scroll,T("Create tank","수조 생성"),396,110,210,function() rect("create") end)
        button(scroll,T("Move / resize selected","현재 수조 이동·크기 변경"),620,110,216,function() rect("resize") end)
        label(scroll,T("Build: 100 + 15 per cell. Height 30 cm; 10% displacement.\nVolume and floor space are different measures.","설치: 100 + 칸당 15 Coins. 높이 30cm, 여유 공간 10%.\n점유 면적과 물 용량은 별도로 계산합니다."),396,159,440,58,11,"a7bfad").TextWrapped=true
        targetButton(222)
        button(scroll,T("Demolish & safely transfer","안전 이전 후 철거"),440,222,396,function() local target=targetTank();send({kind="demolish",target=target and target.id}) end)
        line(T("Use ‹ / › above to select another tank. Occupied tanks require a safe destination.","상단 ‹ / ›로 수조를 선택합니다. 생물이 있으면 수용 가능한 이전 대상이 필요합니다."),270)
    elseif page=="water" then
        local w=t.water
        local values={{"Temperature / 수온",w.temp,"°C"},{"pH",w.ph,""},{"GH / KH",w.gh,string.format(" / %.1f",w.kh)},{"Ammonia / 암모니아",w.ammonia,"mg/L"},{"Nitrite / 아질산",w.nitrite,"mg/L"},{"Nitrate / 질산",w.nitrate,"mg/L"},{"Oxygen / 산소",w.oxygen,"mg/L"},{"TDS",w.tds,"ppm"},{"Bacteria A / B",w.bacteriaA*100,string.format("%% / %.0f%%",w.bacteriaB*100)},{"Green spot / 녹점",w.greenSpot*100,"%"},{"Filament / 실이끼",w.filament*100,"%"},{"Diatom / 규조",w.diatom*100,"%"},{"Turbidity / 탁도",w.turbidity*100,"%"},{"Bio load / 생물부하",w.load,""}}
        for i,v in ipairs(values) do
            local col=(i-1)%2;local row=math.floor((i-1)/2);local y=row*34
            label(scroll,v[1],4+col*432,y,260,28,12,"adc8b6")
            label(scroll,string.format("%.2f %s",v[2],v[3]),275+col*432,y,150,28,13)
        end
        button(scroll,T("Change 25% · 12 Coins","25% 환수 · 12 Coins"),4,250,270,function() send({kind="waterChange",ratio=0.25}) end)
        button(scroll,T("Change 50% · 12 Coins","50% 환수 · 12 Coins"),288,250,270,function() send({kind="waterChange",ratio=0.5}) end)
        button(scroll,T("Scrape algae · 5 Coins","이끼 청소 · 5 Coins"),572,250,270,function() send({kind="clean"}) end)
        line(T("Fresh water: 23°C / pH 7.2 / GH 8 / KH 4. Abrupt changes increase stress.","새 물: 23°C / pH 7.2 / GH 8 / KH 4. 차이가 크면 스트레스가 증가합니다."),294,"d1c291")
        line(T("Simulation only · Not a real aquarium prediction tool.","게임 근사 모델이며 실제 수질 예측 도구가 아닙니다."),321,"9bb6a7");height=350
    elseif page=="stock" or page=="breed" then
        targetButton(0)
        if page=="breed" then button(scroll,t.breeding and T("Breeding: ON","번식: 켜짐") or T("Breeding: OFF","번식: 꺼짐"),440,0,400,function() send({kind="breeding",value=not t.breeding}) end) end
        local list={}
        for _,f in ipairs(profile.creatures) do if f.tank==t.id or f.recovery then table.insert(list,f) end end
        for i,f in ipairs(list) do
            local y=48+(i-1)*82;local def=C.Species[f.species]
            R(scroll,0,y,856,76,"163a3d",31)
            label(scroll,name(def).." · "..f.id.." · "..f.sex.." · G"..f.grade,12,y+3,610,22,14)
            local detail
            if page=="breed" then
                detail=string.format(T("%s · Age %.1f / %.0fh · Brood %.1fh · Gen %d · Color %.0f%%","%s · 성장 %.1f / %.0f시간 · 부화까지 %.1f시간 · %d세대 · 발색 %.0f%%"),def.breeding,f.age,def.matureHours,f.brood,f.generation,f.color*100)
            else detail=string.format(T("Health %.0f · Stress %.0f · Satiety %.0f%%","건강 %.0f · 스트레스 %.0f · 포만도 %.0f%%"),f.health,f.stress,f.satiety*100) end
            label(scroll,detail,12,y+28,650,20,11,"b1c7b4")
            label(scroll,(f.recovery and T("Recovery sanctuary","회복 보관소") or (f.age<def.matureHours and T("Juvenile","치어·치비") or T("Adult","성체")))..(f.paid and T(" · Protected purchase"," · 유료 보호 개체") or ""),12,y+50,600,18,10,"c7c38d")
            if f.recovery then button(scroll,T("Recover here","현재 수조로 회복"),688,y+19,156,function() send({kind="recover",id=f.id}) end)
            else
                button(scroll,T("Move","이동"),688,y+4,74,function() local target=targetTank();send({kind="transfer",id=f.id,target=target and target.id}) end)
                button(scroll,T("Sell","판매"),770,y+4,74,function() send({kind="sellFish",id=f.id}) end)
                button(scroll,T("Details","상세"),688,y+41,156,function() page="detail:"..f.id;render() end)
            end
        end
        height=48+#list*82
        if page=="breed" then line(T("Genetics are a game model. Amano larvae need brackish water; no freshwater births.","유전은 게임 모델입니다. 야마토 유생은 기수 환경이 필요하여 민물 출산을 생성하지 않습니다."),height);height=height+35 end
    elseif page and page:sub(1,7)=="detail:" then
        local id=page:sub(8);local f=nil
        for _,v in ipairs(profile.creatures) do if v.id==id then f=v end end
        if f then
            local d=C.Species[f.species]
            line(name(d).." · "..d.scientific,0)
            local text=string.format(T("Adult %.1f cm · Diet: %s\nBehavior: %s · Reproduction: %s\nGame profile: %.0f–%.0f°C / pH %.1f–%.1f / GH %.0f–%.0f / KH %.0f–%.0f\nHealth %.0f / Stress %.0f / Satiety %.0f%%\nAge %.1fh · Maturity %.0fh · Grade %d · Pattern %d\nGeneration %d · Parents %s\n\nLineage/color inheritance is a game abstraction, not a genetic prediction.","성체 %.1fcm · 먹이: %s\n행동: %s · 번식: %s\n게임 범위: %.0f–%.0f°C / pH %.1f–%.1f / GH %.0f–%.0f / KH %.0f–%.0f\n건강 %.0f / 스트레스 %.0f / 포만도 %.0f%%\n성장 %.1f시간 · 성체 %.0f시간 · 등급 %d · 패턴 %d\n%d세대 · 부모 %s\n\n혈통·발색 유전은 게임용 모델이며 실제 유전 예측이 아닙니다."),d.adultCm,d.diet,d.behavior,d.breeding,d.temp[1],d.temp[2],d.ph[1],d.ph[2],d.gh[1],d.gh[2],d.kh[1],d.kh[2],f.health,f.stress,f.satiety*100,f.age,d.matureHours,f.grade,f.pattern,f.generation,table.concat(f.lineage,", "))
            local l=label(scroll,text,4,36,840,240,13);l.TextWrapped=true;l.TextYAlignment=Enum.TextYAlignment.Top
        end
        button(scroll,T("Back to livestock","생물 목록"),4,288,220,function() page="stock";render() end)
    elseif page=="plants" then
        line(T("Place plants on the substrate; epiphytes need hardscape. Trim or propagate after 110% growth.","수초를 바닥에 배치합니다. 활착 수초는 장식물이 필요하며 성장 110%부터 트리밍·증식합니다."),0)
        local y=36
        for _,plant in ipairs(t.plants) do
            local item=plant
            label(scroll,name(C.Plants[item.kind])..string.format("   %.0f%%",item.growth*100),4,y,350,34,14)
            button(scroll,T("Move","이동"),380,y,120,function() beginPlace("moveObject",nil,item.id) end)
            button(scroll,T("Trim / sell","트리밍·판매"),510,y,150,function() send({kind="trim",id=item.id}) end)
            button(scroll,T("Propagate","증식"),670,y,170,function() beginPlace("propagate",nil,item.id) end)
            y=y+46
        end
        for _,object in ipairs(t.decor) do
            local item=object
            label(scroll,name(C.Decor[item.kind]),4,y,360,34,14)
            button(scroll,T("Move decor","장식 이동"),380,y,220,function() beginPlace("moveObject",nil,item.id) end)
            y=y+46
        end
        button(scroll,T("Open plant shop","수초 상점 열기"),4,y+8,300,function() shopCategory="Plants";page="shop";render() end);height=y+56
    elseif page=="gear" then
        local y=0
        for _,slot in ipairs({"filter","heater","fan","light","co2","air","feeder","test","scraper","siphon"}) do
            local id=t.equipment[slot]
            local text=slot.."  ·  "..(id and name(C.Equipment[id]) or T("not installed","미설치"))
            if id then local d=C.Equipment[id];text=text..string.format("   %d L / %d Lh / %d W / %.2f Coins/h",d.capacity,d.flow,d.power,d.upkeep) end
            line(text,y,id and "d5dfc3" or "718e83");y=y+29
        end
        local temp=field(T("Heater target °C","히터 목표 °C"),t.setTemp,4,303,170)
        button(scroll,T("Set temperature","수온 설정"),190,325,200,function() send({kind="temperature",value=tonumber(temp.Text)}) end)
        local brightness=field(T("Light 0–100%","조명 0–100%"),math.floor(t.light*100),430,303,170)
        button(scroll,T("Set light","조명 설정"),620,325,220,function() send({kind="light",value=(tonumber(brightness.Text) or -100)/100}) end)
        line(T("Replacing a filter loses half its bacteria. Unsafe intakes add shrimp stress.","필터 교체 시 박테리아 절반을 잃습니다. 새우에 안전하지 않은 흡입구는 스트레스를 높입니다."),374,"d1c291")
        button(scroll,T("Open equipment shop","장비 상점 열기"),4,410,300,function() shopCategory="Equipment";page="shop";render() end);height=462
    elseif page=="settings" then
        line(T("Storage: ","저장 상태: ")..(latest and latest.save or "…"),0)
        line(T("Studio memory mode resets on Stop. Published servers use an isolated DataStore.","Studio 메모리 모드는 정지하면 초기화됩니다. 게시된 서버는 전용 DataStore를 사용합니다."),34,"d1c291")
        button(scroll,T("Save now","지금 저장"),4,76,240,function() send({kind="save"}) end)
        button(scroll,reduced and T("Enable motion","움직임 켜기") or T("Reduce motion","움직임 줄이기"),260,76,280,function() reduced=not reduced;send({kind="preference",key="motion",value=not reduced});render() end)
        line(T("Online: 60× · Offline cap: 8 real hours → up to 2 game hours.","접속 중 60배속 · 오프라인 최대 현실 8시간 → 게임 2시간."),130)
        line(T("Offline: no death or equipment failure; risky water pauses growth and breeding.","오프라인에는 사망·고장이 없고, 위험 수질이면 성장·번식이 멈춥니다."),166)
        local summary=profile.offlineSummary
        if summary then line(string.format(T("Last offline catch-up: %.1f real minutes → %.1f game minutes","최근 오프라인 정산: 현실 %.1f분 → 게임 %.1f분"),summary.realSeconds/60,summary.gameSeconds/60),202) end
        line(string.format(T("Milestones: feed %s / plant %s / birth %s · Sales %d","업적: 급이 %s / 식재 %s / 번식 %s · 판매 %d회"),tostring(profile.quests.feed),tostring(profile.quests.plant),tostring(profile.quests.birth),profile.stats.sold),240)
        line(T("Local development build v0.3 · No purchases or advertising are enabled.","로컬 개발 버전 v0.3 · 결제와 광고는 활성화되지 않았습니다."),284,"9bb6a7")
    elseif page=="premium" then
        line(T("Premium collection — not on sale yet","프리미엄 컬렉션 — 아직 판매하지 않습니다"),10,"d7c78f")
        local text=T("Permanent space expansion: 10×5 → 20×5 via an approved Pass.\nDirect premium livestock purchases: fixed species; no random draws.\nPurchased animals use a recovery sanctuary and cannot be resold for Coins.\n\nProduct IDs, prices and sale activation await owner approval and live purchase QA.\nNo Robux checkout is available in this development build.","영구 공간 확장: 승인된 Pass로 10×5 → 20×5.\n프리미엄 생물 직접 구매: 종이 정해진 상품이며 확률형 뽑기 없음.\n유료 생물은 회복 보관소로 보호하며 Coins로 재판매할 수 없습니다.\n\n상품 ID·가격·판매 활성화는 오너 승인과 실제 결제 QA 후 적용합니다.\n이 개발 버전에는 Robux 결제창이 없습니다.")
        local l=label(scroll,text,4,56,838,220,14);l.TextWrapped=true;l.TextYAlignment=Enum.TextYAlignment.Top
    end
    scroll.CanvasSize=UDim2.fromOffset(0,math.max(340,height))
end
local catcher=Instance.new("TextButton");catcher.Text="";catcher.BackgroundTransparency=1;catcher.Position=UDim2.fromOffset(0,120);catcher.Size=UDim2.fromOffset(960,338);catcher.ZIndex=20;catcher.Parent=canvas
catcher.Activated:Connect(function(input)
    if not current() or modal.Visible then return end
    local x=input and (input.Position.X-canvas.AbsolutePosition.X)/scale.Scale or 480
    local y=input and (input.Position.Y-canvas.AbsolutePosition.Y)/scale.Scale or 240
    if placement then
        send({kind=placement.kind,item=placement.item,id=placement.id,x=math.clamp(x/960,0.04,0.96),y=math.clamp((y-50)/440,0.25,0.9)})
        placement=nil;statusUntil=0;return
    end
    local closest=nil;local distance=28^2
    for id,v in pairs(views) do local d=(x-v.x)^2+(y-v.y)^2;if d<distance then closest=id;distance=d end end
    if closest then open("detail:"..closest) else send({kind="feed",x=math.clamp(x,36,924)}) end
end)
Input.InputBegan:Connect(function(input,processed)
    if input.KeyCode==Enum.KeyCode.Escape then close();placement=nil;statusUntil=0 end
    if not processed and input.KeyCode==Enum.KeyCode.F then send({kind="feed",x=480}) end
end)
local messages={
    coins={"Not enough Coins.","Coins가 부족합니다."},space={"The rectangle overlaps a tank or leaves your plot.","수조가 겹치거나 설치 공간을 벗어납니다."},capacity={"Not enough safe capacity.","안전 수용량이 부족합니다."},
    transfer={"Choose another tank with enough capacity.","수용량이 충분한 다른 수조를 선택하세요."},compatibility={"These inhabitants are not compatible in this game profile.","이 게임의 합사 기준에 맞지 않습니다."},
    lastTank={"Keep at least one tank.","최소 한 개의 수조가 필요합니다."},owned={"Already installed.","이미 설치되어 있습니다."},attach={"Place wood or stone before an epiphyte.","활착 수초를 놓기 전에 유목이나 돌을 배치하세요."},
    growth={"Wait until the plant reaches 110% growth.","수초가 110% 성장할 때까지 기다리세요."},tool={"Buy a scraper first.","스크래퍼를 먼저 구입하세요."},protected={"Purchased animals cannot be sold for Coins.","유료 개체는 Coins로 판매할 수 없습니다."},
    cooldown={"Please wait; there may already be enough food.","잠시 기다려 주세요. 남은 먹이가 충분할 수 있습니다."},saving={"Saving or reconnecting. Changes are temporarily paused.","저장 또는 연결 복구 중입니다. 변경을 잠시 멈춥니다."},invalid={"Check your selection and values.","선택과 입력값을 확인하세요."},
    fed={"Food added. Watch the inhabitants respond.","먹이를 주었습니다. 생물의 반응을 관찰하세요."},save_failed={"Save failed. Changes are paused while retrying.","저장 실패로 변경을 멈추고 재시도합니다."},lease_lost={"Another server owns this profile. Please rejoin.","다른 서버에서 사용 중인 데이터입니다. 다시 접속하세요."},
}
Notice.OnClientEvent:Connect(function(ok,reason)
    local m=messages[reason];status.Text=m and T(m[1],m[2]) or (ok and T("Aquarium updated.","수족관을 갱신했습니다.") or T("Action unavailable: ","처리할 수 없습니다: ")..tostring(reason))
    statusUntil=os.clock()+4;if ok then refreshPending=true end
end)
Snapshot.OnClientEvent:Connect(function(data)
    latest=data;seq=math.max(seq,data.seq or 0)
    local switched=active~=data.active;active=data.active
    if data.profile then
        profile=data.profile
        -- Restore the server-authoritative persisted language preference.
        ko=profile.preferences.language=="ko"
        reduced=profile.preferences.motion==false
        local t=current()
        local key=t.id..t.substrate..HTTP:JSONEncode(t.decor)
        for _,p in ipairs(t.plants) do key=key..p.id..p.kind..p.x..p.y..math.floor(p.growth*8) end
        if key~=sceneKey then if scene then scene.root:Destroy() end;scene=Scenery.build(canvas,t);sceneKey=key end
        Scenery.water(scene,t)
        if page and (refreshPending or switched) and not Input:GetFocusedTextBox() then render();refreshPending=false end
    end
    if not profile then return end
    if switched then for _,v in pairs(views) do v.root:Destroy() end;views={};for _,p in pairs(pelletViews) do p:Destroy() end;pelletViews={} end
    local alive={};local domains={};for _,f in ipairs(profile.creatures) do domains[f.id]=f end
    for _,f in ipairs(data.simulation.fish) do
        alive[f.id]=true;local v=views[f.id]
        if not v then
            v=Pixel.sprite(canvas,f.species,C.Species[f.species].size);v.x=f.x;v.y=f.y;v.direction=f.facing;v.turn=1;views[f.id]=v
        end
        v.target=f
        local domain=domains[f.id]
        if domain then v.root.Visible=not domain.recovery end
    end
    for id,v in pairs(views) do if not alive[id] then v.root:Destroy();views[id]=nil end end
    local foodAlive={}
    for _,p in ipairs(data.simulation.pellets) do
        foodAlive[p.id]=true;if not pelletViews[p.id] then pelletViews[p.id]=R(canvas,p.x,p.y,3,3,"dfbc7d",16) end
        pelletViews[p.id].Position=UDim2.fromOffset(p.x,p.y)
    end
    for id,p in pairs(pelletViews) do if not foodAlive[id] then p:Destroy();pelletViews[id]=nil end end
end)
local time=0;local art=0;local ui=0
Run.RenderStepped:Connect(function(dt)
    time=time+dt;art=art+dt;ui=ui+dt
    for _,v in pairs(views) do
        local f=v.target;local blend=1-math.exp(-dt*12)
        v.x=v.x+(f.x-v.x)*blend;v.y=v.y+(f.y-v.y)*blend
        if v.direction~=f.facing then v.turn=math.max(0.25,v.turn-dt*5);if v.turn<=0.25 then v.direction=f.facing end else v.turn=math.min(1,v.turn+dt*4) end
        local bob=C.Species[f.species].behavior=="graze" and 0 or math.sin(time*2+f.phase)*1.5
        v.root.Position=UDim2.fromOffset(math.floor(v.x),math.floor(v.y+bob));Pixel.pose(v,v.direction,reduced and 0 or time+f.phase,v.turn)
    end
    if art>=1/15 and scene then Scenery.animate(scene,time,reduced);art=0 end
    if ui>=0.3 and profile then
        ui=0;local t=current();balance.Text=string.format("%s   %s",math.floor(profile.coins),"COINS")
        local hours=8+profile.hours;clockLabel.Text=string.format("DAY %02d  %02d:%02d  ·  %s",1+math.floor(hours/24),math.floor(hours)%24,math.floor(hours*60)%60,latest.save=="local" and T("LOCAL · UNSAVED","로컬 · 저장 안 됨") or tostring(latest.save))
        title.Text=string.format(T("%s  ·  %.0f L  ·  %d inhabitants  ·  %dx%d cells","%s  ·  %.0f L  ·  생물 %d마리  ·  %dx%d칸"),t.id,W.volume(t),#W.creatures(profile,t.id),t.w,t.h)
        if os.clock()>statusUntil then
            local danger=t.water.ammonia>=0.25 or t.water.nitrite>=0.3 or t.water.oxygen<=4
            status.Text=danger and T("Water needs attention — inspect Water before adding livestock.","수질 관리가 필요합니다. 생물을 추가하기 전에 수질을 확인하세요.") or T("Tap empty water to feed · Select an inhabitant to inspect · ‹ / › switches tanks","빈 물 공간을 누르면 급이 · 생물 선택으로 상세 정보 · ‹ / ›로 수조 전환")
        end
        lang.Text=ko and "EN" or "한국어"
        for _,b in ipairs(toolbar) do b.Text=ko and b:GetAttribute("Korean") or b:GetAttribute("English") end
    end
end)
task.spawn(function() while not profile do Command:FireServer({kind="ready"});task.wait(1) end end)
print("[Aquarium v03] client ready")
