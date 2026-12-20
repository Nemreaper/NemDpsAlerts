local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("DK_UNHOLY", {
    class = "DEATHKNIGHT", specID = 252, specName = "Unholy", soundPrefix = "Death Knight",
    alerts = {
        { key = "runeCap", label = "Runes", cue = "Spend Runes", text = "SPEND RUNES", type = "resource-threshold", powerType = 5, belowMax = 1, soundFile = "dk_spend_runes.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -84, priority = NDA.VOICE_PRIO_CRITICAL, rank = 2 },
        { key = "festeringScythe", label = "%s", spellFallback = "Festering Scythe", text = "%s READY", textSpellFallback = "FESTERING SCYTHE", type = "override-active", overrideBaseSpellID = 85948, spellID = 458128, knownSpellIDs = { 455397 }, soundFile = "dk_festering_scythe.ogg", defaultColor = { r = 0.560, g = 0.940, b = 0.310 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "darkTransformation", label = "%s", spellFallback = "Dark Transformation", text = "%s READY", textSpellFallback = "DARK TRANSFORMATION", type = "cooldown", spellID = 1233448, cooldown = 45, requireLivingPet = true, soundFile = "dk_dark_transformation.ogg", defaultColor = { r = 0.310, g = 0.820, b = 0.227 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "putrefy", label = "%s", spellFallback = "Putrefy", text = "%s READY", textSpellFallback = "PUTREFY", type = "charge-cap", spellID = 1247378, recharge = 30, soundFile = "dk_putrefy.ogg", defaultColor = { r = 0.949, g = 0.612, b = 0.129 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 3 },
        { key = "soulReaper", label = "%s", spellFallback = "Soul Reaper", text = "%s READY", textSpellFallback = "SOUL REAPER", type = "cooldown", spellID = 343294, cooldown = 15, usable = true, soundFile = "dk_soul_reaper.ogg", defaultColor = { r = 0.639, g = 0.376, b = 0.918 }, yOffset = -56, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "vampiricStrike", label = "%s", spellFallback = "Vampiric Strike", text = "%s READY", textSpellFallback = "VAMPIRIC STRIKE", type = "override-active", overrideBaseSpellID = 55090, spellID = 433895, knownSpellIDs = { 433901 }, soundFile = "dk_vampiric_strike.ogg", defaultColor = { r = 0.920, g = 0.220, b = 0.340 }, yOffset = -112, priority = NDA.VOICE_PRIO_NORMAL, rank = 6 },
    },
})
