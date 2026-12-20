local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or type(NDA.Forever) ~= "table" or projectID == nil or projectID ~= camelotID then return end

NDA.Forever.RegisterClass({ class = "HUNTER", soundPrefix = "Hunter", modules = {
    { key = "FOREVER_HUNTER", specID = 1600121, name = "Hunter", mainTabs = { 11372, 11371, 11370 }, alerts = {
        -- Multi-Shot and Strider Kick share Aimed Shot's cooldown category.
        { key = "aimedShot", label = "%s", spellFallback = "Aimed Shot", text = "%s READY",
            textSpellFallback = "AIMED SHOT", type = "cooldown",
            spellIDs = { 19434, 20900, 20901, 20902, 20903, 20904 },
            castSpellIDs = { 19434, 20900, 20901, 20902, 20903, 20904, 2643, 1317257 }, cooldown = 6,
            soundEnabled = false, soundFile = "hunter_aimed_shot.ogg", defaultColor = { r = 0.851, g = 0.902, b = 0.318 },
            yOffset = 28, priority = NDA.VOICE_PRIO_LOW, rank = 4, exclusiveGroup = "aimed_strider", baseline = true },
        { key = "sniperShot", label = "%s", spellFallback = "Sniper Shot", text = "%s READY",
            textSpellFallback = "SNIPER SHOT", type = "cooldown", spellIDs = { 1310687, 1310785, 1310786 },
            cooldown = 15, soundFile = "hunter_sniper_shot.ogg", defaultColor = { r = 0.353, g = 0.694, b = 0.976 },
            yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 1, requires = { node = 104997, entry = 129661 } },
        -- Arcane Shot shares Summon Hawk's cooldown category.
        { key = "summonHawk", label = "%s", spellFallback = "Summon Hawk", text = "%s READY",
            textSpellFallback = "SUMMON HAWK", type = "cooldown", spellIDs = { 1293241, 1293525, 1293526, 1293527 },
            castSpellIDs = { 1293241, 1293525, 1293526, 1293527, 3044, 14281, 14282, 14283, 14284, 14285, 14286, 14287 },
            cooldown = 6, soundEnabled = false, soundFile = "hunter_summon_hawk.ogg", defaultColor = { r = 1.000, g = 0.612, b = 0.161 },
            yOffset = -28, priority = NDA.VOICE_PRIO_LOW, rank = 2, requires = { node = 104966, entry = 129627 } },
        -- Expose Prey opens the Mongoose Bite window; IsSpellUsable reports it.
        { key = "mongooseBite", label = "%s", spellFallback = "Mongoose Bite", text = "%s READY",
            textSpellFallback = "MONGOOSE BITE", type = "cooldown", spellIDs = { 1495, 14269, 14270, 14271 },
            cooldown = 5, usable = true, soundFile = "hunter_mongoose_bite.ogg",
            defaultColor = { r = 1.000, g = 0.278, b = 0.278 }, yOffset = -56, priority = NDA.VOICE_PRIO_NORMAL,
            rank = 3, requires = { node = 104985, entry = 129649 } },
        { key = "striderKick", label = "%s", spellFallback = "Strider Kick", text = "%s READY",
            textSpellFallback = "STRIDER KICK", type = "cooldown", spellIDs = { 1317257 },
            castSpellIDs = { 1317257, 19434, 20900, 20901, 20902, 20903, 20904, 2643 }, cooldown = 8,
            soundEnabled = false, soundFile = "hunter_strider_kick.ogg", defaultColor = { r = 0.000, g = 0.788, b = 0.671 },
            yOffset = -84, priority = NDA.VOICE_PRIO_LOW, rank = 5, exclusiveGroup = "aimed_strider", requires = { node = 104981, entry = 129645 } },
        { key = "counterattack", label = "%s", spellFallback = "Counterattack", text = "%s READY",
            textSpellFallback = "COUNTERATTACK", type = "cooldown", spellIDs = { 19306, 1242634, 20909, 20910 },
            cooldown = 5, usable = true, soundFile = "hunter_counterattack.ogg",
            defaultColor = { r = 0.960, g = 0.760, b = 0.240 }, yOffset = -112, priority = NDA.VOICE_PRIO_NORMAL,
            rank = 6, requires = { node = 104989, entry = 129653 } },
    } },
} })
