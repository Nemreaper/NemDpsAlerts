-- Nem: DPS Alerts (NemDPSProfiles.lua)
-- Profile storage, repair, import/export sanitizing, charKey resolution, and migration.

local _, ns = ...
local NDA = ns.NDA
local Safe = ns.Safe
if not NDA or not Safe then return end

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local CORE_DEFAULTS = NDA.CORE_DEFAULTS
local Msg = ns.Msg

local function NormalizeSoundName(name)
    if NDA.NormalizeSoundName then return NDA.NormalizeSoundName(name) end
    return name
end

local ALERT_OFFSET_LIMIT = 400
local PROFILE_MAX_FIELDS = 1024
local PROFILE_MAX_STRING = 512
local PROFILE_POINTS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
    RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}
local PROFILE_CHANNELS = { Master = true, Music = true, SFX = true, Ambience = true, Dialog = true }
local PROFILE_OUTLINES = { [""] = true, OUTLINE = true, THICKOUTLINE = true }
local PROFILE_FLASH_STYLES = { pulse = true, fade = true }

local function IsFiniteProfileNumber(value)
    return type(value) == "number" and value == value and value > -1000000 and value < 1000000
end


local function MergeDefaults(target, defaults)
    if type(target) ~= "table" then target = {} end
    if type(defaults) ~= "table" then return target end
    for k, v in pairs(defaults) do
        if target[k] == nil then
            if type(v) == "table" then
                target[k] = MergeDefaults({}, v)
            else
                target[k] = v
            end
        elseif type(target[k]) == "table" and type(v) == "table" then
            MergeDefaults(target[k], v)
        end
    end
    return target
end

local PROFILE_ALERT_SUFFIX_TYPES = {
    Enabled = "boolean",
    SoundEnabled = "boolean",
    SoundName = "string",
    AlertText = "string",
}

-- A spec module that fails to load contributes nothing to the schema, so its
-- saved keys are unrecognised. Dropping them would erase that spec's settings
-- from disk at the next logout. Keys still carrying the namespaced alert shape
-- (SPEC_KEY__alertNameSuffix) with a correctly typed value are preserved so the
-- settings survive until the module returns. Anything else is still discarded.
local PROFILE_MAX_ORPHANS = 800

local function IsNamespacedAlertKey(key)
    return type(key) == "string" and #key <= 100 and key:match("^[A-Z][A-Z0-9_]*__%a[%w]*$") ~= nil
end

local function OrphanedAlertSuffix(key)
    if not key:find("__", 1, true) then return nil end
    for suffix, expected in pairs(PROFILE_ALERT_SUFFIX_TYPES) do
        if #key > #suffix and key:sub(-#suffix) == suffix then
            local head = key:sub(1, #key - #suffix)
            if head:match("^[A-Z][A-Z0-9_]*__%a[%w]*$") then return expected end
        end
    end
    return nil
end

local profileSchemaCache

local function BuildProfileSchema()
    local schema, alertKeys, legacyFields, legacyDestinations = {}, {}, {}, {}
    for key, value in pairs(CORE_DEFAULTS) do schema[key] = type(value) end
    for _, module in ipairs(NDA.specList or {}) do
        for key, value in pairs(module.defaults or {}) do schema[key] = type(value) end
        for _, alert in ipairs(module.alerts or {}) do
            if alert.key then
                alertKeys[alert.key] = true
                for suffix, expected in pairs(PROFILE_ALERT_SUFFIX_TYPES) do
                    schema[alert.key .. suffix] = expected
                    if alert.legacyKey then
                        local oldKey = alert.legacyKey .. suffix
                        local entry = legacyFields[oldKey]
                        if not entry then
                            entry = { expected = expected, destinations = {} }
                            legacyFields[oldKey] = entry
                        end
                        entry.destinations[#entry.destinations + 1] = alert.key .. suffix
                    end
                end
                if alert.legacyKey then
                    local destinations = legacyDestinations[alert.legacyKey]
                    if not destinations then
                        destinations = {}
                        legacyDestinations[alert.legacyKey] = destinations
                    end
                    destinations[#destinations + 1] = alert.key
                end
            end
        end
    end
    schema.alertColors = "colors"
    schema.alertOffsets = "offsets"
    return schema, alertKeys, legacyFields, legacyDestinations
end

local function GetProfileSchema()
    if not profileSchemaCache then
        local schema, alertKeys, legacyFields, legacyDestinations = BuildProfileSchema()
        profileSchemaCache = {
            schema = schema,
            alertKeys = alertKeys,
            legacyFields = legacyFields,
            legacyDestinations = legacyDestinations,
        }
    end
    return profileSchemaCache.schema, profileSchemaCache.alertKeys,
        profileSchemaCache.legacyFields, profileSchemaCache.legacyDestinations
end

local function IsKnownLocale(locale)
    if locale == "auto" then return true end
    -- Validate against every registered locale, not only the translated ones the
    -- dropdown offers, so a profile saved before a locale's strings were removed
    -- (or before this filter existed) is not rejected as corrupt.
    if L.IsRegisteredLocale and L:IsRegisteredLocale(locale) then return true end
    if not L.GetAvailableLocales then return false end
    for _, info in ipairs(L:GetAvailableLocales()) do
        if info.Key == locale then return true end
    end
    return false
end

function NDA.SanitizeImportedProfile(input)
    if type(input) ~= "table" then return nil, "invalid" end
    local inputVer = input.ver
    if IsFiniteProfileNumber(inputVer) and inputVer > CORE_DEFAULTS.ver then return nil, "newer" end
    local schema, alertKeys, legacyFields, legacyDestinations = GetProfileSchema()
    local clean, legacyValues, fieldCount = {}, {}, 0
    local orphanCount = 0

    local function SanitizeScalar(key, value, expected)
        if type(value) ~= expected then return false end
        if expected == "number" then
            if not IsFiniteProfileNumber(value) then return false end
            if key == "fontSize" and (value < 1 or value > 100 or value ~= math.floor(value)) then return false end
            if key == "resourceCapBuffer" and value ~= 0 and value ~= 1 then return false end
            if key == "ver" and (value < 0 or value > CORE_DEFAULTS.ver or value ~= math.floor(value)) then return false end
        elseif expected == "string" then
            if #value > PROFILE_MAX_STRING or value:find("%z") then return false end
            if (key == "point" or key == "relativePoint") and not PROFILE_POINTS[value] then return false end
            if key == "relativeTo" and value ~= "UIParent" then return false end
            if key == "soundChannel" and not PROFILE_CHANNELS[value] then return false end
            if key == "fontOutline" and not PROFILE_OUTLINES[value] then return false end
            if key == "flashStyle" and not PROFILE_FLASH_STYLES[value] then return false end
            if key == "localeOverride" and not IsKnownLocale(value) then return false end
            if key:sub(-9) == "SoundName" then value = NormalizeSoundName(value) end
        end
        return true, value
    end

    for key, value in pairs(input) do
        fieldCount = fieldCount + 1
        if fieldCount > PROFILE_MAX_FIELDS or type(key) ~= "string" or #key > 100 then return nil end
        local expected = schema[key]
        if expected == "colors" then
            if type(value) ~= "table" then return nil end
            local colors, legacyColors, colorCount = {}, {}, 0
            for alertKey, color in pairs(value) do
                colorCount = colorCount + 1
                local isKnown = alertKeys[alertKey] or legacyDestinations[alertKey]
                if colorCount > 256 or type(alertKey) ~= "string" or type(color) ~= "table"
                   or (not isKnown and not IsNamespacedAlertKey(alertKey)) then
                    return nil
                end
                local r, g, b = color.r, color.g, color.b
                if not IsFiniteProfileNumber(r) or not IsFiniteProfileNumber(g) or not IsFiniteProfileNumber(b)
                   or r < 0 or r > 1 or g < 0 or g > 1 or b < 0 or b > 1 then
                    return nil
                end
                if alertKeys[alertKey] then
                    colors[alertKey] = { r = r, g = g, b = b }
                elseif legacyDestinations[alertKey] then
                    legacyColors[alertKey] = { r = r, g = g, b = b }
                end
            end
            for legacyKey, color in pairs(legacyColors) do
                for _, destination in ipairs(legacyDestinations[legacyKey]) do
                    if colors[destination] == nil then
                        colors[destination] = { r = color.r, g = color.g, b = color.b }
                    end
                end
            end
            clean.alertColors = colors
        elseif expected == "offsets" then
            if type(value) ~= "table" then return nil end
            local offsets, legacyOffsets, offsetCount = {}, {}, 0
            for alertKey, offset in pairs(value) do
                offsetCount = offsetCount + 1
                local isKnown = alertKeys[alertKey] or legacyDestinations[alertKey]
                if offsetCount > 256 or type(alertKey) ~= "string"
                   or (not isKnown and not IsNamespacedAlertKey(alertKey)) then
                    return nil
                end
                if not IsFiniteProfileNumber(offset) or offset ~= math.floor(offset)
                   or offset < -ALERT_OFFSET_LIMIT or offset > ALERT_OFFSET_LIMIT then return nil end
                if alertKeys[alertKey] then
                    offsets[alertKey] = offset
                elseif legacyDestinations[alertKey] then
                    legacyOffsets[alertKey] = offset
                end
            end
            for legacyKey, offset in pairs(legacyOffsets) do
                for _, destination in ipairs(legacyDestinations[legacyKey]) do
                    if offsets[destination] == nil then offsets[destination] = offset end
                end
            end
            clean.alertOffsets = offsets
        elseif expected then
            local valid, sanitized = SanitizeScalar(key, value, expected)
            if not valid then return nil end
            clean[key] = sanitized
        elseif legacyFields[key] then
            local legacy = legacyFields[key]
            local valid, sanitized = SanitizeScalar(key, value, legacy.expected)
            if not valid then return nil end
            legacyValues[key] = sanitized
        else
            local orphanType = OrphanedAlertSuffix(key)
            if orphanType then
                local valid, sanitized = SanitizeScalar(key, value, orphanType)
                if valid then
                    orphanCount = orphanCount + 1
                    if orphanCount > PROFILE_MAX_ORPHANS then return nil end
                    clean[key] = sanitized
                end
            end
        end
    end

    -- V1 exported profiles used unnamespaced keys that can feed several specs.
    -- Migrate only the already type-checked scalar values, with current-schema
    -- values winning regardless of hash iteration order.
    for oldKey, value in pairs(legacyValues) do
        for _, destination in ipairs(legacyFields[oldKey].destinations) do
            if clean[destination] == nil then clean[destination] = value end
        end
    end

    -- SavedVariables must retain their pre-repair version so MigrateProfile can
    -- run every version-gated step. Imports are stamped current by the profile
    -- panel only after this bounded sanitization succeeds.
    if clean.ver == nil then clean.ver = 0 end
    return clean
end

-- Returns the migrated profile, or nil plus "foreign", "newer" or "incompatible".
function NDA.UnwrapImportedProfile(envelope)
    if type(envelope) ~= "table" or envelope._nda ~= true
       or type(envelope.v) ~= "string" or type(envelope.data) ~= "table" then
        return nil, "foreign"
    end
    local clean, reason = NDA.SanitizeImportedProfile(envelope.data)
    if not clean then return nil, reason == "newer" and "newer" or "incompatible" end
    NDA:MigrateProfile(clean)
    return clean
end

local function MergeRecoveredProfile(target, recovered)
    for key, value in pairs(recovered or {}) do
        if key == "alertColors" or key == "alertOffsets" then
            target[key] = target[key] or {}
            for alertKey, alertValue in pairs(value) do target[key][alertKey] = alertValue end
        elseif key ~= "ver" then
            target[key] = value
        end
    end
end

-- SavedVariables are local state, not a trusted import boundary. Recover every
-- independently valid field so one damaged option does not erase a whole profile.
function NDA.RepairSavedProfile(input)
    if type(input) ~= "table" then return nil end

    local clean = NDA.SanitizeImportedProfile(input)
    if clean then return clean end

    local schema, alertKeys, legacyFields, legacyDestinations = GetProfileSchema()
    local legacyRecovered, currentRecovered = {}, {}
    local recoveredVersion = 0
    if input.ver ~= nil then
        local versionOnly = NDA.SanitizeImportedProfile({ ver = input.ver })
        if versionOnly then recoveredVersion = versionOnly.ver end
    end

    -- Iterate the bounded known schema rather than the untrusted table. Junk keys
    -- cannot crowd valid settings out of salvage, and the two phases make current
    -- namespaced values deterministically outrank their legacy fallbacks.
    for key in pairs(legacyFields) do
        if input[key] ~= nil then
            local partial = NDA.SanitizeImportedProfile({ [key] = input[key] })
            if partial then MergeRecoveredProfile(legacyRecovered, partial) end
        end
    end
    for key, expected in pairs(schema) do
        if expected ~= "colors" and expected ~= "offsets" and input[key] ~= nil then
            local partial = NDA.SanitizeImportedProfile({ [key] = input[key] })
            if partial then MergeRecoveredProfile(currentRecovered, partial) end
        end
    end

    local inputColors = type(input.alertColors) == "table" and input.alertColors or {}
    local inputOffsets = type(input.alertOffsets) == "table" and input.alertOffsets or {}
    for legacyKey in pairs(legacyDestinations) do
        if inputColors[legacyKey] ~= nil then
            local partial = NDA.SanitizeImportedProfile({ alertColors = { [legacyKey] = inputColors[legacyKey] } })
            if partial then MergeRecoveredProfile(legacyRecovered, partial) end
        end
        if inputOffsets[legacyKey] ~= nil then
            local partial = NDA.SanitizeImportedProfile({ alertOffsets = { [legacyKey] = inputOffsets[legacyKey] } })
            if partial then MergeRecoveredProfile(legacyRecovered, partial) end
        end
    end
    for alertKey in pairs(alertKeys) do
        if inputColors[alertKey] ~= nil then
            local partial = NDA.SanitizeImportedProfile({ alertColors = { [alertKey] = inputColors[alertKey] } })
            if partial then MergeRecoveredProfile(currentRecovered, partial) end
        end
        if inputOffsets[alertKey] ~= nil then
            local partial = NDA.SanitizeImportedProfile({ alertOffsets = { [alertKey] = inputOffsets[alertKey] } })
            if partial then MergeRecoveredProfile(currentRecovered, partial) end
        end
    end

    local recovered = {}
    MergeRecoveredProfile(recovered, legacyRecovered)
    MergeRecoveredProfile(recovered, currentRecovered)
    recovered.ver = recoveredVersion
    recovered.alertColors = recovered.alertColors or {}
    recovered.alertOffsets = recovered.alertOffsets or {}
    return recovered
end

local function ValidProfileName(name)
    return type(name) == "string" and name ~= "" and #name <= PROFILE_MAX_STRING
        and not name:find("%z")
end

-- Normalize the container before the byte-identical shared profile manager sees
-- it. Preserve every valid named profile and character mapping while replacing
-- malformed containers, names, and fields with safe defaults.
function NDA.RepairSavedVariables(store, charKey, defaultName)
    store = type(store) == "table" and store or {}
    -- A nil charKey is an UNKNOWN identity: repair the store without binding it.
    if type(charKey) ~= "string" then charKey = nil end
    defaultName = ValidProfileName(defaultName) and defaultName or "Default"

    local rawProfiles = type(store.profiles) == "table" and store.profiles or {}
    local rawKeys = type(store.profileKeys) == "table" and store.profileKeys or {}
    local profiles = {}

    local function RecoverProfile(name)
        if profiles[name] ~= nil or not ValidProfileName(name)
           or type(rawProfiles[name]) ~= "table" then
            return false
        end
        local profile = NDA.RepairSavedProfile(rawProfiles[name])
        if not profile then return false end
        profile.ver = profile.ver or 0 -- Keep unversioned saves eligible for migration.
        MergeDefaults(profile, CORE_DEFAULTS)
        profiles[name] = profile
        return true
    end

    if not RecoverProfile(defaultName) then
        profiles[defaultName] = MergeDefaults({}, CORE_DEFAULTS)
    end
    local requested = charKey and rawKeys[charKey]
    if ValidProfileName(requested) then RecoverProfile(requested) end
    for name in pairs(rawProfiles) do RecoverProfile(name) end

    local profileKeys = {}
    if charKey then
        profileKeys[charKey] = ValidProfileName(requested) and profiles[requested] and requested or defaultName
    end
    for key, name in pairs(rawKeys) do
        if key ~= charKey and type(key) == "string" and #key <= PROFILE_MAX_STRING and not key:find("%z")
           and ValidProfileName(name) and profiles[name] then
            profileKeys[key] = name
        end
    end

    store.profiles = profiles
    store.profileKeys = profileKeys
    return store
end

-------------------------------------------------------------------------------
-- Character Key Resolution & WoW Forever Two-Name Profile Migration

function NDA:InvalidateProfileSchema()
    profileSchemaCache = nil
end

ns.MergeDefaults = MergeDefaults
ns.ALERT_OFFSET_LIMIT = ALERT_OFFSET_LIMIT

-------------------------------------------------------------------------------
-- Character Key Resolution & WoW Forever Two-Name Profile Migration
-------------------------------------------------------------------------------
local IsSecretIdentityValue = Safe.IsSecret
local PlainOrEmpty = Safe.String
local Plain = Safe.NonEmptyString

local function SafeIdentityCall(fn, ...)
    local ok, first, second = Safe.Call(fn, ...)
    if not ok then return nil end
    return first, second
end

local function RegionalNames()
    local fn = _G.RegionalUniqueNamesEnabled
    if type(fn) ~= "function" then return false end
    local ok, enabled = Safe.Call(fn)
    if not ok or IsSecretIdentityValue(enabled) then return nil end
    return enabled and true or false
end


local function EscapeLuaPattern(text)
    return (text:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"))
end

local function IsValidMigrationProfile(sv, name)
    if not ValidProfileName(name) then return false end
    if sv.profiles ~= nil then
        if type(sv.profiles) ~= "table" then return false end
        return type(sv.profiles[name]) == "table"
    end
    return true
end

local function MigrateRegionalProfileKey(sv, newKey, first)
    if type(sv) ~= "table" or type(sv.profileKeys) ~= "table" then return false end
    if type(newKey) ~= "string" or newKey == "" or type(first) ~= "string" or first == "" then
        return false
    end
    if sv.profileKeys[newKey] ~= nil then return false end

    -- A legacy key is consumed by the first two-name character that claims it,
    -- so a later character sharing the first name cannot inherit that profile.
    local blankKey = first .. " - "
    local blankProfile = sv.profileKeys[blankKey]
    if IsValidMigrationProfile(sv, blankProfile) then
        sv.profileKeys[newKey] = blankProfile
        sv.profileKeys[blankKey] = nil
        return true
    end

    local pattern = "^" .. EscapeLuaPattern(first) .. " %- .+"
    local matchedKey, matchedProfile
    local matchCount = 0
    for key, profileName in pairs(sv.profileKeys) do
        if type(key) == "string" and key:find(pattern) and IsValidMigrationProfile(sv, profileName) then
            matchCount = matchCount + 1
            matchedKey, matchedProfile = key, profileName
            if matchCount > 1 then return false end
        end
    end
    if matchCount == 1 and matchedKey then
        sv.profileKeys[newKey] = matchedProfile
        sv.profileKeys[matchedKey] = nil
        return true
    end
    return false
end

-- Returns charKey, first name, isTwoName. charKey is nil while the identity is
-- UNKNOWN. "Name - Realm" is used only when regional names are known to be off.
local function ResolveCharKey()
    if RegionalNames() ~= false then
        local uFirst, uSurname = SafeIdentityCall(_G.UnitNameUnmodified, "player")
        local first, surname = Plain(uFirst), Plain(uSurname)
        if not first or not surname then
            local nFirst, nSurname = SafeIdentityCall(UnitName, "player")
            local pFirst, pSurname = Plain(nFirst), Plain(nSurname)
            if pFirst and pSurname then
                first, surname = pFirst, pSurname
            else
                first = first or pFirst
                surname = surname or pSurname
            end
        end
        if first and surname then
            return first .. " " .. surname, first, true
        end
        return nil, first, false
    end
    local playerName = Plain((SafeIdentityCall(_G.UnitNameUnmodified, "player")))
        or Plain((SafeIdentityCall(UnitName, "player")))
        or "?"
    local realmName = PlainOrEmpty((SafeIdentityCall(GetRealmName))) or "Realm"
    return playerName .. " - " .. realmName, nil, false
end

local UNRESOLVED_CHAR_KEY = "<unresolved>"

NDA.ResolveCharKey = ResolveCharKey
NDA.MigrateRegionalProfileKey = MigrateRegionalProfileKey
NDA.UNRESOLVED_CHAR_KEY = UNRESOLVED_CHAR_KEY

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

function NDA:RestoreDefaults()
    if not self.profileDB then return end
    if self.testMode then self:StopTestMode() end
    local activeProfile = self.profileDB:ActiveTable()
    local savedLocale = IsKnownLocale(activeProfile.localeOverride) and activeProfile.localeOverride or "auto"
    for key, value in pairs(CORE_DEFAULTS) do
        if key ~= "localeOverride" and key ~= "alertColors" and key ~= "alertOffsets"
           and not key:find("__", 1, true) then
            activeProfile[key] = type(value) == "table" and CopyTable(value) or value
        end
    end

    local module = self.activeModule
    if module and module.specKey then
        local prefix = module.specKey .. "__"
        for key in pairs(activeProfile) do
            if type(key) == "string" and key:sub(1, #prefix) == prefix then
                activeProfile[key] = nil
            end
        end
        activeProfile.alertColors = activeProfile.alertColors or {}
        activeProfile.alertOffsets = activeProfile.alertOffsets or {}
        for key in pairs(activeProfile.alertColors) do
            if type(key) == "string" and key:sub(1, #prefix) == prefix then
                activeProfile.alertColors[key] = nil
            end
        end
        for key in pairs(activeProfile.alertOffsets) do
            if type(key) == "string" and key:sub(1, #prefix) == prefix then
                activeProfile.alertOffsets[key] = nil
            end
        end
    end
    MergeDefaults(activeProfile, CORE_DEFAULTS)
    activeProfile.localeOverride = savedLocale
    self.db = activeProfile

    self:ApplyDisplaySettings()
    self:ClearVoiceQueue()
    self:ClearActiveAlerts()
    -- Settings and runtime activation must make the same enabled transition.
    self:SetEnabled(activeProfile.enabled)

    if self.panel and self.panel.root and self.panel.root:IsShown() and self.panel.onShow then
        self.panel.onShow()
    end

    Msg(L["Default settings restored."])
end

-- Custom alert text and per-alert offsets mask authored defaults. RestoreDefaults
-- only reaches the active spec in the active profile, so these helpers walk every
-- profile and all 27 spec namespaces.
function NDA:ClearAlertTextOverrides()
    local sv = NemDPSAlertsSV
    if type(sv) ~= "table" or type(sv.profiles) ~= "table" then return 0 end
    local cleared = 0
    for _, profile in pairs(sv.profiles) do
        if type(profile) == "table" then
            for key in pairs(profile) do
                if type(key) == "string" and key:match("AlertText$") then
                    profile[key] = nil
                    cleared = cleared + 1
                end
            end
        end
    end
    return cleared
end

function NDA:ClearAlertOffsets()
    local sv = NemDPSAlertsSV
    if type(sv) ~= "table" or type(sv.profiles) ~= "table" then return 0 end
    local cleared = 0
    for _, profile in pairs(sv.profiles) do
        if type(profile) == "table" and type(profile.alertOffsets) == "table" then
            for key in pairs(profile.alertOffsets) do
                profile.alertOffsets[key] = nil
                cleared = cleared + 1
            end
        end
    end
    return cleared
end

-------------------------------------------------------------------------------
-- NemFramework v3 Floating Options Window & Settings Launcher Stub
-------------------------------------------------------------------------------
