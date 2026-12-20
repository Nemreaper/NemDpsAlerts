local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("WARLOCK_AFFLICTION", {
    class = "WARLOCK", specID = 265, specName = "Affliction", soundPrefix = "Warlock",
    alerts = {
        { key = "soulShardCap", label = "Soul Shards", cue = "Spend Soul Shards", text = "SPEND SOUL SHARDS", type = "resource-cap", powerType = 7, soundFile = "warlock_spend_soul_shards.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -56, priority = NDA.VOICE_PRIO_CRITICAL, rank = 3 },
        { key = "haunt", label = "%s", spellFallback = "Haunt", text = "%s READY", textSpellFallback = "HAUNT", type = "cooldown", spellID = 48181, cooldown = 15, soundFile = "warlock_haunt.ogg", defaultColor = { r = 0.310, g = 0.898, b = 0.851 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "malevolence", label = "%s", spellFallback = "Malevolence", text = "%s READY", textSpellFallback = "MALEVOLENCE", type = "cooldown", spellID = 442726, cooldown = 60, soundFile = "warlock_malevolence.ogg", defaultColor = { r = 0.529, g = 0.533, b = 0.933 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "darkHarvest", label = "%s", spellFallback = "Dark Harvest", text = "%s READY", textSpellFallback = "DARK HARVEST", type = "cooldown", spellID = 1257052, cooldown = 60, soundFile = "warlock_dark_harvest.ogg", defaultColor = { r = 0.451, g = 0.902, b = 0.271 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
    },
})
