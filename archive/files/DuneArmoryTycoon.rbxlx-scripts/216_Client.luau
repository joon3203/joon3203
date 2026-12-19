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
local logo=text(top,"DUNE  /  ARMORY",22,UI.amber,true,UDim2.new(),UDim2.new(0,300,0,31))
local strap=text(top,"DESERT INDUSTRIAL WARFARE  •  CONTROL DECK",10,UI.muted,false,UDim2.new(0,1,0,34),UDim2.new(0,340,0,16))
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
local navItems={{id="factory",label="01   FACTORY  /  공장"},{id="units",label="02   ARMORY  /  병과"},{id="war",label="03   WAR ROOM  /  작전"},{id="contracts",label="04   CONTRACTS  /  계약"},{id="shop",label="05   ROBUX  /  보급"},{id="help",label="06   INTEL  /  안내"}}
local navButtons={}
for _,entry in ipairs(navItems) do
    local b=button(nav,entry.label,51,UI.panel)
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
local updateOrder=nil
local activeTab="factory"
local renderedUpgrade=-1
local renderedZone=""
local renderedOwned=-1
local contractSignature=""
local render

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
        local currentResearch=data.research or 0
        if currentResearch<Config.MAX_RESEARCH then
            local level=button(topSection,"R&D / 후속 성장 연구  Lv."..currentResearch.." → "..(currentResearch+1).."\n연구 비용 $"..Config.Format(data.researchCost or 0).."  /  생산량 +12%p",72,Color3.fromRGB(61,45,87))
            level.TextColor3=UI.white
            level.MouseButton1Click:Connect(function() remote:FireServer("BUY_RESEARCH") end)
        else
            bodyLabel(topSection,"모든 후속 연구 과제를 완료했습니다.")
        end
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
            if updateOrder then updateOrder() end
        end)
    end
    divider(contents)
    local order=section(contents,"UNIT MANUFACTURING","생산 병력은 기본 가격, 용병은 +65% 가격으로 출고됩니다.")
    local mode=button(order,"모드 : 자체 병력 생산  /  눌러서 용병 전환",48)
    local summary=text(order,"계산 중",14,UI.mint,true,UDim2.new(),UDim2.new(1,0,0,58))
    summary.TextWrapped=true
    updateOrder=function()
        local price=Config.LoadoutCost(selected,isMercenary)
        summary.Text="출고 비용  $"..Config.Format(price or 0).."\n운용 한도  "..data.units.." / "..data.unitCap
        mode.Text=isMercenary and "모드 : 용병 계약  /  눌러서 자체 생산 전환" or "모드 : 자체 병력 생산  /  눌러서 용병 전환"
    end
    mode.MouseButton1Click:Connect(function() isMercenary=not isMercenary updateOrder() end)
    updateOrder()
    local buy=button(order,"부대 출고 / DEPLOY SELECTED CLASS",64,Color3.fromRGB(32,98,77))
    buy.TextColor3=UI.mint
    buy.MouseButton1Click:Connect(function()
        remote:FireServer("DEPLOY",{loadout={weapon=selected.weapon,armor=selected.armor,support=selected.support,chassis=selected.chassis},mercenary=isMercenary})
    end)
    bodyLabel(order,"출고 후 부대는 WAR ROOM에서 선택한 거점을 향해 자동 이동하며 적 부대와 교전합니다. 차량은 현재 AI 전투 유닛이며 직접 운전 기능은 아직 없습니다.")
    divider(contents)
    local presets=section(contents,"SAVE YOUR LOADOUT / 병과 프리셋","자신만의 병과를 3개 슬롯에 저장하고, 다음 접속에서도 다시 불러올 수 있습니다.")
    for i=1,3 do
        local saved=(data.presets or {})[tostring(i)]
        local row=Instance.new("Frame")
        row.BackgroundTransparency=1
        row.Size=UDim2.new(1,0,0,50)
        row.Parent=presets
        local load=button(row,"SLOT "..i.."  /  "..(saved and "불러오기" or "비어 있음"),47,UI.panel)
        load.Size=UDim2.new(.49,0,0,47)
        load.MouseButton1Click:Connect(function()
            if not saved then showToast("먼저 병과를 저장하세요.","error") return end
            selected={weapon=saved.weapon,armor=saved.armor,support=saved.support,chassis=saved.chassis}
            showToast("병과 "..i.."번 슬롯을 불러왔습니다.","success")
            render("units",true)
        end)
        local saveButton=button(row,"현재 병과 저장  /  "..i,47,Color3.fromRGB(41,83,72))
        saveButton.Size=UDim2.new(.49,0,0,47)
        saveButton.Position=UDim2.new(.51,0,0,0)
        saveButton.MouseButton1Click:Connect(function()
            remote:FireServer("SAVE_PRESET",{slot=i,loadout={weapon=selected.weapon,armor=selected.armor,support=selected.support,chassis=selected.chassis}})
        end)
    end
end
local function showWar()
    section(contents,"THE OIL WAR","전장에 5개의 유전·정유 거점이 있습니다. 한 거점에 병력을 집중시키면 점령 속도가 빨라지고, 점령한 거점은 매초 원유를 생산합니다.")
    local tacticalMap=section(contents,"SATELLITE TACTICAL GRID","거점 마커를 클릭해 공격 목표를 지정할 수 있습니다. 청록색은 아군 점령지, 적색은 타인 점령지입니다.")
    local map=Instance.new("Frame")
    map.Name="StrategicMap"
    map.Size=UDim2.new(1,0,0,255)
    map.BackgroundColor3=Color3.fromRGB(25,42,44)
    map.BorderSizePixel=0
    map.Parent=tacticalMap
    corner(map,9)
    stroke(map,UI.border,1.3)
    for i=1,5 do
        local h=Instance.new("Frame")
        h.BackgroundColor3=Color3.fromRGB(43,69,68)
        h.BorderSizePixel=0
        h.BackgroundTransparency=.25
        h.Size=UDim2.new(1,0,0,1)
        h.Position=UDim2.new(0,0,i/6,0)
        h.Parent=map
        local v=Instance.new("Frame")
        v.BackgroundColor3=h.BackgroundColor3
        v.BackgroundTransparency=.25
        v.BorderSizePixel=0
        v.Size=UDim2.new(0,1,1,0)
        v.Position=UDim2.new(i/6,0,0,0)
        v.Parent=map
    end
    local pips={ALPHA="A",BRAVO="B",CHARLIE="C",DELTA="D",OMEGA="Ω"}
    for _,cfg in ipairs(Config.ZONES) do
        local ownerId=0
        for _,z in ipairs(data.zones or {}) do if z.id==cfg.id then ownerId=z.ownerId break end end
        local chosen=data.zone==cfg.id
        local color=ownerId==0 and UI.amber or (ownerId==player.UserId and UI.mint or UI.red)
        local marker=button(map,pips[cfg.id]..(chosen and " ◆" or ""),43,Color3.fromRGB(36,56,60))
        marker.TextColor3=color
        marker.Size=UDim2.fromOffset(58,43)
        marker.Position=UDim2.new(.5+cfg.pos.X/390,-29,.5+cfg.pos.Z/390,-22)
        marker.ZIndex=5
        marker.MouseButton1Click:Connect(function() remote:FireServer("TARGET_ZONE",cfg.id) end)
    end
    local bottom=text(map,"DUNE SATLINK  /  LIVE OBJECTIVE CONTROL",10,UI.muted,true,UDim2.new(0,11,1,-27),UDim2.new(1,-22,0,18))
    bottom.TextXAlignment=Enum.TextXAlignment.Center
    local zoneHolder=section(contents,"OBJECTIVE SELECTION","목표를 누르면 내가 출고한 부대 전체의 행군 목적지가 변경됩니다.")
    for _,z in ipairs(data.zones or {}) do
        local chosen=(data.zone==z.id)
        local b=button(zoneHolder,string.format("%s  %s  /  +%s OIL/s\n지배: %s  ·  진행: %s%%",chosen and "◆" or "◇",z.name,z.oil,z.ownerName,z.progress),64,chosen and Color3.fromRGB(42,85,73) or UI.panel)
        b.MouseButton1Click:Connect(function() remote:FireServer("TARGET_ZONE",z.id) end)
    end
    divider(contents)
    local tactics=section(contents,"DIVISION DOCTRINE / 부대 지휘","모든 출격 유닛의 진군 및 전투 방식을 조절할 수 있습니다.")
    local orders={{"ATTACK","진격 · 목표 거점 공격"},{"DEFEND","방어 · 목표 거점 주둔"},{"REGROUP","후퇴 · 공장 앞 재집결"}}
    for _,entry in ipairs(orders) do
        local active=data.order==entry[1]
        local b=button(tactics,(active and "◆ " or "◇ ")..entry[2],43,active and Color3.fromRGB(36,80,64) or UI.panel)
        b.MouseButton1Click:Connect(function() remote:FireServer("SET_ORDER",entry[1]) end)
    end
    local shape=section(contents,"FORMATION / 부대 대형","부대의 목표 위치 오프셋이 변경됩니다.")
    for _,entry in ipairs({{"WEDGE","쐐기형"},{"LINE","횡대"},{"COLUMN","종대"}}) do
        local active=data.formation==entry[1]
        local b=button(shape,(active and "◆ " or "◇ ")..entry[2],42,active and Color3.fromRGB(41,81,78) or UI.panel)
        b.MouseButton1Click:Connect(function() remote:FireServer("SET_FORMATION",entry[1]) end)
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
local function showContracts()
    section(contents,"CONTRACT EXCHANGE / 반복 작전 계약","단순 자동 생산 외에도 병력 생산, 원유 수출, 거점 점령, 교전 실적으로 보상을 받습니다. 서버가 실적을 검증합니다.")
    for _,spec in ipairs(Config.CONTRACT_TYPES) do
        local contract=(data.contracts or {})[spec.id] or {level=1,progress=0}
        local goal=Config.ContractGoal(spec,contract.level)
        local reward=Config.ContractReward(spec,contract.level)
        local block=section(contents,spec.name.."  ·  LV "..contract.level,spec.description)
        local ready=contract.progress>=goal
        local b=button(block,string.format("%s   %s / %s %s\n계약 보상  $%s",ready and "◆ 수령 가능" or "◇ 진행 중",Config.Format(contract.progress),Config.Format(goal),spec.unit,Config.Format(reward)),66,ready and Color3.fromRGB(41,93,70) or UI.panel)
        b.TextColor3=ready and UI.mint or UI.white
        b.MouseButton1Click:Connect(function()
            if ready then remote:FireServer("CLAIM_CONTRACT",spec.id)
            else showToast("계약 목표 달성 후 보상을 받을 수 있습니다.","info") end
        end)
    end
    divider(contents)
    bodyLabel(contents,"계약은 최대 100레벨까지 반복됩니다. 동시 진행할 수 있으며, 저장된 실적은 재접속 후에도 유지됩니다.")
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
    bodyLabel(s,"⑥ CONTRACTS: 부대 생산·원유 출하·거점 점령·격파 실적으로 반복 보상을 획득합니다.")
    bodyLabel(s,"⑦ R&D: 60개 공장을 모두 완공하면 후속 연구로 생산량을 더 증폭시킵니다.")
    bodyLabel(s,"⑧ PREMIUM: 게임패스는 영구 혜택, 개발자 상품은 중복 구매 가능한 보급품입니다. 별도 상품 ID와 공개된 가격이 필요합니다.")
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
local titles={factory={"FACTORY  /  기지 확장","60개 설비 + 후속 연구"},units={"ARMORY  /  병과 설계","무장 × 방호 × 지원 × 차량"},war={"WAR ROOM  /  전략 지휘","거점 점령 · 전술 대형 · 타격"},contracts={"CONTRACT EXCHANGE  /  작전 계약","반복 미션으로 추가 운영자금 확보"},shop={"PREMIUM SUPPLY","성장 및 전장 우위용 로벅스 보급"},help={"INTELLIGENCE  /  작전 설명","플레이 가이드 및 구현 범위"}}
render = function(tab,keepScroll)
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
    elseif activeTab=="contracts" then showContracts()
    elseif activeTab=="shop" then showShop()
    elseif activeTab=="help" then showHelp() end
    scroll.CanvasPosition=Vector2.new(0,keepScroll and oldY or 0)
    renderedUpgrade=data.upgrades
    renderedZone=data.zone
    renderedOwned=data.owned
    if activeTab=="contracts" then
        contractSignature=game:GetService("HttpService"):JSONEncode(data.contracts or {})
    end
end
for _,entry in ipairs(navItems) do
    navButtons[entry.id].MouseButton1Click:Connect(function() render(entry.id,false) end)
end
local function setData(nextData)
    local oldUpgrades=data.upgrades
    local oldResearch=data.research
    local oldOrder=data.order
    local oldFormation=data.formation
    local oldZone=data.zone
    local oldUnits=data.units
    local oldOwned=data.owned
    data=nextData
    stats.cash.Text="$"..Config.Format(data.cash)
    stats.oil.Text=Config.Format(data.oil)
    stats.rate.Text="$"..Config.Format(data.rate)
    stats.units.Text=data.units.." / "..data.unitCap
    statusBody.Text="공장  "..data.upgrades.." / 60  ·  R&D "..(data.research or 0).."\n거점  "..data.owned.." / 5  ·  공습권  "..data.airstrikes
    if activeTab=="factory" and (oldUpgrades~=data.upgrades or oldResearch~=data.research) then render(activeTab,true)
    elseif activeTab=="units" and oldUnits~=data.units and updateOrder then updateOrder()
    elseif activeTab=="war" and (oldZone~=data.zone or oldOwned~=data.owned or oldOrder~=data.order or oldFormation~=data.formation) then render(activeTab,true)
    elseif activeTab=="contracts" and contractSignature~=game:GetService("HttpService"):JSONEncode(data.contracts or {}) then render(activeTab,true)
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
-- On small screens the desktop sidebar is replaced by compact bottom navigation.
local mobileBar=panel(gui,UDim2.new(0,8,1,-58),UDim2.new(1,-16,0,51),UI.bg)
mobileBar.Visible=false
local navShort={"FACT","ARM","WAR","JOBS","R$","HELP"}
for i,entry in ipairs(navItems) do
    local b=button(mobileBar,navShort[i],43,UI.panel)
    b.Position=UDim2.new((i-1)/#navItems,3,0,4)
    b.Size=UDim2.new(1/#navItems,-6,0,43)
    b.TextSize=11
    b.MouseButton1Click:Connect(function() render(entry.id,false) end)
end
local closed=false
local function applyLayout()
    local cam=workspace.CurrentCamera
    if not cam then return end
    local v=cam.ViewportSize
    local mobile=v.X<850
    scale.Scale=mobile and 1 or math.clamp(math.min(v.X/1280,v.Y/800),.68,1.2)
    sidebar.Visible=not mobile and not closed
    mobileBar.Visible=mobile and not closed
    main.Visible=not closed
    if mobile then
        top.Position=UDim2.new(0,8,0,7)
        top.Size=UDim2.new(1,-16,0,73)
        main.Position=UDim2.new(0,8,0,89)
        main.Size=UDim2.new(1,-16,1,-156)
        statusPanel.Visible=false
        top:FindFirstChildOfClass("UIPadding").PaddingLeft=UDim.new(0,10)
        logo.Text="DUNE"
        logo.TextSize=19
        logo.Size=UDim2.new(.32,0,0,31)
        strap.Visible=false
        for _,entry in ipairs(names) do
            local box=top:FindFirstChild(entry[1])
            box.Visible=entry[1]=="cash" or entry[1]=="oil"
            if box.Visible then
                box.Size=UDim2.new(.23,0,0,52)
                box.Position=entry[1]=="cash" and UDim2.new(.49,0,0,0) or UDim2.new(.74,0,0,0)
                stats[entry[1]].TextSize=17
            end
        end
    else
        top.Position=UDim2.new(0,16,0,14)
        top.Size=UDim2.new(1,-32,0,74)
        main.Position=UDim2.new(0,218,0,101)
        main.Size=UDim2.fromOffset(490,655)
        statusPanel.Visible=not closed
        logo.Text="DUNE  /  ARMORY"
        logo.TextSize=22
        logo.Size=UDim2.fromOffset(300,31)
        strap.Visible=true
        for i,entry in ipairs(names) do
            local box=top:FindFirstChild(entry[1])
            box.Visible=true
            box.Position=UDim2.new(1,-i*177+20,0,0)
            box.Size=UDim2.fromOffset(163,53)
            stats[entry[1]].TextSize=21
        end
    end
end
applyLayout()
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyLayout) end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    applyLayout()
    if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyLayout) end
end)
-- The command UI is collapsible so battle remains visible on phones and laptops.
local toggle=button(gui,"HIDE HUD",45,Color3.fromRGB(59,70,74))
toggle.Size=UDim2.fromOffset(105,43)
toggle.Position=UDim2.new(1,-122,0,89)
toggle.ZIndex=17
local function showHud(enabled)
    closed=not enabled
    main.Visible=enabled
    sidebar.Visible=enabled and workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X>=850
    mobileBar.Visible=enabled and workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X<850
    statusPanel.Visible=enabled and workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X>=850
    toggle.Text=enabled and "HIDE HUD" or "OPEN HUD"
end
toggle.MouseButton1Click:Connect(function() showHud(closed) end)
UserInputService.InputBegan:Connect(function(input,processed)
    if not processed and input.KeyCode==Enum.KeyCode.M then showHud(closed) end
end)
-- Mobile battlefield input: game UI uses its own buttons, avoiding aim taps on menus.
if UserInputService.TouchEnabled then
    local fire=button(gui,"FIRE",68,Color3.fromRGB(110,62,43))
    fire.Size=UDim2.fromOffset(85,68)
    fire.Position=UDim2.new(1,-96,1,-142)
    fire.ZIndex=15
    fire.MouseButton1Click:Connect(function()
        local camera=workspace.CurrentCamera
        if not camera then return end
        local v=camera.ViewportSize
        local ray=camera:ViewportPointToRay(v.X/2,v.Y/2)
        remote:FireServer("SHOOT",ray.Origin+ray.Direction*120)
    end)
end
print("[DUNE COMMAND v1.1] Tactical HUD / presets / contracts / mobile navigation mounted")
