local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("DRUID_FERAL", {
    class = "DRUID", specID = 103, specName = "Feral", soundPrefix = "Druid",
    alerts = {
        { key = "comboPointCap", label = "Combo Points", cue = "Spend Combo Points", text = "SPEND COMBO POINTS", type = "resource-cap", powerType = 4, soundFile = "druid_spend_combo_points.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -25, priority = NDA.VOICE_PRIO_CRITICAL, rank = 2 },
        { key = "tigersFury", label = "%s", spellFallback = "Tiger's Fury", text = "%s READY", textSpellFallback = "TIGER'S FURY", type = "cooldown", spellID = 5217, cooldown = 30, soundFile = "druid_tigers_fury.ogg", defaultColor = { r = 1.000, g = 0.639, b = 0.102 }, yOffset = 25, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        { key = "feralFrenzy", label = "%s", spellFallback = "Feral Frenzy", text = "%s READY", textSpellFallback = "FERAL FRENZY", type = "cooldown", spellIDs = { 274837, 1243807 }, cooldown = 45, soundFile = "druid_feral_frenzy.ogg", defaultColor = { r = 0.451, g = 0.851, b = 0.263 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
    },
})
