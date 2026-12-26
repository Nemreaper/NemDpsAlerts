-- Nem: DPS Alerts (NemDPSAlerts.lua)
-- Core Engine, Settings Integration, Voice Priority Queue, and Display Frame
-- Target Environment: Retail WoW Patch 12.1 (Midnight Ready)
-- Author: Nemreaper

local ADDON_NAME, ns = ...
local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local UI = ns.UI
local Safe = ns.Safe

-- Global Addon Object & Aliases
local NemDPSAlerts = {}
_G.NemDPSAlerts = NemDPSAlerts
local NDA = NemDPSAlerts
ns.NDA = NDA

NDA.VERSION = "v12.1.21"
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

ns.NDA_ROOT = NDA_ROOT
ns.NDA_FONTS = NDA_FONTS
ns.NDA_MEDIA = NDA_MEDIA
local VOICE_PRIO_NORMAL = NDA.VOICE_PRIO_NORMAL
local TTS_DISPLAY = {}
ns.TTS_DISPLAY = TTS_DISPLAY

-------------------------------------------------------------------------------
-- Patch 12.1 Secret Values & Safety Guards
-------------------------------------------------------------------------------
local issecretvalue = Safe.IsSecret
local AccessibleOrNil = Safe.AccessibleOrNil
local ReadPlainPair = Safe.ReadPlainPair
local geterrorhandler = geterrorhandler
local NDADiag
NDA._errors = {}

local function DiagnosticsActive()
    return NDADiag and NDADiag.IsActive and NDADiag:IsActive() == true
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
    local template = alert[field]
    if alert.spellName and template:find("%s", 1, true) then
        local locale = L:GetLocale()
        local failed = alert.spellLookupFailed == true
        local value = failed and L:GetDefaultString(template) or L[template]
        local name = alert.spellName
        local needsUpper = false
        if field == "label" and (failed or locale == "enUS") then
            name = alert.spellFallback
        end
        if field == "text" and (failed or locale == "enUS")
           and alert.textSpellFallback then
            name = alert.textSpellFallback
        elseif field == "text" then
            needsUpper = true
        end
        if field == "text" then
            if alert._cachedTextFmt == value
                and alert._cachedTextRawName == name
                and alert._cachedTextUpper == needsUpper
                and alert._cachedTextValue ~= nil then
                return alert._cachedTextValue
            end
            local resolved = needsUpper and NDA._UpperUTF8(name) or name
            local formatted = string.format(value, resolved)
            alert._cachedTextFmt = value
            alert._cachedTextRawName = name
            alert._cachedTextUpper = needsUpper
            alert._cachedTextValue = formatted
            return formatted
        elseif field == "label" then
            if alert._cachedLabelFmt == value
                and alert._cachedLabelRawName == name
                and alert._cachedLabelValue ~= nil then
                return alert._cachedLabelValue
            end
            local formatted = string.format(value, name)
            alert._cachedLabelFmt = value
            alert._cachedLabelRawName = name
            alert._cachedLabelValue = formatted
            return formatted
        end
        return string.format(value, name)
    end
    return L[template]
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


ns.BUNDLED_FONTS = BUNDLED_FONTS
ns.Msg = Msg
ns.ColorText = ColorText
ns.GetAlertString = GetAlertString

local LibStub = _G.LibStub
local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
ns.LSM = LSM
if LSM then
    for _, f in ipairs(BUNDLED_FONTS) do
        LSM:Register("font", f.name, f.path)
    end
end

local function FetchLSMMediaPath(mediaType, name)
    if not LSM or type(name) ~= "string" or name == "" then return nil end
    local ok, path = pcall(LSM.Fetch, LSM, mediaType, name, true)
    if not ok or type(path) ~= "string" or path == "" then return nil end
    return (path:gsub("/", "\\"))
end
ns.FetchLSMMediaPath = FetchLSMMediaPath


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

local function ApplySavedLocale(db)
    local locale = db and db.localeOverride or "auto"
    if not locale or locale == "auto" then locale = (GetLocale and GetLocale()) or "enUS" end
    L:ApplyLocale(locale)
end

ns.ApplySavedLocale = ApplySavedLocale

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
    if self.InvalidateProfileSchema then self:InvalidateProfileSchema() end

    -- Merge spec defaults into CORE_DEFAULTS
    if module.defaults then
        if ns.MergeDefaults then ns.MergeDefaults(CORE_DEFAULTS, module.defaults) end
    end

    for _, alert in ipairs(module.alerts) do
        if alert.defaultSound and alert.soundFile then
            self:RegisterBundledSound(alert.defaultSound, alert.soundFile)
            if not (self.IsGenericSound and self.IsGenericSound(alert.defaultSound)) then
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
local evaluationModule = nil
local evaluationCallback = nil
local evaluationCallbackGen = -1

local function GetEvaluationCallback(generation)
    if evaluationCallback and evaluationCallbackGen == generation then
        return evaluationCallback
    end
    evaluationCallbackGen = generation
    evaluationCallback = function()
        if generation ~= evaluationGeneration or NDA.activeModule ~= evaluationModule then return end
        evaluationPending = false
        evaluationModule = nil
        NDA:EvaluateCurrentSpec()
    end
    return evaluationCallback
end

function NDA:CancelEvaluate()
    evaluationGeneration = evaluationGeneration + 1
    evaluationPending = false
    evaluationModule = nil
end

function NDA:ScheduleEvaluate(delay)
    if evaluationPending or not self.db or not self.db.enabled then return end
    local module = self.activeModule
    if not module or (module.state and not module.state.active) then return end
    evaluationPending = true
    evaluationModule = module
    C_Timer.After(delay or 0, GetEvaluationCallback(evaluationGeneration))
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
-- Display Frame & Scaled Text Banner Engine
-------------------------------------------------------------------------------
local IMMEDIATE_DISSOLVE = { immediate = true }
local EMPTY_OPTS = {}
local WHITE_COLOR = { r = 1, g = 1, b = 1 }
local EMPTY_TIERS = {}

local displayFrame = nil
local breathGroup = nil
local alertRows = {}
local moverFrame = nil
local singleAlertDisplayKey = nil
local alertWasActive = {}
local cachedPresentation
local cachedPresentationPool = {}
local presentationSerial = 0
local suspendedUntil, suspendedTimer
local presentationGeneration = 0
local lastBreathGroup, lastBreathStyle, lastBreathEnabled, lastBreathMask
NDA._displayScratch = {
    activeSet = {},
    observedSet = {},
    activeTiers = {},
    soundCandidates = {},
    soundCandidatePool = {},
}

local function ClearCachedPresentation()
    presentationSerial = presentationSerial + 1
    cachedPresentation = nil
end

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

local function ReplayPresentation()
    local cached = cachedPresentation
    if cached and NDA.activeModule == cached.module and NDA.db == cached.db
        and cached.db.enabled and not NDA.testMode
        and cached.module.state and cached.module.state.active then
        NDA:UpdateAlertDisplay(cached.active, cached.unknown)
    end
end

ns.ReplayPresentation = ReplayPresentation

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
ns.ResolveFontPath = ResolveFontPath

local function ResolveRelativeFrame(db)
    -- Imported and recovered profiles only accept UIParent today. Keep the read
    -- centralized so the persisted field is authoritative without opening an
    -- arbitrary-global anchor path.
    if db and db.relativeTo == "UIParent" then return UIParent end
    return UIParent
end
NDA.ResolveRelativeFrame = ResolveRelativeFrame

local ALERT_OFFSET_LIMIT = 400
ns.ALERT_OFFSET_LIMIT = ALERT_OFFSET_LIMIT

local function ClampAlertOffset(value)
    local number = Safe.Number(tonumber(value))
    if not number or number <= -1000000 or number >= 1000000 then return nil end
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
ns.ClampAlertOffset = ClampAlertOffset

local PET_LANE_SPECS = {
    HUNTER_BEASTMASTERY = true,
    HUNTER_MARKSMANSHIP = true,
    HUNTER_SURVIVAL = true,
    WARLOCK_AFFLICTION = true,
    WARLOCK_DEMONOLOGY = true,
    WARLOCK_DESTRUCTION = true,
    DK_UNHOLY = true,
    MAGE_FROST = true,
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
        or (mod and (mod.hasPetLane == true or (mod.specKey and PET_LANE_SPECS[mod.specKey] == true)))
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
        local col = (db.alertColors and db.alertColors[key]) or row.defaultColor or WHITE_COLOR
        row.text:SetTextColor(col.r or 1, col.g or 1, col.b or 1, 1)
        row._lastText = nil
        row._lastCustomText = nil
        row._lastBaseText = nil
        row._lastChargeSuffix = nil
        row._lastChargeCur = nil
        row._lastChargeMax = nil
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
    row.defaultColor = alertDef.defaultColor or WHITE_COLOR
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

ns.Decorate = Decorate

local function ReadChargeCapCounts(db, mod, alert)
    if not db or db.showChargeCapCount == false then return false, nil, nil end
    if not alert or alert.type ~= "charge-cap" then return false, nil, nil end
    local tracker = mod and mod.trackers and mod.trackers.trackers and mod.trackers.trackers[alert.key]
    if not tracker or tracker.mode ~= "charge-cap" then return false, nil, nil end
    local maximum = tracker.maxCharges
    if type(maximum) ~= "number" or maximum <= 1 or maximum % 1 ~= 0 then return false, nil, nil end
    local current = tracker.currentCharges
    if type(current) == "number" and current >= 0 and current % 1 == 0 then
        return true, current, maximum
    end
    return true, -1, maximum
end

function NDA:IsPresentationCurrent(presentation, mod, db, moduleState)
    return cachedPresentation ~= nil and presentationSerial == presentation
        and self.db == db and self.activeModule == mod
        and mod.state == moduleState and db.enabled and not self.testMode and not self.runtimeDead
end

function NDA:ClearActiveAlerts()
    if self.CancelAudioWake then self:CancelAudioWake() end
    CancelSuspendedOwner()
    ClearCachedPresentation()
    for _, row in pairs(alertRows) do
        row.alertActive = false
        UI.DissolveFrame(row, IMMEDIATE_DISSOLVE)
        row:Hide()
    end
    SyncBreathingPlayback(self.db or CORE_DEFAULTS, EMPTY_TIERS, true)
    wipe(alertWasActive)
    singleAlertDisplayKey = nil
end

function NDA:UpdateAlertDisplay(activeAlerts, unknown)
    if self.CancelAudioWake then self:CancelAudioWake() end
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
        for i = 1, #activeAlerts do
            local k = activeAlerts[i]
            if type(k) == "table" and k.key then
                activeSet[k.key] = true
            elseif type(k) == "string" then
                activeSet[k] = true
            end
        end
    end

    local db = self.db
    -- Plain event-maintained evidence only; expiry callbacks do not Evaluate.
    -- Invariant: module:Evaluate reuses its per-module `_activeScratch` and
    -- `_unknownScratch` tables and nothing mutates them between Evaluate and
    -- ReplayPresentation (OnEvent invalidates cachedPresentation before the next
    -- Evaluate). Pooling cachedPresentationPool avoids per-update table garbage
    -- while monotonic `presentationSerial` preserves the exact staleness check
    -- across re-entrant UpdateAlertDisplay / ClearActiveAlerts / OnEvent calls
    -- during DispatchAlertVoices, leaving `presentationGeneration` untouched.
    presentationSerial = presentationSerial + 1
    cachedPresentationPool.module = mod
    cachedPresentationPool.db = db
    cachedPresentationPool.active = activeAlerts
    cachedPresentationPool.unknown = unknown
    cachedPresentation = cachedPresentationPool
    local presentation, moduleState = presentationSerial, mod.state
    local alerts = mod.alerts
    local alertCount = #alerts
    for key in pairs(activeSet) do observedSet[key] = true end
    if db.singleAlertMode then
        local incumbent = singleAlertDisplayKey
        local incumbentAlert = incumbent and mod.alertByKey and mod.alertByKey[incumbent]
        local incumbentEnabledKey = incumbentAlert and incumbentAlert._enabledKey
            or (incumbent and (incumbent .. "Enabled"))
        local reserved = incumbent and not activeSet[incumbent] and unknown and unknown[incumbent]
            and db[incumbentEnabledKey] ~= false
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
        for index = 1, alertCount do
            local alert = alerts[index]
            local key = alert.key
            if activeSet[key] and db[alert._enabledKey or (key .. "Enabled")] ~= false then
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

    local soundCandidates = scratch.soundCandidates
    local soundCandidatePool = scratch.soundCandidatePool
    local soundCandidateCount = 0
    if #soundCandidates > 0 then wipe(soundCandidates) end
    local activeTiers = scratch.activeTiers
    wipe(activeTiers)
    for alertIndex = 1, alertCount do
        local alert = alerts[alertIndex]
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

            if not alertWasActive[key] and (self.HasEnabledAlertSound and self.HasEnabledAlertSound(db, alert)) then
                soundCandidateCount = soundCandidateCount + 1
                local candidate = soundCandidatePool[soundCandidateCount]
                if not candidate then
                    candidate = {}
                    soundCandidatePool[soundCandidateCount] = candidate
                end
                candidate.alert = alert
                candidate.priority = tier
                candidate.rank = db.singleAlertMode and not self.testMode and alert.rank or nil
                candidate.order = alertIndex
                soundCandidates[soundCandidateCount] = candidate
            end
            local customText = db[alert._alertTextKey or (key .. "AlertText")]
            if customText and customText ~= "" then
                if row._lastCustomText ~= customText or row._lastBaseText ~= nil then
                    row._lastCustomText = customText
                    row._lastBaseText = nil
                    row._lastChargeSuffix = nil
                    row._lastChargeCur = nil
                    row._lastChargeMax = nil
                    if row._lastText ~= customText then
                        row.text:SetText(customText)
                        row._lastText = customText
                    end
                end
            else
                local baseText = GetAlertString(alert, "text")
                local hasCharge, chargeCur, chargeMax = false, nil, nil
                if not self.testMode then
                    hasCharge, chargeCur, chargeMax = ReadChargeCapCounts(db, mod, alert)
                end
                if row._lastCustomText ~= nil
                    or row._lastBaseText ~= baseText
                    or row._lastChargeSuffix ~= hasCharge
                    or row._lastChargeCur ~= chargeCur
                    or row._lastChargeMax ~= chargeMax then
                    row._lastCustomText = nil
                    row._lastBaseText = baseText
                    row._lastChargeSuffix = hasCharge
                    row._lastChargeCur = chargeCur
                    row._lastChargeMax = chargeMax
                    local displayText
                    if hasCharge then
                        local suffix = (chargeCur and chargeCur >= 0)
                            and string.format("(%d/%d)", chargeCur, chargeMax)
                            or "(MAX)"
                        displayText = Decorate(baseText .. " " .. suffix)
                    else
                        displayText = Decorate(baseText)
                    end
                    if row._lastText ~= displayText then
                        row.text:SetText(displayText)
                        row._lastText = displayText
                    end
                end
            end

            local col = (db.alertColors and db.alertColors[key]) or alert.defaultColor or WHITE_COLOR
            local r, g, b = col.r or 1, col.g or 1, col.b or 1
            if row._lastR ~= r or row._lastG ~= g or row._lastB ~= b then
                row.text:SetTextColor(r, g, b, 1)
                row._lastR, row._lastG, row._lastB = r, g, b
            end

            if not row:IsShown() or UI.IsFrameDissolving(row) then
                UI.RiseFrame(row, EMPTY_OPTS)
            end
        else
            row.alertActive = false
            local isUnknown = (unknown and unknown[key] == true)
            if row:IsShown() then
                if isUnknown then
                    UI.DissolveFrame(row, IMMEDIATE_DISSOLVE)
                elseif not UI.IsFrameDissolving(row) then
                    UI.DissolveFrame(row, EMPTY_OPTS)
                end
            end
        end
    end
    SyncBreathingPlayback(db, activeTiers)

    for key in pairs(alertWasActive) do
        if not observedSet[key] and not (unknown and unknown[key]) then alertWasActive[key] = nil end
    end

    if soundCandidateCount > 0 and not self.testMode and self.DispatchAlertVoices then
        self:DispatchAlertVoices(soundCandidates, presentation, mod, db, moduleState, alertWasActive)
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

local specResolver = nil
local specResolverRefreshOnEnable = false

function NDA:SetSpecResolver(resolverFn, opts)
    if resolverFn ~= nil and type(resolverFn) ~= "function" then return false end
    specResolver = resolverFn
    specResolverRefreshOnEnable = type(opts) == "table" and opts.refreshOnEnable == true
    return true
end

function NDA:SetUnsupportedGateReasonProvider(providerFn)
    if providerFn ~= nil and type(providerFn) ~= "function" then return false end
    self._unsupportedGateReasonProvider = providerFn
    return true
end

function NDA:SetEnabled(enabled)
    if not self.db then return false end
    self.db.enabled = enabled == true
    if self.db.enabled then
        if specResolverRefreshOnEnable then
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
    override = ok and Safe.Number(override) or nil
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
        (NDA.FormatPeerVoiceSummary and NDA.FormatPeerVoiceSummary(now) or "none"))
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
local function ResolveCurrentSpecID(allowCache)
    if specResolver then return specResolver(allowCache) end
    return CurrentSpecID(allowCache)
end
NDA.GetSpecID = ResolveCurrentSpecID

local debugSections = {}

function NDA:RegisterDebugSection(name, fn)
    if type(name) ~= "string" or name == "" or type(fn) ~= "function" then return false end
    for _, entry in ipairs(debugSections) do
        if entry.name == name then
            entry.fn = fn
            return true
        end
    end
    debugSections[#debugSections + 1] = { name = name, fn = fn }
    return true
end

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
            .. "  peers=" .. (NDA.FormatPeerVoiceSummary and NDA.FormatPeerVoiceSummary(now) or "none"))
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
    for _, section in ipairs(debugSections) do
        local emit = self.Msg or Msg
        local ok, sectionLines = pcall(section.fn, self, db)
        if not ok then
            emit(section.name .. " debug failed: " .. tostring(sectionLines))
        elseif type(sectionLines) == "table" then
            for _, line in ipairs(sectionLines) do emit(line) end
        end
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
    local charKey, regionalFirst, isRegionalTwoName = NDA.ResolveCharKey()
    identityDeferred = not charKey and not final
    if identityDeferred then return end
    if isRegionalTwoName and type(NemDPSAlertsSV) == "table" then
        NDA.MigrateRegionalProfileKey(NemDPSAlertsSV, charKey, regionalFirst)
    end

    NemDPSAlertsSV = NDA.RepairSavedVariables(NemDPSAlertsSV, charKey, "Default")
    UI.RestoreGothamFont(NemDPSAlertsSV)
    local profileStore = NemDPSAlertsSV
    if not charKey then
        profileStore = { profiles = NemDPSAlertsSV.profiles, profileKeys = {} }
        charKey = NDA.UNRESOLVED_CHAR_KEY
    end
    NDA.profileDB = UI.MakeProfileDB(profileStore, charKey, "Default")
    local activeProfile = NDA.profileDB:ActiveTable()
    if NDA.MigrateProfile then NDA:MigrateProfile(activeProfile) end
    ns.MergeDefaults(activeProfile, CORE_DEFAULTS)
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
        if NDA.CancelAudioWake then NDA:CancelAudioWake() end
        ClearCachedPresentation()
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
    if NDA.CancelAudioWake then NDA:CancelAudioWake() end
    ClearCachedPresentation()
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
