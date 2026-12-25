-- Nem: DPS Alerts (NemSafeValues.lua)
-- Centralized Patch 12.1+ secret, inaccessible, throwing-index, and non-finite value guards.

local _, ns = ...
ns = type(ns) == "table" and ns or {}

local Safe = {}
ns.Safe = Safe

local pcall = pcall
local type = type
local math_huge = math.huge

local function IndexField(tbl, key)
    return tbl[key]
end

local function TableLength(tbl)
    return #tbl
end

local function IsSecret(value)
    local fn = issecretvalue
    if type(fn) ~= "function" then return false end
    local ok, secret = pcall(fn, value)
    return (not ok) or secret == true
end
Safe.IsSecret = IsSecret

local function IsAccessible(value)
    if IsSecret(value) or value == nil then return false end
    local fn = canaccessvalue
    if type(fn) ~= "function" then return true end
    local ok, accessible = pcall(fn, value)
    return ok and (not IsSecret(accessible)) and accessible == true
end
Safe.IsAccessible = IsAccessible

local function AccessibleOrNil(value)
    if IsSecret(value) then return nil end
    local fn = canaccessvalue
    if type(fn) == "function" then
        local ok, accessible = pcall(fn, value)
        if not ok or IsSecret(accessible) or accessible ~= true then return nil end
    end
    if value == nil then return nil end
    return value
end
Safe.AccessibleOrNil = AccessibleOrNil

local function Number(value)
    if not IsAccessible(value) or type(value) ~= "number" then return nil end
    if value ~= value or value == math_huge or value == -math_huge then return nil end
    return value
end
Safe.Number = Number

local function Length(source)
    if not IsAccessible(source) or type(source) ~= "table" then return nil end
    local ok, count = pcall(TableLength, source)
    if not ok then return nil end
    return Number(count)
end
Safe.Length = Length

local function Boolean(value)
    if not IsAccessible(value) or type(value) ~= "boolean" then return nil end
    return value
end
Safe.Boolean = Boolean

local function String(value)
    if not IsAccessible(value) or type(value) ~= "string" then return nil end
    return value
end
Safe.String = String

local function NonEmptyString(value)
    local s = String(value)
    if s == nil or s == "" then return nil end
    return s
end
Safe.NonEmptyString = NonEmptyString

-- Returns ok, value. ok=false means unreadable (secret/inaccessible/thrown/non-table),
-- distinct from ok=true, nil (table field is genuinely absent).
local function RawField(source, key)
    if IsSecret(source) or not IsAccessible(source) or type(source) ~= "table" then return false end
    local ok, field = pcall(IndexField, source, key)
    if not ok or IsSecret(field) then return false end
    if field == nil then return true, nil end
    if not IsAccessible(field) then return false end
    return true, field
end
Safe.RawField = RawField

local function ReadField(source, key)
    if not IsAccessible(source) then return nil end
    local ok, field = pcall(IndexField, source, key)
    if not ok or not IsAccessible(field) then return nil end
    return field
end
Safe.ReadField = ReadField

local function Call(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end
Safe.Call = Call

local function ReadNumber(fn, ...)
    local ok, value = Call(fn, ...)
    if not ok then return nil end
    return Number(value)
end
Safe.ReadNumber = ReadNumber

local function ReadBoolean(fn, ...)
    local ok, value = Call(fn, ...)
    if not ok then return nil end
    return Boolean(value)
end
Safe.ReadBoolean = ReadBoolean

local function ReadPlainPair(func, ...)
    local ok, first, second = Call(func, ...)
    if not ok then return nil, nil end
    return AccessibleOrNil(first), AccessibleOrNil(second)
end
Safe.ReadPlainPair = ReadPlainPair
