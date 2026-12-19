local Config = require(script.Parent.Config)
local Sim = {}
local function clamp(n, lo, hi) return math.max(lo, math.min(hi, n)) end
local function finite(n) return type(n) == "number" and n == n and math.abs(n) < math.huge end
function Sim.validFeed(x)
    return finite(x) and x >= 36 and x <= Config.Width - 36
end
function Sim.new(seed)
    local rng = Random.new(seed)
    local state = {time = 0, fish = {}, pellets = {}, nextPellet = 0, lastFeed = -100, eaten = 0, feeds = 0, rng = rng}
    for _, species in ipairs({"guppy", "neon", "crs"}) do
        local def = Config.Species[species]
        for _ = 1, def.count do
            local x, y = rng:NextNumber(100, 860), rng:NextNumber(def.minY, def.maxY)
            table.insert(state.fish, {id = #state.fish + 1, species = species, x = x, y = y,
                vx = def.speed, vy = 0, facing = 1, phase = rng:NextNumber(0, math.pi * 2),
                tx = x, ty = y, retarget = 0, hunger = 0.65, mode = "cruise", bites = 0})
        end
    end
    return state
end
function Sim.canFeed(state, x)
    if not Sim.validFeed(x) then return false, "invalid" end
    if state.time - state.lastFeed < Config.FeedCooldown then return false, "cooldown" end
    if #state.pellets + Config.PelletsPerFeed > Config.MaxPellets then return false, "full" end
    return true, "fed"
end
function Sim.feed(state, x)
    local ok, reason = Sim.canFeed(state, x)
    if not ok then return false, reason end
    state.lastFeed = state.time
    state.feeds = state.feeds + 1
    for _ = 1, Config.PelletsPerFeed do
        state.nextPellet = state.nextPellet + 1
        table.insert(state.pellets, {id = state.nextPellet, x = clamp(x + state.rng:NextNumber(-20, 20), 30, 930),
            y = Config.WaterTop + 6, age = 0, speed = state.rng:NextNumber(13, 21)})
    end
    return true, "fed"
end
function Sim.step(state, dt)
    if not finite(dt) or dt <= 0 then return end
    dt = math.min(dt, 0.25)
    state.time = state.time + dt
    for i = #state.pellets, 1, -1 do
        local p = state.pellets[i]
        p.age = p.age + dt
        p.y = math.min(Config.Floor - 10, p.y + p.speed * dt)
        if p.age > Config.PelletLifetime then table.remove(state.pellets, i) end
    end
    local cx, cy, count = 0, 0, 0
    for _, f in ipairs(state.fish) do
        if Config.Species[f.species].behavior == "school" then cx = cx + f.x; cy = cy + f.y; count = count + 1 end
    end
    cx, cy = cx / math.max(1, count), cy / math.max(1, count)
    for _, f in ipairs(state.fish) do
        local def = Config.Species[f.species]
        f.hunger = clamp(f.hunger, 0, 1)
        local target, distance = nil, math.huge
        for _, p in ipairs(state.pellets) do
            -- Shrimp stay on the substrate; they never pursue floating food.
            if f.hunger > 0.12 and ((def.behavior ~= "graze" and def.behavior ~= "bottom") or p.y > 408) then
                local d = (f.x-p.x)^2 + (f.y-p.y)^2
                if d < distance then target, distance = p, d end
            end
        end
        local tx, ty, speed = f.tx, f.ty, def.speed
        if target then
            tx, ty, speed, f.mode = target.x, target.y, def.speed * 1.7, "feeding"
            if distance < 110 then
                for i, p in ipairs(state.pellets) do
                    if p.id == target.id then
                        table.remove(state.pellets, i)
                        f.hunger = math.max(0, f.hunger - 0.34)
                        f.bites = f.bites + 1
                        state.eaten = state.eaten + 1
                        break
                    end
                end
            end
        else
            f.mode = def.behavior
            if state.time >= f.retarget then
                f.tx = state.rng:NextNumber(70, 890)
                f.ty = state.rng:NextNumber(def.minY, def.maxY)
                f.retarget = state.time + state.rng:NextNumber(4, 10)
            end
            tx, ty = f.tx, f.ty
            if def.behavior == "school" then
                local schoolX = 480 + math.sin(state.time * 0.10) * 210
                tx = schoolX * 0.65 + cx * 0.35 + math.sin(f.phase + state.time * 0.3) * 65
                ty = cy * 0.35 + (270 + math.sin(state.time * 0.15) * 44) * 0.65 + math.cos(f.phase) * 30
                for _, other in ipairs(state.fish) do
                    if other ~= f and other.species == f.species then
                        local dx, dy = f.x-other.x, f.y-other.y
                        local d2 = dx*dx + dy*dy
                        if d2 < 900 and d2 > 0.01 then tx = tx + dx * 3; ty = ty + dy * 3 end
                    end
                end
            elseif def.behavior == "graze" then
                speed = speed * (0.2 + 0.8 * math.max(0, math.sin(state.time + f.phase)))
            end
        end
        if not target and def.behavior == "surface" then
            local anchors=state.habitat or {}
            local anchor=#anchors>0 and anchors[(math.floor(f.phase*10)%#anchors)+1] or nil
            tx=(anchor and anchor.x*960 or 360)+math.sin(state.time*.08+f.phase)*35
            ty=(anchor and anchor.y*440+35 or 410)+math.sin(f.phase)*12
            speed=speed*.45
            f.mode="surface"
        end
        local dx, dy = tx - f.x, ty - f.y
        local length = math.sqrt(dx*dx + dy*dy)
        if def.behavior=="graze" and f.molting then speed=0;f.mode="molt" end
        local targetVx, targetVy = 0, 0
        if length > 2 then targetVx, targetVy = dx / length * speed, dy / length * speed end
        local blend = 1 - math.exp(-dt * 2.2)
        f.vx = f.vx + (targetVx - f.vx) * blend
        f.vy = f.vy + (targetVy - f.vy) * blend
        f.x = clamp(f.x + f.vx * dt, 32, 928)
        f.y = clamp(f.y + f.vy * dt, (def.behavior == "graze" or def.behavior == "bottom") and 400 or 90, Config.Floor - 12)
        if math.abs(f.vx) > 3 then f.facing = f.vx > 0 and 1 or -1 end
    end
end
function Sim.snapshot(state)
    local fish, pellets = {}, {}
    for _, f in ipairs(state.fish) do
        table.insert(fish, {id=f.id, species=f.species, x=f.x, y=f.y, facing=f.facing, mode=f.mode, hunger=f.hunger, bites=f.bites, phase=f.phase})
    end
    for _, p in ipairs(state.pellets) do table.insert(pellets, {id=p.id, x=p.x, y=p.y}) end
    return {time=state.time, fish=fish, pellets=pellets, eaten=state.eaten, feeds=state.feeds}
end
function Sim.sync(state, creatures, tank)
    state.habitat=tank and tank.decor or state.habitat or {}
    local existing={};for _,f in ipairs(state.fish) do existing[f.id]=f end
    local result={}
    for _,source in ipairs(creatures) do
        local f=existing[source.id]
        local def=Config.Species[source.species]
        if not f then
            local x=state.rng:NextNumber(100,860);local y=state.rng:NextNumber(def.minY,def.maxY)
            f={id=source.id,species=source.species,x=x,y=y,vx=def.speed,vy=0,facing=1,phase=state.rng:NextNumber(0,6.28),tx=x,ty=y,retarget=0,mode=def.behavior,bites=0}
        end
        f.molting=source.molt>47.6
        f.hunger=1-source.satiety
        table.insert(result,f)
    end
    state.fish=result
end
return Sim
