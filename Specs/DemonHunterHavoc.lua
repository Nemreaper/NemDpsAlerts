local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("DH_HAVOC", {
    class = "DEMONHUNTER", specID = 577, specName = "Havoc", soundPrefix = "Demon Hunter",
    alerts = {
        { key = "reaversGlaive", label = "%s", spellFallback = "Reaver's Glaive", text = "%s READY", textSpellFallback = "REAVER'S GLAIVE", type = "override-active", overrideBaseSpellID = 185123, spellID = 442294, knownSpellIDs = { 442290 }, soundFile = "dh_reavers_glaive.ogg", defaultColor = { r = 0.950, g = 0.350, b = 0.820 }, yOffset = 84, priority = NDA.VOICE_PRIO_NORMAL, rank = 6 },
        { key = "eyeBeam", label = "%s", spellFallback = "Eye Beam", text = "%s READY", textSpellFallback = "EYE BEAM", type = "cooldown", spellIDs = { 198013, 452497 }, castSpellIDs = { 198013, 452497 }, cooldown = 30, soundFile = "dh_eye_beam.ogg", defaultColor = { r = 0.400, g = 0.941, b = 0.302 }, yOffset = 56, priority = NDA.VOICE_PRIO_HIGH, rank = 2 },
        { key = "bladeDance", label = "%s", spellFallback = "Blade Dance", text = "%s READY", textSpellFallback = "BLADE DANCE", type = "cooldown", spellIDs = { 188499, 210152 }, castSpellIDs = { 188499, 210152 }, cooldown = 15, soundFile = "dh_blade_dance.ogg", defaultColor = { r = 0.000, g = 0.831, b = 0.941 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 4 },
        { key = "felblade", label = "%s", spellFallback = "Felblade", text = "%s READY", textSpellFallback = "FELBLADE", type = "cooldown", spellID = 232893, cooldown = 12, soundFile = "dh_felblade.ogg", defaultColor = { r = 0.761, g = 0.431, b = 1.000 }, yOffset = 0, priority = NDA.VOICE_PRIO_NORMAL, rank = 5 },
        { key = "essenceBreak", label = "%s", spellFallback = "Essence Break", text = "%s READY", textSpellFallback = "ESSENCE BREAK", type = "cooldown", spellID = 258860, cooldown = 40, soundFile = "dh_essence_break.ogg", defaultColor = { r = 0.373, g = 0.353, b = 0.925 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "immolationAura", label = "%s", spellFallback = "Immolation Aura", text = "%s READY", textSpellFallback = "IMMOLATION AURA", type = "charge-cap", spellIDs = { 258920, 452487 }, castSpellIDs = { 258920, 452487 }, recharge = 30, soundFile = "dh_immolation_aura.ogg", defaultColor = { r = 1.000, g = 0.463, b = 0.114 }, yOffset = -56, priority = NDA.VOICE_PRIO_HIGH, rank = 3 },
    },
})
