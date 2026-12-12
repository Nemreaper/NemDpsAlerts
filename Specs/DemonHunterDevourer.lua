local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("DH_DEVOURER", {
    class = "DEMONHUNTER", specID = 1480, specName = "Devourer", soundPrefix = "Demon Hunter",
    alerts = {
        { key = "reap", label = "%s", spellFallback = "Reap", text = "%s READY", textSpellFallback = "REAP", type = "charge-cap", spellIDs = { 1226019, 1225826, 1245453 }, recharge = 8, soundFile = "dh_devourer_reap.ogg", defaultColor = { r = 0.400, g = 0.941, b = 0.302 }, yOffset = 25, priority = NDA.VOICE_PRIO_LOW, rank = 3 },
        { key = "voidblade", label = "%s", spellFallback = "Voidblade", text = "%s READY", textSpellFallback = "VOIDBLADE", type = "charge-cap", spellIDs = { 1245412, 1245483 }, recharge = 30, soundFile = "dh_devourer_voidblade.ogg", defaultColor = { r = 0.373, g = 0.353, b = 0.925 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 2 },
        { key = "soulImmolation", label = "%s", spellFallback = "Soul Immolation", text = "%s READY", textSpellFallback = "SOUL IMMOLATION", type = "charge-cap", spellID = 1241937, recharge = 60, soundFile = "dh_devourer_soul_immolation.ogg", defaultColor = { r = 1.000, g = 0.463, b = 0.114 }, yOffset = -25, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
    },
})
