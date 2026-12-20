local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or type(NDA.Forever) ~= "table" or projectID == nil or projectID ~= camelotID then return end

local function MortalStrike(yOffset, rank)
    return { key = "mortalStrike", label = "%s", spellFallback = "Mortal Strike", text = "%s READY",
        textSpellFallback = "MORTAL STRIKE", type = "cooldown", spellIDs = { 12294, 21551, 21552, 21553 },
        cooldown = 6, soundEnabled = false, soundFile = "warrior_mortal_strike.ogg", defaultColor = { r = 0.918, g = 0.310, b = 0.541 },
        yOffset = yOffset, priority = NDA.VOICE_PRIO_LOW, rank = rank,
        requires = { node = 105941, entry = 130671 } }
end

local function Bloodthirst(yOffset, rank)
    return { key = "bloodthirst", label = "%s", spellFallback = "Bloodthirst", text = "%s READY",
        textSpellFallback = "BLOODTHIRST", type = "cooldown", spellIDs = { 23881, 23892, 23893, 23894 },
        cooldown = 6, soundEnabled = false, soundFile = "warrior_bloodthirst.ogg", defaultColor = { r = 0.898, g = 0.267, b = 0.451 },
        yOffset = yOffset, priority = NDA.VOICE_PRIO_LOW, rank = rank,
        requires = { node = 105930, entry = 130660 } }
end

local function Overpower(yOffset, rank)
    return { key = "overpower", label = "%s", spellFallback = "Overpower", text = "%s READY",
        textSpellFallback = "OVERPOWER", type = "cooldown", spellIDs = { 7384, 7887, 11584, 11585 },
        cooldown = 5, usable = true, soundFile = "warrior_overpower.ogg",
        defaultColor = { r = 0.549, g = 0.831, b = 0.949 }, yOffset = yOffset, priority = NDA.VOICE_PRIO_NORMAL,
        rank = rank, requires = { anyOf = {
            { node = 105952, entry = 130682 },
            { node = 110524, entry = 137214 },
        } } }
end

local function SpearingStrike(yOffset, rank)
    return { key = "spearingStrike", label = "%s", spellFallback = "Spearing Strike", text = "%s READY",
        textSpellFallback = "SPEARING STRIKE", type = "cooldown", spellIDs = { 1310222 }, cooldown = 20,
        soundFile = "warrior_spearing_strike.ogg", defaultColor = { r = 0.686, g = 0.451, b = 0.949 },
        yOffset = yOffset, priority = NDA.VOICE_PRIO_NORMAL, rank = rank,
        requires = { node = 105949, entry = 130679 } }
end

-- Improved Slam, this alert's own requirement, replaces every rank with its 1310196-1310200 override.
-- The engine reads a cooldown only from an override listed in spellIDs, so the overrides follow the ranks.
local function Slam(yOffset, rank)
    return { key = "slam", label = "%s", spellFallback = "Slam", text = "%s READY", textSpellFallback = "SLAM",
        type = "cooldown",
        spellIDs = { 1240193, 1464, 8820, 11604, 11605, 1310196, 1310197, 1310198, 1310199, 1310200 },
        castSpellIDs = { 1240193, 1464, 8820, 11604, 11605, 1310196, 1310197, 1310198, 1310199, 1310200 },
        cooldown = 15, soundFile = "warrior_slam.ogg", defaultColor = { r = 0.271, g = 0.851, b = 0.510 },
        yOffset = yOffset, priority = NDA.VOICE_PRIO_NORMAL, rank = rank,
        requires = { node = 110858, entry = 137850 } }
end

local function Whirlwind(yOffset, rank)
    return { key = "whirlwind", label = "%s", spellFallback = "Whirlwind", text = "%s READY",
        textSpellFallback = "WHIRLWIND", type = "cooldown", spellIDs = { 1680 }, cooldown = 10,
        soundFile = "warrior_whirlwind.ogg", defaultColor = { r = 0.310, g = 0.839, b = 1.000 },
        yOffset = yOffset, priority = NDA.VOICE_PRIO_NORMAL, rank = rank,
        requires = { node = 105977, entry = 130707 } }
end

local function Execute(yOffset, rank)
    return { key = "execute", label = "%s", spellFallback = "Execute", text = "%s READY",
        textSpellFallback = "EXECUTE", type = "usable", spellIDs = { 5308, 20658, 20660, 20661, 20662 },
        soundFile = "warrior_execute.ogg", defaultColor = { r = 1.000, g = 0.639, b = 0.169 },
        yOffset = yOffset, priority = NDA.VOICE_PRIO_NORMAL, rank = rank,
        requires = { node = 105932, entry = 130662 } }
end

local function SweepingStrikes(yOffset, rank)
    return { key = "sweepingStrikes", label = "%s", spellFallback = "Sweeping Strikes", text = "%s READY",
        textSpellFallback = "SWEEPING STRIKES", type = "cooldown", spellIDs = { 12292 }, cooldown = 30,
        enabled = false, soundFile = "warrior_sweeping_strikes.ogg", defaultColor = { r = 0.749, g = 0.949, b = 0.259 },
        yOffset = yOffset, priority = NDA.VOICE_PRIO_HIGH, rank = rank,
        requires = { node = 105945, entry = 130675 } }
end

local function RecklessSwings(yOffset, rank)
    return { key = "recklessSwings", label = "%s", spellFallback = "Reckless Swings", text = "%s READY",
        textSpellFallback = "RECKLESS SWINGS", type = "cooldown", spellIDs = { 1329555 }, cooldown = 15,
        defaultSound = "Ping", soundFile = "Ping.ogg", defaultColor = { r = 1.000, g = 0.420, b = 0.280 },
        yOffset = yOffset, priority = NDA.VOICE_PRIO_NORMAL, rank = rank,
        requires = { node = 113636, entry = 141298 } }
end

NDA.Forever.RegisterClass({ class = "WARRIOR", soundPrefix = "Warrior", modules = {
    { key = "FOREVER_WARRIOR_ARMS", specID = 1600191, name = "Arms", mainTabs = { 11650 }, alerts = {
        Whirlwind(84, 7),
        Overpower(56, 4),
        MortalStrike(28, 6),
        SpearingStrike(0, 1),
        Slam(-28, 2),
        Execute(-56, 5),
        SweepingStrikes(-84, 3),
    } },
    { key = "FOREVER_WARRIOR_FURY", specID = 1600192, name = "Fury", mainTabs = { 11657 }, alerts = {
        Overpower(84, 4),
        Bloodthirst(56, 5),
        Whirlwind(28, 2),
        SpearingStrike(0, 1),
        Slam(-28, 6),
        Execute(-56, 3),
        SweepingStrikes(-84, 7),
        RecklessSwings(-112, 8),
    } },
} })
