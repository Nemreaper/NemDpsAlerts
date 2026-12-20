local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("DRUID_FERAL", {
    class = "DRUID", specID = 103, specName = "Feral", soundPrefix = "Druid",
    alerts = {
        { key = "comboPointCap", label = "Combo Points", cue = "Spend Combo Points", text = "SPEND COMBO POINTS", type = "resource-cap", powerType = 4, soundFile = "druid_spend_combo_points.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -28, priority = NDA.VOICE_PRIO_CRITICAL, rank = 2 },
        { key = "ravage", label = "%s", spellFallback = "Ravage", text = "%s READY", textSpellFallback = "RAVAGE", type = "override-active", overrideBaseSpellID = 22568, spellID = 441591, knownSpellIDs = { 441583 }, soundFile = "druid_ravage.ogg", defaultColor = { r = 0.960, g = 0.350, b = 0.350 }, yOffset = 56, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "tigersFury", label = "%s", spellFallback = "Tiger's Fury", text = "%s READY", textSpellFallback = "TIGER'S FURY", type = "cooldown", spellID = 5217, cooldown = 30, soundFile = "druid_tigers_fury.ogg", defaultColor = { r = 1.000, g = 0.639, b = 0.102 }, yOffset = 28, priority = NDA.VOICE_PRIO_HIGH, rank = 3 },
        { key = "feralFrenzy", label = "%s", spellFallback = "Feral Frenzy", text = "%s READY", textSpellFallback = "FERAL FRENZY", type = "cooldown", spellIDs = { 274837, 1243807 }, cooldown = 45, soundFile = "druid_feral_frenzy.ogg", defaultColor = { r = 0.451, g = 0.851, b = 0.263 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "chomp", label = "%s", spellFallback = "Chomp", text = "%s READY", textSpellFallback = "CHOMP", type = "cooldown", spellID = 1244258, cooldown = 20, usable = true, soundFile = "druid_chomp.ogg", defaultColor = { r = 1.000, g = 0.820, b = 0.250 }, yOffset = -56, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
    },
})
