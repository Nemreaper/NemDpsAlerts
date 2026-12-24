local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("SHAMAN_ENHANCEMENT", {
    class = "SHAMAN", specID = 263, specName = "Enhancement", soundPrefix = "Shaman",
    alerts = {
        { key = "sundering", label = "%s", spellFallback = "Sundering", text = "%s READY", textSpellFallback = "SUNDERING", type = "cooldown", spellID = 197214, suppressedOverrideSpellIDs = { 1218090 }, cooldown = 30, soundFile = "shaman_sundering.ogg", defaultColor = { r = 0.980, g = 0.620, b = 0.220 }, yOffset = 112, priority = NDA.VOICE_PRIO_HIGH, rank = 7 },
        { key = "stormstrike", label = "%s", spellFallback = "Stormstrike", text = "%s READY", textSpellFallback = "STORMSTRIKE", type = "charge-cap", spellIDs = { 17364, 115356 }, castSpellIDs = { 17364, 115356 }, recharge = 7.5, soundEnabled = false, soundFile = "shaman_stormstrike.ogg", defaultColor = { r = 0.302, g = 0.651, b = 1.000 }, yOffset = 84, priority = NDA.VOICE_PRIO_LOW, rank = 6 },
        { key = "lavaLash", label = "%s", spellFallback = "Lava Lash", text = "%s READY", textSpellFallback = "LAVA LASH", type = "cooldown", spellID = 60103, cooldown = 18, soundFile = "shaman_lava_lash.ogg", defaultColor = { r = 1.000, g = 0.478, b = 0.098 }, yOffset = 56, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
        { key = "surgingTotem", label = "%s", spellFallback = "Surging Totem", text = "%s READY", textSpellFallback = "SURGING TOTEM", type = "cooldown", spellIDs = { 444995 }, castSpellIDs = { 444995 }, suppressedOverrideSpellIDs = { 1221348 }, knownSpellIDs = { 455630 }, cooldown = 60, soundFile = "shaman_surging_totem.ogg", defaultColor = { r = 0.196, g = 0.851, b = 0.596 }, yOffset = 28, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "crashLightning", label = "%s", spellFallback = "Crash Lightning", text = "%s READY", textSpellFallback = "CRASH LIGHTNING", type = "charge-cap", spellID = 187874, recharge = 15, enabled = false, soundFile = "shaman_crash_lightning.ogg", defaultColor = { r = 0.667, g = 0.400, b = 1.000 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "doomWinds", label = "%s", spellFallback = "Doom Winds", text = "%s READY", textSpellFallback = "DOOM WINDS", type = "cooldown", spellID = 384352, cooldown = 60, soundFile = "shaman_doom_winds.ogg", defaultColor = { r = 0.949, g = 0.322, b = 0.663 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "voltaicBlaze", label = "%s", spellFallback = "Voltaic Blaze", text = "%s READY", textSpellFallback = "VOLTAIC BLAZE", type = "cooldown", spellID = 470057, cooldown = 10, soundFile = "shaman_voltaic_blaze.ogg", defaultColor = { r = 0.812, g = 0.976, b = 0.259 }, yOffset = -56, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "tempest", label = "%s", spellFallback = "Tempest", text = "%s READY", textSpellFallback = "TEMPEST", type = "override-active", overrideBaseSpellID = 188196, spellID = 452201, knownSpellIDs = { 454009 }, soundFile = "shaman_tempest.ogg", defaultColor = { r = 0.350, g = 0.850, b = 1.000 }, yOffset = -84, priority = NDA.VOICE_PRIO_NORMAL, rank = 8 },
        { key = "primordialStorm", label = "%s", spellFallback = "Primordial Storm", text = "%s READY", textSpellFallback = "PRIMORDIAL STORM", type = "override-active", overrideBaseSpellID = 197214, spellID = 1218090, knownSpellIDs = { 1218047 }, soundFile = "shaman_primordial_storm.ogg", defaultColor = { r = 0.250, g = 0.950, b = 0.650 }, yOffset = -112, priority = NDA.VOICE_PRIO_NORMAL, rank = 9 },
    },
})
