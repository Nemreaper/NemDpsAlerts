local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("WARRIOR_ARMS", {
    class = "WARRIOR", specID = 71, specName = "Arms", soundPrefix = "Warrior",
    alerts = {
        { key = "overpower", label = "%s", spellFallback = "Overpower", text = "%s READY", textSpellFallback = "OVERPOWER", type = "charge-cap", spellID = 7384, recharge = 12, soundFile = "warrior_overpower.ogg", defaultColor = { r = 0.549, g = 0.831, b = 0.949 }, yOffset = 50, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "mortalStrike", label = "%s", spellFallback = "Mortal Strike", text = "%s READY", textSpellFallback = "MORTAL STRIKE", type = "cooldown", spellID = 12294, cooldown = 6, soundFile = "warrior_mortal_strike.ogg", defaultColor = { r = 0.918, g = 0.310, b = 0.541 }, yOffset = 25, priority = NDA.VOICE_PRIO_LOW, rank = 6 },
        { key = "colossusSmash", label = "%s", spellFallback = "Colossus Smash", text = "%s READY", textSpellFallback = "COLOSSUS SMASH", type = "cooldown", spellID = 167105, cooldown = 45, soundFile = "warrior_colossus_smash.ogg", defaultColor = { r = 0.686, g = 0.451, b = 0.949 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "demolish", label = "%s", spellFallback = "Demolish", text = "%s READY", textSpellFallback = "DEMOLISH", type = "cooldown", spellID = 436358, cooldown = 30, soundFile = "warrior_demolish.ogg", defaultColor = { r = 0.271, g = 0.851, b = 0.510 }, yOffset = -25, priority = NDA.VOICE_PRIO_NORMAL, rank = 2 },
        { key = "execute", label = "%s", spellFallback = "Execute", text = "%s READY", textSpellFallback = "EXECUTE", type = "cooldown", spellIDs = { 163201, 281000 }, cooldown = 6, usable = true, soundFile = "warrior_execute.ogg", defaultColor = { r = 1.000, g = 0.639, b = 0.169 }, yOffset = -50, priority = NDA.VOICE_PRIO_LOW, rank = 5 },
        { key = "sweepingStrikes", label = "%s", spellFallback = "Sweeping Strikes", text = "%s READY", textSpellFallback = "SWEEPING STRIKES", type = "cooldown", spellID = 260708, cooldown = 30, enabled = false, soundFile = "warrior_sweeping_strikes.ogg", defaultColor = { r = 0.749, g = 0.949, b = 0.259 }, yOffset = -75, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
    },
})
