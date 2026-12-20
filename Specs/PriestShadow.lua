local _, ns = ...
local NDA = ns.NDA
if not NDA or not NDA.RegisterRotationSpec then return end

NDA:RegisterRotationSpec("PRIEST_SHADOW", {
    class = "PRIEST", specID = 258, specName = "Shadow", soundPrefix = "Priest",
    alerts = {
        { key = "tentacleSlam", label = "%s", spellFallback = "Tentacle Slam", text = "%s READY", textSpellFallback = "TENTACLE SLAM", type = "charge-cap", spellID = 1227280, recharge = 15, soundFile = "priest_tentacle_slam.ogg", defaultColor = { r = 0.400, g = 0.902, b = 0.478 }, yOffset = 28, priority = NDA.VOICE_PRIO_NORMAL, rank = 2 },
        { key = "mindBlast", label = "%s", spellFallback = "Mind Blast", text = "%s READY", textSpellFallback = "MIND BLAST", type = "charge-cap", spellIDs = { 8092, 450983 }, castSpellIDs = { 8092, 450983 }, recharge = 9, soundEnabled = false, soundFile = "priest_mind_blast.ogg", defaultColor = { r = 0.949, g = 0.949, b = 1.000 }, yOffset = 0, priority = NDA.VOICE_PRIO_LOW, rank = 4 },
        { key = "voidTorrent", label = "%s", spellFallback = "Void Torrent", text = "%s READY", textSpellFallback = "VOID TORRENT", type = "cooldown", spellID = 263165, cooldown = 30, soundFile = "priest_void_torrent.ogg", defaultColor = { r = 0.451, g = 0.400, b = 0.949 }, yOffset = -28, priority = NDA.VOICE_PRIO_HIGH, rank = 1 },
        { key = "shadowWordDeath", label = "%s", spellFallback = "Shadow Word: Death", text = "%s READY", textSpellFallback = "SHADOW WORD: DEATH", type = "charge-cap", spellID = 32379, recharge = 10, usable = true, soundFile = "priest_swd.ogg", defaultColor = { r = 0.898, g = 0.298, b = 0.898 }, yOffset = -56, priority = NDA.VOICE_PRIO_NORMAL, rank = 3 },
    },
})
