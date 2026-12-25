local NDA = rawget(_G, "NemDPSAlerts")
local projectID, camelotID = rawget(_G, "WOW_PROJECT_ID"), rawget(_G, "WOW_PROJECT_CAMELOT")
if type(NDA) ~= "table" or projectID == nil or projectID ~= camelotID then return end

local _, ns = ...
local Safe = type(ns) == "table" and ns.Safe
local L = type(ns) == "table" and ns.L or setmetatable({}, { __index = function(_, k) return k end })
local Gate = NDA.ForeverGate or (type(ns) == "table" and ns.ForeverGate)
if type(Gate) ~= "table" or type(Safe) ~= "table" then return end

local Forever = { classes = {}, modules = {}, selected = nil }
NDA.Forever = Forever
if type(ns) == "table" then ns.Forever = Forever end

local CT = NDA.CooldownTracker
local PREFIX = "NemDpsAlerts Forever: "
local CAT_POWER_TYPE = 3
local COMBO_POWER_TYPE = 4

-- ChrSpecialization rows named after the class at 70888: the one spec Forever reports.
Forever.CLASS_SPEC_IDS = {
    MAGE = 1482, DRUID = 1484, HUNTER = 1485, PALADIN = 1486, PRIEST = 1487,
    ROGUE = 1488, SHAMAN = 1489, WARLOCK = 1490, WARRIOR = 1491,
}
-- Synthetic module IDs: base + 1..9, one decade per class, never a real spec ID.
Forever.SYNTHETIC_BASE = {
    DRUID = 1600110, HUNTER = 1600120, MAGE = 1600130, PALADIN = 1600140, PRIEST = 1600150,
    ROGUE = 1600160, SHAMAN = 1600170, WARLOCK = 1600180, WARRIOR = 1600190,
}

local DEF_FIELDS = { class = true, soundPrefix = true, modules = true }
local MODULE_FIELDS = { key = true, specID = true, name = true, mainTabs = true, alerts = true, extraEvents = true }
local ALERT_FIELDS = {
    key = true, type = true, spellID = true, spellIDs = true, castSpellIDs = true, knownSpellIDs = true,
    excludeKnownSpellIDs = true, cooldown = true, recharge = true, usable = true, usableSpellID = true,
    powerType = true, threshold = true, belowMax = true, label = true, text = true, cue = true,
    spellFallback = true, textSpellFallback = true, defaultColor = true, yOffset = true, priority = true,
    rank = true, enabled = true, soundEnabled = true, soundFile = true, defaultSound = true,
    defaultSoundName = true, noTest = true, noSound = true, chargePhaseSpellIDs = true,
    requireLivingPet = true, exclusiveGroup = true, oocOnly = true, enchantSlots = true,
    overrideBaseSpellID = true, suppressedOverrideSpellIDs = true,
    requires = true, baseline = true, form = true, comboTarget = true,
}
local FORMS = { cat = true }
local SAVED_SUFFIXES = { "Enabled", "SoundEnabled", "SoundName", "AlertText", "TimerShown" }

local IsSecret = Safe.IsSecret
local IsAccessible = Safe.IsAccessible
local SafeNumber = Safe.Number
local SafeBoolean = Safe.Boolean
local ReadField = Safe.ReadField
local RawField = Safe.RawField
local ReadNumber = Safe.ReadNumber

local function Logger()
    local logger = NDA.Diag
    if type(logger) ~= "table" or type(logger.Log) ~= "function" or type(logger.IsActive) ~= "function" then
        return nil
    end
    local ok, active = pcall(logger.IsActive, logger)
    return ok and active == true and logger or nil
end

local function Log(fmt, ...)
    local logger = Logger()
    if logger then pcall(logger.Log, logger, "forever", fmt, ...) end
end

-- E17: Forever OOC pre-pull weapon enchant reminder using C_PaperDollInfo directly
-- (INVSLOT_MAINHAND = 16, INVSLOT_OFFHAND = 17). Never calls deprecated GetWeaponEnchantInfo.
-- TemporaryItemEnchantInfo fields: hasExpirationTime (bool), remainingTimeMs (number), enchantID (number).
local ITEM_CLASS_WEAPON = 2

local function ReadSlotEnchant(slot)
    local paperDoll = rawget(_G, "C_PaperDollInfo")
    local getInfo = ReadField(paperDoll, "GetTemporaryEnchantmentInfo")
    if type(getInfo) ~= "function" then return nil end
    local ok, info = pcall(getInfo, slot)
    if not ok or IsSecret(info) then return nil end
    if info == nil then return false end
    if not IsAccessible(info) or type(info) ~= "table" then return nil end
    local okHasExp, hasExp = RawField(info, "hasExpirationTime")
    if not okHasExp then return nil end
    if hasExp == true then
        local rem = SafeNumber(ReadField(info, "remainingTimeMs"))
        if rem == nil then return nil end
        return rem > 0
    end
    if hasExp == false then
        local enchId = SafeNumber(ReadField(info, "enchantID"))
        if enchId == nil then return nil end
        return enchId > 0
    end
    -- Missing or non-boolean hasExpirationTime: read explicit remainingTimeMs if present,
    -- otherwise return nil (UNKNOWN) instead of assuming an enchant is active.
    local rem = SafeNumber(ReadField(info, "remainingTimeMs"))
    if rem ~= nil then return rem > 0 end
    return nil
end

local function IsWeaponItem(itemID)
    local itemApi = rawget(_G, "C_Item")
    local getInstant = ReadField(itemApi, "GetItemInfoInstant")
    if type(getInstant) ~= "function" then return nil end
    local ok, _, _, _, _, _, classID = pcall(getInstant, itemID)
    if not ok then return nil end
    classID = SafeNumber(classID)
    if classID == nil then return nil end
    return classID == ITEM_CLASS_WEAPON
end

local function HasEquippedSlotItem(slot)
    if slot == 17 then
        local paperDoll = rawget(_G, "C_PaperDollInfo")
        local offhandHasWeapon = ReadField(paperDoll, "OffhandHasWeapon")
        if type(offhandHasWeapon) == "function" then
            local ok, hasWeapon = pcall(offhandHasWeapon)
            if not ok then return nil end
            return SafeBoolean(hasWeapon)
        end
    end
    local getItem = rawget(_G, "GetInventoryItemID")
    if type(getItem) ~= "function" then return slot == 16 end
    local ok, itemID = pcall(getItem, "player", slot)
    if not ok or IsSecret(itemID) then return nil end
    if itemID == nil then return false end
    if not IsAccessible(itemID) then return nil end
    local idNum = SafeNumber(itemID)
    if idNum == nil or idNum <= 0 then return false end
    if slot == 17 then
        local isWeapon = IsWeaponItem(idNum)
        if isWeapon ~= nil then return isWeapon end
    end
    return true
end

function Forever.ReadMissingWeaponEnchant(alert)
    local slots = (alert and alert.enchantSlots) or { 16, 17 }
    local sawUnknown = false
    for _, slot in ipairs(slots) do
        local equipped = HasEquippedSlotItem(slot)
        if equipped == nil then
            sawUnknown = true
        elseif equipped == true then
            local hasEnchant = ReadSlotEnchant(slot)
            if hasEnchant == false then return true end
            if hasEnchant == nil then sawUnknown = true end
        end
    end
    if sawUnknown then return nil end
    return false
end

if type(NDA.RegisterAlertType) == "function" then
    NDA:RegisterAlertType("weapon-enchant", {
        oocOnly = true,
        evaluate = Forever.ReadMissingWeaponEnchant,
        events = { "WEAPON_ENCHANT_CHANGED", "UNIT_INVENTORY_CHANGED" },
    })
end
local catForm, catRead = nil, false

local function ReadCatForm()
    catRead = true
    local powerType = ReadNumber(UnitPowerType, "player")
    if powerType == nil then
        catForm = nil
    else
        catForm = powerType == CAT_POWER_TYPE
    end
    return catForm
end

function Forever.CatForm()
    if not catRead then return ReadCatForm() end
    return catForm
end

-- Combo points live on the target. true only when readable and at the live cap
-- (minus optional 1-point cap buffer when configured).
function Forever.ComboAtCap(buffer)
    local points = ReadNumber(GetComboPoints, "player", "target")
    local maximum = ReadNumber(UnitPowerMax, "player", COMBO_POWER_TYPE)
    if points == nil or maximum == nil or maximum <= 0 then return nil end
    local offset = buffer == 1 and 1 or 0
    return points >= math.max(1, maximum - offset)
end

local function RequirementState(req)
    if req.node then return Gate.TalentTaken(req.node, req.entry) end
    local list, any = req.allOf, false
    if req.anyOf then list, any = req.anyOf, true end
    local sawNil = false
    for _, child in ipairs(list) do
        local state = RequirementState(child)
        if any and state == true then return true end
        if not any and state == false then return false end
        if state == nil then sawNil = true end
    end
    if sawNil then return nil end
    return not any
end
Forever.RequirementState = RequirementState

function Forever.AlertState(alert)
    local state = true
    if alert.requires then state = RequirementState(alert.requires) end
    if state ~= false and alert.form == "cat" then
        local cat = Forever.CatForm()
        if cat == false then return false end
        if cat == nil then state = nil end
    end
    return state
end

local function Fail(path, reason)
    error(PREFIX .. path .. ": " .. reason, 0)
end

local function IsPositiveInteger(value)
    return type(value) == "number" and value > 0 and value % 1 == 0
end

local function IsArray(value)
    if type(value) ~= "table" then return false end
    local n = #value
    for key in pairs(value) do
        if type(key) ~= "number" or key < 1 or key > n or key % 1 ~= 0 then return false end
    end
    return n > 0
end

local function ValidateRequirement(path, req, watch)
    if type(req) ~= "table" then Fail(path, "requires must be a table") end
    local fields = 0
    for _ in pairs(req) do fields = fields + 1 end
    if req.node ~= nil then
        if not IsPositiveInteger(req.node) then Fail(path, "requirement node must be a positive integer") end
        if req.entry == nil then Fail(path, "requirement node " .. req.node .. " has no entry") end
        if not IsPositiveInteger(req.entry) then Fail(path, "requirement entry must be a positive integer") end
        if fields ~= 2 then Fail(path, "a node requirement takes only node and entry") end
        watch[#watch + 1] = req
        return
    end
    local list = req.anyOf or req.allOf
    if list == nil or fields ~= 1 then Fail(path, "requires needs exactly one of node, anyOf or allOf") end
    if not IsArray(list) then Fail(path, "anyOf / allOf must be a non-empty list") end
    for i, child in ipairs(list) do ValidateRequirement(path .. "[" .. i .. "]", child, watch) end
end

local function ValidateAlert(class, path, alert, watch, rawKeys)
    if type(alert) ~= "table" then Fail(path, "alert must be a table") end
    for field in pairs(alert) do
        if not ALERT_FIELDS[field] then Fail(path, "unknown alert field " .. tostring(field)) end
    end
    local key = alert.key
    if type(key) ~= "string" or not key:match("^%a[%w]*$") then
        Fail(path, "alert key must match %a[%w]*")
    end
    path = path .. "/" .. key
    if key == "voice" then Fail(path, "alert key voice is reserved") end
    if rawKeys[key] then Fail(path, "duplicate alert key") end
    rawKeys[key] = true
    local core = NDA.CORE_DEFAULTS or {}
    for _, suffix in ipairs(SAVED_SUFFIXES) do
        if core[key .. suffix] ~= nil then Fail(path, "saved key " .. key .. suffix .. " collides with a core setting") end
    end
    if (alert.requires ~= nil) == (alert.baseline == true) then
        Fail(path, "needs exactly one of requires or baseline = true")
    end
    if alert.baseline ~= nil and alert.baseline ~= true then Fail(path, "baseline must be true or absent") end
    if alert.requires ~= nil then ValidateRequirement(path, alert.requires, watch) end
    if alert.form ~= nil and not FORMS[alert.form] then Fail(path, "unknown form " .. tostring(alert.form)) end
    if alert.comboTarget ~= nil then
        if alert.comboTarget ~= true then Fail(path, "comboTarget must be true or absent") end
        if alert.type ~= "resource-cap" or alert.powerType ~= COMBO_POWER_TYPE then
            Fail(path, "comboTarget needs a resource-cap alert with powerType 4")
        end
    end
    if type(alert.cooldown) == "number" and alert.cooldown > 60 then Fail(path, "cooldown exceeds 60 seconds") end
    if type(alert.recharge) == "number" and alert.recharge > 60 then Fail(path, "recharge exceeds 60 seconds") end
end

local usedSynthetic = {}

local function ValidateDefinition(def)
    if type(def) ~= "table" then Fail("?", "class definition must be a table") end
    local class = def.class
    if type(class) ~= "string" or not Forever.CLASS_SPEC_IDS[class] or not Gate.CLASSES[class] then
        Fail(tostring(class), "unknown class")
    end
    for field in pairs(def) do
        if not DEF_FIELDS[field] then Fail(class, "unknown definition field " .. tostring(field)) end
    end
    if Forever.classes[class] then Fail(class, "class is already registered") end
    if type(def.soundPrefix) ~= "string" or def.soundPrefix == "" then Fail(class, "soundPrefix is required") end
    if not IsArray(def.modules) then Fail(class, "modules must be a non-empty list") end

    local classInfo, base = Gate.CLASSES[class], Forever.SYNTHETIC_BASE[class]
    local keys, ids, plans = {}, {}, {}
    for index, mod in ipairs(def.modules) do
        local path = class .. "/module[" .. index .. "]"
        if type(mod) ~= "table" then Fail(path, "module must be a table") end
        for field in pairs(mod) do
            if not MODULE_FIELDS[field] then Fail(path, "unknown module field " .. tostring(field)) end
        end
        local key = mod.key
        if type(key) ~= "string" or not (key == "FOREVER_" .. class or key:match("^FOREVER_" .. class .. "_[A-Z0-9_]+$")) then
            Fail(path, "module key must be FOREVER_" .. class .. " or FOREVER_" .. class .. "_<TAB>")
        end
        path = class .. "/" .. key
        if key:match("_FOREVER$") then Fail(path, "module key must not end in _FOREVER") end
        if keys[key] or (NDA.specs and NDA.specs[key]) then Fail(path, "duplicate module key") end
        keys[key] = true
        local id = mod.specID
        if not IsPositiveInteger(id) or id <= base or id > base + 9 then
            Fail(path, "specID must be a synthetic ID in " .. (base + 1) .. ".." .. (base + 9))
        end
        if ids[id] or usedSynthetic[id] or (NDA.specIDMap and NDA.specIDMap[id]) then Fail(path, "duplicate specID") end
        ids[id] = true
        if type(mod.name) ~= "string" or mod.name == "" then Fail(path, "name is required") end
        if not IsArray(mod.mainTabs) then Fail(path, "mainTabs must be a non-empty list") end
        for _, tab in ipairs(mod.mainTabs) do
            if not classInfo.dps[tab] then Fail(path, "main tab " .. tostring(tab) .. " is not a " .. class .. " DPS tab") end
        end
        if mod.extraEvents ~= nil and not IsArray(mod.extraEvents) then Fail(path, "extraEvents must be a list") end
        if not IsArray(mod.alerts) then Fail(path, "alerts must be a non-empty list") end
        local watch, rawKeys = {}, {}
        local hasCombo, hasForm, hasEnchant = false, false, false
        for i, alert in ipairs(mod.alerts) do
            ValidateAlert(class, path .. "/alert[" .. i .. "]", alert, watch, rawKeys)
            hasCombo = hasCombo or alert.comboTarget == true
            hasForm = hasForm or alert.form ~= nil
            hasEnchant = hasEnchant or alert.type == "weapon-enchant"
        end
        plans[#plans + 1] = { def = mod, watch = watch, hasCombo = hasCombo, hasForm = hasForm, hasEnchant = hasEnchant }
    end
    return plans
end

local function CopyList(list)
    local out = {}
    for i, value in ipairs(list or {}) do out[i] = value end
    return out
end

local function ApplyRequirements(module)
    local availability = module.state.availability
    for _, alert in ipairs(module.alerts) do
        local gate = Forever.AlertState(alert)
        if gate ~= true then
            local engine = availability[alert.key]
            local final
            if engine == false or gate == false then final = false else final = nil end
            if final ~= engine then
                availability[alert.key] = final
                if CT then CT:SetAvailable(module.trackers.trackers[alert.key], final) end
            end
        end
    end
end

local function FilterComboAlerts(self, db, active)
    if type(active) ~= "table" then return active end
    local kept, combo, comboRead = {}, nil, false
    local alertByKey = self.alertByKey
    for _, key in ipairs(active) do
        local alert = alertByKey and alertByKey[key]
        if alert and alert.comboTarget then
            if not comboRead then combo, comboRead = Forever.ComboAtCap(db and db.resourceCapBuffer), true end
            if combo == true then
                kept[#kept + 1] = key
            elseif combo == nil then
                self.state.unknown = self.state.unknown or {}
                self.state.unknown[key] = true
            end
        else
            kept[#kept + 1] = key
        end
    end
    return kept
end

local function SelectEntryFromTabs(class, top)
    local info = class and Forever.classes[class]
    if type(top) ~= "table" or not info then return nil end
    for _, entry in ipairs(info.modules) do
        for _, tab in ipairs(entry.mainTabs) do
            if top[tab] then return entry end
        end
    end
    return nil
end

local function IsSelectedModuleActive()
    local entry = Forever.selected
    local module = entry and entry.module
    return module ~= nil
        and NDA.db ~= nil and NDA.db.enabled == true
        and NDA.activeModule == module
        and module.state ~= nil and module.state.active == true
end

local function SelectEntry(class, allowRetain)
    if class == nil then return nil end
    local latest = Gate.state
    if type(latest) == "table" and latest.isDps ~= nil then
        if latest.isDps ~= true then return nil end
        return SelectEntryFromTabs(class, latest.topTabs)
    end
    -- Only an already-active module may retain its route across a transient
    -- unreadable read; inactive/re-enabled modules require fresh role proof.
    if not allowRetain then return nil end
    if Gate.IsDps() ~= true then return nil end
    return SelectEntryFromTabs(class, Gate.TopTabs())
end

local playerClass
local function PlayerClass()
    if playerClass == nil and type(Gate.PlayerClass) == "function" then playerClass = Gate.PlayerClass() end
    return playerClass
end

Forever.specRead = { source = "not_read" }
local fallbackLogged = false

local function ReadRawForeverSpecID()
    local getIndex = ReadField(C_SpecializationInfo, "GetSpecialization")
    local getInfo = ReadField(C_SpecializationInfo, "GetSpecializationInfo")
    if type(getIndex) ~= "function" or type(getInfo) ~= "function" then return nil end
    local index = ReadNumber(getIndex)
    if index == nil or index <= 0 then return nil end
    local specID = ReadNumber(getInfo, index, false, false)
    if specID == nil or specID <= 0 then return nil end
    return specID
end

function Forever.Route()
    local class = PlayerClass()
    local entry = SelectEntry(class, IsSelectedModuleActive())
    local specID = class and Forever.CLASS_SPEC_IDS[class]
    if specID and NDA.specIDMap then NDA.specIDMap[specID] = entry and entry.module or nil end
    local changed = Forever.selected ~= entry
    Forever.selected = entry
    return changed
end

-- Route all Forever spec-activation entry points through class + top-tab authority.
-- Class/home ID stays distinct from synthetic module IDs; unreadable/non-DPS roles
-- keep NDA.specIDMap[classSpec] nil so ActivateSpec never activates a module.
function Forever.ResolveSpecID()
    Forever.Route()
    local raw = ReadRawForeverSpecID()
    local class = PlayerClass()
    local classSpec = class and Forever.CLASS_SPEC_IDS[class] or nil
    local resolved, source
    if classSpec then
        resolved = classSpec
        source = (raw == classSpec) and "live" or "class_fallback"
    elseif class then
        resolved, source = nil, "unsupported_class"
    else
        resolved, source = nil, "class_unreadable"
    end
    local read = Forever.specRead
    read.raw, read.class, read.resolved, read.source = raw, class, resolved, source
    if source == "class_fallback" then
        if not fallbackLogged then
            fallbackLogged = true
            Log("spec fallback class=%s raw=%s resolved=%s", tostring(class), tostring(raw), tostring(resolved))
        end
    else
        fallbackLogged = false
    end
    return resolved
end
if type(NDA.SetSpecResolver) == "function" then
    NDA:SetSpecResolver(Forever.ResolveSpecID, { refreshOnEnable = true })
end

if type(NDA.SetUnsupportedGateReasonProvider) == "function" then
    NDA:SetUnsupportedGateReasonProvider(function()
        local gateState = Gate.state or {}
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
        elseif Gate.IsDps and Gate.IsDps() == true then
            return L["Your current talent build has no Forever DPS alerts configured."],
                L["Spec Not Supported"]
        end
        return nil
    end)
end

local function RefreshActiveModule()
    local entry = Forever.selected
    local module = entry and entry.module
    if not module or NDA.activeModule ~= module or not (module.state and module.state.active) then return end
    module:RefreshAvailability()
    if CT then CT:SeedSet(module.trackers) end
    if NDA.ScheduleEvaluate then NDA:ScheduleEvaluate() end
end

function Forever.OnGateChanged()
    local changed = Forever.Route()
    Log("gate dps=%s reason=%s module=%s", tostring(Gate.IsDps()), tostring(Gate.state and Gate.state.reason),
        tostring(Forever.selected and Forever.selected.key or "none"))
    local wanted = Forever.selected and Forever.selected.module or nil
    if changed or NDA.activeModule ~= wanted then
        if NDA.db and NDA.ActivateSpec then NDA:ActivateSpec(NDA.GetSpecID(false)) end
    else
        RefreshActiveModule()
    end
end

-- An engine rejection after an earlier module registered removes that class's modules again.
local function Rollback(keys)
    for _, key in ipairs(keys) do
        local module = NDA.specs[key]
        NDA.specs[key] = nil
        for i = #NDA.specList, 1, -1 do
            if NDA.specList[i] == module then table.remove(NDA.specList, i) end
        end
        if module and NDA.specIDMap[module.specID] == module then NDA.specIDMap[module.specID] = nil end
    end
end

function Forever.RegisterClass(def)
    local plans = ValidateDefinition(def)
    local class = def.class
    local info = { class = class, modules = {} }
    local registered = {}
    for _, plan in ipairs(plans) do
        local mod = plan.def
        local events = CopyList(mod.extraEvents)
        if plan.hasCombo then events[#events + 1] = "COMBO_TARGET_CHANGED" end
        if plan.hasEnchant then
            events[#events + 1] = "WEAPON_ENCHANT_CHANGED"
            events[#events + 1] = "UNIT_INVENTORY_CHANGED"
        end
        local cfg = {
            class = class, specID = mod.specID, specName = mod.name, soundPrefix = def.soundPrefix,
            alerts = mod.alerts, extraEvents = #events > 0 and events or nil,
            includeRetailEvents = false,
            hasPetLane = (class == "HUNTER" or class == "WARLOCK"),
            postRefreshAvailability = ApplyRequirements,
            filterActiveAlerts = plan.hasCombo and FilterComboAlerts or nil,
        }
        local ok, result = pcall(NDA.RegisterRotationSpec, NDA, mod.key, cfg)
        if NDA.specs[mod.key] then registered[#registered + 1] = mod.key end
        if not ok or result ~= true or type(NDA.specs[mod.key]) ~= "table" then
            Rollback(registered)
            Fail(class .. "/" .. mod.key, "engine registration failed: " .. tostring(result))
        end
        local module = NDA.specs[mod.key]
        NDA.specIDMap[mod.specID] = nil
        local entry = { key = mod.key, class = class, module = module, mainTabs = CopyList(mod.mainTabs),
                        hasForm = plan.hasForm, hasCombo = plan.hasCombo }
        info.modules[#info.modules + 1] = entry
    end
    for index, entry in ipairs(info.modules) do
        Forever.modules[entry.key] = entry
        usedSynthetic[entry.module.specID] = true
        for _, req in ipairs(plans[index].watch) do Gate.WatchTalent(class, req.node, req.entry, nil) end
    end
    Forever.classes[class] = info
    Forever.Route()
    return true
end

Gate.RegisterCallback(Forever.OnGateChanged)

local formFrame = CreateFrame("Frame")
pcall(formFrame.RegisterUnitEvent, formFrame, "UNIT_DISPLAYPOWER", "player")
pcall(formFrame.RegisterEvent, formFrame, "UPDATE_SHAPESHIFT_FORM")
pcall(formFrame.RegisterEvent, formFrame, "PLAYER_ENTERING_WORLD")
formFrame:SetScript("OnEvent", function()
    local previous, wasRead = catForm, catRead
    ReadCatForm()
    if wasRead and previous == catForm then return end
    local entry = Forever.selected
    if entry and entry.hasForm then RefreshActiveModule() end
end)
Forever.formFrame = formFrame

local function TabLine(points, classInfo)
    if type(points) ~= "table" or not classInfo then return "<none>" end
    local parts = {}
    for _, tab in ipairs(classInfo.order) do
        parts[#parts + 1] = tostring(classInfo.names[tab]) .. "=" .. tostring(points[tab])
    end
    return table.concat(parts, " ")
end

local function RequirementText(req)
    if req == nil then return "baseline" end
    if req.node then
        return req.node .. ":" .. req.entry .. "=" .. tostring(Gate.TalentTaken(req.node, req.entry))
    end
    local parts = {}
    for _, child in ipairs(req.anyOf or req.allOf) do parts[#parts + 1] = RequirementText(child) end
    return (req.anyOf and "anyOf(" or "allOf(") .. table.concat(parts, ", ") .. ")"
end

function Forever.DebugLines()
    local lines = {}
    local state = Gate.state or {}
    local class = PlayerClass()
    local classInfo = class and Gate.CLASSES[class]
    lines[#lines + 1] = "forever gate dps=" .. tostring(Gate.IsDps()) .. "  main=" .. tostring(Gate.MainTabID())
        .. "  read=" .. tostring(state.isDps) .. "  reason=" .. tostring(state.reason)
    local okDiag, d = pcall(Gate.Diagnose)
    if okDiag and type(d) == "table" then
        local decision = d.decision or {}
        lines[#lines + 1] = "forever class=" .. tostring(d.class) .. "  config=" .. tostring(d.configID)
            .. " (" .. tostring(d.configSource) .. ")  tree=" .. tostring(d.treeID)
            .. "  populated=" .. tostring(d.populated) .. "  staged=" .. tostring(d.staged)
            .. "  unspent=" .. tostring(d.unspent) .. "  decision=" .. tostring(decision.isDps)
            .. "/" .. tostring(decision.reason)
        lines[#lines + 1] = "forever points currency: " .. TabLine(d.byCurrency, classInfo)
        lines[#lines + 1] = "forever points nodes: " .. TabLine(d.byNodes, classInfo)
    else
        lines[#lines + 1] = "forever diagnose failed: " .. tostring(d)
    end
    local entry = Forever.selected
    if entry then
        lines[#lines + 1] = "forever module=" .. entry.key .. "  active=" .. tostring(NDA.activeModule == entry.module)
            .. "  cat=" .. tostring(Forever.CatForm())
        local availability = entry.module.state and entry.module.state.availability or {}
        for _, alert in ipairs(entry.module.alerts) do
            lines[#lines + 1] = "  " .. tostring(alert.legacyKey) .. "  requires=" .. RequirementText(alert.requires)
                .. (alert.form and ("  form=" .. alert.form) or "")
                .. "  state=" .. tostring(Forever.AlertState(alert))
                .. "  available=" .. tostring(availability[alert.key])
        end
    elseif Gate.IsDps() == true then
        lines[#lines + 1] = "forever module=none: this build has no Forever alerts"
    else
        lines[#lines + 1] = "forever module=none: gate closed"
    end
    return lines
end

if type(NDA.RegisterDebugSection) == "function" then
    NDA:RegisterDebugSection("forever", Forever.DebugLines)
end

local diagnostics = rawget(_G, "NemDiagnostics")
if type(diagnostics) == "table" and type(diagnostics.RegisterAlertSnapshotProvider) == "function" then
    diagnostics:RegisterAlertSnapshotProvider("NemDPSAlertsForever", function(diag)
        for _, line in ipairs(Forever.DebugLines()) do diag:Log("snap", "%s", line) end
    end)
end
