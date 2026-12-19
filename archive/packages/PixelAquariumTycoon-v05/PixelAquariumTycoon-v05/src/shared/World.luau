-- Pure authoritative domain. No DataStore/UI/remote calls, and no client-supplied prices.
local C=require(script.Parent.Catalog)
local Genetics=require(script.Parent.Genetics)
local Experience=require(script.Parent.Experience)
local W={Schema=2,MaxCreatures=160,MaxTanks=8}
local function finite(x) return type(x)=="number" and x==x and math.abs(x)<math.huge end
local function integer(x,lo,hi) return finite(x) and x%1==0 and x>=lo and x<=hi end
local function clamp(x,lo,hi) return math.clamp(x,lo,hi) end
local function copy(v)
    if type(v)~="table" then return v end
    local t={}; for k,x in pairs(v) do t[k]=copy(x) end; return t
end
W.copy=copy; W.finite=finite
local function nextId(p,prefix) p.serial=p.serial+1; return prefix..p.serial end
function W.volume(t) return t.w*t.h*27*0.9 end -- fixed height 30 cm, 10% displacement
function W.capacity(t) return math.min(60,math.floor(W.volume(t)/5)) end
function W.occupied(p) local n=0; for _,t in ipairs(p.tanks) do n=n+t.w*t.h end; return n end
function W.tank(p,id) for _,t in ipairs(p.tanks) do if t.id==id then return t end end; return nil end
function W.creatures(p,id)
    local a={}; for _,f in ipairs(p.creatures) do if f.tank==id and not f.recovery then table.insert(a,f) end end; return a
end
function W.validRect(p,x,y,w,h,ignore)
    if not(integer(x,0,19) and integer(y,0,4) and integer(w,1,20) and integer(h,1,5)) then return false end
    if x+w>p.plotWidth or y+h>5 then return false end
    for _,t in ipairs(p.tanks) do
        if t.id~=ignore and x<t.x+t.w and x+w>t.x and y<t.y+t.h and y+h>t.y then return false end
    end
    return true
end
local function tank(p,x,y,w,h)
    return {id=nextId(p,"T"),x=x,y=y,w=w,h=h,substrate="sand",equipment={},plants={},decor={},
        light=0.65,setTemp=24,feedWaste=0,autoClock=0,
        water={temp=24,ph=7,gh=7,kh=3,ammonia=0,nitrite=0,nitrate=8,oxygen=7,tds=150,
            bacteriaA=0.08,bacteriaB=0.03,turbidity=0,load=0,greenSpot=0,filament=0,diatom=0},
        breeding=true,gameHours=0,lastCare=-999}
end
function W.addCreature(p,id,species,juvenile,parents,paid)
    local def=C.Species[species]; local serial=p.serial+1
    local f={id=nextId(p,"F"),tank=id,species=species,sex=serial%2==0 and "F" or "M",
        age=juvenile and 0 or def.matureHours,health=100,stress=0,satiety=0.8,
        color=0.55+(serial%31)/100,pattern=1+serial%4,grade=1,lineage=parents or {},
        brood=0,cooldown=0,paid=paid or false,recovery=false,generation=1,molt=0}
    table.insert(p.creatures,f); return f
end
function W.new(now)
    local p={schema=2,serial=0,coins=2400,plotWidth=10,tanks={},creatures={},hours=0,lastSeen=now,
        receipts={},revision=0,quests={feed=false,plant=false,birth=false},stats={feeds=0,births=0,sold=0},preferences={language="en",motion=true,gentle=true}}
    local t=tank(p,0,0,4,3); table.insert(p.tanks,t)
    t.equipment={filter="sponge",light="led",test="test",scraper="scraper",siphon="siphon"}
    t.water.ph=6.8; t.water.bacteriaA=0.45; t.water.bacteriaB=0.3 -- partly cycled starter, never perfect
    for _,spec in ipairs({{"guppy",4},{"neon",6},{"crs",4}}) do for _=1,spec[2] do W.addCreature(p,t.id,spec[1],false) end end
    t.plants={{id=nextId(p,"P"),kind="rotala",x=0.7,y=0.9,growth=1,health=1,attached=false},{id=nextId(p,"P"),kind="vallis",x=0.15,y=0.9,growth=1,health=1,attached=false}}
    t.decor={{id=nextId(p,"D"),kind="wood",x=0.4,y=0.85}}
    table.insert(t.plants,{id=nextId(p,"P"),kind="anubias",x=.39,y=.84,growth=1,health=1,attached=true})
    table.insert(t.plants,{id=nextId(p,"P"),kind="moss",x=.48,y=.88,growth=1,health=1,attached=true})
    table.insert(t.plants,{id=nextId(p,"P"),kind="hairgrass",x=.85,y=.90,growth=1,health=1,attached=false})
    table.insert(t.decor,{id=nextId(p,"D"),kind="dragon",x=.58,y=.9})
    return p
end
local function spend(p,n) if p.coins<n then return false end; p.coins=p.coins-n; return true end
local function creature(p,id) for _,f in ipairs(p.creatures) do if f.id==id then return f end end end
local function point(x,y) return finite(x) and finite(y) and x>=0.04 and x<=0.96 and y>=0.25 and y<=0.9 end
local function findAnchor(t,x,y)
    local anchor=nil;local closest=.20^2
    for _,o in ipairs(t.decor) do
        if o.kind=="wood" or o.kind=="seiryu" or o.kind=="lava" or o.kind=="dragon" then
            local distance=(x-o.x)^2+(y-o.y)^2
            if distance<closest then closest=distance;anchor=o.id end
        end
    end
    return anchor
end
local function compatible(p,t,species,ignore)
    local def=C.Species[species]
    for _,f in ipairs(W.creatures(p,t.id)) do
        if f.id~=ignore and ((species=="betta" and (f.species=="betta" or C.Species[f.species].behavior=="graze")) or (f.species=="betta" and def.behavior=="graze")) then return false end
    end
    return true
end
local function apply(p,a)
    if type(a)~="table" or type(a.kind)~="string" then return false,"invalid" end
    local t=W.tank(p,a.tank)
    if a.kind=="create" then
        if #p.tanks>=W.MaxTanks or not W.validRect(p,a.x,a.y,a.w,a.h) then return false,"space" end
        if not spend(p,100+a.w*a.h*15) then return false,"coins" end
        local new=tank(p,a.x,a.y,a.w,a.h); table.insert(p.tanks,new); return true,new.id
    elseif a.kind=="research" then
        if a.item~="filtration" and a.item~="plants" and a.item~="breeding" then return false,"invalid" end
        p.research=p.research or {}
        local level=p.research[a.item] or 0
        if level>=3 then return false,"owned" end
        if not spend(p,200*(level+1)^2) then return false,"coins" end
        p.research[a.item]=level+1;return true,"researched"
    elseif a.kind=="preference" then
        if a.key=="language" and (a.value=="en" or a.value=="ko") then p.preferences.language=a.value
        elseif (a.key=="motion" or a.key=="gentle") and type(a.value)=="boolean" then p.preferences[a.key]=a.value
        else return false,"invalid" end
        return true,"ok"
    elseif a.kind=="recover" then
        local f=creature(p,a.id)
        if not f or not f.recovery or not t or #W.creatures(p,t.id)>=W.capacity(t) or not compatible(p,t,f.species) then return false,"capacity" end
        f.tank=t.id; f.recovery=false; f.health=70; f.stress=25; f.satiety=0.7; return true,"recovered"
    end
    if not t then return false,"tank" end
    if a.kind=="resize" then
        if not W.validRect(p,a.x,a.y,a.w,a.h,t.id) then return false,"space" end
        if #W.creatures(p,t.id)>math.min(60,math.floor(a.w*a.h*24.3/5)) then return false,"capacity" end
        local cost=math.max(0,a.w*a.h-t.w*t.h)*15
        if not spend(p,cost) then return false,"coins" end
        t.x=a.x;t.y=a.y;t.w=a.w;t.h=a.h; return true,"ok"
    elseif a.kind=="demolish" then
        if #p.tanks<=1 then return false,"lastTank" end
        local occupants=W.creatures(p,t.id)
        local eggs={}
        for _,egg in ipairs(p.clutches or {}) do if egg.tank==t.id then table.insert(eggs,egg) end end
        if #occupants>0 or #eggs>0 then
            local target=W.tank(p,a.target)
            if not target or target==t or #W.creatures(p,target.id)+#occupants>W.capacity(target) then return false,"transfer" end
            for _,f in ipairs(occupants) do
                if not compatible(p,target,f.species) then return false,"compatibility" end
                f.tank=target.id
            end
            for _,egg in ipairs(eggs) do egg.tank=target.id end
        end
        for i,v in ipairs(p.tanks) do if v.id==t.id then table.remove(p.tanks,i);break end end
        p.coins=p.coins+40; return true,"demolished"
    elseif a.kind=="nickname" then
        local f=creature(p,a.id)
        if not f or not integer(a.value,1,#Experience.Names) then return false,"invalid" end
        f.nickname=a.value
        if not p.quests.nickname then p.quests.nickname=true;p.coins=p.coins+25 end
        return true,"named"
    elseif a.kind=="selectBreeder" then
        local f=creature(p,a.id)
        if not f or f.tank~=t.id or f.recovery or type(a.value)~="boolean" then return false,"invalid" end
        f.selected=a.value;return true,"ok"
    elseif a.kind=="buyFish" then
        local def=C.Species[a.item]
        if not def then return false,"invalid" end
        if #p.creatures>=W.MaxCreatures or #W.creatures(p,t.id)>=W.capacity(t) then return false,"capacity" end
        if not compatible(p,t,a.item) then return false,"compatibility" end
        if not spend(p,def.price) then return false,"coins" end
        W.addCreature(p,t.id,a.item,false); return true,"bought"
    elseif a.kind=="sellFish" then
        local f=creature(p,a.id)
        if not f or f.tank~=t.id or f.recovery then return false,"invalid" end
        if f.paid then return false,"protected" end
        local def=C.Species[f.species]
        local value=math.floor(def.sell*(0.2+0.8*math.min(1,f.age/def.matureHours))*(0.5+f.health/200)*(1+(f.grade-1)*0.15))
        for i,v in ipairs(p.creatures) do if v.id==f.id then table.remove(p.creatures,i);break end end
        p.coins=p.coins+value;p.stats.sold=p.stats.sold+1; return true,"sold"
    elseif a.kind=="transfer" then
        local f=creature(p,a.id); local target=W.tank(p,a.target)
        if not f or f.tank~=t.id or f.recovery or not target or target==t then return false,"invalid" end
        if #W.creatures(p,target.id)>=W.capacity(target) then return false,"capacity" end
        if not compatible(p,target,f.species,f.id) then return false,"compatibility" end
        f.tank=target.id; f.stress=math.min(100,f.stress+10);return true,"moved"
    elseif a.kind=="buyEquipment" then
        local def=C.Equipment[a.item];if not def then return false,"invalid" end
        if t.equipment[def.slot]==a.item then return false,"owned" end
        if not spend(p,def.price) then return false,"coins" end
        t.equipment[def.slot]=a.item
        if def.slot=="filter" then t.water.bacteriaA=t.water.bacteriaA*0.5;t.water.bacteriaB=t.water.bacteriaB*0.5 end
        return true,"installed"
    elseif a.kind=="substrate" then
        if not C.Substrates[a.item] then return false,"invalid" end
        if t.substrate==a.item then return false,"owned" end
        if not spend(p,C.Substrates[a.item].price) then return false,"coins" end
        t.substrate=a.item; t.water.turbidity=clamp(t.water.turbidity+0.2,0,1);return true,"ok"
    elseif a.kind=="plant" or a.kind=="decorate" then
        local list=a.kind=="plant" and t.plants or t.decor
        local def=(a.kind=="plant" and C.Plants or C.Decor)[a.item]
        if not def or #list>=24 or not point(a.x,a.y) then return false,"invalid" end
        local anchor=nil
        if a.kind=="plant" and def.attach then
            anchor=findAnchor(t,a.x,a.y)
            if not anchor then return false,"attach" end
        end
        if not spend(p,def.price) then return false,"coins" end
        table.insert(list,{id=nextId(p,a.kind=="plant" and "P" or "D"),kind=a.item,x=a.x,y=(a.kind=="plant" and not def.attach) and .9 or a.y,growth=0.55,health=1,attached=def.attach or false,anchor=anchor})
        if a.kind=="plant" and not p.quests.plant then p.quests.plant=true;p.coins=p.coins+75 end
        return true,"placed"
    elseif a.kind=="moveObject" then
        if not point(a.x,a.y) then return false,"invalid" end
        for _,o in ipairs(t.plants) do if o.id==a.id then
            if o.attached then
                local anchor=findAnchor(t,a.x,a.y);if not anchor then return false,"attach" end
                o.anchor=anchor;o.y=a.y
            else o.y=.9 end
            o.x=a.x;return true,"moved"
        end end
        for _,o in ipairs(t.decor) do if o.id==a.id then
            local dx,dy=a.x-o.x,a.y-o.y
            for _,plant in ipairs(t.plants) do if plant.anchor==o.id then
                local x,y=plant.x+dx,plant.y+dy
                if not point(x,y) then return false,"invalid" end
                plant.x=x;plant.y=y
            end end
            o.x=a.x;o.y=a.y;return true,"moved"
        end end
        return false,"invalid"
    elseif a.kind=="trim" or a.kind=="propagate" then
        for _,plant in ipairs(t.plants) do
            if plant.id==a.id then
                if plant.growth<1.1 then return false,"growth" end
                if a.kind=="trim" then
                    plant.growth=0.6;p.coins=p.coins+math.floor(C.Plants[plant.kind].price*0.3)
                else
                    if #t.plants>=24 or not point(a.x,a.y) then return false,"invalid" end
                    local anchor=plant.attached and findAnchor(t,a.x,a.y) or nil
                    if plant.attached and not anchor then return false,"attach" end
                    plant.growth=0.65
                    table.insert(t.plants,{id=nextId(p,"P"),kind=plant.kind,x=a.x,y=plant.attached and a.y or .9,growth=0.3,health=plant.health,attached=plant.attached,anchor=anchor})
                end
                return true,"ok"
            end
        end
        return false,"invalid"
    elseif a.kind=="light" then
        if not finite(a.value) or a.value<0 or a.value>1 then return false,"invalid" end
        t.light=a.value;return true,"ok"
    elseif a.kind=="temperature" then
        if not finite(a.value) or a.value<18 or a.value>30 then return false,"invalid" end
        t.setTemp=a.value;return true,"ok"
    elseif a.kind=="breeding" then
        if type(a.value)~="boolean" then return false,"invalid" end
        t.breeding=a.value;return true,"ok"
    elseif a.kind=="waterChange" then
        if not finite(a.ratio) or a.ratio<0.1 or a.ratio>0.5 then return false,"invalid" end
        if p.hours-t.lastCare<0.03 then return false,"cooldown" end
        if not spend(p,12) then return false,"coins" end
        local w=t.water; local r=a.ratio
        local shock=math.abs(w.temp-23)*r*3+math.abs(w.gh-8)*r+math.abs(w.ph-7.2)*r*10
        for _,f in ipairs(W.creatures(p,t.id)) do f.stress=clamp(f.stress+shock,0,100) end
        for key,fresh in pairs({temp=23,ph=7.2,gh=8,kh=4,ammonia=0,nitrite=0,nitrate=2,tds=160,turbidity=0}) do w[key]=w[key]*(1-r)+fresh*r end
        w.oxygen=math.min(9,w.oxygen+r);t.feedWaste=t.feedWaste*(1-r);t.lastCare=p.hours; return true,"changed"
    elseif a.kind=="clean" then
        if not t.equipment.scraper then return false,"tool" end
        if not spend(p,5) then return false,"coins" end
        t.water.greenSpot=t.water.greenSpot*0.2;t.water.filament=t.water.filament*0.6;t.water.diatom=t.water.diatom*0.3
        return true,"cleaned"
    elseif a.kind=="feed" then
        if not finite(a.x) or a.x<36 or a.x>924 then return false,"invalid" end
        if not spend(p,2) then return false,"coins" end
        t.feedWaste=t.feedWaste+0.06;p.stats.feeds=p.stats.feeds+1
        if not p.quests.feed then p.quests.feed=true;p.coins=p.coins+50 end
        return true,"fed"
    end
    return false,"invalid"
end
function W.apply(profile,a)
    local candidate=copy(profile)
    local ok,reason=apply(candidate,a)
    if not ok then return nil,reason end
    return candidate,reason
end
local function outside(v,range) return math.max(0,range[1]-v,v-range[2]) end
function W.step(p,seconds,offline)
    local hours=seconds/3600
    if hours<=0 then return end
    p.hours=p.hours+hours
    for _,t in ipairs(p.tanks) do
        local w=t.water; local fish=W.creatures(p,t.id);local liters=W.volume(t)
        local load=0; local plantMass=0;local upkeep=0
        for _,f in ipairs(fish) do load=load+C.Species[f.species].load*(0.25+0.75*math.min(1,f.age/C.Species[f.species].matureHours)) end
        for _,plant in ipairs(t.plants) do
            if plant.attached and not plant.anchor then plant.anchor=findAnchor(t,plant.x,plant.y) end
            plantMass=plantMass+plant.growth
        end
        for _,id in pairs(t.equipment) do upkeep=upkeep+C.Equipment[id].upkeep end
        local powered=p.coins>0
        local filter=powered and C.Equipment[t.equipment.filter] or nil
        local research=p.research or {}
        local efficiency=filter and math.min(1,filter.capacity*(1+.1*(research.filtration or 0))/liters) or 0
        local breedRate=1+.05*(research.breeding or 0)
        local oxygenFactor=clamp(w.oxygen/6,0,1)
        w.load=load
        local mineral=0
        for _,o in ipairs(t.decor) do if o.kind=="seiryu" then mineral=mineral+0.003 elseif o.kind=="wood" then mineral=mineral-0.002 end end
        w.gh=clamp(w.gh+mineral*hours,1,25)
        if t.substrate=="buffer" then w.kh=math.max(0.5,w.kh-hours*0.01) end
        local targetPH=t.substrate=="buffer" and 6.5 or 7+mineral*10
        w.ph=clamp(w.ph+(targetPH-w.ph)*math.min(1,hours*0.02/math.max(1,w.kh)),5,9)
        local targetTemp=powered and t.equipment.heater and t.setTemp or 23
        if powered and t.equipment.fan then targetTemp=targetTemp-2 end
        w.temp=w.temp+(targetTemp-w.temp)*math.min(1,hours*0.4)
        w.bacteriaA=clamp(w.bacteriaA+hours*(efficiency*0.009*oxygenFactor-0.001*(1-efficiency)),0,1)
        w.bacteriaB=clamp(w.bacteriaB+hours*(efficiency*0.006*oxygenFactor-0.001*(1-efficiency)),0,1)
        local waste=math.min(t.feedWaste,hours*0.08)
        t.feedWaste=t.feedWaste-waste
        w.ammonia=math.max(0,w.ammonia+hours*load/liters*0.8+waste*100/liters)
        local a=math.min(w.ammonia,hours*w.bacteriaA*efficiency*0.12*oxygenFactor)
        w.ammonia=w.ammonia-a;w.nitrite=w.nitrite+a
        local b=math.min(w.nitrite,hours*w.bacteriaB*efficiency*0.10*oxygenFactor)
        w.nitrite=w.nitrite-b;w.nitrate=math.max(0,w.nitrate+b-hours*plantMass*0.015)
        local light=powered and t.equipment.light and t.light or 0.15
        w.oxygen=clamp(w.oxygen+hours*((powered and t.equipment.air and 0.3 or 0.08)+light*plantMass*0.015-load*0.015-a*0.5),1,10)
        w.greenSpot=clamp(w.greenSpot+hours*(light*0.007*(1+w.nitrate/30)-0.002),0,1)
        w.filament=clamp(w.filament+hours*(math.max(0,light-0.5)*0.014*(1+w.nitrate/20)-0.002),0,1)
        w.diatom=clamp(w.diatom+hours*((1-w.bacteriaB)*0.008-0.003),0,1)
        for _,f in ipairs(fish) do for key,rate in pairs(C.Species[f.species].eats or {}) do w[key]=math.max(0,w[key]-hours*rate) end end
        w.turbidity=clamp(w.turbidity+hours*(t.feedWaste*0.01-efficiency*0.02),0,1)
        w.tds=clamp(w.gh*16+w.kh*8+w.nitrate*2,30,600)
        local safe=w.ammonia<0.25 and w.nitrite<0.3 and w.oxygen>4
        for _,plant in ipairs(t.plants) do
            local def=C.Plants[plant.kind]
            local co2=powered and t.equipment.co2 and 1 or 0.25
            local nutrition=t.substrate=="nutrient" and 1 or 0.5+math.min(0.5,w.nitrate/20)
            local suitability=math.min(1,light/def.light,co2/math.max(0.1,def.co2))*nutrition
            plant.health=clamp(plant.health+hours*(suitability-0.45)*0.03,0.1,1)
            if safe then plant.growth=clamp(plant.growth+hours*def.growth*suitability*plant.health*(1+.1*(research.plants or 0)),0.1,1.5) end
        end
        if t.equipment.feeder and powered then
            t.autoClock=t.autoClock+hours
            if t.autoClock>=6 and p.coins>=2 then
                t.autoClock=t.autoClock%6;p.coins=p.coins-2;t.feedWaste=t.feedWaste+0.08
                for _,f in ipairs(fish) do f.satiety=math.min(1,f.satiety+0.4) end
            end
        end
        local births={}
        local speciesCounts={};for _,f in ipairs(fish) do speciesCounts[f.species]=(speciesCounts[f.species] or 0)+1 end
        for _,f in ipairs(fish) do
            local def=C.Species[f.species]
            f.satiety=clamp(f.satiety-hours*0.012,0,1)
            local stress=outside(w.temp,def.temp)*4+outside(w.ph,def.ph)*14+outside(w.gh,def.gh)*2+outside(w.kh,def.kh)*2+w.ammonia*50+w.nitrite*50+math.max(0,4-w.oxygen)*10
            if (speciesCounts[f.species] or 0)<def.minGroup then stress=stress+12 end
            if filter and not filter.shrimpSafe and def.behavior=="graze" then stress=stress+8 end
            f.stress=clamp(f.stress+(stress-f.stress)*math.min(1,hours*0.4),0,100)
            if not offline then
                local delta=hours*(f.stress<20 and f.satiety>0.15 and .8 or -f.stress*.025-.1)
                if delta<0 and p.preferences.gentle~=false then delta=delta*.35 end
                f.health=clamp(f.health+delta,0,100)
                if f.health<=0 then f.recovery=true;f.brood=0 end -- rescue for ALL animals, avoids permanent paid loss
            end
            if safe and f.stress<45 and f.satiety>0.1 and not f.recovery then
                f.age=math.min(def.lifespanHours,f.age+hours)
                f.cooldown=math.max(0,f.cooldown-hours)
                f.molt=(f.molt+hours)%48
                if f.brood>0 then
                    f.brood=math.max(0,f.brood-hours*breedRate)
                    if f.brood==0 then table.insert(births,f);f.cooldown=36 end
                elseif t.breeding and f.selected~=false and f.sex=="F" and f.age>=def.matureHours and f.cooldown==0 and def.breeding~="brackish_larvae" then
                    local habitat=def.breeding~="cave" and def.breeding~="nest"
                    for _,o in ipairs(t.decor) do if def.breeding=="cave" and o.kind=="hide" then habitat=true end end
                    if def.breeding=="nest" and #t.plants>0 then habitat=true end
                    if habitat then
                        for _,mate in ipairs(fish) do
                            if mate.species==f.species and mate.selected~=false and not mate.recovery and mate.sex=="M" and mate.age>=def.matureHours and mate.health>65 then
                                f.mate={id=mate.id,color=mate.color,pattern=mate.pattern,generation=mate.generation}
                                if def.breeding=="eggs" or def.breeding=="cave" or def.breeding=="nest" then
                                    p.clutches=p.clutches or {}
                                    if #p.clutches<64 then
                                        table.insert(p.clutches,{id=nextId(p,"E"),tank=t.id,species=f.species,remaining=def.broodHours,
                                            count=3,mother={id=f.id,color=f.color,pattern=f.pattern,generation=f.generation},father=copy(f.mate)})
                                        f.cooldown=36
                                    end
                                else f.brood=def.broodHours end
                                break
                            end
                        end
                    end
                end
            end
        end
        -- Spawned eggs survive independently of the mother. Risky water pauses incubation.
        for i=#(p.clutches or {}),1,-1 do
            local egg=p.clutches[i]
            if egg.tank==t.id then
                if safe then egg.remaining=math.max(0,egg.remaining-hours*breedRate) end
                if egg.remaining==0 and safe then
                    local room=math.min(W.capacity(t)-#W.creatures(p,t.id),W.MaxCreatures-#p.creatures)
                    local hatch=math.min(room,egg.count)
                    for _=1,hatch do
                        local child=W.addCreature(p,t.id,egg.species,true,{egg.mother.id,egg.father.id})
                        local traits=Genetics.child(p,egg.mother,egg.father)
                        child.color=traits.color;child.pattern=traits.pattern;child.grade=traits.grade;child.generation=traits.generation
                        p.stats.births=p.stats.births+1
                        if not p.quests.birth then p.quests.birth=true;p.coins=p.coins+120 end
                    end
                    egg.count=egg.count-hatch
                    if egg.count==0 then table.remove(p.clutches,i) end
                end
            end
        end
        for _,mother in ipairs(births) do
            local room=math.min(W.capacity(t)-#W.creatures(p,t.id),W.MaxCreatures-#p.creatures)
            if room>0 then
                local juvenile=W.addCreature(p,t.id,mother.species,true,{mother.id,mother.mate and mother.mate.id or "unknown"})
                local traits=Genetics.child(p,mother,mother.mate)
                juvenile.color=traits.color;juvenile.pattern=traits.pattern
                juvenile.grade=traits.grade;juvenile.generation=traits.generation
                p.stats.births=p.stats.births+1
                if not p.quests.birth then p.quests.birth=true;p.coins=p.coins+120 end
            else mother.brood=1 end -- hold birth until safe capacity exists
        end
        t.gameHours=t.gameHours+hours
        local healthy=0;for _,f in ipairs(fish) do if not f.recovery and f.health>50 then healthy=healthy+1 end end
        local income=healthy*0.3+#t.plants*0.15
        p.coins=clamp(p.coins+hours*(income*(offline and 0.3 or 1)-upkeep),0,100000000)
    end
end
function W.offline(p,now)
    local elapsed=clamp(now-p.lastSeen,0,28800)
    local gameSeconds=elapsed*0.25 -- literal specification: not multiplied by online 60x
    local remaining=gameSeconds
    while remaining>0 do local dt=math.min(remaining,300);W.step(p,dt,true);remaining=remaining-dt end
    p.lastSeen=math.max(p.lastSeen,now)
    return {realSeconds=elapsed,gameSeconds=gameSeconds}
end
local function validate(p)
    if type(p)~="table" or p.schema~=2 or not integer(p.serial,0,1000000000) or not finite(p.coins) or p.coins<0 or p.coins>100000000 then return false end
    if not integer(p.plotWidth,10,20) or not finite(p.hours) or p.hours<0 or not finite(p.lastSeen) then return false end
    if type(p.tanks)~="table" or #p.tanks<1 or #p.tanks>8 or type(p.creatures)~="table" or #p.creatures>160 then return false end
    if type(p.preferences)=="table" and p.preferences.gentle~=nil and type(p.preferences.gentle)~="boolean" then return false end
    if type(p.receipts)~="table" or type(p.quests)~="table" or type(p.stats)~="table" or type(p.preferences)~="table" then return false end
    if p.research~=nil then
        if type(p.research)~="table" then return false end
        for key,level in pairs(p.research) do
            if (key~="filtration" and key~="plants" and key~="breeding") or not integer(level,0,3) then return false end
        end
    end
    if p.geneticSeed~=nil and not integer(p.geneticSeed,1,2147483646) then return false end
    local ids={}
    for _,t in ipairs(p.tanks) do
        if type(t.id)~="string" or ids[t.id] or not W.validRect(p,t.x,t.y,t.w,t.h,t.id) or not C.Substrates[t.substrate] then return false end;ids[t.id]=true
        if type(t.water)~="table" or type(t.equipment)~="table" or type(t.plants)~="table" or #t.plants>24 or type(t.decor)~="table" or #t.decor>24 then return false end
        for _,key in ipairs({"temp","ph","gh","kh","ammonia","nitrite","nitrate","oxygen","tds","bacteriaA","bacteriaB","turbidity","load","greenSpot","filament","diatom"}) do if not finite(t.water[key]) or math.abs(t.water[key])>1000000 then return false end end
        for slot,id in pairs(t.equipment) do if not C.Equipment[id] or C.Equipment[id].slot~=slot then return false end end
        for _,key in ipairs({"light","setTemp","feedWaste","autoClock","gameHours","lastCare"}) do if not finite(t[key]) then return false end end
        if type(t.breeding)~="boolean" then return false end
        for _,list in ipairs({t.plants,t.decor}) do for _,o in ipairs(list) do
            if type(o.id)~="string" or ids[o.id] or not point(o.x,o.y) then return false end;ids[o.id]=true
            if list==t.plants then if not C.Plants[o.kind] or not finite(o.growth) or not finite(o.health) then return false end
            elseif not C.Decor[o.kind] then return false end
        end end
    end
    for _,f in ipairs(p.creatures) do
        if type(f.id)~="string" or ids[f.id] or not C.Species[f.species] or (not f.recovery and not W.tank(p,f.tank)) then return false end;ids[f.id]=true
        for _,k in ipairs({"age","health","stress","satiety","color","pattern","grade","brood","cooldown","generation","molt"}) do if not finite(f[k]) or f[k]<0 or f[k]>10000000 then return false end end
        if (f.sex~="F" and f.sex~="M") or type(f.lineage)~="table" or type(f.recovery)~="boolean" or type(f.paid)~="boolean" then return false end
        if f.nickname~=nil and not integer(f.nickname,1,#Experience.Names) then return false end
        if f.affection~=nil and (not finite(f.affection) or f.affection<0 or f.affection>100) then return false end
        if f.selected~=nil and type(f.selected)~="boolean" then return false end
        if f.mate and (type(f.mate)~="table" or type(f.mate.id)~="string" or not finite(f.mate.color) or not finite(f.mate.pattern) or not finite(f.mate.generation)) then return false end
    end
    if p.clutches~=nil then
        if type(p.clutches)~="table" or #p.clutches>64 then return false end
        for _,egg in ipairs(p.clutches) do
            if type(egg)~="table" or type(egg.id)~="string" or ids[egg.id] or not W.tank(p,egg.tank) or not C.Species[egg.species] or not finite(egg.remaining) or egg.remaining<0 or not integer(egg.count,1,3) then return false end
            ids[egg.id]=true
            for _,parent in ipairs({egg.mother,egg.father}) do
                if type(parent)~="table" or type(parent.id)~="string" or not finite(parent.color) or not integer(parent.pattern,1,4) or not integer(parent.generation,1,1000000) then return false end
            end
            if not egg.mother or not egg.father then return false end
        end
    end
    for key,value in pairs(p.stats) do if type(key)~="string" or not finite(value) then return false end end
    for _,key in ipairs({"feeds","births","sold"}) do if not finite(p.stats[key]) then return false end end
    for key,value in pairs(p.receipts) do if type(key)~="string" or value~=true then return false end end
    return true
end
-- Malformed persisted data must be rejected, never crash a session loader.
function W.validate(p)
    local ok, valid = pcall(validate, p)
    return ok and valid == true
end
return W
