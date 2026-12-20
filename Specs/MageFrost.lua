local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("MAGE_FROST", {
    class = "MAGE", specID = 64, specName = "Frost", soundPrefix = "Mage",
    alerts = {
        { key = "flurry", label = "%s", spellFallback = "Flurry", text = "%s READY", textSpellFallback = "FLURRY", type = "charge-cap", spellID = 44614, recharge = 30, soundFile = "mage_flurry.ogg", defaultColor = { r = 0.510, g = 0.816, b = 1.000 }, yOffset = 28, priority = NDA.VOICE_PRIO_HIGH, rank = 3 },
        { key = "frozenOrb", label = "%s", spellFallback = "Frozen Orb", text = "%s READY", textSpellFallback = "FROZEN ORB", type = "cooldown", spellID = 84714, cooldown = 60, soundFile = "mage_frozen_orb.ogg", defaultColor = { r = 0.678, g = 0.400, b = 0.976 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "rayOfFrost", label = "%s", spellFallback = "Ray of Frost", text = "%s READY", textSpellFallback = "RAY OF FROST", type = "charge-cap", spellID = 205021, suppressedOverrideSpellIDs = { 153595 }, recharge = 60, soundFile = "mage_ray_of_frost.ogg", defaultColor = { r = 0.196, g = 0.949, b = 0.788 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "iceNova", label = "%s", spellFallback = "Ice Nova", text = "%s READY", textSpellFallback = "ICE NOVA", type = "cooldown", spellID = 157997, cooldown = 25, enabled = false, soundFile = "mage_ice_nova.ogg", defaultColor = { r = 0.949, g = 0.435, b = 0.851 }, yOffset = -56, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
    },
})
