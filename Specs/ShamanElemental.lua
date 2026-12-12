local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("SHAMAN_ELEMENTAL", {
    class = "SHAMAN", specID = 262, specName = "Elemental", soundPrefix = "Shaman",
    alerts = {
        { key = "maelstromCap", label = "Maelstrom", cue = "Spend Maelstrom", text = "SPEND MAELSTROM", type = "resource-cap", powerType = 11, soundFile = "shaman_spend_maelstrom.ogg", defaultColor = { r = 0.000, g = 0.439, b = 0.867 }, yOffset = -75, priority = NDA.VOICE_PRIO_CRITICAL, rank = 1 },
        { key = "lavaBurst", label = "%s", spellFallback = "Lava Burst", text = "%s READY", textSpellFallback = "LAVA BURST", type = "charge-cap", spellID = 51505, recharge = 8, soundFile = "shaman_lava_burst.ogg", defaultColor = { r = 1.000, g = 0.478, b = 0.098 }, yOffset = 25, priority = NDA.VOICE_PRIO_LOW, rank = 5 },
        { key = "elementalBlast", label = "%s", spellFallback = "Elemental Blast", text = "%s READY", textSpellFallback = "ELEMENTAL BLAST", type = "charge-cap", spellID = 117014, recharge = 12, soundFile = "shaman_elemental_blast.ogg", defaultColor = { r = 0.000, g = 0.439, b = 0.867 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        { key = "stormkeeper", label = "%s", spellFallback = "Stormkeeper", text = "%s READY", textSpellFallback = "STORMKEEPER", type = "cooldown", spellID = 191634, cooldown = 60, soundFile = "shaman_stormkeeper.ogg", defaultColor = { r = 0.686, g = 0.478, b = 1.000 }, yOffset = -25, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "voltaicBlaze", label = "%s", spellFallback = "Voltaic Blaze", text = "%s READY", textSpellFallback = "VOLTAIC BLAZE", type = "cooldown", spellID = 470057, cooldown = 10, soundFile = "shaman_voltaic_blaze.ogg", defaultColor = { r = 0.812, g = 0.976, b = 0.259 }, yOffset = -50, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
    },
})
