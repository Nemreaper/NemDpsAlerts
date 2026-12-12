local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("DK_UNHOLY", {
    class = "DEATHKNIGHT", specID = 252, specName = "Unholy", soundPrefix = "Death Knight",
    alerts = {
        { key = "runeCap", label = "Runes", cue = "Spend Runes", text = "SPEND RUNES", type = "resource-cap", powerType = 5, soundFile = "dk_spend_runes.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -50, priority = NDA.VOICE_PRIO_CRITICAL, rank = 2 },
        { key = "darkTransformation", label = "%s", spellFallback = "Dark Transformation", text = "%s READY", textSpellFallback = "DARK TRANSFORMATION", type = "cooldown", spellID = 1233448, cooldown = 45, soundFile = "dk_dark_transformation.ogg", defaultColor = { r = 0.310, g = 0.820, b = 0.227 }, yOffset = 25, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "putrefy", label = "%s", spellFallback = "Putrefy", text = "%s READY", textSpellFallback = "PUTREFY", type = "charge-cap", spellID = 1247378, recharge = 30, soundFile = "dk_putrefy.ogg", defaultColor = { r = 0.949, g = 0.612, b = 0.129 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        { key = "soulReaper", label = "%s", spellFallback = "Soul Reaper", text = "%s READY", textSpellFallback = "SOUL REAPER", type = "cooldown", spellID = 343294, cooldown = 15, usable = true, soundFile = "dk_soul_reaper.ogg", defaultColor = { r = 0.639, g = 0.376, b = 0.918 }, yOffset = -25, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
    },
})
