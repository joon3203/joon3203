-- DUNE ARMORY TYCOON v1.1 Studio smoke test. Run in Studio > View > Command Bar.
-- Designed for EDIT and PLAY mode; requires the project or command-bar installer to be loaded.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local errors = {}
local checks = 0
local function check(ok, message)
    checks += 1
    if ok then print("[PASS]",message) else warn("[FAIL]",message) table.insert(errors,message) end
end
local shared = ReplicatedStorage:FindFirstChild("Shared")
local configScript = shared and shared:FindFirstChild("Config")
local config = configScript and require(configScript)
check(config ~= nil, "Shared.Config exists and can be required")
if config then
    check(#config.UPGRADES == 60, "Exactly 60 different physical upgrades")
    check(#config.TIERS == 6, "Six upgrade halls")
    check(#config.ZONES == 5, "Five oil objectives")
    check(#config.CHASSIS == 4, "Four deployable chassis")
    check(#config.WEAPONS >= 8, "Eight or more primary armaments")
    check(#config.CONTRACT_TYPES == 4, "Four repeatable contracts")
    check(#config.ORDERS == 3, "Attack/defend/regroup orders")
    check(#config.FORMATIONS == 3, "Wedge/line/column formations")
    local distinct = {}
    local costsOK = true
    for n, v in ipairs(config.UPGRADES) do
        distinct[v.name] = true
        if v.id ~= n or v.tier ~= math.ceil(n/10) then costsOK=false end
    end
    local count=0
    for _ in pairs(distinct) do count+=1 end
    check(count==60 and costsOK, "Each upgrade has a unique name, correct ID and production hall")
    local cheap = {chassis="infantry",weapon="knife",armor="uniform",support="basic"}
    local regular = config.LoadoutCost(cheap,false)
    local mercenary = config.LoadoutCost(cheap,true)
    check(regular==200 and mercenary==330, "Economy: self-produced vs mercenary prices")
    check(config.ResearchCost(3)>config.ResearchCost(0), "Post-60 research costs scale upward")
    check(config.Multiplier(10)>config.Multiplier(1), "Research multiplies production")
    for key,id in pairs(config.PASSES) do
        if id==0 then print("[SETUP] Gamepass ID missing:",key) end
    end
    for key,id in pairs(config.PRODUCTS) do
        if id==0 then print("[SETUP] Developer product ID missing:",key) end
    end
end
check(ServerScriptService:FindFirstChild("Game") ~= nil, "Server runtime Game script exists")
check(ServerScriptService:FindFirstChild("World") ~= nil, "World module exists")
if RunService:IsRunning() then
    local world = workspace:FindFirstChild("DuneWorld")
    check(world ~= nil, "World successfully generated while playing")
    if world then
        local plots,zones=0,0
        for _,v in ipairs(world:GetChildren()) do
            if v.Name:match("^FACTORY_SLOT_") then plots+=1 end
            if v.Name:match("^ZONE_") then zones+=1 end
        end
        check(plots==4, "Four factories generated")
        check(zones==5, "Five zones generated")
    end
    check(ReplicatedStorage:FindFirstChild("DuneRemotes") ~= nil, "GameEvent remote is available")
else
    print("[INFO] Press Play to exercise additional runtime checks.")
end
print(string.format("[QA] %d checks completed, %d failed.",checks,#errors))
if #errors>0 then warn("[QA] Review Roblox Studio > Output for errors before publishing.") end
