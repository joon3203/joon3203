-- DUNE ARMORY TYCOON | responsive industrial command HUD
local Players=game:GetService("Players")
local TweenService=game:GetService("TweenService")
local UserInputService=game:GetService("UserInputService")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local Config=require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local remote=ReplicatedStorage:WaitForChild("DuneRemotes"):WaitForChild("GameEvent")

local UI={bg=Color3.fromRGB(14,23,31),panel=Color3.fromRGB(22,34,44),card=Color3.fromRGB(30,44,53),border=Color3.fromRGB(55,76,82),mint=Color3.fromRGB(87,220,187),amber=Color3.fromRGB(248,188,90),muted=Color3.fromRGB(158,173,179),white=Color3.fromRGB(235,245,245),red=Color3.fromRGB(252,127,119),blue=Color3.fromRGB(99,188,242)}
local gui=Instance.new("ScreenGui")
gui.Name="DUNE_CommandInterface"
gui.ResetOnSpawn=false
gui.IgnoreGuiInset=false
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
gui.DisplayOrder=17
gui.Parent=player:WaitForChild("PlayerGui")
local scale=Instance.new("UIScale")
scale.Parent=gui
local function resize()
    local camera=workspace.CurrentCamera
    if not camera then return end
    local v=camera.ViewportSize
    scale.Scale=math.clamp(math.min(v.X/1280,v.Y/800),.63,1.2)
end
resize()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    resize()
    if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
end)
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end

local function corner(parent,r)
    local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 9) c.Parent=parent return c
end
local function stroke(parent,color,thickness)
    local s=Instance.new("UIStroke") s.Color=color or UI.border s.Thickness=thickness or 1 s.Transparency=.25 s.Parent=parent return s
end
local function pad(parent,l,t,r,b)
    local p=Instance.new("UIPadding")
    p.PaddingLeft=UDim.new(0,l or 0) p.PaddingTop=UDim.new(0,t or 0)
    p.PaddingRight=UDim.new(0,r or l or 0) p.PaddingBottom=UDim.new(0,b or t or 0)
    p.Parent=parent return p
end
local function text(parent,str,size,color,bold,position,dimensions)
    local t=Instance.new("TextLabel")
    t.BackgroundTransparency=1
    t.Text=str
    t.TextColor3=color or UI.white
    t.Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham
    t.TextSize=size or 15
    t.TextWrapped=true
    t.TextXAlignment=Enum.TextXAlignment.Left
    t.TextYAlignment=Enum.TextYAlignment.Center
    t.Position=position or UDim2.new(0,0,0,0)
    t.Size=dimensions or UDim2.new(1,0,0,28)
    t.Parent=parent
    return t
end
local function panel(parent,pos,size,color)
    local f=Instance.new("Frame")
    f.BackgroundColor3=color or UI.panel
    f.BorderSizePixel=0
    f.Position=pos
    f.Size=size
    f.Parent=parent
    corner(f,11) stroke(f)
    return f
end
local function button(parent,label,height,accent)
    local b=Instance.new("TextButton")
    b.Name="Action_"..label
    b.AutoButtonColor=true
    b.BackgroundColor3=accent or UI.card
    b.TextColor3=UI.white
    b.Text=label
    b.TextSize=15
    b.Font=Enum.Font.GothamBold
    b.TextWrapped=true
    b.BorderSizePixel=0
    b.Size=UDim2.new(1,0,0,height or 44)
    b.Parent=parent
    corner(b,8) stroke(b,UI.border)
    return b
end
local function listFrame(parent)
    local frame=Instance.new("Frame")
    frame.Size=UDim2.new(1,0,0,0)
    frame.BackgroundTransparency=1
    frame.AutomaticSize=Enum.AutomaticSize.Y
    frame.Parent=parent
    local layout=Instance.new("UIListLayout")
    layout.FillDirection=Enum.FillDirection.Vertical
    layout.Padding=UDim.new(0,9)
    layout.HorizontalAlignment=Enum.HorizontalAlignment.Center
    layout.SortOrder=Enum.SortOrder.LayoutOrder
    layout.Parent=frame
    return frame
end
local function bodyLabel(parent,content)
    local line=text(parent,content,13,UI.muted,false,UDim2.new(),UDim2.new(1,0,0,0))
    line.AutomaticSize=Enum.AutomaticSize.Y
    line.TextYAlignment=Enum.TextYAlignment.Top
    return line
end
local function section(parent,header,sub)
    local wrapper=listFrame(parent)
    text(wrapper,header,16,UI.amber,true,UDim2.new(),UDim2.new(1,0,0,26))
    if sub then bodyLabel(wrapper,sub) end
    return wrapper
end
local function divider(parent)
    local f=Instance.new("Frame")
    f.Size=UDim2.new(1,0,0,1)
    f.BackgroundColor3=UI.border
    f.BorderSizePixel=0
    f.Parent=parent
end

local top=panel(gui,UDim2.new(0,16,0,14),UDim2.new(1,-32,0,74),UI.bg)
pad(top,22,11,22,11)
text(top,"DUNE  /  ARMORY",22,UI.amber,true,UDim2.new(),UDim2.new(0,300,0,31))
text(top,"DESERT INDUSTRIAL WARFARE  •  CONTROL DECK",10,UI.muted,false,UDim2.new(0,1,0,34),UDim2.new(0,340,0,16))
local stats={}
local names={{"cash","CASH"},{"oil","OIL BARRELS"},{"rate","PRODUCTION / SEC"},{"units","ACTIVE FORCES"}}
for i,entry in ipairs(names) do
    local box=Instance.new("Frame")
    box.Name=entry[1]
    box.BackgroundTransparency=1
    box.Position=UDim2.new(1,-i*177+20,0,0)
    box.Size=UDim2.fromOffset(163,53)
    box.Parent=top
    local name=text(box,entry[2],10,UI.muted,true,UDim2.new(0,0,0,0),UDim2.new(1,0,0,18))
    name.TextXAlignment=Enum.TextXAlignment.Right
    local value=text(box,"...",21,i==1 and UI.mint or UI.white,true,UDim2.new(0,0,0,18),UDim2.new(1,0,0,32))
    value.TextXAlignment=Enum.TextXAlignment.Right
    stats[entry[1]]=value
end

local sidebar=panel(gui,UDim2.new(0,16,0,101),UDim2.fromOffset(188,447),UI.bg)
pad(sidebar,12,18,12,12)
text(sidebar,"OPERATIONS",11,UI.muted,true,UDim2.new(0,2,0,0),UDim2.new(1,-4,0,23))
local nav=Instance.new("Frame")
nav.BackgroundTransparency=1
nav.Position=UDim2.new(0,0,0,37)
nav.Size=UDim2.new(1,0,1,-41)
nav.Parent=sidebar
local navLayout=Instance.new("UIListLayout")
navLayout.Padding=UDim.new(0,10)
navLayout.Parent=nav
local navItems={{id="factory",label="01   FACTORY  /  공장"},{id="units",label="02   ARMORY  /  병과"},{id="war",label="03   WAR ROOM  /  작전"},{id="shop",label="04   ROBUX  /  보급"},{id="help",label="05   INTEL  /  안내"}}
local navButtons={}
for _,entry in ipairs(navItems) do
    local b=button(nav,entry.label,59,UI.panel)
    b.TextXAlignment=Enum.TextXAlignment.Left
    pad(b,13,0,3,0)
    navButtons[entry.id]=b
end
local main=panel(gui,UDim2.new(0,218,0,101),UDim2.fromOffset(490,655),UI.bg)
local title=text(main,"FACTORY  /  기지 확장",23,UI.white,true,UDim2.new(0,20,0,17),UDim2.new(1,-40,0,34))
local subtitle=text(main,"60단계 모듈형 군수 산업단지",12,UI.muted,false,UDim2.new(0,20,0,56),UDim2.new(1,-40,0,25))
local scroll=Instance.new("ScrollingFrame")
scroll.Name="ModuleContent"
scroll.BackgroundTransparency=1
scroll.BorderSizePixel=0
scroll.Position=UDim2.new(0,17,0,98)
scroll.Size=UDim2.new(1,-34,1,-112)
scroll.ScrollBarThickness=4
scroll.ScrollBarImageColor3=UI.amber
scroll.CanvasSize=UDim2.new()
scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y
scroll.Parent=main
local contents=Instance.new("Frame")
contents.Size=UDim2.new(1,-8,0,0)
contents.AutomaticSize=Enum.AutomaticSize.Y
contents.BackgroundTransparency=1
contents.Parent=scroll
local contentLayout=Instance.new("UIListLayout")
contentLayout.Padding=UDim.new(0,13)
contentLayout.SortOrder=Enum.SortOrder.LayoutOrder
contentLayout.Parent=contents

local statusPanel=panel(gui,UDim2.new(1,-260,1,-107),UDim2.fromOffset(242,87),UI.bg)
pad(statusPanel,14,13,14,10)
local statusTitle=text(statusPanel,"TACTICAL STATUS",12,UI.amber,true,UDim2.new(),UDim2.new(1,0,0,20))
local statusBody=text(statusPanel,"거점 및 출고 대기",12,UI.white,false,UDim2.new(0,0,0,23),UDim2.new(1,0,0,44))

local toast=panel(gui,UDim2.new(.5,-205,0,104),UDim2.fromOffset(410,78),UI.panel)
toast.Visible=false
toast.ZIndex=50
local toastLabel=text(toast,"",16,UI.white,true,UDim2.new(0,16,0,6),UDim2.new(1,-32,1,-12))
toastLabel.TextXAlignment=Enum.TextXAlignment.Center
toastLabel.ZIndex=51
local toastIndex=0
local function showToast(message,kind)
    toastIndex+=1
    local idx=toastIndex
    toastLabel.Text=tostring(message)
    toastLabel.TextColor3=kind=="error" and UI.red or (kind=="success" and UI.mint or UI.amber)
    toast.Visible=true
    toast.BackgroundTransparency=.05
    task.delay(3.5,function()
        if idx==toastIndex then
            local tween=TweenService:Create(toast,TweenInfo.new(.4),{BackgroundTransparency=1})
            tween:Play()
            tween.Completed:Wait()
            if idx==toastIndex then toast.Visible=false end
        end
    end)
end
local data={cash=0,oil=0,upgrades=0,rate=0,zones={},zone="OMEGA",units=0,unitCap=12,airstrikes=0}
local selected={weapon="pistol",armor="uniform",support="basic",chassis="infantry"}
local isMercenary=false
local activeTab="factory"
local renderedUpgrade=-1
local renderedZone=""
local renderedOwned=-1

local function clearContents()
    for _,item in ipairs(contents:GetChildren()) do
        if item~=contentLayout then item:Destroy() end
    end
end
local function available(spec) return spec.upgrade<=(data.upgrades or 0) end
local function findCurrent(list,id)
    return Config.Find(list,id) or list[1]
end
local function showFactory()
    local topSection=section(contents,"CONSTRUCTION QUEUE","시설을 하나씩 매입하면 10단계마다 새로운 건물이 생성됩니다. 공장 각 설비도 개별적으로 보강됩니다.")
    local index=data.upgrades+1
    local current=Config.UPGRADES[index]
    if current then
        local progress=button(topSection,"다음 업그레이드 구매  ·  $"..Config.Format(current.cost).."\n"..string.format("%02d  %s  /  +$%s/s",index,current.name,Config.Format(current.income)),68,UI.card)
        progress.TextColor3=UI.mint
        progress.MouseButton1Click:Connect(function() remote:FireServer("BUY_UPGRADE") end)
    else
        local done=button(topSection,"60/60  ALL FACTORIES ONLINE  ✓",66,UI.card)
        done.TextColor3=UI.mint
    end
    divider(contents)
    local grid=section(contents,"UPGRADE CATALOGUE   /   60 MODULES","기초 인프라 → 총기 → 방호 장비 → 기갑 → 병영 → 전략 시설")
    for _,spec in ipairs(Config.UPGRADES) do
        local unlocked=spec.id<=data.upgrades
        local nextOne=spec.id==data.upgrades+1
        local b=button(grid,string.format("%02d   %s    %s\n%s  /  +$%s/s",spec.id,spec.name,unlocked and "✓ 건설 완료" or (nextOne and "◆ 건설 가능" or "🔒 순차 해금"),Config.Format(spec.cost),Config.Format(spec.income)),53,nextOne and Color3.fromRGB(38,73,65) or UI.panel)
        b.TextSize=13
        b.TextXAlignment=Enum.TextXAlignment.Left
        pad(b,9,0,9,0)
        b.TextColor3=unlocked and UI.muted or (nextOne and UI.mint or UI.white)
        b.MouseButton1Click:Connect(function()
            if nextOne then remote:FireServer("BUY_UPGRADE")
            elseif unlocked then showToast("이미 건설된 설비입니다.","info")
            else showToast("이전 업그레이드부터 순서대로 건설하세요.","error") end
        end)
    end
end
local function showUnits()
    local intro=section(contents,"BUILD YOUR OWN DIVISION","장비 하나하나에 가격이 붙습니다. 용병은 더 비싸지만 전투 성능이 높습니다. 보병·수송트럭·장갑차·전차가 모두 실제 전장 유닛으로 출고됩니다.")
    local specs={{list=Config.CHASSIS,key="chassis",label="기체 / 병종"},{list=Config.WEAPONS,key="weapon",label="주무장"},{list=Config.ARMORS,key="armor",label="방호 장비"},{list=Config.SUPPORTS,key="support",label="보조 장비"}}
    for _,entry in ipairs(specs) do
        local holder=section(contents,string.upper(entry.label),"선택 버튼을 누르면 해당 장비를 순환합니다.")
        local function labelValue()
            local item=findCurrent(entry.list,selected[entry.key])
            return item.name.."   /  $"..Config.Format(item.price)..(available(item) and "" or "   ["..item.upgrade.."단계 필요]")
        end
        local b=button(holder,"◀  "..labelValue().."  ▶",52,UI.panel)
        b.MouseButton1Click:Connect(function()
            local i=1
            for j,it in ipairs(entry.list) do if it.id==selected[entry.key] then i=j break end end
            i=i%#entry.list+1
            selected[entry.key]=entry.list[i].id
            b.Text="◀  "..labelValue().."  ▶"
            -- Update the order summary when the player changes an equipment slot.
            if _G.__DUNE_UPDATE_ORDER then _G.__DUNE_UPDATE_ORDER() end
        end)
    end
    divider(contents)
    local order=section(contents,"UNIT MANUFACTURING","생산 병력은 기본 가격, 용병은 +65% 가격으로 출고됩니다.")
    local mode=button(order,"모드 : 자체 병력 생산  /  눌러서 용병 전환",48)
    local summary=text(order,"계산 중",14,UI.mint,true,UDim2.new(),UDim2.new(1,0,0,58))
    summary.TextWrapped=true
    _G.__DUNE_UPDATE_ORDER=function()
        local price=Config.LoadoutCost(selected,isMercenary)
        summary.Text="출고 비용  $"..Config.Format(price or 0).."\n운용 한도  "..data.units.." / "..data.unitCap
        mode.Text=isMercenary and "모드 : 용병 계약  /  눌러서 자체 생산 전환" or "모드 : 자체 병력 생산  /  눌러서 용병 전환"
    end
    mode.MouseButton1Click:Connect(function() isMercenary=not isMercenary _G.__DUNE_UPDATE_ORDER() end)
    _G.__DUNE_UPDATE_ORDER()
    local buy=button(order,"부대 출고 / DEPLOY SELECTED CLASS",64,Color3.fromRGB(32,98,77))
    buy.TextColor3=UI.mint
    buy.MouseButton1Click:Connect(function()
        remote:FireServer("DEPLOY",{loadout={weapon=selected.weapon,armor=selected.armor,support=selected.support,chassis=selected.chassis},mercenary=isMercenary})
    end)
    bodyLabel(order,"출고 후 부대는 WAR ROOM에서 선택한 거점을 향해 자동 이동하며 적 부대와 교전합니다. 차량은 현재 AI 전투 유닛이며 직접 운전 기능은 아직 없습니다.")
end
local function showWar()
    section(contents,"THE OIL WAR","전장에 5개의 유전·정유 거점이 있습니다. 한 거점에 병력을 집중시키면 점령 속도가 빨라지고, 점령한 거점은 매초 원유를 생산합니다.")
    local zoneHolder=section(contents,"OBJECTIVE SELECTION","목표를 누르면 내가 출고한 부대 전체의 행군 목적지가 변경됩니다.")
    for _,z in ipairs(data.zones or {}) do
        local chosen=(data.zone==z.id)
        local b=button(zoneHolder,string.format("%s  %s  /  +%s OIL/s\n지배: %s  ·  진행: %s%%",chosen and "◆" or "◇",z.name,z.oil,z.ownerName,z.progress),64,chosen and Color3.fromRGB(42,85,73) or UI.panel)
        b.MouseButton1Click:Connect(function() remote:FireServer("TARGET_ZONE",z.id) end)
    end
    divider(contents)
    local oil=section(contents,"OIL EXPORT CONTRACTS","유전에서 확보한 원유는 한번에 판매할 수 있습니다. 배럴당 $"..Config.OIL_SELL_PRICE..".")
    local sell=button(oil,"현재 원유 전량 출하 / SELL ALL",53,Color3.fromRGB(49,84,89))
    sell.TextColor3=UI.mint
    sell.MouseButton1Click:Connect(function() remote:FireServer("SELL_OIL") end)
    local strike=section(contents,"TACTICAL STRIKE COMMAND","전술 공습: 구매한 이용권 1개 소비. 전략 타격: 57단계 이후 $18,000 + 원유 1,800, 재사용 180초.")
    local air=button(strike,"전술 공습  /  TARGET "..data.zone.."   ["..(data.airstrikes or 0).." CHARGES]",58,UI.card)
    air.MouseButton1Click:Connect(function() remote:FireServer("AIRSTRIKE",data.zone) end)
    local nuke=button(strike,"핵 전략 타격  /  TARGET "..data.zone.."",58,UI.card)
    nuke.TextColor3=UI.amber
    nuke.MouseButton1Click:Connect(function() remote:FireServer("NUKE",data.zone) end)
    bodyLabel(strike,"안전 구역인 플레이어 기지 내부는 PvP 피해에서 제외됩니다. 전투 피해는 전장에 있는 부대와 플레이어에게만 적용됩니다.")
end
local function showShop()
    section(contents,"ROBLOX PREMIUM SUPPLY","구매를 하면 실제 전투/성장 우위를 얻습니다. 랜덤 상자나 확률형 아이템은 없습니다. 실제 로벅스 가격은 Roblox 공식 결제 화면에서 확인하세요.")
    local products={
        {kind="PASS",key="DOUBLE_PRODUCTION",name="2X PRODUCTION",detail="영구적으로 공장 현금 생산량 2배",owned=data.doubleProduction},
        {kind="PASS",key="ELITE_LOGISTICS",name="ELITE LOGISTICS",detail="영구적으로 동시 출격 부대 +4",owned=data.eliteLogistics},
        {kind="PRODUCT",key="CASH_SUPPLY",name="25,000 CASH",detail="즉시 게임머니 $25,000 지급"},
        {kind="PRODUCT",key="OIL_SUPPLY",name="750 OIL BARRELS",detail="즉시 원유 750배럴 지급"},
        {kind="PRODUCT",key="AIRSTRIKE_TOKENS",name="3 AIRSTRIKE TOKENS",detail="거점 전술 공습 3회 추가"},
    }
    for _,p in ipairs(products) do
        local wrapper=section(contents,p.name,p.detail)
        local id=(p.kind=="PASS" and Config.PASSES[p.key] or Config.PRODUCTS[p.key])
        local caption=p.owned and "보유 중 / OWNED" or (id==0 and "구매 준비 중 · 상품 ID 등록 필요" or "로벅스로 구매 / ROBLOX CHECKOUT")
        local b=button(wrapper,caption,51,p.owned and UI.panel or Color3.fromRGB(46,78,70))
        b.TextColor3=p.owned and UI.muted or UI.mint
        b.MouseButton1Click:Connect(function()
            if p.owned then showToast("이미 보유한 영구 상품입니다.","info")
            elseif id==0 then showToast("개발자 상품 ID가 아직 연결되지 않았습니다.","alert")
            else remote:FireServer("PURCHASE",{kind=p.kind,key=p.key}) end
        end)
    end
    bodyLabel(contents,"유료 아이템 지급은 서버가 Roblox 구매 영수증을 검증한 후에만 처리합니다. 현금/원유/공습권은 게임 내 자원이며 실제 돈으로 환전할 수 없습니다.")
end
local function showHelp()
    local s=section(contents,"THE DUNE DOCTRINE","사막 한복판에서 맨손으로 시작해 전략 군수산업을 장악하십시오.")
    bodyLabel(s,"① FACTORY: 생산동 6개와 설비 60개를 순차 해금합니다. 건설하면 생산 속도가 영구적으로 증가하고, 내 기지에 새로운 구조물이 생깁니다.")
    bodyLabel(s,"② ARMORY: 병종(보병/트럭/장갑차/전차), 주무장, 방호 장비, 보조 장비를 조합합니다. 용병을 계약하면 병력 전투 효율을 높일 수 있습니다.")
    bodyLabel(s,"③ WAR ROOM: 목표 유전을 선택합니다. 출고한 병력이 자동으로 진군하고 근거리 적 부대와 싸우며 유전을 점령합니다.")
    bodyLabel(s,"④ ECONOMY: 기지에서 현금이 자동 생산됩니다. 유전에서 얻은 원유는 판매해 빠르게 공장을 확장할 수 있습니다.")
    bodyLabel(s,"⑤ BATTLEFIELD: 내 기지 바깥에서 마우스 왼쪽 클릭으로 지휘관의 기본 개인화기를 발사할 수 있습니다.")
    bodyLabel(s,"⑥ PREMIUM: 게임패스는 영구 혜택, 개발자 상품은 중복 구매 가능한 보급품입니다. 별도 상품 ID와 공개된 가격이 필요합니다.")
    divider(contents)
    local performance=section(contents,"PERFORMANCE / BETA NOTES","현재 서버당 공장 4곳, 중앙 거점 5곳, 자체 제작 전투 유닛, 기본 저장 시스템을 지원합니다.")
    bodyLabel(performance,"[ ] 맵은 절차적 Part 건축 기반입니다. 로고/전차/캐릭터를 Creator Store 검증 모델로 교체하면 완성도를 더 끌어올릴 수 있습니다.")
    bodyLabel(performance,"[ ] 직접 차량 운전, 정교한 보병 애니메이션, 타격별 음향·VFX, 모바일 UI 품질 검수는 다음 제작 단계입니다.")
    bodyLabel(performance,"[ ] 저장 상태는 게임을 공개한 뒤 설정 메뉴에서 Studio API 접근을 허용해야 테스트할 수 있습니다. 운영 중인 실제 게임과 별도 테스트 버전 사용을 권장합니다.")
    if game:GetService("RunService"):IsStudio() then
        local test=button(performance,"STUDIO ONLY: 전체 60단계 건설 및 자금 지급",57,Color3.fromRGB(64,59,91))
        test.MouseButton1Click:Connect(function() remote:FireServer("DEV_COMPLETE") end)
    end
end
local titles={factory={"FACTORY  /  기지 확장","60단계 모듈형 군수 산업단지"},units={"ARMORY  /  병과 설계","무장 × 방호 × 지원 × 차량"},war={"WAR ROOM  /  전략 지휘","거점 점령 · 원유 시장 · 전술 타격"},shop={"PREMIUM SUPPLY","성장 및 전장 우위용 로벅스 보급"},help={"INTELLIGENCE  /  작전 설명","플레이 가이드 및 구현 범위"}}
local function render(tab,keepScroll)
    local oldY=scroll.CanvasPosition.Y
    activeTab=tab or activeTab
    clearContents()
    title.Text=titles[activeTab][1]
    subtitle.Text=titles[activeTab][2]
    for key,b in pairs(navButtons) do
        b.BackgroundColor3=key==activeTab and Color3.fromRGB(41,86,75) or UI.panel
        b.TextColor3=key==activeTab and UI.mint or UI.white
    end
    if activeTab=="factory" then showFactory()
    elseif activeTab=="units" then showUnits()
    elseif activeTab=="war" then showWar()
    elseif activeTab=="shop" then showShop()
    elseif activeTab=="help" then showHelp() end
    scroll.CanvasPosition=Vector2.new(0,keepScroll and oldY or 0)
    renderedUpgrade=data.upgrades
    renderedZone=data.zone
    renderedOwned=data.owned
end
for _,entry in ipairs(navItems) do
    navButtons[entry.id].MouseButton1Click:Connect(function() render(entry.id,false) end)
end
local function setData(nextData)
    local oldUpgrades=data.upgrades
    local oldZone=data.zone
    local oldUnits=data.units
    local oldOwned=data.owned
    data=nextData
    stats.cash.Text="$"..Config.Format(data.cash)
    stats.oil.Text=Config.Format(data.oil)
    stats.rate.Text="$"..Config.Format(data.rate)
    stats.units.Text=data.units.." / "..data.unitCap
    statusBody.Text="업그레이드  "..data.upgrades.." / 60\n거점  "..data.owned.." / 5  ·  공습권  "..data.airstrikes
    if activeTab=="factory" and oldUpgrades~=data.upgrades then render(activeTab,true)
    elseif activeTab=="units" and oldUnits~=data.units and _G.__DUNE_UPDATE_ORDER then _G.__DUNE_UPDATE_ORDER()
    elseif activeTab=="war" and (oldZone~=data.zone or oldOwned~=data.owned) then render(activeTab,true)
    elseif activeTab=="shop" and (oldUpgrades~=data.upgrades) then render(activeTab,true) end
end
remote.OnClientEvent:Connect(function(event,payload)
    if event=="STATE" then setData(payload)
    elseif event=="TOAST" then showToast(payload.message,payload.kind)
    elseif event=="UPGRADE_FX" then
        if payload.step==1 then showToast("새로운 생산동 가동  /  TIER "..payload.tier,"success")
        else showToast("공장 장비 가동 완료  /  "..payload.step.." of 10","success") end
    end
end)
render("factory",false)
remote:FireServer("REQUEST_STATE")
-- Click on the battlefield (not a menu) to use the commander's basic weapon.
local mouse=player:GetMouse()
UserInputService.InputBegan:Connect(function(input,processed)
    if processed or input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
    local character=player.Character
    local root=character and character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    remote:FireServer("SHOOT",mouse.Hit.Position)
end)
print("[DUNE COMMAND INTERFACE] Mounted")
