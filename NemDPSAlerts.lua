-- Nem: DPS Alerts (NemDPSAlerts.lua)
-- Core Engine, Settings Integration, Voice Priority Queue, and Display Frame
-- Target Environment: Retail WoW Patch 12.1 (Midnight Ready)
-- Author: Nemreaper

local ADDON_NAME, ns = ...
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local UI = ns.UI
local VOICE_CLIP_DURATIONS = ns.VoiceDurations or {}

-- Global Addon Object & Aliases
local NemDPSAlerts = {}
_G.NemDPSAlerts = NemDPSAlerts
local NDA = NemDPSAlerts
ns.NDA = NDA

NDA.VERSION = "v12.1.19"
NDA.ADDON_NAME = ADDON_NAME

local NDA_ROOT = "Interface\\AddOns\\" .. tostring(ADDON_NAME or "NemDPSAlerts") .. "\\"
local NDA_FONTS = NDA_ROOT .. "Fonts\\"
local NDA_MEDIA = NDA_ROOT .. "Media\\"

-------------------------------------------------------------------------------
-- Voice Priority Queue Constants
-------------------------------------------------------------------------------
NDA.VOICE_PRIO_LOW      = 1
NDA.VOICE_PRIO_NORMAL   = 2
NDA.VOICE_PRIO_HIGH     = 3
NDA.VOICE_PRIO_CRITICAL = 4

local VOICE_PRIO_NORMAL   = NDA.VOICE_PRIO_NORMAL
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

-------------------------------------------------------------------------------
-- Patch 12.1 Secret Values & Safety Guards
-------------------------------------------------------------------------------
local issecretvalue = issecretvalue or function(_) return false end
local canaccessvalue = canaccessvalue or function(_) return true end
local geterrorhandler = geterrorhandler
local NDADiag
NDA._errors = {}

local function DiagnosticsActive()
    return NDADiag and NDADiag.IsActive and NDADiag:IsActive() == true
end

local function AccessibleOrNil(value)
    if issecretvalue(value) then return nil end
    local ok, accessible = pcall(canaccessvalue, value)
    if not ok or accessible ~= true or value == nil then return nil end
    return value
end

-- Identity APIs can return individually restricted values in 12.1. Keep the
-- accessible result from a multi-return API without ever inspecting a secret.
local function ReadPlainPair(func, ...)
    if type(func) ~= "function" then return nil, nil end
    local ok, first, second = pcall(func, ...)
    if not ok then return nil, nil end
    return AccessibleOrNil(first), AccessibleOrNil(second)
end

local function SafeCall(label, func, ...)
    if type(func) ~= "function" then return false, nil end
    local ok, result = pcall(func, ...)
    if not ok then
        if not NDA._errors[label] then
            local message = string.format("Nem: DPS Alerts [%s]: %s", tostring(label), tostring(result))
            NDA._errors[label] = {
                msg = tostring(result),
                time = GetTime and GetTime() or 0,
            }
            if NDADiag then NDADiag:Log("error", "%s", message) end
            local handler = geterrorhandler and geterrorhandler()
            if handler then pcall(handler, message) end
        end
    elseif NDA._errors[label] then
        NDA._errors[label] = nil
        if NDADiag then NDADiag:Log("error", "%s recovered", tostring(label)) end
    end
    return ok, result
end

NDA.SafeCall = SafeCall

local function ColorText(hex, text)
    return "|c" .. hex .. tostring(text) .. "|r"
end

local function Msg(text)
    -- Mirrored so command and debug output lands in diagnostics as well as chat.
    if NDADiag then NDADiag:Log("nda", "%s", tostring(text)) end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffNem: DPS Alerts:|r " .. tostring(text))
    end
end

local function CmdLine(command, description)
    return "  " .. ColorText("ffffd700", command) .. "  —  " .. description
end

local function AliasCmdLine(command)
    return "  " .. string.format(L["(All commands also work with %s)"], ColorText("ffffd700", command))
end

NDA.Msg = Msg

-- Unicode-aware uppercase for localized alert banners (ASCII, Latin-1, Latin Extended-A/B, Cyrillic)
-- while preserving WoW color/escape codes (|cAARRGGBB, |r, ||) and multi-byte CJK/Hangul.
function NDA._UpperUTF8(s)
    if type(s) ~= "string" or s == "" then return s end
    local sbyte, schar, ssub = string.byte, string.char, string.sub
    local out = {}
    local i, len = 1, #s
    while i <= len do
        local b1 = sbyte(s, i)
        if b1 == 0x7C and i < len then
            local b2 = sbyte(s, i + 1)
            if b2 == 0x63 and i + 9 <= len and ssub(s, i + 2, i + 9):match("^[0-9a-fA-F]+$") then
                out[#out + 1] = ssub(s, i, i + 9)
                i = i + 10
            elseif b2 == 0x72 or b2 == 0x7C then
                out[#out + 1] = ssub(s, i, i + 1)
                i = i + 2
            else
                out[#out + 1] = "|"
                i = i + 1
            end
        elseif b1 >= 0x61 and b1 <= 0x7A then
            out[#out + 1] = schar(b1 - 32)
            i = i + 1
        elseif b1 == 0xC2 and i < len then
            local b2 = sbyte(s, i + 1)
            if b2 == 0xB5 then
                out[#out + 1] = schar(0xCE, 0x9C)
            else
                out[#out + 1] = ssub(s, i, i + 1)
            end
            i = i + 2
        elseif b1 == 0xC3 and i < len then
            local b2 = sbyte(s, i + 1)
            if (b2 >= 0xA0 and b2 <= 0xB6) or (b2 >= 0xB8 and b2 <= 0xBE) then
                out[#out + 1] = schar(0xC3, b2 - 0x20)
            elseif b2 == 0x9F then
                out[#out + 1] = "SS"
            elseif b2 == 0xBF then
                out[#out + 1] = schar(0xC5, 0xB8)
            else
                out[#out + 1] = ssub(s, i, i + 1)
            end
            i = i + 2
        elseif b1 == 0xC4 and i < len then
            local b2 = sbyte(s, i + 1)
            if b2 == 0xB1 then
                out[#out + 1] = "I"
            elseif (b2 >= 0x81 and b2 <= 0xB7 and b2 % 2 == 1)
                or (b2 >= 0xBA and b2 <= 0xBE and b2 % 2 == 0) then
                out[#out + 1] = schar(0xC4, b2 - 1)
            else
                out[#out + 1] = ssub(s, i, i + 1)
            end
            i = i + 2
        elseif b1 == 0xC5 and i < len then
            local b2 = sbyte(s, i + 1)
            if b2 == 0x80 then
                out[#out + 1] = schar(0xC4, 0xBF)
            elseif b2 == 0x89 then
                out[#out + 1] = schar(0xCA, 0xBC, 0x4E)
            elseif b2 == 0xBF then
                out[#out + 1] = "S"
            elseif (b2 >= 0x82 and b2 <= 0x88 and b2 % 2 == 0)
                or (b2 >= 0x8B and b2 <= 0xB7 and b2 % 2 == 1)
                or (b2 >= 0xBA and b2 <= 0xBE and b2 % 2 == 0) then
                out[#out + 1] = schar(0xC5, b2 - 1)
            else
                out[#out + 1] = ssub(s, i, i + 1)
            end
            i = i + 2
        elseif b1 == 0xC6 and i < len then
            local b2 = sbyte(s, i + 1)
            if b2 == 0x80 then
                out[#out + 1] = schar(0xC9, 0x83)
            elseif b2 == 0x95 then
                out[#out + 1] = schar(0xC7, 0xB6)
            elseif b2 == 0x9A then
                out[#out + 1] = schar(0xC8, 0xBD)
            elseif b2 == 0x9B then
                out[#out + 1] = schar(0xEA, 0x9F, 0x9C)
            elseif b2 == 0x9E then
                out[#out + 1] = schar(0xC8, 0xA0)
            elseif b2 == 0xBF then
                out[#out + 1] = schar(0xC7, 0xB7)
            elseif b2 == 0x83 or b2 == 0x85 or b2 == 0x88 or b2 == 0x8C
                or b2 == 0x92 or b2 == 0x99 or b2 == 0xA1 or b2 == 0xA3
                or b2 == 0xA5 or b2 == 0xA8 or b2 == 0xAD or b2 == 0xB0
                or b2 == 0xB4 or b2 == 0xB6 or b2 == 0xB9 or b2 == 0xBD then
                out[#out + 1] = schar(0xC6, b2 - 1)
            else
                out[#out + 1] = ssub(s, i, i + 1)
            end
            i = i + 2
        elseif b1 == 0xC7 and i < len then
            local b2 = sbyte(s, i + 1)
            if b2 == 0x85 or b2 == 0x88 or b2 == 0x8B or b2 == 0xB2
                or (b2 >= 0x8E and b2 <= 0x9C and b2 % 2 == 0)
                or (b2 >= 0x9F and b2 <= 0xAF and b2 % 2 == 1)
                or b2 == 0xB5
                or (b2 >= 0xB9 and b2 <= 0xBF and b2 % 2 == 1) then
                out[#out + 1] = schar(0xC7, b2 - 1)
            elseif b2 == 0x86 or b2 == 0x89 or b2 == 0x8C or b2 == 0xB3 then
                out[#out + 1] = schar(0xC7, b2 - 2)
            elseif b2 == 0x9D then
                out[#out + 1] = schar(0xC6, 0x8E)
            elseif b2 == 0xB0 then
                out[#out + 1] = schar(0x4A, 0xCC, 0x8C)
            else
                out[#out + 1] = ssub(s, i, i + 1)
            end
            i = i + 2
        elseif b1 == 0xC8 and i < len then
            local b2 = sbyte(s, i + 1)
            if b2 == 0xBF then
                out[#out + 1] = schar(0xE2, 0xB1, 0xBE)
            elseif (b2 >= 0x81 and b2 <= 0x9F and b2 % 2 == 1)
                or (b2 >= 0xA3 and b2 <= 0xB3 and b2 % 2 == 1)
                or b2 == 0xBC then
                out[#out + 1] = schar(0xC8, b2 - 1)
            else
                out[#out + 1] = ssub(s, i, i + 1)
            end
            i = i + 2
        elseif b1 == 0xC9 and i < len then
            local b2 = sbyte(s, i + 1)
            if b2 == 0x80 then
                out[#out + 1] = schar(0xE2, 0xB1, 0xBF)
            elseif b2 == 0x82 or (b2 >= 0x87 and b2 <= 0x8F and b2 % 2 == 1) then
                out[#out + 1] = schar(0xC9, b2 - 1)
            else
                out[#out + 1] = ssub(s, i, i + 1)
            end
            i = i + 2
        elseif b1 == 0xD0 and i < len then
            local b2 = sbyte(s, i + 1)
            if b2 >= 0xB0 and b2 <= 0xBF then
                out[#out + 1] = schar(0xD0, b2 - 0x20)
            else
                out[#out + 1] = ssub(s, i, i + 1)
            end
            i = i + 2
        elseif b1 == 0xD1 and i < len then
            local b2 = sbyte(s, i + 1)
            if b2 >= 0x80 and b2 <= 0x8F then
                out[#out + 1] = schar(0xD0, b2 + 0x20)
            elseif b2 == 0x91 then
                out[#out + 1] = schar(0xD0, 0x81)
            else
                out[#out + 1] = ssub(s, i, i + 1)
            end
            i = i + 2
        elseif b1 >= 0xC2 and b1 <= 0xDF and i < len then
            out[#out + 1] = ssub(s, i, i + 1)
            i = i + 2
        elseif b1 >= 0xE0 and b1 <= 0xEF and i + 2 <= len then
            out[#out + 1] = ssub(s, i, i + 2)
            i = i + 3
        elseif b1 >= 0xF0 and b1 <= 0xF4 and i + 3 <= len then
            out[#out + 1] = ssub(s, i, i + 3)
            i = i + 4
        else
            out[#out + 1] = ssub(s, i, i)
            i = i + 1
        end
    end
    return table.concat(out)
end

-- Spell-backed alert strings are reusable locale templates. The client provides
-- the localized spell name when it is readable; otherwise the authored English
-- fallback keeps the alert usable without treating missing data as gameplay state.
local function GetAlertString(alert, field)
    if alert.spellName and alert[field]:find("%s", 1, true) then
        local value = alert.spellLookupFailed and L:GetDefaultString(alert[field]) or L[alert[field]]
        local name = alert.spellName
        if field == "label" and (alert.spellLookupFailed or L:GetLocale() == "enUS") then
            name = alert.spellFallback
        end
        if field == "text" and (alert.spellLookupFailed or L:GetLocale() == "enUS")
           and alert.textSpellFallback then
            name = alert.textSpellFallback
        elseif field == "text" then
            name = NDA._UpperUTF8(name)
        end
        return string.format(value, name)
    end
    return L[alert[field]]
end
NDA.GetAlertString = GetAlertString

local pendingSpellNames = {}
local requestedSpellLoads = {}
local failedSpellLoadSeq = {}

local function TrackPendingSpellName(alert, spellAPI)
    local spellID = alert.spellID
    if type(spellID) ~= "number" or spellID <= 0 then return end
    local list = pendingSpellNames[spellID]
    if not list then
        list = {}
        pendingSpellNames[spellID] = list
    end
    local exists = false
    for i = 1, #list do
        if list[i] == alert then exists = true; break end
    end
    if not exists then list[#list + 1] = alert end
    if not requestedSpellLoads[spellID] and spellAPI and type(spellAPI.RequestLoadSpellData) == "function" then
        local failedBefore = failedSpellLoadSeq[spellID] or 0
        local ok = pcall(spellAPI.RequestLoadSpellData, spellID)
        if ok and pendingSpellNames[spellID] and (failedSpellLoadSeq[spellID] or 0) == failedBefore then
            requestedSpellLoads[spellID] = true
        else
            requestedSpellLoads[spellID] = nil
        end
    end
end

local function UntrackPendingSpellName(alert)
    local spellID = alert.spellID
    local list = spellID and pendingSpellNames[spellID]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i] == alert then table.remove(list, i) end
    end
    if #list == 0 then
        pendingSpellNames[spellID] = nil
        requestedSpellLoads[spellID] = nil
    end
end

function NDA:ResolveAlertSpellNames(alerts, spellAPI, isSecret, requestLoad)
    local resolvedAny = false
    for _, alert in ipairs(alerts) do
        if alert.spellID then
            local name
            if spellAPI and spellAPI.GetSpellInfo then
                local ok, info = pcall(spellAPI.GetSpellInfo, alert.spellID)
                if ok and not isSecret(info) and type(info) == "table" then
                    local candidate = info.name
                    if not isSecret(candidate) and type(candidate) == "string" and candidate ~= "" then name = candidate end
                end
            end
            local wasFailed = alert.spellLookupFailed == true
            alert.spellLookupFailed = name == nil
            alert.spellName = name or alert.spellFallback
            if name ~= nil then
                if wasFailed then resolvedAny = true end
                UntrackPendingSpellName(alert)
            elseif requestLoad == true then
                TrackPendingSpellName(alert, spellAPI)
            end
        end
    end
    return resolvedAny
end

function NDA:RetryPendingSpellNames(alerts, requestLoad)
    if type(alerts) == "table" then
        local unresolved = {}
        for _, alert in ipairs(alerts) do
            if alert.spellLookupFailed and alert.spellID then
                unresolved[#unresolved + 1] = alert
            end
        end
        if #unresolved == 0 then return false end
        return self:ResolveAlertSpellNames(unresolved, C_Spell, issecretvalue, requestLoad == true)
    end
    local resolvedAny = false
    local spellIDs = {}
    for spellID in pairs(pendingSpellNames) do spellIDs[#spellIDs + 1] = spellID end
    for _, spellID in ipairs(spellIDs) do
        local list = pendingSpellNames[spellID]
        if list then
            local snapshot = {}
            for i = 1, #list do snapshot[i] = list[i] end
            if self:ResolveAlertSpellNames(snapshot, C_Spell, issecretvalue, requestLoad == true) then
                resolvedAny = true
            end
        end
    end
    return resolvedAny
end

function NDA:OnSpellDataLoadFailed(spellID)
    if type(spellID) ~= "number" or spellID <= 0 then return end
    failedSpellLoadSeq[spellID] = (failedSpellLoadSeq[spellID] or 0) + 1
    requestedSpellLoads[spellID] = nil
end

function NDA:OnSpellDataLoaded(spellID)
    local list = pendingSpellNames[spellID]
    if not list then return false end
    local snapshot = {}
    for i = 1, #list do snapshot[i] = list[i] end
    local resolved = self:ResolveAlertSpellNames(snapshot, C_Spell, issecretvalue, false)
    if not resolved then return false end
    local mod = self.activeModule
    if not mod or not mod.alerts then return false end
    local inActive = {}
    for _, alert in ipairs(mod.alerts) do inActive[alert] = true end
    for _, alert in ipairs(snapshot) do
        if inActive[alert] and not alert.spellLookupFailed then return true end
    end
    return false
end

-------------------------------------------------------------------------------
-- Bundled Media Catalog (Fonts & Sounds) & LibSharedMedia Registration
-------------------------------------------------------------------------------
-- Full catalog restored at David's explicit direction on 2026-09-05.
-- Keep original font names, local assets and their accompanying notices.
local BUNDLED_FONTS = {
    { name = "Accidental Presidency",        path = NDA_FONTS .. "Accidental Presidency.ttf" },
    { name = "Action Man",                   path = NDA_FONTS .. "ActionMan.ttf" },
    { name = "Alba Super",                   path = NDA_FONTS .. "ALBAS___.ttf" },
    { name = "Arm Wrestler",                 path = NDA_FONTS .. "ArmWrestler.ttf" },
    { name = "Avant Garde LT Book",          path = NDA_FONTS .. "AvantGarde_LT_Book_Regular.ttf" },
    { name = "Baars",                        path = NDA_FONTS .. "BAARS___.TTF" },
    { name = "Blazed",                       path = NDA_FONTS .. "Blazed.ttf" },
    { name = "Boris Black Bloxx",            path = NDA_FONTS .. "BorisBlackBloxx.ttf" },
    { name = "Boris Black Bloxx Dirty",      path = NDA_FONTS .. "BorisBlackBloxxDirty.ttf" },
    { name = "Cabin",                        path = NDA_FONTS .. "Cabin-Regular.ttf" },
    { name = "Celestia Medium Redux",        path = NDA_FONTS .. "CelestiaMediumRedux1.55.ttf" },
    { name = "Century Gothic",               path = NDA_FONTS .. "centurygothic.ttf" },
    { name = "Collegia",                     path = NDA_FONTS .. "COLLEGIA.ttf" },
    { name = "Continuum Medium",             path = NDA_FONTS .. "ContinuumMedium.ttf" },
    { name = "DejaVu Sans",                  path = NDA_FONTS .. "DejaVuSans.ttf" },
    { name = "DejaVu Sans Bold",             path = NDA_FONTS .. "DejaVuSans-Bold.ttf" },
    { name = "Die Die Die",                  path = NDA_FONTS .. "DieDieDie.ttf" },
    { name = "Diogenes",                     path = NDA_FONTS .. "DIOGENES.ttf" },
    { name = "Disko",                        path = NDA_FONTS .. "Disko.ttf" },
    { name = "Expressway Bold",              path = NDA_FONTS .. "Expressway-Bold.ttf" },
    { name = "Fraks",                        path = NDA_FONTS .. "FRAKS___.ttf" },
    { name = "Gotham Narrow Ultra",          path = NDA_FONTS .. "GothamNarrow-Ultra.ttf" },
    { name = "Homespun",                     path = NDA_FONTS .. "Homespun.ttf" },
    { name = "Impact",                       path = NDA_FONTS .. "impact.ttf" },
    { name = "JetBrains Mono",               path = NDA_FONTS .. "JetBrainsMono-Regular.ttf" },
    { name = "Liberation Sans",              path = NDA_FONTS .. "LiberationSans-Regular.ttf" },
    { name = "Liberation Serif",             path = NDA_FONTS .. "LiberationSerif-Regular.ttf" },
    { name = "Mystik Orbs",                  path = NDA_FONTS .. "MystikOrbs.ttf" },
    { name = "Nanum Gothic",                 path = NDA_FONTS .. "NanumGothic-Regular.ttf" },
    { name = "Nunito",                       path = NDA_FONTS .. "Nunito-Regular.ttf" },
    { name = "PT Sans Narrow Bold",          path = NDA_FONTS .. "PTSansNarrow-Bold.ttf" },
    { name = "Pokemon Solid",                path = NDA_FONTS .. "Pokemon Solid.ttf" },
    { name = "Prototype",                    path = NDA_FONTS .. "Prototype.ttf" },
    { name = "Roboto Condensed Bold",        path = NDA_FONTS .. "RobotoCondensed-Bold.ttf" },
    { name = "Rock Show Whiplash",           path = NDA_FONTS .. "Rock Show Whiplash.ttf" },
    { name = "SF Diego Sans",                path = NDA_FONTS .. "SF Diego Sans.ttf" },
    { name = "Solange",                      path = NDA_FONTS .. "Solange.ttf" },
    { name = "Starcine",                     path = NDA_FONTS .. "starcine.ttf" },
    { name = "Trashco",                      path = NDA_FONTS .. "trashco.ttf" },
    { name = "Ubuntu Condensed",             path = NDA_FONTS .. "Ubuntu-C.ttf" },
    { name = "Ubuntu Light",                 path = NDA_FONTS .. "Ubuntu-L.ttf" },
    { name = "Verdana",                      path = NDA_FONTS .. "Verdana.ttf" },
    { name = "Waltograph UI",                path = NDA_FONTS .. "waltographUI.ttf" },
    { name = "X360",                         path = NDA_FONTS .. "X360.ttf" },
    { name = "Yanone Kaffeesatz",            path = NDA_FONTS .. "YanoneKaffeesatz-Regular.ttf" },
}
NDA.BUNDLED_FONTS = BUNDLED_FONTS
NDA.DEFAULT_FONT_NAME = "Gotham Narrow Ultra"

-- Every selectable face now ships in this addon's own Fonts/ tree, so no alert
-- font is discovered from a sibling addon's folder. Prototype and Gotham Narrow
-- Ultra are bundled at the author's direction; see their Fonts/Font Licenses/
-- notices -- neither carries a redistribution grant and neither is covered by
-- this addon's MIT licence.
local ALERT_FALLBACK_FONT_NAME = "Roboto Condensed Bold"
local UI_FONT_NAME = "Prototype"
local UI_FALLBACK_FONT_NAME = "PT Sans Narrow Bold"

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
local TTS_DISPLAY = {}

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
local LibStub = _G.LibStub
local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
if LSM then
    for _, f in ipairs(BUNDLED_FONTS) do
        LSM:Register("font", f.name, f.path)
    end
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

local function FetchLSMMediaPath(mediaType, name)
    if not LSM or type(name) ~= "string" or name == "" then return nil end
    local ok, path = pcall(LSM.Fetch, LSM, mediaType, name, true)
    if not ok or type(path) ~= "string" or path == "" then return nil end
    return (path:gsub("/", "\\"))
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

-------------------------------------------------------------------------------
-- Class Theming & Colors
-------------------------------------------------------------------------------
local CLASS_THEME_DEFAULT = { r = 0, g = 0.8, b = 1.0 }

local CLASS_COLORS = {
    DEATHKNIGHT = { r = 0.77, g = 0.12, b = 0.23 },
    DEMONHUNTER = { r = 0.64, g = 0.19, b = 0.79 },
    DRUID       = { r = 1.00, g = 0.49, b = 0.04 },
    EVOKER      = { r = 0.20, g = 0.58, b = 0.50 },
    HUNTER      = { r = 0.67, g = 0.83, b = 0.45 },
    MAGE        = { r = 0.25, g = 0.78, b = 0.92 },
    MONK        = { r = 0.00, g = 1.00, b = 0.59 },
    PALADIN     = { r = 0.96, g = 0.55, b = 0.73 },
    PRIEST      = { r = 1.00, g = 1.00, b = 1.00 },
    ROGUE       = { r = 1.00, g = 0.96, b = 0.41 },
    SHAMAN      = { r = 0.00, g = 0.44, b = 0.87 },
    WARLOCK     = { r = 0.53, g = 0.53, b = 0.93 },
    WARRIOR     = { r = 0.78, g = 0.61, b = 0.43 },
}

function NDA.GetClassTheme()
    local _, classToken = ReadPlainPair(UnitClass, "player")
    if C_ClassColor and C_ClassColor.GetClassColor and classToken then
        local ok, color = pcall(C_ClassColor.GetClassColor, classToken)
        color = ok and AccessibleOrNil(color) or nil
        if color then
            local fieldsOK, r, g, b = pcall(function() return color.r, color.g, color.b end)
            r = fieldsOK and AccessibleOrNil(r) or nil
            g = fieldsOK and AccessibleOrNil(g) or nil
            b = fieldsOK and AccessibleOrNil(b) or nil
            if r ~= nil and g ~= nil and b ~= nil then return r, g, b end
        end
    end
    if classToken and CLASS_COLORS[classToken] then
        local color = CLASS_COLORS[classToken]
        return color.r, color.g, color.b
    end
    return CLASS_THEME_DEFAULT.r, CLASS_THEME_DEFAULT.g, CLASS_THEME_DEFAULT.b
end

-- SetFont has no glyph fallback. Match the published suite by probing the
-- client's locale fonts whenever a CJK locale is selected.
local CJK_LOCALES = { zhCN = true, zhTW = true, koKR = true }
local CYRILLIC_LOCALES = { ruRU = true }
-- Faces lacking the required Cyrillic letters use the existing locale fallback.
-- Restored faces were checked against all 66 Russian letters.
local NO_CYRILLIC_FONTS = {
    ["Accidental Presidency"] = true,
    ["Action Man"] = true,
    ["Alba Super"] = true,
    ["Arm Wrestler"] = true,
    ["Avant Garde LT Book"] = true,
    ["Baars"] = true,
    ["Blazed"] = true,
    ["Boris Black Bloxx"] = true,
    ["Boris Black Bloxx Dirty"] = true,
    ["Cabin"] = true,
    ["Collegia"] = true,
    ["Continuum Medium"] = true,
    ["Die Die Die"] = true,
    ["Diogenes"] = true,
    ["Disko"] = true,
    ["Fraks"] = true,
    ["Mystik Orbs"] = true,
    ["Nanum Gothic"] = true,
    ["Pokemon Solid"] = true,
    ["Prototype"] = true,
    ["SF Diego Sans"] = true,
    ["Solange"] = true,
    ["Starcine"] = true,
    ["Trashco"] = true,
    ["Waltograph UI"] = true,
    ["Yanone Kaffeesatz"] = true,
}
-- Faces whose cmap lacks the Latin-1 Supplement / Latin Extended-A accents these
-- locales require. Measured per file.
local LATIN_EXT_LOCALES = {
    deDE = true, frFR = true, esES = true, esMX = true, ptBR = true, itIT = true,
}
local NO_LATIN_EXT_FONTS = {
    ["Accidental Presidency"] = true,
    ["Action Man"] = true,
    ["Alba Super"] = true,
    ["Arm Wrestler"] = true,
    ["Die Die Die"] = true,
    ["Fraks"] = true,
    ["Mystik Orbs"] = true,
    ["Nanum Gothic"] = true,
    ["SF Diego Sans"] = true,
    ["Trashco"] = true,
}
local CJK_FONT_CANDIDATES = {
    zhTW = { "Fonts\\ARKai_T.ttf", "Fonts\\bKAI00M.ttf", "Fonts\\ARHei.ttf", "Fonts\\bHEI00M.ttf", "Fonts\\ARKai_C.ttf" },
    zhCN = { "Fonts\\ARHei.ttf", "Fonts\\ARKai_C.ttf", "Fonts\\bHEI00M.ttf", "Fonts\\bKAI00M.ttf" },
    koKR = { "Fonts\\2002.ttf", "Fonts\\K_Pagetext.TTF", "Fonts\\bHEI00M.ttf" },
}
local cjkFontResolved, fontProbeFS = {}, nil
local fontPathUsable = {}
local fontProbeSerial = 0

local function IsUsableFontPath(path)
    if type(path) ~= "string" or path == "" then return false end
    if fontPathUsable[path] ~= nil then return fontPathUsable[path] end
    if not UIParent or not UIParent.CreateFontString or type(CreateFont) ~= "function" then return false end
    -- Live 12.1 can reject a cold face through FontString:SetFont. Attaching
    -- a Font object initializes it before ordinary alert FontStrings use it.
    -- Verify readback rather than the setter's return value.
    local ok, loaded = pcall(function()
        -- Give each uncached path its own face, avoiding stale attachment state.
        fontProbeSerial = fontProbeSerial + 1
        local fontProbeObject = CreateFont(tostring(ADDON_NAME or "NemDPSAlerts") .. "FontProbe" .. fontProbeSerial)
        fontProbeFS = fontProbeFS or UIParent:CreateFontString(nil, "ARTWORK")
        fontProbeObject:SetFont(path, 12, "")
        fontProbeFS:SetFontObject(fontProbeObject)
        return fontProbeFS:GetFont()
    end)
    fontPathUsable[path] = ok and type(loaded) == "string"
        and loaded:gsub("/", "\\"):lower() == path:gsub("/", "\\"):lower()
    return fontPathUsable[path]
end

local function GetBundledFontPath(fontName)
    for _, f in ipairs(BUNDLED_FONTS) do
        if f.name == fontName then return f.path end
    end
    return nil
end

local function ResolveSuiteFontPath(fontName)
    local bundled = GetBundledFontPath(fontName)
    if bundled then return IsUsableFontPath(bundled) and bundled or nil end
    local shared = FetchLSMMediaPath("font", fontName)
    if shared and IsUsableFontPath(shared) then return shared end
    return nil
end
NDA.ResolveSuiteFontPath = ResolveSuiteFontPath

local function ResolveCJKFont(locale)
    if cjkFontResolved[locale] ~= nil then return cjkFontResolved[locale] or nil end
    for _, path in ipairs(CJK_FONT_CANDIDATES[locale] or {}) do
        if IsUsableFontPath(path) then
            cjkFontResolved[locale] = path
            return path
        end
    end
    cjkFontResolved[locale] = false
    return nil
end

local function LocaleFontOverride()
    local locale = L.GetLocale and L:GetLocale()
    if CJK_LOCALES[locale] then
        return ResolveCJKFont(locale) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    end
    return nil
end
NDA.LocaleFontOverride = LocaleFontOverride

local function IsCyrillicLocale()
    local locale = L.GetLocale and L:GetLocale()
    return CYRILLIC_LOCALES[locale] == true
end

local function IsLatinExtLocale()
    local locale = L.GetLocale and L:GetLocale()
    return LATIN_EXT_LOCALES[locale] == true
end

function NDA.ResolveUIFont()
    local override = LocaleFontOverride()
    if override then return override end
    if IsCyrillicLocale() then return GetBundledFontPath(UI_FALLBACK_FONT_NAME) end
    return ResolveSuiteFontPath(UI_FONT_NAME) or GetBundledFontPath(UI_FALLBACK_FONT_NAME)
end

-------------------------------------------------------------------------------
-- Baseline CORE_DEFAULTS
-------------------------------------------------------------------------------
local CORE_DEFAULTS = {
    enabled              = true,
    combatOnly           = true,
    voiceEnabled         = true,
    muteReadyOnPull      = true,
    disableInTown        = false,
    muteVoiceInSoloWorld = false,
    showChargeCapCount   = true,
    resourceCapBuffer    = 0,
    flash             = true,
    flashStyle        = "pulse",
    fontSize          = 25,
    fontName          = NDA.DEFAULT_FONT_NAME,
    fontOutline       = "OUTLINE",
    soundChannel      = "Master",
    x                 = 0,
    y                 = 115, -- Below Pet (265) and Tank/Healer (180); pet-class top rows clear Pet bottom (209).
    point             = "CENTER",
    relativePoint     = "CENTER",
    relativeTo        = "UIParent",
    localeOverride    = "auto",
    singleAlertMode   = false,
    ver               = 5,
    alertColors       = {},
    alertOffsets      = {},
}
NDA.CORE_DEFAULTS = CORE_DEFAULTS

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

local function ApplySavedLocale(db)
    local locale = db and db.localeOverride or "auto"
    if not locale or locale == "auto" then locale = (GetLocale and GetLocale()) or "enUS" end
    L:ApplyLocale(locale)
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
-------------------------------------------------------------------------------
local function IsSecretIdentityValue(v)
    local check = _G.issecretvalue
    if type(check) ~= "function" then return false end
    local ok, secret = pcall(check, v)
    return not ok or secret == true
end

local function PlainOrEmpty(v)
    if IsSecretIdentityValue(v) then return nil end
    if type(v) ~= "string" then return nil end
    return v
end

local function Plain(v)
    v = PlainOrEmpty(v)
    if v == nil or v == "" then return nil end
    return v
end

local function SafeIdentityCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, first, second = pcall(fn, ...)
    if not ok then return nil end
    return first, second
end

local function RegionalNames()
    local fn = _G.RegionalUniqueNamesEnabled
    if type(fn) ~= "function" then return false end
    local ok, enabled = pcall(fn)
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

-------------------------------------------------------------------------------
-- Spec Module Registry & Lifecycle Engine
-------------------------------------------------------------------------------
NDA.specs = {}
NDA.specList = {}
NDA.specIDMap = {}
NDA.activeSpec = nil
NDA.activeModule = nil

local SPEC_CONTRACT = {
    "class", "specID", "specName", "alerts", "defaults", "state",
    "OnActivate", "OnDeactivate", "OnEvent", "Evaluate",
}

function NDA:RegisterSpec(specKey, module)
    if not specKey or type(module) ~= "table" then return false end
    if self.specs[specKey] or self.specIDMap[module.specID] then return false end

    -- Validate contract
    for _, field in ipairs(SPEC_CONTRACT) do
        if module[field] == nil then
            return false
        end
    end

    module.specKey = specKey
    module.evaluateLabel = "Evaluate:" .. tostring(specKey)
    self.specs[specKey] = module
    self.specIDMap[module.specID] = module
    table.insert(self.specList, module)
    profileSchemaCache = nil

    -- Merge spec defaults into CORE_DEFAULTS
    if module.defaults then
        MergeDefaults(CORE_DEFAULTS, module.defaults)
    end

    for _, alert in ipairs(module.alerts) do
        if alert.defaultSound and alert.soundFile then
            self:RegisterBundledSound(alert.defaultSound, alert.soundFile)
            local catalog = soundCatalogByName[alert.defaultSound]
            if not (catalog and catalog.isGeneric) then
                TTS_DISPLAY[alert.defaultSound] = {
                    class = module.class,
                    spellID = alert.spellID or (alert.spellIDs and alert.spellIDs[1]),
                    fallback = alert.soundDisplayFallback,
                }
            end
        end
    end

    return true
end

function NDA:GetActiveSpec()
    return self.activeSpec, self.activeModule
end

function NDA:IsSpecSupported(specID)
    return self.specIDMap[specID] ~= nil
end

local lastPetAlive, lastPetAliveKnown = nil, false

local function SyncCachedPetAlive()
    local readPet = NDA.ReadLivingPet
    if type(readPet) == "function" then
        lastPetAlive = readPet()
        lastPetAliveKnown = true
    else
        lastPetAlive = nil
        lastPetAliveKnown = false
    end
end

-- Reconcile only at a lifecycle boundary, or a real event after an unresolved
-- life boundary. A death event alone cannot be undone by a stale ordinary read.
local function ReconcileLifeAuthority(lifeEvent)
    local ok, value = pcall(UnitIsDeadOrGhost, "player")
    local dead
    if ok then dead = AccessibleOrNil(value) end
    NDA.runtimeDead = dead ~= false
    NDA.runtimeLifePending = NDA.runtimeDead and (lifeEvent == true or dead ~= true)
end

function NDA:ActivateSpec(specID, forceRefresh)
    local db = self.db
    self:CancelEvaluate()
    if self.testMode and self.StopTestMode then self:StopTestMode() end
    local nextModule = self.specIDMap[specID]
    if db and db.enabled and nextModule then ReconcileLifeAuthority() end
    if nextModule and self.activeModule == nextModule then
        self.activeSpec = specID
        if db and db.enabled then
            if nextModule.state and not nextModule.state.active then
                SafeCall("OnActivate:" .. tostring(nextModule.specKey), nextModule.OnActivate, nextModule, db)
            elseif forceRefresh and nextModule.RefreshWorldState then
                SafeCall("RefreshWorldState:" .. tostring(nextModule.specKey), nextModule.RefreshWorldState, nextModule, db)
            end
        end
        if self.RefreshModuleEvents then self:RefreshModuleEvents() end
        SyncCachedPetAlive()
        if self.UpdateMoverLayout then self:UpdateMoverLayout() end
        self:EvaluateCurrentSpec()
        return
    end
    if self.activeModule and self.activeModule.OnDeactivate then
        SafeCall("OnDeactivate:" .. tostring(self.activeModule.specKey), self.activeModule.OnDeactivate, self.activeModule, db)
    end

    self:ClearActiveAlerts()
    self:ClearVoiceQueue()

    local mod = nextModule
    if mod then
        self.activeSpec = specID
        self.activeModule = mod
        if db and db.enabled and mod.OnActivate then
            SafeCall("OnActivate:" .. tostring(mod.specKey), mod.OnActivate, mod, db)
        end
    else
        self.activeSpec = specID
        self.activeModule = nil
    end

    if self.RefreshModuleEvents then self:RefreshModuleEvents() end
    SyncCachedPetAlive()
    if self.UpdateMoverLayout then self:UpdateMoverLayout() end

    if self.panel and self.panel.root and self.panel.root:IsShown() and self.panel.onShow then
        self.panel.onShow()
    end

    self:EvaluateCurrentSpec()
end

local evaluationPending = false
local evaluationGeneration = 0

function NDA:CancelEvaluate()
    evaluationGeneration = evaluationGeneration + 1
    evaluationPending = false
end

function NDA:ScheduleEvaluate(delay)
    if evaluationPending or not self.db or not self.db.enabled then return end
    local module = self.activeModule
    if not module or (module.state and not module.state.active) then return end
    evaluationPending = true
    local generation = evaluationGeneration
    C_Timer.After(delay or 0, function()
        if generation ~= evaluationGeneration or NDA.activeModule ~= module then return end
        evaluationPending = false
        NDA:EvaluateCurrentSpec()
    end)
end

function NDA:EvaluateCurrentSpec(cooldownEvent)
    if not self.db or not self.db.enabled then
        self:ClearActiveAlerts()
        return
    end

    local mod = self.activeModule
    if not mod or not mod.Evaluate then
        self:ClearActiveAlerts()
        return
    end

    if self.testMode then
        local previewAlerts = {}
        for _, alert in ipairs(mod.alerts or {}) do
            if not alert.noTest and self.db[alert.key .. "Enabled"] ~= false then
                previewAlerts[#previewAlerts + 1] = alert.key
            end
        end
        self:UpdateAlertDisplay(previewAlerts)
        return
    end

    local evalLabel = mod.evaluateLabel
    if not evalLabel then
        evalLabel = "Evaluate:" .. tostring(mod.specKey)
        mod.evaluateLabel = evalLabel
    end
    local started = DiagnosticsActive() and _G.NemDiagnostics and _G.NemDiagnostics.verbose == true
        and debugprofilestop and debugprofilestop() or nil
    local ok, activeAlerts = SafeCall(evalLabel, mod.Evaluate, mod, self.db, cooldownEvent)
    if not ok or type(activeAlerts) ~= "table" then
        local unknown = {}
        for _, alert in ipairs(mod.alerts or {}) do unknown[alert.key] = true end
        self:UpdateAlertDisplay({}, unknown)
        return
    end
    self:UpdateAlertDisplay(activeAlerts, mod.state and mod.state.unknown)
    if started then
        NDADiag:Log("perf", "evaluate spec=%s ms=%.3f", tostring(mod.specKey), debugprofilestop() - started)
    end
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
local ReplayPresentation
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
        if ReplayPresentation then ReplayPresentation() end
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

local function PlainAudioNumber(value)
    value = AccessibleOrNil(value)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then return nil end
    return value
end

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

-------------------------------------------------------------------------------
-- Display Frame & Scaled Text Banner Engine
-------------------------------------------------------------------------------
local displayFrame = nil
local breathGroup = nil
local alertRows = {}
local moverFrame = nil
local singleAlertDisplayKey = nil
local alertWasActive = {}
local cachedPresentation
local suspendedUntil, suspendedTimer
local presentationGeneration = 0
local lastBreathGroup, lastBreathStyle, lastBreathEnabled, lastBreathMask
NDA._displayScratch = {
    activeSet = {},
    observedSet = {},
    activeTiers = {},
}

-- E1: Suppress pull-start audio cascades for ordinary cooldown spells already
-- provably ready before combat from event-maintained state. Visual banners stay
-- visible; urgent resource caps and reactive procs (usable) are exempt.
function NDA:MarkPrePullReadyAlerts()
    local db = self.db
    if not db or not db.enabled or db.muteReadyOnPull == false or self.testMode then return end
    local mod = self.activeModule
    if not mod or not mod.alerts or not mod.state or not mod.state.active then return end
    local trackers = mod.trackers and mod.trackers.trackers
    local availability = mod.state.availability
    if not trackers or not availability then return end
    for _, alert in ipairs(mod.alerts) do
        local isOrdinaryCooldown = (alert.type == "cooldown" or alert.type == "charge-cap")
            and not alert.usable
        if isOrdinaryCooldown and db[alert.key .. "Enabled"] ~= false
            and availability[alert.key] == true then
            local tracker = trackers[alert.key]
            if tracker and tracker.known == true and tracker.ready == true then
                alertWasActive[alert.key] = true
            end
        end
    end
end

local function CancelSuspendedOwner()
    presentationGeneration = presentationGeneration + 1
    if suspendedTimer then suspendedTimer:Cancel(); suspendedTimer = nil end
    suspendedUntil = nil
end

ReplayPresentation = function()
    local cached = cachedPresentation
    if cached and NDA.activeModule == cached.module and NDA.db == cached.db
        and cached.db.enabled and not NDA.testMode
        and cached.module.state and cached.module.state.active then
        NDA:UpdateAlertDisplay(cached.active, cached.unknown)
    end
end

local function HasEnabledAlertSound(db, alert)
    if not db or not alert or db[alert._soundEnabledKey or (alert.key .. "SoundEnabled")] == false then return false end
    local soundName = db[alert._soundNameKey or (alert.key .. "SoundName")] or alert.defaultSound
    if type(soundName) ~= "string" then return false end
    soundName = NormalizeSoundName(soundName)
    return soundName ~= "" and soundName ~= "None" and soundName ~= "Mute"
end

local function ResolveFontPath(fontName)
    local localeOverride = LocaleFontOverride()
    if localeOverride then return localeOverride end
    fontName = fontName or NDA.DEFAULT_FONT_NAME
    if (IsCyrillicLocale() and NO_CYRILLIC_FONTS[fontName])
        or (IsLatinExtLocale() and NO_LATIN_EXT_FONTS[fontName]) then
        fontName = ALERT_FALLBACK_FONT_NAME
    end
    for _, f in ipairs(BUNDLED_FONTS) do
        if f.name == fontName and IsUsableFontPath(f.path) then return f.path end
    end
    local suitePath = ResolveSuiteFontPath(fontName)
    if suitePath then return suitePath end
    local shared = FetchLSMMediaPath("font", fontName)
    if shared and IsUsableFontPath(shared) then return shared end
    return GetBundledFontPath(ALERT_FALLBACK_FONT_NAME)
end
NDA.ResolveFontPath = ResolveFontPath

local function ResolveRelativeFrame(db)
    -- Imported and recovered profiles only accept UIParent today. Keep the read
    -- centralized so the persisted field is authoritative without opening an
    -- arbitrary-global anchor path.
    if db and db.relativeTo == "UIParent" then return UIParent end
    return UIParent
end
NDA.ResolveRelativeFrame = ResolveRelativeFrame

local function ClampAlertOffset(value)
    local number = tonumber(value)
    if not IsFiniteProfileNumber(number) then return nil end
    number = math.floor(number + 0.5)
    if number > ALERT_OFFSET_LIMIT then number = ALERT_OFFSET_LIMIT end
    if number < -ALERT_OFFSET_LIMIT then number = -ALERT_OFFSET_LIMIT end
    return number
end
NDA.ClampAlertOffset = ClampAlertOffset

local function ResolveAlertY(alertDef)
    if not alertDef then return 0 end
    local db = NDA.db
    if not db then return alertDef.yOffset or 0 end
    if db.singleAlertMode then return 0 end
    local saved = db.alertOffsets and db.alertOffsets[alertDef.key]
    return saved or alertDef.yOffset or 0
end
NDA.ResolveAlertY = ResolveAlertY

local PET_LANE_SPECS = {
    HUNTER_BEASTMASTERY = true,
    HUNTER_MARKSMANSHIP = true,
    HUNTER_SURVIVAL = true,
    WARLOCK_AFFLICTION = true,
    WARLOCK_DEMONOLOGY = true,
    WARLOCK_DESTRUCTION = true,
    DK_UNHOLY = true,
    MAGE_FROST = true,
    FOREVER_HUNTER = true,
    FOREVER_WARLOCK = true,
}

function NDA:UpdateMoverLayout()
    if not moverFrame then return end
    local db = self.db or CORE_DEFAULTS
    local fontSize = db.fontSize or 25
    local scale = fontSize / 25.0
    local mod = self.activeModule
    local minY, maxY, hasRows = 0, 0, false
    if mod and mod.alerts then
        if db.singleAlertMode then
            minY, maxY = 0, 0
        else
            for _, alert in ipairs(mod.alerts) do
                if db[alert.key .. "Enabled"] ~= false then
                    local y = ResolveAlertY(alert) * scale
                    if not hasRows then
                        minY, maxY, hasRows = y, y, true
                    else
                        if y < minY then minY = y end
                        if y > maxY then maxY = y end
                    end
                end
            end
        end
    end
    local rowHalf = math.max(18, math.floor(fontSize * 0.72 + 0.5))
    local halfExtent = math.max(math.abs(minY), math.abs(maxY)) + rowHalf
    local dynamicH = math.max(60, math.floor(halfExtent * 2 + 12))
    if moverFrame.SetDynamicHeight then
        moverFrame:SetDynamicHeight(dynamicH)
    end
    if moverFrame.RefreshTheme then moverFrame:RefreshTheme() end
    if moverFrame.RefreshCoords then moverFrame:RefreshCoords() end

    local showPetLane = (rawget(_G, "NemPetAlerts") ~= nil)
        or (mod and mod.specKey and PET_LANE_SPECS[mod.specKey] == true)
    if moverFrame.SetSiblingGuide then
        if showPetLane then
            moverFrame:SetSiblingGuide({
                y = 265,
                absolute = true,
                label = L["Nem: Pet Alerts Lane (Y: 265)"],
                color = { 0.67, 0.83, 0.45 },
            })
        else
            moverFrame:SetSiblingGuide(nil)
        end
    end
end

function NDA:CreateDisplayFrame()
    if displayFrame then return displayFrame end

    local f = CreateFrame("Frame", "NemDPSAlertsFrame", UIParent)
    f:SetSize(400, 150)
    f:SetPoint(CORE_DEFAULTS.point, ResolveRelativeFrame(CORE_DEFAULTS), CORE_DEFAULTS.relativePoint,
        CORE_DEFAULTS.x, CORE_DEFAULTS.y)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(false)

    displayFrame = f
    local db = self.db or CORE_DEFAULTS
    breathGroup = UI.CreateBreathingTierGroup(f, {
        flashStyle = db.flashStyle or "pulse",
        enabled = db.flash ~= false,
        autoPlay = false,
    })
    self.breathGroup = breathGroup

    -- SW3: Shared machined drag reticle (class-color border, dynamic height, center snap, coords, sibling lane)
    local m = UI.CreateMoverFrame(f, {
        name = "NemDPSAlertsMoverFrame",
        target = f,
        frameParent = UIParent,
        title = L["Nem: DPS Alerts"] .. "\n" .. L["Alert frame unlocked. Drag to reposition."],
        width = 400,
        height = 150,
        minHeight = 60,
        defaultY = CORE_DEFAULTS.y,
        strata = "DIALOG",
        fontPath = NDA.ResolveUIFont(),
        titleFontSize = 12,
        coordFontSize = 11,
        theme = self.GetClassTheme,
        snapThreshold = 3,
        onDragStop = function(point, relativeToName, relPoint, x, y)
            if NDA.db then
                NDA.db.point = point or "CENTER"
                NDA.db.relativeTo = relativeToName or "UIParent"
                NDA.db.relativePoint = relPoint or "CENTER"
                NDA.db.x = math.floor((x or 0) + 0.5)
                NDA.db.y = math.floor((y or 0) + 0.5)
            end
            if NDA.UpdateMoverLayout then NDA:UpdateMoverLayout() end
            if NDA.RefreshPreview then NDA.RefreshPreview() end
        end,
    })
    m:Hide()
    moverFrame = m
    self.moverFrame = m

    self:ApplyDisplaySettings()
    return f
end

function NDA:ApplyDisplaySettings()
    if not displayFrame then return end
    local db = self.db or CORE_DEFAULTS

    -- Restore saved frame anchor
    displayFrame:ClearAllPoints()
    displayFrame:SetPoint(
        db.point or "CENTER",
        ResolveRelativeFrame(db),
        db.relativePoint or "CENTER",
        db.x or 0,
        db.y or CORE_DEFAULTS.y
    )

    local fontSize = db.fontSize or 25
    local fontPath = ResolveFontPath(db.fontName)
    local fontOutline = db.fontOutline or "OUTLINE"
    local scale = fontSize / 25.0

    if moverFrame and moverFrame.text then
        UI.ApplyFont(moverFrame.text, NDA.ResolveUIFont(), 12, "OUTLINE")
        if moverFrame.coordFS then
            UI.ApplyFont(moverFrame.coordFS, NDA.ResolveUIFont(), 11, "OUTLINE")
        end
        moverFrame.text:SetText(L["Nem: DPS Alerts"] .. "\n" .. L["Alert frame unlocked. Drag to reposition."])
    end

    if breathGroup then
        lastBreathMask = nil
        breathGroup:Configure(db.flashStyle or "pulse", db.flash ~= false)
    end

    -- Re-anchor and restyle all active alert rows
    for key, row in pairs(alertRows) do
        UI.ApplyFont(row.text, fontPath, fontSize, fontOutline)
        local yOff = ResolveAlertY(row.alertDef) * scale
        row:ClearAllPoints()
        row:SetPoint("CENTER", displayFrame, "CENTER", 0, yOff)

        -- Apply color
        local col = (db.alertColors and db.alertColors[key]) or row.defaultColor or { r = 1, g = 1, b = 1 }
        row.text:SetTextColor(col.r or 1, col.g or 1, col.b or 1, 1)
        row._lastText = nil
        row._lastR, row._lastG, row._lastB = nil, nil, nil

        -- Update breathing tier attachment
        self:ApplyFlashAnimationToRow(row)
    end
    self:ApplyFlashStyle()
    self:UpdateMoverLayout()
    if self.RefreshPreview then self.RefreshPreview() end
end

local function BreathTierMask(activeTiers)
    if type(activeTiers) ~= "table" then return 0 end
    local mask = 0
    if activeTiers[1] then mask = mask + 1 end
    if activeTiers[2] then mask = mask + 2 end
    if activeTiers[3] then mask = mask + 4 end
    if activeTiers[4] then mask = mask + 8 end
    return mask
end

local function ActiveBreathTiersPlaying(group, activeTiers)
    local tiers = group and group.tiers
    if type(tiers) ~= "table" then return true end
    for tierId = 1, 4 do
        if activeTiers[tierId] then
            local entry = tiers[tierId]
            local ag = entry and entry.ag
            if ag and ag.IsPlaying and not ag:IsPlaying() then
                return false
            end
        end
    end
    return true
end

local function SyncBreathingPlayback(db, activeTiers, force)
    if not breathGroup then return end
    local style = (db and db.flashStyle) or "pulse"
    local enabled = (not db) or (db.flash ~= false)
    local mask = BreathTierMask(activeTiers)
    local shouldPlay = mask ~= 0 and enabled and style ~= "static"
    if not force
        and lastBreathGroup == breathGroup
        and lastBreathStyle == style
        and lastBreathEnabled == enabled
        and lastBreathMask == mask
        and (not shouldPlay or ActiveBreathTiersPlaying(breathGroup, activeTiers)) then
        return
    end
    lastBreathGroup = breathGroup
    lastBreathStyle = style
    lastBreathEnabled = enabled
    lastBreathMask = mask
    breathGroup:Configure(style, enabled)
    breathGroup:SyncActiveTiers(activeTiers)
    if shouldPlay then
        breathGroup:Play()
    else
        breathGroup:Stop()
    end
end

function NDA:ApplyFlashAnimationToRow(row)
    local db = self.db or CORE_DEFAULTS
    if breathGroup and row and row.alertDef then
        local tier = row.alertDef.priority or VOICE_PRIO_NORMAL
        lastBreathMask = nil
        breathGroup:AttachRow(row, tier)
        breathGroup:Configure(db.flashStyle or "pulse", db.flash ~= false)
        return
    end
    if row then
        local shouldPlay = (row.alertActive ~= false) and (not row.IsShown or row:IsShown())
        UI.ApplyBreathingAnimation(row, VOICE_PRIO_NORMAL, db.flashStyle or "pulse", db.flash ~= false, shouldPlay)
    end
end

function NDA:ApplyFlashStyle()
    local db = self.db or CORE_DEFAULTS
    if breathGroup then
        local activeTiers = {}
        for _, row in pairs(alertRows) do
            if row.alertActive == true then
                local tier = (row.alertDef and row.alertDef.priority) or VOICE_PRIO_NORMAL
                breathGroup:AttachRow(row, tier)
                activeTiers[tier] = true
            end
        end
        SyncBreathingPlayback(db, activeTiers, true)
    end
end

function NDA:GetOrCreateAlertRow(alertDef)
    local key = alertDef.key
    if alertRows[key] then return alertRows[key] end

    local db = self.db or CORE_DEFAULTS
    local fontSize = db.fontSize or 25
    local fontPath = ResolveFontPath(db.fontName)
    local fontOutline = db.fontOutline or "OUTLINE"
    local scale = fontSize / 25.0
    local tier = alertDef.priority or VOICE_PRIO_NORMAL
    local parentFrame = (breathGroup and breathGroup:GetTierFrame(tier)) or displayFrame

    local row = CreateFrame("Frame", nil, parentFrame)
    row:SetSize(400, 30)
    row.alertDef = alertDef
    row.defaultColor = alertDef.defaultColor or { r = 1, g = 1, b = 1 }
    row:SetPoint("CENTER", displayFrame, "CENTER", 0, ResolveAlertY(alertDef) * scale)
    if breathGroup then breathGroup:AttachRow(row, tier) end

    local txt = row:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    UI.ApplyFont(txt, fontPath, fontSize, fontOutline)
    txt:SetPoint("CENTER", row, "CENTER", 0, 0)
    txt:SetJustifyH("CENTER")
    txt:SetShadowOffset(2, -2)
    txt:SetWordWrap(false)
    row.text = txt

    row:Hide()
    alertRows[key] = row
    return row
end

-- The suite frames every on-screen alert in asterisks. Healer and Pet carry them
-- inside the authored alert strings; the DPS specs store the bare phrase, so the
-- frame is applied at the display boundary instead. It decorates the authored
-- default only -- a player's custom text is shown exactly as typed, matching the
-- siblings.
local function Decorate(text)
    if type(text) ~= "string" or text == "" then return text end
    return "* " .. text .. " *"
end

local function FormatChargeCapSuffix(db, mod, alert)
    if not db or db.showChargeCapCount == false then return nil end
    if not alert or alert.type ~= "charge-cap" then return nil end
    local tracker = mod and mod.trackers and mod.trackers.trackers and mod.trackers.trackers[alert.key]
    if not tracker or tracker.mode ~= "charge-cap" then return nil end
    local maximum = tracker.maxCharges
    if type(maximum) ~= "number" or maximum <= 1 or maximum % 1 ~= 0 then return nil end
    local current = tracker.currentCharges
    if type(current) == "number" and current >= 0 and current % 1 == 0 then
        return string.format("(%d/%d)", current, maximum)
    end
    return "(MAX)"
end

function NDA:ClearActiveAlerts()
    CancelAudioWake()
    CancelSuspendedOwner()
    cachedPresentation = nil
    for _, row in pairs(alertRows) do
        row.alertActive = false
        UI.DissolveFrame(row, { immediate = true })
        row:Hide()
    end
    SyncBreathingPlayback(self.db or CORE_DEFAULTS, {}, true)
    wipe(alertWasActive)
    singleAlertDisplayKey = nil
end

function NDA:UpdateAlertDisplay(activeAlerts, unknown)
    CancelAudioWake()
    if not self.db or not self.db.enabled then
        self:ClearActiveAlerts()
        return
    end

    local mod = self.activeModule
    if not mod or not mod.alerts then
        self:ClearActiveAlerts()
        return
    end

    local scratch = NDA._displayScratch
    local activeSet = scratch.activeSet
    local observedSet = scratch.observedSet
    wipe(activeSet)
    wipe(observedSet)
    if activeAlerts then
        for _, k in ipairs(activeAlerts) do
            if type(k) == "table" and k.key then
                activeSet[k.key] = true
            elseif type(k) == "string" then
                activeSet[k] = true
            end
        end
    end

    local db = self.db
    -- Plain event-maintained evidence only; expiry callbacks do not Evaluate.
    -- Invariant: module:Evaluate allocates fresh `active` and `state.unknown`
    -- tables each run (and Forever's wrapper only writes during Evaluate), and
    -- nothing mutates either table post-call; holding direct references avoids
    -- per-update CopyTable garbage while keeping a fresh outer table for the
    -- staleness identity check after PlayAlertSound.
    cachedPresentation = { module = mod, db = db, active = activeAlerts, unknown = unknown }
    local presentation, moduleState = cachedPresentation, mod.state
    for key in pairs(activeSet) do observedSet[key] = true end
    if db.singleAlertMode then
        local incumbent = singleAlertDisplayKey
        local reserved = incumbent and not activeSet[incumbent] and unknown and unknown[incumbent]
            and db[incumbent .. "Enabled"] ~= false
        if reserved then
            if not suspendedUntil then
                suspendedUntil = GetTime() + 2.0
                local generation = presentationGeneration
                suspendedTimer = C_Timer.NewTimer(2.0, function()
                    if generation ~= presentationGeneration then return end
                    suspendedTimer = nil
                    ReplayPresentation()
                end)
            end
            reserved = GetTime() < suspendedUntil
        else
            CancelSuspendedOwner()
        end
        local selected, selectedRank
        local held
        for index, alert in ipairs(mod.alerts) do
            local key = alert.key
            if activeSet[key] and db[key .. "Enabled"] ~= false then
                local rank = alert.rank or (1000 + index)
                if not selectedRank or rank < selectedRank then
                    selected, selectedRank = alert, rank
                end
                if key == incumbent then
                    held = alert
                end
            end
        end
        if held then selected = held end
        if reserved then selected = nil end
        wipe(activeSet)
        if selected then
            activeSet[selected.key] = true
        end
        if not reserved then CancelSuspendedOwner() end
        singleAlertDisplayKey = reserved and incumbent or (selected and selected.key or nil)
    else
        CancelSuspendedOwner()
        singleAlertDisplayKey = nil
    end

    local soundCandidates = nil
    local activeTiers = scratch.activeTiers
    wipe(activeTiers)
    for alertIndex, alert in ipairs(mod.alerts) do
        local key = alert.key
        local isEnabled = (db[alert._enabledKey or (key .. "Enabled")] ~= false)
        local isActive = activeSet[key] and isEnabled

        local row = self:GetOrCreateAlertRow(alert)
        if isActive then
            row.alertActive = true
            local tier = alert.priority or VOICE_PRIO_NORMAL
            if breathGroup then
                breathGroup:AttachRow(row, tier)
                activeTiers[tier] = true
            end

            if not alertWasActive[key] and HasEnabledAlertSound(db, alert) then
                soundCandidates = soundCandidates or {}
                soundCandidates[#soundCandidates + 1] = {
                    alert = alert,
                    priority = tier,
                    rank = db.singleAlertMode and not self.testMode and alert.rank or nil,
                    order = alertIndex,
                }
            end
            local customText = db[alert._alertTextKey or (key .. "AlertText")]
            local displayText
            if customText and customText ~= "" then
                displayText = customText
            else
                local baseText = GetAlertString(alert, "text")
                local suffix = (not self.testMode) and FormatChargeCapSuffix(db, mod, alert) or nil
                displayText = Decorate(suffix and (baseText .. " " .. suffix) or baseText)
            end
            if row._lastText ~= displayText then
                row.text:SetText(displayText)
                row._lastText = displayText
            end

            local col = (db.alertColors and db.alertColors[key]) or alert.defaultColor or { r = 1, g = 1, b = 1 }
            local r, g, b = col.r or 1, col.g or 1, col.b or 1
            if row._lastR ~= r or row._lastG ~= g or row._lastB ~= b then
                row.text:SetTextColor(r, g, b, 1)
                row._lastR, row._lastG, row._lastB = r, g, b
            end

            if not row:IsShown() or UI.IsFrameDissolving(row) then
                UI.RiseFrame(row)
            end
        else
            row.alertActive = false
            local isUnknown = (unknown and unknown[key] == true)
            if row:IsShown() then
                if isUnknown then
                    UI.DissolveFrame(row, { immediate = true })
                elseif not UI.IsFrameDissolving(row) then
                    UI.DissolveFrame(row)
                end
            end
        end
    end
    SyncBreathingPlayback(db, activeTiers)

    for key in pairs(alertWasActive) do
        if not observedSet[key] and not (unknown and unknown[key]) then alertWasActive[key] = nil end
    end


    if soundCandidates and #soundCandidates > 0 and not self.testMode then
        table.sort(soundCandidates, function(left, right)
            if left.priority == right.priority then return left.order < right.order end
            return left.priority > right.priority
        end)
        voiceQueue.pendingPriority = ClampVoicePriority(soundCandidates[1].priority)
        -- A higher-priority cue can be locally throttled or otherwise fail to
        -- dispatch. Let the next newly-rising audible alert use the slot rather
        -- than latching every candidate silent for the rest of this rise.
        local highestDeferred = 0
        for _, candidate in ipairs(soundCandidates) do
            local played, deadline = self:PlayAlertSound(candidate.alert.key, candidate.rank)
            -- A reentrant peer/module callback may have resolved/replaced this batch.
            if cachedPresentation ~= presentation or self.db ~= db or self.activeModule ~= mod
                or mod.state ~= moduleState or not db.enabled or self.testMode or self.runtimeDead then return end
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
end

-------------------------------------------------------------------------------
-- Test Mode & Preview Engine
-------------------------------------------------------------------------------
NDA.testMode = false
NDA.suppressCueUntil = 0
local testTicker = nil

function NDA:ToggleTestMode()
    if self.testMode then
        self:StopTestMode()
    else
        self:StartTestMode()
    end
end

function NDA:StartTestMode()
    local ok, dead = pcall(UnitIsDeadOrGhost, "player")
    if self.runtimeDead or not ok or AccessibleOrNil(dead) ~= false then return end
    if InCombatLockdown and InCombatLockdown() then
        Msg(L["Test mode is unavailable during combat."])
        return
    end
    if not self.db or not self.db.enabled then
        Msg(L["Addon is disabled. Use /nda on first."])
        return
    end

    local mod = self.activeModule
    if not mod or not mod.alerts or #mod.alerts == 0 then
        Msg(L["No supported DPS spec active."])
        return
    end

    if testTicker then testTicker:Cancel(); testTicker = nil end
    self:ClearVoiceQueue()
    self:ClearActiveAlerts()
    self.testMode = true
    Msg(L["Test mode active."])

    local enabledCount = 0
    for _, a in ipairs(mod.alerts) do
        if not a.noTest and self.db and self.db[a.key .. "Enabled"] ~= false then
            enabledCount = enabledCount + 1
        end
    end

    if enabledCount == 0 then
        self:StopTestMode()
        return
    end

    local function RefreshTestAlerts()
        if not NDA.testMode or NDA.activeModule ~= mod then return end
        NDA:EvaluateCurrentSpec()
    end

    RefreshTestAlerts()
    if C_Timer and C_Timer.NewTicker then
        -- lint:allow: user-started visual test preview
        testTicker = C_Timer.NewTicker(0.1, RefreshTestAlerts)
    end

    if self.panel and self.panel.RefreshButtons then
        self.panel:RefreshButtons()
    end
end

function NDA:StopTestMode(suppressEvaluate)
    if not self.testMode and not testTicker then return end
    self.testMode = false
    if testTicker then
        testTicker:Cancel()
        testTicker = nil
    end
    self.suppressCueUntil = (GetTime and GetTime() or 0) + 1.0
    Msg(L["Test mode stopped."])
    self:ClearVoiceQueue()
    self:ClearActiveAlerts()
    if not suppressEvaluate then self:EvaluateCurrentSpec() end

    if self.panel and self.panel.RefreshButtons then
        self.panel:RefreshButtons()
    end
end

function NDA:DisableRuntime()
    self:CancelEvaluate()
    self.inPetBattle = false
    local module = self.activeModule
    if module and module.OnDeactivate then
        SafeCall("OnDeactivate:" .. tostring(module.specKey), module.OnDeactivate, module, self.db)
    end
    if self.RefreshModuleEvents then self:RefreshModuleEvents() end
    if self.testMode or testTicker then self:StopTestMode() end
    self:ClearVoiceQueue()
    self:ClearActiveAlerts()
end

function NDA:SetEnabled(enabled)
    if not self.db then return false end
    self.db.enabled = enabled == true
    if self.db.enabled then
        if self.Forever then
            self:ActivateSpec(NDA.GetSpecID(false))
        else
            self:ActivateSpec(self.activeSpec or NDA.GetSpecID())
        end
    else
        self:DisableRuntime()
    end
    return self.db.enabled
end

function NDA:SetFrameUnlocked(unlocked)
    if not moverFrame then return end
    self.frameUnlocked = unlocked == true
    if self.frameUnlocked then
        self:UpdateMoverLayout()
        moverFrame:Show()
        Msg(L["Alert frame unlocked. Drag to reposition."])
    else
        moverFrame:Hide()
        Msg(L["Alert frame locked."])
    end

    if self.panel and self.panel.RefreshButtons then
        self.panel:RefreshButtons()
    end
    if self.RefreshPreview then self.RefreshPreview() end
end

function NDA:ToggleLockFrame()
    self:SetFrameUnlocked(not self.frameUnlocked)
end

function NDA:CenterFramePosition()
    if not displayFrame then return end
    displayFrame:ClearAllPoints()
    displayFrame:SetPoint(CORE_DEFAULTS.point, UIParent, CORE_DEFAULTS.relativePoint,
        CORE_DEFAULTS.x, CORE_DEFAULTS.y)
    if self.db then
        self.db.x = CORE_DEFAULTS.x
        self.db.y = CORE_DEFAULTS.y
        self.db.point = CORE_DEFAULTS.point
        self.db.relativePoint = CORE_DEFAULTS.relativePoint
        self.db.relativeTo = CORE_DEFAULTS.relativeTo
    end
    if self.UpdateMoverLayout then self:UpdateMoverLayout() end
    if self.RefreshPreview then self.RefreshPreview() end
    Msg(L["Alert position reset to center."])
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
local NDA_LOGO         = NDA_MEDIA .. "logo"
local NDA_EMBLEM_FRAME = NDA_MEDIA .. "emblem-frame"
local NDA_EMBLEM_MARK  = NDA_MEDIA .. "emblem-mark"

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

function NDA:BuildOptionsPanel()
    if self.panel then return self.panel end

    local PAL = UI.PALETTE
    local panel = UI:CreatePanel({
        floating        = true,
        width           = 880,
        height          = 600,
        frameName       = "NemDPSAlertsOptionsPanel",
        name            = L["Nem: DPS Alerts"] or "Nem: DPS Alerts",
        title           = L["Nem: DPS Alerts"] or "Nem: DPS Alerts",
        version         = self.VERSION,
        slashHint       = "/nda",
        logo            = NDA_LOGO,
        emblemFrame     = NDA_EMBLEM_FRAME,
        emblemMark      = NDA_EMBLEM_MARK,
        description     = L["High-visibility rotational alerts, short cooldown readiness, resource caps, and voice cues for all 27 DPS specializations. Type /nda to open options."],
        stubDescription = L["Opens in a movable dark-slate window so Blizzard's Settings menu never covers your combat HUD while positioning or testing alerts."],
        openButtonText  = L["Open Configuration"],
        slashCommands   = {
            { "/nda",        L["Open options"] },
            { "/nda test",   L["Toggle test mode"] },
            { "/nda toggle", L["Toggle on/off"] },
            { "/nda reset",  L["Reset current profile settings"] },
        },
        theme           = self.GetClassTheme,
        uiFont          = self.ResolveUIFont,
    })
    self.panel = panel
    self.uiPanel = panel
    self.optionsPanel = panel.root

    local previewAlertKey = nil
    local function DefaultPreviewAlertKey(mod)
        if not mod or not mod.alerts then return nil end
        local db = NDA.db or CORE_DEFAULTS
        for _, alert in ipairs(mod.alerts) do
            if not alert.noTest and db[alert.key .. "Enabled"] ~= false then
                return alert.key
            end
        end
        return mod.alerts[1] and mod.alerts[1].key or nil
    end

    local function FindAlertByKey(mod, key)
        if not mod or not mod.alerts or not key then return nil end
        for _, alert in ipairs(mod.alerts) do
            if alert.key == key then return alert end
        end
        return nil
    end

    local function PlayPreviewCue(focusedKey)
        local mod = NDA.activeModule
        if not mod or not mod.alerts then return end
        local db = NDA.db or CORE_DEFAULTS
        local targetAlert = FindAlertByKey(mod, focusedKey)
            or FindAlertByKey(mod, previewAlertKey)
            or FindAlertByKey(mod, DefaultPreviewAlertKey(mod))
        if not targetAlert or targetAlert.noSound then return end
        local soundName = NormalizeSoundName((db[targetAlert.key .. "SoundName"]) or targetAlert.defaultSound)
        if not soundName or soundName == "" or soundName == "None" or soundName == "Mute" then return end
        PlaySoundFile(GetSoundPath(soundName), db.soundChannel or CORE_DEFAULTS.soundChannel)
    end

    -- Collapsible Live HUD Preview (Tactical Calibration Stage + SW3 audible spotlight)
    local preview = panel:CreateHudPreview({
        height               = 96,
        collapseText         = L["Collapse"],
        expandText           = L["Expand"],
        steadyText           = L["Steady Inspect"],
        resumeText           = L["Resume Pulse"],
        cueText              = L["Play Cue"],
        focusLabel           = L["Live Stack"],
        onPlayCue            = PlayPreviewCue,
        defaultCollapsedTabs = { [3] = true, [4] = true },
    })

    local OUTLINE_OPTIONS = {
        { text = L["None"],          value = "" },
        { text = L["Outline"],       value = "OUTLINE" },
        { text = L["Thick Outline"], value = "THICKOUTLINE" },
    }
    local function OutlineText()
        local current = (NDA.db and NDA.db.fontOutline) or CORE_DEFAULTS.fontOutline
        for _, option in ipairs(OUTLINE_OPTIONS) do
            if option.value == current then return option.text end
        end
        return L["Outline"]
    end

    local function CurrentFlashMode()
        if NDA.db and NDA.db.flash == false then return "static" end
        return (NDA.db and NDA.db.flashStyle) == "fade" and "fade" or "pulse"
    end
    local FLASH_MODES = {
        { text = L["Intense Pulse"], value = "pulse" },
        { text = L["Subtle Fade"],   value = "fade" },
        { text = L["Static"],        value = "static" },
    }
    local function FlashStyleText()
        local current = CurrentFlashMode()
        for _, mode in ipairs(FLASH_MODES) do
            if mode.value == current then return mode.text end
        end
        return L["Intense Pulse"]
    end

    local function UpdatePreview()
        if not preview then return end
        local db = NDA.db or CORE_DEFAULTS
        local mod = NDA.activeModule
        local previewLines = {}
        local focusedKey = previewAlertKey or DefaultPreviewAlertKey(mod)
        local focusLabel = L["Live Stack"]
        if mod and mod.alerts then
            if previewAlertKey then
                local focusedAlert = FindAlertByKey(mod, previewAlertKey)
                if focusedAlert then
                    local savedText = db[focusedAlert.key .. "AlertText"]
                    local col = (db.alertColors and db.alertColors[focusedAlert.key])
                        or focusedAlert.defaultColor or { r = 1, g = 1, b = 1 }
                    previewLines[1] = {
                        text     = (savedText and savedText ~= "") and savedText or Decorate(GetAlertString(focusedAlert, "text")),
                        color    = col,
                        priority = focusedAlert.priority or VOICE_PRIO_NORMAL,
                    }
                    focusLabel = GetAlertString(focusedAlert, "label")
                end
            end
            if #previewLines == 0 then
                local limit = db.singleAlertMode and 1 or 3
                for _, alert in ipairs(mod.alerts) do
                    if not alert.noTest and db[alert.key .. "Enabled"] ~= false then
                        local savedText = db[alert.key .. "AlertText"]
                        local col = (db.alertColors and db.alertColors[alert.key])
                            or alert.defaultColor or { r = 1, g = 1, b = 1 }
                        previewLines[#previewLines + 1] = {
                            text     = (savedText and savedText ~= "") and savedText or Decorate(GetAlertString(alert, "text")),
                            color    = col,
                            priority = alert.priority or VOICE_PRIO_NORMAL,
                        }
                        if #previewLines == 1 and db.singleAlertMode then
                            focusLabel = GetAlertString(alert, "label")
                        end
                        if #previewLines >= limit then break end
                    end
                end
            end
        end
        local yVal = db.y or CORE_DEFAULTS.y
        preview:Update({
            fontPath   = ResolveFontPath(db.fontName),
            fontSize   = db.fontSize or 25,
            fontFlags  = db.fontOutline or "OUTLINE",
            flash      = db.flash ~= false,
            flashStyle = db.flashStyle or "pulse",
            unlocked   = NDA.frameUnlocked and true or false,
            focusLabel = focusLabel,
            focusedRow = focusedKey,
            summary    = string.format("%s · %s · %dpx · %s · %s",
                L["Live HUD"], db.fontName or NDA.DEFAULT_FONT_NAME,
                db.fontSize or 25, OutlineText(), FlashStyleText()),
            anchorText = string.format("%s (%d, %s%d)",
                db.point or "CENTER", db.x or 0, yVal >= 0 and "+" or "", yVal),
            lines      = previewLines,
        })
    end
    self.RefreshPreview = UpdatePreview

    -- Sidebar Navigation (4 tabs) + Pinned Quick Toggles
    local _, tabAlerts = panel:AddTab(L["Alerts"] or "Alerts")
    local _, tabDisp   = panel:AddTab(L["Display"] or "Display")
    local _, tabAud    = panel:AddTab(L["Audio"] or "Audio")
    local _, tabPro    = panel:AddTab(L["Profiles"] or "Profiles")

    local syncSingleToggles
    local refreshActiveOffsetBoxes

    local swQuickEnable = panel:AddQuickToggle({
        label = L["Enable Addon"],
        get   = function() return NDA.db and NDA.db.enabled end,
        set   = function(v)
            NDA:SetEnabled(v)
            UpdatePreview()
        end,
    })
    panel._ndaEnableCheckbox = swQuickEnable

    local swQuickCombat = panel:AddQuickToggle({
        label = L["Combat Only"],
        get   = function() return NDA.db and NDA.db.combatOnly end,
        set   = function(v)
            if NDA.db then
                NDA.db.combatOnly = v and true or false
                NDA:EvaluateCurrentSpec()
                UpdatePreview()
            end
        end,
    })

    local swQuickSingle = panel:AddQuickToggle({
        label = L["Single Alert Mode"],
        get   = function() return NDA.db and NDA.db.singleAlertMode end,
        set   = function(v)
            if not NDA.db then return end
            NDA.db.singleAlertMode = v and true or false
            if syncSingleToggles then syncSingleToggles() end
            if refreshActiveOffsetBoxes then refreshActiveOffsetBoxes() end
            NDA:ApplyDisplaySettings()
            NDA:EvaluateCurrentSpec()
            UpdatePreview()
        end,
    })

    syncSingleToggles = function()
        if swQuickSingle then swQuickSingle:Refresh() end
    end

    -- Tab 2: Display (Bounded 560px Sparse Form)
    local dispContent = tabDisp.content
    local typoCard = panel:Card(dispContent, {
        title    = L["HUD Typography"],
        subtitle = L["Gotham Narrow Ultra default"],
        maxWidth = 560,
    })
    typoCard:SetPoint("TOPLEFT", dispContent, "TOPLEFT", 0, 0)

    local tb = typoCard.body
    local function WhiteRowLabel(parent, text, y, maxWidth)
        local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 2, y)
        if maxWidth and fs.SetWidth then fs:SetWidth(maxWidth) end
        if fs.SetJustifyH then fs:SetJustifyH("LEFT") end
        if fs.SetWordWrap then fs:SetWordWrap(false) end
        fs:SetText(text)
        fs:SetTextColor(1, 1, 1, 1)
        panel:Reface(fs, 12, "")
        return fs
    end

    -- R3-7: unified 264px column width giving 3-segment controls >= 10px side padding while aligning one crisp right edge
    local CTRL_X = 152
    local CTRL_W = 264

    -- Alert Font (Flat scrollable LSM visual-preview dropdown)
    WhiteRowLabel(tb, L["Alert Font"] or "Alert Font", -6)
    local function GetFontItems()
        local fonts = {}
        for _, font in ipairs(BUNDLED_FONTS) do fonts[font.name] = font.path end
        if LSM and LSM.HashTable then
            local mediaType = LSM.MediaType and LSM.MediaType.FONT or "font"
            local ok, sharedFonts = pcall(LSM.HashTable, LSM, mediaType)
            if ok and type(sharedFonts) == "table" then
                for name, path in pairs(sharedFonts) do
                    if name ~= "Friz Quadrata TT" and type(path) == "string" then
                        if not fonts[name] then fonts[name] = path:gsub("/", "\\") end
                    end
                end
            end
        end
        local current = NDA.db and NDA.db.fontName
        if current and not fonts[current] then fonts[current] = ResolveFontPath(current) end
        local names = {}
        for name in pairs(fonts) do names[#names + 1] = name end
        table.sort(names)
        local items = {}
        for _, fontName in ipairs(names) do
            items[#items + 1] = { text = fontName, value = fontName, font = fonts[fontName] }
        end
        return items
    end
    local fontDD = panel:FlatDropdown(tb, {
        name      = "NemDPSAlertsFontDrop",
        width     = CTRL_W,
        height    = 24,
        menuWidth = CTRL_W,
        itemsFn   = GetFontItems,
        get       = function() return (NDA.db and NDA.db.fontName) or CORE_DEFAULTS.fontName end,
        set       = function(name)
            if NDA.db then
                NDA.db.fontName = name
                NDA:ApplyDisplaySettings()
                UpdatePreview()
            end
        end,
    })
    fontDD:SetPoint("TOPLEFT", tb, "TOPLEFT", CTRL_X, -2)
    fontDD.GetDefaultText = function(dd) return dd:GetText() end
    self.fontDropdown = fontDD

    -- Font Size (FillSlider)
    WhiteRowLabel(tb, L["Font Size"] or "Font Size", -38)
    local fontSizeSlider = panel:FillSlider(tb, {
        min   = 1,
        max   = 100,
        step  = 1,
        width = CTRL_W,
        get   = function() return NDA.db and NDA.db.fontSize or 25 end,
        set   = function(v)
            if NDA.db then
                NDA.db.fontSize = math.floor(v + 0.5)
                NDA:ApplyDisplaySettings()
                UpdatePreview()
            end
        end,
    })
    fontSizeSlider:SetPoint("TOPLEFT", tb, "TOPLEFT", CTRL_X, -34)

    -- Font Outline (SegmentedControl aligned cleanly to CTRL_W)
    WhiteRowLabel(tb, L["Font Outline"] or "Font Outline", -70)
    local segOutline
    local function SetFontOutline(value)
        if not NDA.db then return end
        NDA.db.fontOutline = value
        if segOutline and segOutline.Refresh then segOutline:Refresh() end
        NDA:ApplyDisplaySettings()
        UpdatePreview()
    end
    segOutline = panel:SegmentedControl(tb, {
        width = CTRL_W,
        height = 24,
        items = OUTLINE_OPTIONS,
        get   = function() return (NDA.db and NDA.db.fontOutline) or CORE_DEFAULTS.fontOutline end,
        set   = SetFontOutline,
    })
    segOutline:SetPoint("TOPLEFT", tb, "TOPLEFT", CTRL_X, -66)
    segOutline.GetDefaultText = OutlineText

    -- Flash Style (SegmentedControl aligned cleanly to CTRL_W)
    WhiteRowLabel(tb, L["Flash Style"] or "Flash Style", -102)
    local segFlash
    local function SetFlashMode(value)
        if not NDA.db then return end
        NDA.db.flash = value ~= "static"
        if value == "fade" or value == "pulse" then NDA.db.flashStyle = value end
        if segFlash and segFlash.Refresh then segFlash:Refresh() end
        NDA:ApplyFlashStyle()
        UpdatePreview()
    end
    segFlash = panel:SegmentedControl(tb, {
        width = CTRL_W,
        height = 24,
        items = FLASH_MODES,
        get   = CurrentFlashMode,
        set   = SetFlashMode,
    })
    segFlash:SetPoint("TOPLEFT", tb, "TOPLEFT", CTRL_X, -98)
    segFlash.GetDefaultText = FlashStyleText
    local typoH = typoCard:FitHeight(124)

    -- Localization card (Single Alert Mode lives strictly in sidebar)
    local behCard = panel:Card(dispContent, {
        title    = L["Localization"],
        maxWidth = 560,
    })
    behCard:SetPoint("TOPLEFT", typoCard, "BOTTOMLEFT", 0, -10)

    local bb = behCard.body
    WhiteRowLabel(bb, L["Language"] or "Language", -6)
    local function LanguageText()
        local selected = (NDA.db and NDA.db.localeOverride) or "auto"
        if selected == "auto" then return L["Auto (client default)"] or "Auto (client default)" end
        return L:GetDisplayName(selected)
    end
    local langDD = panel:FlatDropdown(bb, {
        name    = "NemDPSAlertsLangDrop",
        width   = CTRL_W,
        height  = 24,
        getText = LanguageText,
        get     = function() return (NDA.db and NDA.db.localeOverride) or "auto" end,
        itemsFn = function()
            local items = {
                { text = L["Auto (client default)"] or "Auto (client default)", value = "auto" },
            }
            for _, loc in ipairs(L:GetAvailableLocales()) do
                items[#items + 1] = { text = loc.Name, value = loc.Key }
            end
            return items
        end,
        set     = function(localeKey)
            if NDA.db then
                NDA.db.localeOverride = localeKey
                ReloadUI()
            end
        end,
    })
    langDD:SetPoint("TOPLEFT", bb, "TOPLEFT", CTRL_X, -2)
    langDD.GetDefaultText = LanguageText
    local behH = behCard:FitHeight(28)

    local resCard = panel:Card(dispContent, {
        title    = L["Alert Behavior"],
        maxWidth = 560,
    })
    resCard:SetPoint("TOPLEFT", behCard, "BOTTOMLEFT", 0, -10)
    local rb = resCard.body
    -- G7: Wide 244px label column prevents localized label-over-switch collisions across all 11 locales.
    local RES_CTRL_X = 256
    local RES_LABEL_W = RES_CTRL_X - 12
    WhiteRowLabel(rb, L["Resource Cap Buffer"], -6, RES_LABEL_W)
    local CAP_BUFFER_OPTIONS = {
        { text = L["At Cap (0)"],  value = 0 },
        { text = L["1 Below Cap"], value = 1 },
    }
    local segCapBuffer
    local function SetResourceCapBuffer(value)
        if not NDA.db then return end
        NDA.db.resourceCapBuffer = (value == 1) and 1 or 0
        if segCapBuffer and segCapBuffer.Refresh then segCapBuffer:Refresh() end
        NDA:EvaluateCurrentSpec()
    end
    segCapBuffer = panel:SegmentedControl(rb, {
        width = CTRL_W,
        height = 24,
        items = CAP_BUFFER_OPTIONS,
        get   = function() return (NDA.db and NDA.db.resourceCapBuffer == 1) and 1 or 0 end,
        set   = SetResourceCapBuffer,
    })
    segCapBuffer:SetPoint("TOPLEFT", rb, "TOPLEFT", RES_CTRL_X, -2)

    local townLabel = WhiteRowLabel(rb, L["Disable Alerts in Town"], -38, RES_LABEL_W)
    local function ShowTownTooltip(owner)
        if not GameTooltip or not GameTooltip.SetOwner then return end
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Disable Alerts in Town"], 1, 1, 1)
        GameTooltip:AddLine(
            L["Suppresses alerts while in a rested city or inn (including capital-city training dummies)."],
            nil, nil, nil, true)
        GameTooltip:Show()
    end
    local disableInTownCheck = panel:ToggleSwitch(rb, {
        get = function() return NDA.db and NDA.db.disableInTown == true end,
        set = function(v)
            if NDA.db then
                NDA.db.disableInTown = v and true or false
                NDA:EvaluateCurrentSpec()
            end
        end,
    })
    disableInTownCheck:SetPoint("TOPLEFT", rb, "TOPLEFT", RES_CTRL_X, -38)
    disableInTownCheck:HookScript("OnEnter", ShowTownTooltip)
    disableInTownCheck:HookScript("OnLeave", function() if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end end)
    local townHit = CreateFrame("Frame", nil, rb)
    townHit:SetPoint("TOPLEFT", townLabel, "TOPLEFT", 0, 2)
    townHit:SetSize(RES_LABEL_W, 20)
    townHit:EnableMouse(true)
    townHit:SetScript("OnEnter", ShowTownTooltip)
    townHit:SetScript("OnLeave", function() if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end end)

    WhiteRowLabel(rb, L["Show Charge-Cap Count"], -70, RES_LABEL_W)
    local showChargeCapCheck = panel:ToggleSwitch(rb, {
        get = function() return NDA.db and NDA.db.showChargeCapCount ~= false end,
        set = function(v)
            if NDA.db then
                NDA.db.showChargeCapCount = v and true or false
                NDA:EvaluateCurrentSpec()
                UpdatePreview()
            end
        end,
    })
    showChargeCapCheck:SetPoint("TOPLEFT", rb, "TOPLEFT", RES_CTRL_X, -70)
    local resH = resCard:FitHeight(92)
    tabDisp.scroll:SetContentHeight(typoH + behH + resH + 30)

    -- Tab 3: Audio (Bounded 560px Sparse Form + Sleek Horizontal Priority Legend)
    local audContent = tabAud.content
    local audCard = panel:Card(audContent, {
        title    = L["Global Audio Settings"],
        maxWidth = 560,
    })
    audCard:SetPoint("TOPLEFT", audContent, "TOPLEFT", 0, 0)

    local ab = audCard.body
    local AUD_CTRL_X = 270
    local AUD_LABEL_W = AUD_CTRL_X - 12
    WhiteRowLabel(ab, L["Enable Voice Alerts"], -5, AUD_LABEL_W)
    local voiceEnabledCheck = panel:ToggleSwitch(ab, {
        get = function() return NDA.db and NDA.db.voiceEnabled end,
        set = function(v)
            if NDA.db then NDA.db.voiceEnabled = v and true or false end
        end,
    })
    voiceEnabledCheck:SetPoint("TOPLEFT", ab, "TOPLEFT", AUD_CTRL_X, -5)

    local CHANNELS = {
        { text = L["Master"],   value = "Master" },
        { text = L["Music"],    value = "Music" },
        { text = L["Effects"],  value = "SFX" },
        { text = L["Ambience"], value = "Ambience" },
        { text = L["Dialog"],   value = "Dialog" },
    }
    local function SoundChannelText()
        local current = (NDA.db and NDA.db.soundChannel) or CORE_DEFAULTS.soundChannel
        for _, channel in ipairs(CHANNELS) do
            if channel.value == current then return channel.text end
        end
        return L["Master"]
    end
    WhiteRowLabel(ab, L["Output Channel"] or "Output Channel", -37, AUD_LABEL_W)
    local soundChannelDD
    local function SetSoundChannel(value)
        if not NDA.db then return end
        NDA.db.soundChannel = value
        if soundChannelDD and soundChannelDD.Refresh then soundChannelDD:Refresh() end
    end
    soundChannelDD = panel:FlatDropdown(ab, {
        name   = "NemDPSAlertsSoundChannelDrop",
        width  = 220,
        height = 24,
        items  = CHANNELS,
        get    = function() return (NDA.db and NDA.db.soundChannel) or CORE_DEFAULTS.soundChannel end,
        set    = SetSoundChannel,
    })
    soundChannelDD:SetPoint("TOPLEFT", ab, "TOPLEFT", AUD_CTRL_X, -33)
    soundChannelDD.GetDefaultText = SoundChannelText

    WhiteRowLabel(ab, L["Mute Already-Ready Spells on Pull"], -69, AUD_LABEL_W)
    local muteReadyOnPullCheck = panel:ToggleSwitch(ab, {
        get = function() return NDA.db and NDA.db.muteReadyOnPull ~= false end,
        set = function(v)
            if NDA.db then NDA.db.muteReadyOnPull = v and true or false end
        end,
    })
    muteReadyOnPullCheck:SetPoint("TOPLEFT", ab, "TOPLEFT", AUD_CTRL_X, -69)

    WhiteRowLabel(ab, L["Mute Voice in Solo World"], -101, AUD_LABEL_W)
    local muteSoloWorldCheck = panel:ToggleSwitch(ab, {
        get = function() return NDA.db and NDA.db.muteVoiceInSoloWorld == true end,
        set = function(v)
            if NDA.db then NDA.db.muteVoiceInSoloWorld = v and true or false end
        end,
    })
    muteSoloWorldCheck:SetPoint("TOPLEFT", ab, "TOPLEFT", AUD_CTRL_X, -101)
    local audH = audCard:FitHeight(124)

    -- M9 / P1: Sleek non-editable 4-column horizontal priority legend strips spanning full card width with 16px margins
    local prioCard = panel:Card(audContent, {
        title    = L["Voice Queue Priority Reference"],
        subtitle = L["Higher plays first · Shared pacing for all cues"],
    })
    prioCard:SetPoint("TOPLEFT", audCard, "BOTTOMLEFT", 0, -10)
    prioCard:SetPoint("TOPRIGHT", audCard, "BOTTOMRIGHT", 0, -10)

    local pb = prioCard.body
    local TIERS = {
        { name = "CRITICAL (4)", desc = L["Highest priority"], bar = { 0.94, 0.35, 0.35 }, title = { 1.0,  0.54, 0.54 } },
        { name = "HIGH (3)",     desc = L["Urgent / CC"],     bar = { 0.96, 0.68, 0.28 }, title = { 1.0,  0.76, 0.42 } },
        { name = "NORMAL (2)",   desc = L["Standard alerts"], bar = { 0.72, 0.78, 0.88 }, title = { 0.88, 0.91, 0.96 } },
        { name = "LOW (1)",      desc = L["Maintenance"],     bar = { 0.44, 0.50, 0.60 }, title = { 0.58, 0.64, 0.72 } },
    }
    local tierCols = {}
    for i, tier in ipairs(TIERS) do
        tierCols[i] = panel:PriorityLegendStrip(pb, {
            name   = tier.name,
            desc   = tier.desc,
            bar    = tier.bar,
            title  = tier.title,
            height = 38,
        })
    end
    local function LayoutPriorityLegend()
        local pw = audContent.GetWidth and audContent:GetWidth() or 0
        local cardW = prioCard.GetWidth and prioCard:GetWidth() or 0
        if pw and pw >= 160 and (not cardW or cardW < 160 or cardW ~= pw) then
            if prioCard.SetWidth then prioCard:SetWidth(pw) end
            cardW = pw
        end
        local pbW = pb.GetWidth and pb:GetWidth() or 0
        local innerW
        if cardW and cardW >= 160 then
            innerW = cardW - 32
        elseif pbW and pbW >= 128 then
            innerW = pbW - 8
        else
            innerW = 648
        end
        local gap = 8
        local padX = 4 -- card.body is inset 12px; +4px = crisp 16px left/right card margins
        local tileW = math.floor((innerW - 3 * gap) / 4)
        for i, col in ipairs(tierCols) do
            local w = (i == 4) and (innerW - (tileW + gap) * 3) or tileW
            col:SetWidth(w)
            col:ClearAllPoints()
            col:SetPoint("TOPLEFT", pb, "TOPLEFT", padX + (i - 1) * (tileW + gap), 0)
        end
    end
    LayoutPriorityLegend()
    pb:HookScript("OnSizeChanged", LayoutPriorityLegend)
    prioCard:HookScript("OnSizeChanged", LayoutPriorityLegend)
    audContent:HookScript("OnSizeChanged", LayoutPriorityLegend)
    local prioH = prioCard:FitHeight(38)
    tabAud.scroll:SetContentHeight(audH + prioH + 20)

    function panel:RefreshGlobalControls()
        if swQuickEnable and swQuickEnable.Refresh then swQuickEnable:Refresh() end
        if swQuickCombat and swQuickCombat.Refresh then swQuickCombat:Refresh() end
        if syncSingleToggles then syncSingleToggles() end
        if voiceEnabledCheck and voiceEnabledCheck.Refresh then voiceEnabledCheck:Refresh() end
        if muteReadyOnPullCheck and muteReadyOnPullCheck.Refresh then muteReadyOnPullCheck:Refresh() end
        if muteSoloWorldCheck and muteSoloWorldCheck.Refresh then muteSoloWorldCheck:Refresh() end
        if disableInTownCheck and disableInTownCheck.Refresh then disableInTownCheck:Refresh() end
        if showChargeCapCheck and showChargeCapCheck.Refresh then showChargeCapCheck:Refresh() end
        if fontSizeSlider and fontSizeSlider.Refresh then fontSizeSlider:Refresh() end
        fontDD:Refresh()
        if segOutline and segOutline.Refresh then segOutline:Refresh() end
        if segFlash and segFlash.Refresh then segFlash:Refresh() end
        if segCapBuffer and segCapBuffer.Refresh then segCapBuffer:Refresh() end
        langDD:Refresh()
        soundChannelDD:Refresh()
    end
    panel.RefreshGeneralControls = panel.RefreshGlobalControls
    panel._ndaGeneralDropdowns = {
        font = fontDD,
        fontOutline = segOutline,
        language = langDD,
    }
    panel._ndaGlobalControls = {
        enable = swQuickEnable,
        combatOnly = swQuickCombat,
        voiceEnabled = voiceEnabledCheck,
        muteReadyOnPull = muteReadyOnPullCheck,
        muteVoiceInSoloWorld = muteSoloWorldCheck,
        disableInTown = disableInTownCheck,
        showChargeCapCount = showChargeCapCheck,
        fontSize = fontSizeSlider,
        font = fontDD,
        fontOutline = segOutline,
        language = langDD,
        soundChannel = soundChannelDD,
        flashStyle = segFlash,
        resourceCapBuffer = segCapBuffer,
        singleAlert = swQuickSingle,
    }
    panel._ndaSettingActions = {
        setFontOutline = SetFontOutline,
        setSoundChannel = SetSoundChannel,
        setFlashMode = SetFlashMode,
    }

    -- Tab 4: Profiles (flat dark-slate, bounded 560px)
    local importText = {
        profilesTitle        = L["Profiles"],
        importExportTitle    = L["Import / Export"],
        importExportSubtitle = L["Share or paste a Nem profile string"],
        importPlaceholder    = L["Paste a Nem profile string here to import, or click Export..."],
        current              = L["Current Profile"],
        new                  = L["New Profile"],
        newPlaceholder       = L["Profile name..."],
        selectPlaceholder    = L["Select…"],
        add                  = L["Add"],
        existing             = L["Existing Profiles"],
        copyFrom             = L["Copy From"],
        delete               = L["Delete a Profile"],
        export               = L["Export"],
        import               = L["Import"],
        copied               = L["Copied!"],
        exported             = L["Profile exported. Press Ctrl+C to copy."],
        imported             = L["Profile imported. Reloading UI."],
        invalid              = L["Import string is invalid."],
        notMine              = L["Import is not a Nem: DPS Alerts profile."],
        foreign              = L["Import is not a Nem: DPS Alerts profile."],
        newer                = L["Profile is from a newer version of Nem: DPS Alerts. Update the addon to import it."],
        incompatible         = L["Profile contains invalid or unsupported settings and was not imported."],
        confirmImport        = L["Overwrite the active profile with the imported settings?"],
        confirmCopy          = L["Overwrite the active profile with \"%s\"?"],
        confirmDelete        = L["Delete the profile \"%s\"?"],
    }
    local function UnwrapImport(profile)
        local inner, reason = NDA.UnwrapImportedProfile(profile)
        -- The shared import handler shows T.notMine for every nil unwrap.
        importText.notMine = inner and importText.foreign or importText[reason] or importText.foreign
        return inner, reason
    end
    panel._ndaImportText = importText
    panel._ndaImportUnwrap = UnwrapImport
    panel:BuildProfilesTab(tabPro, {
        mgr = self.profileDB,
        reload = ReloadUI,
        wrap = function(active) return { _nda = true, v = NDA.VERSION, data = active } end,
        unwrap = UnwrapImport,
        text = importText,
    })

    -- Sound-trigger dropdown menu (class TTS cues first, then generic tones)
    local function BuildSoundItems(mod)
        local activePrefix
        for _, alert in ipairs(mod.alerts or {}) do
            activePrefix = type(alert.defaultSound) == "string"
                and alert.defaultSound:match("^([^:]+):") or nil
            if activePrefix then break end
        end

        local voiceNames, genericNames, seen = {}, {}, {}
        for _, sound in ipairs(BUNDLED_SOUNDS) do
            local name = sound.name
            if not seen[name] then
                if sound.isGeneric then
                    genericNames[#genericNames + 1] = name
                    seen[name] = true
                elseif activePrefix and name:sub(1, #activePrefix + 1) == activePrefix .. ":" then
                    voiceNames[#voiceNames + 1] = name
                    seen[name] = true
                end
            end
        end
        local function ByDisplayName(left, right)
            return SoundDisplayName(left) < SoundDisplayName(right)
        end
        table.sort(voiceNames, ByDisplayName)
        table.sort(genericNames, ByDisplayName)

        local items = {}
        local function AddChoices(title, names)
            if #names == 0 then return end
            items[#items + 1] = { header = true, text = title }
            for _, soundName in ipairs(names) do
                items[#items + 1] = { text = SoundDisplayName(soundName), value = soundName }
            end
        end
        AddChoices(L["Class TTS"] or "Class TTS", voiceNames)
        AddChoices(L["Generic"] or "Generic", genericNames)
        return items
    end

    -- SW3: Shared Unsupported-Spec Gate with dynamic WoW Forever reason copy
    local function GetUnsupportedGateReason()
        if NDA.Forever and NDA.ForeverGate then
            local gateState = NDA.ForeverGate.state or {}
            local reason = gateState.reason
            if reason == "below_talent_level" then
                return L["Commit talent points starting at level 10 to enable DPS alerts."],
                    L["No DPS Talent Tree Active"]
            elseif reason == "no_points_spent" then
                return L["Spend talent points in a DPS talent tree to enable alerts."],
                    L["No DPS Talent Tree Active"]
            elseif reason == "tie_mixed" then
                return L["Talent points are tied between a DPS tree and a non-DPS tree. Commit an extra point in a DPS tree to enable alerts."],
                    L["DPS Spec Tie Detected"]
            elseif reason == "staged_changes" then
                return L["Apply or cancel pending talent changes to refresh DPS alerts."],
                    L["Pending Talent Changes"]
            elseif reason == "main_tree_not_dps" or reason == "tie_no_dps" then
                return L["Your primary talent tree is not a DPS specialization."],
                    L["Spec Not Supported"]
            elseif NDA.ForeverGate.IsDps and NDA.ForeverGate.IsDps() == true then
                return L["Your current talent build has no Forever DPS alerts configured."],
                    L["Spec Not Supported"]
            end
        end
        return L["Only DPS Specs Supported"] or "Only DPS Specs Supported",
            L["Spec Not Supported"] or "Spec Not Supported"
    end

    local gateCtrl = panel:CreateUnsupportedGate({
        name      = "NemDPSAlertsUnsupportedGate",
        title     = L["Spec Not Supported"] or "Spec Not Supported",
        reason    = L["Only DPS Specs Supported"] or "Only DPS Specs Supported",
        getReason = GetUnsupportedGateReason,
    })

    local function ShowGate()
        if gateCtrl then gateCtrl:Show() end
    end

    local function HideGate()
        if gateCtrl then gateCtrl:Hide() end
    end

    -- Dynamic Unified Alerts Workspace (Tab 1, cached per specialization)
    local PRIO_BADGES = {
        [NDA.VOICE_PRIO_CRITICAL] = { tag = "CRIT", bg = { 0.94, 0.27, 0.27, 0.16 }, color = { 1.0,  0.48, 0.48 }, border = { 0.94, 0.27, 0.27, 0.48 } },
        [NDA.VOICE_PRIO_HIGH]     = { tag = "HIGH", bg = { 0.96, 0.62, 0.04, 0.15 }, color = { 1.0,  0.75, 0.36 }, border = { 0.96, 0.62, 0.04, 0.45 } },
        [NDA.VOICE_PRIO_NORMAL]   = { tag = "NORM", bg = { 0.58, 0.64, 0.72, 0.14 }, color = { 0.80, 0.84, 0.90 }, border = { 0.58, 0.64, 0.72, 0.34 } },
        [NDA.VOICE_PRIO_LOW]      = { tag = "LOW",  bg = { 0.40, 0.45, 0.54, 0.12 }, color = { 0.58, 0.64, 0.72 }, border = { 0.40, 0.45, 0.54, 0.28 } },
    }
    local PRIO_VIS = { tag = "VIS", bg = { 0.38, 0.58, 0.88, 0.14 }, color = { 0.68, 0.80, 0.96 }, border = { 0.68, 0.80, 0.96, 0.40 } }

    -- WoW frames cannot be destroyed. Cache one bounded control set per visited
    -- specialization and reuse it on every later spec/profile/settings refresh.
    local dynamicByModule = {}
    local visibleDynamic

    local function BuildDynamic(mod)
        local root = CreateFrame("Frame", nil, tabAlerts.content)
        root:SetPoint("TOPLEFT", tabAlerts.content, "TOPLEFT", 0, 0)
        root:SetPoint("TOPRIGHT", tabAlerts.content, "TOPRIGHT", 0, 0)

        local alertsCard = panel:Card(root, {
            title    = L["Spec Alerts"],
            subtitle = L["Visual & audio controls per alert"],
            padBottom = 10,
        })
        alertsCard:SetPoint("TOPLEFT", root, "TOPLEFT", 0, 0)
        alertsCard:SetPoint("TOPRIGHT", root, "TOPRIGHT", 0, 0)
        local listBody = alertsCard.body

        -- Toolbar: Search filter (M8 built-in search glyph + clear button) + Compact Rows + Mute All
        local toolbar = CreateFrame("Frame", nil, listBody)
        toolbar:SetHeight(24)
        toolbar:SetPoint("TOPLEFT", listBody, "TOPLEFT", 0, 0)
        toolbar:SetPoint("TOPRIGHT", listBody, "TOPRIGHT", 0, 0)

        local compactMode = false
        local activeBuildOnly = false
        local filterText = ""
        local ReflowCards

        local searchBox = panel:CreateSearchBox(toolbar, {
            width       = 200,
            height      = 24,
            placeholder = L["Filter alerts..."],
            onTextChanged = function(_, txt)
                filterText = (txt or ""):lower():match("^%s*(.-)%s*$")
                if ReflowCards then ReflowCards() end
            end,
        })
        searchBox:SetPoint("LEFT", toolbar, "LEFT", 0, 0)

        local muteBtn = panel:FlatButton(toolbar, {
            text = L["Mute All"], width = 92, height = 24, fontSize = 11,
        })
        muteBtn:SetPoint("RIGHT", toolbar, "RIGHT", 0, 0)

        local compactBtn = panel:FlatButton(toolbar, {
            text = L["Compact Rows"], width = 104, height = 24, fontSize = 11,
            onClick = function(selfBtn)
                compactMode = not compactMode
                selfBtn:SetVariant(compactMode and "primary" or "default")
                if ReflowCards then ReflowCards() end
            end,
        })
        compactBtn:SetPoint("RIGHT", muteBtn, "LEFT", -6, 0)

        local activeBuildBtn = panel:FlatButton(toolbar, {
            text = L["Active Build Only"], width = 116, height = 24, fontSize = 11,
            onClick = function(selfBtn)
                activeBuildOnly = not activeBuildOnly
                selfBtn:SetVariant(activeBuildOnly and "primary" or "default")
                if ReflowCards then ReflowCards() end
            end,
        })
        activeBuildBtn:SetPoint("RIGHT", compactBtn, "LEFT", -6, 0)

        local listHost = CreateFrame("Frame", nil, listBody)
        listHost:SetPoint("TOPLEFT", toolbar, "BOTTOMLEFT", 0, -6)
        listHost:SetPoint("TOPRIGHT", toolbar, "BOTTOMRIGHT", 0, -6)

        local alertCards = {}
        local offsetRows = {}
        local soundWidgets = {}

        local function AllSoundAlertsMuted()
            local anySound = false
            for _, alert in ipairs(mod.alerts) do
                if not alert.noSound then
                    anySound = true
                    if (NDA.db and NDA.db[alert.key .. "SoundEnabled"]) ~= false then return false end
                end
            end
            return anySound
        end

        local function RefreshMuteButton()
            local muted = AllSoundAlertsMuted()
            muteBtn:SetText(muted and L["Unmute All"] or L["Mute All"])
            muteBtn:SetVariant(muted and "primary" or "default")
        end

        muteBtn:SetScript("OnClick", function()
            if not NDA.db then return end
            local target = AllSoundAlertsMuted()
            for _, alert in ipairs(mod.alerts) do
                if not alert.noSound then
                    NDA.db[alert.key .. "SoundEnabled"] = target
                end
            end
            for _, sw in ipairs(soundWidgets) do sw.refresh() end
            RefreshMuteButton()
        end)

        local function RefreshOffsetBoxes()
            local editable = not (NDA.db and NDA.db.singleAlertMode)
            for _, entry in ipairs(offsetRows) do
                local box = entry.box
                if box.SetLocked then
                    box:SetLocked(not editable)
                else
                    if box.SetEnabled then box:SetEnabled(editable) end
                    box:EnableMouse(editable)
                    if not editable then
                        box:ClearFocus()
                        local lc = PAL.TEXT_LOCKED or PAL.TEXT_SECONDARY
                        box:SetTextColorOverride(lc[1], lc[2], lc[3])
                    else
                        box:SetTextColorOverride(1, 1, 1)
                    end
                    box:SetAlpha(1)
                end
                entry.lockIcon:SetShown(not editable)
                entry.lockHit:SetShown(not editable)
            end
        end

        local function RefreshPreviewRowSelection()
            for _, entry in ipairs(alertCards) do
                if entry.paintPreview then entry.paintPreview() end
            end
        end

        for _, alert in ipairs(mod.alerts) do
            local alertDef, alertKey = alert, alert.key
            local function GetAlertColor()
                local c = (NDA.db and NDA.db.alertColors and NDA.db.alertColors[alertKey])
                    or alertDef.defaultColor or { r = 1, g = 1, b = 1 }
                return { r = c.r or 1, g = c.g or 1, b = c.b or 1 }
            end

            local card = CreateFrame("Frame", nil, listHost,
                BackdropTemplateMixin and "BackdropTemplate" or nil)
            card:SetHeight(58)
            card:EnableMouse(true)
            if card.SetBackdrop then
                card:SetBackdrop({
                    bgFile = "Interface\\Buttons\\WHITE8x8",
                    edgeFile = "Interface\\Buttons\\WHITE8x8",
                    tile = false, edgeSize = 1,
                    insets = { left = 1, right = 1, top = 1, bottom = 1 },
                })
                card:SetBackdropColor(0, 0, 0, 0)
                card:SetBackdropBorderColor(0, 0, 0, 0)
            end
            panel:ApplyMachinedPlate(card, PAL.BG_RAISED)

            -- E5: Subtle left class wash + class inner border when clicked to preview in Live HUD
            local previewWash = card:CreateTexture(nil, "ARTWORK", nil, -1)
            previewWash:SetWidth(120)
            previewWash:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -1)
            previewWash:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 4, 1)
            if previewWash.SetBlendMode then previewWash:SetBlendMode("ADD") end
            previewWash:Hide()
            card.previewWash = previewWash

            local rowHovered = false
            local function PaintRowPreview(r, g, b)
                if not r then r, g, b = panel.theme() end
                local t = UI.ComputeAccentTiers(r, g, b)
                local activePreviewKey = previewAlertKey or DefaultPreviewAlertKey(mod)
                local selected = (activePreviewKey == alertKey)
                if selected then
                    if card.SetBackdropBorderColor then
                        card:SetBackdropBorderColor(t.lr, t.lg, t.lb, math.max(0.55, t.strokeAlpha * 0.85))
                    end
                    if previewWash.SetColorTexture then previewWash:SetColorTexture(1, 1, 1, 1) end
                    if previewWash.SetGradient and CreateColor then
                        previewWash:SetGradient("HORIZONTAL",
                            CreateColor(t.r, t.g, t.b, t.cardBleedA),
                            CreateColor(t.r, t.g, t.b, 0))
                    end
                    if previewWash.SetBlendMode then previewWash:SetBlendMode("ADD") end
                    previewWash:Show()
                else
                    previewWash:Hide()
                    if card.SetBackdropBorderColor then
                        if rowHovered then
                            card:SetBackdropBorderColor(1, 1, 1, 0.16)
                        else
                            card:SetBackdropBorderColor(0, 0, 0, 0)
                        end
                    end
                end
            end
            panel:TrackColor(PaintRowPreview)

            card:SetScript("OnEnter", function()
                rowHovered = true
                PaintRowPreview()
            end)
            card:SetScript("OnLeave", function()
                rowHovered = false
                PaintRowPreview()
            end)
            card:SetScript("OnMouseUp", function(_, button)
                if button and button ~= "LeftButton" then return end
                if previewAlertKey == alertKey then
                    previewAlertKey = nil
                else
                    previewAlertKey = alertKey
                end
                RefreshPreviewRowSelection()
                UpdatePreview()
            end)

            -- 3px solid left-edge HUD color bar (updates live on color picker change)
            local colorBar = card:CreateTexture(nil, "ARTWORK")
            colorBar:SetWidth(3)
            colorBar:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
            colorBar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
            do
                local c0 = GetAlertColor()
                colorBar:SetColorTexture(c0.r, c0.g, c0.b, 1)
            end

            -- Line 1
            local line1 = CreateFrame("Frame", nil, card)
            line1:SetHeight(24)
            line1:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -4)
            line1:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -4)

            local eyeIcon = panel:KitIcon(line1, "eye", 13, "ARTWORK")
            eyeIcon:SetPoint("LEFT", line1, "LEFT", 0, 0)

            local function UpdateCardVisualState()
                local on = (NDA.db and NDA.db[alertKey .. "Enabled"]) ~= false
                card:SetAlpha(on and 1 or 0.50)
                if on then
                    eyeIcon:SetVertexColor(0.86, 0.90, 0.96, 1)
                else
                    eyeIcon:SetVertexColor(PAL.TEXT_MUTED[1], PAL.TEXT_MUTED[2], PAL.TEXT_MUTED[3], 0.85)
                end
            end

            local enSwitch = panel:ToggleSwitch(line1, {
                width = 28, height = 15,
                get   = function() return (NDA.db and NDA.db[alertKey .. "Enabled"]) ~= false end,
                set   = function(v)
                    if NDA.db then
                        NDA.db[alertKey .. "Enabled"] = v and true or false
                        UpdateCardVisualState()
                        RefreshPreviewRowSelection()
                        NDA:EvaluateCurrentSpec()
                        UpdatePreview()
                    end
                end,
            })
            enSwitch:SetPoint("LEFT", eyeIcon, "RIGHT", 5, 0)

            local editBox -- forward-declared so live color picker updates Text: color immediately
            local swatch = panel:ColorSwatch(line1, {
                size = 11,
                get  = GetAlertColor,
                set  = function(r, g, b)
                    if NDA.db then
                        if not NDA.db.alertColors then NDA.db.alertColors = {} end
                        NDA.db.alertColors[alertKey] = { r = r, g = g, b = b }
                        colorBar:SetColorTexture(r, g, b, 1)
                        if editBox and editBox.SetTextColorOverride then editBox:SetTextColorOverride(r, g, b) end
                        NDA:ApplyDisplaySettings()
                        UpdatePreview()
                    end
                end,
            })
            swatch:SetPoint("LEFT", enSwitch, "RIGHT", 7, 0)

            local lbl = line1:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lbl:SetPoint("LEFT", swatch, "RIGHT", 7, 0)
            lbl:SetJustifyH("LEFT")
            lbl:SetText(GetAlertString(alertDef, "label"))
            lbl:SetTextColor(1, 1, 1, 1)
            panel:Reface(lbl, 12, "")

            -- M3: Hover spell tooltip on alert label (GameTooltip:SetSpellByID)
            local lblHit
            if alertDef.spellID and type(alertDef.spellID) == "number" and alertDef.spellID > 0 then
                lblHit = CreateFrame("Frame", nil, line1)
                lblHit:SetPoint("TOPLEFT", lbl, "TOPLEFT", -2, 3)
                lblHit:SetPoint("BOTTOMRIGHT", lbl, "BOTTOMRIGHT", 2, -3)
                lblHit:EnableMouse(true)
                lblHit:SetScript("OnEnter", function(s)
                    rowHovered = true
                    PaintRowPreview()
                    if GameTooltip and GameTooltip.SetOwner and GameTooltip.SetSpellByID then
                        GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                        pcall(GameTooltip.SetSpellByID, GameTooltip, alertDef.spellID)
                        GameTooltip:Show()
                    end
                end)
                lblHit:SetScript("OnLeave", function()
                    rowHovered = false
                    PaintRowPreview()
                    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
                end)
                lblHit:SetScript("OnMouseUp", function(_, button)
                    if button and button ~= "LeftButton" then return end
                    if previewAlertKey == alertKey then
                        previewAlertKey = nil
                    else
                        previewAlertKey = alertKey
                    end
                    RefreshPreviewRowSelection()
                    UpdatePreview()
                end)
            end

            -- M9: Standardized 18px priority chip (CRIT / HIGH / NORM / LOW / VIS)
            local pInfo = alertDef.noSound and PRIO_VIS
                or (PRIO_BADGES[alertDef.priority or VOICE_PRIO_NORMAL] or PRIO_BADGES[VOICE_PRIO_NORMAL])
            local prioBox = panel:PriorityChip(line1, pInfo)
            prioBox:SetPoint("LEFT", lbl, "RIGHT", 6, 0)

            -- M3: "Not Talented" status pill (shown only when availability[key] == false)
            local untalentedPill = CreateFrame("Frame", nil, line1,
                BackdropTemplateMixin and "BackdropTemplate" or nil)
            untalentedPill:SetHeight(18)
            untalentedPill:SetPoint("LEFT", prioBox, "RIGHT", 5, 0)
            if untalentedPill.SetBackdrop then
                untalentedPill:SetBackdrop({
                    bgFile = "Interface\\Buttons\\WHITE8x8",
                    edgeFile = "Interface\\Buttons\\WHITE8x8",
                    tile = false, edgeSize = 1,
                    insets = { left = 1, right = 1, top = 1, bottom = 1 },
                })
                untalentedPill:SetBackdropColor(0.30, 0.22, 0.12, 0.45)
                untalentedPill:SetBackdropBorderColor(0.80, 0.56, 0.20, 0.55)
            end
            local untalentedFS = untalentedPill:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            untalentedFS:SetPoint("CENTER", 0, 0)
            untalentedFS:SetText(L["Not Talented"])
            untalentedFS:SetTextColor(0.96, 0.76, 0.42, 1)
            panel:Reface(untalentedFS, 9, "")
            local pillW = untalentedFS.GetStringWidth and untalentedFS:GetStringWidth() or 0
            untalentedPill:SetWidth(math.max(68, (pillW > 0 and math.ceil(pillW) + 12) or 76))
            untalentedPill.label = untalentedFS
            untalentedPill:Hide()

            local function SyncUntalentedPill()
                local avail = mod.state and mod.state.availability and mod.state.availability[alertKey]
                untalentedPill:SetShown(avail == false)
            end
            SyncUntalentedPill()

            -- Right side of Line 1 (anchored right-to-left)
            local rightAnchor
            local soundRefresh
            if alertDef.noSound then
                local silentTag = CreateFrame("Frame", nil, line1,
                    BackdropTemplateMixin and "BackdropTemplate" or nil)
                silentTag:SetSize(160, 22)
                silentTag:SetPoint("RIGHT", line1, "RIGHT", 0, 0)
                if silentTag.SetBackdrop then
                    silentTag:SetBackdrop({
                        bgFile = "Interface\\Buttons\\WHITE8x8",
                        edgeFile = "Interface\\Buttons\\WHITE8x8",
                        tile = false, edgeSize = 1,
                        insets = { left = 1, right = 1, top = 1, bottom = 1 },
                    })
                    silentTag:SetBackdropColor(PAL.BG_WELL[1], PAL.BG_WELL[2], PAL.BG_WELL[3], 0.70)
                    silentTag:SetBackdropBorderColor(PAL.BORDER_NEUTRAL[1], PAL.BORDER_NEUTRAL[2], PAL.BORDER_NEUTRAL[3], 0.10)
                end
                local sFS = silentTag:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                sFS:SetPoint("CENTER", 0, 0)
                sFS:SetText(L["Visual-only · Silent"])
                sFS:SetTextColor(PAL.TEXT_SECONDARY[1], PAL.TEXT_SECONDARY[2], PAL.TEXT_SECONDARY[3], 1)
                panel:Reface(sFS, 10, "")
                rightAnchor = silentTag
            else
                local function CurrentSound()
                    local stored = NDA.db and NDA.db[alertKey .. "SoundName"]
                    return NormalizeSoundName(stored or alertDef.defaultSound)
                end

                local playBtn = panel:FlatButton(line1, {
                    icon     = "play-triangle",
                    iconSize = 10,
                    width    = 24,
                    height   = 24,
                    tooltip  = L["Play voice cue"],
                    onClick  = function()
                        PlaySoundFile(GetSoundPath(CurrentSound()),
                            (NDA.db and NDA.db.soundChannel) or CORE_DEFAULTS.soundChannel)
                    end,
                })
                playBtn:SetPoint("RIGHT", line1, "RIGHT", 0, 0)

                local ddS = panel:FlatDropdown(line1, {
                    width     = 220,
                    height    = 22,
                    menuWidth = 250,
                    itemsFn   = function() return BuildSoundItems(mod) end,
                    get       = CurrentSound,
                    getText   = function() return SoundDisplayName(CurrentSound()) end,
                    set       = function(soundName)
                        if NDA.db then NDA.db[alertKey .. "SoundName"] = soundName end
                    end,
                })
                ddS:SetPoint("RIGHT", playBtn, "LEFT", -4, 0)

                local sfxSwitch
                local sfxIcon = panel:KitIcon(line1, "speaker", 13, "ARTWORK")

                local function SyncSoundState()
                    local on = (NDA.db and NDA.db[alertKey .. "SoundEnabled"]) ~= false
                    ddS:SetAlpha(on and 1 or 0.40)
                    playBtn:SetAlpha(on and 1 or 0.45)
                    sfxIcon:SetCell(on and "speaker" or "speaker-muted")
                    if on then
                        sfxIcon:SetVertexColor(0.86, 0.90, 0.96, 1)
                    else
                        sfxIcon:SetVertexColor(PAL.TEXT_MUTED[1], PAL.TEXT_MUTED[2], PAL.TEXT_MUTED[3], 0.85)
                    end
                end

                sfxSwitch = panel:ToggleSwitch(line1, {
                    width = 26, height = 15,
                    get   = function() return (NDA.db and NDA.db[alertKey .. "SoundEnabled"]) ~= false end,
                    set   = function(v)
                        if NDA.db then NDA.db[alertKey .. "SoundEnabled"] = v and true or false end
                        SyncSoundState()
                        RefreshMuteButton()
                    end,
                })
                sfxSwitch:SetPoint("RIGHT", ddS, "LEFT", -6, 0)
                sfxIcon:SetPoint("RIGHT", sfxSwitch, "LEFT", -5, 0)
                SyncSoundState()

                soundRefresh = function()
                    sfxSwitch:Refresh()
                    ddS:Refresh()
                    SyncSoundState()
                end
                soundWidgets[#soundWidgets + 1] = { refresh = soundRefresh }
                rightAnchor = sfxIcon
            end

            -- Y-offset EditBox + lock glyph when Single Alert Mode is ON + "Y:" label
            local offsetBox = panel:FlatEditBox(line1, {
                width = 44, height = 22, maxLetters = 5, justify = "CENTER", whiteText = true,
            })
            offsetBox:SetPoint("RIGHT", rightAnchor, "LEFT", -10, 0)

            local lockIcon = panel:KitIcon(line1, "lock", 11, "OVERLAY")
            lockIcon:SetPoint("RIGHT", offsetBox, "LEFT", -3, 0)
            local lockCol = PAL.TEXT_LOCKED or PAL.TEXT_SECONDARY
            lockIcon:SetVertexColor(lockCol[1], lockCol[2], lockCol[3], 1)
            lockIcon:Hide()

            local yLbl = line1:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            yLbl:SetPoint("RIGHT", offsetBox, "LEFT", -17, 0)
            yLbl:SetText("Y:")
            yLbl:SetTextColor(PAL.TEXT_SECONDARY[1], PAL.TEXT_SECONDARY[2], PAL.TEXT_SECONDARY[3], 1)
            panel:Reface(yLbl, 10, "")

            -- Hover target covering locked Y: field + lock glyph so tooltip always fires while disabled
            local lockHit = CreateFrame("Frame", nil, line1)
            lockHit:SetPoint("TOPLEFT", lockIcon, "TOPLEFT", -2, 4)
            lockHit:SetPoint("BOTTOMRIGHT", offsetBox, "BOTTOMRIGHT", 0, 0)
            lockHit:EnableMouse(true)
            lockHit:SetScript("OnEnter", function(s)
                GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                GameTooltip:SetText(L["Vertical Position"] or "Vertical Position", 1, 1, 1)
                GameTooltip:AddLine(L["Locked while Single Alert Mode is enabled"]
                    or "Locked while Single Alert Mode is enabled", 1, 0.72, 0.30, true)
                GameTooltip:Show()
            end)
            lockHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
            lockHit:Hide()

            offsetRows[#offsetRows + 1] = { box = offsetBox, lockIcon = lockIcon, lockHit = lockHit }

            local function RefreshOffset()
                local offsets = NDA.db and NDA.db.alertOffsets
                offsetBox:SetText(tostring((offsets and offsets[alertKey]) or alertDef.yOffset or 0))
                offsetBox:SetCursorPosition(0)
            end
            RefreshOffset()

            offsetBox:HookScript("OnEnter", function(box)
                GameTooltip:SetOwner(box, "ANCHOR_RIGHT")
                GameTooltip:SetText(L["Vertical Position"] or "Vertical Position", 1, 1, 1)
                GameTooltip:AddLine(L["Height of this alert above or below the frame anchor. Blank restores the default."]
                    or "Height of this alert above or below the frame anchor. Blank restores the default.", nil, nil, nil, true)
                GameTooltip:Show()
            end)
            offsetBox:HookScript("OnLeave", function() GameTooltip:Hide() end)
            offsetBox:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
            offsetBox:SetScript("OnEscapePressed", function(box)
                RefreshOffset()
                box:ClearFocus()
            end)
            offsetBox:SetScript("OnEditFocusLost", function(box)
                if not NDA.db then return end
                local value = ClampAlertOffset(box:GetText())
                NDA.db.alertOffsets = NDA.db.alertOffsets or {}
                if value == nil or value == (alertDef.yOffset or 0) then
                    NDA.db.alertOffsets[alertKey] = nil
                else
                    NDA.db.alertOffsets[alertKey] = value
                end
                RefreshOffset()
                NDA:ApplyDisplaySettings()
            end)

            -- Line 2: Editable Text: input rendered in this alert's own HUD color (D1)
            local line2 = CreateFrame("Frame", nil, card)
            line2:SetHeight(22)
            line2:SetPoint("TOPLEFT", line1, "BOTTOMLEFT", 46, -3)
            line2:SetPoint("TOPRIGHT", line1, "BOTTOMRIGHT", 0, -3)

            local txtLbl = line2:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            txtLbl:SetPoint("LEFT", line2, "LEFT", 0, 0)
            txtLbl:SetText(L["Text:"])
            txtLbl:SetTextColor(PAL.TEXT_SECONDARY[1], PAL.TEXT_SECONDARY[2], PAL.TEXT_SECONDARY[3], 1)
            panel:Reface(txtLbl, 10, "")

            local resetBtn = panel:FlatButton(line2, {
                text = L["Reset"], width = 54, height = 20, fontSize = 10,
            })
            resetBtn:SetPoint("RIGHT", line2, "RIGHT", 0, 0)
            resetBtn:Hide()

            local initCol = GetAlertColor()
            editBox = panel:FlatEditBox(line2, {
                height     = 20,
                maxLetters = 80,
                textColor  = { initCol.r, initCol.g, initCol.b },
            })
            editBox:SetPoint("LEFT", txtLbl, "RIGHT", 6, 0)
            editBox:SetPoint("RIGHT", line2, "RIGHT", 0, 0)

            local baseDefault = Decorate(GetAlertString(alertDef, "text"))
            local function SyncResetButton()
                local saved = NDA.db and NDA.db[alertKey .. "AlertText"]
                local hasCustom = (saved ~= nil and saved ~= "")
                resetBtn:SetShown(hasCustom)
                editBox:ClearAllPoints()
                editBox:SetPoint("LEFT", txtLbl, "RIGHT", 6, 0)
                if hasCustom then
                    editBox:SetPoint("RIGHT", resetBtn, "LEFT", -6, 0)
                else
                    editBox:SetPoint("RIGHT", line2, "RIGHT", 0, 0)
                end
            end

            local function RefreshText()
                local saved = NDA.db and NDA.db[alertKey .. "AlertText"]
                local curCol = GetAlertColor()
                colorBar:SetColorTexture(curCol.r, curCol.g, curCol.b, 1)
                editBox:SetTextColorOverride(curCol.r, curCol.g, curCol.b)
                editBox:SetText((saved and saved ~= "") and saved or baseDefault)
                editBox:SetCursorPosition(0)
                SyncResetButton()
            end
            RefreshText()

            resetBtn:SetScript("OnClick", function()
                if not NDA.db then return end
                NDA.db[alertKey .. "AlertText"] = nil
                RefreshText()
                NDA:EvaluateCurrentSpec()
                UpdatePreview()
            end)

            editBox:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
            editBox:SetScript("OnEscapePressed", function(box)
                RefreshText()
                box:ClearFocus()
            end)
            editBox:SetScript("OnEditFocusLost", function(box)
                if not NDA.db then return end
                local value = box:GetText()
                NDA.db[alertKey .. "AlertText"] = value ~= "" and value ~= baseDefault and value or nil
                RefreshText()
                NDA:EvaluateCurrentSpec()
                UpdatePreview()
            end)

            UpdateCardVisualState()

            alertCards[#alertCards + 1] = {
                card           = card,
                line2          = line2,
                alert          = alertDef,
                editBox        = editBox,
                offsetBox      = offsetBox,
                resetBtn       = resetBtn,
                lblHit         = lblHit,
                untalentedPill = untalentedPill,
                paintPreview   = PaintRowPreview,
                refresh        = function()
                    enSwitch:Refresh()
                    swatch:Refresh()
                    RefreshOffset()
                    RefreshText()
                    if soundRefresh then soundRefresh() end
                    SyncUntalentedPill()
                    UpdateCardVisualState()
                    PaintRowPreview()
                end,
            }
        end

        ReflowCards = function()
            local y = 0
            local cardH = compactMode and 33 or 58
            local rowGap = 4
            for _, entry in ipairs(alertCards) do
                local match = true
                if filterText ~= "" then
                    local lblLow = (GetAlertString(entry.alert, "label") or ""):lower()
                    local txtLow = (entry.editBox:GetText() or ""):lower()
                    match = (lblLow:find(filterText, 1, true) ~= nil)
                        or (txtLow:find(filterText, 1, true) ~= nil)
                end
                if match and activeBuildOnly then
                    local avail = mod.state and mod.state.availability and mod.state.availability[entry.alert.key]
                    if avail == false then match = false end
                end
                if match then
                    entry.card:SetHeight(cardH)
                    entry.line2:SetShown(not compactMode)
                    entry.card:ClearAllPoints()
                    entry.card:SetPoint("TOPLEFT", listHost, "TOPLEFT", 0, -y)
                    entry.card:SetPoint("TOPRIGHT", listHost, "TOPRIGHT", 0, -y)
                    if entry.card._plateFill then
                        entry.card._plateFill:SetColorTexture(PAL.BG_RAISED[1], PAL.BG_RAISED[2], PAL.BG_RAISED[3], PAL.BG_RAISED[4])
                    end
                    entry.card:Show()
                    y = y + cardH + rowGap
                else
                    entry.card:Hide()
                end
            end
            local listH = math.max(33, y > 0 and (y - rowGap) or 33)
            listHost:SetHeight(listH)
            local cardTotalH = alertsCard:FitHeight(24 + 6 + listH)
            local totalH = cardTotalH + 2
            root:SetHeight(totalH)
            tabAlerts.scroll:SetContentHeight(totalH, true)
        end

        RefreshOffsetBoxes()
        RefreshMuteButton()
        RefreshPreviewRowSelection()
        ReflowCards()

        local group = {
            root               = root,
            alertCards         = alertCards,
            activeBuildBtn     = activeBuildBtn,
            refreshOffsetBoxes = RefreshOffsetBoxes,
            refreshMuteButton  = RefreshMuteButton,
            reflow             = ReflowCards,
        }
        dynamicByModule[mod] = group
        return group
    end

    -- Footer Action Bar (Restore Defaults right-aligned, quiet tertiary)
    panel:SetButtons({
        {
            text    = L["Test"],
            variant = "primary",
            getText = function() return NDA.testMode and (L["Stop Test"] or "Stop Test") or (L["Test"] or "Test") end,
            onClick = function() NDA:ToggleTestMode() end,
        },
        {
            text    = L["Unlock Frame"],
            getText = function() return NDA.frameUnlocked and (L["Lock Frame"] or "Lock Frame") or (L["Unlock Frame"] or "Unlock Frame") end,
            onClick = function() NDA:ToggleLockFrame() end,
        },
        {
            text    = L["Center Position"],
            onClick = function() NDA:CenterFramePosition() end,
        },
        {
            text    = L["Restore Defaults"],
            variant = "danger",
            align   = "right",
            onClick = function()
                panel:Confirm(L["Restore all settings to defaults?"] or "Restore all settings to defaults?", function()
                    NDA:RestoreDefaults()
                end)
            end,
        },
    })
    self.testBtn = panel.buttons[1]
    self.lockBtn = panel.buttons[2]
    self.restoreBtn = panel.buttons[4]

    -- R4-2: Standardize top-right spec pill to "Spec Class" (e.g. "Retribution Paladin")
    local function FormatSpecBadge(mod)
        if not mod then return "" end
        local specText = mod.specName or ""
        local getIdx = (type(C_SpecializationInfo) == "table" and C_SpecializationInfo.GetSpecialization) or GetSpecialization
        local getInfo = (type(C_SpecializationInfo) == "table" and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
        if type(getIdx) == "function" and type(getInfo) == "function" then
            local okIdx, idx = pcall(getIdx)
            idx = okIdx and AccessibleOrNil(idx) or nil
            if type(idx) == "number" and idx > 0 then
                local okInfo, liveID, liveName = pcall(getInfo, idx, false, false)
                liveID = okInfo and AccessibleOrNil(liveID) or nil
                liveName = okInfo and AccessibleOrNil(liveName) or nil
                if liveID == mod.specID and type(liveName) == "string" and liveName ~= "" then
                    specText = liveName
                end
            end
        end
        local classText
        if mod.class and LOCALIZED_CLASS_NAMES_MALE and type(LOCALIZED_CLASS_NAMES_MALE[mod.class]) == "string" then
            classText = LOCALIZED_CLASS_NAMES_MALE[mod.class]
        else
            local locClass, token = ReadPlainPair(UnitClass, "player")
            if type(locClass) == "string" and locClass ~= "" and locClass ~= token then
                classText = locClass
            end
        end
        if not classText or classText == "" then
            classText = mod.soundPrefix
        end
        if specText ~= "" and classText and classText ~= "" and not specText:find(classText, 1, true) then
            return specText .. " " .. classText
        end
        return specText
    end

    local function Rebuild()
        local mod = NDA.activeModule
        if not mod or not mod.alerts then
            if visibleDynamic then visibleDynamic.root:Hide() end
            visibleDynamic = nil
            previewAlertKey = nil
            refreshActiveOffsetBoxes = nil
            panel:SetTabBadge(1, nil)
            ShowGate()
            panel:RefreshTheme()
            return
        end

        HideGate()
        panel:SetSpecBadge(FormatSpecBadge(mod))
        panel:SetTabBadge(1, #mod.alerts)
        panel:RefreshGlobalControls()
        panel:RefreshButtons()

        local group = dynamicByModule[mod] or BuildDynamic(mod)
        if visibleDynamic ~= group then
            if visibleDynamic then visibleDynamic.root:Hide() end
            previewAlertKey = nil
            group.root:Show()
            visibleDynamic = group
        end
        refreshActiveOffsetBoxes = group.refreshOffsetBoxes
        for _, entry in ipairs(group.alertCards) do
            entry.refresh()
        end
        group.refreshOffsetBoxes()
        group.refreshMuteButton()
        group.reflow()
        UpdatePreview()
        panel:RefreshTheme()
    end

    panel.onShow = Rebuild
    panel._ndaGetVisibleDynamic = function() return visibleDynamic end
    self.RefreshOptionsPanel = function()
        if panel.root:IsShown() then Rebuild() end
    end
    panel:Register()
    self.optionsCategoryID = panel.categoryID
    return panel
end

-------------------------------------------------------------------------------
-- Slash Commands Dispatcher
-------------------------------------------------------------------------------
local PRIMARY_COMMAND = "/nda"
local COMMAND_ALIASES = { "/nemdps", "/nemdpsalerts" }
local NEEDS_SUPPORT = {
    on = true, off = true, toggle = true, test = true,
    lock = true, unlock = true,
}

function NDA:HandleSlashCommand(msg)
    msg = (msg or ""):trim()
    local cmd = msg:match("^(%S+)")
    cmd = cmd and cmd:lower() or ""

    local mod = self.activeModule
    if NEEDS_SUPPORT[cmd] and (not mod or not mod.alerts) then
        Msg(L["Your current spec is not supported."])
        return
    end

    if mod and mod.slashCommands and mod.slashCommands[cmd] then
        SafeCall("SlashCommand:" .. cmd, mod.slashCommands[cmd], mod, self.db)
        return
    end

    if cmd == "" then
        if InCombatLockdown and InCombatLockdown() then
            Msg(L["Can't open options during combat."])
            return
        end
        if self.panel and self.panel.Open then
            self._panelWasOpen = true
            self.panel:Open()
        else
            self:BuildOptionsPanel()
            if self.panel and self.panel.Open then
                self._panelWasOpen = true
                self.panel:Open()
            end
        end
    elseif cmd == "on" then
        self:SetEnabled(true)
        Msg(L["Addon enabled."])
    elseif cmd == "off" then
        self:SetEnabled(false)
        Msg(L["Addon disabled."])
    elseif cmd == "toggle" then
        if self.db then
            local enabled = self:SetEnabled(not self.db.enabled)
            if enabled then
                Msg(L["Addon enabled."])
            else
                Msg(L["Addon disabled."])
            end
        end
    elseif cmd == "test" then
        self:ToggleTestMode()
    elseif cmd == "center" then
        self:CenterFramePosition()
    elseif cmd == "unlock" or cmd == "lock" then
        self:SetFrameUnlocked(cmd == "unlock")
    elseif cmd == "status" then
        local specID = self.activeSpec or 0
        local specName = (self.activeModule and self.activeModule.specName) or L["None"]
        Msg(string.format(L["Current Spec: %s (ID: %s)"], specName, tostring(specID)))
        Msg("  " .. L["Enable Addon"] .. ": " .. tostring(self.db and self.db.enabled or false))
        Msg("  " .. L["Active Profile"] .. ": " .. tostring(self.profileDB and self.profileDB:ActiveName() or "Default"))
        Msg("  " .. L["Test Mode"] .. ": " .. tostring(self.testMode == true))
    elseif cmd == "reset" then
        if self.panel and self.panel.Confirm then
            self.panel:Confirm(L["Restore all settings to defaults?"], function()
                NDA:RestoreDefaults()
            end)
        else
            self:RestoreDefaults()
        end
    elseif cmd == "resettext" then
        local function ClearText()
            local cleared = NDA:ClearAlertTextOverrides()
            if NDA.RefreshOptionsPanel then NDA.RefreshOptionsPanel() end
            Msg(string.format(L["Custom alert text cleared across all profiles and 27 DPS specs: %s"], cleared))
        end
        if self.panel and self.panel.Confirm then
            self.panel:Confirm(L["Clear custom alert text in all profiles for all 27 DPS specs?"], ClearText)
        else
            ClearText()
        end
    elseif cmd == "debug" then
        local diagnostics = _G.NemDiagnostics
        if diagnostics then
            if not diagnostics:IsActive() then diagnostics:Start("debug") end
            diagnostics:Mark(PRIMARY_COMMAND .. " debug")
        end
        self:RunDebug()
        if diagnostics then diagnostics:Show() end
    elseif cmd == "version" then
        Msg(string.format(L["Version: %s"], self.VERSION))
    elseif cmd == "help" then
        Msg(L["|cffffd700Nem: DPS Alerts — Commands:|r"])
        Msg(CmdLine(PRIMARY_COMMAND, L["Open options"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " on", L["Enable addon"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " off", L["Disable addon"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " toggle", L["Toggle on/off"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " test", L["Toggle test mode"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " center", L["Reset alert anchor to screen center"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " unlock|lock", L["Toggle frame mover"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " status", L["Show current status"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " reset", L["Reset current profile settings"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " resettext", L["Clear custom alert text across all profiles and specs"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " debug", L["Open diagnostics readout"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " version", L["Show addon version"]))
        Msg(CmdLine(PRIMARY_COMMAND .. " help", L["Show this list"]))
        for _, alias in ipairs(COMMAND_ALIASES) do Msg(AliasCmdLine(alias)) end
        if mod and mod.slashCommands then
            local commands = {}
            for command in pairs(mod.slashCommands) do commands[#commands + 1] = command end
            table.sort(commands)
            for _, command in ipairs(commands) do
                Msg("  " .. ColorText("ffffd700", PRIMARY_COMMAND .. " " .. command)
                    .. L["  —  (spec-specific)"])
            end
        end
    else
        Msg(string.format(L["Unknown command '%s'. Type %s help for available commands."], cmd, PRIMARY_COMMAND))
    end
end

local function RegisterSlashCommands()
    SLASH_NEMDPSALERTS1 = PRIMARY_COMMAND
    SLASH_NEMDPSALERTS2 = COMMAND_ALIASES[1]
    SLASH_NEMDPSALERTS3 = COMMAND_ALIASES[2]
    SlashCmdList["NEMDPSALERTS"] = function(msg)
        NDA:HandleSlashCommand(msg)
    end
end

function NDA:RegisterAddonCompartment()
    if self.addonCompartmentRegistration then return true end
    local compartment = AddonCompartmentFrame
    if not compartment or type(compartment.RegisterAddon) ~= "function" then return false end

    local registration = {
        text = "Nem: DPS Alerts",
        notCheckable = true,
        func = function()
            NDA:HandleSlashCommand("")
        end,
    }
    local ok = SafeCall("AddonCompartment:RegisterAddon",
        compartment.RegisterAddon, compartment, registration)
    if not ok then return false end
    self.addonCompartmentRegistration = registration
    return true
end

-------------------------------------------------------------------------------
-- Addon Lifecycle & Event Listener Frame
-------------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame", "NemDPSAlertsEventFrame")
NDA.eventFrame = eventFrame

local CORE_EVENTS = {
    ADDON_LOADED = true,
    PLAYER_LOGIN = true,
    PLAYER_ENTERING_WORLD = true,
    PLAYER_SPECIALIZATION_CHANGED = true,
    PLAYER_REGEN_DISABLED = true,
    PLAYER_REGEN_ENABLED = true,
    SPELLS_CHANGED = true,
    SPELL_DATA_LOAD_RESULT = true,
    ADDON_RESTRICTION_STATE_CHANGED = true,
}
local PLAYER_UNIT_EVENTS = {
    PLAYER_SPECIALIZATION_CHANGED = true,
    UNIT_SPELLCAST_SUCCEEDED = true,
    UNIT_POWER_UPDATE = true,
    UNIT_MAXPOWER = true,
    UNIT_ENTERED_VEHICLE = true,
    UNIT_EXITED_VEHICLE = true,
    UNIT_FLAGS = true,
    UNIT_PET = true,
    UNIT_INVENTORY_CHANGED = true,
}
local PET_UNIT_EVENTS = {
    UNIT_HEALTH = true,
}
local PET_BATTLE_EVENTS = {
    PET_BATTLE_OPENING_START = true,
    PET_BATTLE_OVER = true,
}
local registeredModuleEvents = {}

local function SupportsPetBattleEvents()
    local petBattles = rawget(_G, "C_PetBattles")
    if type(petBattles) ~= "table" then return false end
    local ok, isInBattle = pcall(function() return petBattles.IsInBattle end)
    return ok and type(isInBattle) == "function"
end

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

local function FormatPetState(petAlive)
    if petAlive == true then return "alive" end
    if petAlive == false then return "dead/absent" end
    return "unknown"
end

local function ReadDiagnosticOverride(baseSpellID)
    if not baseSpellID or not C_Spell or type(C_Spell.GetOverrideSpell) ~= "function" then
        return "unknown"
    end
    local ok, override = pcall(C_Spell.GetOverrideSpell, baseSpellID)
    override = ok and PlainAudioNumber(override) or nil
    if not override or override <= 0 or override % 1 ~= 0 then return "unknown" end
    return tostring(override)
end

local function WriteDiagnosticSnapshot(diag)
    local module = NDA.activeModule
    local now = GetTime and GetTime() or 0
    local voiceState = NDA:GetManagedVoiceStateV1()
    diag:Log("snap", "spec=%s id=%s voiceActive=%s pendingPrio=%s petYield=%s peers=%s",
        tostring(module and module.specKey or "none"),
        tostring(NDA.activeSpec or 0),
        tostring(voiceState and voiceState.active or false),
        tostring(voiceState and voiceState.pendingPriority or 0),
        tostring(NDA.lastPetYieldStatus or "-"),
        FormatPeerVoiceSummary(now))
    if not module or not module.alerts then return end

    local trackers = module.trackers and module.trackers.trackers or {}
    local availability = module.state and module.state.availability or {}
    local unknownMap = module.state and module.state.unknown or {}
    local petStatus, petRead = nil, false
    for _, alert in ipairs(module.alerts) do
        local row = alertRows[alert.key]
        local tracker = trackers[alert.key]
        local readyIn = "-"
        if tracker and type(tracker.readyAt) == "number" then
            readyIn = tracker.readyAt == 0 and "0" or string.format("%.1f", math.max(0, tracker.readyAt - now))
        end
        local extras = {}
        if alert.type == "override-active" then
            extras[#extras + 1] = "override=" .. ReadDiagnosticOverride(alert.overrideBaseSpellID)
        elseif alert.type == "resource-cap" or alert.type == "resource-threshold" then
            local cur, maxP
            if NDA.ReadPlayerPower then cur, maxP = NDA.ReadPlayerPower(alert.powerType) end
            if cur ~= nil and maxP ~= nil then
                extras[#extras + 1] = string.format("power=%s/%s", tostring(cur), tostring(maxP))
            else
                extras[#extras + 1] = "power=unknown"
            end
        end
        if alert.requireLivingPet == true then
            if not petRead then
                petStatus = FormatPetState(NDA.ReadLivingPet and NDA.ReadLivingPet() or nil)
                petRead = true
            end
            extras[#extras + 1] = "pet=" .. petStatus
        end
        local extraSuffix = #extras > 0 and (" " .. table.concat(extras, " ")) or ""
        diag:Log("snap", "%s type=%s shown=%s active=%s available=%s unknown=%s known=%s ready=%s readyIn=%s duration=%s mode=%s charges=%s/%s%s",
            alert.key,
            tostring(alert.type or "-"),
            tostring(row and row:IsShown() or false),
            tostring(alertWasActive[alert.key] or false),
            tostring(availability[alert.key]),
            tostring(unknownMap[alert.key] == true),
            tostring(tracker and tracker.known or false),
            tostring(tracker and tracker.ready),
            readyIn,
            tostring(tracker and tracker.duration or "-"),
            tostring(tracker and tracker.mode or "-"),
            tostring(tracker and tracker.currentCharges or "-"),
            tostring(tracker and tracker.maxCharges or "-"),
            extraSuffix)
    end
end
NDA.WriteDiagnosticSnapshot = WriteDiagnosticSnapshot

function NDA:RefreshModuleEvents()
    for event in pairs(registeredModuleEvents) do
        if not CORE_EVENTS[event] then eventFrame:UnregisterEvent(event) end
        registeredModuleEvents[event] = nil
    end

    local module = self.activeModule
    if not self.db or not self.db.enabled or not module or type(module.events) ~= "table" then return end
    local dispatchLabels = module.eventDispatchLabels or {}
    module.eventDispatchLabels = dispatchLabels
    local labelPrefix = "OnEvent:" .. tostring(module.specKey) .. ":"
    for event in pairs(CORE_EVENTS) do
        if not dispatchLabels[event] then dispatchLabels[event] = labelPrefix .. event end
    end
    for _, event in ipairs(module.events) do
        if not dispatchLabels[event] then dispatchLabels[event] = labelPrefix .. event end
        if not CORE_EVENTS[event] and not registeredModuleEvents[event]
            and (not PET_BATTLE_EVENTS[event] or SupportsPetBattleEvents()) then
            local ok
            if event == "UNIT_FLAGS" and module.hasLivingPetAlert and eventFrame.RegisterUnitEvent then
                ok = pcall(eventFrame.RegisterUnitEvent, eventFrame, event, "player", "pet")
            elseif PET_UNIT_EVENTS[event] and eventFrame.RegisterUnitEvent then
                ok = pcall(eventFrame.RegisterUnitEvent, eventFrame, event, "pet")
            elseif PLAYER_UNIT_EVENTS[event] and eventFrame.RegisterUnitEvent then
                ok = pcall(eventFrame.RegisterUnitEvent, eventFrame, event, "player")
            else
                ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
            end
            if ok then
                registeredModuleEvents[event] = true
            elseif NDADiag then
                NDADiag:Log("error", "failed to register event %s", tostring(event))
            end
        end
    end
end

local function SpecializationFunction(member, legacy)
    if type(C_SpecializationInfo) == "table" then
        local ok, func = pcall(function() return C_SpecializationInfo[member] end)
        if ok and type(func) == "function" then return func end
    end
    return type(legacy) == "function" and legacy or nil
end

local function PlainSpecializationRead(func, ...)
    if type(func) ~= "function" then return nil end
    local ok, value = pcall(func, ...)
    if not ok or issecretvalue(value) or value == nil then return nil end
    return value
end

local specIDCache = nil
local specReadDegraded = false

local function CurrentSpecID(allowCache)
    if allowCache == nil then allowCache = true end
    local getIndex = SpecializationFunction("GetSpecialization", GetSpecialization)
    local getInfo = SpecializationFunction("GetSpecializationInfo", GetSpecializationInfo)
    local index = PlainSpecializationRead(getIndex)
    local specID = (type(index) == "number" and index > 0)
        and PlainSpecializationRead(getInfo, index, false, false) or nil
    if type(specID) ~= "number" or specID <= 0 then specID = nil end

    if specID then
        if specReadDegraded and NDADiag then
            NDADiag:Log("spec", "specialization live read recovered (%s)", tostring(specID))
        end
        specReadDegraded = false
        specIDCache = specID
        return specID
    end

    if not specReadDegraded and NDADiag then
        if allowCache and specIDCache then
            NDADiag:Log("spec", "specialization read unavailable; using cached %s", tostring(specIDCache))
        else
            NDADiag:Log("spec", "specialization unresolved; alerts remain suppressed")
        end
    end
    specReadDegraded = true
    return allowCache and specIDCache or nil
end
NDA.GetSpecID = CurrentSpecID

local function RunDebugLine(index, writer)
    local ok, err = pcall(writer)
    if not ok then Msg("ERROR(" .. tostring(index) .. "): " .. tostring(err)) end
end

function NDA:RunDebug()
    local db = self.db
    local mod = self.activeModule

    Msg("--- NemDPSAlerts Debug ---")
    RunDebugLine(1, function()
        Msg("version=" .. tostring(self.VERSION)
            .. "  spec=" .. tostring(mod and mod.specKey or "none")
            .. "  specID=" .. tostring(self.activeSpec or 0)
            .. "  enabled=" .. tostring(db and db.enabled))
    end)
    RunDebugLine(2, function()
        Msg("profile=" .. tostring(self.profileDB and self.profileDB:ActiveName() or "Default")
            .. "  testMode=" .. tostring(self.testMode)
            .. "  unlocked=" .. tostring(self.frameUnlocked)
            .. "  specReadDegraded=" .. tostring(specReadDegraded))
    end)
    RunDebugLine(3, function()
        Msg("locale=" .. tostring(GetLocale and GetLocale() or "unknown")
            .. "  override=" .. tostring(db and db.localeOverride)
            .. "  channel=" .. tostring(db and db.soundChannel)
            .. "  flash=" .. tostring(db and db.flash))
    end)
    RunDebugLine(4, function()
        local now = GetTime and GetTime() or 0
        local voiceState = self:GetManagedVoiceStateV1()
        Msg("singleAlertMode=" .. tostring(db and db.singleAlertMode)
            .. "  voiceActive=" .. tostring(voiceState and voiceState.active or false)
            .. "  pendingPrio=" .. tostring(voiceState and voiceState.pendingPriority or 0)
            .. "  petYield=" .. tostring(self.lastPetYieldStatus or "-")
            .. "  peers=" .. FormatPeerVoiceSummary(now))
    end)
    RunDebugLine(5, function()
        local events = {}
        for event in pairs(registeredModuleEvents) do events[#events + 1] = event end
        table.sort(events)
        Msg("moduleEvents=" .. (#events > 0 and table.concat(events, ",") or "<none>"))
        if mod and mod.alerts then
            local unknownMap = mod.state and mod.state.unknown or {}
            local petStr = mod.hasLivingPetAlert
                and ("  pet=" .. FormatPetState(NDA.ReadLivingPet and NDA.ReadLivingPet() or nil)) or ""
            local unkCount = 0
            for _ in pairs(unknownMap) do unkCount = unkCount + 1 end
            Msg("alerts=" .. tostring(#mod.alerts) .. "  unknown=" .. tostring(unkCount) .. petStr)
            for _, alert in ipairs(mod.alerts) do
                local extra = ""
                if alert.type == "override-active" then
                    extra = " override=" .. ReadDiagnosticOverride(alert.overrideBaseSpellID)
                elseif alert.type == "resource-cap" or alert.type == "resource-threshold" then
                    local cur, maxP
                    if NDA.ReadPlayerPower then cur, maxP = NDA.ReadPlayerPower(alert.powerType) end
                    extra = (cur ~= nil and maxP ~= nil)
                        and string.format(" power=%s/%s", tostring(cur), tostring(maxP))
                        or " power=unknown"
                end
                if extra ~= "" or unknownMap[alert.key] == true then
                    Msg("  " .. tostring(alert.key) .. " type=" .. tostring(alert.type)
                        .. " unknown=" .. tostring(unknownMap[alert.key] == true) .. extra)
                end
            end
        end
    end)
    RunDebugLine(6, function()
        local labels = {}
        for label in pairs(self._errors) do labels[#labels + 1] = label end
        table.sort(labels)
        for _, label in ipairs(labels) do
            local entry = self._errors[label]
            Msg(string.format("  ERR [%s] %s (at %.1fs)", tostring(label),
                tostring(entry and entry.msg or "?"), entry and entry.time or 0))
        end
        Msg("errors logged: " .. tostring(#labels))
    end)
    RunDebugLine(7, function()
        if NDADiag then WriteDiagnosticSnapshot(NDADiag) end
    end)

    if mod and mod.Debug then
        SafeCall("Debug:" .. tostring(mod.specKey), mod.Debug, mod, db)
    end
end

local specRefreshGeneration = 0
local function StartLiveSpecRefresh()
    specRefreshGeneration = specRefreshGeneration + 1
    -- Events retry discovery. No repeating timer guesses when the API recovers.
    NDA:ActivateSpec(NDA.GetSpecID(false))
end

local identityDeferred = false

-- final=false defers an UNKNOWN identity to PLAYER_LOGIN. final=true binds an
-- identity still UNKNOWN to a session-only key map, so no guessed key persists.
local function InitializeAddon(final)
    local charKey, regionalFirst, isRegionalTwoName = ResolveCharKey()
    identityDeferred = not charKey and not final
    if identityDeferred then return end
    if isRegionalTwoName and type(NemDPSAlertsSV) == "table" then
        MigrateRegionalProfileKey(NemDPSAlertsSV, charKey, regionalFirst)
    end

    NemDPSAlertsSV = NDA.RepairSavedVariables(NemDPSAlertsSV, charKey, "Default")
    UI.RestoreGothamFont(NemDPSAlertsSV)
    local profileStore = NemDPSAlertsSV
    if not charKey then
        profileStore = { profiles = NemDPSAlertsSV.profiles, profileKeys = {} }
        charKey = UNRESOLVED_CHAR_KEY
    end
    NDA.profileDB = UI.MakeProfileDB(profileStore, charKey, "Default")
    local activeProfile = NDA.profileDB:ActiveTable()
    if NDA.MigrateProfile then NDA:MigrateProfile(activeProfile) end
    MergeDefaults(activeProfile, CORE_DEFAULTS)
    NDA.db = activeProfile

    if _G.NemDiagnostics and _G.NemDiagnostics.RegisterSource then
        NDADiag = _G.NemDiagnostics:RegisterSource("NemDPSAlerts", NDA.VERSION, "nda")
        NDA.Diag = NDADiag
        if _G.NemDiagnostics.RegisterAlertSnapshotProvider then
            _G.NemDiagnostics:RegisterAlertSnapshotProvider("NemDPSAlerts", WriteDiagnosticSnapshot)
        end
    end

    ApplySavedLocale(NDA.db)
    NDA:CreateDisplayFrame()
    NDA:BuildOptionsPanel()
    RegisterSlashCommands()
    NDA:RegisterAddonCompartment()
end

local function OnEvent(_, event, arg1, ...)
    local started = DiagnosticsActive() and _G.NemDiagnostics and _G.NemDiagnostics.verbose == true
        and debugprofilestop and debugprofilestop() or nil

    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then InitializeAddon(false) end
        return
    end
    if identityDeferred and event == "PLAYER_LOGIN" then InitializeAddon(true) end
    if not NDA.db then return end

    if event == "SPELL_DATA_LOAD_RESULT" then
        if not issecretvalue(arg1) and type(arg1) == "number" then
            local success = select(1, ...)
            if not issecretvalue(success) then
                if success == true then
                    if NDA:OnSpellDataLoaded(arg1) then
                        if NDA.panel and NDA.panel.root and NDA.panel.root:IsShown() and NDA.panel.onShow then
                            NDA.panel.onShow()
                        end
                        NDA:ScheduleEvaluate()
                    end
                elseif success == false then
                    NDA:OnSpellDataLoadFailed(arg1)
                end
            end
        end
        return
    end

    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        CancelAudioWake()
        cachedPresentation = nil
        NDA.inPetBattle = false
        NDA:RegisterAddonCompartment()
        specRefreshGeneration = specRefreshGeneration + 1
        ApplySavedLocale(NDA.db)
        NDA:RetryPendingSpellNames(nil, true)
        NDA:ActivateSpec(NDA.GetSpecID(), event == "PLAYER_ENTERING_WORLD")
        NDA:ApplyDisplaySettings()
        return
    end

    if event == "PLAYER_SPECIALIZATION_CHANGED" then
        if not issecretvalue(arg1) and (arg1 == "player" or arg1 == nil) then StartLiveSpecRefresh() end
        return
    end

    if PET_UNIT_EVENTS[event]
       and arg1 ~= nil and (issecretvalue(arg1) or arg1 ~= "pet") then
        return
    end

    if event == "UNIT_HEALTH" then
        local readPet = NDA.ReadLivingPet
        if type(readPet) == "function" then
            local petAlive = readPet()
            if lastPetAliveKnown and petAlive == lastPetAlive then
                return
            end
            lastPetAlive = petAlive
            lastPetAliveKnown = true
        end
    elseif event == "UNIT_PET" or (event == "UNIT_FLAGS" and not issecretvalue(arg1) and arg1 == "pet") then
        SyncCachedPetAlive()
    end

    if PLAYER_UNIT_EVENTS[event] and event ~= "UNIT_SPELLCAST_SUCCEEDED"
       and arg1 ~= nil then
        local allowPet = event == "UNIT_FLAGS" and NDA.activeModule and NDA.activeModule.hasLivingPetAlert
        if issecretvalue(arg1) or (arg1 ~= "player" and not (allowPet and arg1 == "pet")) then
            return
        end
    end

    -- A due audio wake cannot outrun the coalesced gameplay evaluation.
    CancelAudioWake()
    cachedPresentation = nil
    if event == "PLAYER_DEAD" then
        NDA.runtimeDead = true
        NDA.runtimeLifePending = false
    elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        ReconcileLifeAuthority(true)
    elseif NDA.runtimeLifePending and NDA.db.enabled then
        ReconcileLifeAuthority(true)
    end

    if event == "PLAYER_REGEN_DISABLED" then
        if NDA.testMode or testTicker then NDA:StopTestMode(true) end
        NDA:OnVoiceCombatStart()
    elseif event == "PLAYER_REGEN_ENABLED" then
        NDA:OnVoiceCombatEnd()
        -- Deliberate per-pull episodes belong only to combat-only mode. Always-
        -- visible alerts keep unchanged eligibility and heard state on END.
        -- ClearActiveAlerts never clears the four-second successful-start guard.
        if NDA.db.combatOnly ~= false then NDA:ClearActiveAlerts() end
        if specReadDegraded or not NDA.activeModule then StartLiveSpecRefresh() end
    elseif event == "SPELLS_CHANGED" and specReadDegraded then
        StartLiveSpecRefresh()
    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" and specReadDegraded then
        StartLiveSpecRefresh()
    elseif event == "PET_BATTLE_OPENING_START" then
        NDA.inPetBattle = true
    elseif event == "PET_BATTLE_OVER" or event == "ZONE_CHANGED_NEW_AREA" then
        NDA.inPetBattle = false
    elseif event == "PLAYER_DEAD" then
        NDA:CancelEvaluate()
        NDA:StopTestMode(true)
        NDA:ClearVoiceQueue()
        NDA:ClearActiveAlerts()
    end

    local module = NDA.activeModule
    if NDA.db.enabled and module and module.OnEvent and (not module.state or module.state.active) then
        local dispatchLabels = module.eventDispatchLabels
        local dispatchLabel = dispatchLabels and dispatchLabels[event]
            or ("OnEvent:" .. tostring(module.specKey) .. ":" .. event)
        local ok = SafeCall(dispatchLabel,
            module.OnEvent, module, NDA.db, event, arg1, ...)
        if not ok and NDA.CooldownTracker then
            NDA.CooldownTracker:InvalidateEvent(module.trackers, event, arg1, ...)
        end
    end
    NDA:ScheduleEvaluate()

    if started then
        NDADiag:Log("perf", "event=%s spec=%s ms=%.3f", event,
            tostring(module and module.specKey or "none"), debugprofilestop() - started)
    end
end

eventFrame:SetScript("OnEvent", OnEvent)
for event in pairs(CORE_EVENTS) do
    if PLAYER_UNIT_EVENTS[event] and eventFrame.RegisterUnitEvent then
        pcall(eventFrame.RegisterUnitEvent, eventFrame, event, "player")
    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
        -- Older interfaces listed in the TOC do not know this 12.1 event.
        pcall(eventFrame.RegisterEvent, eventFrame, event)
    else
        eventFrame:RegisterEvent(event)
    end
end
