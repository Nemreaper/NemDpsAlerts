local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("HUNTER_SURVIVAL", {
    class = "HUNTER", specID = 255, specName = "Survival", soundPrefix = "Hunter",
    alerts = {
        { key = "wildfireBomb", label = "%s", spellFallback = "Wildfire Bomb", text = "%s READY", textSpellFallback = "WILDFIRE BOMB", type = "charge-cap", spellID = 259495, recharge = 18, soundFile = "hunter_wildfire_bomb.ogg", defaultColor = { r = 0.000, g = 0.788, b = 0.671 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 2 },
        { key = "killCommand", label = "%s", spellFallback = "Kill Command", text = "%s READY", textSpellFallback = "KILL COMMAND", type = "charge-cap", spellID = 259489, recharge = 5, soundEnabled = false, requireLivingPet = true, soundFile = "hunter_kill_command.ogg", defaultColor = { r = 0.667, g = 0.827, b = 0.447 }, yOffset = 0, priority = NDA.VOICE_PRIO_LOW, rank = 3 },
        { key = "boomstick", label = "%s", spellFallback = "Boomstick", text = "%s READY", textSpellFallback = "BOOMSTICK", type = "cooldown", spellID = 1261193, cooldown = 60, soundFile = "hunter_boomstick.ogg", defaultColor = { r = 0.259, g = 0.612, b = 0.988 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
    },
})
