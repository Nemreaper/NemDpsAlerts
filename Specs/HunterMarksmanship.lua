local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("HUNTER_MARKSMANSHIP", {
    class = "HUNTER", specID = 254, specName = "Marksmanship", soundPrefix = "Hunter",
    alerts = {
        { key = "aimedShot", label = "%s", spellFallback = "Aimed Shot", text = "%s READY", textSpellFallback = "AIMED SHOT", type = "charge-cap", spellID = 19434, recharge = 15, soundFile = "hunter_aimed_shot.ogg", defaultColor = { r = 0.851, g = 0.902, b = 0.318 }, yOffset = 50, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "rapidFire", label = "%s", spellFallback = "Rapid Fire", text = "%s READY", textSpellFallback = "RAPID FIRE", type = "cooldown", spellID = 257044, cooldown = 16, soundFile = "hunter_rapid_fire.ogg", defaultColor = { r = 0.145, g = 0.808, b = 0.541 }, yOffset = 25, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        { key = "blackArrow", label = "%s", spellFallback = "Black Arrow", text = "%s READY", textSpellFallback = "BLACK ARROW", type = "charge-cap", spellID = 466930, recharge = 10, usable = true, soundFile = "hunter_black_arrow.ogg", defaultColor = { r = 0.573, g = 0.318, b = 0.882 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "killShot", label = "%s", spellFallback = "Kill Shot", text = "%s READY", textSpellFallback = "KILL SHOT", type = "charge-cap", spellID = 53351, excludeKnownSpellIDs = { 466930 }, recharge = 10, usable = true, soundFile = "hunter_kill_shot.ogg", defaultColor = { r = 0.976, g = 0.310, b = 0.612 }, yOffset = -25, priority = NDA.VOICE_PRIO_NORMAL, rank = 6 },
        { key = "explosiveShot", label = "%s", spellFallback = "Explosive Shot", text = "%s READY", textSpellFallback = "EXPLOSIVE SHOT", type = "cooldown", spellID = 212431, cooldown = 30, soundFile = "hunter_explosive_shot.ogg", defaultColor = { r = 1.000, g = 0.478, b = 0.180 }, yOffset = -50, priority = NDA.VOICE_PRIO_NORMAL, rank = 2 },
        { key = "volley", label = "%s", spellFallback = "Volley", text = "%s READY", textSpellFallback = "VOLLEY", type = "cooldown", spellID = 260243, cooldown = 45, enabled = false, soundFile = "hunter_volley.ogg", defaultColor = { r = 0.318, g = 0.588, b = 1.000 }, yOffset = -75, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
    },
})
