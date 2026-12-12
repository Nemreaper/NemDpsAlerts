local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("HUNTER_SURVIVAL", {
    class = "HUNTER", specID = 255, specName = "Survival", soundPrefix = "Hunter",
    alerts = {
        { key = "wildfireBomb", label = "%s", spellFallback = "Wildfire Bomb", text = "%s READY", textSpellFallback = "WILDFIRE BOMB", type = "charge-cap", spellID = 259495, recharge = 18, soundFile = "hunter_wildfire_bomb.ogg", defaultColor = { r = 0.000, g = 0.788, b = 0.671 }, yOffset = 50, priority = NDA.VOICE_PRIO_NORMAL, rank = 2 },
        { key = "killCommand", label = "%s", spellFallback = "Kill Command", text = "%s READY", textSpellFallback = "KILL COMMAND", type = "charge-cap", spellID = 259489, recharge = 5, soundFile = "hunter_kill_command.ogg", defaultColor = { r = 0.667, g = 0.827, b = 0.447 }, yOffset = 25, priority = NDA.VOICE_PRIO_LOW, rank = 3 },
        { key = "boomstick", label = "%s", spellFallback = "Boomstick", text = "%s READY", textSpellFallback = "BOOMSTICK", type = "cooldown", spellID = 1261193, cooldown = 60, soundFile = "hunter_boomstick.ogg", defaultColor = { r = 0.259, g = 0.612, b = 0.988 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "flankingStrike", label = "%s", spellFallback = "Flanking Strike", text = "%s READY", textSpellFallback = "FLANKING STRIKE", type = "cooldown", spellID = 269751, cooldown = 30, soundFile = "hunter_flanking_strike.ogg", defaultColor = { r = 0.749, g = 0.400, b = 0.949 }, yOffset = -25, priority = NDA.VOICE_PRIO_HIGH, rank = 4 },
        { key = "explosiveShot", label = "%s", spellFallback = "Explosive Shot", text = "%s READY", textSpellFallback = "EXPLOSIVE SHOT", type = "cooldown", spellID = 212431, cooldown = 30, soundFile = "hunter_explosive_shot.ogg", defaultColor = { r = 1.000, g = 0.478, b = 0.180 }, yOffset = -50, priority = NDA.VOICE_PRIO_HIGH, rank = 5 },
        { key = "killShot", label = "%s", spellFallback = "Kill Shot", text = "%s READY", textSpellFallback = "KILL SHOT", type = "usable", spellID = 53351, soundFile = "hunter_kill_shot.ogg", defaultColor = { r = 0.976, g = 0.310, b = 0.612 }, yOffset = -75, priority = NDA.VOICE_PRIO_CRITICAL, rank = 6 },
    },
})
