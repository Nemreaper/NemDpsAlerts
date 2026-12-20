local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("SHAMAN_ELEMENTAL", {
    class = "SHAMAN", specID = 262, specName = "Elemental", soundPrefix = "Shaman",
    alerts = {
        { key = "maelstromCap", label = "Maelstrom", cue = "Spend Maelstrom", text = "SPEND MAELSTROM", type = "resource-threshold", powerType = 11, belowMax = 15, soundFile = "shaman_spend_maelstrom.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -56, priority = NDA.VOICE_PRIO_CRITICAL, rank = 1 },
        { key = "tempest", label = "%s", spellFallback = "Tempest", text = "%s READY", textSpellFallback = "TEMPEST", type = "override-active", overrideBaseSpellID = 188196, spellID = 452201, knownSpellIDs = { 454009 }, soundFile = "shaman_tempest.ogg", defaultColor = { r = 0.350, g = 0.850, b = 1.000 }, yOffset = 56, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "lavaBurst", label = "%s", spellFallback = "Lava Burst", text = "%s READY", textSpellFallback = "LAVA BURST", type = "charge-cap", spellID = 51505, recharge = 8, soundEnabled = false, soundFile = "shaman_lava_burst.ogg", defaultColor = { r = 1.000, g = 0.478, b = 0.098 }, yOffset = 28, priority = NDA.VOICE_PRIO_LOW, rank = 4 },
        { key = "stormkeeper", label = "%s", spellFallback = "Stormkeeper", text = "%s READY", textSpellFallback = "STORMKEEPER", type = "cooldown", spellID = 191634, cooldown = 60, soundFile = "shaman_stormkeeper.ogg", defaultColor = { r = 0.686, g = 0.478, b = 1.000 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "voltaicBlaze", label = "%s", spellFallback = "Voltaic Blaze", text = "%s READY", textSpellFallback = "VOLTAIC BLAZE", type = "cooldown", spellID = 470057, cooldown = 15, soundFile = "shaman_voltaic_blaze.ogg", defaultColor = { r = 0.812, g = 0.976, b = 0.259 }, yOffset = -28, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        { key = "ancestralSwiftness", label = "%s", spellFallback = "Ancestral Swiftness", text = "%s READY", textSpellFallback = "ANCESTRAL SWIFTNESS", type = "cooldown", spellID = 443454, cooldown = 30, soundFile = "shaman_ancestral_swiftness.ogg", defaultColor = { r = 0.310, g = 0.910, b = 0.720 }, yOffset = -84, priority = NDA.VOICE_PRIO_HIGH, rank = 6 },
    },
})
