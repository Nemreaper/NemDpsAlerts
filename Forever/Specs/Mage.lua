local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or type(NDA.Forever) ~= "table" or projectID == nil or projectID ~= camelotID then return end

NDA.Forever.RegisterClass({ class = "MAGE", soundPrefix = "Mage", modules = {
    { key = "FOREVER_MAGE", specID = 1600131, name = "Mage", mainTabs = { 11582, 11594, 11601 }, alerts = {
        { key = "arcaneWrath", label = "%s", spellFallback = "Arcane Wrath", text = "%s READY", textSpellFallback = "ARCANE WRATH", type = "cooldown", spellIDs = { 1326079, 1326080, 1326081, 1326082 }, cooldown = 6, soundEnabled = false, soundFile = "mage_arcane_wrath.ogg", defaultColor = { r = 0.678, g = 0.361, b = 0.949 }, yOffset = 56, priority = NDA.VOICE_PRIO_LOW, rank = 1, requires = { node = 113627, entry = 141289 } },
        -- Fire Blast is a trainer spell; Heating Up makes it a press-on-cooldown builder.
        -- Ice Lance shares Fire Blast's cooldown category (19).
        { key = "fireBlast", label = "%s", spellFallback = "Fire Blast", text = "%s READY", textSpellFallback = "FIRE BLAST", type = "cooldown", spellIDs = { 2136, 2137, 2138, 8412, 8413, 10197, 10199 }, castSpellIDs = { 2136, 2137, 2138, 8412, 8413, 10197, 10199, 1312002, 400640, 1240044, 1240045, 1240046, 1240047 }, cooldown = 8, soundEnabled = false, soundFile = "mage_fire_blast.ogg", defaultColor = { r = 1.000, g = 0.694, b = 0.145 }, yOffset = 28, priority = NDA.VOICE_PRIO_LOW, rank = 2, requires = { node = 105786, entry = 130515 } },
        { key = "blastWave", label = "%s", spellFallback = "Blast Wave", text = "%s READY", textSpellFallback = "BLAST WAVE", type = "cooldown", spellIDs = { 11113, 13018, 13019, 13020, 13021 }, cooldown = 45, enabled = false, soundFile = "mage_blast_wave.ogg", defaultColor = { r = 0.478, g = 0.510, b = 1.000 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 3, requires = { node = 105783, entry = 130512 } },
        { key = "iceLance", label = "%s", spellFallback = "Ice Lance", text = "%s READY", textSpellFallback = "ICE LANCE", type = "cooldown", spellIDs = { 1312002, 400640, 1240044, 1240045, 1240046, 1240047 }, castSpellIDs = { 1312002, 400640, 1240044, 1240045, 1240046, 1240047, 2136, 2137, 2138, 8412, 8413, 10197, 10199 }, cooldown = 8, soundEnabled = false, soundFile = "mage_ice_lance.ogg", defaultColor = { r = 0.350, g = 0.850, b = 1.000 }, yOffset = -28, priority = NDA.VOICE_PRIO_LOW, rank = 4, requires = { node = 105767, entry = 130496 } },
    } },
} })
