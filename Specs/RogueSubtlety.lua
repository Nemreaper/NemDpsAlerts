local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("ROGUE_SUBTLETY", {
    class = "ROGUE", specID = 261, specName = "Subtlety", soundPrefix = "Rogue",
    alerts = {
        { key = "comboPointCap", label = "Combo Points", cue = "Spend Combo Points", text = "SPEND COMBO POINTS", type = "resource-cap", powerType = 4, soundFile = "rogue_spend_combo_points.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -50, priority = NDA.VOICE_PRIO_CRITICAL, rank = 2 },
        { key = "shadowDance", label = "%s", spellFallback = "Shadow Dance", text = "%s READY", textSpellFallback = "SHADOW DANCE", type = "charge-cap", spellID = 185313, recharge = 20, soundFile = "rogue_shadow_dance.ogg", defaultColor = { r = 0.588, g = 0.373, b = 0.949 }, yOffset = 50, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "secretTechnique", label = "%s", spellFallback = "Secret Technique", text = "%s READY", textSpellFallback = "SECRET TECHNIQUE", type = "charge-cap", spellID = 280719, recharge = 25, soundFile = "rogue_secret_technique.ogg", defaultColor = { r = 1.000, g = 0.957, b = 0.408 }, yOffset = 25, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        { key = "goremawsBite", label = "%s", spellFallback = "Goremaw's Bite", text = "%s READY", textSpellFallback = "GOREMAW'S BITE", type = "cooldown", spellID = 426591, cooldown = 45, soundFile = "rogue_goremaws_bite.ogg", defaultColor = { r = 0.169, g = 0.847, b = 0.784 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "kidneyShot", label = "%s", spellFallback = "Kidney Shot", text = "%s READY", textSpellFallback = "KIDNEY SHOT", type = "cooldown", spellID = 408, cooldown = 30, soundFile = "rogue_kidney_shot.ogg", defaultColor = { r = 1.000, g = 0.541, b = 0.129 }, yOffset = -25, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
    },
})
