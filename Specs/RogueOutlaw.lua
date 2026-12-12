local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("ROGUE_OUTLAW", {
    class = "ROGUE", specID = 260, specName = "Outlaw", soundPrefix = "Rogue",
    alerts = {
        { key = "comboPointCap", label = "Combo Points", cue = "Spend Combo Points", text = "SPEND COMBO POINTS", type = "resource-cap", powerType = 4, soundFile = "rogue_spend_combo_points.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -75, priority = NDA.VOICE_PRIO_CRITICAL, rank = 4 },
        { key = "betweenTheEyes", label = "%s", spellFallback = "Between the Eyes", text = "%s READY", textSpellFallback = "BETWEEN THE EYES", type = "cooldown", spellID = 315341, cooldown = 45, soundFile = "rogue_between_the_eyes.ogg", defaultColor = { r = 1.000, g = 0.957, b = 0.408 }, yOffset = 50, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "rollTheBones", label = "%s", spellFallback = "Roll the Bones", text = "%s READY", textSpellFallback = "ROLL THE BONES", type = "cooldown", spellIDs = { 1214909, 315508 }, castSpellIDs = { 1214909, 315508 }, cooldown = 45, soundFile = "rogue_roll_the_bones.ogg", defaultColor = { r = 0.267, g = 0.898, b = 0.616 }, yOffset = 25, priority = NDA.VOICE_PRIO_HIGH, rank = 3 },
        { key = "bladeRush", label = "%s", spellFallback = "Blade Rush", text = "%s READY", textSpellFallback = "BLADE RUSH", type = "cooldown", spellID = 271877, cooldown = 60, soundFile = "rogue_blade_rush.ogg", defaultColor = { r = 0.949, g = 0.361, b = 0.780 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "bladeFlurry", label = "%s", spellFallback = "Blade Flurry", text = "%s READY", textSpellFallback = "BLADE FLURRY", type = "cooldown", spellID = 13877, cooldown = 30, enabled = false, soundFile = "rogue_blade_flurry.ogg", defaultColor = { r = 0.353, g = 0.694, b = 0.976 }, yOffset = -25, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "kidneyShot", label = "%s", spellFallback = "Kidney Shot", text = "%s READY", textSpellFallback = "KIDNEY SHOT", type = "cooldown", spellID = 408, cooldown = 30, soundFile = "rogue_kidney_shot.ogg", defaultColor = { r = 1.000, g = 0.541, b = 0.129 }, yOffset = -50, priority = NDA.VOICE_PRIO_NORMAL, rank = 6 },
    },
})
