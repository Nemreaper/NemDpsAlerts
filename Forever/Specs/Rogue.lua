local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or type(NDA.Forever) ~= "table" or projectID == nil or projectID ~= camelotID then return end

NDA.Forever.RegisterClass({ class = "ROGUE", soundPrefix = "Rogue", modules = {
    { key = "FOREVER_ROGUE", specID = 1600161, name = "Rogue", mainTabs = { 11580, 11573, 11572 }, alerts = {
        { key = "riposte", label = "%s", spellFallback = "Riposte", text = "%s READY", textSpellFallback = "RIPOSTE",
            type = "cooldown", spellIDs = { 14251 }, cooldown = 6, usable = true,
            soundFile = "rogue_riposte.ogg", defaultColor = { r = 0.950, g = 0.650, b = 0.200 }, yOffset = 56,
            priority = NDA.VOICE_PRIO_NORMAL, rank = 5, requires = { node = 105735, entry = 130464 } },
        { key = "deathMark", label = "%s", spellFallback = "Death Mark", text = "%s READY", textSpellFallback = "DEATH MARK",
            type = "cooldown", spellIDs = { 1316709, 1325756, 1325757, 1325758 },
            castSpellIDs = { 1316709, 1325756, 1325757, 1325758 }, cooldown = 10, soundFile = "rogue_death_mark.ogg",
            defaultColor = { r = 0.686, g = 0.451, b = 0.949 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 1,
            requires = { node = 110866, entry = 137864 } },
        { key = "ghostlyStrike", label = "%s", spellFallback = "Ghostly Strike", text = "%s READY",
            textSpellFallback = "GHOSTLY STRIKE", type = "cooldown", spellIDs = { 14278 }, cooldown = 20,
            soundFile = "rogue_ghostly_strike.ogg", defaultColor = { r = 0.169, g = 0.847, b = 0.784 }, yOffset = 0,
            priority = NDA.VOICE_PRIO_NORMAL, rank = 2, requires = { node = 105754, entry = 130483 } },
        -- Preparation (14185) resets Shank's cooldown.
        { key = "shank", label = "%s", spellFallback = "Shank", text = "%s READY", textSpellFallback = "SHANK",
            type = "cooldown", spellIDs = { 1329283, 1329549 }, castSpellIDs = { 1329283, 1329549, 14185 }, cooldown = 10,
            soundFile = "rogue_shank.ogg", defaultColor = { r = 1.000, g = 0.957, b = 0.408 }, yOffset = -28,
            priority = NDA.VOICE_PRIO_NORMAL, rank = 3, baseline = true },
        { key = "comboPointCap", label = "Combo Points", cue = "Spend Combo Points", text = "SPEND COMBO POINTS",
            type = "resource-cap", powerType = 4, soundFile = "rogue_spend_combo_points.ogg",
            defaultColor = { r = 1.000, g = 0.200, b = 0.200 }, yOffset = -56, priority = NDA.VOICE_PRIO_CRITICAL,
            rank = 4, baseline = true, comboTarget = true },
        { key = "weaponPoison", label = "Weapon Poison", text = "APPLY WEAPON POISON",
            type = "weapon-enchant", enabled = false, oocOnly = true, enchantSlots = { 16, 17 },
            soundFile = "rogue_weapon_poison.ogg", defaultColor = { r = 0.400, g = 0.900, b = 0.350 },
            yOffset = -84, priority = NDA.VOICE_PRIO_LOW, rank = 6, baseline = true },
    } },
} })
