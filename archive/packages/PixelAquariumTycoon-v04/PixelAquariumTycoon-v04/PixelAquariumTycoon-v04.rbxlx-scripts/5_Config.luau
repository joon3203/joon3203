-- Phase 1 tuning. Biological rates here are game abstractions, not husbandry advice.
return {
    Width = 960, Height = 540, WaterTop = 76, Floor = 462,
    Tick = 0.1, SnapshotInterval = 0.2, FeedCooldown = 2.5,
    MaxPellets = 24, PelletsPerFeed = 7, PelletLifetime = 38,
    OnlineTimeScale = 60, OfflineCapSeconds = 28800,
    OfflineGameTimeScale = 0.25, SchemaVersion = 2,
    Species = require(script.Parent.Catalog).Species,
    -- No paid product or pass IDs are configured in this build.
}
