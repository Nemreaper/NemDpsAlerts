-- Nem: DPS Alerts (NemDPSVoice.lua)
-- Managed voice priority queue, peer addon voice coordination, and sound catalog.

local _, ns = ...
local NDA = ns.NDA
local Safe = ns.Safe
if not NDA or not Safe then return end

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local VOICE_CLIP_DURATIONS = ns.VoiceDurations or {}
local NDA_MEDIA = ns.NDA_MEDIA
local LSM = ns.LSM
local FetchLSMMediaPath = ns.FetchLSMMediaPath
local TTS_DISPLAY = ns.TTS_DISPLAY
local SafeCall = NDA.SafeCall

local issecretvalue = Safe.IsSecret
local AccessibleOrNil = Safe.AccessibleOrNil
local CORE_DEFAULTS = NDA.CORE_DEFAULTS
local VOICE_PRIO_NORMAL = NDA.VOICE_PRIO_NORMAL

local VOICE_START_INTERVAL      = 2.0
local VOICE_COOLDOWN_SECONDS    = 4.0
local VOICE_CUE_DURATION_GUESS  = 1.5

local function GetVoiceClipDuration(path, locale)
    local filename = type(path) == "string" and path:match("([^/\\]+)$")
    locale = locale or (L.GetLocale and L:GetLocale()) or "enUS"
    local localized = VOICE_CLIP_DURATIONS[locale]
    local english = VOICE_CLIP_DURATIONS.enUS or VOICE_CLIP_DURATIONS
    local englishFilename = filename
    if filename and locale ~= "enUS" then
        englishFilename = filename:gsub("_" .. string.lower(locale) .. "%.ogg$", ".ogg")
    end
    local measured = (filename and localized and localized[filename])
        or (englishFilename and english and english[englishFilename])
    return measured or VOICE_CUE_DURATION_GUESS, measured ~= nil
end
NDA.GetVoiceClipDuration = GetVoiceClipDuration

-- Generic suite media plus validated voice cues registered by spec modules.
-- Generic durations are decoded catalog lengths, rounded upward to milliseconds.
local BUNDLED_SOUNDS = {
    { name = "Bell",               path = NDA_MEDIA .. "Bell.ogg",              duration = 0.648, isGeneric = true },
    { name = "Bleeper",            path = NDA_MEDIA .. "Bleeper.ogg",           duration = 0.301, isGeneric = true },
    { name = "Drums",              path = NDA_MEDIA .. "Drums.ogg",             duration = 0.563, isGeneric = true },
    { name = "Heartbeat Single",   path = NDA_MEDIA .. "HeartbeatSingle.ogg",   duration = 0.999, isGeneric = true },
    { name = "Lamp",               path = NDA_MEDIA .. "Lamp.ogg",              duration = 1.246, isGeneric = true },
    { name = "Metal Gear Spotted", path = NDA_MEDIA .. "MetalGearSpotted.ogg", duration = 0.729, isGeneric = true },
    { name = "Oh No",              path = NDA_MEDIA .. "OhNo.ogg",              duration = 1.52, isGeneric = true },
    { name = "Ping",               path = NDA_MEDIA .. "Ping.ogg",              duration = 0.439, isGeneric = true },
    { name = "Redfox",             path = NDA_MEDIA .. "Redfox.ogg",            duration = 0.089, isGeneric = true },
    { name = "Robot Blip",         path = NDA_MEDIA .. "RobotBlip.ogg",         duration = 0.68, isGeneric = true },
    { name = "Sharp Punch",        path = NDA_MEDIA .. "SharpPunch.ogg",       duration = 0.397, isGeneric = true },
    { name = "Shotgun",            path = NDA_MEDIA .. "Shotgun.ogg",          duration = 0.566, isGeneric = true },
    { name = "Sonar",              path = NDA_MEDIA .. "Sonar.ogg",            duration = 2.247, isGeneric = true },
    { name = "Sonarr",             path = NDA_MEDIA .. "Sonarr.ogg",           duration = 0.643, isGeneric = true },
    { name = "Water Drop",         path = NDA_MEDIA .. "WaterDrop.ogg",        duration = 0.189, isGeneric = true },
}

-- Populated as the declarative spec modules register. SavedVariables keep the
-- stable English sound key while the dropdown composes a client-localized label.
local SOUND_NAME_RENAMES = {
    HeartbeatSingle = "Heartbeat Single",
    MetalGearSpotted = "Metal Gear Spotted",
    OhNo = "Oh No",
    RobotBlip = "Robot Blip",
    SharpPunch = "Sharp Punch",
    WaterDrop = "Water Drop",
}

local function NormalizeSoundName(name)
    return SOUND_NAME_RENAMES[name] or name
end
NDA.NormalizeSoundName = NormalizeSoundName

local soundCatalogByName = {}
for _, sound in ipairs(BUNDLED_SOUNDS) do soundCatalogByName[sound.name] = sound end

-- Optional LibStub & LibSharedMedia Registration
if LSM then
    for _, s in ipairs(BUNDLED_SOUNDS) do
        LSM:Register("sound", s.name, s.path)
    end
end

function NDA:RegisterBundledSound(name, relativePath)
    if type(name) ~= "string" or name == "" or type(relativePath) ~= "string" or relativePath == "" then
        return false
    end
    if soundCatalogByName[name] then return true end

    local path = relativePath
    if not path:find("Interface\\", 1, true) then
        path = NDA_MEDIA .. path
    end
    local sound = { name = name, path = path }
    soundCatalogByName[name] = sound
    BUNDLED_SOUNDS[#BUNDLED_SOUNDS + 1] = sound
    if LSM then LSM:Register("sound", name, path) end
    return true
end

local function GetSoundPath(soundName)
    soundName = NormalizeSoundName(soundName)
    if type(soundName) == "string" and soundName ~= "" then
        if L.GetSoundOverride then
            local override = L:GetSoundOverride(soundName)
            if type(override) == "string" and override ~= "" then
                return (override:gsub("/", "\\"))
            end
        end
        local bundled = soundCatalogByName[soundName]
        if bundled then return bundled.path end
        local shared = FetchLSMMediaPath("sound", soundName)
        if shared then return shared end
    end
    return soundCatalogByName["Robot Blip"].path
end
NDA.GetSoundPath = GetSoundPath
NDA.BUNDLED_SOUNDS = BUNDLED_SOUNDS

function NDA.IsGenericSound(name)
    local catalog = soundCatalogByName[name]
    return catalog ~= nil and catalog.isGeneric == true
end

-------------------------------------------------------------------------------
-- Voice Priority Queue Scheduler
-------------------------------------------------------------------------------
local voiceQueue = {
    currentHandle = nil, currentCue = nil, currentPriority = 0, pendingPriority = 0,
    playEndTime = 0, lastStart = -999, lastPlayedTimes = {}, generation = 0,
}
local audioTimer, audioWakeAt
local audioGeneration = 0
local peerReservations = {}
local peerPendingDeferGen = {}

local function CancelAudioWake()
    audioGeneration = audioGeneration + 1
    if audioTimer then audioTimer:Cancel(); audioTimer = nil end
    audioWakeAt = nil
    voiceQueue.pendingPriority = 0
end

local function ScheduleAudioWake(deadline)
    if not deadline or deadline <= GetTime() then return end
    if audioWakeAt and audioWakeAt <= deadline then return end
    local keepPending = voiceQueue.pendingPriority
    CancelAudioWake()
    voiceQueue.pendingPriority = keepPending
    audioWakeAt = deadline
    local generation = audioGeneration
    audioTimer = C_Timer.NewTimer(deadline - GetTime(), function()
        if generation ~= audioGeneration then return end
        audioTimer, audioWakeAt = nil, nil
        if ns.ReplayPresentation then ns.ReplayPresentation() end
    end)
end

function NDA:ClearVoiceQueue()
    CancelAudioWake()
    voiceQueue.generation = voiceQueue.generation + 1
    -- Keep one bounded stop-attempt latch per successful physical playback.
    -- Explicit false/inaccessible results are possible audio, not silence.
    if GetTime() >= voiceQueue.playEndTime then
        voiceQueue.currentHandle, voiceQueue.currentCue = nil, nil
        voiceQueue.currentPriority = 0
        voiceQueue.playEndTime = 0
    elseif voiceQueue.currentHandle and type(StopSound) == "function" then
        if voiceQueue.stopAttempted then return end
        voiceQueue.stopAttempted = true
        local generation, handle = voiceQueue.generation, voiceQueue.currentHandle
        local ok, result = pcall(StopSound, handle)
        -- StopSound can reenter teardown or create a newer successful owner.
        -- This completion has authority over only the captured generation/handle.
        if voiceQueue.generation ~= generation or voiceQueue.currentHandle ~= handle then return end
        -- Native StopSound is void: ordinary nil is not an invented failure.
        if not ok or issecretvalue(result)
            or (result ~= nil and AccessibleOrNil(result) ~= true) then return end
        voiceQueue.currentHandle = nil
        voiceQueue.currentCue = nil
        voiceQueue.currentPriority = 0
        voiceQueue.playEndTime = 0
    end
    -- Successful-start history survives lifecycle/mode changes.
end

function NDA:OnVoiceCombatStart()
    -- Combat is not permission to chop a sentence or reset its start guard.
    CancelAudioWake()
    if self.MarkPrePullReadyAlerts then self:MarkPrePullReadyAlerts() end
end

function NDA:OnVoiceCombatEnd()
    CancelAudioWake()
end

local function SoundAdmissionDeadline(key)
    return math.max(voiceQueue.lastStart + VOICE_START_INTERVAL,
        voiceQueue.playEndTime,
        (voiceQueue.lastPlayedTimes[key] or -999) + VOICE_COOLDOWN_SECONDS)
end

local PlainAudioNumber = Safe.Number

local function ClampVoicePriority(value)
    local num = PlainAudioNumber(value)
    if not num then return VOICE_PRIO_NORMAL end
    num = math.floor(num)
    if num < NDA.VOICE_PRIO_LOW then return NDA.VOICE_PRIO_LOW end
    if num > NDA.VOICE_PRIO_CRITICAL then return NDA.VOICE_PRIO_CRITICAL end
    return num
end

local function OptionalPriority(value)
    local num = PlainAudioNumber(value)
    if not num or num < 0 or num > NDA.VOICE_PRIO_CRITICAL or num % 1 ~= 0 then return nil end
    return num
end

-- Optional, versioned, dynamically queried by sibling alert addons.
-- Preserves all V1 fields and adds priority, pendingPriority, and addonKey.
function NDA:GetManagedVoiceStateV1()
    local now = PlainAudioNumber(GetTime()) or 0
    local busyUntil = math.max(PlainAudioNumber(voiceQueue.playEndTime) or 0,
        (PlainAudioNumber(voiceQueue.lastStart) or -999) + VOICE_START_INTERVAL)
    local isActive = busyUntil > now
    local activePrio = (isActive and OptionalPriority(voiceQueue.currentPriority)) or 0
    local pendingPrio = OptionalPriority(voiceQueue.pendingPriority) or 0
    return {
        apiMajor = 1,
        active = isActive,
        busyUntil = busyUntil,
        generation = voiceQueue.generation,
        priority = activePrio,
        pendingPriority = pendingPrio,
        addonKey = "dps",
    }
end

local PEER_ADDONS = {
    { globalName = "NemPetAlerts",    key = "pet",    precedence = 4, isPet = true },
    { globalName = "NemTankAlerts",   key = "tank",   precedence = 3, isPet = false },
    { globalName = "NemHealerAlerts", key = "healer", precedence = 2, isPet = false },
}
local DPS_VOICE_PRECEDENCE = 1
local PEER_PENDING_DEFER_SECONDS = 0.15
local PEER_MAX_BUSY_SECONDS = 10.0

local function ReadPeerVoiceState(peerDef, now)
    local peer = AccessibleOrNil(rawget(_G, peerDef.globalName))
    if type(peer) ~= "table" then return nil, false end
    local method = AccessibleOrNil(rawget(peer, "GetManagedVoiceStateV1"))
    if type(method) ~= "function" then
        local hasLegacyYield = peerDef.isPet and type(AccessibleOrNil(rawget(peer, "YieldManagedVoiceToDPSV1"))) == "function"
        return nil, hasLegacyYield
    end
    local ok, state = pcall(method, peer)
    if not ok then return nil, false end
    state = AccessibleOrNil(state)
    if type(state) ~= "table" or getmetatable(state) ~= nil then return nil, false end
    local major = PlainAudioNumber(rawget(state, "apiMajor"))
    local active = AccessibleOrNil(rawget(state, "active"))
    local deadline = PlainAudioNumber(rawget(state, "busyUntil"))
    local generation = PlainAudioNumber(rawget(state, "generation"))
    if major ~= 1 or type(active) ~= "boolean" or not deadline or not generation or generation % 1 ~= 0 then
        return nil, false
    end
    local clampedDeadline = math.min(deadline, now + PEER_MAX_BUSY_SECONDS)
    local res = peerReservations[peerDef.key]
    if not res or res.owner ~= peer or res.generation ~= generation then
        res = { owner = peer, generation = generation, deadline = clampedDeadline }
        peerReservations[peerDef.key] = res
        peerPendingDeferGen[peerDef.key] = nil
    end
    deadline = math.min(clampedDeadline, res.deadline)
    local priority = OptionalPriority(rawget(state, "priority"))
    local pendingPriority = OptionalPriority(rawget(state, "pendingPriority")) or 0
    return {
        active = active and deadline > now,
        deadline = deadline,
        generation = generation,
        priority = priority,
        pendingPriority = pendingPriority,
    }, false
end

local function CheckPeerVoiceAdmission(now, dpsPriority)
    local blockDeadline = nil
    local shouldYieldPet = false
    for _, peerDef in ipairs(PEER_ADDONS) do
        local state, hasLegacyYield = ReadPeerVoiceState(peerDef, now)
        if state then
            local peerWinsPending = false
            if state.pendingPriority > 0 then
                if state.pendingPriority > dpsPriority
                    or (state.pendingPriority == dpsPriority and peerDef.precedence > DPS_VOICE_PRECEDENCE) then
                    peerWinsPending = true
                end
            end
            if state.active then
                if peerDef.isPet then
                    local canPreemptPet = state.priority ~= nil
                        and state.priority < NDA.VOICE_PRIO_CRITICAL
                        and dpsPriority > state.priority
                        and not peerWinsPending
                    if canPreemptPet then
                        shouldYieldPet = true
                    else
                        if not blockDeadline or state.deadline > blockDeadline then
                            blockDeadline = state.deadline
                        end
                    end
                else
                    if not blockDeadline or state.deadline > blockDeadline then
                        blockDeadline = state.deadline
                    end
                end
            elseif peerWinsPending then
                -- Defer at most once per peer generation when the peer has no active clip,
                -- guaranteeing a bounded one-shot wake with zero polling. Keep the defer
                -- active across the window so lower-priority candidates on the same frame
                -- cannot bypass it and steal frame-0 audio.
                local entry = peerPendingDeferGen[peerDef.key]
                if not entry or entry.generation ~= state.generation then
                    local deferUntil = state.deadline > now and state.deadline or (now + PEER_PENDING_DEFER_SECONDS)
                    entry = { generation = state.generation, untilTime = deferUntil }
                    peerPendingDeferGen[peerDef.key] = entry
                    if not blockDeadline or deferUntil > blockDeadline then
                        blockDeadline = deferUntil
                    end
                elseif now < entry.untilTime then
                    if not blockDeadline or entry.untilTime > blockDeadline then
                        blockDeadline = entry.untilTime
                    end
                end
            end
        elseif hasLegacyYield then
            shouldYieldPet = true
        end
    end
    if blockDeadline then
        return false, blockDeadline, false
    end
    return true, nil, shouldYieldPet
end

local function YieldPetVoice(now, dpsPriority)
    local ok, first, second = pcall(function()
        local pet = AccessibleOrNil(_G.NemPetAlerts)
        if type(pet) ~= "table" then return "absent" end
        local method = AccessibleOrNil(pet.YieldManagedVoiceToDPSV1)
        if type(method) ~= "function" then return "absent" end
        return method(pet, dpsPriority)
    end)
    if not ok then
        NDA.petPossibleTailUntil = now + 10.0
        NDA.lastPetYieldStatus = "error"
        return
    end
    first = AccessibleOrNil(first)
    second = AccessibleOrNil(second)
    local status
    if type(first) == "boolean" then
        if type(second) == "string" and second ~= "" then
            status = second
        else
            status = first and "stopped" or "refused"
        end
    elseif type(first) == "string" then
        status = first
    end
    if status == "idle" or status == "stopped" or status == "absent" then
        NDA.lastPetYieldStatus = status
    elseif type(first) == "boolean" and first == false and type(status) == "string" then
        -- Priority-aware refusal (e.g. "protected", "higher_priority", "uninterruptible").
        NDA.petPossibleTailUntil = now + 10.0
        NDA.lastPetYieldStatus = status
    else
        -- No stop loop or indefinite veto: a native uninterruptible tail may overlap.
        NDA.petPossibleTailUntil = now + 10.0
        NDA.lastPetYieldStatus = status == "uninterruptible" and status or "error"
    end
end

function NDA:PlaySound(soundName, priority, cooldownKey, _rank, isCurrent)
    -- rank/priority describe presentation and cross-addon arbitration; neither bypasses local spacing.
    if type(soundName) ~= "string" or soundName == ""
        or soundName == "None" or soundName == "Mute" then return false end
    soundName = NormalizeSoundName(soundName)
    local db, mod = self.db, self.activeModule
    if not db or not db.enabled or self.testMode or self.runtimeDead or not mod
        or not mod.state or not mod.state.active then return false end
    if soundName:find(":", 1, true) and db.voiceEnabled == false then return false end
    local soundPath = GetSoundPath(soundName)
    if type(soundPath) ~= "string" or soundPath == "" then return false end
    local key = type(cooldownKey) == "string" and cooldownKey ~= "" and cooldownKey or soundName
    local now = GetTime()
    local deadline = SoundAdmissionDeadline(key)
    if now < deadline then return false, deadline end
    local dpsPriority = ClampVoicePriority(priority)
    local generation, wakeGeneration, state = voiceQueue.generation, audioGeneration, mod.state
    local admitted, peerDeadline, shouldYieldPet = CheckPeerVoiceAdmission(now, dpsPriority)
    if self.db ~= db or self.activeModule ~= mod or mod.state ~= state
        or not db.enabled or not state.active or self.testMode or self.runtimeDead
        or voiceQueue.generation ~= generation or audioGeneration ~= wakeGeneration
        or (soundName:find(":", 1, true) and db.voiceEnabled == false)
        or (isCurrent and not isCurrent()) then return false end
    if not admitted then return false, peerDeadline end
    if shouldYieldPet then
        -- Priority-aware cross-addon preemption after every local & peer gate.
        YieldPetVoice(now, dpsPriority)
        -- Optional sibling code is a reentrant boundary, not an admission lease.
        -- Recheck cached authority only; never re-query gameplay or call the peer twice.
        if self.db ~= db or self.activeModule ~= mod or mod.state ~= state
            or not db.enabled or not state.active or self.testMode or self.runtimeDead
            or voiceQueue.generation ~= generation or audioGeneration ~= wakeGeneration
            or (soundName:find(":", 1, true) and db.voiceEnabled == false)
            or (isCurrent and not isCurrent()) then return false end
    end
    now = GetTime()
    deadline = SoundAdmissionDeadline(key)
    if now < deadline then return false, deadline end
    local ok, willPlay, handle = pcall(PlaySoundFile, soundPath, db.soundChannel or "Master")
    if not ok or AccessibleOrNil(willPlay) ~= true then return false end
    handle = AccessibleOrNil(handle)
    if type(handle) ~= "number" or handle ~= handle or handle <= 0
        or handle == math.huge or handle % 1 ~= 0 then handle = nil end
    voiceQueue.generation = voiceQueue.generation + 1
    voiceQueue.currentHandle, voiceQueue.currentCue = handle, soundName
    voiceQueue.currentPriority = dpsPriority
    voiceQueue.stopAttempted = false
    voiceQueue.lastStart = now
    voiceQueue.lastPlayedTimes[key] = now
    -- Custom audio is not measured: this is bounded conservative ownership,
    -- never a claim that arbitrary recordings finish within this reservation.
    local bundled = soundCatalogByName[soundName]
    local duration, measured = GetVoiceClipDuration(soundPath)
    if bundled and bundled.isGeneric and soundPath == bundled.path then
        duration = bundled.duration
    elseif not bundled or not measured then
        duration = 10.0
    end
    voiceQueue.playEndTime = now + duration
    return true
end

local function ModuleAllowsAlertSound(mod, alertKey)
    if not mod or not mod.CanPlayAlertSound then return true end
    local ok, allowed = SafeCall("CanPlayAlertSound", mod.CanPlayAlertSound, mod, alertKey)
    if not ok then return false end
    if allowed == nil then return true end
    return AccessibleOrNil(allowed) == true
end

local function NotifyModuleAlertSoundPlayed(mod, alertKey)
    if not mod or not mod.OnAlertSoundPlayed then return end
    SafeCall("OnAlertSoundPlayed", mod.OnAlertSoundPlayed, mod, alertKey)
end

local function ShouldMuteSoloWorldVoice(db)
    if not db or db.muteVoiceInSoloWorld ~= true then return false end
    if type(IsInInstance) ~= "function" then return false end
    local okInst, inInstance = pcall(IsInInstance)
    if not okInst or AccessibleOrNil(inInstance) ~= false then return false end
    if type(IsInGroup) == "function" then
        local okGrp, inGroup = pcall(IsInGroup)
        if not okGrp or AccessibleOrNil(inGroup) ~= false then return false end
    end
    if type(IsInRaid) == "function" then
        local okRaid, inRaid = pcall(IsInRaid)
        if not okRaid or AccessibleOrNil(inRaid) ~= false then return false end
    end
    return true
end

function NDA:PlayAlertSound(alertKey, rank)
    local db = self.db or CORE_DEFAULTS
    if not db.enabled then return false end
    if self.testMode then return false end
    if ShouldMuteSoloWorldVoice(db) then return false end
    local now = GetTime and GetTime() or 0
    if now < (self.suppressCueUntil or 0) then return false, self.suppressCueUntil end
    if db[alertKey .. "SoundEnabled"] == false then return false end

    local soundName = db[alertKey .. "SoundName"]
    local prio = VOICE_PRIO_NORMAL

    local mod = self.activeModule
    local state = mod and mod.state
    local generation, configuredSound = audioGeneration, soundName
    local function IsCurrent()
        return self.db == db and self.activeModule == mod and mod and mod.state == state
            and (not state or state.active) and db.enabled and not self.testMode and not self.runtimeDead
            and audioGeneration == generation and GetTime() >= (self.suppressCueUntil or 0)
            and db[alertKey .. "SoundEnabled"] ~= false and db[alertKey .. "Enabled"] ~= false
            and db[alertKey .. "SoundName"] == configuredSound
    end
    if not ModuleAllowsAlertSound(mod, alertKey) then return false end
    if mod and mod.alerts then
        for _, a in ipairs(mod.alerts) do
            if a.key == alertKey then
                if not soundName then
                    soundName = a.defaultSound
                end
                prio = a.priority or prio
                break
            end
        end
    end

    if soundName then
        if not IsCurrent() then return false end
        local played, deadline = self:PlaySound(soundName, prio, alertKey, rank, IsCurrent)
        if not IsCurrent() then return false end
        if played then NotifyModuleAlertSoundPlayed(mod, alertKey) end
        return played, deadline
    end
    return false
end

function NDA:CancelAudioWake()
    CancelAudioWake()
end

local function HasEnabledAlertSound(db, alert)
    if not db or not alert or db[alert._soundEnabledKey or (alert.key .. "SoundEnabled")] == false then return false end
    local soundName = db[alert._soundNameKey or (alert.key .. "SoundName")] or alert.defaultSound
    if type(soundName) ~= "string" then return false end
    soundName = NormalizeSoundName(soundName)
    return soundName ~= "" and soundName ~= "None" and soundName ~= "Mute"
end
NDA.HasEnabledAlertSound = HasEnabledAlertSound

local ttsDisplayCache = {}

local function SoundDisplayName(soundName)
    if not soundName or soundName == "" then return L[soundName or ""] end
    local cached = ttsDisplayCache[soundName]
    if cached then return cached end
    local map = TTS_DISPLAY[soundName]
    if map then
        local className = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[map.class]
        local displayName
        if map.spellID and C_Spell and C_Spell.GetSpellInfo then
            local ok, info = pcall(C_Spell.GetSpellInfo, map.spellID)
            if ok and not issecretvalue(info) and type(info) == "table" then
                local candidate = info.name
                if not issecretvalue(candidate) and type(candidate) == "string" and candidate ~= "" then
                    displayName = candidate
                end
            end
        elseif map.fallback then
            displayName = L[map.fallback]
        end
        if className and displayName then
            local built = className .. ": " .. displayName
            ttsDisplayCache[soundName] = built
            return built
        end
    end
    return L[soundName]
end
NDA.SoundDisplayName = SoundDisplayName

local function FormatPeerVoiceSummary(now)
    local parts = {}
    for _, peerDef in ipairs(PEER_ADDONS) do
        local state = ReadPeerVoiceState(peerDef, now)
        if state then
            parts[#parts + 1] = string.format("%s:%s/p%d/q%d",
                peerDef.key, state.active and "busy" or "idle",
                state.priority or 0, state.pendingPriority or 0)
        end
    end
    return #parts > 0 and table.concat(parts, ",") or "none"
end
NDA.FormatPeerVoiceSummary = FormatPeerVoiceSummary

local function CompareSoundCandidates(left, right)
    if left.priority == right.priority then return left.order < right.order end
    return left.priority > right.priority
end

function NDA:DispatchAlertVoices(soundCandidates, presentation, mod, db, moduleState, alertWasActive)
    if not soundCandidates or #soundCandidates == 0 or self.testMode then return end
    table.sort(soundCandidates, CompareSoundCandidates)
    voiceQueue.pendingPriority = ClampVoicePriority(soundCandidates[1].priority)
    -- A higher-priority cue can be locally throttled or otherwise fail to
    -- dispatch. Let the next newly-rising audible alert use the slot rather
    -- than latching every candidate silent for the rest of this rise.
    local highestDeferred = 0
    for _, candidate in ipairs(soundCandidates) do
        local played, deadline = self:PlayAlertSound(candidate.alert.key, candidate.rank)
        -- A reentrant peer/module callback may have resolved/replaced this batch.
        if not self:IsPresentationCurrent(presentation, mod, db, moduleState) then return end
        if played then
            alertWasActive[candidate.alert.key] = true
        elseif deadline then
            local prio = ClampVoicePriority(candidate.priority)
            if prio > highestDeferred then highestDeferred = prio end
            ScheduleAudioWake(deadline)
        end
    end
    voiceQueue.pendingPriority = audioWakeAt and highestDeferred or 0
end
