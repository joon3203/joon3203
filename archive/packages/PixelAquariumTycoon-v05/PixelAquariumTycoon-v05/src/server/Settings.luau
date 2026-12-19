return {
    DataStoreName="PixelAquarium_v02", -- deliberately isolated from all other experiences/versions
    StudioPersistence=false, -- local Studio tests never touch a real player's saved profile
    SaveInterval=30, LeaseSeconds=120, LeaseSafetyMargin=15,
    CommerceEnabled=false, -- requires product registration, owner approval and live integration QA
    Products={}, -- [approved developer product ID] = {species="crs"}
    ExpansionPassId=0, -- permanent 20x5 space; never granted from client claims
}
