local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("SHAMAN_ENHANCEMENT", {
    class = "SHAMAN", specID = 263, specName = "Enhancement", soundPrefix = "Shaman",
    alerts = {
        { key = "stormstrike", label = "%s", spellFallback = "Stormstrike", text = "%s READY", textSpellFallback = "STORMSTRIKE", type = "charge-cap", spellIDs = { 17364, 115356 }, castSpellIDs = { 17364, 115356 }, recharge = 7.5, soundFile = "shaman_stormstrike.ogg", defaultColor = { r = 0.000, g = 0.439, b = 0.867 }, yOffset = 50, priority = NDA.VOICE_PRIO_LOW, rank = 6 },
        { key = "lavaLash", label = "%s", spellFallback = "Lava Lash", text = "%s READY", textSpellFallback = "LAVA LASH", type = "cooldown", spellID = 60103, cooldown = 18, soundFile = "shaman_lava_lash.ogg", defaultColor = { r = 1.000, g = 0.478, b = 0.098 }, yOffset = 25, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        { key = "surgingTotem", label = "%s", spellFallback = "Surging Totem", text = "%s READY", textSpellFallback = "SURGING TOTEM", type = "cooldown", spellID = 444995, cooldown = 60, soundFile = "shaman_surging_totem.ogg", defaultColor = { r = 0.196, g = 0.851, b = 0.596 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 2 },
        { key = "crashLightning", label = "%s", spellFallback = "Crash Lightning", text = "%s READY", textSpellFallback = "CRASH LIGHTNING", type = "charge-cap", spellID = 187874, recharge = 15, enabled = false, soundFile = "shaman_crash_lightning.ogg", defaultColor = { r = 0.667, g = 0.400, b = 1.000 }, yOffset = -25, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "doomWinds", label = "%s", spellFallback = "Doom Winds", text = "%s READY", textSpellFallback = "DOOM WINDS", type = "cooldown", spellID = 384352, cooldown = 60, soundFile = "shaman_doom_winds.ogg", defaultColor = { r = 0.949, g = 0.322, b = 0.663 }, yOffset = -50, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "voltaicBlaze", label = "%s", spellFallback = "Voltaic Blaze", text = "%s READY", textSpellFallback = "VOLTAIC BLAZE", type = "cooldown", spellID = 470057, cooldown = 10, soundFile = "shaman_voltaic_blaze.ogg", defaultColor = { r = 0.812, g = 0.976, b = 0.259 }, yOffset = -75, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
    },
})
