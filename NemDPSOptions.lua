-- Nem: DPS Alerts (NemDPSOptions.lua)
-- NemFramework v3 Floating Options Window & Settings Launcher Stub.

local _, ns = ...
local NDA = ns.NDA
local Safe = ns.Safe
local UI = ns.UI
if not NDA or not Safe or not UI then return end

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local CORE_DEFAULTS = NDA.CORE_DEFAULTS
local VOICE_PRIO_NORMAL = NDA.VOICE_PRIO_NORMAL
local NDA_MEDIA = ns.NDA_MEDIA
local BUNDLED_FONTS = ns.BUNDLED_FONTS
local BUNDLED_SOUNDS = NDA.BUNDLED_SOUNDS
local LSM = ns.LSM
local NormalizeSoundName = NDA.NormalizeSoundName
local GetSoundPath = NDA.GetSoundPath
local SoundDisplayName = NDA.SoundDisplayName
local ResolveFontPath = ns.ResolveFontPath
local ClampAlertOffset = ns.ClampAlertOffset
local GetAlertString = ns.GetAlertString
local Decorate = ns.Decorate
local AccessibleOrNil = Safe.AccessibleOrNil
local ReadPlainPair = Safe.ReadPlainPair

local NDA_LOGO         = NDA_MEDIA .. "logo"
local NDA_EMBLEM_FRAME = NDA_MEDIA .. "emblem-frame"
local NDA_EMBLEM_MARK  = NDA_MEDIA .. "emblem-mark"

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
        local hasFocus = type(focusLabel) == "string" and focusLabel ~= ""
        local summaryText = hasFocus
            and string.format("%s · %dpx · %s · %s",
                db.fontName or NDA.DEFAULT_FONT_NAME,
                db.fontSize or 25, OutlineText(), FlashStyleText())
            or string.format("%s · %s · %dpx · %s · %s",
                L["Live HUD"], db.fontName or NDA.DEFAULT_FONT_NAME,
                db.fontSize or 25, OutlineText(), FlashStyleText())
        preview:Update({
            fontPath   = ResolveFontPath(db.fontName),
            fontSize   = db.fontSize or 25,
            fontFlags  = db.fontOutline or "OUTLINE",
            flash      = db.flash ~= false,
            flashStyle = db.flashStyle or "pulse",
            unlocked   = NDA.frameUnlocked and true or false,
            focusLabel = focusLabel,
            focusedRow = focusedKey,
            summary    = summaryText,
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

    local townLabel = WhiteRowLabel(rb, L["Disable in Town / Rest Areas"], -38, RES_LABEL_W)
    local function ShowTownTooltip(owner)
        if not GameTooltip or not GameTooltip.SetOwner then return end
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Disable in Town / Rest Areas"], 1, 1, 1)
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

    -- SW3: Shared Unsupported-Spec Gate with pluggable reason provider
    local function GetUnsupportedGateReason()
        local provider = NDA._unsupportedGateReasonProvider
        if type(provider) == "function" then
            local reason, title = provider()
            if reason then
                return reason, title or (L["Spec Not Supported"] or "Spec Not Supported")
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

            local function DefaultAlertText()
                return Decorate(GetAlertString(alertDef, "text"))
            end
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
                editBox:SetText((saved and saved ~= "") and saved or DefaultAlertText())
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
                local defaultText = DefaultAlertText()
                NDA.db[alertKey .. "AlertText"] = value ~= "" and value ~= defaultText and value or nil
                RefreshText()
                NDA:EvaluateCurrentSpec()
                UpdatePreview()
            end)

            UpdateCardVisualState()

            alertCards[#alertCards + 1] = {
                card           = card,
                line2          = line2,
                alert          = alertDef,
                labelFS        = lbl,
                editBox        = editBox,
                offsetBox      = offsetBox,
                resetBtn       = resetBtn,
                lblHit         = lblHit,
                untalentedPill = untalentedPill,
                paintPreview   = PaintRowPreview,
                refresh        = function()
                    lbl:SetText(GetAlertString(alertDef, "label"))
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
