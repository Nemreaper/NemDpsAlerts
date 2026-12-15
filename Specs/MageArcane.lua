local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("MAGE_ARCANE", {
    class = "MAGE", specID = 62, specName = "Arcane", soundPrefix = "Mage",
    alerts = {
        { key = "arcaneChargeCap", label = "Arcane Charges", cue = "Spend Arcane Charges", text = "SPEND ARCANE CHARGES", type = "resource-cap", powerType = 16, enabled = false, soundFile = "mage_spend_arcane_charges.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -50, priority = NDA.VOICE_PRIO_CRITICAL, rank = 3 },
        { key = "touchOfTheMagi", label = "%s", spellFallback = "Touch of the Magi", text = "%s READY", textSpellFallback = "TOUCH OF THE MAGI", type = "charge-cap", spellID = 321507, recharge = 45, soundFile = "mage_totm.ogg", defaultColor = { r = 0.678, g = 0.361, b = 0.949 }, yOffset = 50, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "arcaneOrb", label = "%s", spellFallback = "Arcane Orb", text = "%s READY", textSpellFallback = "ARCANE ORB", type = "charge-cap", spellID = 153626, recharge = 20, soundFile = "mage_arcane_orb.ogg", defaultColor = { r = 0.247, g = 0.780, b = 0.922 }, yOffset = 25, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "arcanePulse", label = "%s", spellFallback = "Arcane Pulse", text = "%s READY", textSpellFallback = "ARCANE PULSE", type = "cooldown", spellID = 1241462, cooldown = 15, soundFile = "mage_arcane_pulse.ogg", defaultColor = { r = 0.976, g = 0.400, b = 0.788 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "evocation", label = "%s", spellFallback = "Evocation", text = "%s READY", textSpellFallback = "EVOCATION", type = "charge-cap", spellID = 12051, recharge = 45, enabled = false, soundFile = "mage_evocation.ogg", defaultColor = { r = 0.400, g = 0.949, b = 0.545 }, yOffset = -25, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
    },
})
