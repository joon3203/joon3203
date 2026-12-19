local Data = require(game:GetService("ReplicatedStorage").Aquarium.SpriteData)
local Catalog = require(game:GetService("ReplicatedStorage").Aquarium.Catalog)
local Pixel = {}
local colors = {}
for key, hex in pairs(Data.palette) do colors[key] = Color3.fromHex(hex) end
function Pixel.rect(parent, x, y, w, h, color, z, alpha)
    local r = Instance.new("Frame")
    r.BorderSizePixel = 0
    r.Position = UDim2.fromOffset(x, y); r.Size = UDim2.fromOffset(w, h)
    r.BackgroundColor3 = type(color) == "string" and Color3.fromHex(color) or color
    r.BackgroundTransparency = alpha or 0; r.ZIndex = z or 1; r.Parent = parent
    return r
end
function Pixel.sprite(parent, species, scale)
    local root = Pixel.rect(parent, 0, 0, 32*scale, 16*scale, "ffffff", 12, 1)
    root.AnchorPoint = Vector2.new(0.5, 0.5)
    local def = Catalog.Species[species]
    local spans = {}
    for y, row in ipairs(Data[def.sprite]) do
        local x = 1
        while x <= #row do
            local color = row:sub(x,x)
            local finish = x
            while finish < #row and row:sub(finish+1,finish+1) == color do finish = finish + 1 end
            if color ~= "." then
                local frame = Pixel.rect(root, (x-1)*scale, (y-1)*scale, (finish-x+1)*scale, scale, def.tint and def.tint[color] or colors[color], 12)
                table.insert(spans, {frame=frame, x=x-1, y=y-1, w=finish-x+1, tail=x<9})
            end
            x = finish + 1
        end
    end
    return {root=root, spans=spans, scale=scale, facing=0, frame=-1}
end
function Pixel.pose(sprite, facing, phase, turn)
    local tail = math.floor(phase * 6) % 3 - 1
    local squash = math.max(0.25, turn or 1)
    if sprite.facing == facing and sprite.frame == tail and squash == 1 and sprite.squash == 1 then return end
    sprite.facing, sprite.frame, sprite.squash = facing, tail, squash
    for _, span in ipairs(sprite.spans) do
        local x = facing == 1 and span.x or 32-span.x-span.w
        local y = span.y + (span.tail and tail or 0)
        span.frame.Position = UDim2.fromOffset((16+(x-16)*squash)*sprite.scale, y*sprite.scale)
        span.frame.Size = UDim2.fromOffset(span.w*sprite.scale*squash, sprite.scale)
    end
end
return Pixel
