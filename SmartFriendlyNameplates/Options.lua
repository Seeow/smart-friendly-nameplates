-- SPDX-License-Identifier: MIT
-- Native settings pages under Options > Add-ons. Controls are Blizzard's own;
-- custom rows (texts and buttons) use this addon's templates, never Blizzard's
-- pooled frames, so recycled rows cannot carry our changes into the game's pages.
local _, addon = ...
local L = addon.L
local TITLE = "Smart Friendly Nameplates"
local VARIABLE = "SmartFriendlyNameplates_"
local STATE = VARIABLE .. "State"
local TEXT_TEMPLATE = "SmartFriendlyNameplatesSettingsTextTemplate"
local BUTTONS_TEMPLATE = "SmartFriendlyNameplatesSettingsButtonsTemplate"
-- Native rows place labels at 37 px and controls at the row centre minus 80 px.
local LABEL_LEFT, CONTROL_OFFSET, RIGHT_MARGIN = 37, -80, 20
local LIST_PADDING, DEFAULT_LIST_WIDTH = 25, 640
local BUTTON_HEIGHT, BUTTON_GAP, BUTTON_PADDING = 22, 8, 24
local REQUIREMENT_COLOR = "|cffff6060"

local category
local entries = {}
local stateSetting, stateVersion = nil, 0
local activeElements = {}
local measure
local refreshQueued = false
local report
local colorSetting, picker
local hookedSwatches = setmetatable({}, { __mode = "k" })
local CALLBACK_OWNER = {}

local function Round(value)
    return math.floor(value + 0.5)
end

local function TextOf(value)
    if type(value) == "function" then value = value() end
    return type(value) == "string" and value or ""
end

-- Prerequisites disable the native control and explain why in its tooltip.
local function Filtering(options) return options.enabled end
local function Minions(options) return options.includeMinions end
local function NPCs(options) return options.includeNPCs end
local function NPCNames(options) return options.includeNPCs and not options.showNPCBars end
local function Subtitles(options)
    return options.showGuild or (Minions(options) and options.showMinionTitle)
        or (NPCNames(options) and options.showNPCTitle)
end

local REQUIRES = {
    filtering = { test = Filtering, text = L.UI_REQUIRES_FILTERING },
    minions = { test = Minions, text = L.UI_REQUIRES_MINIONS },
    npcs = { test = NPCs, text = L.UI_REQUIRES_NPCS },
    npcNames = { test = NPCNames, text = L.UI_REQUIRES_NPC_NAMES },
    nameSize = { test = function(options) return options.enabled and options.customNameSize end,
        text = L.UI_REQUIRES_NAME_SIZE },
    nameOffset = { test = Filtering, text = L.UI_REQUIRES_NAME_OFFSET },
    levels = { test = function(options) return options.enabled and options.showLevel end,
        text = L.UI_REQUIRES_LEVEL_SIZE },
    subtitles = { test = Subtitles, text = L.UI_REQUIRES_SUBTITLES },
}

local function Met(requirement)
    local options = addon.GetOptions()
    return options ~= nil and requirement.test(options) and true or false
end

local function Help(description, requirement)
    if not requirement then return description end
    return function()
        if Met(requirement) then return description or "" end
        local note = REQUIREMENT_COLOR .. requirement.text .. "|r"
        return description and (description .. "\n\n" .. note) or note
    end
end

local function Require(initializer, requirement)
    if not requirement then return end
    initializer:AddModifyPredicate(function() return Met(requirement) end)
    -- Prerequisites can live on another page; one shared notification lets
    -- every displayed control re-evaluate after any change.
    initializer:AddEvaluateStateCVar(STATE)
end

-- Proxy settings read the active profile live. The last value seen lets a
-- refresh notify only controls whose value changed elsewhere (slash commands,
-- profile switches, restored defaults), without replaying the user's own click.
local function Register(page, key, variableType, name, default, read, write)
    local entry = { read = read }
    entry.setting = Settings.RegisterProxySetting(page, VARIABLE .. key, variableType, name, default, read,
        function(value)
            entry.last = value
            write(value)
        end)
    entry.last = read()
    entries[#entries + 1] = entry
    return entry.setting
end

local function OptionReader(key)
    local default = addon.DEFAULTS[key]
    return function()
        local options = addon.GetOptions()
        local value = options and options[key]
        if value == nil then return default end
        return value
    end
end

local function Checkbox(page, key, name, description, requirement, parent)
    local setting = Register(page, key, Settings.VarType.Boolean, name, addon.DEFAULTS[key], OptionReader(key),
        function(value) addon.SetOption(key, value) end)
    local initializer = Settings.CreateCheckbox(page, setting, Help(description, requirement))
    if parent then initializer:SetParentInitializer(parent) end
    Require(initializer, requirement)
    return initializer
end

local function SliderOptions(minimum, maximum, formatter)
    local options = Settings.CreateSliderOptions(minimum, maximum, 1)
    local labels = MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label
    if labels and options.SetLabelFormatter then
        options:SetLabelFormatter(labels.Right, formatter or function(value) return tostring(Round(value)) end)
    end
    return options
end

local function Slider(page, key, name, minimum, maximum, description, requirement, parent)
    local setting = Register(page, key, Settings.VarType.Number, name, addon.DEFAULTS[key], OptionReader(key),
        function(value) addon.SetOption(key, Round(value)) end)
    local initializer = Settings.CreateSlider(page, setting, SliderOptions(minimum, maximum),
        Help(description, requirement))
    if parent then initializer:SetParentInitializer(parent) end
    Require(initializer, requirement)
    return initializer
end

local function Header(layout, name, tooltip)
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(name, tooltip))
end

-- The native colour swatch stores ARGB hexadecimal text.
local function Byte(value) return Round(value * 255) end

local function ColorHex(r, g, b)
    return string.format("ff%02x%02x%02x", Byte(r), Byte(g), Byte(b))
end

local function ReadSubtitleColor()
    local options = addon.GetOptions() or addon.DEFAULTS
    return ColorHex(options.subtitleRed, options.subtitleGreen, options.subtitleBlue)
end

local function DefaultColorHex()
    local defaults = addon.DEFAULTS
    return ColorHex(defaults.subtitleRed, defaults.subtitleGreen, defaults.subtitleBlue)
end

-- Blizzard's swatch sends every picker callback, Cancel included, to whichever
-- profile is active when it arrives. A picker session remembers the profile
-- it edits and the last colour it wrote.
local function OwnsPicker(session)
    return session ~= nil and ColorPickerFrame ~= nil and ColorPickerFrame.swatchFunc == session.swatchFunc
end

local function ClosePicker()
    local session = picker
    picker = nil
    -- Never close a picker that another addon has opened since.
    if OwnsPicker(session) and ColorPickerFrame:IsShown() then ColorPickerFrame:Hide() end
end

-- A released row can be reused for another colour setting while the picker
-- still calls back through its swatch: end the preview first.
local function OnSwatchReleased(control)
    if picker and picker.control == control then ClosePicker() end
end

local function OnPickerShown(frame, info)
    local swatch = type(info) == "table" and info.swatch
    local control = type(swatch) == "table" and type(swatch.GetParent) == "function" and swatch:GetParent()
    if type(control) ~= "table" or type(control.GetSetting) ~= "function" then return end
    local ok, setting = pcall(control.GetSetting, control)
    if not ok or setting ~= colorSetting then return end
    picker = nil
    if not Met(REQUIRES.subtitles) then
        -- The swatch has no disabled state: a greyed-out colour does not open.
        frame:Hide()
        return
    end
    picker = { swatchFunc = info.swatchFunc, options = addon.GetOptions(), hex = ReadSubtitleColor(),
        control = control }
    if not hookedSwatches[control] and type(control.Release) == "function" then
        hookedSwatches[control] = true
        pcall(hooksecurefunc, control, "Release", OnSwatchReleased)
    end
end

local function WriteSubtitleColor(hex)
    if OwnsPicker(picker) and picker.options ~= addon.GetOptions() then return addon.RefreshOptions() end
    if type(hex) ~= "string" or not hex:match("^%x%x%x%x%x%x%x%x$") then return addon.RefreshOptions() end
    hex = hex:lower()
    if hex == DefaultColorHex() then
        -- Keep the exact defaults rather than their 8-bit approximation. They
        -- stay available while the colour is greyed out.
        local defaults = addon.DEFAULTS
        addon.SetSubtitleColor(defaults.subtitleRed, defaults.subtitleGreen, defaults.subtitleBlue)
    elseif not Met(REQUIRES.subtitles) then
        return addon.RefreshOptions()
    elseif hex ~= ReadSubtitleColor() then
        addon.SetSubtitleColor(tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255,
            tonumber(hex:sub(7, 8), 16) / 255)
    end
    if picker then picker.hex = ReadSubtitleColor() end
end

-- Custom rows ---------------------------------------------------------------

local function ElementWidth()
    local list = SettingsPanel and SettingsPanel.Container and SettingsPanel.Container.SettingsList
    local box = list and list.ScrollBox
    local width = box and box.GetWidth and box:GetWidth()
    if type(width) ~= "number" or width < 200 then width = DEFAULT_LIST_WIDTH end
    return width - LIST_PADDING
end

local function Measure(text, font, width)
    if not measure then
        local holder = CreateFrame("Frame")
        holder:Hide()
        measure = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        measure:SetJustifyH("LEFT")
        measure:SetWordWrap(true)
    end
    measure:SetFontObject(font)
    measure:SetWidth(math.max(1, width or 10000))
    measure:SetText(text)
    return measure:GetStringHeight(), measure:GetStringWidth()
end

local function Track(initializer, frame) activeElements[frame] = initializer end
local function Release(_, frame) activeElements[frame] = nil end

local function UpdateText(frame, initializer)
    frame.sfnText:SetText(TextOf(initializer.data.text))
    -- The list keeps a displayed row's frame at its old height: resize it with
    -- the extent the list now uses for its position.
    frame:SetHeight(initializer:GetExtent())
end

local function InitText(initializer, frame)
    local label = frame.sfnText
    if not label then
        label = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        label:SetJustifyH("LEFT")
        label:SetJustifyV("TOP")
        label:SetWordWrap(true)
        frame.sfnText = label
    end
    label:SetFontObject(initializer.data.font)
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", frame, "TOPLEFT", LABEL_LEFT, -2)
    label:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -RIGHT_MARGIN, -2)
    UpdateText(frame, initializer)
    Track(initializer, frame)
end

local function Text(layout, text, font)
    local initializer = Settings.CreateElementInitializer(TEXT_TEMPLATE,
        { name = "", text = text, font = font or "GameFontHighlightSmall" })
    -- The list asks again after each refresh, so changing texts keep their room.
    initializer.GetExtent = function(self)
        local height = Measure(TextOf(self.data.text), self.data.font, ElementWidth() - LABEL_LEFT - RIGHT_MARGIN)
        return math.max(14, math.ceil(height) + 4)
    end
    initializer.InitFrame = InitText
    initializer.Resetter = Release
    layout:AddInitializer(initializer)
    return initializer
end

-- Buttons wrap onto further lines when translated labels do not fit.
local function ArrangeButtons(data, width)
    local left = data.column == "control" and math.floor(width / 2) + CONTROL_OFFSET or LABEL_LEFT
    local available = math.max(32, width - left - RIGHT_MARGIN)
    local places, x, row = {}, 0, 0
    for index, entry in ipairs(data.buttons) do
        local _, textWidth = Measure(entry.text, "GameFontNormal")
        local buttonWidth = math.min(available, math.max(96, math.ceil(textWidth) + BUTTON_PADDING))
        if x > 0 and x + buttonWidth > available then x, row = 0, row + 1 end
        places[index] = { x = left + x, y = row * (BUTTON_HEIGHT + 6), width = buttonWidth }
        x = x + buttonWidth + BUTTON_GAP
    end
    return places, row + 1
end

local function ButtonEnabled(entry)
    return entry.enabled == nil or entry.enabled() == true
end

local function UpdateButtons(frame, initializer)
    for index, entry in ipairs(initializer.data.buttons) do
        frame.sfnButtons[index]:SetEnabled(ButtonEnabled(entry))
    end
end

local function ButtonTooltip(button)
    local entry = button.sfnEntry
    if not entry then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(entry.text, 1, 1, 1, 1, true)
    local tooltip = TextOf(entry.tooltip)
    if tooltip ~= "" then GameTooltip:AddLine(tooltip, 1, 0.82, 0, true) end
    GameTooltip:Show()
end

local function InitButtons(initializer, frame)
    frame.sfnButtons = frame.sfnButtons or {}
    local places = ArrangeButtons(initializer.data, ElementWidth())
    for index, entry in ipairs(initializer.data.buttons) do
        local button = frame.sfnButtons[index]
        if not button then
            button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
            button:SetScript("OnClick", function(self) if self.sfnEntry then self.sfnEntry.click() end end)
            button:SetScript("OnEnter", ButtonTooltip)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
            frame.sfnButtons[index] = button
        end
        local place = places[index]
        button.sfnEntry = entry
        button:SetText(entry.text)
        button:SetSize(place.width, BUTTON_HEIGHT)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", frame, "TOPLEFT", place.x, -place.y - 2)
        button:Show()
    end
    for index = #initializer.data.buttons + 1, #frame.sfnButtons do
        frame.sfnButtons[index].sfnEntry = nil
        frame.sfnButtons[index]:Hide()
    end
    UpdateButtons(frame, initializer)
    Track(initializer, frame)
end

local function Buttons(layout, buttons, column)
    local initializer = Settings.CreateElementInitializer(BUTTONS_TEMPLATE,
        { name = "", buttons = buttons, column = column })
    initializer.GetExtent = function(self)
        local _, rows = ArrangeButtons(self.data, ElementWidth())
        return rows * BUTTON_HEIGHT + (rows - 1) * 6 + 4
    end
    initializer.InitFrame = InitButtons
    initializer.Resetter = Release
    layout:AddInitializer(initializer)
    return initializer
end

-- Refresh -------------------------------------------------------------------

local function PanelShown()
    return SettingsPanel ~= nil and SettingsPanel.IsShown ~= nil and SettingsPanel:IsShown() == true
end

local function Flush()
    refreshQueued = false
    if not category then return end
    local session = picker
    if session then
        if not OwnsPicker(session) or not ColorPickerFrame:IsShown() then
            picker = nil
        elseif session.options ~= addon.GetOptions() or session.hex ~= ReadSubtitleColor()
            or not Met(REQUIRES.subtitles) then
            -- Profile switches, defaults and other edits end the preview, so
            -- Cancel cannot restore an older colour over them.
            ClosePicker()
        end
    end
    local shown = PanelShown()
    for _, entry in ipairs(entries) do
        local value = entry.read()
        if value ~= entry.last then
            entry.last = value
            if shown then entry.setting:NotifyUpdate() end
        end
    end
    if not shown then return end
    for frame, initializer in pairs(activeElements) do
        if initializer.data.buttons then UpdateButtons(frame, initializer) else UpdateText(frame, initializer) end
    end
    -- Re-evaluate prerequisites and let the list measure changed texts again.
    stateVersion = stateVersion + 1
    stateSetting:NotifyUpdate()
end

-- Defer to the next frame: a control's own value notification must finish
-- before a refused or adjusted value (such as a limited distance) is shown.
function addon.RefreshOptions()
    if not category or refreshQueued then return end
    refreshQueued = true
    if C_Timer and C_Timer.After then C_Timer.After(0, Flush) else Flush() end
end

-- Pages ---------------------------------------------------------------------

local function ProfileState()
    local shared = addon.GetProfile() == "global"
    return string.format(L.UI_PROFILE_CURRENT, shared and L.VALUE_PROFILE_GLOBAL or L.VALUE_PROFILE_CHARACTER)
end

local function MetricsText()
    local metrics = addon.GetMetrics()
    return string.format(L.UI_METRICS_VALUES, metrics.updates or 0, metrics.alphaWrites or 0,
        metrics.colorWrites or 0, metrics.subtitleWrites or 0, metrics.tooltipReads or 0, metrics.ownerChecks or 0)
end

local function DistanceStatus(name)
    local distance = addon.GetDistanceState(name)
    local value, status = distance.value, distance.status
    local lines = {}
    if status == "limited" then lines[1] = string.format(L.UI_DISTANCE_LIMITED, distance.requested, value)
    elseif status == "combat" then lines[1] = L.UI_DISTANCE_COMBAT
    elseif status == "unavailable" then lines[1] = L.UI_DISTANCE_UNAVAILABLE
    elseif status == "error" then lines[1] = L.UI_DISTANCE_ERROR end
    -- The thumb stops at 1–45: a stored value outside stays visible here.
    if value and (value < 1 or value > 45) then
        lines[#lines + 1] = string.format(L.UI_DISTANCE_OUT_OF_RANGE, value)
    end
    return #lines > 0 and table.concat(lines, "\n") or L.UI_DISTANCE_STORED
end

local function DistanceSlider(page, layout, name, title, description)
    -- Keep the thumb within 1–45; the status reports a stored setting outside
    -- that range, such as an earlier test above 45. Reading never writes.
    local function Read() return math.max(1, math.min(45, addon.GetDistanceState(name).value or 1)) end
    local setting = Register(page, name, Settings.VarType.Number, title, nil, Read, function(value)
        local rounded = Round(value)
        if rounded >= 1 and rounded <= 45 then addon.SetDistanceCVar(name, rounded) else addon.RefreshOptions() end
    end)
    local initializer = Settings.CreateSlider(page, setting,
        SliderOptions(1, 45, function(value) return string.format(L.UI_DISTANCE_VALUE, value) end),
        description .. "\n" .. name)
    initializer:AddModifyPredicate(function() return addon.GetDistanceState(name).canEdit == true end)
    initializer:AddEvaluateStateCVar(STATE)
    Text(layout, function() return DistanceStatus(name) end)
end

local function InstanceModes()
    local container = Settings.CreateControlTextContainer()
    for _, mode in ipairs(addon.INSTANCE_MODES) do
        local suffix = mode:upper()
        container:Add(mode, L["UI_INSTANCE_" .. suffix], L["UI_INSTANCE_" .. suffix .. "_DESC"])
    end
    return container:GetData()
end

local function GeneralPage(page, layout)
    Text(layout, L.UI_INTRO)
    Text(layout, L.UI_AUTO_SETUP)
    Text(layout, addon.GetHealthSummary)
    Text(layout, addon.GetRuleSummary)
    Checkbox(page, "enabled", L.UI_ENABLE, L.UI_ENABLE_DESC)

    Header(layout, L.UI_SECTION_PROFILES)
    -- The profile selection and copies are not preferences: no native default.
    local profile = Register(page, "GlobalProfile", Settings.VarType.Boolean, L.UI_PROFILE_GLOBAL, nil,
        function() return addon.GetProfile() == "global" end,
        function(value) addon.SetProfile(value and "global" or "character") end)
    Settings.CreateCheckbox(page, profile, L.UI_PROFILE_GLOBAL_DESC)
    Text(layout, ProfileState)
    Buttons(layout, {
        { text = L.UI_COPY_GLOBAL, tooltip = L.UI_COPY_HELP, click = function() addon.CopyProfile("global") end,
            enabled = function() return addon.GetProfile() ~= "global" end },
        { text = L.UI_COPY_CHARACTER, tooltip = L.UI_COPY_HELP, click = function() addon.CopyProfile("character") end,
            enabled = function() return addon.GetProfile() == "global" end },
    })
    -- Resets end a colour preview at once, so Cancel cannot restore over them.
    Buttons(layout, { { text = L.UI_DEFAULTS, tooltip = L.UI_DEFAULTS_DESC, click = function()
        ClosePicker()
        addon.RestoreDefaults()
    end } })
end

local function PlayersPage(page, layout)
    Header(layout, L.UI_SECTION_PLAYERS)
    Checkbox(page, "showGroup", L.UI_GROUP, L.UI_GROUP_DESC)
    Checkbox(page, "showCombat", L.UI_COMBAT, L.UI_COMBAT_DESC)
    Checkbox(page, "showTarget", L.UI_TARGET, L.UI_TARGET_DESC)
    Checkbox(page, "showFocus", L.UI_FOCUS, L.UI_FOCUS_DESC)
    Checkbox(page, "showMouseover", L.UI_MOUSEOVER, L.UI_MOUSEOVER_DESC)
    -- Each unit type keeps its subtitle source; Appearance styles them all.
    Checkbox(page, "showGuild", L.UI_GUILD, L.UI_GUILD_DESC)

    Header(layout, L.UI_SECTION_INSTANCES)
    local setting = Register(page, "instanceMode", Settings.VarType.String, L.UI_INSTANCE_MODE,
        addon.DEFAULTS.instanceMode, OptionReader("instanceMode"),
        function(value) addon.SetOption("instanceMode", value) end)
    local instances = Settings.CreateDropdown(page, setting, InstanceModes, Help(L.UI_INSTANCE_HELP, REQUIRES.filtering))
    Require(instances, REQUIRES.filtering)

    Header(layout, L.UI_SECTION_MINIONS)
    local minions = Checkbox(page, "includeMinions", L.UI_MINIONS, L.UI_MINIONS_DESC)
    Checkbox(page, "showMinionTitle", L.UI_MINION_TITLE, L.UI_MINION_TITLE_DESC, REQUIRES.minions, minions)
end

local function NPCPage(page)
    local npcs = Checkbox(page, "includeNPCs", L.UI_NPCS, L.UI_NPCS_DESC)
    Checkbox(page, "showNPCBars", L.UI_NPC_BARS, L.UI_NPC_BARS_DESC, REQUIRES.npcs, npcs)
    Checkbox(page, "npcShowTarget", L.UI_NPC_TARGET, L.UI_NPC_TARGET_DESC, REQUIRES.npcNames, npcs)
    Checkbox(page, "showNPCTitle", L.UI_NPC_TITLE, L.UI_NPC_TITLE_DESC, REQUIRES.npcNames, npcs)
    Checkbox(page, "npcNameColors", L.UI_NPC_COLORS, L.UI_NPC_COLORS_DESC, REQUIRES.npcNames, npcs)
end

local function AppearancePage(page, layout)
    Header(layout, L.UI_SECTION_NAMES)
    Checkbox(page, "classColorsOnly", L.UI_COLORS, L.UI_COLORS_DESC)
    local customSize = Checkbox(page, "customNameSize", L.UI_CUSTOM_NAME_SIZE, L.UI_CUSTOM_NAME_SIZE_DESC)
    Slider(page, "nameSize", L.UI_NAME_SIZE, 8, 32, L.UI_CUSTOM_NAME_SIZE_DESC, REQUIRES.nameSize, customSize)
    Slider(page, "nameOffset", L.UI_NAME_OFFSET, -30, 30, L.UI_NAME_OFFSET_DESC, REQUIRES.nameOffset)
    local levels = Checkbox(page, "showLevel", L.UI_SHOW_LEVEL, L.UI_SHOW_LEVEL_DESC)
    Slider(page, "levelSize", L.UI_LEVEL_SIZE, 8, 32, L.UI_SHOW_LEVEL_DESC, REQUIRES.levels, levels)

    Header(layout, L.UI_SECTION_SUBTITLES, L.UI_SUBTITLES_HELP)
    Checkbox(page, "subtitleBrackets", L.UI_SUBTITLE_BRACKETS, L.UI_SUBTITLE_BRACKETS_DESC, REQUIRES.subtitles)
    Slider(page, "subtitleSize", L.UI_SUBTITLE_SIZE, 8, 24, L.UI_SUBTITLES_HELP, REQUIRES.subtitles)
    Slider(page, "subtitleOffset", L.UI_SUBTITLE_OFFSET, 0, 12, L.UI_SUBTITLES_HELP, REQUIRES.subtitles)
    local defaults = addon.DEFAULTS
    colorSetting = Register(page, "subtitleColor", Settings.VarType.String, L.UI_SUBTITLE_COLOR, DefaultColorHex(),
        ReadSubtitleColor, WriteSubtitleColor)
    Require(Settings.CreateColorSwatch(page, colorSetting, Help(L.UI_SUBTITLES_HELP, REQUIRES.subtitles)),
        REQUIRES.subtitles)
    Buttons(layout, { { text = L.UI_SUBTITLE_COLOR_DEFAULT, tooltip = L.UI_SUBTITLE_COLOR, click = function()
        ClosePicker()
        addon.SetSubtitleColor(defaults.subtitleRed, defaults.subtitleGreen, defaults.subtitleBlue)
    end, enabled = function() return Met(REQUIRES.subtitles) end } }, "control")
end

local function AdvancedPage(page, layout)
    Header(layout, L.UI_SECTION_DISTANCE)
    Text(layout, L.UI_DISTANCE_HELP)
    DistanceSlider(page, layout, "nameplateMaxDistance", L.UI_DISTANCE_ALL, L.UI_DISTANCE_ALL_DESC)
    DistanceSlider(page, layout, "nameplatePlayerMaxDistance", L.UI_DISTANCE_PLAYERS, L.UI_DISTANCE_PLAYERS_DESC)
    Buttons(layout, { { text = L.UI_DISTANCE_RESTORE, click = addon.RestoreDistanceCVars,
        enabled = addon.CanRestoreDistanceCVars } })

    Header(layout, L.UI_SECTION_DIAGNOSTICS)
    Buttons(layout, {
        { text = L.UI_STATUS, click = function() addon.PrintStatus() end },
        { text = L.UI_INSPECT, tooltip = L.UI_DIAGNOSTICS, click = function() addon.DebugTarget() end },
        { text = L.UI_REPAIR, click = function() addon.Repair() end },
        { text = L.UI_REPORT, click = function() addon.ShowReport() end },
    })
    Text(layout, L.UI_DIAGNOSTICS)
    -- Counters belong to this session, not to a profile: no native default.
    local metrics = Register(page, "Metrics", Settings.VarType.Boolean, L.UI_METRICS, nil,
        function() return addon.MetricsEnabled() == true end,
        function(value) addon.SetMetricsEnabled(value); addon.RefreshOptions() end)
    Settings.CreateCheckbox(page, metrics, L.UI_METRICS_DESC)
    Text(layout, MetricsText)
    Buttons(layout, {
        { text = L.UI_METRICS_REFRESH, click = addon.RefreshOptions },
        { text = L.UI_METRICS_RESET, click = function() addon.ResetMetrics(); addon.RefreshOptions() end },
    })
    Text(layout, L.UI_RESTRICTIONS, "GameFontDisableSmall")
end

-- A selectable report stays local: the player chooses where to paste it.
-- Creation is lazy, so its widgets add no work during ordinary nameplate use.
function addon.ShowReport()
    if not report then
        report = CreateFrame("Frame", "SmartFriendlyNameplatesReport", UIParent, "BasicFrameTemplateWithInset")
        report:SetSize(620, 440)
        report:SetPoint("CENTER")
        report:SetFrameStrata("DIALOG")
        report.TitleText:SetText(L.UI_REPORT)
        report:SetMovable(true)
        report:EnableMouse(true)
        report:RegisterForDrag("LeftButton")
        report:SetScript("OnDragStart", report.StartMoving)
        report:SetScript("OnDragStop", report.StopMovingOrSizing)
        if UISpecialFrames then table.insert(UISpecialFrames, "SmartFriendlyNameplatesReport") end
        local help = report:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        help:SetPoint("TOPLEFT", report, "TOPLEFT", 16, -34)
        help:SetPoint("TOPRIGHT", report, "TOPRIGHT", -16, -34)
        help:SetJustifyH("LEFT")
        help:SetText(L.UI_REPORT_HELP)
        local viewport = CreateFrame("ScrollFrame", nil, report, "UIPanelScrollFrameTemplate")
        viewport:SetPoint("TOPLEFT", report, "TOPLEFT", 18, -78)
        viewport:SetPoint("BOTTOMRIGHT", report, "BOTTOMRIGHT", -36, 18)
        local edit = CreateFrame("EditBox", nil, viewport)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFontObject("ChatFontNormal")
        edit:SetTextInsets(4, 4, 4, 4)
        edit:SetWidth(554)
        edit:SetScript("OnEscapePressed", function() report:Hide() end)
        viewport:SetScrollChild(edit)
        local measureReport = report:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
        measureReport:SetWidth(546)
        measureReport:SetWordWrap(true)
        measureReport:Hide()
        report.edit, report.measure, report.viewport = edit, measureReport, viewport
        report:SetScript("OnHide", function(self) self.edit:ClearFocus() end)
    end
    local text = addon.BuildReport()
    report.measure:SetText(text)
    report.edit:SetHeight(math.max(320, report.measure:GetStringHeight() + 20))
    report.edit:SetText(text)
    report.viewport:SetVerticalScroll(0)
    report:Show()
    report.edit:SetFocus()
    report.edit:HighlightText()
end

function addon.RegisterOptions()
    if category then return end
    if not Settings or not Settings.RegisterVerticalLayoutCategory or not Settings.RegisterVerticalLayoutSubcategory
        or not Settings.RegisterProxySetting or not Settings.RegisterAddOnCategory
        or not CreateSettingsListSectionHeaderInitializer or not addon.GetOptions() then return end

    local layout
    category, layout = Settings.RegisterVerticalLayoutCategory(TITLE)
    -- Never displayed and never reset: only notifies dependent controls.
    stateSetting = Settings.RegisterProxySetting(category, STATE, Settings.VarType.Number, TITLE, nil,
        function() return stateVersion end, function() end)
    GeneralPage(category, layout)
    local pages = {
        { L.UI_PAGE_PLAYERS, PlayersPage },
        { L.UI_SECTION_NPCS, NPCPage },
        { L.UI_PAGE_APPEARANCE, AppearancePage },
        { L.UI_PAGE_ADVANCED, AdvancedPage },
    }
    for _, page in ipairs(pages) do
        local subcategory, subLayout = Settings.RegisterVerticalLayoutSubcategory(category, page[1])
        page[2](subcategory, subLayout)
    end
    Settings.RegisterAddOnCategory(category)
    if type(hooksecurefunc) == "function" and ColorPickerFrame
        and type(ColorPickerFrame.SetupColorPickerAndShow) == "function" then
        pcall(hooksecurefunc, ColorPickerFrame, "SetupColorPickerAndShow", OnPickerShown)
    end
    -- The game's Defaults button, even when the colour already has its default.
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("Settings.Defaulted", ClosePicker, CALLBACK_OWNER)
        EventRegistry:RegisterCallback("Settings.CategoryDefaulted", ClosePicker, CALLBACK_OWNER)
    end
end

function addon.OpenOptions()
    addon.RegisterOptions()
    if not category or not Settings.OpenToCategory then return false end
    Settings.OpenToCategory(category:GetID())
    return true
end
