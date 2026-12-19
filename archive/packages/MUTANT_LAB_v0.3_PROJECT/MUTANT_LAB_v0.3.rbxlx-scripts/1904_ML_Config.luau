-- MUTANT LAB · CONFIG · v0.3
-- These IDs belong to YOUR experience. Replace zeros after creating the products/passes.
local Config = {}

Config.Products = {
    STYLE_SMALL = 0,   -- Developer Product, +100 Style Crystals (cosmetics only)
    STYLE_MEDIUM = 0,  -- Developer Product, +450 Style Crystals (cosmetics only)
    STYLE_LARGE = 0,   -- Developer Product, +1200 Style Crystals (cosmetics only)
}
Config.ProductRewards = {
    STYLE_SMALL = 100,
    STYLE_MEDIUM = 450,
    STYLE_LARGE = 1200,
}
Config.Passes = {
    VIP_GLOW = 0,       -- Game Pass: golden VIP aura + name tag
    PRISM_TRAIL = 0,    -- Game Pass: rainbow character trail
}

Config.Creatures = {
    Blobbit  = {name = "블로빗", rarity = "COMMON", color = Color3.fromRGB(86, 247, 180), power = 1},
    Sprout   = {name = "스프라우트", rarity = "UNCOMMON", color = Color3.fromRGB(120, 245, 115), power = 2},
    Sparky   = {name = "스파키", rarity = "RARE", color = Color3.fromRGB(255, 223, 82), power = 3},
    Neonox   = {name = "네오녹스", rarity = "EPIC", color = Color3.fromRGB(189, 116, 255), power = 5},
    Prismite = {name = "프리즈마이트", rarity = "LEGENDARY", color = Color3.fromRGB(255, 105, 214), power = 8},
    Voidling = {name = "보이드링", rarity = "MYTHIC", color = Color3.fromRGB(111, 147, 255), power = 13},
    Celestix = {name = "셀레스틱스", rarity = "CELESTIAL", color = Color3.fromRGB(255, 255, 255), power = 22},
}

-- Eggs require ONLY gameplay-earned DNA. Robux and Style Crystals cannot purchase eggs.
-- The following numerical odds are disclosed on the egg screen.
Config.Eggs = {
    {id = "SPORE", name = "스포어 캡슐", cost = 40,  color = Color3.fromRGB(77, 240, 194),
        drops = {{"Blobbit", 60}, {"Sprout", 28}, {"Sparky", 10}, {"Neonox", 2}}},
    {id = "BIO", name = "바이오 캡슐", cost = 240, color = Color3.fromRGB(125, 237, 100),
        drops = {{"Sprout", 45}, {"Sparky", 33}, {"Neonox", 18}, {"Prismite", 4}}},
    {id = "QUANTUM", name = "퀀텀 캡슐", cost = 1150, color = Color3.fromRGB(179, 104, 255),
        drops = {{"Sparky", 50}, {"Neonox", 35}, {"Prismite", 13}, {"Voidling", 2}}},
    {id = "OMEGA", name = "오메가 캡슐", cost = 4500, color = Color3.fromRGB(255, 110, 179),
        drops = {{"Neonox", 50}, {"Prismite", 38}, {"Voidling", 11}, {"Celestix", 1}}},
}

Config.Fusion = {
    Blobbit = "Sprout", Sprout = "Sparky", Sparky = "Neonox", Neonox = "Prismite",
    Prismite = "Voidling", Voidling = "Celestix",
}

Config.Zones = {
    {id = "LAB", name = "메인 연구소", cost = 0,   position = Vector3.new(0, 7, 0), gain = 16, cooldown = 3.5, color = Color3.fromRGB(65, 229, 214)},
    {id = "GROVE", name = "돌연변이 정원", cost = 800, position = Vector3.new(170, 7, 0), gain = 90, cooldown = 4.5, color = Color3.fromRGB(155, 255, 92)},
    {id = "VOID", name = "보이드 관측소", cost = 5000, position = Vector3.new(-170, 7, 0), gain = 380, cooldown = 5.5, color = Color3.fromRGB(184, 96, 255)},
}

-- Fixed, clearly priced cosmetics. No random outcomes. No gameplay boosts from Robux purchases.
Config.Styles = {
    {id = "NONE", name = "기본 실험체", cost = 0, color = Color3.fromRGB(70, 233, 217)},
    {id = "SUN", name = "태양광 오라", cost = 85, color = Color3.fromRGB(255, 196, 64)},
    {id = "CANDY", name = "캔디 네온", cost = 190, color = Color3.fromRGB(255, 114, 202)},
    {id = "GALAXY", name = "갤럭시 플럭스", cost = 390, color = Color3.fromRGB(161, 127, 255)},
    {id = "ICE", name = "빙하 플라즈마", cost = 650, color = Color3.fromRGB(122, 208, 255)},
}

return Config
