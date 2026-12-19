-- DUNE ARMORY TYCOON | authoritative economy, persistent progress, AI armies, PvP, capture, monetization
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local World = require(script.Parent:WaitForChild("World"))

local remotes = Instance.new("Folder")
remotes.Name = "DuneRemotes"
remotes.Parent = ReplicatedStorage
local remote = Instance.new("RemoteEvent")
remote.Name = "GameEvent"
remote.Parent = remotes
local states = {}
local plotByPlayer = {}
local lastAction = {}
local units = {}
local nextUnitId = 0
local saveLocks = {}
local pendingSaves = {}
local zones = {}
local initialized = false
local store = DataStoreService:GetDataStore("DUNE_ARMORY_V1")
local zonesById = {}
for _, z in ipairs(Config.ZONES) do
    zonesById[z.id] = z
    zones[z.id] = {ownerId=0, contenderId=0, progress=0, lastSeen=0}
end

local function announce(player,message,kind)
    if player and player.Parent==Players then remote:FireClient(player,"TOAST",{message=message,kind=kind or "info"}) end
end
local function broadcast(message)
    for player in pairs(states) do announce(player,message,"alert") end
end
local function fresh()
    return {cash=Config.START_CASH,oil=0,upgrades=0,kills=0,airstrikes=0,receipts={},selectedZone="OMEGA",doubleProduction=false,eliteLogistics=false,lastNuke=0,loaded=false,saveEnabled=false}
end
local function deserialize(result)
    local d=fresh()
    if type(result)~="table" then return d end
    d.cash=math.clamp(math.floor(tonumber(result.Cash) or d.cash),0,2e12)
    d.oil=math.clamp(math.floor(tonumber(result.Oil) or 0),0,1e11)
    d.upgrades=math.clamp(math.floor(tonumber(result.Upgrades) or 0),0,#Config.UPGRADES)
    d.kills=math.max(0,math.floor(tonumber(result.Kills) or 0))
    d.airstrikes=math.clamp(math.floor(tonumber(result.Airstrikes) or 0),0,100000)
    if type(result.Receipts)=="table" then
        for key, value in pairs(result.Receipts) do
            if type(key)=="string" and value==true then d.receipts[key]=true end
        end
    end
    return d
end
local function serialize(state)
    local receiptCopy={}
    for k,v in pairs(state.receipts) do if v then receiptCopy[k]=true end end
    return {Cash=state.cash,Oil=state.oil,Upgrades=state.upgrades,Kills=state.kills,Airstrikes=state.airstrikes,Receipts=receiptCopy,Revision=Config.VERSION,Updated=os.time()}
end
local function withLock(userId, callback)
    while saveLocks[userId] do task.wait(0.1) end
    saveLocks[userId]=true
    local success, result = pcall(callback)
    saveLocks[userId]=nil
    return success,result
end
local function save(player)
    local s=states[player]
    if not s or not s.saveEnabled then return false end
    local snapshot=serialize(s)
    local ok,err=withLock(player.UserId,function()
        return store:UpdateAsync("p_"..player.UserId,function(old)
            old=type(old)=="table" and old or {}
            local mergedReceipts=old.Receipts or {}
            for k,v in pairs(snapshot.Receipts) do if v then mergedReceipts[k]=true end end
            snapshot.Receipts=mergedReceipts
            return snapshot
        end)
    end)
    if not ok then warn("[Dune] save failed",player.Name,err) end
    return ok
end
local function getOwnedPass(player,id)
    if type(id)~="number" or id<=0 then return false end
    local ok, result=pcall(function() return MarketplaceService:UserOwnsGamePassAsync(player.UserId,id) end)
    if not ok then warn("[Dune] pass check failed",result) end
    return ok and result==true
end
local function passUpdate(player)
    local s=states[player]
    if not s then return end
    s.doubleProduction=getOwnedPass(player,Config.PASSES.DOUBLE_PRODUCTION)
    s.eliteLogistics=getOwnedPass(player,Config.PASSES.ELITE_LOGISTICS)
end
local function getMaxUnits(s)
    return Config.MAX_BASE_UNITS+(s.eliteLogistics and Config.MAX_PREMIUM_UNITS or 0)
end
local function aliveUnits(ownerId)
    local count=0
    for _, u in pairs(units) do if u.ownerId==ownerId then count+=1 end end
    return count
end
local function snapshotFor(player)
    local s=states[player]
    if not s then return nil end
    local owned=0
    local ownedList={}
    for _,cfg in ipairs(Config.ZONES) do
        if zones[cfg.id].ownerId==player.UserId then owned+=1 end
        local z=zones[cfg.id]
        table.insert(ownedList,{id=cfg.id,name=cfg.name,ownerId=z.ownerId,ownerName=(Players:GetPlayerByUserId(z.ownerId) and Players:GetPlayerByUserId(z.ownerId).DisplayName) or "중립",progress=math.floor(z.progress),oil=cfg.oil})
    end
    return {cash=math.floor(s.cash),oil=math.floor(s.oil),upgrades=s.upgrades,rate=Config.Income(s.upgrades)*(s.doubleProduction and 2 or 1),kills=s.kills,airstrikes=s.airstrikes,zone=s.selectedZone,zones=ownedList,owned=owned,units=aliveUnits(player.UserId),unitCap=getMaxUnits(s),doubleProduction=s.doubleProduction,eliteLogistics=s.eliteLogistics,saveEnabled=s.saveEnabled}
end
local function sync(player)
    local data=snapshotFor(player)
    if data and player.Parent==Players then remote:FireClient(player,"STATE",data) end
end
local function rateLimited(player,key,cooldown)
    local now=os.clock()
    lastAction[player]=lastAction[player] or {}
    local last=lastAction[player][key] or -100
    if now-last<(cooldown or .2) then return true end
    lastAction[player][key]=now
    return false
end
local function buyUpgrade(player)
    local s=states[player]
    local plot=plotByPlayer[player]
    if not s or not plot then return end
    local index=s.upgrades+1
    local spec=Config.UPGRADES[index]
    if not spec then announce(player,"모든 60개 시설 업그레이드를 완료했습니다!","success") return end
    if s.cash<spec.cost then announce(player,"자금 부족: $"..Config.Format(spec.cost).." 필요","error") return end
    s.cash-=spec.cost
    s.upgrades=index
    World.BuildUpgrade(plot,index)
    announce(player,string.format("%02d/60 %s 건설 완료 · 생산 수익 +$%s/s",index,spec.name,Config.Format(spec.income)),"success")
    remote:FireClient(player,"UPGRADE_FX",{tier=spec.tier,step=spec.step})
    if spec.step==1 then
        broadcast("새로운 생산 구역 가동: "..player.DisplayName.." / "..spec.label)
    elseif spec.step==10 then
        announce(player,"생산동 완공! 다음 제조 단계가 열렸습니다.","alert")
    end
    sync(player)
end
local function sellOil(player)
    local s=states[player]
    if not s then return end
    local count=math.floor(s.oil)
    if count<=0 then announce(player,"판매할 원유가 없습니다. 거점을 먼저 점령하세요.","error") return end
    s.oil=0
    local amount=count*Config.OIL_SELL_PRICE
    s.cash+=amount
    announce(player,string.format("원유 %s배럴 출하 · $%s 수익",Config.Format(count),Config.Format(amount)),"success")
    sync(player)
end
local function safeArea(position)
    for _,plot in ipairs(World.PLOTS) do
        if (Vector3.new(position.X,0,position.Z)-plot.position).Magnitude<105 then return true end
    end
    return false
end
local function removeUnit(u)
    if not units[u.id] then return end
    units[u.id]=nil
    if u.model then u.model:Destroy() end
end
local function awardKill(killerId)
    local owner=Players:GetPlayerByUserId(killerId)
    if owner and states[owner] then
        states[owner].kills+=1
        states[owner].cash+=90
    end
end
local function damageUnit(target,damage,killerId)
    if not target or not units[target.id] then return end
    target.hp-=damage
    target.model:SetAttribute("HP",math.max(0,math.floor(target.hp)))
    if target.hp<=0 then
        if killerId~=target.ownerId then awardKill(killerId) end
        removeUnit(target)
    end
end
local function tracer(a,b,color,thickness)
    local distance=(b-a).Magnitude
    if distance<.2 then return end
    local p=Instance.new("Part")
    p.Name="CombatTracer"
    p.Anchored=true
    p.CanCollide=false
    p.CanTouch=false
    p.CanQuery=false
    p.Material=Enum.Material.Neon
    p.Color=color or Color3.fromRGB(255,216,114)
    p.Size=Vector3.new(thickness or .18,thickness or .18,distance)
    p.CFrame=CFrame.lookAt((a+b)/2,b)
    p.Parent=World.Folder
    Debris:AddItem(p,.16)
end
local function spawnUnit(player,loadout,mercenary)
    local s=states[player]
    local plot=plotByPlayer[player]
    if not s or not plot then return end
    if type(loadout)~="table" then return end
    local keys={"weapon","armor","support","chassis"}
    for _,key in ipairs(keys) do if type(loadout[key])~="string" or #loadout[key]>30 then return end end
    local cost,w,a,support,chassis=Config.LoadoutCost(loadout,mercenary)
    if not cost then announce(player,"잘못된 장비 편성입니다.","error") return end
    for _,item in ipairs({w,a,support,chassis}) do
        if item.upgrade>s.upgrades then
            announce(player,"이 장비는 공장 업그레이드 "..item.upgrade.."단계에 해금됩니다.","error")
            return
        end
    end
    if aliveUnits(player.UserId)>=getMaxUnits(s) then announce(player,"현역 부대 상한에 도달했습니다.","error") return end
    if s.cash<cost then announce(player,"병력 생산 예산이 부족합니다.","error") return end
    s.cash-=cost
    nextUnitId+=1
    local spawnOffset=(nextUnitId%5)*5-10
    local at=plot.position+Vector3.new(spawnOffset,1,-110)
    local visual=World.CreateUnitVisual(nextUnitId,player.UserId,at,loadout,w,a,chassis,mercenary)
    local bonus=mercenary and 1.32 or 1.0
    local u={id=nextUnitId,ownerId=player.UserId,model=visual,position=at,hp=a.hp*chassis.hpFactor*bonus,maxHp=a.hp*chassis.hpFactor*bonus,
        speed=a.speed*chassis.speedFactor*(mercenary and 1.14 or 1),damage=w.damage*chassis.damageFactor*bonus,range=w.range,interval=w.interval,
        regen=support.regen,capture=support.capture,weapon=w.id,chassis=chassis.id,lastAttack=0}
    visual:SetAttribute("HP",math.floor(u.hp))
    units[u.id]=u
    announce(player,(mercenary and "용병 고용 완료" or "자체 생산 병력 출고").." · "..chassis.name.." / "..w.name,"success")
    sync(player)
end
local function commanderShot(player,target)
    if typeof(target)~="Vector3" then return end
    local s=states[player]
    local char=player.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    if not s or not root or not hum or hum.Health<=0 or safeArea(root.Position) then return end
    if target.X~=target.X or target.Y~=target.Y or target.Z~=target.Z then return end
    local origin=root.Position+Vector3.new(0,1.4,0)
    local travel=target-origin
    if travel.Magnitude<1 or travel.Magnitude>10000 then return end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={char}
    local result=workspace:Raycast(origin,travel.Unit*135,params)
    local hitPos=result and result.Position or origin+travel.Unit*135
    tracer(origin,hitPos,Color3.fromRGB(255,218,125),.16)
    if not result then return end
    for _,unit in pairs(units) do
        if unit.ownerId~=player.UserId and result.Instance:IsDescendantOf(unit.model) then
            damageUnit(unit,18,player.UserId)
            return
        end
    end
    local targetPlayer=Players:GetPlayerFromCharacter(result.Instance:FindFirstAncestorOfClass("Model"))
    if targetPlayer and targetPlayer~=player and not safeArea(hitPos) then
        local otherHum=targetPlayer.Character and targetPlayer.Character:FindFirstChildOfClass("Humanoid")
        if otherHum then otherHum:TakeDamage(12) end
    end
end

local function deployStrike(player,zoneId,nuclear)
    local s=states[player]
    local cfg=zonesById[zoneId]
    if not s or not cfg then return end
    local now=os.clock()
    if nuclear then
        if s.upgrades<57 then announce(player,"핵 전략 타격은 57단계 사일로부터 가능합니다.","error") return end
        if now-s.lastNuke<180 then announce(player,"전략 타격 재정비 중입니다.","error") return end
        if s.cash<18000 or s.oil<1800 then announce(player,"전략 타격 비용: $18,000 + 원유 1,800","error") return end
        s.cash-=18000
        s.oil-=1800
        s.lastNuke=now
    else
        if s.airstrikes<1 then announce(player,"전술 공습 이용권이 없습니다. 상점에서 구매할 수 있습니다.","error") return end
        s.airstrikes-=1
    end
    local origin=cfg.pos+Vector3.new(0,3,0)
    local radius=nuclear and 103 or 69
    local explosion=Instance.new("Part")
    explosion.Name=nuclear and "StrategicBlast" or "TacticalAirburst"
    explosion.Shape=Enum.PartType.Ball
    explosion.Anchored=true
    explosion.CanCollide=false
    explosion.CanQuery=false
    explosion.CanTouch=false
    explosion.Material=Enum.Material.Neon
    explosion.Color=nuclear and Color3.fromRGB(244,157,69) or Color3.fromRGB(255,214,110)
    explosion.Transparency=.18
    explosion.Size=Vector3.new(2,2,2)
    explosion.CFrame=CFrame.new(origin)
    explosion.Parent=World.Folder
    TweenService:Create(explosion,TweenInfo.new(.95,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),{Size=Vector3.new(radius*2,radius*2,radius*2),Transparency=1}):Play()
    Debris:AddItem(explosion,1.05)
    for _,unit in pairs(units) do
        if unit.ownerId~=player.UserId and (unit.position-origin).Magnitude<radius then
            damageUnit(unit,nuclear and 520 or 185,player.UserId)
        end
    end
    for other in pairs(states) do
        if other~=player and other.Character then
            local hrp=other.Character:FindFirstChild("HumanoidRootPart")
            local hum=other.Character:FindFirstChildOfClass("Humanoid")
            if hrp and hum and not safeArea(hrp.Position) and (hrp.Position-origin).Magnitude<radius then
                hum:TakeDamage(nuclear and 130 or 65)
            end
        end
    end
    broadcast((nuclear and "전략 핵탄두" or "전술 공습").." 발사! "..player.DisplayName.." → "..cfg.name)
    sync(player)
end
local function combatTick(dt)
    local now=os.clock()
    for _,u in pairs(units) do
        if units[u.id] then
            local nearest,nearestDistance=nil,math.huge
            local enemyPlayer=nil
            for _,other in pairs(units) do
                if other.id~=u.id and other.ownerId~=u.ownerId then
                    local distance=(other.position-u.position).Magnitude
                    if distance<nearestDistance then nearest=other nearestDistance=distance enemyPlayer=nil end
                end
            end
            for player in pairs(states) do
                if player.UserId~=u.ownerId and player.Character then
                    local hrp=player.Character:FindFirstChild("HumanoidRootPart")
                    local hum=player.Character:FindFirstChildOfClass("Humanoid")
                    if hrp and hum and hum.Health>0 and not safeArea(hrp.Position) then
                        local distance=(hrp.Position-u.position).Magnitude
                        if distance<nearestDistance then nearest=hrp nearestDistance=distance enemyPlayer=hum end
                    end
                end
            end
            local owner=Players:GetPlayerByUserId(u.ownerId)
            local s=owner and states[owner]
            local targetPos=zonesById[s and s.selectedZone or "OMEGA"].pos+Vector3.new(12,1,11)
            if nearest and nearestDistance<math.max(100,u.range*1.15) then
                targetPos=(typeof(nearest)=="Instance") and nearest.Position or nearest.position
            else
                nearest=nil
                enemyPlayer=nil
            end
            local toTarget=Vector3.new(targetPos.X-u.position.X,0,targetPos.Z-u.position.Z)
            local dist=toTarget.Magnitude
            if nearest and nearestDistance<=u.range then
                if now-u.lastAttack>=u.interval then
                    u.lastAttack=now
                    local from=u.position+Vector3.new(0,u.chassis=="infantry" and 4 or 9,0)
                    local to=(typeof(nearest)=="Instance" and nearest.Position or nearest.position)+Vector3.new(0,3,0)
                    tracer(from,to,u.weapon=="launcher" and Color3.fromRGB(255,120,66) or Color3.fromRGB(245,201,107),u.weapon=="launcher" and .55 or .14)
                    if enemyPlayer then enemyPlayer:TakeDamage(u.damage)
                    elseif nearest then damageUnit(nearest,u.damage,u.ownerId) end
                end
            elseif dist>5 then
                local move=math.min(u.speed*dt,dist-4)
                local toward=toTarget.Unit
                local nextPos=u.position+toward*move
                u.position=Vector3.new(nextPos.X,1,nextPos.Z)
                u.model:PivotTo(CFrame.lookAt(u.position,u.position+toward))
            end
            if u.regen>0 then u.hp=math.min(u.maxHp,u.hp+u.regen*dt) end
        end
    end
end
local function captureTick()
    for _,cfg in ipairs(Config.ZONES) do
        local z=zones[cfg.id]
        local strength={}
        for _,u in pairs(units) do
            if (Vector3.new(u.position.X,0,u.position.Z)-cfg.pos).Magnitude<=37 then
                strength[u.ownerId]=(strength[u.ownerId] or 0)+u.capture
            end
        end
        local contenders=0
        local winningId=0
        local power=0
        for uid,num in pairs(strength) do
            if num>0 then contenders+=1 winningId=uid power=num end
        end
        if contenders==1 then
            if z.ownerId==winningId then
                z.progress=100
                z.contenderId=0
            elseif z.ownerId~=0 then
                z.progress=math.max(0,z.progress-math.min(22,5.5*power))
                if z.progress<=0 then z.ownerId=0 z.contenderId=winningId end
            else
                if z.contenderId~=winningId then z.contenderId=winningId z.progress=0 end
                z.progress=math.min(100,z.progress+math.min(22,7.2*power))
                if z.progress>=100 then
                    z.ownerId=winningId
                    z.contenderId=0
                    local victor=Players:GetPlayerByUserId(winningId)
                    if victor then
                        announce(victor,cfg.name.." 점령 성공! 원유 +"..cfg.oil.."/초","success")
                        broadcast(victor.DisplayName.." 군이 "..cfg.name.."을 점령했습니다.")
                    end
                end
            end
        end
        if z.ownerId~=0 then
            local owner=Players:GetPlayerByUserId(z.ownerId)
            if owner and states[owner] then states[owner].oil+=cfg.oil end
        end
        local owner=Players:GetPlayerByUserId(z.ownerId)
        World.SetZoneOwner(cfg.id,owner and owner.DisplayName or "",z.ownerId~=0 and z.ownerId or nil,z.progress,cfg.oil)
    end
end

local function onPlayerAdded(player)
    local plot
    for _,choice in ipairs(World.PLOTS) do if choice.ownerId==0 then plot=choice break end end
    if not plot then
        player:Kick("현재 전장에는 4개의 공장만 배치할 수 있습니다. 다른 서버에 접속해 주세요.")
        return
    end
    plotByPlayer[player]=plot
    World.AssignPlot(plot,player)
    local state=fresh()
    states[player]=state
    local loadedOk,loaded=pcall(function() return store:GetAsync("p_"..player.UserId) end)
    if loadedOk then
        state=deserialize(loaded)
        state.saveEnabled=true
        states[player]=state
    else
        warn("[Dune] DataStore unavailable. Session will NOT persist for",player.Name,loaded)
    end
    for i=1,state.upgrades do World.BuildUpgrade(plot,i) end
    task.spawn(function()
        passUpdate(player)
        sync(player)
        if not state.saveEnabled then announce(player,"데이터 저장 비활성: Studio API 설정을 확인하세요.","alert") end
    end)
    local function spawnCharacter(character)
        task.wait(.1)
        local root=character:WaitForChild("HumanoidRootPart",8)
        if root then root.CFrame=CFrame.new(plot.position+Vector3.new(0,5,-67)) end
    end
    player.CharacterAdded:Connect(spawnCharacter)
    if player.Character then task.spawn(spawnCharacter,player.Character) end
end
local function onPlayerRemoving(player)
    save(player)
    for _,u in pairs(units) do if u.ownerId==player.UserId then removeUnit(u) end end
    for _,z in pairs(zones) do
        if z.ownerId==player.UserId then z.ownerId=0 z.contenderId=0 z.progress=0 end
        if z.contenderId==player.UserId then z.contenderId=0 z.progress=0 end
    end
    local plot=plotByPlayer[player]
    if plot then World.ClearPlot(plot) end
    states[player]=nil
    plotByPlayer[player]=nil
    lastAction[player]=nil
end

local function purchaseRequest(player,kind,key)
    if type(key)~="string" then return end
    if kind=="PASS" then
        local id=Config.PASSES[key]
        if not id or id<=0 then announce(player,"패스 상품 ID가 설정되지 않았습니다.","alert") return end
        local ok,err=pcall(function() MarketplaceService:PromptGamePassPurchase(player,id) end)
        if not ok then announce(player,"상점 연결 실패: "..tostring(err),"error") end
    elseif kind=="PRODUCT" then
        local id=Config.PRODUCTS[key]
        if not id or id<=0 then announce(player,"개발자 상품 ID가 설정되지 않았습니다.","alert") return end
        local ok,err=pcall(function() MarketplaceService:PromptProductPurchase(player,id) end)
        if not ok then announce(player,"상품 구매 연결 실패: "..tostring(err),"error") end
    end
end

local function processReceipt(receipt)
    local player=Players:GetPlayerByUserId(receipt.PlayerId)
    if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
    local s=states[player]
    if not s or not s.saveEnabled then return Enum.ProductPurchaseDecision.NotProcessedYet end
    local reward=nil
    for key,id in pairs(Config.PRODUCTS) do
        if id>0 and receipt.ProductId==id then reward=Config.PRODUCT_REWARDS[key] break end
    end
    if not reward then
        warn("[Dune] Unknown product ID in receipt:",receipt.ProductId)
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end
    local purchaseId=tostring(receipt.PurchaseId)
    if s.receipts[purchaseId] then return Enum.ProductPurchaseDecision.PurchaseGranted end
    local before=serialize(s)
    local ok,result=withLock(player.UserId,function()
        return store:UpdateAsync("p_"..player.UserId,function(old)
            old=type(old)=="table" and old or before
            local receipts=old.Receipts or {}
            if receipts[purchaseId] then return old end
            local updated=serialize(s)
            for k,v in pairs(receipts) do if v then updated.Receipts[k]=true end end
            updated.Cash+=reward.cash or 0
            updated.Oil+=reward.oil or 0
            updated.Airstrikes+=reward.airstrikes or 0
            updated.Receipts[purchaseId]=true
            return updated
        end)
    end)
    if not ok or type(result)~="table" or not (result.Receipts and result.Receipts[purchaseId]) then
        warn("[Dune] Receipt processing retry:",receipt.PurchaseId,result)
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end
    local updated=deserialize(result)
    s.cash=updated.cash
    s.oil=updated.oil
    s.airstrikes=updated.airstrikes
    s.receipts=updated.receipts
    announce(player,"로벅스 상품 지급이 완료되었습니다.","success")
    sync(player)
    return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function initialize()
    if initialized then return end
    initialized=true
    World.CreateEnvironment()
    for _,plot in ipairs(World.PLOTS) do
        plot.prompt.Triggered:Connect(function(player)
            if plot.ownerId~=player.UserId then announce(player,"본인 공장에서만 업그레이드할 수 있습니다.","error") return end
            if rateLimited(player,"BUY_UPGRADE",.25) then return end
            buyUpgrade(player)
        end)
    end
    remote.OnServerEvent:Connect(function(player,action,payload)
        if not states[player] or type(action)~="string" then return end
        if rateLimited(player,action,.18) then return end
        if action=="REQUEST_STATE" then sync(player)
        elseif action=="BUY_UPGRADE" then buyUpgrade(player)
        elseif action=="SELL_OIL" then sellOil(player)
        elseif action=="DEPLOY" then
            if type(payload)~="table" then return end
            spawnUnit(player,payload.loadout,payload.mercenary==true)
        elseif action=="DEV_COMPLETE" then
            if RunService:IsStudio() then
                local st=states[player]
                local pt=plotByPlayer[player]
                if st and pt then
                    for i=st.upgrades+1,#Config.UPGRADES do World.BuildUpgrade(pt,i) end
                    st.upgrades=#Config.UPGRADES
                    st.cash=100000000
                    st.oil=10000
                    st.airstrikes=5
                    announce(player,"Studio 개발 테스트: 60개 시설이 열렸습니다.","success")
                    sync(player)
                end
            end
        elseif action=="SHOOT" then
            if not rateLimited(player,"COMMANDER_SHOOT",.34) then commanderShot(player,payload) end
        elseif action=="TARGET_ZONE" then
            if type(payload)=="string" and zonesById[payload] then
                states[player].selectedZone=payload
                announce(player,"부대 진격 목표: "..zonesById[payload].name,"info")
                sync(player)
            end
        elseif action=="AIRSTRIKE" or action=="NUKE" then
            if type(payload)=="string" and zonesById[payload] then deployStrike(player,payload,action=="NUKE") end
        elseif action=="PURCHASE" then
            if type(payload)=="table" and type(payload.kind)=="string" and type(payload.key)=="string" then
                purchaseRequest(player,payload.kind,payload.key)
            end
        end
    end)
    MarketplaceService.ProcessReceipt=processReceipt
    MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player,passId,wasPurchased)
        if not wasPurchased or not states[player] then return end
        if passId==Config.PASSES.DOUBLE_PRODUCTION or passId==Config.PASSES.ELITE_LOGISTICS then
            task.spawn(function() passUpdate(player) sync(player) end)
        end
    end)
    Players.PlayerAdded:Connect(onPlayerAdded)
    Players.PlayerRemoving:Connect(onPlayerRemoving)
    for _,p in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded,p) end
    task.spawn(function()
        while task.wait(.2) do
            local dt=.2
            combatTick(dt)
        end
    end)
    local counter=0
    task.spawn(function()
        while task.wait(1) do
            counter+=1
            captureTick()
            for player,s in pairs(states) do
                s.cash+=Config.Income(s.upgrades)*(s.doubleProduction and 2 or 1)
                if counter%2==0 then sync(player) end
                if counter%Config.SAVE_INTERVAL==0 then task.spawn(save,player) end
            end
        end
    end)
    game:BindToClose(function()
        local threads={}
        for player in pairs(states) do
            table.insert(threads,task.spawn(function() save(player) end))
        end
        task.wait(2)
    end)
    print("[DUNE ARMORY] 60 upgrades / 5 oilfields / PvP / class workshop / purchases loaded")
end
initialize()
