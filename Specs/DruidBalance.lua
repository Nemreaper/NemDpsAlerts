local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("DRUID_BALANCE", {
    class = "DRUID", specID = 102, specName = "Balance", soundPrefix = "Druid",
    alerts = {
        { key = "eclipse", label = "%s", spellFallback = "Eclipse", text = "%s READY", textSpellFallback = "ECLIPSE", type = "charge-cap", spellIDs = { 1233346, 1233272 }, recharge = 32, soundFile = "druid_eclipse.ogg", defaultColor = { r = 0.702, g = 0.463, b = 0.976 }, yOffset = 50, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        -- One shared charge pool; Half/Full Moon are resolved phases, not
        -- separately learned alternatives or independent ready votes.
        { key = "newMoon", label = "%s", spellFallback = "New Moon", text = "%s READY", textSpellFallback = "NEW MOON", type = "charge-cap", spellID = 274281, castSpellIDs = { 274281, 274282, 274283 }, chargePhaseSpellIDs = { 274281, 274282, 274283 }, recharge = 20, soundFile = "druid_new_moon.ogg", defaultColor = { r = 0.427, g = 0.706, b = 1.000 }, yOffset = 25, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "wildMushroom", label = "%s", spellFallback = "Wild Mushroom", text = "%s READY", textSpellFallback = "WILD MUSHROOM", type = "charge-cap", spellID = 88747, recharge = 30, soundFile = "druid_wild_mushroom.ogg", defaultColor = { r = 0.396, g = 0.788, b = 0.216 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "furyOfElune", label = "%s", spellFallback = "Fury of Elune", text = "%s READY", textSpellFallback = "FURY OF ELUNE", type = "cooldown", spellID = 202770, cooldown = 60, soundFile = "druid_fury_of_elune.ogg", defaultColor = { r = 0.949, g = 0.322, b = 0.812 }, yOffset = -25, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "forceOfNature", label = "%s", spellFallback = "Force of Nature", text = "%s READY", textSpellFallback = "FORCE OF NATURE", type = "cooldown", spellID = 205636, cooldown = 60, soundFile = "druid_force_of_nature.ogg", defaultColor = { r = 1.000, g = 0.486, b = 0.039 }, yOffset = -50, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
    },
})
