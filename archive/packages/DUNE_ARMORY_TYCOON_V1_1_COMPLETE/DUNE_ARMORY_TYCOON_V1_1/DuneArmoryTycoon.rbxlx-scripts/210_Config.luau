-- DUNE ARMORY TYCOON | Shared, server-authoritative rules
local Config = {}
Config.VERSION = "1.1.0"
Config.START_CASH = 2400
Config.BASE_INCOME = 18
Config.OIL_SELL_PRICE = 28
Config.MAX_BASE_UNITS = 12
Config.MAX_PREMIUM_UNITS = 4
Config.SAVE_INTERVAL = 60
Config.MAX_RECEIPTS = 300
Config.RESEARCH_START_PRICE = 125000
Config.MAX_RESEARCH = 500
Config.CONTRACT_TYPES = {
    {id="DEPLOY", name="전력 증강 계약", description="병력 또는 차량을 생산/고용하세요", unit="부대", baseGoal=4, reward=2600},
    {id="EXPORT", name="원유 수출 계약", description="유전을 확보하고 원유를 수출하세요", unit="배럴", baseGoal=150, reward=4200},
    {id="CAPTURE", name="영토 확보 계약", description="유전 거점을 점령하세요", unit="거점", baseGoal=1, reward=6500},
    {id="ELIMINATE", name="교전 성과 계약", description="적 부대를 무력화하세요", unit="격파", baseGoal=5, reward=3200},
}
Config.ORDERS = {"ATTACK", "DEFEND", "REGROUP"}
Config.FORMATIONS = {"WEDGE", "LINE", "COLUMN"}

-- Create these products/passes on YOUR published experience; replace zero IDs.
Config.PASSES = {
    DOUBLE_PRODUCTION = 0, -- 2x factory cash income, permanent
    ELITE_LOGISTICS = 0, -- +4 max active units, permanent
}
Config.PRODUCTS = {
    CASH_SUPPLY = 0, -- +25,000 game cash, repeatable
    OIL_SUPPLY = 0, -- +750 oil barrels, repeatable
    AIRSTRIKE_TOKENS = 0, -- +3 tactical airstrike charges, repeatable
}
Config.PRODUCT_REWARDS = {
    CASH_SUPPLY = {cash = 25000},
    OIL_SUPPLY = {oil = 750},
    AIRSTRIKE_TOKENS = {airstrikes = 3},
}

Config.TIERS = {
    { name = "기초 인프라", title = "FOUNDATION", accent = Color3.fromRGB(90, 203, 190), items = {
        "발전기 점화", "전력 배전반", "철재 바닥", "원자재 저장고", "냉각 배관", "압축기 설치", "제어실 구축", "화물 리프트", "보안 게이트", "산업용 송전탑"
    }},
    { name = "화기 생산동", title = "ARMS MANUFACTURING", accent = Color3.fromRGB(252, 176, 77), items = {
        "단조 프레스", "총열 절삭기", "권총 조립라인", "탄약 컨베이어", "소총 생산라인", "자동 검사대", "고속 사출기", "중화기 시험대", "저격 총열 설비", "총기 대량 생산센터"
    }},
    { name = "방호 장비동", title = "PROTECTION LAB", accent = Color3.fromRGB(85, 164, 238), items = {
        "전술 헬멧 작업대", "방탄 플레이트 제조", "방패 성형장치", "방탄복 재단대", "섬유 프레스", "보강 금속 코팅", "의무 보급라인", "복합 장갑 설비", "기동복 실험실", "방호 연구본부"
    }},
    { name = "기갑 생산동", title = "ARMORED ASSEMBLY", accent = Color3.fromRGB(228, 118, 86), items = {
        "차량 프레임 지그", "군용 수송트럭", "차축 절삭 공정", "장갑차 조립라인", "엔진 시험 장치", "무한궤도 조립기", "기갑 포탑 프레스", "전차 생산라인", "전차 정비 크레인", "기갑 종합 격납고"
    }},
    { name = "병력 운용본부", title = "TACTICAL COMMAND", accent = Color3.fromRGB(151, 208, 104), items = {
        "신병 훈련장", "용병 연락본부", "무기고 확장", "전술 통신실", "부대 장비 보급", "무인 정찰장치", "지휘 관제서버", "전투 의무실", "기동 지원부", "전술 통합 본부"
    }},
    { name = "전략 시설", title = "STRATEGIC COMPLEX", accent = Color3.fromRGB(209, 112, 237), items = {
        "연료 저장 타워", "대형 미사일 지그", "전략 폭탄 격납고", "정밀 레이더", "중앙 사령부 확장", "탄도 시험 설비", "대형 발사 사일로", "전술 타격 통제실", "위성 통신 첨탑", "완전 자동화 군수도시"
    }},
}

Config.UPGRADES = {}
for tierIndex, tier in ipairs(Config.TIERS) do
    for step, name in ipairs(tier.items) do
        local index = (tierIndex - 1) * 10 + step
        local basePrice = 250 * (1.165 ^ (index - 1))
        local baseIncome = 10 * (1.113 ^ (index - 1))
        Config.UPGRADES[index] = {
            id = index,
            tier = tierIndex,
            step = step,
            name = name,
            cost = math.floor(basePrice / 10 + 0.5) * 10,
            income = math.max(10, math.floor(baseIncome)),
            label = tier.name,
        }
    end
end

Config.WEAPONS = {
    {id="knife", name="전술 단검", price=0, damage=22, range=8, interval=0.85, upgrade=0, color="MELEE"},
    {id="pistol", name="권총", price=160, damage=11, range=49, interval=1.1, upgrade=0, color="SIDEARM"},
    {id="smg", name="기관단총", price=350, damage=9, range=61, interval=0.5, upgrade=13, color="SMG"},
    {id="rifle", name="돌격소총", price=600, damage=18, range=87, interval=0.8, upgrade=15, color="AR"},
    {id="sniper", name="저격소총", price=1150, damage=45, range=138, interval=2.5, upgrade=19, color="DMR"},
    {id="lmg", name="경기관총", price=1550, damage=14, range=105, interval=0.33, upgrade=20, color="LMG"},
    {id="launcher", name="폭발물 발사기", price=2500, damage=68, range=111, interval=2.8, upgrade=28, color="HE", splash=18},
    {id="grenade", name="유탄 장비", price=1850, damage=44, range=75, interval=1.8, upgrade=18, color="HE", splash=12},
}
Config.ARMORS = {
    {id="uniform", name="기본 전투복", price=0, hp=90, speed=21, upgrade=0},
    {id="vest", name="경량 방탄복", price=390, hp=145, speed=19, upgrade=23},
    {id="shield", name="진압 방패", price=660, hp=195, speed=16, upgrade=23},
    {id="heavy", name="중장갑 외골격", price=1450, hp=275, speed=13, upgrade=29},
}
Config.SUPPORTS = {
    {id="basic", name="일반 보급", price=0, regen=0, capture=1.0, upgrade=0},
    {id="medic", name="의무 지원", price=350, regen=3, capture=1.0, upgrade=27},
    {id="scout", name="정찰 장비", price=290, regen=0, capture=1.45, upgrade=46},
    {id="command", name="지휘 통신기", price=700, regen=2, capture=1.75, upgrade=47},
}
Config.CHASSIS = {
    {id="infantry", name="보병", price=200, hpFactor=1, damageFactor=1, speedFactor=1, upgrade=0},
    {id="truck", name="수송 트럭", price=1700, hpFactor=2.6, damageFactor=1.3, speedFactor=1.55, upgrade=32},
    {id="apc", name="장갑차", price=4900, hpFactor=5.2, damageFactor=1.7, speedFactor=1.15, upgrade=34},
    {id="tank", name="주력 전차", price=11000, hpFactor=11, damageFactor=3.0, speedFactor=0.8, upgrade=38},
}

Config.ZONES = {
    {id="ALPHA", name="알파 유전", pos=Vector3.new(-130,0,0), oil=3},
    {id="BRAVO", name="브라보 유전", pos=Vector3.new(130,0,0), oil=3},
    {id="CHARLIE", name="찰리 유전", pos=Vector3.new(0,0,-134), oil=4},
    {id="DELTA", name="델타 유전", pos=Vector3.new(0,0,134), oil=4},
    {id="OMEGA", name="오메가 정유소", pos=Vector3.new(0,0,0), oil=8},
}

function Config.Find(list, id)
    if type(id) ~= "string" then return nil end
    for _, item in ipairs(list) do if item.id == id then return item end end
    return nil
end
function Config.LoadoutCost(loadout, mercenary)
    local w = Config.Find(Config.WEAPONS, loadout.weapon)
    local a = Config.Find(Config.ARMORS, loadout.armor)
    local s = Config.Find(Config.SUPPORTS, loadout.support)
    local c = Config.Find(Config.CHASSIS, loadout.chassis)
    if not (w and a and s and c) then return nil end
    local price = w.price + a.price + s.price + c.price
    if mercenary then price = math.floor(price * 1.65) end
    return price, w, a, s, c
end
function Config.Income(upgradeCount)
    local value = Config.BASE_INCOME
    for i = 1, math.min(upgradeCount, #Config.UPGRADES) do
        value += Config.UPGRADES[i].income
    end
    return value
end
function Config.ResearchCost(level)
    if type(level)~="number" or level<0 then return Config.RESEARCH_START_PRICE end
    -- Capped input prevents NaN/overflow; the economy remains bounded.
    return math.floor(math.min(2e12, Config.RESEARCH_START_PRICE * (1.17 ^ math.min(95,level))) / 100 + .5) * 100
end
function Config.Multiplier(research)
    return 1 + .12 * math.max(0, math.min(Config.MAX_RESEARCH, research or 0))
end
function Config.ContractGoal(spec,level)
    return spec.baseGoal * math.max(1,math.min(100,level or 1))
end
function Config.ContractReward(spec,level)
    return spec.reward * math.max(1,math.min(100,level or 1))
end
function Config.ValidChoice(list,value)
    return Config.Find(list,value)~=nil
end
function Config.Format(value)
    value = math.floor(tonumber(value) or 0)
    if value >= 1e9 then return string.format("%.2fB", value/1e9) end
    if value >= 1e6 then return string.format("%.2fM", value/1e6) end
    if value >= 1e4 then return string.format("%.1fK", value/1e3) end
    return tostring(value)
end
return Config
