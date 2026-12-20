local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or type(NDA.Forever) ~= "table" or projectID == nil or projectID ~= camelotID then return end

NDA.Forever.RegisterClass({ class = "DRUID", soundPrefix = "Druid", modules = {
    { key = "FOREVER_DRUID_FERAL", specID = 1600111, name = "Feral Combat", mainTabs = { 11347 }, alerts = {
        { key = "tigersFury", label = "%s", spellFallback = "Tiger's Fury", text = "%s READY",
            textSpellFallback = "TIGER'S FURY", type = "cooldown", spellIDs = { 5217 }, cooldown = 30,
            soundFile = "druid_tigers_fury.ogg", defaultColor = { r = 1.000, g = 0.639, b = 0.102 }, yOffset = 28,
            priority = NDA.VOICE_PRIO_HIGH, rank = 1, form = "cat", baseline = true },
        { key = "shiftingPower", label = "%s", spellFallback = "Shifting Power", text = "%s READY",
            textSpellFallback = "SHIFTING POWER", type = "cooldown", spellIDs = { 1322605 }, cooldown = 8, usable = true,
            soundFile = "druid_shifting_power.ogg", defaultColor = { r = 0.302, g = 0.800, b = 1.000 }, yOffset = 0,
            priority = NDA.VOICE_PRIO_NORMAL, rank = 3, form = "cat", requires = { node = 113563, entry = 141188 } },
        { key = "comboPointCap", label = "Combo Points", cue = "Spend Combo Points", text = "SPEND COMBO POINTS",
            type = "resource-cap", powerType = 4, soundFile = "druid_spend_combo_points.ogg",
            defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -28, priority = NDA.VOICE_PRIO_CRITICAL,
            rank = 2, baseline = true, form = "cat", comboTarget = true },
    } },
} })
