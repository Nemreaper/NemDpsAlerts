local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or type(NDA.Forever) ~= "table" or projectID == nil or projectID ~= camelotID then return end

NDA.Forever.RegisterClass({ class = "PALADIN", soundPrefix = "Paladin", modules = {
    { key = "FOREVER_PALADIN_RETRIBUTION", specID = 1600141, name = "Retribution", mainTabs = { 11559 }, alerts = {
        -- Hammer of the Righteous (407632) shares Holy Strike's cooldown category (2404).
        { key = "holyStrike", label = "%s", spellFallback = "Holy Strike", text = "%s READY",
            textSpellFallback = "HOLY STRIKE", type = "cooldown",
            spellIDs = { 679, 678, 1866, 680, 2495, 5569, 10332, 10333 },
            castSpellIDs = { 679, 678, 1866, 680, 2495, 5569, 10332, 10333, 407632 }, cooldown = 10,
            soundFile = "paladin_holy_strike.ogg", defaultColor = { r = 0.678, g = 0.400, b = 0.949 },
            yOffset = 56, priority = NDA.VOICE_PRIO_NORMAL, rank = 5, baseline = true },
        -- Forever spells it Judgement; the retail key and stable sound name stay "Judgment".
        { key = "judgment", label = "%s", spellFallback = "Judgement", text = "%s READY",
            textSpellFallback = "JUDGEMENT", type = "cooldown", spellIDs = { 20271 }, cooldown = 10,
            usable = true, soundFile = "paladin_judgment.ogg", defaultSound = "Paladin: Judgment",
            defaultColor = { r = 1.000, g = 0.937, b = 0.549 },
            yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 6, baseline = true },
        { key = "hammerOfWrath", label = "%s", spellFallback = "Hammer of Wrath", text = "%s READY",
            textSpellFallback = "HAMMER OF WRATH", type = "cooldown", spellIDs = { 24275, 24274, 24239 },
            cooldown = 6, usable = true, soundFile = "paladin_hammer_of_wrath.ogg",
            defaultColor = { r = 0.957, g = 0.549, b = 0.729 },
            yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 7, baseline = true },
        { key = "holyShock", label = "%s", spellFallback = "Holy Shock", text = "%s READY",
            textSpellFallback = "HOLY SHOCK", type = "cooldown", spellIDs = { 1311606, 20473, 20929, 20930 },
            cooldown = 10, soundFile = "paladin_holy_shock.ogg", defaultColor = { r = 0.290, g = 0.729, b = 0.965 },
            yOffset = -28, priority = NDA.VOICE_PRIO_NORMAL, rank = 8,
            requires = { node = 105323, entry = 130017 } },
    } },
} })
