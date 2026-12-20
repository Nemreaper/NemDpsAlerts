local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("DH_DEVOURER", {
    class = "DEMONHUNTER", specID = 1480, specName = "Devourer", soundPrefix = "Demon Hunter",
    alerts = {
        { key = "voidMetamorphosis", label = "%s", spellFallback = "Void Metamorphosis", text = "%s READY", textSpellFallback = "VOID METAMORPHOSIS", type = "usable", spellID = 471306, soundFile = "dh_devourer_void_metamorphosis.ogg", defaultColor = { r = 0.690, g = 0.310, b = 1.000 }, yOffset = 56, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "reap", label = "%s", spellFallback = "Reap", text = "%s READY", textSpellFallback = "REAP", type = "charge-cap", spellIDs = { 1226019, 1225826, 1245453 }, recharge = 8, soundEnabled = false, soundFile = "dh_devourer_reap.ogg", defaultColor = { r = 0.400, g = 0.941, b = 0.302 }, yOffset = 28, priority = NDA.VOICE_PRIO_LOW, rank = 3 },
        { key = "voidblade", label = "%s", spellFallback = "Voidblade", text = "%s READY", textSpellFallback = "VOIDBLADE", type = "charge-cap", spellIDs = { 1245412, 1239123, 1245483, 1245470 }, castSpellIDs = { 1245412, 1239123, 1245483, 1245470 }, recharge = 30, soundFile = "dh_devourer_voidblade.ogg", defaultColor = { r = 0.373, g = 0.353, b = 0.925 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "soulImmolation", label = "%s", spellFallback = "Soul Immolation", text = "%s READY", textSpellFallback = "SOUL IMMOLATION", type = "charge-cap", spellID = 1241937, recharge = 60, soundFile = "dh_devourer_soul_immolation.ogg", defaultColor = { r = 1.000, g = 0.463, b = 0.114 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "collapsingStar", label = "%s", spellFallback = "Collapsing Star", text = "%s READY", textSpellFallback = "COLLAPSING STAR", type = "usable", spellID = 1221167, soundFile = "dh_devourer_collapsing_star.ogg", defaultColor = { r = 0.960, g = 0.350, b = 0.850 }, yOffset = -56, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "voidRay", label = "%s", spellFallback = "Void Ray", text = "%s READY", textSpellFallback = "VOID RAY", type = "usable", spellID = 473728, soundFile = "dh_devourer_void_ray.ogg", defaultColor = { r = 0.250, g = 0.750, b = 1.000 }, yOffset = -84, priority = NDA.VOICE_PRIO_NORMAL, rank = 6 },
    },
})
