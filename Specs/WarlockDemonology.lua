local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("WARLOCK_DEMONOLOGY", {
    class = "WARLOCK", specID = 266, specName = "Demonology", soundPrefix = "Warlock",
    alerts = {
        { key = "soulShardCap", label = "Soul Shards", cue = "Spend Soul Shards", text = "SPEND SOUL SHARDS", type = "resource-cap", powerType = 7, soundFile = "warlock_spend_soul_shards.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -50, priority = NDA.VOICE_PRIO_CRITICAL, rank = 2 },
        { key = "callDreadstalkers", label = "%s", spellFallback = "Call Dreadstalkers", text = "%s READY", textSpellFallback = "CALL DREADSTALKERS", type = "cooldown", spellID = 104316, cooldown = 20, soundFile = "warlock_dreadstalkers.ogg", defaultColor = { r = 0.451, g = 0.902, b = 0.271 }, yOffset = 25, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "powerSiphon", label = "%s", spellFallback = "Power Siphon", text = "%s READY", textSpellFallback = "POWER SIPHON", type = "cooldown", spellID = 264130, cooldown = 30, soundFile = "warlock_power_siphon.ogg", defaultColor = { r = 0.529, g = 0.533, b = 0.933 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        { key = "demonicTyrant", label = "%s", spellFallback = "Summon Demonic Tyrant", text = "%s READY", textSpellFallback = "SUMMON DEMONIC TYRANT", type = "cooldown", spellID = 265187, cooldown = 60, soundFile = "warlock_demonic_tyrant.ogg", defaultColor = { r = 0.898, g = 0.353, b = 0.949 }, yOffset = -25, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
    },
})
