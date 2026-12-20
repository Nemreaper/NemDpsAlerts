local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("MAGE_FIRE", {
    class = "MAGE", specID = 63, specName = "Fire", soundPrefix = "Mage",
    alerts = {
        { key = "fireBlast", label = "%s", spellFallback = "Fire Blast", text = "%s READY", textSpellFallback = "FIRE BLAST", type = "charge-cap", spellIDs = { 108853, 319836 }, recharge = 14, soundFile = "mage_fire_blast.ogg", defaultColor = { r = 1.000, g = 0.694, b = 0.145 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 2 },
        { key = "meteor", label = "%s", spellFallback = "Meteor", text = "%s READY", textSpellFallback = "METEOR", type = "cooldown", spellID = 153561, cooldown = 45, soundFile = "mage_meteor.ogg", defaultColor = { r = 0.478, g = 0.510, b = 1.000 }, yOffset = 0, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
    },
})
