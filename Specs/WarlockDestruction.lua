local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("WARLOCK_DESTRUCTION", {
    class = "WARLOCK", specID = 267, specName = "Destruction", soundPrefix = "Warlock",
    alerts = {
        { key = "soulShardCap", label = "Soul Shards", cue = "Spend Soul Shards", text = "SPEND SOUL SHARDS", type = "resource-cap", powerType = 7, soundFile = "warlock_spend_soul_shards.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -84, priority = NDA.VOICE_PRIO_CRITICAL, rank = 2 },
        { key = "conflagrate", label = "%s", spellFallback = "Conflagrate", text = "%s READY", textSpellFallback = "CONFLAGRATE", type = "charge-cap", spellID = 17962, recharge = 12.96, soundFile = "warlock_conflagrate.ogg", defaultColor = { r = 1.000, g = 0.541, b = 0.129 }, yOffset = 56, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "soulFire", label = "%s", spellFallback = "Soul Fire", text = "%s READY", textSpellFallback = "SOUL FIRE", type = "cooldown", spellID = 6353, cooldown = 45, soundFile = "warlock_soul_fire.ogg", defaultColor = { r = 0.451, g = 0.902, b = 0.271 }, yOffset = 28, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "havoc", label = "%s", spellFallback = "Havoc", text = "%s READY", textSpellFallback = "HAVOC", type = "cooldown", spellID = 80240, cooldown = 30, enabled = false, soundFile = "warlock_havoc.ogg", defaultColor = { r = 0.529, g = 0.533, b = 0.933 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 4 },
        { key = "shadowburn", label = "%s", spellFallback = "Shadowburn", text = "%s READY", textSpellFallback = "SHADOWBURN", type = "usable", spellID = 17877, soundFile = "warlock_shadowburn.ogg", defaultColor = { r = 0.898, g = 0.353, b = 0.949 }, yOffset = -28, priority = NDA.VOICE_PRIO_NORMAL, rank = 6 },
        { key = "cataclysm", label = "%s", spellFallback = "Cataclysm", text = "%s READY", textSpellFallback = "CATACLYSM", type = "cooldown", spellID = 152108, cooldown = 30, soundFile = "warlock_cataclysm.ogg", defaultColor = { r = 0.220, g = 0.855, b = 0.898 }, yOffset = -56, priority = NDA.VOICE_PRIO_HIGH, rank = 3 },
        { key = "malevolence", label = "%s", spellFallback = "Malevolence", text = "%s READY", textSpellFallback = "MALEVOLENCE", type = "cooldown", spellID = 442726, cooldown = 60, soundFile = "warlock_malevolence.ogg", defaultColor = { r = 0.620, g = 0.290, b = 0.960 }, yOffset = -112, priority = NDA.VOICE_PRIO_HIGH, rank = 7 },
    },
})
