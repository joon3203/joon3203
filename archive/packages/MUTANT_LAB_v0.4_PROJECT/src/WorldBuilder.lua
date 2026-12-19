-- MUTANT LAB v0.2: BAKED WORLD BINDER.
-- The actual playable map is saved in the place file. Studio Edit mode and Play mode now match.
-- Every map interaction already has a ProximityPrompt in the editable place.
local WorldBuilder = {}
local interactionHandlers = {}
local boundWorld

function WorldBuilder.Build(Config, handlers)
    local world = workspace:WaitForChild("MUTANT_LAB_WORLD", 15)
    if not world then
        warn("[MUTANT LAB] Playable world was not found in Workspace.")
        return nil
    end
    local Lighting = game:GetService("Lighting")
    Lighting.ClockTime = 18.4
    Lighting.Brightness = 2.1
    Lighting.Ambient = Color3.fromRGB(82, 97, 123)
    Lighting.OutdoorAmbient = Color3.fromRGB(71, 92, 110)
    Lighting.GlobalShadows = true
    Lighting.EnvironmentDiffuseScale = 0.55
    Lighting.EnvironmentSpecularScale = 0.7
    if not Lighting:FindFirstChild("ML_Bloom") then
        local bloom = Instance.new("BloomEffect")
        bloom.Name = "ML_Bloom"
        bloom.Intensity = 0.4
        bloom.Size = 24
        bloom.Threshold = 1.35
        bloom.Parent = Lighting
    end
    if not Lighting:FindFirstChild("ML_Atmosphere") then
        local atmosphere = Instance.new("Atmosphere")
        atmosphere.Name = "ML_Atmosphere"
        atmosphere.Color = Color3.fromRGB(138,183,207)
        atmosphere.Decay = Color3.fromRGB(36,48,75)
        atmosphere.Density = 0.24
        atmosphere.Haze = 0.8
        atmosphere.Parent = Lighting
    end
    boundWorld = world
    interactionHandlers = {}
    local connected = 0
    -- A prompt and the matching on-screen button use the same validated server callback.
    for _,item in ipairs(world:GetDescendants()) do
        if item:IsA("ProximityPrompt") and item.Parent and string.sub(item.Parent.Name, 1, 4) == "ACT_" then
            local fields = string.split(item.Parent.Name, "_")
            local verb,datum,extra = fields[2],fields[3],fields[4]
            local callback
            if verb == "HARVEST" and datum and extra then
                callback = function(player) handlers.Harvest(player,datum,extra) end
            elseif verb == "HATCH" and datum then
                callback = function(player) handlers.Hatch(player,datum) end
            elseif verb == "TRAVEL" and datum then
                callback = function(player) handlers.Travel(player,datum) end
            elseif verb == "OPEN" and (datum == "PETS" or datum == "SHOP") then
                callback = function(player) handlers.Open(player,datum) end
            end
            if callback then
                interactionHandlers[item] = callback
                item.Triggered:Connect(callback)
                connected = connected + 1
            else
                warn("[MUTANT LAB] Unrecognized prompt:",item.Parent.Name)
            end
        end
    end
    local RunService = game:GetService("RunService")
    local rotations = {}
    for _,item in ipairs(world:GetDescendants()) do
        if item:IsA("BasePart") and string.sub(item.Name,1,8) == "ROTATOR_" then
            item.CanCollide = false
            table.insert(rotations, {part=item, base=item.CFrame})
        end
    end
    local clock = 0
    RunService.Heartbeat:Connect(function(dt)
        clock = clock + dt
        if clock < 0.09 then return end
        local elapsed = os.clock()
        clock = 0
        for index,record in ipairs(rotations) do
            if record.part.Parent then
                record.part.CFrame = record.base * CFrame.Angles(0,elapsed*(0.24+index*0.013),0)
            end
        end
    end)
    print("[MUTANT LAB] v0.3 world interactions bound:", connected, "interactive prompts")
    return world
end

-- A client may send a prompt Instance only from a visible world prompt.
-- Reject forged instances, distant triggers, and disabled prompts.
function WorldBuilder.Interact(player,prompt)
    local callback=interactionHandlers[prompt]
    if not callback or not boundWorld or not prompt:IsDescendantOf(boundWorld) then return end
    if not prompt.Enabled or not prompt.Parent or not prompt.Parent:IsA("BasePart") then return end
    local character=player.Character
    local hrp=character and character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    if (hrp.Position-prompt.Parent.Position).Magnitude>prompt.MaxActivationDistance+2 then return end
    callback(player)
end

return WorldBuilder
