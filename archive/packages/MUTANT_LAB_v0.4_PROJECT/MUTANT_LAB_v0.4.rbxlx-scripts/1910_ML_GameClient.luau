-- MUTANT LAB 0.3 · Korean-first playable tutorial & responsive interface
-- The server validates every purchase, reward, and direct-world interaction.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
-- Create a visible bootstrap indicator BEFORE waiting on server components.
-- If a server script crashes or a place is opened incorrectly, players see instructions
-- instead of a blank screen full of unresponsive props.
local playerGui = player:WaitForChild("PlayerGui")
local bootGui = Instance.new("ScreenGui")
bootGui.Name = "ML_StartupDiagnostics"
bootGui.DisplayOrder = 90
bootGui.ResetOnSpawn = false
bootGui.IgnoreGuiInset = true
bootGui.Parent = playerGui
local bootText = Instance.new("TextLabel")
bootText.Name = "Status"
bootText.AnchorPoint = Vector2.new(0.5,0)
bootText.Position = UDim2.new(0.5,0,0,25)
bootText.Size = UDim2.new(0.9,0,0,64)
bootText.BackgroundColor3 = Color3.fromRGB(17,28,44)
bootText.BackgroundTransparency = 0.06
bootText.BorderSizePixel = 0
bootText.TextColor3 = Color3.fromRGB(242,250,255)
bootText.Font = Enum.Font.GothamBold
bootText.TextScaled = true
bootText.TextWrapped = true
bootText.Text = "돌연변이 연구소 · 서버 연결 중…"
bootText.Parent = bootGui
local bootCorner = Instance.new("UICorner")
bootCorner.CornerRadius = UDim.new(0,12)
bootCorner.Parent = bootText
local configModule = ReplicatedStorage:WaitForChild("ML_Config",12)
local remotes = ReplicatedStorage:WaitForChild("ML_Remotes",12)
if not configModule or not remotes then
    bootText.Text = "실행 오류: 게임 서버가 시작되지 않았습니다. F9 → 서버 탭의 빨간 오류를 확인하세요."
    warn("[MUTANT LAB] Missing ML_Config or ML_Remotes. Check ML_GameServer Output errors.")
    return
end
local Config = require(configModule)
local request = remotes:WaitForChild("Request",8)
local response = remotes:WaitForChild("Response",8)
if not request or not response then
    bootText.Text = "연결 오류: 통신 장치가 없습니다. F9 콘솔에서 서버 스크립트를 확인하세요."
    return
end
local world = workspace:FindFirstChild("MUTANT_LAB_WORLD")
if not world then
    bootText.Text = "맵 로딩 중…  (MUTANT_LAB_WORLD)"
    world = workspace:WaitForChild("MUTANT_LAB_WORLD",8)
end
if not world then
    warn("[MUTANT LAB] World missing: map prompts disabled, UI can still work.")
end

local C = {
    dark=Color3.fromRGB(12,20,34), bg=Color3.fromRGB(17,28,44),
    surface=Color3.fromRGB(25,41,60), surface2=Color3.fromRGB(35,53,74),
    border=Color3.fromRGB(61,95,109), mint=Color3.fromRGB(71,239,206),
    yellow=Color3.fromRGB(255,207,101), pink=Color3.fromRGB(250,137,194),
    purple=Color3.fromRGB(193,148,255), white=Color3.fromRGB(242,250,255),
    muted=Color3.fromRGB(167,193,208), red=Color3.fromRGB(255,140,148),
}
local current, page, initialShown, noticeNumber = nil, nil, false, 0
local stage, nextAction = -1, nil
local nearestPrompt = nil
local worldPrompts = {}
for _,desc in ipairs(world and world:GetDescendants() or {}) do
    if desc:IsA("ProximityPrompt") and desc.Parent and desc.Parent:IsA("BasePart")
        and string.sub(desc.Parent.Name,1,4)=="ACT_" then
        table.insert(worldPrompts,desc)
    end
end

local function new(class,parent,props)
    local item=Instance.new(class)
    for key,val in pairs(props or {}) do item[key]=val end
    item.Parent=parent
    return item
end
local function rounded(item,r) new("UICorner",item,{CornerRadius=UDim.new(0,r or 12)}) return item end
local function outline(item,color,opacity,weight)
    new("UIStroke",item,{Color=color or C.border,Transparency=opacity or 0.25,Thickness=weight or 1})
    return item
end
local function text(parent,value,size,color,bold,props)
    local t=new("TextLabel",parent,{
        BackgroundTransparency=1,Text=tostring(value),TextColor3=color or C.white,
        TextSize=size or 17,Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,
        TextWrapped=true,Size=UDim2.new(1,0,0,30),
    })
    for k,v in pairs(props or {}) do t[k]=v end
    return t
end
local function btn(parent,title,color,callback,props)
    local b=new("TextButton",parent,{
        Text=title,TextSize=16,Font=Enum.Font.GothamBold,TextWrapped=true,
        TextColor3=C.dark,BackgroundColor3=color or C.mint,AutoButtonColor=true,
        Size=UDim2.fromOffset(154,47),BorderSizePixel=0,
    })
    for k,v in pairs(props or {}) do b[k]=v end
    rounded(b,12)
    if callback then b.Activated:Connect(callback) end
    return b
end
local function frame(parent,name,color,props)
    local f=new("Frame",parent,{Name=name or "Panel",BackgroundColor3=color or C.bg,BorderSizePixel=0})
    for k,v in pairs(props or {}) do f[k]=v end
    rounded(f,15)
    return f
end
local function fmt(num)
    local str=tostring(math.floor(tonumber(num) or 0))
    while true do
        local s,n=str:gsub("^(%-?%d+)(%d%d%d)","%1,%2")
        str=s
        if n==0 then break end
    end
    return str
end
local function rarity(kind)
    local names={COMMON="일반",UNCOMMON="고급",RARE="희귀",EPIC="영웅",LEGENDARY="전설",MYTHIC="신화",CELESTIAL="천상"}
    local metadata=Config.Creatures[kind] or Config.Creatures.Blobbit
    return names[metadata.rarity] or "일반"
end
local clickTimes={}
local function cooldownClick(key,period)
    local now=os.clock()
    if now-(clickTimes[key] or -100)<(period or .35) then return false end
    clickTimes[key]=now
    return true
end
local function send(action,value)
    if not current then return end
    if not cooldownClick(action..tostring(value),.25) then return end
    request:FireServer(action,value)
end
local screen=new("ScreenGui",playerGui,{
    Name="MUTANT_LAB_KR_UI",ResetOnSpawn=false,IgnoreGuiInset=true,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling,DisplayOrder=40,
})
local hud=new("Frame",screen,{Name="Interface",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local function pill(parent,name,width)
    local f=frame(parent,name,C.dark,{Size=UDim2.fromOffset(width,41),BackgroundTransparency=.06})
    outline(f,C.border,.35)
    return f
end
-- Left status strip
local top=frame(hud,"상태 표시",C.dark,{Position=UDim2.fromOffset(17,17),Size=UDim2.fromOffset(309,132),BackgroundTransparency=.04})
outline(top,C.mint,.48,1.2)
text(top,"돌연변이 연구소",22,C.mint,true,{Position=UDim2.fromOffset(16,7),Size=UDim2.fromOffset(258,29)})
text(top,"DNA를 모아 실험체를 진화시키세요",12,C.muted,false,{Position=UDim2.fromOffset(16,35),Size=UDim2.fromOffset(275,22)})
new("Frame",top,{BackgroundColor3=C.border,BorderSizePixel=0,Position=UDim2.fromOffset(15,65),Size=UDim2.fromOffset(279,1)})
local dnaText=text(top,"DNA  0",22,C.white,true,{Position=UDim2.fromOffset(16,68),Size=UDim2.fromOffset(280,32)})
local rateText=text(top,"채집량  ×1.00   |   부화 0회",13,C.muted,false,{Position=UDim2.fromOffset(17,101),Size=UDim2.fromOffset(273,22)})
local saveText=text(hud,"서버에 연결 중…",12,C.yellow,false,{
    Position=UDim2.fromOffset(23,157),Size=UDim2.fromOffset(295,21),
})
-- Mission panel. Button is always a meaningful contextual action.
local quest=frame(hud,"목표 안내",C.dark,{
    AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-18,0,17),Size=UDim2.fromOffset(347,224),BackgroundTransparency=.025,
})
outline(quest,C.yellow,.20,1.3)
text(quest,"처음 하는 연구원을 위한 안내",13,C.yellow,true,{Position=UDim2.fromOffset(16,9),Size=UDim2.fromOffset(310,24)})
local questTitle=text(quest,"게임 데이터를 불러오는 중…",20,C.white,true,{
    Position=UDim2.fromOffset(16,39),Size=UDim2.fromOffset(315,38),
})
local questDesc=text(quest,"",14,C.muted,false,{
    Position=UDim2.fromOffset(16,78),Size=UDim2.fromOffset(312,47),
})
local progressBack=frame(quest,"진행도",C.surface2,{Position=UDim2.fromOffset(16,129),Size=UDim2.fromOffset(315,7)})
local progressFill=frame(progressBack,"게이지",C.mint,{Size=UDim2.fromScale(0.05,1)})
local questBtn=btn(quest,"게임 시작",C.mint,function()
    if nextAction then nextAction() end
end,{Position=UDim2.fromOffset(16,148),Size=UDim2.fromOffset(315,55),TextSize=18})
-- Bottom action bar: one-click access without walking into the correct room.
local dock=frame(hud,"메뉴",C.dark,{
    AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-16),
    Size=UDim2.fromOffset(676,78),BackgroundTransparency=.04,
})
outline(dock,C.border,.35)
new("UIPadding",dock,{PaddingLeft=UDim.new(0,9),PaddingRight=UDim.new(0,9),PaddingTop=UDim.new(0,10),PaddingBottom=UDim.new(0,10)})
local dockLayout=new("UIListLayout",dock,{
    FillDirection=Enum.FillDirection.Horizontal,HorizontalAlignment=Enum.HorizontalAlignment.Center,
    VerticalAlignment=Enum.VerticalAlignment.Center,Padding=UDim.new(0,9),SortOrder=Enum.SortOrder.LayoutOrder,
})
local openPage -- forward reference
local function harvest()
    if not current then return end
    local zone="LAB"
    local character=player.Character
    local hrp=character and character:FindFirstChild("HumanoidRootPart")
    if hrp then
        local closest=math.huge
        for _,z in ipairs(Config.Zones) do
            local distance=(z.position-hrp.Position).Magnitude
            if distance<closest then closest=distance zone=z.id end
        end
    end
    send("ManualHarvest",zone)
end
local actionData={
    {"채집하기","HARVEST",C.mint}, {"캡슐 뽑기","EGGS",C.yellow},
    {"실험체","PETS",Color3.fromRGB(120,231,167)},
    {"연구 구역","ZONES",C.purple},{"꾸미기 상점","SHOP",C.pink},
}
for i,item in ipairs(actionData) do
    local key=item[2]
    local b=btn(dock,item[1],item[3],function()
        if key=="HARVEST" then harvest() else openPage(key) end
    end,{Size=UDim2.fromOffset(123,55),LayoutOrder=i,TextSize=15})
end
-- Nearby actionable device (for mobile and users who don't know E)
local near=frame(hud,"주변 장치",C.dark,{
    AnchorPoint=Vector2.new(1,1),Position=UDim2.new(1,-18,1,-113),
    Size=UDim2.fromOffset(315,94),Visible=false,BackgroundTransparency=.06,
})
outline(near,C.mint,.25)
local nearName=text(near,"장치",15,C.white,true,{Position=UDim2.fromOffset(12,8),Size=UDim2.fromOffset(290,25)})
local nearButton=btn(near,"[E] 이 장치 사용",C.mint,function()
    if nearestPrompt then send("Interact",nearestPrompt) end
end,{Position=UDim2.fromOffset(12,37),Size=UDim2.fromOffset(291,45),TextSize=16})
local focus=new("Highlight",workspace,{Name="ML_내주변장치_표시",FillTransparency=1,OutlineColor=C.mint,OutlineTransparency=.15,Enabled=false})

-- Modal UI with fixed scroll, crisp typography, and easy navigation.
local shade=new("Frame",hud,{Name="배경",BackgroundColor3=C.dark,BackgroundTransparency=.32,Size=UDim2.fromScale(1,1),Visible=false,ZIndex=5})
local dialog=frame(hud,"메뉴창",C.bg,{
    AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.48),
    Size=UDim2.fromOffset(760,545),Visible=false,ZIndex=6,
})
outline(dialog,C.mint,.28,1.5)
local dialogScale=new("UIScale",dialog,{Scale=1})
local dialogTitle=text(dialog,"",25,C.white,true,{Position=UDim2.fromOffset(23,11),Size=UDim2.fromOffset(650,39),ZIndex=7})
local dialogDesc=text(dialog,"",14,C.muted,false,{Position=UDim2.fromOffset(23,53),Size=UDim2.fromOffset(690,29),ZIndex=7})
btn(dialog,"닫기",C.pink,function() dialog.Visible=false shade.Visible=false page=nil end,{
    Position=UDim2.fromOffset(667,14),Size=UDim2.fromOffset(72,38),ZIndex=7,TextSize=14,
})
new("Frame",dialog,{BackgroundColor3=C.border,BorderSizePixel=0,Position=UDim2.fromOffset(23,90),Size=UDim2.fromOffset(712,1)})
local list=new("ScrollingFrame",dialog,{
    Position=UDim2.fromOffset(19,103),Size=UDim2.fromOffset(725,424),
    BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,
    ScrollBarThickness=6,ScrollBarImageColor3=C.mint,ZIndex=7,
})
new("UIListLayout",list,{Padding=UDim.new(0,10),SortOrder=Enum.SortOrder.LayoutOrder})
new("UIPadding",list,{PaddingBottom=UDim.new(0,15),PaddingRight=UDim.new(0,10)})
local pageMeta={
    EGGS={"캡슐 부화","DNA로만 뽑을 수 있어요. 결과는 확률적으로 정해집니다."},
    PETS={"실험체 관리","장착하면 DNA 채집량이 증가해요. 같은 실험체 3마리는 확정 진화해요."},
    ZONES={"새로운 연구 구역","DNA로 연구 구역을 열면 한번에 더 많은 DNA를 모을 수 있어요."},
    SHOP={"꾸미기 상점","확정된 꾸미기 상품만 판매합니다. 유료 상품은 성장과 뽑기 확률에 영향을 주지 않아요."},
    HELP={"게임 방법","돌연변이 연구소에서 해야 할 일을 차근차근 알려드릴게요."},
}
local function clearItems()
    for _,child in ipairs(list:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    list.CanvasPosition=Vector2.zero
end
local function card(title,desc,color,height)
    local row=frame(list,"항목",C.surface,{
        Size=UDim2.new(1,-10,0,height or 97),BorderSizePixel=0,LayoutOrder=#list:GetChildren(),ZIndex=7,
    })
    outline(row,color or C.border,.72)
    new("Frame",row,{Position=UDim2.fromOffset(0,12),Size=UDim2.fromOffset(4,(height or 97)-24),BackgroundColor3=color or C.mint,BorderSizePixel=0,ZIndex=8})
    text(row,title,19,C.white,true,{Position=UDim2.fromOffset(18,10),Size=UDim2.new(1,-224,0,33),ZIndex=8})
    text(row,desc,13,C.muted,false,{Position=UDim2.fromOffset(18,43),Size=UDim2.new(1,-221,0,(height or 97)-49),ZIndex=8})
    return row
end
local function rowButton(row,title,color,callback)
    return btn(row,title,color,callback,{
        AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-15,.5,0),
        Size=UDim2.fromOffset(184,47),TextSize=15,ZIndex=9,
    })
end
local function giveMessage(value)
    noticeNumber=noticeNumber+1
    local id=noticeNumber
    local f=screen:FindFirstChild("ML_Notice")
    if f then f:Destroy() end
    f=frame(screen,"ML_Notice",C.surface2,{
        AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,20),
        Size=UDim2.fromOffset(470,55),ZIndex=35,BackgroundTransparency=.01,
    })
    outline(f,C.mint,.2)
    local t=text(f,value,16,C.white,true,{Position=UDim2.fromOffset(12,5),Size=UDim2.new(1,-24,1,-10),ZIndex=36,TextXAlignment=Enum.TextXAlignment.Center})
    task.delay(3.15,function() if noticeNumber==id and f.Parent then f:Destroy() end end)
end
local function buyDeveloper(key)
    if not current or not current.saveEnabled then
        giveMessage("Studio 연습 모드·저장 오류 상태에서는 Robux 구매를 사용할 수 없어요.")
        return
    end
    local id=Config.Products[key]
    if not id or id==0 then giveMessage("이 상품은 아직 판매 준비 중이에요.") return end
    local ok=pcall(function() MarketplaceService:PromptProductPurchase(player,id) end)
    if not ok then giveMessage("구매 화면을 열지 못했어요. 나중에 다시 해주세요.") end
end
local function buyPass(key)
    if not current or not current.saveEnabled then
        giveMessage("Studio 연습 모드·저장 오류 상태에서는 Robux 구매를 사용할 수 없어요.")
        return
    end
    local id=Config.Passes[key]
    if not id or id==0 then giveMessage("이 패스는 아직 판매 준비 중이에요.") return end
    local ok=pcall(function() MarketplaceService:PromptGamePassPurchase(player,id) end)
    if not ok then giveMessage("구매 화면을 열지 못했어요. 나중에 다시 해주세요.") end
end
local function showPrice(button,id,infoType,caption)
    if not id or id==0 then
        button.Text="판매 준비 중"
        button.BackgroundColor3=C.muted
        return
    end
    button.Text="가격 불러오는 중"
    task.spawn(function()
        local ok,info=pcall(function() return MarketplaceService:GetProductInfo(id,infoType) end)
        if not button.Parent then return end
        if ok and info and info.PriceInRobux then
            button.Text=caption.." · "..fmt(info.PriceInRobux).." R$"
        else
            button.Text=caption.." · 가격 확인"
        end
    end)
end
local function renderPage()
    if not page or not current then return end
    clearItems()
    dialogTitle.Text=pageMeta[page][1]
    dialogDesc.Text=pageMeta[page][2]
    if page=="EGGS" then
        for _,egg in ipairs(Config.Eggs) do
            local result={}
            for _,p in ipairs(egg.drops) do
                table.insert(result,Config.Creatures[p[1]].name.." "..p[2].."%")
            end
            local row=card(egg.name,"등장 확률: "..table.concat(result," / "),egg.color,115)
            local ready=current.dna>=egg.cost
            rowButton(row,fmt(egg.cost).." DNA로 부화",ready and egg.color or C.muted,function()
                if current.dna<egg.cost then
                    giveMessage("DNA가 "..fmt(egg.cost-current.dna).." 부족해요. 아래 채집하기를 눌러보세요.")
                    return
                end
                send("Hatch",egg.id)
            end)
        end
    elseif page=="PETS" then
        local counts={}
        for _,pet in ipairs(current.pets) do counts[pet.kind]=(counts[pet.kind] or 0)+1 end
        if #current.pets==0 then
            local row=card("아직 실험체가 없어요","캡슐 부화 → 실험체 획득 → 여기서 장착. 첫 캡슐은 40 DNA예요.",C.mint,106)
            rowButton(row,"캡슐 부화하러 가기",C.yellow,function() openPage("EGGS") end)
        else
            local row=card("실험체 "..#current.pets.."마리 보유","장착 중 "..#current.equipped.."/3마리 · 장착한 실험체가 DNA 채집을 돕습니다.",C.mint,92)
            local used={}
            for _,pet in ipairs(current.pets) do
                local info=Config.Creatures[pet.kind]
                local equipped=false
                for _,uid in ipairs(current.equipped) do if uid==pet.uid then equipped=true break end end
                local f=card(info.name.."  ·  "..rarity(pet.kind),
                    "채집량 보너스 +"..string.format("%.1f",info.power*20).."%  |  보유 "..counts[pet.kind].."마리",
                    info.color,91)
                rowButton(f,equipped and "장착 해제" or "장착하기",equipped and C.muted or C.mint,function()
                    send(equipped and "Unequip" or "Equip",pet.uid)
                end)
                if not used[pet.kind] and Config.Fusion[pet.kind] then
                    used[pet.kind]=true
                    local nextInfo=Config.Creatures[Config.Fusion[pet.kind]]
                    local count=counts[pet.kind]
                    local fusion=card(info.name.." 3마리 → "..nextInfo.name,
                        "현재 "..count.."/3마리. 융합하면 3마리가 사라지고 상위 실험체 1마리를 얻어요.",C.pink,99)
                    rowButton(fusion,count>=3 and "3마리 융합하기" or "3마리 필요",count>=3 and C.pink or C.muted,function()
                        if count>=3 then send("Fusion",pet.kind) else giveMessage("같은 실험체 3마리가 필요해요.") end
                    end)
                end
            end
        end
    elseif page=="ZONES" then
        for _,zone in ipairs(Config.Zones) do
            local owned=current.unlockedZones[zone.id]==true
            local row=card(zone.name,"이곳에서 채집 시 1회 기본 +"..fmt(zone.gain).." DNA  |  "..(owned and "방문 가능" or "해금 필요"),zone.color,99)
            rowButton(row,owned and "이 구역으로 이동" or (fmt(zone.cost).." DNA로 해금"),zone.color,function()
                if not owned and current.dna<zone.cost then
                    giveMessage("이 구역을 열려면 DNA가 "..fmt(zone.cost-current.dna).." 더 필요해요.")
                else
                    send("Travel",zone.id)
                end
            end)
        end
    elseif page=="SHOP" then
        card("꾸미기 전용 재화 · "..fmt(current.styleCrystals).." 크리스탈",
            "유료 크리스탈로 꾸미기 아이템만 살 수 있어요. DNA와 실험체 뽑기에는 쓰지 못해요.",C.yellow,94)
        for _,entry in ipairs({
            {"STYLE_SMALL","스타일 크리스탈 100개",100},
            {"STYLE_MEDIUM","스타일 크리스탈 450개",450},
            {"STYLE_LARGE","스타일 크리스탈 1200개",1200},
        }) do
            local row=card(entry[2],"구매하면 확정 지급 · 뽑기 재화로 사용 불가",C.yellow,90)
            local b=rowButton(row,"가격 확인",C.yellow,function() buyDeveloper(entry[1]) end)
            showPrice(b,Config.Products[entry[1]],Enum.InfoType.Product,"구매")
        end
        for _,entry in ipairs({
            {"VIP_GLOW","VIP 연구원 오라","금색 이름표 · 영구 보유"},
            {"PRISM_TRAIL","프리즘 이동 효과","무지개 이동 흔적 · 영구 보유"},
        }) do
            local owned=current.passes[entry[1]]
            local row=card(entry[2],entry[3],C.purple,93)
            local b=rowButton(row,owned and "이미 보유함" or "가격 확인",owned and C.muted or C.purple,function()
                if not owned then buyPass(entry[1]) end
            end)
            if not owned then showPrice(b,Config.Passes[entry[1]],Enum.InfoType.GamePass,"구매") end
        end
        for _,skin in ipairs(Config.Styles) do
            local owned=current.ownedStyles[skin.id]
            local active=current.activeStyle==skin.id
            local row=card(skin.name,"확정형 오라 스킨  |  "..(skin.cost==0 and "기본 지급" or fmt(skin.cost).." 꾸미기 크리스탈"),skin.color,86)
            rowButton(row,active and "사용 중" or (owned and "장착하기" or "구매하기"),active and C.muted or skin.color,function()
                if active then return end
                if not owned and current.styleCrystals<skin.cost then
                    giveMessage("꾸미기 크리스탈이 부족해요.")
                    return
                end
                send(owned and "ApplyStyle" or "BuyStyle",skin.id)
            end)
        end
    elseif page=="HELP" then
        local rows={
            {"1단계 · DNA 채집","화면 아래 [채집하기] 또는 맵 속 초록빛 광석 근처에서 [E]를 누르세요."},
            {"2단계 · 캡슐 부화","DNA 40개로 첫 캡슐을 열어 나만의 실험체를 얻으세요."},
            {"3단계 · 실험체 장착","아래 [실험체]에서 장착하세요. 장착할수록 채집량이 많아져요."},
            {"4단계 · 확정 진화","같은 종류의 실험체를 3마리 모아 한 단계 높은 실험체로 합성하세요."},
            {"5단계 · 새로운 연구 구역","DNA 800개를 모아 돌연변이 정원을 해금하면 채집 효율이 높아집니다."},
        }
        for _,a in ipairs(rows) do card(a[1],a[2],C.mint,83) end
    end
end
openPage=function(which)
    if not current then giveMessage("데이터를 불러오는 중이에요.") return end
    page=which
    shade.Visible=true
    dialog.Visible=true
    renderPage()
end

-- First-launch: give the purpose and the buttons explicitly.
local intro=frame(hud,"시작 안내",C.dark,{
    AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.49),Size=UDim2.fromOffset(620,454),
    Visible=false,ZIndex=20,
})
outline(intro,C.mint,.10,2)
local introScale=new("UIScale",intro,{Scale=1})
text(intro,"MUTANT LAB",15,C.mint,true,{Position=UDim2.fromOffset(28,22),Size=UDim2.fromOffset(500,29),ZIndex=21})
text(intro,"괴물을 뽑고, 키우고, 진화시키자!",29,C.white,true,{
    Position=UDim2.fromOffset(28,54),Size=UDim2.fromOffset(565,62),ZIndex=21,
})
text(intro,"목표: 최상위 실험체를 모아 모든 연구 구역을 열어보세요.",15,C.muted,false,{
    Position=UDim2.fromOffset(28,114),Size=UDim2.fromOffset(550,39),ZIndex=21,
})
local introRows={
    {"01   DNA 채집","아래 '채집하기'로 DNA를 모으세요.",C.mint},
    {"02   실험체 뽑기","DNA 40개로 캡슐을 열어보세요.",C.yellow},
    {"03   장착하고 성장","실험체를 장착해 채집 속도를 높이세요.",C.purple},
}
for i,row in ipairs(introRows) do
    local r=frame(intro,"단계",C.surface,{Position=UDim2.fromOffset(27,153+(i-1)*69),Size=UDim2.fromOffset(565,61),ZIndex=21})
    new("Frame",r,{Position=UDim2.fromOffset(0,9),Size=UDim2.fromOffset(4,43),BackgroundColor3=row[3],BorderSizePixel=0,ZIndex=22})
    text(r,row[1],17,row[3],true,{Position=UDim2.fromOffset(16,4),Size=UDim2.fromOffset(210,28),ZIndex=22})
    text(r,row[2],14,C.muted,false,{Position=UDim2.fromOffset(16,32),Size=UDim2.fromOffset(530,23),ZIndex=22})
end
local introShade=new("Frame",hud,{BackgroundColor3=C.dark,BackgroundTransparency=.19,Size=UDim2.fromScale(1,1),ZIndex=19,Visible=false})
btn(intro,"연구 시작하기",C.mint,function()
    intro.Visible=false
    introShade.Visible=false
end,{Position=UDim2.fromOffset(28,374),Size=UDim2.fromOffset(563,56),ZIndex=22,TextSize=20})
local helpButton=btn(hud,"? 게임 설명",C.surface2,function() openPage("HELP") end,{
    Position=UDim2.fromOffset(19,185),Size=UDim2.fromOffset(136,37),
    TextColor3=C.white,TextSize=14,
})

local celebration=frame(hud,"부화 결과",C.dark,{
    AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.49),Size=UDim2.fromOffset(520,220),
    ZIndex=27,Visible=false,
})
outline(celebration,C.mint,.18,2)
local revealTitle=text(celebration,"새 실험체 발견!",22,C.yellow,true,{
    Position=UDim2.fromOffset(20,19),Size=UDim2.fromOffset(480,34),TextXAlignment=Enum.TextXAlignment.Center,ZIndex=28,
})
local revealName=text(celebration,"",34,C.white,true,{
    Position=UDim2.fromOffset(20,64),Size=UDim2.fromOffset(480,65),TextXAlignment=Enum.TextXAlignment.Center,ZIndex=28,
})
local revealFooter=text(celebration,"",15,C.muted,false,{
    Position=UDim2.fromOffset(16,142),Size=UDim2.fromOffset(488,30),TextXAlignment=Enum.TextXAlignment.Center,ZIndex=28,
})
local revealNumber=0
local function reveal(data)
    revealNumber=revealNumber+1
    local id=revealNumber
    local info=Config.Creatures[data.kind] or Config.Creatures.Blobbit
    revealName.Text=info.name
    revealName.TextColor3=info.color
    revealFooter.Text=rarity(data.kind).." 등급  ·  실험체 메뉴에서 장착하세요!"
    celebration.Visible=true
    revealName.TextTransparency=1
    TweenService:Create(revealName,TweenInfo.new(.3,Enum.EasingStyle.Back),{TextTransparency=0}):Play()
    task.delay(2.65,function() if id==revealNumber then celebration.Visible=false end end)
end

local function setQuest()
    if not current then return end
    local harvested=current.harvested or 0
    local hatched=current.hatched or 0
    local equipped=#(current.equipped or {})
    local grove=current.unlockedZones.GROVE
    local title,explain,cta,progress,act
    if harvested<3 and hatched==0 then
        stage=1
        title="1 / 3   DNA 세 번 채집하기"
        explain="초록 광석에서 [E], 또는 아래 채집하기 버튼!   ("..harvested.."/3)"
        cta="DNA 채집하기   +16"
        progress=harvested/3
        act=harvest
    elseif hatched==0 then
        stage=2
        title="2 / 3   첫 실험체 뽑기"
        explain="DNA 40개로 '스포어 캡슐'을 부화시키세요."
        cta="캡슐 부화하러 가기"
        progress=2/3
        act=function() openPage("EGGS") end
    elseif equipped==0 and #current.pets>0 then
        stage=3
        title="3 / 3   실험체 장착하기"
        explain="얻은 실험체를 장착하면 DNA를 더 많이 모아요."
        cta="실험체 장착하러 가기"
        progress=.92
        act=function() openPage("PETS") end
    elseif not grove then
        stage=4
        title="다음 목표   돌연변이 정원 해금"
        explain="800 DNA를 모아 두 번째 연구 구역으로 이동하세요."
        cta="구역 해금 / 이동"
        progress=math.clamp(current.dna/800,0,1)
        act=function() openPage("ZONES") end
    else
        stage=5
        title="다음 목표   전설 실험체 만들기"
        explain="DNA를 모아 캡슐을 부화하고 같은 실험체 3개를 합치세요."
        cta="실험체 융합 / 관리"
        progress=1
        act=function() openPage("PETS") end
    end
    questTitle.Text=title
    questDesc.Text=explain
    questBtn.Text=cta
    nextAction=act
    TweenService:Create(progressFill,TweenInfo.new(.2),{Size=UDim2.fromScale(math.max(.02,progress),1)}):Play()
end
local function updateState(newState,tip)
    if type(newState)~="table" then
        bootText.Text="서버 응답이 올바르지 않습니다. F9 콘솔을 확인하세요."
        return
    end
    current=newState
    if bootGui.Parent then bootGui:Destroy() end
    dnaText.Text="DNA   "..fmt(current.dna)
    rateText.Text="채집량 ×"..string.format("%.2f",current.multiplier or 1).."   |   부화 "..fmt(current.hatched).."회"
    saveText.Text=current.saveEnabled and "● 진행 상황 자동 저장" or "● 연습 모드 · 현재 플레이 가능 (재접속 시 초기화)"
    saveText.TextColor3=current.saveEnabled and C.mint or C.yellow
    setQuest()
    if page then renderPage() end
    if tip then giveMessage(tip) end
    if not initialShown then
        initialShown=true
        if (current.harvested or 0)==0 and (current.hatched or 0)==0 then
            introShade.Visible=true
            intro.Visible=true
        else
            giveMessage("돌아온 걸 환영해요! 오른쪽 위 목표를 확인하세요.")
        end
    end
end
response.OnClientEvent:Connect(function(op,a,b)
    local ok,err=pcall(function()
        if op=="State" then
            updateState(a,b)
        elseif op=="Toast" then
            giveMessage(a)
        elseif op=="Open" then
            openPage(a=="PETS" and "PETS" or "SHOP")
        elseif op=="Hatch" then
            reveal(a)
        end
    end)
    if not ok then
        warn("[MUTANT LAB] UI event error:",err)
        if not bootGui.Parent then
            local newGui=Instance.new("ScreenGui")
            newGui.Name="ML_ErrorDiagnostics"
            newGui.DisplayOrder=100
            newGui.ResetOnSpawn=false
            newGui.Parent=playerGui
            local msg=Instance.new("TextLabel")
            msg.Size=UDim2.new(1,0,0,74)
            msg.BackgroundColor3=Color3.fromRGB(55,18,30)
            msg.TextColor3=Color3.new(1,1,1)
            msg.Font=Enum.Font.GothamBold
            msg.TextScaled=true
            msg.TextWrapped=true
            msg.Text="UI 오류: "..tostring(err)
            msg.Parent=newGui
        else
            bootText.Text="UI 오류: "..tostring(err)
        end
    end
end)

-- Nearby 3D prompts: highlight, action text, clickable alternative to pressing E.
local closestTick=0
RunService.Heartbeat:Connect(function(dt)
    closestTick=closestTick+dt
    if closestTick<.18 then return end
    closestTick=0
    local char=player.Character
    local body=char and char:FindFirstChild("HumanoidRootPart")
    if not body or intro.Visible then near.Visible=false focus.Enabled=false return end
    local candidate,lowest=nil,math.huge
    for _,prompt in ipairs(worldPrompts) do
        if prompt.Parent and prompt.Enabled then
            local dist=(prompt.Parent.Position-body.Position).Magnitude
            if dist<lowest and dist<=prompt.MaxActivationDistance+1 then
                candidate=prompt lowest=dist
            end
        end
    end
    nearestPrompt=candidate
    near.Visible=candidate~=nil and not dialog.Visible and not celebration.Visible
    focus.Enabled=near.Visible
    if candidate then
        focus.Adornee=candidate.Parent
        nearName.Text=candidate.ObjectText
        nearButton.Text="[E] "..candidate.ActionText.."  /  눌러서 사용"
    else
        focus.Adornee=nil
    end
end)

local function layout()
    local cam=workspace.CurrentCamera
    if not cam then return end
    local w,h=cam.ViewportSize.X,cam.ViewportSize.Y
    local narrow=w<740
    local veryNarrow=w<550
    local short=h<640
    local s=math.clamp(math.min(w/845,h/655),.47,1)
    dialogScale.Scale=s
    introScale.Scale=math.clamp(math.min(w/680,h/530),.51,1)
    if narrow then
        if not dockLayout:IsA("UIGridLayout") then
            dockLayout:Destroy()
            dockLayout=new("UIGridLayout",dock,{
                FillDirection=Enum.FillDirection.Horizontal,
                FillDirectionMaxCells=3,
                HorizontalAlignment=Enum.HorizontalAlignment.Center,
                VerticalAlignment=Enum.VerticalAlignment.Center,
                SortOrder=Enum.SortOrder.LayoutOrder,
                CellPadding=UDim2.fromOffset(7,5),
            })
        end
        dock.Size=UDim2.fromOffset(math.max(285,w-16),139)
        dock.Position=UDim2.new(.5,0,1,-8)
        local innerW=math.max(285,w-16)-18
        dockLayout.CellSize=UDim2.fromOffset(math.floor((innerW-14)/3),51)
        near.Position=UDim2.new(1,-10,1,-164)
        near.Size=UDim2.fromOffset(235,87)
        nearButton.Size=UDim2.fromOffset(215,39)
    else
        if not dockLayout:IsA("UIListLayout") then
            dockLayout:Destroy()
            dockLayout=new("UIListLayout",dock,{
                FillDirection=Enum.FillDirection.Horizontal,
                HorizontalAlignment=Enum.HorizontalAlignment.Center,
                VerticalAlignment=Enum.VerticalAlignment.Center,
                Padding=UDim.new(0,9),SortOrder=Enum.SortOrder.LayoutOrder,
            })
        end
        dock.Size=UDim2.fromOffset(676,78)
        dock.Position=UDim2.new(.5,0,1,-16)
        near.Position=UDim2.new(1,-18,1,-113)
        near.Size=UDim2.fromOffset(315,94)
        nearButton.Size=UDim2.fromOffset(291,45)
    end
    if veryNarrow then
        top.Size=UDim2.fromOffset(258,115)
        quest.AnchorPoint=Vector2.new(1,0)
        quest.Position=UDim2.new(1,-9,0,136)
        quest.Size=UDim2.fromOffset(math.min(w-18,345),208)
        questTitle.TextSize=17
        questDesc.TextSize=13
        questBtn.Position=UDim2.fromOffset(15,149)
        questBtn.Size=UDim2.new(1,-30,0,45)
        progressBack.Size=UDim2.new(1,-30,0,7)
        helpButton.Position=UDim2.fromOffset(18,118)
        saveText.Position=UDim2.fromOffset(18,105)
        saveText.TextSize=10
    elseif narrow or short then
        top.Size=UDim2.fromOffset(258,122)
        quest.Position=UDim2.new(1,-15,0,17)
        quest.Size=UDim2.fromOffset(295,213)
        questTitle.TextSize=18
        questDesc.TextSize=13
        questBtn.Position=UDim2.fromOffset(15,149)
        questBtn.Size=UDim2.fromOffset(265,48)
        progressBack.Size=UDim2.fromOffset(265,7)
        helpButton.Position=UDim2.fromOffset(19,185)
        saveText.Position=UDim2.fromOffset(23,157)
        saveText.TextSize=12
    else
        top.Size=UDim2.fromOffset(309,132)
        quest.Position=UDim2.new(1,-18,0,17)
        quest.Size=UDim2.fromOffset(347,224)
        questTitle.TextSize=20
        questDesc.TextSize=14
        questBtn.Position=UDim2.fromOffset(16,148)
        questBtn.Size=UDim2.fromOffset(315,55)
        progressBack.Size=UDim2.fromOffset(315,7)
        helpButton.Position=UDim2.fromOffset(19,185)
        saveText.Position=UDim2.fromOffset(23,157)
        saveText.TextSize=12
    end
end

layout()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    layout()
    local cam=workspace.CurrentCamera
    if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(layout) end
end)
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout) end
UserInputService.InputBegan:Connect(function(input,used)
    if used then return end
    if input.KeyCode==Enum.KeyCode.Escape and page then
        page=nil dialog.Visible=false shade.Visible=false
    end
end)
-- Retry state sync if the player's DataStore connection is slow.
task.spawn(function()
    for i=1,16 do
        if current then return end
        if i>=4 then
            bootText.Text="게임 데이터 대기 중… ("..i.."/16) · 계속 멈추면 F9 서버 오류 확인"
        end
        request:FireServer("Sync")
        task.wait(1)
    end
    if not current then
        bootText.Text="게임 연결 실패. F9 → 서버 탭에서 빨간 오류 확인 → 화면을 캡처해서 보내주세요."
    end
end)
print("[MUTANT LAB] Korean client UI v0.4 loaded · visible startup diagnostics")
