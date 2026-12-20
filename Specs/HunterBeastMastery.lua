local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("HUNTER_BEASTMASTERY", {
    class = "HUNTER", specID = 253, specName = "Beast Mastery", soundPrefix = "Hunter",
    alerts = {
        { key = "wildThrash", label = "%s", spellFallback = "Wild Thrash", text = "%s READY", textSpellFallback = "WILD THRASH", type = "cooldown", spellID = 1264359, cooldown = 8, soundEnabled = false, requireLivingPet = true, soundFile = "hunter_wild_thrash.ogg", defaultColor = { r = 0.800, g = 0.950, b = 0.200 }, yOffset = -56, priority = NDA.VOICE_PRIO_LOW, rank = 1 },
        { key = "barbedShot", label = "%s", spellFallback = "Barbed Shot", text = "%s READY", textSpellFallback = "BARBED SHOT", type = "charge-cap", spellID = 217200, recharge = 18, soundFile = "hunter_barbed_shot.ogg", defaultColor = { r = 1.000, g = 0.612, b = 0.161 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 2 },
        { key = "killCommand", label = "%s", spellFallback = "Kill Command", text = "%s READY", textSpellFallback = "KILL COMMAND", type = "charge-cap", spellID = 34026, recharge = 7.5, soundEnabled = false, requireLivingPet = true, soundFile = "hunter_kill_command.ogg", defaultColor = { r = 0.667, g = 0.827, b = 0.447 }, yOffset = 0, priority = NDA.VOICE_PRIO_LOW, rank = 4 },
        { key = "blackArrow", label = "%s", spellFallback = "Black Arrow", text = "%s READY", textSpellFallback = "BLACK ARROW", type = "charge-cap", spellID = 466930, recharge = 10, usable = true, soundFile = "hunter_black_arrow.ogg", defaultColor = { r = 0.573, g = 0.318, b = 0.882 }, yOffset = -28, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
    },
})
