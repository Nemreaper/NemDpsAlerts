local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("PALADIN_RETRIBUTION", {
    class = "PALADIN", specID = 70, specName = "Retribution", soundPrefix = "Paladin",
    alerts = {
        { key = "holyPowerCap", label = "Holy Power", cue = "Spend Holy Power", text = "SPEND HOLY POWER", type = "resource-cap", powerType = 9, soundFile = "paladin_spend_holy_power.ogg", defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -84, priority = NDA.VOICE_PRIO_CRITICAL, rank = 3 },
        { key = "wakeOfAshes", label = "%s", spellFallback = "Wake of Ashes", text = "%s READY", textSpellFallback = "WAKE OF ASHES", type = "charge-cap", spellID = 255937, suppressedOverrideSpellIDs = { 427453 }, recharge = 30, soundFile = "paladin_wake_of_ashes.ogg", defaultColor = { r = 1.000, g = 0.541, b = 0.149 }, yOffset = 84, priority = NDA.VOICE_PRIO_HIGH, rank = 4 },
        { key = "bladeOfJustice", label = "%s", spellFallback = "Blade of Justice", text = "%s READY", textSpellFallback = "BLADE OF JUSTICE", type = "charge-cap", spellID = 184575, recharge = 12, soundFile = "paladin_blade_of_justice.ogg", defaultColor = { r = 0.678, g = 0.400, b = 0.949 }, yOffset = 56, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "judgment", label = "%s", spellFallback = "Judgment", text = "%s READY", textSpellFallback = "JUDGMENT", type = "charge-cap", spellIDs = { 20271, 24275 }, castSpellIDs = { 20271, 24275 }, recharge = 11, soundFile = "paladin_judgment.ogg", defaultColor = { r = 1.000, g = 0.937, b = 0.549 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 6 },
        { key = "hammerOfLight", label = "%s", spellFallback = "Hammer of Light", text = "%s READY", textSpellFallback = "HAMMER OF LIGHT", type = "override-active", overrideBaseSpellID = 255937, spellID = 427453, knownSpellIDs = { 427445 }, usable = true, soundFile = "paladin_hammer_of_light.ogg", defaultColor = { r = 1.000, g = 0.820, b = 0.250 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 7 },
        { key = "divineToll", label = "%s", spellFallback = "Divine Toll", text = "%s READY", textSpellFallback = "DIVINE TOLL", type = "cooldown", spellID = 375576, cooldown = 60, soundFile = "paladin_divine_toll.ogg", defaultColor = { r = 0.290, g = 0.729, b = 0.965 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "executionSentence", label = "%s", spellFallback = "Execution Sentence", text = "%s READY", textSpellFallback = "EXECUTION SENTENCE", type = "cooldown", spellID = 343527, cooldown = 60, soundFile = "paladin_execution_sentence.ogg", defaultColor = { r = 0.271, g = 0.902, b = 0.573 }, yOffset = -56, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
    },
})
