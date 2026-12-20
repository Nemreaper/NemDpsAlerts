local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or type(NDA.Forever) ~= "table" or projectID == nil or projectID ~= camelotID then return end

NDA.Forever.RegisterClass({ class = "SHAMAN", soundPrefix = "Shaman", modules = {
    { key = "FOREVER_SHAMAN_ENHANCEMENT", specID = 1600171, name = "Enhancement", mainTabs = { 11363 }, alerts = {
        { key = "stormstrike", label = "%s", spellFallback = "Stormstrike", text = "%s READY",
            textSpellFallback = "STORMSTRIKE", type = "cooldown", spellIDs = { 17364 }, cooldown = 6,
            soundEnabled = false, soundFile = "shaman_stormstrike.ogg", defaultColor = { r = 0.302, g = 0.651, b = 1.000 },
            yOffset = 0, priority = NDA.VOICE_PRIO_LOW, rank = 6, requires = { node = 104743, entry = 129403 } },
        { key = "weaponImbue", label = "Weapon Imbue", text = "APPLY WEAPON IMBUE",
            type = "weapon-enchant", enabled = false, oocOnly = true, enchantSlots = { 16, 17 },
            soundFile = "shaman_weapon_imbue.ogg", defaultColor = { r = 0.300, g = 0.780, b = 1.000 },
            yOffset = -28, priority = NDA.VOICE_PRIO_LOW, rank = 7, baseline = true },
    } },
    { key = "FOREVER_SHAMAN_ELEMENTAL", specID = 1600172, name = "Elemental Combat", mainTabs = { 11326 }, alerts = {
        { key = "chainLightning", label = "%s", spellFallback = "Chain Lightning", text = "%s READY",
            textSpellFallback = "CHAIN LIGHTNING", type = "cooldown", spellIDs = { 421, 930, 2860, 10605 }, cooldown = 6,
            soundEnabled = false, soundFile = "shaman_chain_lightning.ogg", defaultColor = { r = 0.350, g = 0.820, b = 1.000 },
            yOffset = 0, priority = NDA.VOICE_PRIO_LOW, rank = 1, baseline = true },
    } },
} })
