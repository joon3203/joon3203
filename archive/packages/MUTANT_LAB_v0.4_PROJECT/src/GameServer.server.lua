-- MUTANT LAB · SERVER · v0.1
-- Fully server-authoritative economy, free eggs, saved profiles, receipt-safe cosmetic shop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("ML_Config"))
local WorldBuilder = require(ServerScriptService:WaitForChild("ML_WorldBuilder"))
-- Studio playtests are playable without publishing the experience or enabling API services.
-- In a published experience, persistence uses the same profile store as v0.3.
local store
local storeOk, storeErr = pcall(function()
    store = DataStoreService:GetDataStore("MutantLab_Profile_v1")
end)
if not storeOk then
    warn("[MUTANT LAB] DataStore unavailable; offline gameplay only:", storeErr)
end
local studioMode = RunService:IsStudio()
local usePersistence = storeOk and store ~= nil and not studioMode
local rng = Random.new()

local remotes = Instance.new("Folder")
remotes.Name = "ML_Remotes"
remotes.Parent = ReplicatedStorage
local request = Instance.new("RemoteEvent")
request.Name = "Request"
request.Parent = remotes
local response = Instance.new("RemoteEvent")
response.Name = "Response"
response.Parent = remotes

local profiles = {}
local persistent = {}
local passes = {}
local locks = {}
local lastAction = {}
local harvestCooldowns = {}
local followerModels = {}
local companionsFolder = Instance.new("Folder")
companionsFolder.Name = "MUTANT_LAB_COMPANIONS"
companionsFolder.Parent = workspace

local function deepCopy(obj)
    if type(obj) ~= "table" then return obj end
    local copy = {}
    for k, v in pairs(obj) do copy[k] = deepCopy(v) end
    return copy
end

local function initial()
    return {
        dna = 0,
        styleCrystals = 0,
        pets = {},
        equipped = {},
        ownedStyles = {NONE = true},
        activeStyle = "NONE",
        unlockedZones = {LAB = true},
        harvested = 0,
        hatched = 0,
        receipts = {},
    }
end

local function normalize(raw)
    local data = initial()
    if type(raw) ~= "table" then return data end
    if type(raw.dna) == "number" then data.dna = math.clamp(math.floor(raw.dna),0,2000000000) end
    if type(raw.styleCrystals) == "number" then data.styleCrystals = math.clamp(math.floor(raw.styleCrystals),0,2000000000) end
    if type(raw.harvested) == "number" then data.harvested = math.max(0,math.floor(raw.harvested)) end
    if type(raw.hatched) == "number" then data.hatched = math.max(0,math.floor(raw.hatched)) end
    if type(raw.pets) == "table" then
        for _,pet in ipairs(raw.pets) do
            if #data.pets >= 400 then break end
            if type(pet) == "table" and type(pet.uid) == "string" and Config.Creatures[pet.kind] then
                table.insert(data.pets,{uid=pet.uid,kind=pet.kind})
            end
        end
    end
    if type(raw.equipped) == "table" then
        for _,id in ipairs(raw.equipped) do
            if #data.equipped >= 3 then break end
            for _,pet in ipairs(data.pets) do
                if pet.uid == id then
                    table.insert(data.equipped,id)
                    break
                end
            end
        end
    end
    if type(raw.ownedStyles) == "table" then
        for id, owned in pairs(raw.ownedStyles) do
            if owned == true then
                for _,style in ipairs(Config.Styles) do
                    if style.id == id then data.ownedStyles[id] = true break end
                end
            end
        end
    end
    if type(raw.activeStyle) == "string" and data.ownedStyles[raw.activeStyle] then
        data.activeStyle = raw.activeStyle
    end
    if type(raw.unlockedZones) == "table" then
        for _,zone in ipairs(Config.Zones) do
            if raw.unlockedZones[zone.id] == true then data.unlockedZones[zone.id] = true end
        end
    end
    if type(raw.receipts) == "table" then
        -- Compact receipt map (avoid unbounded growth across years of purchases).
        local count=0
        for id, flag in pairs(raw.receipts) do
            if type(id)=="string" and flag==true and count<2000 then
                data.receipts[id]=true
                count=count+1
            end
        end
    end
    return data
end

local function lockUser(userId, fn)
    while locks[userId] do task.wait(0.08) end
    locks[userId] = true
    local success, a, b = pcall(fn)
    locks[userId] = nil
    if not success then warn("[MUTANT LAB] DataStore error:",a) end
    return success, a, b
end

local function getPublicData(player)
    local p = profiles[player]
    if not p then return nil end
    local equippedKinds={}
    for _,uid in ipairs(p.equipped) do
        for _,pet in ipairs(p.pets) do
            if pet.uid==uid then table.insert(equippedKinds,pet.kind) break end
        end
    end
    local totalPower=0
    for _,kind in ipairs(equippedKinds) do totalPower=totalPower+Config.Creatures[kind].power end
    return {
        dna = p.dna,
        styleCrystals = p.styleCrystals,
        pets = deepCopy(p.pets),
        equipped = deepCopy(p.equipped),
        equippedKinds = equippedKinds,
        multiplier = math.floor((1 + totalPower * 0.20)*100+0.5)/100,
        ownedStyles = deepCopy(p.ownedStyles),
        activeStyle = p.activeStyle,
        unlockedZones = deepCopy(p.unlockedZones),
        harvested = p.harvested,
        hatched = p.hatched,
        passes = deepCopy(passes[player] or {}),
        saveEnabled = persistent[player] == true,
    }
end

local function makePetPart(parent, name, size, offset, color, material, shape)
    local obj=Instance.new("Part")
    obj.Name=name
    obj.Anchored=true
    obj.CanCollide=false
    obj.CanTouch=false
    obj.CastShadow=false
    obj.Size=size
    obj.CFrame=CFrame.new(offset)
    obj.Color=color
    obj.Material=material or Enum.Material.SmoothPlastic
    obj.Shape=shape or Enum.PartType.Ball
    obj.Parent=parent
    return obj
end

local function refreshFollowers(player)
    local old=followerModels[player]
    if old then
        for _,item in ipairs(old) do item.model:Destroy() end
    end
    followerModels[player]={}
    local data=getPublicData(player)
    if not data then return end
    for i,kind in ipairs(data.equippedKinds) do
        local meta=Config.Creatures[kind]
        local model=Instance.new("Model")
        model.Name=meta.name.."_"..player.Name
        model.Parent=companionsFolder
        local orb=makePetPart(model,"Body",Vector3.new(3.0,2.8,2.7),Vector3.new(0,0,0),meta.color,Enum.Material.Neon)
        model.PrimaryPart=orb
        local face=meta.rarity == "CELESTIAL" and Color3.fromRGB(28,27,54) or Color3.fromRGB(16,24,43)
        makePetPart(model,"Eye_L",Vector3.new(0.49,0.62,0.30),Vector3.new(-0.55,0.28,-1.27),face)
        makePetPart(model,"Eye_R",Vector3.new(0.49,0.62,0.30),Vector3.new(0.55,0.28,-1.27),face)
        makePetPart(model,"Eye_Shine",Vector3.new(0.16,0.2,0.10),Vector3.new(-0.64,0.42,-1.48),Color3.new(1,1,1),Enum.Material.Neon)
        makePetPart(model,"Antenna_L",Vector3.new(0.55,1.4,0.55),Vector3.new(-0.73,1.25,0.15),meta.color,Enum.Material.Neon)
        makePetPart(model,"Antenna_R",Vector3.new(0.55,1.4,0.55),Vector3.new(0.73,1.25,0.15),meta.color,Enum.Material.Neon)
        local plate=Instance.new("BillboardGui")
        plate.Size=UDim2.fromOffset(140,37)
        plate.StudsOffsetWorldSpace=Vector3.new(0,2.9,0)
        plate.AlwaysOnTop=false
        plate.Adornee=orb
        plate.MaxDistance=65
        plate.Parent=model
        local tag=Instance.new("TextLabel")
        tag.BackgroundTransparency=1
        tag.Text=meta.name.." · "..meta.rarity
        tag.TextColor3=meta.color
        tag.TextStrokeTransparency=0.25
        tag.TextScaled=true
        tag.Font=Enum.Font.GothamBold
        tag.Size=UDim2.fromScale(1,1)
        tag.Parent=plate
        table.insert(followerModels[player],{model=model,slot=i})
    end
end

local followerClock=0
RunService.Heartbeat:Connect(function(dt)
    followerClock=followerClock+dt
    if followerClock < 0.065 then return end
    followerClock=0
    for player,visuals in pairs(followerModels) do
        local char=player.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if root then
            for i,visual in ipairs(visuals) do
                local float=math.sin(os.clock()*2.8+i*1.7)*0.35
                local target=root.CFrame*CFrame.new((i-2)*3.5,0.4+float,4+i*0.4)
                visual.model:PivotTo(target)
            end
        end
    end
end)

local function send(player, message)
    local payload=getPublicData(player)
    if payload then response:FireClient(player,"State",payload,message) end
end

local function toast(player, message)
    response:FireClient(player,"Toast",tostring(message))
end

local function canAction(player, key, interval)
    local actions=lastAction[player]
    if not actions then actions={} lastAction[player]=actions end
    local now=os.clock()
    if now-(actions[key] or -999) < interval then return false end
    actions[key]=now
    return true
end

local function addPet(profile,kind)
    local pet = {uid=HttpService:GenerateGUID(false), kind=kind}
    table.insert(profile.pets,pet)
    -- A newly hatched creature goes to the inventory: let the player learn to equip it.
    return pet
end

local function findPet(profile, uid)
    for i,pet in ipairs(profile.pets) do
        if pet.uid == uid then return pet, i end
    end
end

local function movePlayer(player, zoneId)
    local zone
    for _,item in ipairs(Config.Zones) do if item.id==zoneId then zone=item break end end
    if not zone then return end
    local character=player.Character
    if character then
        local root=character:FindFirstChild("HumanoidRootPart")
        if root then root.CFrame=CFrame.new(zone.position+Vector3.new(0,5,25)) end
    end
end

local function hatch(player, eggId)
    if not canAction(player,"Hatch",0.7) then return end
    local p=profiles[player]
    if not p then return end
    local egg
    for _,item in ipairs(Config.Eggs) do if item.id==eggId then egg=item break end end
    if not egg then return end
    if #p.pets >= 400 then toast(player,"보관함이 가득 찼어! 실험체를 융합해줘.") return end
    if p.dna < egg.cost then toast(player,"DNA가 부족해! 결정체를 채굴해보자.") return end
    p.dna=p.dna-egg.cost
    local roll=rng:NextNumber(0,100)
    local cumulative=0
    local chosen=egg.drops[#egg.drops][1]
    for _,drop in ipairs(egg.drops) do
        cumulative=cumulative+drop[2]
        if roll<cumulative then chosen=drop[1] break end
    end
    local pet=addPet(p,chosen)
    p.hatched=p.hatched+1
    refreshFollowers(player)
    response:FireClient(player,"Hatch",{kind=chosen,uid=pet.uid,egg=egg.name})
    send(player)
end

local function harvest(player,zoneId,crystalId)
    local p=profiles[player]
    if not p then return end
    local zone
    for _,z in ipairs(Config.Zones) do if z.id==zoneId then zone=z break end end
    if not zone or not p.unlockedZones[zoneId] then
        toast(player,"먼저 지역을 해금해야 해!")
        return
    end
    -- A local UI extraction button is available even before finding an E-prompt.
    -- Restrict it to the nearest zone and to a single per-player timer.
    if crystalId == "MANUAL" then
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root or (root.Position - zone.position).Magnitude > 95 then
            toast(player,"연구 구역 안에서 DNA를 추출할 수 있어!")
            return
        end
    end
    local id=tostring(zoneId).."_"..tostring(crystalId)
    local last=harvestCooldowns[player]
    if not last then last={} harvestCooldowns[player]=last end
    local now=os.clock()
    local elapsed=now-(last[id] or -100)
    if elapsed<zone.cooldown then
        toast(player,"결정체 충전 중 · "..tostring(math.ceil(zone.cooldown-elapsed)).."초")
        return
    end
    last[id]=now
    local public=getPublicData(player)
    local amount=math.floor(zone.gain * (public and public.multiplier or 1))
    p.dna=math.min(2000000000,p.dna+amount)
    p.harvested=p.harvested+1
    send(player,"+"..amount.." DNA 추출 성공")
end

local function travel(player,zoneId)
    local p=profiles[player]
    if not p then return end
    local zone
    for _,z in ipairs(Config.Zones) do if z.id==zoneId then zone=z break end end
    if not zone then return end
    if not p.unlockedZones[zoneId] then
        if p.dna<zone.cost then
            toast(player,"지역 해금에 DNA "..zone.cost.." 필요")
            return
        end
        p.dna=p.dna-zone.cost
        p.unlockedZones[zoneId]=true
        send(player,zone.name.." 해금 완료!")
    end
    movePlayer(player,zoneId)
end

local function fusion(player,kind)
    if not canAction(player,"Fusion",0.45) then return end
    local p=profiles[player]
    if not p or type(kind)~="string" then return end
    local nextKind=Config.Fusion[kind]
    if not nextKind then toast(player,"이 종은 최종 진화 단계야!") return end
    local selected={}
    for i,pet in ipairs(p.pets) do
        if pet.kind==kind then
            table.insert(selected,{i=i,uid=pet.uid})
            if #selected==3 then break end
        end
    end
    if #selected<3 then toast(player,"같은 종 3마리가 필요해!") return end
    local consumed={}
    for _,entry in ipairs(selected) do consumed[entry.uid]=true end
    for i=#p.pets,1,-1 do if consumed[p.pets[i].uid] then table.remove(p.pets,i) end end
    for i=#p.equipped,1,-1 do if consumed[p.equipped[i]] then table.remove(p.equipped,i) end end
    local pet=addPet(p,nextKind)
    refreshFollowers(player)
    send(player,kind.." ×3 → "..Config.Creatures[nextKind].name.." 융합 완료!")
    response:FireClient(player,"Hatch",{kind=nextKind,uid=pet.uid,egg="융합 성공"})
end

local function equip(player,uid)
    if not canAction(player,"Equip",0.18) then return end
    local p=profiles[player]
    if not p or type(uid)~="string" then return end
    if not findPet(p,uid) then return end
    for _,id in ipairs(p.equipped) do if id==uid then return end end
    if #p.equipped>=3 then toast(player,"최대 3마리까지 장착할 수 있어.") return end
    table.insert(p.equipped,uid)
    refreshFollowers(player)
    send(player)
end

local function unequip(player,uid)
    if not canAction(player,"Equip",0.18) then return end
    local p=profiles[player]
    if not p or type(uid)~="string" then return end
    for i,id in ipairs(p.equipped) do
        if id==uid then table.remove(p.equipped,i) refreshFollowers(player) send(player) return end
    end
end

local function applyCharacterStyle(player)
    local char=player.Character
    local profile=profiles[player]
    if not char or not profile then return end
    local hrp=char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    for _,oldName in ipairs({"ML_StyleEmitter","ML_VIP_Attach","ML_Trail0","ML_Trail1","ML_PrismTrail","ML_VIPLabel"}) do
        local obj=hrp:FindFirstChild(oldName) or char:FindFirstChild(oldName)
        if obj then obj:Destroy() end
    end
    local style
    for _,s in ipairs(Config.Styles) do if s.id==profile.activeStyle then style=s break end end
    if style and style.id~="NONE" then
        local attachment=Instance.new("Attachment")
        attachment.Name="ML_StyleEmitter"
        attachment.Parent=hrp
        local particles=Instance.new("ParticleEmitter")
        particles.Name="OwnedStyleParticles"
        particles.Texture="rbxasset://textures/particles/sparkles_main.dds"
        particles.Color=ColorSequence.new(style.color)
        particles.LightEmission=0.75
        particles.Rate=12
        particles.Speed=NumberRange.new(0.5,2)
        particles.Lifetime=NumberRange.new(0.5,1.2)
        particles.Size=NumberSequence.new(0.32,0)
        particles.SpreadAngle=Vector2.new(180,180)
        particles.Parent=attachment
    end
    local owned=passes[player] or {}
    if owned.VIP_GLOW then
        local vip=Instance.new("BillboardGui")
        vip.Name="ML_VIPLabel"
        vip.Size=UDim2.fromOffset(140,35)
        vip.StudsOffsetWorldSpace=Vector3.new(0,4.2,0)
        vip.AlwaysOnTop=true
        vip.Adornee=hrp
        vip.Parent=char
        local label=Instance.new("TextLabel")
        label.BackgroundTransparency=1
        label.Size=UDim2.fromScale(1,1)
        label.Text="✦ VIP RESEARCHER ✦"
        label.TextColor3=Color3.fromRGB(255,217,92)
        label.TextScaled=true
        label.Font=Enum.Font.GothamBold
        label.TextStrokeTransparency=0.25
        label.Parent=vip
    end
    if owned.PRISM_TRAIL then
        local a0=Instance.new("Attachment")
        a0.Name="ML_Trail0"
        a0.Position=Vector3.new(-0.8,-1,0)
        a0.Parent=hrp
        local a1=Instance.new("Attachment")
        a1.Name="ML_Trail1"
        a1.Position=Vector3.new(0.8,-1,0)
        a1.Parent=hrp
        local trail=Instance.new("Trail")
        trail.Name="ML_PrismTrail"
        trail.Attachment0=a0
        trail.Attachment1=a1
        trail.Lifetime=0.6
        trail.MinLength=0.1
        trail.LightEmission=1
        trail.Color=ColorSequence.new({
            ColorSequenceKeypoint.new(0,Color3.fromRGB(255,108,195)),
            ColorSequenceKeypoint.new(0.5,Color3.fromRGB(79,247,238)),
            ColorSequenceKeypoint.new(1,Color3.fromRGB(179,103,255)),
        })
        trail.Parent=hrp
    end
end

local function applyStyle(player,styleId)
    local p=profiles[player]
    if not p or type(styleId)~="string" then return end
    if not p.ownedStyles[styleId] then return end
    p.activeStyle=styleId
    applyCharacterStyle(player)
    send(player,"스타일 장착 완료")
end

-- PREMIUM ITEM PURCHASES: fixed, cosmetic-only outcomes. Each operation is written
-- immediately to the same player key. Receipts are marked atomically.
local function buyStyle(player,styleId)
    if not canAction(player,"BuyStyle",0.5) then return end
    local p=profiles[player]
    if not p then return end
    local style
    for _,entry in ipairs(Config.Styles) do if entry.id==styleId then style=entry break end end
    if not style then return end
    if p.ownedStyles[styleId] then applyStyle(player,styleId) return end
    if not persistent[player] then toast(player,"저장 서버에 연결되지 않아 결제를 진행할 수 없어.") return end
    if p.styleCrystals<style.cost then toast(player,"스타일 크리스탈이 부족해. 상점을 확인해줘.") return end
    local userId=player.UserId
    local success, result=lockUser(userId,function()
        return store:UpdateAsync("u_"..userId,function(old)
            local current=normalize(old)
            if current.ownedStyles[styleId] then return current end
            if current.styleCrystals < style.cost then return current end
            current.styleCrystals=current.styleCrystals-style.cost
            current.ownedStyles[styleId]=true
            current.activeStyle=styleId
            return current
        end)
    end)
    if not success then toast(player,"구매 저장 실패. 재시도해줘.") return end
    if result.ownedStyles[styleId] then
        p.styleCrystals=result.styleCrystals
        p.ownedStyles=deepCopy(result.ownedStyles)
        p.activeStyle=styleId
        p.receipts=deepCopy(result.receipts)
        applyCharacterStyle(player)
        send(player,"확정형 스타일 구매 성공: "..style.name)
    else
        p.styleCrystals=result.styleCrystals
        send(player,"스타일 크리스탈이 부족해.")
    end
end

local productById={}
for name,id in pairs(Config.Products) do
    if type(id)=="number" and id>0 and Config.ProductRewards[name] then
        productById[id] = Config.ProductRewards[name]
    end
end

MarketplaceService.ProcessReceipt=function(receipt)
    local userId=receipt.PlayerId
    local player=Players:GetPlayerByUserId(userId)
    if player and not profiles[player] then
        -- An unresolved receipt may arrive while the player profile is still loading.
        for _=1,60 do
            if profiles[player] or not player.Parent then break end
            task.wait(0.2)
        end
    end
    local p=player and profiles[player]
    local reward=productById[receipt.ProductId]
    if not reward then
        warn("[MUTANT LAB] Unknown product ID: ",receipt.ProductId)
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end
    if not p or not persistent[player] or not store then
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end
    local receiptId=tostring(receipt.PurchaseId)
    local success, updated=lockUser(userId,function()
        return store:UpdateAsync("u_"..userId,function(old)
            local current=normalize(old)
            if current.receipts[receiptId] then return current end
            current.styleCrystals=math.min(2000000000,current.styleCrystals+reward)
            current.receipts[receiptId]=true
            return current
        end)
    end)
    if not success or type(updated)~="table" or not updated.receipts[receiptId] then
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end
    local current=profiles[player]
    if current then
        current.styleCrystals=updated.styleCrystals
        current.receipts=deepCopy(updated.receipts)
        send(player,"+"..reward.." 스타일 크리스탈 지급 완료!")
    end
    return Enum.ProductPurchaseDecision.PurchaseGranted
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
    if not wasPurchased then return end
    local changed=false
    passes[player] = passes[player] or {}
    for name,id in pairs(Config.Passes) do
        if id>0 and passId==id then
            passes[player][name]=true
            changed=true
        end
    end
    if changed then applyCharacterStyle(player) send(player,"패스 구매 완료!") end
end)

local function saveProfile(player)
    local p=profiles[player]
    if not p or not persistent[player] or not store then return end
    local userId=player.UserId
    local snapshot=deepCopy(p)
    local success=lockUser(userId,function()
        store:UpdateAsync("u_"..userId,function(old)
            local current=normalize(old)
            -- Premium fields are always authoritative in the stored record.
            snapshot.styleCrystals=current.styleCrystals
            snapshot.ownedStyles=current.ownedStyles
            snapshot.receipts=current.receipts
            if not snapshot.ownedStyles[snapshot.activeStyle] then
                snapshot.activeStyle=current.activeStyle
            end
            return snapshot
        end)
    end)
    return success
end

local function onPlayerAdded(player)
    local userId=player.UserId
    local success,saved=false,nil
    if usePersistence then
        success,saved=lockUser(userId,function()
            return store:GetAsync("u_"..userId)
        end)
    end
    if not player.Parent then return end
    profiles[player]=normalize(success and saved or nil)
    persistent[player]=success and usePersistence or false
    passes[player]={}
    harvestCooldowns[player]={}
    for name,id in pairs(Config.Passes) do
        if id>0 then
            local ok,owned=pcall(function()
                return MarketplaceService:UserOwnsGamePassAsync(userId,id)
            end)
            if ok and owned then passes[player][name]=true end
        end
    end
    local statFolder=Instance.new("Folder")
    statFolder.Name="leaderstats"
    statFolder.Parent=player
    local dnaStat=Instance.new("IntValue")
    dnaStat.Name="DNA"
    dnaStat.Value=profiles[player].dna
    dnaStat.Parent=statFolder
    local hatchStat=Instance.new("IntValue")
    hatchStat.Name="부화 수"
    hatchStat.Value=profiles[player].hatched
    hatchStat.Parent=statFolder
    task.spawn(function()
        while player.Parent and profiles[player] do
            dnaStat.Value=profiles[player].dna
            hatchStat.Value=profiles[player].hatched
            task.wait(1.5)
        end
    end)
    player.CharacterAdded:Connect(function()
        task.wait(0.8)
        applyCharacterStyle(player)
    end)
    if player.Character then task.defer(applyCharacterStyle,player) end
    refreshFollowers(player)
    if studioMode then
        send(player,"연습 모드입니다! DNA 채집 → 캡슐 부화 → 장착을 시작하세요. (Studio 플레이 기록은 저장되지 않음)")
    elseif success then
        send(player,"환영합니다! 채집 → 부화 → 장착 순서로 시작해 보세요.")
    else
        send(player,"저장 연결에 실패했지만 채집과 부화는 가능합니다. 유료 결제는 비활성화됩니다.")
    end
end

local function routeRequest(player,action,param)
    if type(action)~="string" or #action>32 then return end
    if not profiles[player] then
        if action=="Sync" then toast(player,"서버에서 데이터를 준비 중입니다. 잠시 후 다시 시도하세요.") end
        return
    end
    if action=="Sync" then
        if canAction(player,"Sync",0.4) then send(player) end
    elseif action=="Hatch" and type(param)=="string" then hatch(player,param)
    elseif action=="Fusion" and type(param)=="string" then fusion(player,param)
    elseif action=="Equip" and type(param)=="string" then equip(player,param)
    elseif action=="Unequip" and type(param)=="string" then unequip(player,param)
    elseif action=="Travel" and type(param)=="string" then travel(player,param)
    elseif action=="ManualHarvest" and type(param)=="string" then harvest(player,param,"MANUAL")
    elseif action=="Interact" and typeof(param)=="Instance" then
        WorldBuilder.Interact(player,param)
    elseif action=="BuyStyle" and type(param)=="string" then buyStyle(player,param)
    elseif action=="ApplyStyle" and type(param)=="string" then applyStyle(player,param)
    end
end
request.OnServerEvent:Connect(function(player,action,param)
    local ok,err=pcall(routeRequest,player,action,param)
    if not ok then
        warn("[MUTANT LAB] Player request failed:", tostring(action), err)
        toast(player,"작업을 완료하지 못했어요. F9 콘솔의 서버 오류를 확인해 주세요.")
    end
end)

WorldBuilder.Build(Config,{
    Harvest=harvest,
    Hatch=hatch,
    Travel=travel,
    Open=function(player,target) response:FireClient(player,"Open",target) end,
})
Players.PlayerAdded:Connect(onPlayerAdded)
for _,player in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded,player) end
Players.PlayerRemoving:Connect(function(player)
    saveProfile(player)
    if followerModels[player] then
        for _,v in ipairs(followerModels[player]) do v.model:Destroy() end
        followerModels[player]=nil
    end
    profiles[player]=nil
    persistent[player]=nil
    passes[player]=nil
    lastAction[player]=nil
    harvestCooldowns[player]=nil
end)
task.spawn(function()
    while true do
        task.wait(70)
        for _,player in ipairs(Players:GetPlayers()) do
            if profiles[player] then task.spawn(saveProfile,player) end
        end
    end
end)
game:BindToClose(function()
    for _,player in ipairs(Players:GetPlayers()) do
        task.spawn(saveProfile,player)
    end
    task.wait(3)
end)
print("[MUTANT LAB] SERVER READY v0.4 · studio offline mode=",studioMode,"· persistence=",usePersistence)
