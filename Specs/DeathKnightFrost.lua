local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("DK_FROST", {
    class = "DEATHKNIGHT", specID = 251, specName = "Frost", soundPrefix = "Death Knight",
    alerts = {
        { key = "runeCap", label = "Runes", cue = "Spend Runes", text = "SPEND RUNES", type = "resource-threshold", powerType = 5, belowMax = 1, soundFile = "dk_spend_runes.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -56, priority = NDA.VOICE_PRIO_CRITICAL, rank = 3 },
        { key = "empowerRuneWeapon", label = "%s", spellFallback = "Empower Rune Weapon", text = "%s READY", textSpellFallback = "EMPOWER RUNE WEAPON", type = "charge-cap", spellID = 47568, recharge = 30, soundFile = "dk_empower_rune_weapon.ogg", defaultColor = { r = 0.180, g = 0.898, b = 0.620 }, yOffset = 56, priority = NDA.VOICE_PRIO_HIGH, rank = 4 },
        { key = "remorselessWinter", label = "%s", spellFallback = "Remorseless Winter", text = "%s READY", textSpellFallback = "REMORSELESS WINTER", type = "cooldown", spellID = 196770, cooldown = 20, soundFile = "dk_remorseless_winter.ogg", defaultColor = { r = 0.616, g = 0.451, b = 0.976 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "pillarOfFrost", label = "%s", spellFallback = "Pillar of Frost", text = "%s READY", textSpellFallback = "PILLAR OF FROST", type = "cooldown", spellID = 51271, cooldown = 45, soundFile = "dk_pillar_of_frost.ogg", defaultColor = { r = 0.278, g = 0.635, b = 0.988 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "reapersMark", label = "%s", spellFallback = "Reaper's Mark", text = "%s READY", textSpellFallback = "REAPER'S MARK", type = "cooldown", spellID = 439843, cooldown = 45, soundFile = "dk_reapers_mark.ogg", defaultColor = { r = 0.902, g = 0.902, b = 0.851 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "frostbane", label = "%s", spellFallback = "Frostbane", text = "%s READY", textSpellFallback = "FROSTBANE", type = "override-active", overrideBaseSpellID = 49143, spellIDs = { 1228433, 1228436 }, knownSpellIDs = { 455993 }, soundFile = "dk_frostbane.ogg", defaultColor = { r = 0.400, g = 0.860, b = 1.000 }, yOffset = -84, priority = NDA.VOICE_PRIO_NORMAL, rank = 6 },
    },
})
