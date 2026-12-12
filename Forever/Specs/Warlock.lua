local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or type(NDA.Forever) ~= "table" or projectID == nil or projectID ~= camelotID then return end

-- Both alerts also need Shadow and Flame (105875, any rank): it is what makes them on-cooldown presses.
NDA.Forever.RegisterClass({ class = "WARLOCK", soundPrefix = "Warlock", modules = {
    { key = "FOREVER_WARLOCK", specID = 1600181, name = "Warlock", mainTabs = { 11629, 11636, 11637 }, alerts = {
        { key = "conflagrate", label = "%s", spellFallback = "Conflagrate", text = "%s READY", textSpellFallback = "CONFLAGRATE", type = "cooldown", spellIDs = { 1293817, 1293818, 17962, 18930, 18931, 18932 }, cooldown = 10, usable = true, soundFile = "warlock_conflagrate.ogg", defaultColor = { r = 1.000, g = 0.541, b = 0.129 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 5, requires = { allOf = { { node = 105880, entry = 130610 }, { node = 105875, entry = 130605 } } } },
        { key = "shadowburn", label = "%s", spellFallback = "Shadowburn", text = "%s READY", textSpellFallback = "SHADOWBURN", type = "cooldown", spellIDs = { 17877, 18867, 18868, 18869, 18870, 18871 }, cooldown = 15, usable = true, soundFile = "warlock_shadowburn.ogg", defaultColor = { r = 0.898, g = 0.353, b = 0.949 }, yOffset = -25, priority = NDA.VOICE_PRIO_NORMAL, rank = 6, requires = { allOf = { { node = 105884, entry = 130614 }, { node = 105875, entry = 130605 } } } },
    } },
} })
