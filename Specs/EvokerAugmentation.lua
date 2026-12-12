local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("EVOKER_AUGMENTATION", {
    class = "EVOKER", specID = 1473, specName = "Augmentation", soundPrefix = "Evoker",
    alerts = {
        { key = "essenceCap", label = "Essence", cue = "Spend Essence", text = "SPEND ESSENCE", type = "resource-cap", powerType = 19, soundFile = "evoker_spend_essence.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -50, priority = NDA.VOICE_PRIO_CRITICAL, rank = 1 },
        { key = "prescience", label = "%s", spellFallback = "Prescience", text = "%s READY", textSpellFallback = "PRESCIENCE", type = "charge-cap", spellID = 409311, recharge = 12, soundFile = "evoker_prescience.ogg", defaultColor = { r = 0.780, g = 0.918, b = 0.310 }, yOffset = 50, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "fireBreath", label = "%s", spellFallback = "Fire Breath", text = "%s READY", textSpellFallback = "FIRE BREATH", type = "charge-cap", spellIDs = { 357208, 382266 }, recharge = 30, soundFile = "evoker_fire_breath.ogg", defaultColor = { r = 1.000, g = 0.573, b = 0.106 }, yOffset = 25, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "upheaval", label = "%s", spellFallback = "Upheaval", text = "%s READY", textSpellFallback = "UPHEAVAL", type = "cooldown", spellIDs = { 396286, 408092 }, cooldown = 40, soundFile = "evoker_upheaval.ogg", defaultColor = { r = 0.200, g = 0.808, b = 0.596 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 2 },
        { key = "ebonMight", label = "%s", spellFallback = "Ebon Might", text = "%s READY", textSpellFallback = "EBON MIGHT", type = "cooldown", spellID = 395152, cooldown = 30, soundFile = "evoker_ebon_might.ogg", defaultColor = { r = 0.549, g = 0.400, b = 0.929 }, yOffset = -25, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
    },
})
