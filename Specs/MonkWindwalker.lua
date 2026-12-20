local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("MONK_WINDWALKER", {
    class = "MONK", specID = 269, specName = "Windwalker", soundPrefix = "Monk",
    alerts = {
        { key = "chiCap", label = "Chi", cue = "Spend Chi", text = "SPEND CHI", type = "resource-cap", powerType = 12, soundFile = "monk_spend_chi.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -56, priority = NDA.VOICE_PRIO_CRITICAL, rank = 1 },
        { key = "risingSunKick", label = "%s", spellFallback = "Rising Sun Kick", text = "%s READY", textSpellFallback = "RISING SUN KICK", type = "charge-cap", spellIDs = { 107428, 467307 }, castSpellIDs = { 107428, 467307 }, recharge = 10, soundFile = "monk_rsk.ogg", defaultColor = { r = 1.000, g = 0.749, b = 0.149 }, yOffset = 56, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "fistsOfFury", label = "%s", spellFallback = "Fists of Fury", text = "%s READY", textSpellFallback = "FISTS OF FURY", type = "cooldown", spellID = 113656, cooldown = 24, soundFile = "monk_fof.ogg", defaultColor = { r = 0.000, g = 1.000, b = 0.596 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "strikeOfTheWindlord", label = "%s", spellFallback = "Strike of the Windlord", text = "%s READY", textSpellFallback = "STRIKE OF THE WINDLORD", type = "cooldown", spellID = 392983, cooldown = 35, soundFile = "monk_sotwl.ogg", defaultColor = { r = 0.353, g = 0.549, b = 0.976 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "whirlingDragonPunch", label = "%s", spellFallback = "Whirling Dragon Punch", text = "%s READY", textSpellFallback = "WHIRLING DRAGON PUNCH", type = "cooldown", spellID = 152175, cooldown = 35, usable = true, soundFile = "monk_wdp.ogg", defaultColor = { r = 0.812, g = 0.400, b = 0.949 }, yOffset = -28, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        { key = "slicingWinds", label = "%s", spellFallback = "Slicing Winds", text = "%s READY", textSpellFallback = "SLICING WINDS", type = "cooldown", spellID = 1217413, cooldown = 30, soundFile = "monk_slicing_winds.ogg", defaultColor = { r = 0.250, g = 0.920, b = 0.780 }, yOffset = -84, priority = NDA.VOICE_PRIO_HIGH, rank = 6 },
    },
})
