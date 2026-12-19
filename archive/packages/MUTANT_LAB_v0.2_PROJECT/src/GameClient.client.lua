-- MUTANT LAB · CLIENT UI · v0.2
-- No forced purchase prompts. Prices are requested from Roblox product metadata.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage:WaitForChild("ML_Config"))
local remotes = ReplicatedStorage:WaitForChild("ML_Remotes")
local request = remotes:WaitForChild("Request")
local response = remotes:WaitForChild("Response")
local player = Players.LocalPlayer

local BG = Color3.fromRGB(15,22,39)
local PANEL = Color3.fromRGB(24,34,54)
local PANEL_LIGHT = Color3.fromRGB(33,46,69)
local TEXT = Color3.fromRGB(233,247,255)
local MUTED = Color3.fromRGB(157,183,204)
local CYAN = Color3.fromRGB(68,237,222)
local PINK = Color3.fromRGB(252,117,198)
local GOLD = Color3.fromRGB(255,210,101)
local state
local page="EGGS"
local toastVersion=0

local function ui(class, parent, props)
    local obj=Instance.new(class)
    for key,value in pairs(props or {}) do obj[key]=value end
    obj.Parent=parent
    return obj
end
local function corner(obj, radius)
    ui("UICorner",obj,{CornerRadius=UDim.new(0,radius or 12)})
    return obj
end
local function stroke(obj,color,thick,transparency)
    return ui("UIStroke",obj,{Color=color or CYAN,Thickness=thick or 1,Transparency=transparency or 0.55})
end
local function label(parent,text,size,color,font,position,dimensions)
    return ui("TextLabel",parent,{
        BackgroundTransparency=1,Text=text,TextSize=size or 18,Font=font or Enum.Font.Gotham,
        TextColor3=color or TEXT,TextXAlignment=Enum.TextXAlignment.Left,
        TextYAlignment=Enum.TextYAlignment.Center,TextWrapped=true,
        Position=position or UDim2.fromOffset(0,0),Size=dimensions or UDim2.fromScale(1,1),
    })
end
local function button(parent,text,at,size,color,callback)
    local b=ui("TextButton",parent,{
        Name="Button",Position=at or UDim2.new(),Size=size or UDim2.fromOffset(130,42),
        BackgroundColor3=color or CYAN,AutoButtonColor=true,
        Text=text,TextSize=16,Font=Enum.Font.GothamBold,
        TextColor3=Color3.fromRGB(15,25,42),TextWrapped=true,
    })
    corner(b,10)
    if callback then b.Activated:Connect(callback) end
    return b
end
local function formatInt(n)
    n=math.floor(tonumber(n) or 0)
    local s=tostring(n)
    while true do
        local r,k=s:gsub("^(%-?%d+)(%d%d%d)","%1,%2")
        s=r
        if k==0 then break end
    end
    return s
end
local function getCreature(kind)
    return Config.Creatures[kind] or Config.Creatures.Blobbit
end

local screen=ui("ScreenGui",player:WaitForChild("PlayerGui"),{
    Name="MUTANT_LAB_UI",ResetOnSpawn=false,IgnoreGuiInset=true,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling,DisplayOrder=42,
})
local root=ui("Frame",screen,{Name="HUD",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local scale=ui("UIScale",root,{Scale=1})
local function resize()
    local cam=workspace.CurrentCamera
    if not cam then return end
    local viewport=cam.ViewportSize
    local s=math.clamp(math.min(viewport.X/1050,viewport.Y/700),0.64,1.08)
    scale.Scale=s
end
resize()
if workspace.CurrentCamera then
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
end

local top=ui("Frame",root,{
    Name="StatusBar",Size=UDim2.fromOffset(380,131),Position=UDim2.fromOffset(18,18),
    BackgroundColor3=BG,BackgroundTransparency=0.08,
})
corner(top,17) stroke(top,CYAN,1.3,0.6)
label(top,"MUTANT",23,CYAN,Enum.Font.GothamBlack,UDim2.fromOffset(18,8),UDim2.fromOffset(128,31))
label(top,"LAB  /  RESEARCH 01",15,TEXT,Enum.Font.GothamBold,UDim2.fromOffset(138,10),UDim2.fromOffset(225,27))
ui("Frame",top,{Position=UDim2.fromOffset(18,43),Size=UDim2.fromOffset(344,1),BackgroundColor3=Color3.fromRGB(51,78,95),BorderSizePixel=0})
local dnaLabel=label(top,"DNA  160",23,TEXT,Enum.Font.GothamBold,UDim2.fromOffset(18,53),UDim2.fromOffset(203,33))
local styleLabel=label(top,"✦  0 STYLE",17,GOLD,Enum.Font.GothamBold,UDim2.fromOffset(214,53),UDim2.fromOffset(164,33))
local powerLabel=label(top,"수집 배율 ×1.00",15,MUTED,Enum.Font.Gotham,UDim2.fromOffset(18,96),UDim2.fromOffset(290,26))
local saveIndicator=label(top,"",12,MUTED,Enum.Font.Gotham,UDim2.fromOffset(262,96),UDim2.fromOffset(108,25))
saveIndicator.TextXAlignment=Enum.TextXAlignment.Right

local dock=ui("Frame",root,{
    Name="MenuDock",AnchorPoint=Vector2.new(0.5,1),Position=UDim2.new(0.5,0,1,-21),
    Size=UDim2.fromOffset(580,75),BackgroundColor3=BG,BackgroundTransparency=0.1,
})
corner(dock,16) stroke(dock,CYAN,1.2,0.55)
ui("UIListLayout",dock,{
    FillDirection=Enum.FillDirection.Horizontal,HorizontalAlignment=Enum.HorizontalAlignment.Center,
    VerticalAlignment=Enum.VerticalAlignment.Center,Padding=UDim.new(0,10),
})
ui("UIPadding",dock,{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12)})

local modal=ui("Frame",root,{
    Name="Modal",AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.48),
    Size=UDim2.fromOffset(740,530),BackgroundColor3=BG,Visible=false,
})
corner(modal,20) stroke(modal,CYAN,1.5,0.42)
local gradient=ui("UIGradient",modal,{
    Color=ColorSequence.new(Color3.fromRGB(23,35,60),Color3.fromRGB(12,20,33)),Rotation=90,
})
local modalTitle=label(modal,"",26,TEXT,Enum.Font.GothamBlack,UDim2.fromOffset(25,14),UDim2.fromOffset(640,48))
local subTitle=label(modal,"",14,MUTED,Enum.Font.Gotham,UDim2.fromOffset(25,61),UDim2.fromOffset(680,25))
button(modal,"×",UDim2.new(1,-58,0,18),UDim2.fromOffset(39,39),PINK,function()
    modal.Visible=false
end)
local content=ui("ScrollingFrame",modal,{
    Name="Content",Position=UDim2.fromOffset(21,100),Size=UDim2.new(1,-42,1,-124),
    BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=5,
    ScrollBarImageColor3=CYAN,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,
})
ui("UIListLayout",content,{Padding=UDim.new(0,11),SortOrder=Enum.SortOrder.LayoutOrder})
ui("UIPadding",content,{PaddingBottom=UDim.new(0,12),PaddingRight=UDim.new(0,8)})

local function card(titleText,desc,color,height)
    local cardFrame=ui("Frame",content,{
        BackgroundColor3=PANEL,Size=UDim2.new(1,-11,0,height or 92),BorderSizePixel=0,
    })
    corner(cardFrame,13) stroke(cardFrame,color,1,0.72)
    local bar=ui("Frame",cardFrame,{BackgroundColor3=color,BorderSizePixel=0,Position=UDim2.fromOffset(0,12),Size=UDim2.fromOffset(4,(height or 92)-24)})
    corner(bar,2)
    label(cardFrame,titleText,19,TEXT,Enum.Font.GothamBold,UDim2.fromOffset(18,12),UDim2.new(1,-185,0,31))
    label(cardFrame,desc,13,MUTED,Enum.Font.Gotham,UDim2.fromOffset(18,44),UDim2.new(1,-200,0,(height or 92)-50))
    return cardFrame
end
local function clearCards()
    for _,child in ipairs(content:GetChildren()) do
        if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
    end
    content.CanvasPosition=Vector2.new(0,0)
end
local pageNames={
    EGGS={"캡슐 부화", "DNA만 사용 · Robux 구매 불가 · 모든 개별 결과 확률 공개"},
    PETS={"실험체 보관함", "최대 3마리 장착 · 같은 종류 3마리로 확정 융합"},
    ZONES={"연구 구역", "DNA로 신규 구역을 해금하면 더 많은 DNA를 얻을 수 있어"},
    SHOP={"스타일 스토어", "확정 지급 아이템 · 무료 뽑기와 분리 · Robux 결제는 선택사항"},
}

local function promptDeveloperProduct(productName)
    local id=Config.Products[productName]
    if type(id)~="number" or id<=0 then
        return false,"Creator Hub에서 상품 ID를 연결해야 구매할 수 있어."
    end
    local ok,err=pcall(function()
        MarketplaceService:PromptProductPurchase(player,id)
    end)
    return ok,err
end
local function promptPass(passName)
    local id=Config.Passes[passName]
    if type(id)~="number" or id<=0 then
        return false,"Creator Hub에서 패스 ID를 연결해야 구매할 수 있어."
    end
    local ok,err=pcall(function()
        MarketplaceService:PromptGamePassPurchase(player,id)
    end)
    return ok,err
end

local toastBox=ui("Frame",root,{
    AnchorPoint=Vector2.new(0.5,0),Position=UDim2.new(0.5,0,0,20),Size=UDim2.fromOffset(495,53),
    BackgroundColor3=PANEL_LIGHT,Visible=false,
})
corner(toastBox,12) stroke(toastBox,CYAN,1,0.3)
local toastText=label(toastBox,"",16,TEXT,Enum.Font.GothamBold,UDim2.fromOffset(14,7),UDim2.new(1,-28,1,-14))
toastText.TextXAlignment=Enum.TextXAlignment.Center
local function showToast(message)
    toastVersion=toastVersion+1
    local id=toastVersion
    toastText.Text=tostring(message)
    toastBox.Visible=true
    task.delay(3.2,function()
        if toastVersion==id then toastBox.Visible=false end
    end)
end

local priceCache={}
local function priceFor(id,kind,btn,baseLabel)
    if type(id)~="number" or id<=0 then
        btn.Text="상품 ID 연결 필요"
        btn.BackgroundColor3=Color3.fromRGB(94,101,115)
        return
    end
    if priceCache[tostring(id).."/"..kind] then
        btn.Text=baseLabel.." · "..priceCache[tostring(id).."/"..kind].." R$"
        return
    end
    btn.Text="가격 확인 중…"
    task.spawn(function()
        local ok,info=pcall(function()
            return MarketplaceService:GetProductInfo(id,kind=="pass" and Enum.InfoType.GamePass or Enum.InfoType.Product)
        end)
        if not btn.Parent then return end
        if ok and info and info.PriceInRobux then
            priceCache[tostring(id).."/"..kind]=tostring(info.PriceInRobux)
            btn.Text=baseLabel.." · "..tostring(info.PriceInRobux).." R$"
        else
            btn.Text=baseLabel.." · 가격은 Roblox 창에서 확인"
        end
    end)
end

local function renderEggs()
    for _,egg in ipairs(Config.Eggs) do
        local list={}
        for _,drop in ipairs(egg.drops) do
            local meta=getCreature(drop[1])
            table.insert(list,meta.name.." "..drop[2].."%")
        end
        local item=card(egg.name,"개별 확률: "..table.concat(list,"  ·  "),egg.color,114)
        local can=state and state.dna>=egg.cost
        local b=button(item,formatInt(egg.cost).." DNA",UDim2.new(1,-169,0,36),UDim2.fromOffset(150,43),
            can and egg.color or Color3.fromRGB(95,116,133),function()
                request:FireServer("Hatch",egg.id)
            end)
        label(item,"100% 무료 플레이 재화",12,MUTED,Enum.Font.Gotham,
            UDim2.new(1,-185,0,85),UDim2.fromOffset(180,20))
    end
end

local function renderPets()
    if not state or #state.pets==0 then
        local f=card("아직 실험체가 없어!","DNA를 수집하고 캡슐을 열면 여기에서 장착과 융합을 할 수 있어.",CYAN,96)
        button(f,"캡슐 열기",UDim2.new(1,-163,0,31),UDim2.fromOffset(139,43),CYAN,function()
            page="EGGS" request:FireServer("Sync")
        end)
        return
    end
    local counts={}
    for _,p in ipairs(state.pets) do counts[p.kind]=(counts[p.kind] or 0)+1 end
    local summary=card("보유: "..#state.pets.." / 400", "장착: "..#state.equipped.." / 3   ·   같은 종류 3개를 모으면 다음 종으로 진화",CYAN,78)
    local shown={}
    for _,pet in ipairs(state.pets) do
        local info=getCreature(pet.kind)
        local equipped=false
        for _,id in ipairs(state.equipped) do if id==pet.uid then equipped=true break end end
        local key=pet.kind
        local item=card(info.name.."  ·  "..info.rarity,"DNA 배율 기여: +"..string.format("%.1f",info.power*0.2).."  ·  보유 "..counts[key].."마리",info.color,88)
        button(item,equipped and "장착 해제" or "장착",UDim2.new(1,-155,0,23),UDim2.fromOffset(138,42),
            equipped and Color3.fromRGB(135,151,179) or info.color,function()
                request:FireServer(equipped and "Unequip" or "Equip",pet.uid)
            end)
        if not shown[key] and Config.Fusion[key] then
            shown[key]=true
            local f=card("융합: "..info.name.." ×3",counts[key]>=3 and
                "확정 진화 → "..getCreature(Config.Fusion[key]).name or "3마리가 모이면 진화 가능",
                PINK,85)
            local fuseButton=button(f,counts[key]>=3 and "융합하기" or (""..counts[key].." / 3"),
                UDim2.new(1,-155,0,22),UDim2.fromOffset(138,40),
                counts[key]>=3 and PINK or Color3.fromRGB(91,105,127),function()
                    if counts[key]>=3 then request:FireServer("Fusion",key) end
                end)
        end
    end
end

local function renderZones()
    for _,zone in ipairs(Config.Zones) do
        local unlocked=state and state.unlockedZones[zone.id]
        local f=card(zone.name, "채굴 기준: +"..zone.gain.." DNA / 1회 · 실험체 배율 적용"..(unlocked and " · 해금 완료" or " · 미해금"),zone.color,98)
        button(f,unlocked and "이동" or (formatInt(zone.cost).." DNA"),
            UDim2.new(1,-164,0,27),UDim2.fromOffset(145,44),zone.color,function()
                request:FireServer("Travel",zone.id)
            end)
    end
end

local function renderShop()
    local free=card("✨ STYLE CRYSTALS","Robux로 구매한 스타일 크리스탈은 정해진 장식 구매에만 사용돼. DNA 및 캡슐에는 사용할 수 없어.",GOLD,106)
    for _,row in ipairs({
        {"STYLE_SMALL","스타일 크리스탈 ×100",100},
        {"STYLE_MEDIUM","스타일 크리스탈 ×450",450},
        {"STYLE_LARGE","스타일 크리스탈 ×1200",1200},
    }) do
        local key,name,qty=row[1],row[2],row[3]
        local item=card(name,"받는 수량 확정: "..qty.."개  ·  뽑기 이용 불가",GOLD,87)
        local b=button(item,"구매 정보",UDim2.new(1,-215,0,21),UDim2.fromOffset(195,44),GOLD,function()
            local ok,err=promptDeveloperProduct(key)
            if not ok then showToast(err) end
        end)
        priceFor(Config.Products[key],"product",b,"구매")
    end
    local header=card("✦ 영구 게임 패스","내 계정에 영구 적용되는 확정형 꾸미기 패스야. DNA 채굴 배율이나 뽑기 확률에는 영향이 없어.",CYAN,97)
    for _,info in ipairs({
        {"VIP_GLOW","VIP 연구원 오라","황금 VIP 칭호 + 캐릭터 외형 표시"},
        {"PRISM_TRAIL","프리즘 이동 궤적","이동 시 무지갯빛 궤적 표시"},
    }) do
        local key,name,desc=info[1],info[2],info[3]
        local owned=state and state.passes[key]
        local item=card(name,desc,CYAN,88)
        local b=button(item,owned and "보유 중" or "구매 정보",UDim2.new(1,-215,0,21),UDim2.fromOffset(195,44),
            owned and Color3.fromRGB(93,139,153) or CYAN,function()
                if owned then showToast("이미 소유한 영구 패스야.") return end
                local ok,err=promptPass(key)
                if not ok then showToast(err) end
            end)
        if not owned then priceFor(Config.Passes[key],"pass",b,"구매") end
    end
    local styleHead=card("🎨 확정형 오라 스킨","구매 전에 결과와 비용을 확인할 수 있어. 모든 스킨은 장식 기능만 제공해.",PINK,89)
    for _,style in ipairs(Config.Styles) do
        local owned=state and state.ownedStyles[style.id]
        local active=state and state.activeStyle==style.id
        local text=active and "사용 중" or (owned and "장착" or (style.cost.." ✦"))
        local item=card(style.name,(owned and "이미 소유한 외형" or "받는 외형 확정").." · "..(style.cost==0 and "기본 지급" or style.cost.." 스타일 크리스탈"),style.color,82)
        button(item,text,UDim2.new(1,-156,0,20),UDim2.fromOffset(137,41),style.color,function()
            if active then return end
            request:FireServer(owned and "ApplyStyle" or "BuyStyle",style.id)
        end)
    end
end

local renderers={EGGS=renderEggs,PETS=renderPets,ZONES=renderZones,SHOP=renderShop}
local function render()
    if not modal.Visible then return end
    clearCards()
    local meta=pageNames[page]
    modalTitle.Text=meta[1]
    subTitle.Text=meta[2]
    renderers[page]()
end
local function showPage(which)
    page=which
    modal.Visible=true
    render()
end
for _,row in ipairs({
    {"EGGS","캡슐",CYAN},{"PETS","실험체",Color3.fromRGB(120,234,160)},
    {"ZONES","구역 이동",Color3.fromRGB(181,135,255)},{"SHOP","스타일 상점",GOLD},
}) do
    local key,title,color=row[1],row[2],row[3]
    local b=button(dock,title,UDim2.fromOffset(0,0),UDim2.fromOffset(128,53),color,function()
        showPage(key)
    end)
    b.LayoutOrder=({EGGS=1,PETS=2,ZONES=3,SHOP=4})[key]
end

local hatchLayer=ui("Frame",root,{
    Name="HatchCelebration",BackgroundColor3=Color3.fromRGB(6,13,32),BackgroundTransparency=0.10,
    Size=UDim2.fromScale(1,1),Visible=false,ZIndex=20,
})
local hatchText=label(hatchLayer,"",43,TEXT,Enum.Font.GothamBlack,
    UDim2.fromScale(0.10,0.36),UDim2.fromScale(0.8,0.25))
hatchText.TextXAlignment=Enum.TextXAlignment.Center
hatchText.TextScaled=true
local hatchSub=label(hatchLayer,"",20,CYAN,Enum.Font.GothamBold,
    UDim2.fromScale(0.12,0.60),UDim2.fromScale(0.76,0.10))
hatchSub.TextXAlignment=Enum.TextXAlignment.Center
local hatchCount=0
local function hatchReveal(reward)
    hatchCount=hatchCount+1
    local current=hatchCount
    local info=getCreature(reward.kind)
    hatchText.Text="✦  "..info.name.."  ✦"
    hatchText.TextColor3=info.color
    hatchSub.Text=(reward.egg or "캡슐").."  ·  "..info.rarity.."  ·  보관함에 추가!"
    hatchLayer.Visible=true
    hatchText.TextTransparency=1
    hatchSub.TextTransparency=1
    TweenService:Create(hatchText,TweenInfo.new(0.3,Enum.EasingStyle.Back),{TextTransparency=0}):Play()
    TweenService:Create(hatchSub,TweenInfo.new(0.45),{TextTransparency=0}):Play()
    task.delay(2.15,function()
        if current==hatchCount then hatchLayer.Visible=false end
    end)
end

local updateMission = function() end
local function updateHUD()
    if not state then return end
    dnaLabel.Text="DNA  "..formatInt(state.dna)
    styleLabel.Text="✦  "..formatInt(state.styleCrystals).." STYLE"
    powerLabel.Text="수집 배율  ×"..string.format("%.2f",state.multiplier or 1).."    |    부화 "..formatInt(state.hatched)
    saveIndicator.Text=state.saveEnabled and "● 저장 연결" or "● 저장 불가"
    saveIndicator.TextColor3=state.saveEnabled and Color3.fromRGB(122,239,156) or PINK
end

response.OnClientEvent:Connect(function(action,a,b)
    if action=="State" then
        state=a
        updateHUD()
        updateMission()
        if b then showToast(b) end
        if modal.Visible then render() end
    elseif action=="Toast" then
        showToast(a)
    elseif action=="Open" then
        showPage(a=="PETS" and "PETS" or "SHOP")
    elseif action=="Hatch" then
        hatchReveal(a)
    end
end)

-- Prominent FIRST-MINUTE OBJECTIVE, not a static E-key explanation.
local mission=ui("Frame",root,{
    Name="FirstMinuteMission",BackgroundColor3=BG,BackgroundTransparency=0.06,
    AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-21,0,20),
    Size=UDim2.fromOffset(335,210),
})
corner(mission,16) stroke(mission,GOLD,1.4,0.26)
label(mission,"RESEARCH DIRECTIVE",14,GOLD,Enum.Font.GothamBlack,
    UDim2.fromOffset(16,13),UDim2.fromOffset(300,27))
local missionTitle=label(mission,"01 / DNA를 모으세요",20,TEXT,Enum.Font.GothamBold,
    UDim2.fromOffset(16,45),UDim2.fromOffset(300,39))
local missionDesc=label(mission,"아래 버튼이나 장치 근처의 [E]로 DNA 추출",13,MUTED,Enum.Font.Gotham,
    UDim2.fromOffset(16,83),UDim2.fromOffset(303,31))
local harvestBtn=button(mission,"⚡ DNA 추출",UDim2.fromOffset(16,124),UDim2.fromOffset(303,59),CYAN,function()
    local target="LAB"
    local char=player.Character
    local hrp=char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        local best=math.huge
        for _,zone in ipairs(Config.Zones) do
            local delta=(zone.position-hrp.Position).Magnitude
            if delta<best then best=delta target=zone.id end
        end
    end
    request:FireServer("ManualHarvest",target)
end)
local hint=label(mission,"[E] 추출기 · 캡슐 · 포탈 · 상점과 상호작용",12,MUTED,Enum.Font.Gotham,
    UDim2.fromOffset(16,184),UDim2.fromOffset(308,22))
updateMission = function()
    if not state then return end
    if (state.hatched or 0)==0 then
        if state.dna>=40 then
            missionTitle.Text="02 / 첫 캡슐을 열어보세요"
            missionDesc.Text="아래 [캡슐] 버튼 → SPORE 캡슐 (40 DNA)"
            harvestBtn.Text="⚡ DNA 더 모으기"
            harvestBtn.BackgroundColor3=GOLD
        else
            missionTitle.Text="01 / DNA를 모으세요"
            missionDesc.Text="[E] 또는 추출 버튼 · 캡슐은 DNA 40부터!"
            harvestBtn.Text="⚡ DNA 추출"
            harvestBtn.BackgroundColor3=CYAN
        end
    elseif #(state.pets or {})>0 then
        missionTitle.Text="03 / 실험체와 함께 성장"
        missionDesc.Text="실험체가 자동 장착! DNA 배율이 증가했어."
        harvestBtn.Text="⚡ 계속 DNA 추출"
        harvestBtn.BackgroundColor3=CYAN
    end
end

-- Studio DataStores can answer slowly; retry until the server's player profile is loaded.
task.spawn(function()
    for attempt=1,20 do
        if state then return end
        request:FireServer("Sync")
        task.wait(1.5)
    end
    if not state then showToast("연결 지연: Studio의 Output 오류를 확인해줘.") end
end)
print("[MUTANT LAB] CLIENT UI READY v0.2")
