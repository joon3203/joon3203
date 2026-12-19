local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local DS=game:GetService("DataStoreService")
local HTTP=game:GetService("HttpService")
local Market=game:GetService("MarketplaceService")
local shared=RS:WaitForChild("Aquarium")
local W=require(shared.World);local Sim=require(shared.Simulation);local C=require(shared.Catalog)
local Settings=require(script.Parent.Settings);local Repository=require(script.Parent.Repository)
Players.CharacterAutoLoads=false
local remotes=Instance.new("Folder");remotes.Name="Remotes";remotes.Parent=shared
local function remote(name) local r=Instance.new("RemoteEvent");r.Name=name;r.Parent=remotes;return r end
local Command=remote("Command");local Snapshot=remote("Snapshot");local Notice=remote("Notice")
local sessions={};local loading={};local closing=false
local persistent=not Run:IsStudio() or Settings.StudioPersistence
local store=persistent and DS:GetDataStore(Settings.DataStoreName) or nil
local function sync(s)
    local valid={}
    for _,t in ipairs(s.profile.tanks) do
        valid[t.id]=true
        if not s.sims[t.id] then s.sims[t.id]=Sim.new(s.seed) end
        Sim.sync(s.sims[t.id],W.creatures(s.profile,t.id),t)
    end
    for id in pairs(s.sims) do if not valid[id] then s.sims[id]=nil end end
    if not W.tank(s.profile,s.active) then s.active=s.profile.tanks[1].id end
end
local function emit(player,s,full)
    if not s.ready then return end
    local data={active=s.active,simulation=Sim.snapshot(s.sims[s.active]),save=s.saveState,seq=s.seq}
    if full then
        data.profile=W.copy(s.profile);data.profile.receipts=nil;data.profile.lease=nil;data.profile.commit=nil
    end
    Snapshot:FireClient(player,data)
end
local function fail(player,s,reason)
    s.frozen=true;s.saveState=reason
    Notice:FireClient(player,false,reason)
end
local function save(player,s,release)
    if s.busy then return false end
    if not persistent then s.saveState="local";return true end
    s.busy=true
    local result,reason=s.repo:save(s.profile,release)
    if result then
        s.profile=result;s.frozen=false;s.saveState=release and "closed" or "saved";s.lastSave=os.clock();sync(s)
    else fail(player,s,reason) end
    s.busy=false
    return result~=nil
end
local function add(player)
    if loading[player] or sessions[player] or closing then return end
    loading[player]=true
    local profile,repo
    if persistent then
        repo=Repository.new(store,game.JobId..":"..HTTP:GenerateGUID(false),os.time,Settings.LeaseSeconds)
        for attempt=1,3 do
            local reason;profile,reason=repo:acquire(player.UserId)
            if profile then break end
            if attempt<3 then task.wait(attempt*2) else
                loading[player]=nil;player:Kick("Aquarium data unavailable ("..tostring(reason).."). Please retry shortly.");return
            end
        end
    else profile=W.new(os.time()) end
    if not player.Parent or closing then
        if repo then repo:save(profile,true) end
        loading[player]=nil;return
    end
    if Settings.ExpansionPassId>0 then
        local ok,owns=pcall(function() return Market:UserOwnsGamePassAsync(player.UserId,Settings.ExpansionPassId) end)
        if ok and owns then profile.plotWidth=20 end
    end
    local s={profile=profile,repo=repo,sims={},seed=player.UserId%2147483647,active=profile.tanks[1].id,
        ready=false,tokens=10,refill=os.clock(),seq=0,saveState=persistent and "saved" or "local",busy=false,frozen=false,lastSave=os.clock(),feedAt={}}
    sessions[player]=s;loading[player]=nil;sync(s)
end
Players.PlayerAdded:Connect(add);for _,p in ipairs(Players:GetPlayers()) do task.spawn(add,p) end
local function remove(player)
    local s=sessions[player];if not s or s.removing then return end
    s.removing=true
    s.ready=false;s.departing=true
    local deadline=os.clock()+20
    while s.busy and os.clock()<deadline do task.wait(0.1) end
    -- Complete an ambiguous pending commit before releasing the lease.
    if s.repo and s.repo.pending and not s.busy then save(player,s,false) end
    if not s.busy then
        for attempt=1,3 do if save(player,s,true) then break end;task.wait(attempt) end
    end
    sessions[player]=nil
end
Players.PlayerRemoving:Connect(remove)
Command.OnServerEvent:Connect(function(player,a)
    local s=sessions[player];if not s or type(a)~="table" then return end
    local now=os.clock();s.tokens=math.min(10,s.tokens+(now-s.refill)*4);s.refill=now
    if s.tokens<1 then return end;s.tokens=s.tokens-1
    if a.kind=="ready" then s.ready=true;emit(player,s,true);return end
    if s.busy or s.frozen or s.departing then Notice:FireClient(player,false,"saving");return end
    if persistent and os.time()>=s.repo.expires-Settings.LeaseSafetyMargin then fail(player,s,"saving");return end
    if type(a.seq)~="number" or a.seq%1~=0 or a.seq<=s.seq or a.seq>s.seq+1000 then return end
    s.seq=a.seq -- duplicate packets cannot reapply purchases or rewards
    if a.kind=="select" then
        if W.tank(s.profile,a.tank) then s.active=a.tank;emit(player,s,true) end
        return
    end
    if a.kind=="save" then task.spawn(function() save(player,s,false);emit(player,s,true) end);return end
    if a.kind=="feed" then
        local sim=s.sims[a.tank]
        if a.tank~=s.active or not sim or not Sim.validFeed(a.x) or now-(s.feedAt[a.tank] or -100)<2.5 or not Sim.canFeed(sim,a.x) then Notice:FireClient(player,false,"cooldown");return end
    end
    local profile,reason=W.apply(s.profile,a)
    if not profile then Notice:FireClient(player,false,reason);return end
    s.profile=profile;sync(s)
    if a.kind=="feed" then
        s.feedAt[a.tank]=now;Sim.feed(s.sims[a.tank],a.x)
    elseif a.kind=="create" then s.active=reason end
    Notice:FireClient(player,true,reason);emit(player,s,true)
end)
local acc,waterAcc,send,full=0,0,0,0
Run.Heartbeat:Connect(function(dt)
    acc=math.min(acc+dt,0.5);waterAcc=math.min(waterAcc+dt,2)
    while acc>=0.1 do
        acc=acc-0.1
        for _,s in pairs(sessions) do
            if s.ready and not s.busy and not s.frozen and not s.departing then
                -- Every owned tank progresses, including food in tanks not currently viewed.
                for _,sim in pairs(s.sims) do Sim.step(sim,0.1) end
                local byId={};for _,f in ipairs(s.profile.creatures) do byId[f.id]=f end
                for _,sim in pairs(s.sims) do
                    for _,f in ipairs(sim.fish) do if byId[f.id] then
                        local creature=byId[f.id];local bites=math.max(0,f.bites-(f.savedBites or 0))
                        creature.satiety=1-f.hunger;creature.affection=math.min(100,(creature.affection or 0)+bites*2)
                        f.savedBites=f.bites
                    end end
                end
            end
        end
    end
    if waterAcc>=1 then
        local elapsed=waterAcc;waterAcc=0
        for _,s in pairs(sessions) do
            if not s.busy and not s.frozen and not s.departing then W.step(s.profile,elapsed*60,false);sync(s) end
        end
    end
    send=send+dt;full=full+dt
    if send>=0.2 then
        send=0;local all=full>=2;if all then full=0 end
        for player,s in pairs(sessions) do if s.ready then emit(player,s,all) end end
    end
end)
task.spawn(function()
    while not closing do
        task.wait(5)
        for player,s in pairs(sessions) do
            if persistent and not s.busy and not s.departing then
                if os.time()>=s.repo.expires-5 then s.frozen=true;player:Kick("Save connection lost. Rejoin to recover your last committed aquarium.")
                elseif s.frozen or os.clock()-s.lastSave>=Settings.SaveInterval then
                    task.spawn(function() save(player,s,false);emit(player,s,true) end)
                end
            end
        end
    end
end)
-- Commerce is fully dormant until approved IDs/configuration are supplied.
Market.ProcessReceipt=function(receipt)
    local player=Players:GetPlayerByUserId(receipt.PlayerId);local s=player and sessions[player]
    local def=Settings.Products[receipt.ProductId]
    if not Settings.CommerceEnabled or not persistent or not def or not C.Species[def.species] or not s or s.busy or s.frozen or s.departing then return Enum.ProductPurchaseDecision.NotProcessedYet end
    if s.profile.receipts[receipt.PurchaseId] then return Enum.ProductPurchaseDecision.PurchaseGranted end
    local count=0;for _ in pairs(s.profile.receipts) do count=count+1 end
    if count>=10000 or #s.profile.creatures>=W.MaxCreatures then return Enum.ProductPurchaseDecision.NotProcessedYet end
    local candidate=W.copy(s.profile)
    local f=W.addCreature(candidate,candidate.tanks[1].id,def.species,false,nil,true)
    f.recovery=true -- claimed through protected recovery UI, never forced into an overstocked tank
    candidate.receipts[receipt.PurchaseId]=true
    s.busy=true
    local result,reason=s.repo:save(candidate,false)
    if result then s.profile=result;s.saveState="saved";s.lastSave=os.clock();sync(s)
    else fail(player,s,reason) end
    s.busy=false
    if result then emit(player,s,true);return Enum.ProductPurchaseDecision.PurchaseGranted end
    return Enum.ProductPurchaseDecision.NotProcessedYet
end
Market.PromptGamePassPurchaseFinished:Connect(function(player,id,purchased)
    if not purchased or id~=Settings.ExpansionPassId then return end
    local s=sessions[player];if not s or s.busy or s.frozen then return end
    local ok,owns=pcall(function() return Market:UserOwnsGamePassAsync(player.UserId,id) end)
    if ok and owns and sessions[player]==s and not s.busy and not s.frozen then s.profile.plotWidth=20;emit(player,s,true) end
end)
game:BindToClose(function()
    closing=true
    local remaining=0
    for player in pairs(sessions) do remaining=remaining+1;task.spawn(function() remove(player);remaining=remaining-1 end) end
    local deadline=os.clock()+25
    while remaining>0 and os.clock()<deadline do task.wait(0.1) end
end)
print("[Aquarium v05] server ready; storage="..(persistent and "DataStore" or "Studio memory").."; commerce="..tostring(Settings.CommerceEnabled))
