local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or type(NDA.Forever) ~= "table" or projectID == nil or projectID ~= camelotID then return end

NDA.Forever.RegisterClass({ class = "SHAMAN", soundPrefix = "Shaman", modules = {
    { key = "FOREVER_SHAMAN_ENHANCEMENT", specID = 1600171, name = "Enhancement", mainTabs = { 11363 }, alerts = {
        { key = "stormstrike", label = "%s", spellFallback = "Stormstrike", text = "%s READY",
            textSpellFallback = "STORMSTRIKE", type = "cooldown", spellIDs = { 17364 }, cooldown = 6,
            soundFile = "shaman_stormstrike.ogg", defaultColor = { r = 0.000, g = 0.439, b = 0.867 },
            yOffset = 0, priority = NDA.VOICE_PRIO_LOW, rank = 6, requires = { node = 104743, entry = 129403 } },
    } },
} })
