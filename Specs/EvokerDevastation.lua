local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("EVOKER_DEVASTATION", {
    class = "EVOKER", specID = 1467, specName = "Devastation", soundPrefix = "Evoker",
    alerts = {
        { key = "essenceCap", label = "Essence", cue = "Spend Essence", text = "SPEND ESSENCE", type = "resource-cap", powerType = 19, soundFile = "evoker_spend_essence.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -56, priority = NDA.VOICE_PRIO_CRITICAL, rank = 1 },
        { key = "fireBreath", label = "%s", spellFallback = "Fire Breath", text = "%s READY", textSpellFallback = "FIRE BREATH", type = "charge-cap", spellIDs = { 357208, 382266 }, recharge = 30, soundFile = "evoker_fire_breath.ogg", defaultColor = { r = 1.000, g = 0.573, b = 0.106 }, yOffset = 28, priority = NDA.VOICE_PRIO_HIGH, rank = 3 },
        { key = "eternitySurge", label = "%s", spellFallback = "Eternity Surge", text = "%s READY", textSpellFallback = "ETERNITY SURGE", type = "cooldown", spellIDs = { 359073, 382411 }, cooldown = 30, soundFile = "evoker_eternity_surge.ogg", defaultColor = { r = 0.475, g = 0.573, b = 1.000 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "deepBreath", label = "%s", spellFallback = "Deep Breath", text = "%s READY", textSpellFallback = "DEEP BREATH", type = "cooldown", spellIDs = { 357210, 433874 }, castSpellIDs = { 357210, 433874 }, knownSpellIDs = { 386348 }, cooldown = 60, soundFile = "evoker_deep_breath.ogg", defaultColor = { r = 0.200, g = 0.808, b = 0.596 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 4 },
    },
})
