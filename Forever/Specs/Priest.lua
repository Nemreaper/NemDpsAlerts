local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or type(NDA.Forever) ~= "table" or projectID == nil or projectID ~= camelotID then return end

NDA.Forever.RegisterClass({ class = "PRIEST", soundPrefix = "Priest", modules = {
    { key = "FOREVER_PRIEST_SHADOW", specID = 1600151, name = "Shadow Magic", mainTabs = { 11622 }, alerts = {
        { key = "mindBlast", label = "%s", spellFallback = "Mind Blast", text = "%s READY",
            textSpellFallback = "MIND BLAST", type = "cooldown",
            spellIDs = { 8092, 8102, 8103, 8104, 8105, 8106, 10945, 10946, 10947 }, cooldown = 8,
            soundEnabled = false, soundFile = "priest_mind_blast.ogg", defaultColor = { r = 0.949, g = 0.949, b = 1.000 },
            yOffset = 28, priority = NDA.VOICE_PRIO_LOW, rank = 5, baseline = true },
        { key = "devouringPlague", label = "%s", spellFallback = "Devouring Plague", text = "%s READY",
            textSpellFallback = "DEVOURING PLAGUE", type = "cooldown",
            spellIDs = { 2944, 19276, 19277, 19278, 19279, 19280 }, cooldown = 24,
            soundFile = "priest_devouring_plague.ogg", defaultColor = { r = 0.502, g = 0.851, b = 0.302 },
            yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 3, baseline = true },
        { key = "shadowWordDeath", label = "%s", spellFallback = "Shadow Word: Death", text = "%s READY",
            textSpellFallback = "SHADOW WORD: DEATH", type = "cooldown",
            spellIDs = { 1309595, 1309633, 1309635, 1309636 }, cooldown = 18, usable = true,
            soundFile = "priest_swd.ogg", defaultColor = { r = 0.898, g = 0.298, b = 0.898 },
            yOffset = -28, priority = NDA.VOICE_PRIO_NORMAL, rank = 4, baseline = true },
        { key = "vampiricEmbrace", label = "%s", spellFallback = "Vampiric Embrace", text = "%s READY",
            textSpellFallback = "VAMPIRIC EMBRACE", type = "cooldown", spellIDs = { 15286 }, cooldown = 30,
            soundFile = "priest_vampiric_embrace.ogg", defaultColor = { r = 1.000, g = 0.420, b = 0.545 },
            yOffset = -56, priority = NDA.VOICE_PRIO_HIGH, rank = 6, enabled = false,
            requires = { node = 105820, entry = 130549 } },
    } },
} })
