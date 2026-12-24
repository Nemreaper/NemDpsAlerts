-- Nem: DPS Alerts (NemRotationEngine.lua)
-- Shared Patch 12.1-safe rotational alert engine.

local _, ns = ...
local NDA = ns.NDA
if not NDA then return end

local issecretvalue = issecretvalue or function() return false end
local canaccessvalue = canaccessvalue or function() return true end
local SAFE_POWER_TYPES = { [4] = true, [5] = true, [7] = true, [9] = true, [12] = true, [16] = true, [19] = true }
local CAP_BUFFER_POWER_TYPES = { [4] = true, [7] = true, [9] = true, [12] = true, [19] = true }

local function IsAccessible(value)
    if issecretvalue(value) or value == nil then return false end
    local ok, accessible = pcall(canaccessvalue, value)
    return ok and not issecretvalue(accessible) and accessible == true
end

local function ActiveLogger()
    local logger = NDA.Diag
    if not logger or type(logger.Log) ~= "function" or type(logger.IsActive) ~= "function" then return nil end
    local ok, active = pcall(logger.IsActive, logger)
    return ok and active == true and logger or nil
end

local function SafeNumber(value)
    if not IsAccessible(value) or type(value) ~= "number" then return nil end
    if value ~= value or value == math.huge or value == -math.huge then return nil end
    return value
end

local function IndexField(tbl, key)
    return tbl[key]
end

local function ReadField(value, key)
    if not IsAccessible(value) then return nil end
    local ok, field = pcall(IndexField, value, key)
    if not ok or not IsAccessible(field) then return nil end
    return field
end

local function ReadDuration(value)
    local number = SafeNumber(value)
    if number ~= nil then return number end
    if not IsAccessible(value) then return nil end

    local getter = ReadField(value, "GetTotalDuration")
    if type(getter) == "function" then
        local ok, duration = pcall(getter, value)
        if ok then return SafeNumber(duration) end
    end
    return nil
end

local function SafeBoolean(value)
    if not IsAccessible(value) or type(value) ~= "boolean" then return nil end
    return value
end

local function ReadSpellInfo(method, spellID)
    if not C_Spell or type(C_Spell[method]) ~= "function" then return nil end
    local ok, info = pcall(C_Spell[method], spellID)
    if not ok or not IsAccessible(info) then return nil end
    return info
end

-- Read fields independently. A secrecy predicate describes potentially secret
-- fields and must not discard the readable capacity/activity channels.
local function ReadCooldown(spellID, cooldownEvent, out)
    local info = ReadSpellInfo("GetSpellCooldown", spellID)
    local onGCD
    if cooldownEvent == true then onGCD = SafeBoolean(ReadField(info, "isOnGCD")) end
    local result = out or {}
    result.start = SafeNumber(ReadField(info, "startTime"))
    result.duration = ReadDuration(ReadField(info, "duration"))
    result.active = SafeBoolean(ReadField(info, "isActive"))
    result.enabled = SafeBoolean(ReadField(info, "isEnabled"))
    result.onGCD = onGCD
    result.current = nil
    result.maximum = nil
    return result
end

local function ReadCharges(spellID, out)
    local info = ReadSpellInfo("GetSpellCharges", spellID)
    local rawCurrent = ReadField(info, "currentCharges")
    local current = SafeNumber(rawCurrent)
    local result = out or {}
    result.current = current
    result.malformedCurrent = rawCurrent ~= nil and current == nil
    result.maximum = SafeNumber(ReadField(info, "maxCharges"))
    result.start = SafeNumber(ReadField(info, "cooldownStartTime"))
    result.duration = ReadDuration(ReadField(info, "cooldownDuration"))
    result.active = SafeBoolean(ReadField(info, "isActive"))
    return result
end

local function IsKnownSpell(spellID)
    if C_SpellBook and C_SpellBook.IsSpellKnownOrInSpellBook then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
        local ok, known = pcall(C_SpellBook.IsSpellKnownOrInSpellBook, spellID, bank, true)
        if ok then return SafeBoolean(known) end
    end
    if IsPlayerSpell then
        local ok, known = pcall(IsPlayerSpell, spellID)
        if ok then return SafeBoolean(known) end
    end
    return nil
end

local function AnyKnownSpell(spellIDs)
    local sawFalse = false
    local sawUnreadable = false
    for _, spellID in ipairs(spellIDs) do
        local known = IsKnownSpell(spellID)
        if known == true then return true end
        if known == false then sawFalse = true end
        if known == nil then sawUnreadable = true end
    end
    if sawFalse and not sawUnreadable then return false end
    return nil
end

local EMPTY_TABLE = {}
local obsSeen = {}
local obsFamily = {}
local obsSuppressed = {}
local obsIds = {}

local function WipeTable(t)
    for k in pairs(t) do t[k] = nil end
    return t
end

-- Availability and read identity are different claims. A distinct knownSpellIDs
-- prerequisite still gates the alert; it is never substituted as a cooldown ID.
-- Resolve only documented family overrides, deduplicate shared identities, and
-- require every remaining known member (not an any-ready OR).
local function ObservedSpellIDs(spellIDs, chargePhaseSpellIDs, suppressedOverrideSpellIDs,
    prebuiltFamily, prebuiltSuppressed, outIds)
    local ids = WipeTable(outIds or obsIds)
    local seen = WipeTable(obsSeen)
    local family = prebuiltFamily
    if not family then
        family = WipeTable(obsFamily)
        for i = 1, #spellIDs do family[spellIDs[i]] = true end
        -- Explicit shared-charge phases extend only the resolution domain. They
        -- neither grant availability nor OR together independent ready samples.
        if chargePhaseSpellIDs then
            for i = 1, #chargePhaseSpellIDs do family[chargePhaseSpellIDs[i]] = true end
        end
    end
    local suppressedSet = prebuiltSuppressed
    if not suppressedSet and suppressedOverrideSpellIDs then
        suppressedSet = WipeTable(obsSuppressed)
        for i = 1, #suppressedOverrideSpellIDs do suppressedSet[suppressedOverrideSpellIDs[i]] = true end
    end
    local unknown, suppressed = false, false
    local getOverride = C_Spell and type(C_Spell.GetOverrideSpell) == "function" and C_Spell.GetOverrideSpell or nil
    for i = 1, #spellIDs do
        local id = spellIDs[i]
        local known = IsKnownSpell(id)
        if known == nil then unknown = true end
        if known == true then
            local resolved = id
            if getOverride then
                local ok, override = pcall(getOverride, id)
                override = ok and SafeNumber(override) or nil
                if override and suppressedSet and suppressedSet[override] then
                    suppressed = true
                    resolved = nil
                elseif not override or override <= 0 or override % 1 ~= 0 or not family[override] then
                    unknown = true
                    resolved = nil
                else
                    resolved = override
                end
            end
            if resolved and not seen[resolved] then
                ids[#ids + 1], seen[resolved] = resolved, true
            end
        end
    end
    if suppressed and #ids == 0 and not unknown then
        return ids, false, true
    end
    return ids, unknown or #ids == 0, false
end

local function IsSpellUsableSafe(spellID)
    if not spellID or not C_Spell or not C_Spell.IsSpellUsable then return nil end
    local ok, usable = pcall(C_Spell.IsSpellUsable, spellID)
    if not ok then return nil end
    return SafeBoolean(usable)
end

local function ReadOverrideActive(alert)
    if not C_Spell or type(C_Spell.GetOverrideSpell) ~= "function" then return nil end
    local ok, override = pcall(C_Spell.GetOverrideSpell, alert.overrideBaseSpellID)
    override = ok and SafeNumber(override) or nil
    if not override or override <= 0 or override % 1 ~= 0 then return nil end
    for _, id in ipairs(alert.spellIDs) do
        if override == id then
            if alert.usable then
                local usable = IsSpellUsableSafe(override)
                return usable
            end
            return true
        end
    end
    return false
end

-- A "usable" check against a replacement family must test whichever member the
-- player actually has. Testing only spellIDs[1] silently kills the alert for
-- every build that took the replacement -- e.g. both Warrior Execute alerts for
-- any Massacre build, whose spellbook holds 281000/280735 and never 163201/5308.
local function AnyUsableSpell(spellIDs)
    if type(spellIDs) ~= "table" then return nil end
    local sawFalse, sawUnknown = false, false
    local resolved, identityUnknown = ObservedSpellIDs(spellIDs)
    for i = 1, #resolved do
        local usable = IsSpellUsableSafe(resolved[i])
        if usable == true then return true end
        if usable == false then sawFalse = true end
        if usable == nil then sawUnknown = true end
    end
    if sawFalse and not sawUnknown and not identityUnknown then return false end
    return nil
end

local function UsableForAlert(alert)
    if alert.usableSpellID then return IsSpellUsableSafe(alert.usableSpellID) end
    return AnyUsableSpell(alert.spellIDs)
end

local function ReadPlayerPower(powerType)
    local isMaelstrom = powerType == 11
    if (not SAFE_POWER_TYPES[powerType] and not isMaelstrom)
       or not UnitPower or not UnitPowerMax then return nil, nil end

    -- Maelstrom may be contextually secret. It needs the complete runtime
    -- classification and both secrecy predicates before any resource read.
    if isMaelstrom and (type(C_Secrets) ~= "table"
       or type(C_Secrets.GetPowerTypeSecrecy) ~= "function"
       or type(C_Secrets.ShouldUnitPowerBeSecret) ~= "function"
       or type(C_Secrets.ShouldUnitPowerMaxBeSecret) ~= "function"
       or type(Enum) ~= "table" or type(Enum.SecrecyLevel) ~= "table"
       or Enum.SecrecyLevel.NeverSecret == nil
       or Enum.SecrecyLevel.ContextuallySecret == nil) then return nil, nil end

    -- Existing resource types retain their NeverSecret classification gate.
    if C_Secrets and C_Secrets.GetPowerTypeSecrecy
       and Enum and Enum.SecrecyLevel and Enum.SecrecyLevel.NeverSecret ~= nil then
        local ok, secrecy = pcall(C_Secrets.GetPowerTypeSecrecy, powerType)
        if not ok or not IsAccessible(secrecy)
           or (secrecy ~= Enum.SecrecyLevel.NeverSecret
               and (not isMaelstrom or secrecy ~= Enum.SecrecyLevel.ContextuallySecret)) then return nil, nil end
    end
    if C_Secrets and C_Secrets.ShouldUnitPowerBeSecret then
        local ok, secret = pcall(C_Secrets.ShouldUnitPowerBeSecret, "player", powerType)
        if not ok or SafeBoolean(secret) ~= false then return nil, nil end
    end
    if C_Secrets and C_Secrets.ShouldUnitPowerMaxBeSecret then
        local ok, secret = pcall(C_Secrets.ShouldUnitPowerMaxBeSecret, "player", powerType)
        if not ok or SafeBoolean(secret) ~= false then return nil, nil end
    end

    local okCurrent, current = pcall(UnitPower, "player", powerType)
    local okMaximum, maximum = pcall(UnitPowerMax, "player", powerType)
    if not okCurrent or not okMaximum then return nil, nil end
    current, maximum = SafeNumber(current), SafeNumber(maximum)
    if current == nil or maximum == nil or maximum <= 0 then return nil, nil end
    return current, maximum
end

NDA.ReadPlayerPower = ReadPlayerPower
NDA.IsKnownSpell = IsKnownSpell

-------------------------------------------------------------------------------
-- Cooldown and charge ledger
-------------------------------------------------------------------------------
local CT = {}
NDA.CooldownTracker = CT

local WAKE_EPSILON = 0.02
local AMBIGUOUS_COOLDOWN_MAX = 2.0
local MAX_TRACKED_DURATION = 60.0
-- 17 alerts are configured at exactly 60.0. A strict > comparison leaves them
-- zero margin against float noise in a live duration read; a single 60.0000001
-- would permanently suppress that tracker. Compare with a small tolerance.
local DURATION_EPSILON = 0.05

CT.activeSet = nil
CT.wakeAt = nil
CT.wakeGeneration = 0

local function InvalidateWake()
    CT.wakeGeneration = CT.wakeGeneration + 1
    CT.wakeAt = nil
end

function CT:Reschedule(set)
    if not set or set ~= self.activeSet then return end
    local now, earliest = GetTime(), nil
    for _, tracker in pairs(set.trackers) do
        local expiry = tracker.readyAt
        -- Deferred presentation can run before the due timer in the same frame.
        -- Do not cancel its one authorized resample merely because time elapsed.
        if self.wakeAt and expiry == self.wakeAt and expiry <= now then return end
        if tracker.available and expiry and expiry > now and (not earliest or expiry < earliest) then
            earliest = expiry
        end
    end
    if earliest == self.wakeAt then return end
    InvalidateWake()
    CT.wakeAt = earliest
    if not earliest then return end
    local generation = CT.wakeGeneration
    C_Timer.After(earliest - now + WAKE_EPSILON, function()
        if CT.activeSet ~= set or CT.wakeGeneration ~= generation then return end
        CT.wakeAt = nil
        -- Only due observations get one fresh read. Presentation and audio
        -- wakes never discover gameplay; an unreadable expiry cannot poll.
        for _, tracker in pairs(set.trackers) do
            if tracker.readyAt and tracker.readyAt > 0 and tracker.readyAt <= GetTime() then
                CT:Seed(tracker)
            end
        end
        CT:Reschedule(set)
        if NDA.ScheduleEvaluate then NDA:ScheduleEvaluate() end
    end)
end

function CT:CreateSet(alerts)
    local set = { trackers = {}, castMap = {}, castTrackers = {} }
    for _, alert in ipairs(alerts) do
        if alert.type == "cooldown" or alert.type == "charge-cap" then
            local castIDs = alert.castSpellIDs or alert.spellIDs
            local familySet = {}
            for i = 1, #alert.spellIDs do familySet[alert.spellIDs[i]] = true end
            if alert.chargePhaseSpellIDs then
                for i = 1, #alert.chargePhaseSpellIDs do familySet[alert.chargePhaseSpellIDs[i]] = true end
            end
            local suppressedSet
            if alert.suppressedOverrideSpellIDs then
                suppressedSet = {}
                for i = 1, #alert.suppressedOverrideSpellIDs do
                    suppressedSet[alert.suppressedOverrideSpellIDs[i]] = true
                end
            end
            local tracker = {
                key = alert.key, mode = alert.type == "charge-cap" and "charge-cap" or "spell-ready",
                spellIDs = alert.spellIDs, castSpellIDs = castIDs, baseDuration = alert.cooldown or alert.recharge,
                chargePhaseSpellIDs = alert.chargePhaseSpellIDs,
                suppressedOverrideSpellIDs = alert.suppressedOverrideSpellIDs,
                _familySet = familySet,
                _suppressedSet = suppressedSet,
                _resolvedBuf = {},
                _proofA = {}, _proofB = {},
                _cdSamplesA = {}, _cdSamplesB = {},
                _cdPoolA = {}, _cdPoolB = {},
                _chSamplesA = {}, _chSamplesB = {},
                _chPoolA = {}, _chPoolB = {},
                readyAt = 0, available = false, known = false, set = set,
            }
            set.trackers[alert.key] = tracker
            local seenCast = {}
            for _, spellID in ipairs(castIDs) do
                if not seenCast[spellID] then
                    seenCast[spellID] = true
                    if set.castMap[spellID] == nil then set.castMap[spellID] = tracker end
                    local list = set.castTrackers[spellID]
                    if not list then
                        list = {}
                        set.castTrackers[spellID] = list
                    end
                    list[#list + 1] = tracker
                end
            end
        end
    end
    return set
end

function CT:ActivateSet(set)
    InvalidateWake()
    self.activeSet = set
    self:Reschedule(set)
end

function CT:DeactivateSet(set)
    if self.activeSet ~= set then return end
    self.activeSet = nil
    InvalidateWake()
end

function CT:InvalidateSet(set)
    if not set then return end
    for _, tracker in pairs(set.trackers) do
        tracker.known, tracker.ready, tracker.readyAt = false, nil, 0
        tracker.currentCharges, tracker.maxCharges = nil, nil
        tracker.chargeSamples, tracker.cooldownSamples = nil, nil
        tracker.readyProof, tracker.resolvedSpellIDs = nil, nil
        tracker.awaitCooldown = nil
    end
    if self.activeSet == set then InvalidateWake() end
end

function CT:SetAvailable(tracker, available)
    if not tracker then return end
    tracker.available = available
    if available ~= true then
        tracker.known, tracker.ready, tracker.readyAt = false, nil, 0
        tracker.chargeSamples, tracker.cooldownSamples = nil, nil
        tracker.readyProof, tracker.resolvedSpellIDs = nil, nil
        tracker.awaitCooldown = nil
    end
end

local function SampleReady(tracker, info, spellID)
    local duration = info.duration
    if duration and duration > MAX_TRACKED_DURATION + DURATION_EPSILON then return nil end
    if tracker.mode == "charge-cap" and info.maximum ~= 1 then
        local maximum, current = info.maximum, info.current
        if not maximum or maximum < 1 or maximum % 1 ~= 0 or info.malformedCurrent then return nil end
        if current ~= nil then
            if current < 0 or current > maximum or current % 1 ~= 0 then return nil end
            return current >= maximum
        end
        -- Recharge activity distinguishes cap only with a freshly readable
        -- multi-charge capacity. Nil charge records never establish one charge.
        if maximum > 1 and info.active ~= nil then return not info.active end
        return nil
    end
    if info.enabled == false then return false end
    if info.enabled ~= true then return nil end
    if info.onGCD == true then
        -- An event-qualified GCD proves only the GCD is limiting this spell,
        -- unless a cast just armed the tracker and has not yet observed a
        -- non-GCD sample. Running deadlines are retained separately by Seed.
        if tracker.readyProof and tracker.readyProof[spellID] == true then return true end
        if tracker.awaitCooldown then return nil end
        return true
    end
    if info.start == 0 and duration == 0 then return true end
    if info.start and info.start > 0 and duration and duration > 0
       and (duration > AMBIGUOUS_COOLDOWN_MAX or info.onGCD == false) then
        return info.start + duration <= GetTime()
    end
    if info.active == false then return true end
    -- A short/opaque active cooldown may be only the GCD. Preserve the edge
    -- through that uncertainty. The client qualifies isOnGCD for this event
    -- only, so the core evaluates it synchronously, never in a delayed read.
    if info.onGCD == false and info.active == true then return false end
    return nil
end

local function ReadBooleanCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if not ok then return nil end
    return SafeBoolean(value)
end

local function ReadPlayerDead()
    return ReadBooleanCall(UnitIsDeadOrGhost, "player")
end

local function ReadLivingPet()
    local exists = ReadBooleanCall(UnitExists, "pet")
    if exists == false then return false end
    if exists ~= true then return nil end
    local dead = ReadBooleanCall(UnitIsDead, "pet")
    if dead == true then return false end
    if dead ~= false then return nil end
    return true
end
NDA.ReadLivingPet = ReadLivingPet

function ns._ReadIsInBattle(t)
    return t.IsInBattle
end

local function ReadPetBattleSuppression()
    local petBattles = rawget(_G, "C_PetBattles")
    if type(petBattles) ~= "table" then return false end
    local okFn, isInBattle = pcall(ns._ReadIsInBattle, petBattles)
    if not okFn then return nil end
    if isInBattle == nil then return false end
    if type(isInBattle) ~= "function" then return nil end
    return ReadBooleanCall(isInBattle)
end

local function ReadVehicleOrOverrideSuppression()
    local sawUnknown = false
    if type(UnitHasVehicleUI) == "function" then
        local hasVehicle = ReadBooleanCall(UnitHasVehicleUI, "player")
        if hasVehicle == true then return true end
        if hasVehicle == nil then sawUnknown = true end
    end
    if type(C_ActionBar) == "table" and type(C_ActionBar.HasOverrideActionBar) == "function" then
        local hasOverride = ReadBooleanCall(C_ActionBar.HasOverrideActionBar)
        if hasOverride == true then return true end
        if hasOverride == nil then sawUnknown = true end
    end
    local inPetBattle = ReadPetBattleSuppression()
    if inPetBattle == true then return true end
    if inPetBattle == nil then sawUnknown = true end
    if NDA.inPetBattle == true then return true end
    if sawUnknown then return nil end
    return false
end

local function ReadOOCTravelSuppression()
    local sawUnknown = false
    if type(IsMounted) == "function" then
        local mounted = ReadBooleanCall(IsMounted)
        if mounted == true then return true end
        if mounted == nil then sawUnknown = true end
    end
    if type(UnitOnTaxi) == "function" then
        local onTaxi = ReadBooleanCall(UnitOnTaxi, "player")
        if onTaxi == true then return true end
        if onTaxi == nil then sawUnknown = true end
    end
    if sawUnknown then return nil end
    return false
end

local function ReadTownSuppression()
    if type(IsResting) ~= "function" then return false end
    return ReadBooleanCall(IsResting)
end

local function EnsureTrackerBuffers(tracker)
    if not tracker._proofA then
        tracker._resolvedBuf = {}
        tracker._proofA, tracker._proofB = {}, {}
        tracker._cdSamplesA, tracker._cdSamplesB = {}, {}
        tracker._cdPoolA, tracker._cdPoolB = {}, {}
        tracker._chSamplesA, tracker._chSamplesB = {}, {}
        tracker._chPoolA, tracker._chPoolB = {}, {}
    end
end

local function CopyCooldownEntry(dst, src)
    if src then
        dst.start = src.start
        dst.duration = src.duration
        dst.active = src.active
        dst.enabled = src.enabled
        dst.onGCD = src.onGCD
        dst.current = src.current
        dst.maximum = src.maximum
    else
        dst.start = nil
        dst.duration = nil
        dst.active = nil
        dst.enabled = nil
        dst.onGCD = nil
        dst.current = nil
        dst.maximum = nil
    end
    return dst
end

local function PoolEntry(pool, spellID)
    local entry = pool[spellID]
    if not entry then
        entry = {}
        pool[spellID] = entry
    end
    return entry
end

function CT:Seed(tracker, cooldownEvent, cooldownOnly, chargeEvent, arming)
    if not tracker or tracker.available ~= true then return false end
    EnsureTrackerBuffers(tracker)
    local ready, chosen, expiry
    local spellIDs, unknown, suppressedOverride = ObservedSpellIDs(
        tracker.spellIDs, tracker.chargePhaseSpellIDs, tracker.suppressedOverrideSpellIDs,
        tracker._familySet, tracker._suppressedSet, tracker._resolvedBuf)
    if suppressedOverride then
        tracker.ready = false
        tracker.known = true
        tracker.awaitCooldown = nil
        tracker.resolvedSpellIDs = spellIDs
        return true
    end
    local useB = (tracker.readyProof == tracker._proofA)
    local readyProof = WipeTable(useB and tracker._proofB or tracker._proofA)
    local cooldownSamples = WipeTable(useB and tracker._cdSamplesB or tracker._cdSamplesA)
    local cdPool = useB and tracker._cdPoolB or tracker._cdPoolA
    local previousCharges = tracker.chargeSamples
    cooldownOnly = cooldownOnly or cooldownEvent == true
    local nextChargeSamples, chPool
    if tracker.mode == "charge-cap" and not cooldownOnly then
        local useChB = (previousCharges == tracker._chSamplesA)
        nextChargeSamples = WipeTable(useChB and tracker._chSamplesB or tracker._chSamplesA)
        chPool = useChB and tracker._chPoolB or tracker._chPoolA
    end
    local now = GetTime()
    local clearAwait = false
    for i = 1, #spellIDs do
        local spellID = spellIDs[i]
        local info, retainedCooldown, provenReady
        local cdEntry
        if tracker.mode == "charge-cap" then
            if cooldownOnly then
                info = previousCharges and previousCharges[spellID] or EMPTY_TABLE
            else
                info = ReadCharges(spellID, PoolEntry(chPool, spellID))
                nextChargeSamples[spellID] = info
            end
        else
            cdEntry = PoolEntry(cdPool, spellID)
            info = ReadCooldown(spellID, cooldownEvent, cdEntry)
        end
        if tracker.mode == "charge-cap" and info.maximum == 1 then
            local previous = previousCharges and previousCharges[spellID]
            local prevCooldown = tracker.cooldownSamples and tracker.cooldownSamples[spellID]
            cdEntry = PoolEntry(cdPool, spellID)
            -- Reconfirming the same capacity/identity is not a cooldown source.
            -- Keep even UNKNOWN/negative samples until their own event or wake.
            retainedCooldown = chargeEvent and previous and previous.maximum == 1
            local cooldown
            if retainedCooldown then
                cooldown = CopyCooldownEntry(cdEntry, prevCooldown)
            else
                cooldown = ReadCooldown(spellID, cooldownEvent, cdEntry)
            end
            cooldown.current, cooldown.maximum = info.current, info.maximum
            cooldownSamples[spellID] = cooldown
            info = cooldown
        end
        if tracker.mode == "spell-ready" or info.maximum == 1 then
            local previous = tracker.cooldownSamples and tracker.cooldownSamples[spellID]
            local hasProvenRunning = tracker.readyProof and tracker.readyProof[spellID] == false
                and previous and previous.start and previous.start > 0
                and previous.duration and previous.duration > 0
                and tracker.readyAt and tracker.readyAt > 0
            -- A qualified GCD replaces the API tuple, not an independently
            -- observed ability deadline. Retain negative proof while the proven
            -- deadline is still ahead and within the GCD, and recover readiness
            -- once it has elapsed or a reset dropped the longer cooldown.
            if info.onGCD == true and info.enabled == true
                and (not info.duration or info.duration <= MAX_TRACKED_DURATION + DURATION_EPSILON)
                and hasProvenRunning then
                local deadline = previous.start + previous.duration
                local gcdEnd = info.start and info.duration and (info.start + info.duration)
                if deadline <= now or (gcdEnd and deadline > gcdEnd + DURATION_EPSILON) then
                    provenReady = true
                else
                    info = CopyCooldownEntry(cdEntry, previous)
                    retainedCooldown = true
                end
            elseif not arming and info.onGCD == nil and info.enabled == true and info.active == true
                and info.start and info.start > 0
                and info.duration and info.duration > 0
                and info.duration <= AMBIGUOUS_COOLDOWN_MAX
                and hasProvenRunning
                and previous.start + previous.duration <= now then
                -- Wake or non-event read during an overlapping unrelated GCD
                -- after a proven non-GCD cooldown deadline has elapsed.
                provenReady = true
            end
            cooldownSamples[spellID] = info
        end
        -- Retain freshly readable capacity even when readiness is UNKNOWN;
        -- max-one must continue listening to its cooldown observation channel.
        if not chosen then chosen = info end
        local sample
        if provenReady then
            sample = true
        elseif retainedCooldown then
            sample = tracker.readyProof and tracker.readyProof[spellID]
        else
            sample = SampleReady(tracker, info, spellID)
        end
        if sample ~= nil and info.onGCD ~= true then
            clearAwait = true
        end
        if sample == nil and not arming and cooldownEvent ~= true and info.onGCD == nil
            and info.enabled == true and info.active == true
            and tracker.readyProof and tracker.readyProof[spellID] == true then
            readyProof[spellID] = true -- keep the proof; published ready stays nil
        else
            readyProof[spellID] = sample
        end
        if sample == nil then unknown = true end
        if sample == false then
            ready, chosen = false, info
        elseif sample == true and ready ~= false then
            ready, chosen = true, info
        end
    end
    if ready == true and unknown then ready = nil end
    if clearAwait and ready ~= nil then tracker.awaitCooldown = nil end
    if nextChargeSamples then tracker.chargeSamples = nextChargeSamples end
    tracker.readyProof, tracker.resolvedSpellIDs = readyProof, spellIDs
    tracker.cooldownSamples = cooldownSamples
    if chosen then
        tracker.duration, tracker.observedDuration = chosen.duration, chosen.duration
        tracker.currentCharges, tracker.maxCharges = chosen.current, chosen.maximum
        local start, duration = chosen.start, chosen.duration
        if ready == false and chosen.enabled ~= false and start and start > 0 and duration and duration > 0 then
            expiry = start + duration
        end
    else
        tracker.currentCharges, tracker.maxCharges = nil, nil
        tracker.duration, tracker.observedDuration = nil, nil
    end
    local changed = tracker.ready ~= ready or tracker.readyAt ~= (expiry or 0)
    tracker.ready, tracker.known, tracker.readyAt = ready, ready ~= nil, expiry or 0
    if changed then
        local logger = ActiveLogger()
        if logger then logger:Log("cd", "READ %s ready=%s charges=%s/%s", tostring(tracker.key),
            tostring(ready), tostring(tracker.currentCharges), tostring(tracker.maxCharges)) end
    end
    return tracker.known
end

function CT:SeedSet(set)
    if not set then return false end
    local seeded = false
    for _, tracker in pairs(set.trackers) do
        if self:Seed(tracker) then seeded = true end
    end
    self:Reschedule(set)
    return seeded
end

function CT:RefreshCharges(tracker)
    if not tracker or tracker.mode ~= "charge-cap" then return false end
    local result = self:Seed(tracker, false, false, true)
    self:Reschedule(tracker.set)
    return result
end

function CT:RefreshCooldown(tracker)
    if not tracker or tracker.mode ~= "spell-ready" then return false end
    local result = self:Seed(tracker)
    self:Reschedule(tracker.set)
    return result
end

local function EventNumber(value)
    if issecretvalue(value) then return nil, false end
    if value == nil then return nil, true end
    local number = SafeNumber(value)
    if not number or number < 0 or number % 1 ~= 0 then return nil, false end
    return number, true
end

-- SpellConstantsDocumentation.lua, exact client 12.1.0.69814.
local GLOBAL_RECOVERY_CATEGORY = 133

local function CooldownScope(tracker, spellID, baseSpellID, category, recovery)
    local spell, spellKnown = EventNumber(spellID)
    local base, baseKnown = EventNumber(baseSpellID)
    local cat, categoryKnown = EventNumber(category)
    local rec, recoveryKnown = EventNumber(recovery)
    if (spellKnown and spell == nil) or rec == GLOBAL_RECOVERY_CATEGORY then return true, true end
    -- Match authored base/family IDs and the last resolved observation identity.
    local ids = tracker.spellIDs
    for i = 1, #ids do
        local id = ids[i]
        if id == spell or id == base then return true, true end
    end
    local resolved = tracker.resolvedSpellIDs
    if resolved then
        for i = 1, #resolved do
            local id = resolved[i]
            if id == spell or id == base then return true, true end
        end
    end
    local phases = tracker.chargePhaseSpellIDs
    if phases then
        for i = 1, #phases do
            local id = phases[i]
            if id == spell or id == base then return true, true end
        end
    end
    local casts = tracker.castSpellIDs
    if casts then
        for i = 1, #casts do
            local id = casts[i]
            if id == spell or id == base then return true, false end
        end
    end
    if not (spellKnown and baseKnown and categoryKnown and recoveryKnown)
        or (cat and cat ~= 0) or (rec and rec ~= 0) then return true, false end
    return false, false
end

local function TrackerHasSpellID(tracker, spellID)
    local ids = tracker and tracker.spellIDs
    if not ids then return false end
    for i = 1, #ids do
        if ids[i] == spellID then return true end
    end
    return false
end

local function CastMapsToTracker(set, castID, tracker)
    local list = set.castTrackers and set.castTrackers[castID]
    if list then
        for _, mapped in ipairs(list) do
            if mapped == tracker then return true end
        end
        return false
    end
    return set.castMap and set.castMap[castID] == tracker
end

-- A caught callback is not an observation. Retire only the source channel it
-- could have updated, without reading gameplay or manufacturing a false edge.
function CT:InvalidateEvent(set, event, arg1, arg2, arg3, ...)
    if not set then return end
    local castID
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not IsAccessible(arg1) or arg1 ~= "player" then return end
        castID = SafeNumber(arg3)
    end
    for _, tracker in pairs(set.trackers) do
        local affected = false
        if event == "SPELL_UPDATE_COOLDOWN" then
            affected = (tracker.mode == "spell-ready" or tracker.maxCharges == 1)
                and CooldownScope(tracker, arg1, arg2, arg3, ...)
        elseif event == "SPELL_UPDATE_CHARGES" then
            affected = tracker.mode == "charge-cap"
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            affected = castID == nil or CastMapsToTracker(set, castID, tracker)
        elseif event == "COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED" then
            local base = SafeNumber(arg1)
            affected = base == nil or TrackerHasSpellID(tracker, base)
        elseif event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST"
            or event == "PLAYER_REGEN_ENABLED" or event == "TRAIT_CONFIG_UPDATED"
            or event == "PLAYER_TALENT_UPDATE" or event == "SPELLS_CHANGED" then
            affected = true
        end
        if affected then
            tracker.known, tracker.ready, tracker.readyAt = false, nil, 0
            tracker.readyProof, tracker.cooldownSamples = nil, nil
            -- A failed cooldown update must not consume the independently owned
            -- live charge capacity; a later cooldown event still needs that lane.
            if event ~= "SPELL_UPDATE_COOLDOWN" then
                tracker.currentCharges, tracker.maxCharges = nil, nil
                tracker.chargeSamples, tracker.cooldownSamples = nil, nil
                tracker.resolvedSpellIDs = nil
                tracker.awaitCooldown = nil
            end
        end
    end
    self:Reschedule(set)
end

function CT:RefreshSet(set, channel, ...)
    if not set then return end
    for _, tracker in pairs(set.trackers) do
        if not channel or (channel == "charges" and tracker.mode == "charge-cap")
            or (channel == "cooldown" and (tracker.mode == "spell-ready" or tracker.maxCharges == 1)) then
            if channel == "cooldown" then
                local selected, qualified = CooldownScope(tracker, ...)
                if selected then self:Seed(tracker, qualified, true) end
            else
                self:Seed(tracker, false, false, channel == "charges")
            end
        end
    end
    self:Reschedule(set)
end

function CT:RefreshOverride(set, baseSpellID)
    if not set then return false end
    local base = SafeNumber(baseSpellID)
    if not base or base <= 0 or base % 1 ~= 0 then return false end
    local matched = false
    for _, tracker in pairs(set.trackers) do
        if TrackerHasSpellID(tracker, base) then
            self:Seed(tracker)
            matched = true
        end
    end
    if matched then self:Reschedule(set) end
    return matched
end

function CT:Arm(tracker)
    -- Cast/charge event order and instant refunds must both resolve from the
    -- current sample. Never decrement or substitute a reconstructed duration.
    if not tracker then return false end
    tracker.awaitCooldown = true
    local result = self:Seed(tracker, false, false, false, true)
    self:Reschedule(tracker.set)
    return result
end

function CT:IsReady(tracker)
    if not tracker or tracker.available ~= true then return nil end
    return tracker.ready
end

-------------------------------------------------------------------------------
-- Spec factory
-------------------------------------------------------------------------------
local MODULE_EVENTS = {
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "PLAYER_DEAD",
    "PLAYER_ALIVE",
    "PLAYER_UNGHOST",
    "UNIT_ENTERED_VEHICLE",
    "UNIT_EXITED_VEHICLE",
    "UPDATE_OVERRIDE_ACTIONBAR",
    "PLAYER_MOUNT_DISPLAY_CHANGED",
    "PLAYER_CONTROL_LOST",
    "PLAYER_CONTROL_GAINED",
    "ZONE_CHANGED_NEW_AREA",
    "PLAYER_UPDATE_RESTING",
    "GROUP_ROSTER_UPDATE",
    "PET_BATTLE_OPENING_START",
    "PET_BATTLE_OVER",
    "UNIT_FLAGS",
    "UNIT_SPELLCAST_SUCCEEDED",
    "SPELL_UPDATE_COOLDOWN",
    "SPELL_UPDATE_CHARGES",
    "SPELL_UPDATE_USABLE",
    "ACTIONBAR_SLOT_CHANGED",
    "PLAYER_TARGET_CHANGED",
    "TRAIT_CONFIG_UPDATED",
    "PLAYER_TALENT_UPDATE",
    "SPELLS_CHANGED",
}

local function IsForeverClient()
    local projectID = rawget(_G, "WOW_PROJECT_ID")
    local camelotID = rawget(_G, "WOW_PROJECT_CAMELOT")
    return projectID ~= nil and projectID == camelotID
end

local RETAIL_MODULE_EVENTS = {
    "COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED",
}

local RESOURCE_EVENTS = {
    "UNIT_POWER_UPDATE",
    "UNIT_MAXPOWER",
}

local RUNE_EVENTS = {
    "RUNE_POWER_UPDATE",
}

local PET_LIFE_EVENTS = {
    "UNIT_PET",
    "UNIT_HEALTH",
}

local function CopyArray(source)
    local target = {}
    for index, value in ipairs(source or {}) do target[index] = value end
    return target
end

local function SpellDumpCommand(module)
    local Msg = NDA.Msg
    if type(Msg) ~= "function" then return end
    Msg("--- NDA " .. tostring(module.specKey or module.specName or "unknown") .. " spell duration dump ---")
    for _, alert in ipairs(module.alerts or {}) do
        local tracker = module.trackers and module.trackers.trackers[alert.key]
        if tracker then
            local base = SafeNumber(tracker.baseDuration)
            local observed = SafeNumber(tracker.observedDuration)
            local marker = ""
            if base == nil or observed == nil then
                marker = " UNKNOWN"
            elseif math.abs(observed - base) > 0.1 then
                marker = " MISMATCH"
            end
            Msg(string.format("%s spell=%s base=%s observed=%s%s%s",
                tostring(alert.key), tostring(alert.spellID or "-"),
                base and string.format("%.1f", base) or "?",
                observed and string.format("%.1f", observed) or "?",
                "", marker))
        end
    end
end

local function ValidateAlert(specKey, alert, seenKeys, seenRanks)
    assert(type(alert.key) == "string" and alert.key ~= "", specKey .. " alert has no key")
    assert(not seenKeys[alert.key], specKey .. " duplicates alert key " .. alert.key)
    assert(type(alert.soundFile) == "string" and alert.soundFile:match("%.ogg$"),
        specKey .. "/" .. alert.key .. " has no OGG sound file")
    assert(type(alert.defaultColor) == "table"
        and type(alert.defaultColor.r) == "number"
        and type(alert.defaultColor.g) == "number"
        and type(alert.defaultColor.b) == "number",
        specKey .. "/" .. alert.key .. " has no default color")
    assert(type(alert.priority) == "number", specKey .. "/" .. alert.key .. " has no voice priority")
    assert(type(alert.rank) == "number" and alert.rank > 0 and alert.rank % 1 == 0,
        specKey .. "/" .. alert.key .. " has no positive integer rank")
    assert(not seenRanks[alert.rank], specKey .. " duplicates alert rank " .. alert.rank)
    seenKeys[alert.key] = true
    seenRanks[alert.rank] = true

    assert(alert.hasteScaled == nil and alert.castDurations == nil,
        specKey .. "/" .. alert.key .. " uses retired prediction metadata")
    assert(alert.exclusiveGroup == nil
        or (type(alert.exclusiveGroup) == "string" and alert.exclusiveGroup ~= ""),
        specKey .. "/" .. alert.key .. " has invalid exclusiveGroup")
    local alertType = alert.type
    if alert.chargePhaseSpellIDs then
        assert(alertType == "charge-cap" and alert.spellID and not alert.spellIDs,
            specKey .. "/" .. alert.key .. " phases require one shared-charge base")
        for _, phase in ipairs(alert.chargePhaseSpellIDs) do
            local castPhase = false
            for _, castID in ipairs(alert.castSpellIDs or {}) do
                if phase == castID then castPhase = true end
            end
            assert(type(phase) == "number" and phase > 0 and phase % 1 == 0 and castPhase,
                specKey .. "/" .. alert.key .. " invalid shared-charge cast phase")
        end
    end
    assert(alertType == "cooldown" or alertType == "charge-cap" or alertType == "resource-cap"
        or alertType == "resource-threshold" or alertType == "usable"
        or alertType == "override-active" or alertType == "weapon-enchant",
        specKey .. "/" .. alert.key .. " has invalid type")

    if alertType == "cooldown" or alertType == "charge-cap" or alertType == "usable" or alertType == "override-active" then
        assert(alert.spellID or (alert.spellIDs and alert.spellIDs[1]), specKey .. "/" .. alert.key .. " has no spell ID")
        for _, spellID in ipairs(alert.spellIDs or { alert.spellID }) do
            assert(type(spellID) == "number" and spellID > 0,
                specKey .. "/" .. alert.key .. " has an invalid spell ID")
        end
    end
    if alertType == "override-active" then
        assert(type(alert.overrideBaseSpellID) == "number" and alert.overrideBaseSpellID > 0
            and alert.overrideBaseSpellID % 1 == 0,
            specKey .. "/" .. alert.key .. " override-active requires a positive integer overrideBaseSpellID")
    end
    for _, spellID in ipairs(alert.excludeKnownSpellIDs or {}) do
        assert(type(spellID) == "number" and spellID > 0,
            specKey .. "/" .. alert.key .. " has an invalid exclusion spell ID")
    end
    if alertType == "cooldown" then
        assert(type(alert.cooldown) == "number" and alert.cooldown > 0 and alert.cooldown <= MAX_TRACKED_DURATION,
            specKey .. "/" .. alert.key .. " cooldown must be in (0, 60]")
    elseif alertType == "charge-cap" then
        assert(type(alert.recharge) == "number" and alert.recharge > 0 and alert.recharge <= MAX_TRACKED_DURATION,
            specKey .. "/" .. alert.key .. " recharge must be in (0, 60]")
    elseif alertType == "resource-cap" or alertType == "resource-threshold" then
        assert(type(alert.powerType) == "number" and (SAFE_POWER_TYPES[alert.powerType]
            or (specKey == "SHAMAN_ELEMENTAL" and alert.powerType == 11)),
            specKey .. "/" .. alert.key .. " power type is unsupported")
    end
    if alertType == "resource-threshold" then
        local hasThreshold = type(alert.threshold) == "number" and alert.threshold > 0
        local hasBelowMax = type(alert.belowMax) == "number" and alert.belowMax > 0
            and alert.belowMax % 1 == 0
        assert(hasThreshold ~= hasBelowMax,
            specKey .. "/" .. alert.key .. " needs exactly one positive threshold or belowMax")
    end

end

function NDA:RegisterRotationSpec(specKey, config)
    assert(type(config) == "table", specKey .. " has no config")
    assert(type(config.class) == "string" and type(config.specID) == "number"
        and type(config.specName) == "string", specKey .. " has invalid metadata")
    assert(type(config.soundPrefix) == "string" and config.soundPrefix ~= "", specKey .. " has no sound prefix")
    assert(type(config.alerts) == "table" and #config.alerts > 0, specKey .. " has no alerts")
    assert(config.onEvent == nil or type(config.onEvent) == "function", specKey .. " has invalid event hook")
    assert(config.extraEvents == nil or type(config.extraEvents) == "table", specKey .. " has invalid extra events")
    assert(config.slashCommands == nil or type(config.slashCommands) == "table",
        specKey .. " has invalid slash commands")
    assert(config.Debug == nil or type(config.Debug) == "function", specKey .. " has invalid Debug hook")
    assert(config.CanPlayAlertSound == nil or type(config.CanPlayAlertSound) == "function",
        specKey .. " has invalid CanPlayAlertSound hook")
    assert(config.OnAlertSoundPlayed == nil or type(config.OnAlertSoundPlayed) == "function",
        specKey .. " has invalid OnAlertSoundPlayed hook")
    local slashCommands = {}
    for command, handler in pairs(config.slashCommands or {}) do
        assert(type(command) == "string" and command ~= "" and type(handler) == "function",
            specKey .. " has an invalid slash command")
        assert(command ~= "spelldump", specKey .. " cannot replace the generic spelldump command")
        slashCommands[command] = handler
    end
    slashCommands.spelldump = SpellDumpCommand

    local seenKeys = {}
    local seenRanks = {}
    local defaults = {}
    local alerts = {}
    for index, source in ipairs(config.alerts) do
        ValidateAlert(specKey, source, seenKeys, seenRanks)
        local alert = {}
        for key, value in pairs(source) do alert[key] = value end

        alert.legacyKey = source.key
        alert.key = specKey .. "__" .. source.key
        alert.label = source.label or source.cue or source.key
        if not source.text then
            local upper = self._UpperUTF8 or string.upper
            if source.type == "resource-cap" then
                alert.text = upper(alert.label .. " CAPPED")
            elseif source.type == "resource-threshold" or source.type == "usable" then
                alert.text = upper(alert.label .. " READY")
            else
                alert.text = upper(alert.label .. " READY")
            end
        end
        alert.yOffset = source.yOffset or -((index - 1) * 32)
        alert.defaultColor = source.defaultColor or config.defaultColor or { r = 1, g = 0.85, b = 0.2 }
        alert.spellIDs = CopyArray(source.spellIDs or { source.spellID })
        alert.spellID = source.spellID or alert.spellIDs[1]
        alert.castSpellIDs = CopyArray(source.castSpellIDs or alert.spellIDs)
        alert.knownSpellIDs = CopyArray(source.knownSpellIDs
            or (source.type == "override-active" and { source.overrideBaseSpellID })
            or alert.spellIDs)
        alert.defaultSound = source.defaultSound
            or (config.soundPrefix .. ": " .. (source.cue or source.spellFallback or alert.label))
        alert.soundDisplayFallback = source.cue or source.spellFallback or source.label
        alert.soundFile = source.soundFile

        alert._enabledKey = alert.key .. "Enabled"
        alert._alertTextKey = alert.key .. "AlertText"
        alert._soundEnabledKey = alert.key .. "SoundEnabled"
        alert._soundNameKey = alert.key .. "SoundName"
        defaults[alert._enabledKey] = source.enabled ~= false
        defaults[alert._soundEnabledKey] = source.soundEnabled ~= false
        defaults[alert.key .. "TimerShown"] = false
        if source.defaultSoundName then defaults[alert._soundNameKey] = source.defaultSoundName end
        alerts[#alerts + 1] = alert
    end

    if self.ResolveAlertSpellNames then
        self:ResolveAlertSpellNames(alerts, C_Spell, issecretvalue, true)
    end

    local events = CopyArray(MODULE_EVENTS)
    local seenEvents = {}
    for _, event in ipairs(events) do seenEvents[event] = true end
    if not IsForeverClient() then
        for _, retailEvent in ipairs(RETAIL_MODULE_EVENTS) do
            if not seenEvents[retailEvent] then
                events[#events + 1] = retailEvent
                seenEvents[retailEvent] = true
            end
        end
    end
    local hasLivingPetAlert = false
    local hasOOCOnlyAlert = false
    local hasResourceAlert = false
    local hasRuneAlert = false
    for _, alert in ipairs(alerts) do
        if alert.requireLivingPet == true then hasLivingPetAlert = true end
        if alert.oocOnly == true or alert.type == "weapon-enchant" then hasOOCOnlyAlert = true end
        if alert.type == "resource-cap" or alert.type == "resource-threshold" then
            hasResourceAlert = true
            if alert.powerType == 5 then hasRuneAlert = true end
        end
    end
    if hasResourceAlert then
        for _, powerEvent in ipairs(RESOURCE_EVENTS) do
            if not seenEvents[powerEvent] then
                events[#events + 1] = powerEvent
                seenEvents[powerEvent] = true
            end
        end
    end
    if hasRuneAlert then
        for _, runeEvent in ipairs(RUNE_EVENTS) do
            if not seenEvents[runeEvent] then
                events[#events + 1] = runeEvent
                seenEvents[runeEvent] = true
            end
        end
    end
    if hasLivingPetAlert then
        for _, petEvent in ipairs(PET_LIFE_EVENTS) do
            if not seenEvents[petEvent] then
                events[#events + 1] = petEvent
                seenEvents[petEvent] = true
            end
        end
    end
    for _, event in ipairs(config.extraEvents or {}) do
        assert(type(event) == "string" and event ~= "", specKey .. " has an invalid extra event")
        if not seenEvents[event] then
            events[#events + 1] = event
            seenEvents[event] = true
        end
    end

    local module = {
        class = config.class,
        specID = config.specID,
        specName = config.specName,
        alerts = alerts,
        defaults = defaults,
        state = { active = false, availability = {} },
        events = events,
        hasLivingPetAlert = hasLivingPetAlert,
        hasOOCOnlyAlert = hasOOCOnlyAlert,
        slashCommands = slashCommands,
        CanPlayAlertSound = config.CanPlayAlertSound,
        OnAlertSoundPlayed = config.OnAlertSoundPlayed,
    }
    module.trackers = CT:CreateSet(alerts)

    function module:RefreshAvailability()
        for _, alert in ipairs(self.alerts) do
            local available = true
            if alert.type == "cooldown" or alert.type == "charge-cap" or alert.type == "usable" or alert.type == "override-active" then
                available = AnyKnownSpell(alert.knownSpellIDs)
                if available == true and alert.excludeKnownSpellIDs then
                    local excluded = AnyKnownSpell(alert.excludeKnownSpellIDs)
                    if excluded == true then
                        available = false
                    elseif excluded ~= false then
                        available = nil
                    end
                end
            end
            self.state.availability[alert.key] = available
            CT:SetAvailable(self.trackers.trackers[alert.key], available)
        end
    end

    function module:RefreshWorldState()
        if not self.state.active then return end
        self.state.unknown = {}
        if NDA.RetryPendingSpellNames then NDA:RetryPendingSpellNames(self.alerts, true) end
        self:RefreshAvailability()
        if ReadPlayerDead() == false then
            CT:ActivateSet(self.trackers)
            CT:SeedSet(self.trackers)
        else
            CT:DeactivateSet(self.trackers)
            CT:InvalidateSet(self.trackers)
        end
    end

    function module:OnActivate()
        self.state.active = true
        self.state.unknown = {}
        if NDA.RetryPendingSpellNames then NDA:RetryPendingSpellNames(self.alerts, true) end
        self:RefreshAvailability()
        if ReadPlayerDead() == false then
            CT:ActivateSet(self.trackers)
            CT:SeedSet(self.trackers)
        else
            CT:DeactivateSet(self.trackers)
            CT:InvalidateSet(self.trackers)
        end
    end

    function module:OnDeactivate()
        self.state.active = false
        CT:DeactivateSet(self.trackers)
        -- A later reactivation must not inherit readiness from this spec's
        -- previous combat. Preserve spellbook availability, but require a new
        -- accessible out-of-combat seed before any tracker can alert again.
        CT:InvalidateSet(self.trackers, "specialization deactivated")
    end

    function module:OnEvent(db, event, arg1, arg2, arg3, ...)
        if not self.state.active then return end
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if not IsAccessible(arg1) or arg1 ~= "player" then return end
            if not IsAccessible(arg3) then
                CT:InvalidateSet(self.trackers, "restricted player cast ID")
                return
            end
            local castTrackers = self.trackers.castTrackers
            local ok, trackers = true, nil
            if castTrackers then
                ok, trackers = pcall(IndexField, castTrackers, arg3)
            end
            if not ok then return end
            if trackers then
                for _, tracker in ipairs(trackers) do
                    CT:Arm(tracker, arg3)
                end
            end
        elseif event == "PLAYER_DEAD" then
            CT:DeactivateSet(self.trackers)
            CT:InvalidateSet(self.trackers)
        elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
            if ReadPlayerDead() == false then
                CT:ActivateSet(self.trackers)
                CT:SeedSet(self.trackers)
            end
        elseif event == "SPELL_UPDATE_CHARGES" then
            CT:RefreshSet(self.trackers, "charges")
        elseif event == "SPELL_UPDATE_COOLDOWN" then
            CT:RefreshSet(self.trackers, "cooldown", arg1, arg2, arg3, ...)
        elseif event == "COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED" then
            CT:RefreshOverride(self.trackers, arg1)
        elseif event == "PLAYER_REGEN_ENABLED" then
            self:RefreshAvailability()
            CT:SeedSet(self.trackers)
        elseif event == "TRAIT_CONFIG_UPDATED" or event == "PLAYER_TALENT_UPDATE" or event == "SPELLS_CHANGED" then
            self:RefreshAvailability()
            CT:SeedSet(self.trackers)
        end
        if config.onEvent then config.onEvent(self, db, event, arg1, arg2, arg3, ...) end
    end

    function module:Debug(db)
        if config.Debug then return config.Debug(self, db) end
    end

    function module:Evaluate(db)
        local active = {}
        if not self.state.active or not db then return active end
        self.state.unknown = {}
        local combatOK, combat = pcall(UnitAffectingCombat, "player")
        if not combatOK or SafeBoolean(combat) == nil then
            CT:DeactivateSet(self.trackers)
            for _, alert in ipairs(self.alerts) do self.state.unknown[alert.key] = true end
            return active
        end
        if combat ~= true and db.combatOnly ~= false and not self.hasOOCOnlyAlert then return active end
        local dead = ReadPlayerDead()
        if dead ~= false then
            CT:DeactivateSet(self.trackers)
            if dead == nil then
                for _, alert in ipairs(self.alerts) do self.state.unknown[alert.key] = true end
            end
            return active
        end
        local suppressed = ReadVehicleOrOverrideSuppression()
        if suppressed == false and db.disableInTown == true then
            suppressed = ReadTownSuppression()
        end
        if suppressed == false and combat ~= true then
            suppressed = ReadOOCTravelSuppression()
        end
        if suppressed ~= false then
            if suppressed == nil then
                for _, alert in ipairs(self.alerts) do self.state.unknown[alert.key] = true end
            end
            return active
        end
        if NDA.activeModule == self and CT.activeSet ~= self.trackers then CT:ActivateSet(self.trackers) end

        local livingPet, livingPetRead = nil, false
        local groupWinners = nil
        for alertIndex, alert in ipairs(self.alerts) do
            local isOOCOnly = alert.oocOnly == true or alert.type == "weapon-enchant"
            local phaseAllowed = (isOOCOnly and combat == false)
                or (not isOOCOnly and (combat == true or db.combatOnly == false))
            if phaseAllowed and db[alert._enabledKey or (alert.key .. "Enabled")] ~= false and self.state.availability[alert.key] == true then
                local show = false
                if alert.requireLivingPet == true then
                    if not livingPetRead then
                        livingPet = ReadLivingPet()
                        livingPetRead = true
                    end
                    if livingPet == nil then
                        self.state.unknown[alert.key] = true
                    end
                end
                if alert.requireLivingPet ~= true or livingPet == true then
                    if alert.type == "cooldown" or alert.type == "charge-cap" then
                        show = CT:IsReady(self.trackers.trackers[alert.key])
                        if show and alert.usable then
                            show = UsableForAlert(alert)
                        end
                    elseif alert.type == "resource-cap" then
                        local current, maximum = ReadPlayerPower(alert.powerType)
                        if current ~= nil and maximum ~= nil then
                            local buffer = (CAP_BUFFER_POWER_TYPES[alert.powerType] and db.resourceCapBuffer == 1) and 1 or 0
                            show = current >= math.max(1, maximum - buffer)
                        else
                            show = nil
                        end
                    elseif alert.type == "resource-threshold" then
                        local current, maximum = ReadPlayerPower(alert.powerType)
                        local threshold = alert.threshold
                        if alert.belowMax and maximum ~= nil then
                            threshold = math.max(1, maximum - alert.belowMax)
                        end
                        if current ~= nil and threshold ~= nil then show = current >= threshold else show = nil end
                    elseif alert.type == "usable" then
                        show = UsableForAlert(alert)
                    elseif alert.type == "override-active" then
                        show = ReadOverrideActive(alert)
                    elseif alert.type == "weapon-enchant" then
                        local reader = NDA.Forever and NDA.Forever.ReadMissingWeaponEnchant
                        show = type(reader) == "function" and reader(alert) or nil
                    end
                    if show == nil then self.state.unknown[alert.key] = true end
                    if show == true then
                        active[#active + 1] = alert.key
                        if alert.exclusiveGroup then
                            groupWinners = groupWinners or {}
                            local winner = groupWinners[alert.exclusiveGroup]
                            local rank = alert.rank or (1000 + alertIndex)
                            if not winner or rank < winner.rank then
                                groupWinners[alert.exclusiveGroup] = { key = alert.key, rank = rank }
                            end
                        end
                    end
                end
            elseif phaseAllowed and db[alert._enabledKey or (alert.key .. "Enabled")] ~= false and self.state.availability[alert.key] == nil then
                self.state.unknown[alert.key] = true
            end
        end
        if groupWinners then
            local alertByKey = {}
            for _, alert in ipairs(self.alerts) do
                if alert.exclusiveGroup then alertByKey[alert.key] = alert.exclusiveGroup end
            end
            local filtered = {}
            for _, key in ipairs(active) do
                local group = alertByKey[key]
                if not group or (groupWinners[group] and groupWinners[group].key == key) then
                    filtered[#filtered + 1] = key
                end
            end
            active = filtered
        end
        CT:Reschedule(self.trackers)
        return active
    end

    assert(self:RegisterSpec(specKey, module), specKey .. " failed registration")
    return true
end

function NDA:MigrateProfile(profile)
    if type(profile) ~= "table" then return end
    -- Align only untouched old default anchors (v<4 y=180, v<5 y=140). Custom
    -- positions and later deliberate moves survive because migration runs once.
    local ver = profile.ver or 0
    if (profile.x or 0) == 0
        and (profile.point or "CENTER") == "CENTER"
        and (profile.relativePoint or "CENTER") == "CENTER"
        and (profile.relativeTo or "UIParent") == "UIParent" then
        if (ver < 4 and profile.y == 180) or (ver < 5 and profile.y == 140) then
            profile.y = self.CORE_DEFAULTS.y
        end
    end
    profile.alertColors = type(profile.alertColors) == "table" and profile.alertColors or {}
    profile.alertOffsets = type(profile.alertOffsets) == "table" and profile.alertOffsets or {}
    local suffixes = { "Enabled", "SoundEnabled", "SoundName", "AlertText", "TimerShown" }
    local migratedLegacyKeys = {}
    for _, module in ipairs(self.specList) do
        for _, alert in ipairs(module.alerts) do
            local legacyKey = alert.legacyKey
            if legacyKey then
                migratedLegacyKeys[legacyKey] = true
                for _, suffix in ipairs(suffixes) do
                    local oldKey, newKey = legacyKey .. suffix, alert.key .. suffix
                    if profile[newKey] == nil and profile[oldKey] ~= nil then
                        profile[newKey] = profile[oldKey]
                    end
                end
                if profile.alertColors[alert.key] == nil and profile.alertColors[legacyKey] ~= nil then
                    profile.alertColors[alert.key] = CopyTable(profile.alertColors[legacyKey])
                end
                if profile.alertOffsets[alert.key] == nil and profile.alertOffsets[legacyKey] ~= nil then
                    profile.alertOffsets[alert.key] = profile.alertOffsets[legacyKey]
                end
            end
            local soundKey = alert.key .. "SoundName"
            if type(profile[soundKey]) == "string" and self.NormalizeSoundName then
                profile[soundKey] = self.NormalizeSoundName(profile[soundKey])
            end
        end
    end
    -- Legacy keys can fan out to multiple specs, so remove them only after every
    -- namespaced destination has had a chance to inherit the old value.
    for legacyKey in pairs(migratedLegacyKeys) do
        for _, suffix in ipairs(suffixes) do profile[legacyKey .. suffix] = nil end
        profile.alertColors[legacyKey] = nil
        profile.alertOffsets[legacyKey] = nil
    end
    profile.ver = self.CORE_DEFAULTS.ver
end
