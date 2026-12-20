local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("ROGUE_ASSASSINATION", {
    class = "ROGUE", specID = 259, specName = "Assassination", soundPrefix = "Rogue",
    alerts = {
        { key = "comboPointCap", label = "Combo Points", cue = "Spend Combo Points", text = "SPEND COMBO POINTS", type = "resource-cap", powerType = 4, soundFile = "rogue_spend_combo_points.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -56, priority = NDA.VOICE_PRIO_CRITICAL, rank = 3 },
        { key = "kingsbane", label = "%s", spellFallback = "Kingsbane", text = "%s READY", textSpellFallback = "KINGSBANE", type = "cooldown", spellID = 385627, cooldown = 60, soundFile = "rogue_kingsbane.ogg", defaultColor = { r = 0.400, g = 0.898, b = 0.267 }, yOffset = 56, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "shiv", label = "%s", spellFallback = "Shiv", text = "%s READY", textSpellFallback = "SHIV", type = "charge-cap", spellID = 5938, recharge = 30, soundFile = "rogue_shiv.ogg", defaultColor = { r = 1.000, g = 0.957, b = 0.408 }, yOffset = 28, priority = NDA.VOICE_PRIO_HIGH, rank = 4 },
        { key = "thistleTea", label = "%s", spellFallback = "Thistle Tea", text = "%s READY", textSpellFallback = "THISTLE TEA", type = "charge-cap", spellIDs = { 381623, 1298826 }, castSpellIDs = { 381623, 1298826 }, recharge = 60, soundFile = "rogue_thistle_tea.ogg", defaultColor = { r = 0.678, g = 0.400, b = 0.949 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "kidneyShot", label = "%s", spellFallback = "Kidney Shot", text = "%s READY", textSpellFallback = "KIDNEY SHOT", type = "cooldown", spellID = 408, cooldown = 30, enabled = false, soundFile = "rogue_kidney_shot.ogg", defaultColor = { r = 1.000, g = 0.541, b = 0.129 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 5 },
    },
})
