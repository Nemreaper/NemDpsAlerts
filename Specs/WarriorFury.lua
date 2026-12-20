local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("WARRIOR_FURY", {
    class = "WARRIOR", specID = 72, specName = "Fury", soundPrefix = "Warrior",
    alerts = {
        { key = "bloodthirst", label = "%s", spellFallback = "Bloodthirst", text = "%s READY", textSpellFallback = "BLOODTHIRST", type = "cooldown", spellIDs = { 23881, 335096 }, cooldown = 4.5, soundEnabled = false, soundFile = "warrior_bloodthirst.ogg", defaultColor = { r = 0.898, g = 0.267, b = 0.451 }, yOffset = 56, priority = NDA.VOICE_PRIO_LOW, rank = 5 },
        { key = "ragingBlow", label = "%s", spellFallback = "Raging Blow", text = "%s READY", textSpellFallback = "RAGING BLOW", type = "charge-cap", spellIDs = { 85288, 335097 }, recharge = 8, soundEnabled = false, soundFile = "warrior_raging_blow.ogg", defaultColor = { r = 0.686, g = 0.451, b = 0.949 }, yOffset = 28, priority = NDA.VOICE_PRIO_LOW, rank = 2 },
        { key = "odynsFury", label = "%s", spellFallback = "Odyn's Fury", text = "%s READY", textSpellFallback = "ODYN'S FURY", type = "cooldown", spellID = 385059, cooldown = 45, soundFile = "warrior_odyns_fury.ogg", defaultColor = { r = 0.353, g = 0.667, b = 0.976 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "thunderClap", label = "%s", spellFallback = "Thunder Clap", text = "%s READY", textSpellFallback = "THUNDER CLAP", type = "cooldown", spellIDs = { 6343, 435222 }, castSpellIDs = { 6343, 435222 }, knownSpellIDs = { 435607 }, cooldown = 6, soundEnabled = false, soundFile = "warrior_thunder_clap.ogg", defaultColor = { r = 0.271, g = 0.902, b = 0.678 }, yOffset = -28, priority = NDA.VOICE_PRIO_LOW, rank = 4 },
        { key = "execute", label = "%s", spellFallback = "Execute", text = "%s READY", textSpellFallback = "EXECUTE", type = "cooldown", spellIDs = { 5308, 280735 }, castSpellIDs = { 5308, 280735 }, cooldown = 6, usable = true, soundFile = "warrior_execute.ogg", defaultColor = { r = 1.000, g = 0.639, b = 0.169 }, yOffset = -56, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
    },
})
