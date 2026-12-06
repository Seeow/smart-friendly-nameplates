-- Integration checks with a simulated WoW event loop. Lua 5.1+ / Fengari.
local sources = {
    "SmartFriendlyNameplates/Localization.lua", "SmartFriendlyNameplates/LocalesEurope.lua",
    "SmartFriendlyNameplates/LocalesAsia.lua", "SmartFriendlyNameplates/DiagnosticsLocalization.lua",
    "SmartFriendlyNameplates/OptionsLocalization.lua", "SmartFriendlyNameplates/SmartFriendlyNameplates.lua",
    "SmartFriendlyNameplates/Options.lua",
}
local SECRET, API_ERROR = {}, {}
local tests, passed = 0, 0

local function BarVisible(frame)
    local bar = frame.HealthBarsContainer.healthBar
    return bar.shown and frame.HealthBarsContainer.alpha > 0 and bar.alpha > 0 and 1 or 0
end

local function equal(actual, expected, message)
    assert(actual == expected, (message or "unexpected value")
        .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function Context(previous, options)
    local ctx = {
        units = {}, plates = {}, messages = {}, combat = false, writes = {}, nameHooks = {}, layoutHooks = {},
        widgets = {}, categories = {}, healthReads = 0, guildReads = 0, tooltipReads = 0,
        groupMembers = 0, inRaid = false, ownerChecks = 0,
        cvars = previous and previous.cvars or {
            nameplateShowFriendlyPlayers = "0",
            nameplateShowOnlyNameForFriendlyPlayerUnits = "0",
            nameplateUseClassColorForFriendlyPlayerUnitNames = "0",
            nameplateShowFriendlyPlayerMinions = "0",
            nameplateShowEnemies = "1",
            nameplateShowFriendlyNpcs = "0",
            nameplateSimplifiedTypes = "0",
            nameplateMaxDistance = "45.000000",
            nameplatePlayerMaxDistance = "40.000000",
            colorblindmode = "0",
        },
    }
    local env = setmetatable({}, { __index = _G })
    ctx.env = env
    env.SmartFriendlyNameplatesDB = previous and previous.env.SmartFriendlyNameplatesDB or nil
    env.SmartFriendlyNameplatesGlobalDB = previous and previous.env.SmartFriendlyNameplatesGlobalDB or nil
    env.SlashCmdList = {}
    env.NamePlateSetupOptions = {}
    env.NamePlateConstants = { NAME_ANCHOR_STYLES = {
        InsideHealthBar = "inside", CenteredAboveHealthBar = "centered-above", AboveHealthBar = "above",
    } }
    env.NamePlateFriendlyFrameOptions = { showLevel = false }
    env.print = function(message) ctx.messages[#ctx.messages + 1] = message end
    env.issecretvalue = function(value) return value == SECRET end
    env.GetBuildInfo = function() return "1.60.1", "70888", "", 16001 end
    env.GetLocale = function() return options and options.locale or "enUS" end
    env.InCombatLockdown = function() return ctx.combat end
    env.IsInInstance = function()
        local kind = ctx.instanceType
        if kind == API_ERROR then error("simulated restricted API") end
        if kind == SECRET then return SECRET, SECRET end
        return kind ~= nil and kind ~= "none", kind or "none"
    end
    env.UIParent = {}
    env.UISpecialFrames = {}
    local function Widget()
        local widget = { scripts = {}, events = {}, shown = false, alpha = 1, enabled = true,
            visualWrites = { point = 0, text = 0, color = 0, font = 0, show = 0, hide = 0 } }
        function widget:SetPoint(...)
            self.visualWrites.point = self.visualWrites.point + 1
            self.point = { ... }
        end
        function widget:ClearAllPoints() self.point = nil end
        function widget:SetAllPoints(frame) self.allPoints = frame end
        function widget:SetSize(width, height) self.width, self.height = width, height end
        function widget:SetWidth(width) self.width = width end
        function widget:GetWidth() return self.width or 500 end
        function widget:SetHeight(height) self.height = height end
        function widget:GetStringHeight()
            return math.max(1, math.ceil(#(self.text or "") * 7 / self:GetWidth())) * 14
        end
        function widget:GetStringWidth() return #(self.text or "") * 7 end
        function widget:SetScrollChild(child) self.scrollChild = child end
        function widget:SetVerticalScroll(value) self.verticalScroll = value end
        function widget:SetJustifyH() end
        function widget:SetJustifyV() end
        function widget:SetFontObject(object) self.fontObject = object end
        function widget:GetFont() return self.fontPath or "Fonts/FRIZQT__.TTF", self.fontSize or 12, self.fontFlags or "" end
        function widget:SetFont(path, size, flags)
            self.visualWrites.font = self.visualWrites.font + 1
            self.fontPath, self.fontSize, self.fontFlags = path, size, flags
            return true
        end
        function widget:SetTextColor(r, g, b, a)
            self.visualWrites.color = self.visualWrites.color + 1
            self.textColor = { r, g, b, a }
        end
        function widget:SetColorTexture(...) self.colorTexture = { ... } end
        function widget:SetWordWrap() end
        function widget:IsForbidden() return false end
        function widget:GetAlpha() return self.alpha end
        function widget:SetAlpha(alpha) self.alpha = alpha end
        function widget:SetText(text)
            self.visualWrites.text = self.visualWrites.text + 1
            self.text = text
            if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
        end
        function widget:GetText() return self.text or "" end
        function widget:SetMinMaxValues(low, high) self.minimum, self.maximum = low, high end
        function widget:SetValueStep(step) self.valueStep = step end
        function widget:SetObeyStepOnDrag(value) self.obeyStep = value end
        function widget:SetValue(value)
            self.value = value
            if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
        end
        function widget:GetValue() return self.value end
        function widget:SetEnabled(value) self.enabled = value end
        function widget:IsEnabled() return self.enabled end
        function widget:Enable() self.enabled = true end
        function widget:Disable() self.enabled = false end
        function widget:SetMultiLine(value) self.multiline = value end
        function widget:SetAutoFocus(value) self.autoFocus = value end
        function widget:SetMaxLetters(value) self.maxLetters = value end
        function widget:SetTextInsets(...) self.textInsets = { ... } end
        function widget:HighlightText() self.highlighted = true end
        function widget:SetFocus() self.focused = true end
        function widget:ClearFocus() self.focused = false end
        function widget:SetFrameStrata(value) self.frameStrata = value end
        function widget:SetClampedToScreen(value) self.clampedToScreen = value end
        function widget:EnableMouse(value) self.mouseEnabled = value end
        function widget:SetMovable(value) self.movable = value end
        function widget:RegisterForDrag(...) self.dragButtons = { ... } end
        function widget:StartMoving() self.moving = true end
        function widget:StopMovingOrSizing() self.moving = false end
        function widget:SetBackdrop(value) self.backdrop = value end
        function widget:SetBackdropColor(...) self.backdropColor = { ... } end
        function widget:SetBackdropBorderColor(...) self.backdropBorderColor = { ... } end
        function widget:SetChecked(checked) self.checked = checked end
        function widget:GetChecked() return self.checked end
        function widget:IsShown() return self.shown end
        function widget:Hide()
            self.visualWrites.hide = self.visualWrites.hide + 1
            self.shown = false
            if self.scripts.OnHide then self.scripts.OnHide(self) end
        end
        function widget:Show()
            self.visualWrites.show = self.visualWrites.show + 1
            self.shown = true
            if self.scripts.OnShow then self.scripts.OnShow(self) end
        end
        function widget:SetScript(kind, fn) self.scripts[kind] = fn end
        function widget:Click()
            if self.kind == "CheckButton" then self.checked = not self.checked end
            if self.scripts.OnClick then self.scripts.OnClick(self) end
        end
        ctx.widgets[#ctx.widgets + 1] = widget
        return widget
    end
    env.CreateFrame = function(kind, name, parent, template)
        local frame = Widget()
        frame.kind, frame.template, frame.parent = kind, template, parent
        function frame:GetFontString()
            self.fontString = self.fontString or Widget()
            self.fontString.text = self.text
            return self.fontString
        end
        if kind == "CheckButton" then frame.Text = Widget() end
        if kind == "Slider" then frame.Low, frame.High, frame.Text = Widget(), Widget(), Widget() end
        if template == "BasicFrameTemplateWithInset" then frame.TitleText = Widget() end
        if name then env[name] = frame end
        function frame:CreateFontString() return Widget() end
        function frame:CreateTexture()
            local texture = Widget()
            texture.parent = self
            return texture
        end
        function frame:RegisterEvent(event) self.events[event] = true end
        function frame:UnregisterEvent(event) self.events[event] = nil end
        if not ctx.driver then ctx.driver = frame end
        return frame
    end
    env.GameTooltip = Widget()
    function env.GameTooltip:SetOwner(owner, anchor) self.owner, self.anchor = owner, anchor; self.lines = {} end
    function env.GameTooltip:SetText(text, r, g, b, alpha, wrap)
        assert(type(alpha) == "number", "tooltip alpha must be numeric")
        self.text, self.wrap = text, wrap
    end
    function env.GameTooltip:AddLine(text) self.lines[#self.lines + 1] = text end
    -- Native settings API (Blizzard_Settings_Shared, forever branch) with a
    -- simulated settings list. Opening the panel displays every page at once.
    local callbacks, registered = {}, {}
    ctx.allCategories, ctx.timers, ctx.controls, ctx.elements, ctx.headers = {}, {}, {}, {}, {}
    local function Trigger(variable, setting, value)
        assert(value ~= nil, "settings never notify a nil value: " .. variable)
        local list = {}
        for index, callback in ipairs(callbacks[variable] or {}) do list[index] = callback end
        for _, callback in ipairs(list) do callback(setting, value) end
    end
    local function Listen(variable, callback)
        callbacks[variable] = callbacks[variable] or {}
        table.insert(callbacks[variable], callback)
        return function()
            for index, candidate in ipairs(callbacks[variable]) do
                if candidate == callback then table.remove(callbacks[variable], index); return end
            end
        end
    end
    local function Initializer(kind, template, data)
        local initializer = { kind = kind, template = template, data = data or {}, predicates = {}, stateVariables = {} }
        function initializer:SetParentInitializer(parent, predicate)
            assert(parent and parent ~= self)
            self.parentInitializer = parent
            if predicate then self:AddModifyPredicate(predicate) end
        end
        function initializer:AddModifyPredicate(predicate) table.insert(self.predicates, predicate) end
        function initializer:EvaluateModifyPredicates()
            for _, predicate in ipairs(self.predicates) do if not predicate() then return false end end
            return true
        end
        function initializer:AddEvaluateStateCVar(variable) table.insert(self.stateVariables, variable) end
        function initializer:GetSetting() return self.data.setting end
        function initializer:GetName() return self.data.setting and self.data.setting:GetName() or self.data.name end
        function initializer:GetTooltip() return self.data.tooltip end
        function initializer:GetExtent() return nil end
        function initializer:InitFrame(frame) if frame.Init then frame:Init(self) end end
        function initializer:Resetter() end
        return initializer
    end
    local nextCategoryID = 42
    local function Category(name, parent)
        assert(type(name) == "string" and name ~= "", "category name")
        local category = { name = name, parent = parent, settings = {}, id = nextCategoryID, layout = { initializers = {} } }
        nextCategoryID = nextCategoryID + 1
        function category:GetID() return self.id end
        function category.layout:AddInitializer(initializer) table.insert(self.initializers, initializer) end
        ctx.allCategories[#ctx.allCategories + 1] = category
        return category, category.layout
    end
    local function Control(category, kind, setting, options, tooltip)
        local initializer = Initializer(kind, nil, { setting = setting, name = setting:GetName(), options = options,
            tooltip = tooltip })
        category.layout:AddInitializer(initializer)
        return initializer
    end
    local settings = {
        VarType = { Boolean = "boolean", Number = "number", String = "string" },
        RegisterVerticalLayoutCategory = function(name) return Category(name) end,
        RegisterVerticalLayoutSubcategory = function(parent, name) assert(parent); return Category(name, parent) end,
        RegisterAddOnCategory = function(category)
            ctx.categories[#ctx.categories + 1] = category
        end,
        OpenToCategory = function(id)
            assert(not ctx.combat, "settings opened in combat")
            equal(id, 42, "use category ID to open options")
            ctx.openedCategory = id
            ctx:showSettings()
        end,
        RegisterProxySetting = function(category, variable, variableType, name, default, get, set)
            assert(type(variable) == "string" and not registered[variable], "unique variable " .. tostring(variable))
            assert(type(name) == "string", variable .. " name")
            assert(variableType == "boolean" or variableType == "number" or variableType == "string", variable .. " type")
            if default ~= nil then equal(type(default), variableType, variable .. " default type") end
            local setting = { variable = variable, variableType = variableType, name = name, default = default }
            registered[variable] = setting
            category.settings[#category.settings + 1] = setting
            function setting:GetName() return self.name end
            function setting:GetVariable() return self.variable end
            function setting:GetVariableType() return self.variableType end
            function setting:GetDefaultValue() return self.default end
            function setting:GetValue()
                local value = get()
                equal(type(value), variableType, variable .. " value type")
                return value
            end
            -- SettingMixin:SetValue/ApplyValue without the Apply commit flag.
            function setting:SetValue(value)
                if self.locked then return end
                equal(type(value), variableType, variable .. " SetValue type")
                if get() ~= value then
                    self.locked = true
                    set(value)
                    self.locked = false
                end
                Trigger(variable, self, value)
            end
            function setting:SetValueToDefault()
                if self.default == nil then return false end
                self:SetValue(self.default)
                return true
            end
            function setting:NotifyUpdate() Trigger(variable, self, self:GetValue()) end
            return setting
        end,
        CreateCheckbox = function(category, setting, tooltip)
            equal(setting.variableType, "boolean")
            return Control(category, "checkbox", setting, nil, tooltip)
        end,
        CreateSlider = function(category, setting, options, tooltip)
            equal(setting.variableType, "number")
            assert(options and options.minValue and options.maxValue and options.steps)
            return Control(category, "slider", setting, options, tooltip)
        end,
        CreateDropdown = function(category, setting, options, tooltip)
            assert(type(options) == "function" or type(options) == "table")
            return Control(category, "dropdown", setting, options, tooltip)
        end,
        CreateColorSwatch = function(category, setting, tooltip, options)
            equal(setting.variableType, "string")
            return Control(category, "color", setting, options, tooltip)
        end,
        CreateSliderOptions = function(minimum, maximum, rate)
            local sliderOptions = { minValue = minimum, maxValue = maximum, steps = (maximum - minimum) / rate }
            function sliderOptions:SetLabelFormatter(labelType, formatter)
                self.formatters = self.formatters or {}
                self.formatters[labelType] = formatter
            end
            return sliderOptions
        end,
        CreateControlTextContainer = function()
            local container = { data = {} }
            function container:Add(value, label, tooltip)
                table.insert(self.data, { value = value, label = label, tooltip = tooltip })
            end
            function container:GetData() return self.data end
            return container
        end,
        CreateElementInitializer = function(template, data) return Initializer("element", template, data) end,
    }
    if not (options and options.lateSettings) then
        env.Settings = settings
        env.CreateSettingsListSectionHeaderInitializer = function(name, tooltip)
            return Initializer("header", "SettingsListSectionHeaderTemplate", { name = name, tooltip = tooltip })
        end
    end
    ctx.settings = settings
    ctx.headerInitializer = function(name, tooltip)
        return Initializer("header", "SettingsListSectionHeaderTemplate", { name = name, tooltip = tooltip })
    end
    env.MinimalSliderWithSteppersMixin = { Label = { Left = 1, Right = 2, Top = 3, Min = 4, Max = 5 } }
    -- Blizzard_ColorPickerFrame, Classic family: hiding runs no callback; OK and
    -- Cancel hide the picker before calling back.
    local picker = { shown = false, r = 0, g = 0, b = 0 }
    function picker:Show() self.shown = true end
    function picker:Hide() self.shown = false end
    function picker:IsShown() return self.shown end
    function picker:GetColorRGB() return self.r, self.g, self.b end
    function picker:GetPreviousValues()
        local previous = self.previousValues
        return previous.r, previous.g, previous.b, previous.a
    end
    function picker:SetColorRGB(r, g, b) -- OnColorSelect
        self.r, self.g, self.b = r, g, b
        if self.swatchFunc then self.swatchFunc() end
    end
    function picker:SetupColorPickerAndShow(info)
        self.swatchFunc, self.cancelFunc = info.swatchFunc, info.cancelFunc
        self.previousValues = { r = info.r, g = info.g, b = info.b, a = info.opacity }
        self:SetColorRGB(info.r, info.g, info.b)
        self:Show()
    end
    function picker:Okay()
        self:Hide()
        self.swatchFunc()
    end
    function picker:Cancel()
        self:Hide()
        if self.cancelFunc then self.cancelFunc(self.previousValues) end
    end
    env.ColorPickerFrame, ctx.picker = picker, picker
    env.SettingsPanel = { shown = false, Container = { SettingsList = { ScrollBox = {} } } }
    function env.SettingsPanel:IsShown() return self.shown end
    env.EventRegistry = { callbacks = {} }
    function env.EventRegistry:RegisterCallback(event, callback, owner)
        assert(type(callback) == "function" and owner ~= nil, event)
        self.callbacks[event] = self.callbacks[event] or {}
        table.insert(self.callbacks[event], { callback = callback, owner = owner })
    end
    function env.EventRegistry:TriggerEvent(event, ...)
        for _, entry in ipairs(self.callbacks[event] or {}) do entry.callback(entry.owner, ...) end
    end
    function env.SettingsPanel.Container.SettingsList.ScrollBox:GetWidth() return ctx.listWidth or 640 end
    env.C_Timer = { After = function(delay, callback)
        equal(delay, 0)
        ctx.timers[#ctx.timers + 1] = callback
    end }
    -- One frame passes: deferred panel refreshes run.
    function ctx:flush()
        for _ = 1, 10 do
            if #self.timers == 0 then return end
            local timers = self.timers
            self.timers = {}
            for _, callback in ipairs(timers) do callback() end
        end
        error("deferred refreshes keep rescheduling")
    end
    local function NewControl(initializer, category)
        local setting = initializer.data.setting
        local control = { kind = initializer.kind, initializer = initializer, setting = setting, category = category,
            text = initializer:GetName(), handles = {}, notifications = 0 }
        local function Evaluate()
            control.enabled = initializer:EvaluateModifyPredicates()
            control.alpha = control.enabled and 1 or 0.5
        end
        -- MinimalSlider formats its label when the thumb moves, before the
        -- setting changes, and not again when a notification leaves it in place.
        local function Format(value)
            local formatters = initializer.kind == "slider" and initializer.data.options.formatters
            control.label = formatters and formatters[2] and formatters[2](value)
        end
        control.value = setting:GetValue()
        Format(control.value)
        local sliderOptions = initializer.kind == "slider" and initializer.data.options
        if sliderOptions then
            control.minimum, control.maximum, control.steps = sliderOptions.minValue, sliderOptions.maxValue,
                sliderOptions.steps
        end
        Evaluate()
        table.insert(control.handles, Listen(setting.variable, function(_, value)
            if value ~= control.value then Format(value) end
            control.value, control.notifications = value, control.notifications + 1
            Evaluate()
        end))
        local parent = initializer.parentInitializer
        if parent and parent.data.setting then
            table.insert(control.handles, Listen(parent.data.setting.variable, Evaluate))
        end
        for _, variable in ipairs(initializer.stateVariables) do
            table.insert(control.handles, Listen(variable, Evaluate))
        end
        function control:GetChecked() return self.value end
        function control:GetValue() return self.value end
        function control:IsEnabled() return self.enabled end
        -- Disabled native controls ignore input.
        function control:Click()
            if self.enabled then self.setting:SetValue(not self.value) end
        end
        function control:SetValue(value)
            -- Blizzard's colour swatch has no disabled state (empty SetButtonState).
            if not self.enabled and self.kind ~= "color" then return end
            if value ~= self.value then
                self.value = value
                Format(value)
            end
            self.setting:SetValue(value)
        end
        if control.kind == "color" then
            local swatch = {}
            function swatch:GetParent() return control end
            function control:GetSetting() return self.setting end
            function control:Release() self.released = true end
            local function Hex(r, g, b)
                local function Byte(value) return math.floor(value * 255 + 0.5) end
                return string.format("ff%02x%02x%02x", Byte(r), Byte(g), Byte(b))
            end
            -- SettingsColorSwatchMixin OnSwatchClick, also reached by clicking the row.
            function control:Click()
                local hex = self.setting:GetValue()
                local function Channel(index) return tonumber(hex:sub(index, index + 1), 16) / 255 end
                env.ColorPickerFrame:SetupColorPickerAndShow({
                    swatch = swatch, r = Channel(3), g = Channel(5), b = Channel(7),
                    swatchFunc = function() self.setting:SetValue(Hex(env.ColorPickerFrame:GetColorRGB())) end,
                    cancelFunc = function() self.setting:SetValue(Hex(env.ColorPickerFrame:GetPreviousValues())) end,
                })
            end
        end
        function control:Tooltip()
            local tooltip = initializer.data.tooltip
            if type(tooltip) == "function" then tooltip = tooltip() end
            assert(tooltip == nil or type(tooltip) == "string", "tooltip text")
            return self.text, tooltip
        end
        function control:Label() return self.label end
        function control:Options()
            local choices = initializer.data.options
            if type(choices) == "function" then choices = choices() end
            return choices
        end
        return control
    end
    function ctx:releaseSettings()
        -- ScrollBoxFactoryInitializerMixin:Resetter calls the frame's Release.
        for _, control in ipairs(self.controls) do
            for _, release in ipairs(control.handles) do release() end
            if control.Release then control:Release(control.initializer) end
        end
        for _, element in ipairs(self.elements) do element.initializer:Resetter(element.frame) end
        self.controls, self.elements, self.headers = {}, {}, {}
    end
    -- Displays every registered page, as if each were selected in turn.
    function ctx:renderSettings()
        self:releaseSettings()
        for _, category in ipairs(self.allCategories) do
            for _, initializer in ipairs(category.layout.initializers) do
                if initializer.kind == "element" then
                    local frame = env.CreateFrame("Frame", nil, nil, initializer.template)
                    initializer:InitFrame(frame)
                    local extent = initializer:GetExtent()
                    assert(extent == nil or extent > 0, "element extent")
                    table.insert(self.elements, { initializer = initializer, frame = frame, extent = extent,
                        category = category })
                elseif initializer.kind == "header" then
                    table.insert(self.headers, { text = initializer.data.name, tooltip = initializer.data.tooltip,
                        category = category })
                else
                    table.insert(self.controls, NewControl(initializer, category))
                end
            end
        end
        self.rendered = true
    end
    function ctx:showSettings()
        env.SettingsPanel.shown = true
        if not self.rendered then self:renderSettings() end
    end
    function ctx:page(name)
        for _, category in ipairs(self.allCategories) do
            if category.name == name then return category end
        end
        error("missing settings page: " .. name)
    end
    -- The native Defaults button, "These settings" choice.
    function ctx:defaults(name)
        local category = self:page(name)
        for _, setting in ipairs(category.settings) do setting:SetValueToDefault() end
        env.EventRegistry:TriggerEvent("Settings.CategoryDefaulted", category)
    end
    -- The same button's "All settings" choice.
    function ctx:defaultsAll()
        for _, category in ipairs(self.allCategories) do
            for _, setting in ipairs(category.settings) do setting:SetValueToDefault() end
        end
        env.EventRegistry:TriggerEvent("Settings.Defaulted")
    end
    function ctx:buttons()
        local list = {}
        for _, element in ipairs(self.elements) do
            for _, button in ipairs(element.frame.sfnButtons or {}) do
                if button.sfnEntry then list[#list + 1] = button end
            end
        end
        return list
    end
    function ctx:widget(text)
        self:showSettings()
        self:flush()
        for _, control in ipairs(self.controls) do
            if control.text == text then return control end
        end
        for _, button in ipairs(self:buttons()) do
            if button.text == text then return button end
        end
        for _, widget in ipairs(self.widgets) do
            if widget.text == text and widget.template == "BasicFrameTemplateWithInset" then return widget end
        end
        error("missing widget: " .. text)
    end
    function ctx:slider(title)
        local control = self:widget(title)
        equal(control.kind, "slider", title)
        return control
    end
    function ctx:click(text)
        local widget = self:widget(text)
        if widget.initializer then return widget:Click() end
        -- Disabled buttons do not receive clicks.
        if widget.enabled ~= false then widget.scripts.OnClick(widget) end
    end
    -- Text visible in the displayed settings: labels, headers, buttons and rows.
    function ctx:hasText(text)
        self:showSettings()
        self:flush()
        local function Has(value) return type(value) == "string" and value:find(text, 1, true) ~= nil end
        for _, control in ipairs(self.controls) do if Has(control.text) then return true end end
        for _, header in ipairs(self.headers) do if Has(header.text) then return true end end
        for _, button in ipairs(self:buttons()) do if Has(button.text) then return true end end
        for _, element in ipairs(self.elements) do
            if element.frame.sfnText and Has(element.frame.sfnText.text) then return true end
        end
        return false
    end
    local function UnitRecord(unit)
        return ctx.units[unit] or (ctx[unit] and ctx.units[ctx[unit]])
    end
    local function ReadUnit(unit, key)
        local record = UnitRecord(unit)
        local value = record and record[key]
        if value == API_ERROR then error("simulated restricted API") end
        return value
    end
    env.UnitExists = function(unit) return UnitRecord(unit) ~= nil end
    env.UnitIsPlayer = function(unit) return ReadUnit(unit, "player") end
    env.UnitIsMinion = function(unit) return ReadUnit(unit, "minion") end
    env.UnitIsFriend = function(_, unit) return ReadUnit(unit, "friendly") end
    env.UnitLevel = function(unit) return ReadUnit(unit, "level") end
    env.UnitIsUnit = function(unit, other)
        if other == "target" or other == "focus" or other == "mouseover" then
            local override = ReadUnit(unit, other)
            if override ~= nil then return override end
            return ctx[other] == unit or (ctx[unit] ~= nil and ctx[unit] == ctx[other])
        end
        if other == "player" then return ReadUnit(unit, "self") end
        return unit == other or ctx[unit] == other or ctx[other] == unit
            or (ctx[unit] ~= nil and ctx[unit] == ctx[other])
    end
    env.GetGuildInfo = function(unit)
        ctx.guildReads = ctx.guildReads + 1
        return ReadUnit(unit, "guild")
    end
    env.Enum = { TooltipDataLineType = { None = 0, UnitName = 2, UnitOwner = 16, UnitLevel = 47, UnitType = 48 } }
    env.C_TooltipInfo = { GetUnit = function(unit)
        ctx.tooltipReads = ctx.tooltipReads + 1
        return ReadUnit(unit, "tooltip")
    end }
    env.UnitInParty = function(unit) return ReadUnit(unit, "party") end
    env.UnitInRaid = function(unit) return ReadUnit(unit, "raid") end
    env.UnitPlayerOrPetInParty = function(unit) return ReadUnit(unit, "petParty") end
    env.UnitPlayerOrPetInRaid = function(unit) return ReadUnit(unit, "petRaid") end
    env.IsInGroup = function() return ctx.groupMembers > 0 end
    env.IsInRaid = function() return ctx.inRaid end
    env.GetNumGroupMembers = function() return ctx.groupMembers end
    env.UnitIsOwnerOrControllerOfUnit = function(owner, unit)
        ctx.ownerChecks = ctx.ownerChecks + 1
        local actualOwner = ReadUnit(unit, "owner")
        if actualOwner == SECRET then return SECRET end
        return actualOwner == owner
    end
    env.UnitAffectingCombat = function(unit) return ReadUnit(unit, "combat") end
    env.UnitHealth = function(unit)
        ctx.healthReads = ctx.healthReads + 1
        return ReadUnit(unit, "health")
    end
    env.UnitHealthMax = function(unit)
        ctx.healthReads = ctx.healthReads + 1
        return ReadUnit(unit, "maxHealth")
    end
    env.UnitClassBase = function(unit) return ReadUnit(unit, "class") end
    env.UnitSelectionColor = function(unit)
        local color = ReadUnit(unit, "selectionColor")
        if color == SECRET then return SECRET, SECRET, SECRET end
        if color == false then return nil end
        color = color or { 0, 1, 0 }
        return color[1], color[2], color[3]
    end
    env.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
    ctx.nativeNameUpdater = function(frame) frame.name:SetVertexColor(1, 1, 1, 1) end
    if not (options and options.lateNameUpdater) then
        env.CompactUnitFrame_UpdateName = ctx.nativeNameUpdater
    end
    env.hooksecurefunc = function(name, callback, postHook)
        if type(name) == "table" and callback == "Release" then
            local original = name.Release
            name.Release = function(...)
                original(...)
                postHook(...)
            end
            return
        end
        if name == env.ColorPickerFrame then
            equal(callback, "SetupColorPickerAndShow")
            local original = name[callback]
            name[callback] = function(...)
                original(...)
                postHook(...)
            end
            ctx.pickerHooks = (ctx.pickerHooks or 0) + 1
            return
        end
        if type(name) == "table" then
            assert(not ctx.failLayoutHook, "layout hooks unavailable")
            equal(callback, "UpdateAnchors")
            assert(type(name.UpdateAnchors) == "function")
            ctx.layoutHooks[name] = ctx.layoutHooks[name] or {}
            table.insert(ctx.layoutHooks[name], postHook)
            return
        end
        equal(name, "CompactUnitFrame_UpdateName")
        assert(type(env[name]) == "function", "native updater is not loaded")
        ctx.nameHooks[#ctx.nameHooks + 1] = callback
    end
    env.C_CVar = {
        GetCVar = function(name) return ctx.cvars[name] end,
        SetCVar = function(name, value)
            assert(not ctx.combat, "CVar write attempted in combat")
            ctx.writes[#ctx.writes + 1] = name
            if not ctx.failWrite then
                ctx.cvars[name] = value
                ctx:emit("CVAR_UPDATE", name, value)
                if name == "nameplateShowOnlyNameForFriendlyPlayerUnits" then
                    for _, plate in pairs(ctx.plates) do
                        local frame = plate.UnitFrame
                        if not plate.forbidden and frame and not frame.forbidden and frame.unit then
                            ctx:nativeRefresh(frame)
                        end
                    end
                elseif name == "nameplateUseClassColorForFriendlyPlayerUnitNames" then
                    for _, plate in pairs(ctx.plates) do
                        local frame = plate.UnitFrame
                        if not plate.forbidden and frame and not frame.forbidden then
                            frame.name:SetVertexColor(0, 1, 0, 1)
                        end
                    end
                end
            end
        end,
    }
    env.C_NamePlate = {
        GetNamePlateForUnit = function(unit, includeForbidden)
            assert(not includeForbidden, "must never request forbidden frames")
            return ctx.plates[unit] or (ctx[unit] and ctx.plates[ctx[unit]])
        end,
        GetNamePlates = function()
            local result = {}
            for _, plate in pairs(ctx.plates) do result[#result + 1] = plate end
            return result
        end,
    }
    function ctx:emit(event, ...)
        self.driver.scripts.OnEvent(self.driver, event, ...)
    end
    function ctx:tick()
        self.driver.scripts.OnUpdate(self.driver, 0.21)
    end
    function ctx:command(command)
        env.SlashCmdList.SMARTFRIENDLYNAMEPLATES(command)
    end
    function ctx:nativeNameUpdate(frame)
        env.CompactUnitFrame_UpdateName(frame)
        for _, callback in ipairs(self.nameHooks) do callback(frame) end
    end
    function ctx:nativeRefresh(frame)
        local unit = ctx.units[frame.unit]
        local mode = unit and unit.friendly == true and unit.player == true
            and ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits == "1" or false
        frame.showOnlyName = mode
        frame.HealthBarsContainer.healthBar.shown = not mode
        self:nativeLayout(frame)
    end
    function ctx:nativeLayout(frame, style)
        self.nameplateStyle = style or self.nameplateStyle or "Default"
        env.NamePlateSetupOptions.unitNameAnchorStyle = (self.nameplateStyle == "Large"
            or self.nameplateStyle == "Block") and "inside"
            or self.nameplateStyle == "Default" and "centered-above" or "above"
        env.NamePlateSetupOptions.healthBarToNameAboveSpacing = self.nameplateStyle == "CastFocus" and 3 or 2
        env.NamePlateSetupOptions.nameJustificationWhenAboveHealthBar = "LEFT"
        env.NamePlateSetupOptions.healthTextInsideBarWhenNameAboveHealthBar = true
        local name, container = frame.name, frame.HealthBarsContainer
        name:ClearAllPoints()
        if frame.showOnlyName or self.nameplateStyle == "Default" then
            name:SetJustifyH("CENTER")
            name:SetPoint("BOTTOM", container, "TOP", 0, 2)
        elseif self.nameplateStyle == "Large" or self.nameplateStyle == "Block" then
            name:SetJustifyH("LEFT")
            name:SetPoint("LEFT", container, "LEFT", 4, 0)
            name:SetPoint("RIGHT", container.healthBar.Text, "LEFT", -2, 0)
        else
            name:SetJustifyH("LEFT")
            name:SetPoint("BOTTOMLEFT", container, "TOPLEFT", 0, 3)
            name:SetPoint("RIGHT", container, "RIGHT", 0, 0)
        end
        if self.deriveFontHeight then
            -- Native UpdateAnchors uses SetFontHeight(GetLineHeight()). Its
            -- derived height can differ from the GetFont size we last wrote.
            name.fontSize = name.fontSize * 0.9
        end
        for _, callback in ipairs(self.layoutHooks[frame] or {}) do callback(frame) end
    end
    function ctx:unit(token, properties, frame)
        local unit = { player = true, friendly = true, self = false, minion = false,
            party = false, raid = nil, combat = false, health = 100, maxHealth = 100,
            petParty = false, petRaid = nil }
        for key, value in pairs(properties or {}) do unit[key] = value end
        self.units[token] = unit
        frame = frame or { alpha = 1, forbidden = false, changes = 0 }
        frame.unit = token
        function frame:IsForbidden() return self.forbidden end
        function frame:GetAlpha()
            assert(not self.forbidden, "read forbidden frame")
            return self.alpha
        end
        function frame:SetAlpha(alpha)
            error("must never fade the parent or its name")
        end
        if not frame.HealthBarsContainer then
            frame.name = { shown = true, alpha = 1, text = "Native name", colour = "native",
                points = {}, geometryWrites = 0 }
            function frame.name:SetAlpha() error("must never fade the name") end
            frame.name.fontPath, frame.name.fontSize, frame.name.fontFlags = "Fonts/FRIZQT__.TTF", 12, "OUTLINE"
            frame.name.fontWrites = 0
            function frame.name:GetFont() return self.fontPath, self.fontSize, self.fontFlags end
            function frame.name:SetFont(path, size, flags)
                assert(not frame.forbidden, "modified forbidden font")
                self.fontWrites = self.fontWrites + 1
                self.fontPath, self.fontSize, self.fontFlags = path, size, flags
                return true
            end
            frame.name.vertexColor = { 0, 1, 0, 1 }
            function frame.name:IsForbidden() return frame.forbidden end
            function frame.name:IsShown() return self.shown end
            function frame.name:GetVertexColor()
                local color = self.vertexColor
                return color[1], color[2], color[3], color[4]
            end
            frame.name.colorWrites = 0
            function frame.name:SetVertexColor(r, g, b, a)
                self.colorWrites = self.colorWrites + 1
                self.vertexColor = { r, g, b, a }
            end
            function frame.name:GetJustifyH() return self.justification or "CENTER" end
            function frame.name:SetJustifyH(justify)
                self.geometryWrites = self.geometryWrites + 1
                self.justification = justify
            end
            function frame.name:GetNumPoints() return #self.points end
            function frame.name:GetWidth(explicit)
                if explicit then return self.explicitWidth or 0 end
                if self.explicitWidth and self.explicitWidth > 0 then return self.explicitWidth end
                return #self.points == 1 and #self.text * 7 or 100
            end
            function frame.name:SetWidth(width)
                self.geometryWrites = self.geometryWrites + 1
                self.explicitWidth = width
            end
            function frame.name:IsTruncated() return self:GetWidth() < #self.text * 7 end
            function frame.name:GetPoint(index)
                return (unpack or table.unpack)(self.points[index or 1])
            end
            function frame.name:ClearAllPoints()
                self.geometryWrites = self.geometryWrites + 1
                self.points = {}
            end
            function frame.name:SetPoint(...)
                self.geometryWrites = self.geometryWrites + 1
                self.points[#self.points + 1] = { ... }
            end
            frame.extraRegions = {}
            function frame:CreateFontString()
                local label = Widget()
                function label:IsForbidden() return frame.forbidden end
                frame.extraRegions[#frame.extraRegions + 1] = label
                return label
            end
            frame.showOnlyName = false
            local function Component()
                local piece = { showOnlyName = false, shown = true, alpha = 1 }
                function piece:IsForbidden() return frame.forbidden end
                function piece:GetAlpha() return self.alpha end
                function piece:SetAlpha(alpha)
                    assert(not frame.forbidden, "modified forbidden frame")
                    self.alpha = alpha
                    frame.changes = frame.changes + 1
                end
                function piece:SetShowOnlyName() error("unsafe Blizzard Lua helper") end
                return piece
            end
            frame.HealthBarsContainer = Component()
            frame.HealthBarsContainer.healthBar = Component()
            frame.HealthBarsContainer.healthBar.Text = {}
            frame.CastBarsContainer = Component()
            frame.CastBarsContainer.castBar = Component()
            frame.AurasFrame = Component()
            frame.ClassificationFrame = Component()
            frame.RaidTargetFrame = Component()
            frame.PlayerLevelDiffFrame = Component()
            frame.PlayerLevelDiffFrame.alpha = 0.8
            frame.decoration = Component()
            frame.WidgetContainer = Component()
            frame.hitTestEnabled = true
            function frame:GetChildren()
                return self.HealthBarsContainer, self.CastBarsContainer, self.AurasFrame,
                    self.ClassificationFrame, self.RaidTargetFrame, self.PlayerLevelDiffFrame,
                    self.WidgetContainer
            end
            function frame:GetRegions()
                local unpackValues = unpack or table.unpack
                return self.name, self.decoration, unpackValues(self.extraRegions)
            end
            function frame:UpdateAnchors() error("unsafe Blizzard Lua layout") end
            function frame:UpdateHitTestArea() error("unsafe Blizzard Lua hit-test helper") end
            function frame:UpdateShowOnlyName() error("unsafe Blizzard Lua name-only helper") end
            frame.nativeHealthValue = SECRET
            function frame:GetHealth()
                error("addon must not read health")
            end
            self:nativeLayout(frame)
        end
        local plate = { UnitFrame = frame, unitToken = token, forbidden = false }
        function plate:IsForbidden() return self.forbidden end
        function plate:GetUnit() return self.unitToken end
        self.plates[token] = plate
        return unit, frame, plate
    end
    local addon = {}
    ctx.addon = addon
    for _, source in ipairs(sources) do
        local chunk
        if setfenv then
            chunk = assert(loadfile(source))
            setfenv(chunk, env)
        else
            chunk = assert(loadfile(source, "t", env))
        end
        chunk("SmartFriendlyNameplates", addon)
    end
    ctx:emit("ADDON_LOADED", "SmartFriendlyNameplates")
    return ctx
end

local function test(name, fn)
    tests = tests + 1
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("PASS " .. name)
    else
        print("FAIL " .. name .. ": " .. tostring(err))
    end
end

test("truth table: party OR raid OR individual combat", function()
    for party = 0, 1 do
        for raid = 0, 1 do
            for combat = 0, 1 do
                local ctx = Context()
                local _, frame = ctx:unit("nameplate1", {
                    party = party == 1, raid = raid == 1 and 2 or false, combat = combat == 1,
                })
                ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
                equal(BarVisible(frame), party + raid + combat > 0 and 1 or 0)
            end
        end
    end
end)

test("another player's combat changes while our combat stays false", function()
    local ctx = Context()
    local unit, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 0)
    unit.combat = true
    ctx:tick()
    equal(BarVisible(frame), 1)
    unit.combat = false
    ctx:tick()
    equal(BarVisible(frame), 0)
    equal(ctx.combat, false)
end)

test("our own combat does not reveal unrelated idle players", function()
    local ctx = Context()
    ctx.combat = true
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 0)
end)

test("roster updates reveal and hide a party member", function()
    local ctx = Context()
    local unit, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    unit.party = true
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(BarVisible(frame), 1)
    unit.party = false
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(BarVisible(frame), 0)
end)

test("enemy, NPC and personal bar are untouched", function()
    for _, properties in ipairs({ { friendly = false }, { player = false }, { self = true } }) do
        local ctx = Context()
        local _, frame = ctx:unit("nameplate1", properties)
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(frame.changes, 0)
    end
end)

test("becoming hostile restores a previously hidden frame", function()
    local ctx = Context()
    local unit, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    unit.friendly = false
    ctx:emit("UNIT_FACTION", "nameplate1")
    equal(BarVisible(frame), 1)
end)

test("secret or errored data never hides a player", function()
    for _, key in ipairs({ "player", "friendly", "self", "party", "raid", "combat" }) do
        for _, unknown in ipairs({ SECRET, API_ERROR }) do
            local ctx = Context()
            local _, frame = ctx:unit("nameplate1", { [key] = unknown })
            ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
            equal(BarVisible(frame), 1, key)
        end
    end
end)

test("known membership is sufficient even with secret combat data", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1", { party = true, combat = SECRET })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 1)
end)

test("unknown data restores a previously hidden frame", function()
    local ctx = Context()
    local unit, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    unit.combat = SECRET
    ctx:tick()
    equal(BarVisible(frame), 1)
end)

test("forbidden events do not retrieve or modify a frame", function()
    local ctx = Context()
    ctx.env.C_NamePlate.GetNamePlateForUnit = function() error("forbidden lookup") end
    ctx:emit("FORBIDDEN_NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:tick()
    ctx:command("status")
    ctx:emit("FORBIDDEN_NAME_PLATE_UNIT_REMOVED", "nameplate1")
end)

test("forbidden base and forbidden unit frames are not inspected", function()
    for _, forbiddenBase in ipairs({ true, false }) do
        local ctx = Context()
        local _, frame, plate = ctx:unit("nameplate1")
        plate.forbidden = forbiddenBase
        frame.forbidden = not forbiddenBase
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        ctx:tick()
        equal(frame.changes, 0)
    end
end)

test("removed frames are restored before pool reuse for an enemy", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(BarVisible(frame), 1)
    ctx:unit("nameplate2", { friendly = false }, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(BarVisible(frame), 1)
end)

test("UnitFrame replacement restores the old frame", function()
    local ctx = Context()
    local _, old, plate = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local _, replacement = ctx:unit("unused")
    plate.UnitFrame = replacement
    ctx:tick()
    equal(BarVisible(old), 1)
    equal(BarVisible(replacement), 0)
end)

test("name-only mode keeps native name and parent alpha; off restores the bar", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    frame.alpha = 0.65
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 0)
    equal(frame.alpha, 0.65)
    equal(frame.name.alpha, 1)
    equal(frame.name.shown, true)
    equal(frame.name.text, "Native name")
    equal(frame.name.colour, "native")
    equal(frame.name:GetJustifyH(), "CENTER")
    equal(frame.PlayerLevelDiffFrame.alpha, 0)
    equal(frame.CastBarsContainer.alpha, 0)
    equal(frame.AurasFrame.alpha, 0)
    equal(frame.ClassificationFrame.alpha, 0)
    equal(frame.RaidTargetFrame.alpha, 0)
    equal(frame.WidgetContainer.alpha, 0)
    equal(frame.decoration.alpha, 0)
    ctx:command("off")
    equal(BarVisible(frame), 1)
    equal(frame.alpha, 0.65)
    equal(frame.PlayerLevelDiffFrame.alpha, 0.8)
    equal(frame.name:GetJustifyH(), "CENTER")
    equal(frame.hitTestEnabled, true)
    ctx:tick()
    equal(BarVisible(frame), 1)
end)

test("all nameplate styles center name-only text and restore their full-bar layout", function()
    for _, style in ipairs({ "Default", "Large", "Block", "CastFocus" }) do
        local ctx = Context()
        ctx.addon.SetOption("showTarget", true)
        local _, frame = ctx:unit("nameplate1")
        ctx:nativeLayout(frame, style)
        local original = frame.name.points
        local justification = frame.name:GetJustifyH()
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(frame.name:GetJustifyH(), "CENTER", style)
        local points = frame.name.points
        equal(#points, 1, style .. " names must not be constrained to the bar width")
        equal(points[1][1], (style == "Large" or style == "Block") and "CENTER" or "BOTTOM")
        equal(points[1][2], frame.HealthBarsContainer, "exclude the health-text anchor")
        equal(points[1][3], (style == "Large" or style == "Block") and "CENTER" or "TOP")
        equal(points[1][4], 0, "center horizontally")
        equal(points[1][5], original[1][5], "preserve vertical offset")
        local writes = frame.name.geometryWrites
        for _ = 1, 3 do ctx:tick(); ctx:nativeNameUpdate(frame) end
        equal(frame.name.geometryWrites, writes, "unchanged names need no layout writes")
        ctx.target = "nameplate1"
        ctx:emit("PLAYER_TARGET_CHANGED")
        equal(BarVisible(frame), 1)
        equal(frame.name:GetJustifyH(), justification, style .. " full-bar justification")
        equal(#frame.name.points, #original)
        for index, point in ipairs(original) do
            for field = 1, 5 do equal(frame.name.points[index][field], point[field]) end
        end
        ctx.target = nil
        ctx:emit("PLAYER_TARGET_CHANGED")
        equal(frame.name:GetJustifyH(), "CENTER")
        ctx:command("off")
        equal(frame.name:GetJustifyH(), justification)
    end
end)

test("native style changes immediately recenter names and restore the latest style", function()
    local ctx = Context()
    ctx.addon.SetOption("showGuild", true)
    local _, frame = ctx:unit("nameplate1", { guild = "Guild" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    for _, style in ipairs({ "Large", "CastFocus", "Default", "Block" }) do
        ctx:nativeLayout(frame, style)
        equal(frame.name:GetJustifyH(), "CENTER", "recenter before any polling tick")
        equal(frame.extraRegions[1].point[1], "TOP")
        equal(frame.extraRegions[1].point[3], "BOTTOM")
    end
    equal(#ctx.layoutHooks[frame], 1, "hook each pooled frame only once")
    ctx:command("off")
    equal(frame.name:GetJustifyH(), "LEFT", "restore Block rather than the first style")
    equal(frame.name.points[2][2], frame.HealthBarsContainer.healthBar.Text)
    ctx:nativeLayout(frame, "Default")
    equal(#frame.name.points, 1, "disabled hooks leave native geometry alone")
end)

test("centering finds the container anchor regardless of GetPoint enumeration order", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Block")
    local getPoint = frame.name.GetPoint
    frame.name.GetPoint = function(self, index)
        return getPoint(self, #self.points - (index or 1) + 1)
    end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name:GetJustifyH(), "CENTER")
    equal(frame.name.points[1][2], frame.HealthBarsContainer)
    equal(#frame.name.points, 1, "natural text width despite reversed anchor enumeration")
    local writes = frame.name.geometryWrites
    ctx:tick()
    ctx:nativeNameUpdate(frame)
    equal(frame.name.geometryWrites, writes, "enumeration order must not trigger layout rewrites")
    ctx:command("off")
    equal(frame.name:GetJustifyH(), "LEFT")
    equal(frame.name.points[1][2], frame.HealthBarsContainer.healthBar.Text)
end)

test("unavailable layout hooks do not block centering and polling repairs native resets", function()
    local ctx = Context()
    ctx.failLayoutHook = true
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Large")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name:GetJustifyH(), "CENTER")
    ctx:nativeLayout(frame, "CastFocus")
    equal(frame.name:GetJustifyH(), "LEFT")
    ctx:tick()
    equal(frame.name:GetJustifyH(), "CENTER")
    ctx:command("off")
    equal(frame.name:GetJustifyH(), "LEFT")
    equal(frame.name.points[1][1], "BOTTOMLEFT")
    equal(frame.name.points[1][5], 3)
    equal(#ctx.messages, 1, "only the off acknowledgement, no hook warning spam")
end)

test("native font justification resets are repaired without losing the original anchors", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Large")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    frame.name:SetJustifyH("LEFT")
    ctx:nativeNameUpdate(frame)
    equal(frame.name:GetJustifyH(), "CENTER")
    ctx:command("off")
    equal(frame.name:GetJustifyH(), "LEFT")
    equal(frame.name.points[2][2], frame.HealthBarsContainer.healthBar.Text)
end)

test("restricted Large layout restores correctly after changing style without a hook", function()
    local ctx = Context()
    ctx.failLayoutHook = true
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Large")
    frame.name.GetPoint = function() error("restricted geometry") end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name:GetJustifyH(), "CENTER")
    ctx:nativeLayout(frame, "Default")
    ctx:tick()
    ctx:command("off")
    equal(frame.name:GetJustifyH(), "CENTER")
    equal(#frame.name.points, 1, "do not restore Large anchors over the new Default style")
end)

test("centering repairs native resets when previously readable anchors become unavailable", function()
    local ctx = Context()
    ctx.failLayoutHook = true
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Large")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    frame.name.GetPoint = function() error("anchors became restricted") end
    ctx:nativeLayout(frame, "Block")
    ctx:tick()
    equal(frame.name:GetJustifyH(), "CENTER")
    ctx:command("off")
    equal(frame.name:GetJustifyH(), "LEFT")
    equal(frame.name.points[2][2], frame.HealthBarsContainer.healthBar.Text)
end)

test("full bars restore when anchor reads become unavailable after centering", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Large")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    frame.name.GetPoint = function() error("anchors became restricted") end
    ctx:command("off")
    equal(frame.name:GetJustifyH(), "LEFT")
    equal(frame.name.points[2][2], frame.HealthBarsContainer.healthBar.Text)
end)

test("centering diagnostics identify applied and unavailable layouts without reading names", function()
    local ctx = Context()
    ctx.failLayoutHook = true
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Block")
    frame.name.GetPoint = function() error("restricted geometry") end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local report = ctx.addon.BuildReport()
    assert(report:find("nameCenter=centered-from-style; justify=CENTER; layout=unavailable; layoutHook=unavailable", 1, true))
    ctx.target = "nameplate1"
    ctx:command("debug")
    assert(ctx.messages[#ctx.messages]:find("nameCenter=centered-from-style", 1, true))
    ctx:nativeLayout(frame, "CastFocus")
    ctx:tick()
    assert(ctx.addon.BuildReport():find("nameCenter=centered-from-style; justify=CENTER", 1, true))
end)

test("centering restores on removal and does not leak into a reused enemy frame", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Large")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name:GetJustifyH(), "CENTER")
    frame.unit = nil
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(frame.name:GetJustifyH(), "LEFT")
    ctx:unit("nameplate2", { friendly = false }, frame)
    ctx:nativeLayout(frame, "CastFocus")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(frame.name:GetJustifyH(), "LEFT")
    equal(frame.name.points[1][1], "BOTTOMLEFT")
    equal(frame.name.points[1][4], 0)
end)

test("a native layout after reuse supersedes the previous centered snapshot", function()
    local ctx = Context()
    local unit, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Large")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    unit.friendly = false
    ctx:nativeLayout(frame, "CastFocus")
    ctx:tick()
    equal(frame.name:GetJustifyH(), "LEFT")
    equal(frame.name.points[1][1], "BOTTOMLEFT")
    equal(frame.name.points[1][4], 0, "do not restore the older Large layout")
end)

test("centering uses public inside-bar style when native geometry is secret or unavailable", function()
    for field = 1, 5 do
        local ctx = Context()
        local _, frame = ctx:unit("nameplate1")
        ctx:nativeLayout(frame, "Large")
        frame.name.points[1][field] = SECRET
        local writes = frame.name.geometryWrites
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        ctx:tick()
        assert(frame.name.geometryWrites > writes)
        equal(frame.name:GetJustifyH(), "CENTER")
        equal(BarVisible(frame), 0)
        equal(#ctx.messages, 0)
    end
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Block")
    frame.name.GetPoint = function() error("restricted geometry") end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name:GetJustifyH(), "CENTER")
    equal(BarVisible(frame), 0)
    ctx:command("off")
    equal(frame.name:GetJustifyH(), "LEFT")
    equal(frame.name.points[2][2], frame.HealthBarsContainer.healthBar.Text)
end)

test("a failed centering write restores the original anchors and leaves the bar visible", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Large")
    local setPoint = frame.name.SetPoint
    local fail = true
    frame.name.SetPoint = function(self, ...)
        if fail then fail = false; error("refused anchor") end
        return setPoint(self, ...)
    end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 1)
    equal(frame.name:GetJustifyH(), "LEFT")
    equal(#frame.name.points, 2)
    equal(frame.name.points[2][2], frame.HealthBarsContainer.healthBar.Text)
    equal(#ctx.messages, 1)
end)

test("restricted name layouts remove explicit width and restore every supported style", function()
    for _, style in ipairs({ "Default", "Large", "Block", "CastFocus" }) do
        local ctx = Context()
        ctx.addon.SetOption("includeNPCs", true)
        local _, frame = ctx:unit("nameplate1", { player = false })
        ctx:nativeLayout(frame, style)
        local original = frame.name.points
        frame.name.text = "Emissaire d'Alleria dont le nom depasse largement la largeur native"
        frame.name:SetWidth(120)
        equal(frame.name:IsTruncated(), true)
        frame.name.GetPoint = function() error("restricted geometry, as on the live client") end
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(BarVisible(frame), 0)
        equal(#frame.name.points, 1, style .. " must apply the fallback even if already centered")
        equal(frame.name:GetWidth(true), 0)
        equal(frame.name:IsTruncated(), false, "explicit width must also be cleared")
        local writes = frame.name.geometryWrites
        ctx:tick()
        ctx:nativeNameUpdate(frame)
        equal(frame.name.geometryWrites, writes, "unchanged restricted names need no writes")
        ctx:command("off")
        equal(frame.name:GetWidth(true), 120)
        equal(frame.name:IsTruncated(), true)
        equal(#frame.name.points, #original)
        for index, point in ipairs(original) do
            for field = 1, 5 do equal(frame.name.points[index][field], point[field]) end
        end
    end
end)

test("width snapshots survive native style changes and respect newer native widths", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    frame.name:SetWidth(120)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:nativeLayout(frame, "Block")
    ctx:command("off")
    equal(frame.name:GetWidth(true), 120, "anchor hook must retain width restoration")
    ctx:command("on")
    frame.name:SetWidth(160)
    ctx:nativeLayout(frame, "CastFocus")
    equal(frame.name:GetWidth(true), 0)
    ctx:command("off")
    equal(frame.name:GetWidth(true), 160, "save the newest native explicit width")
    ctx:command("on")
    frame.name:SetWidth(180)
    ctx:command("off")
    equal(frame.name:GetWidth(true), 180, "do not overwrite a newer native width on restoration")
end)

test("width restoration covers target bars, removal and pooled enemy reuse", function()
    local ctx = Context()
    ctx.addon.SetOption("showTarget", true)
    local _, frame = ctx:unit("nameplate1")
    frame.name:SetWidth(120)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx.target = "nameplate1"
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(frame.name:GetWidth(true), 120)
    ctx.target = nil
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(frame.name:GetWidth(true), 0)
    frame.unit = nil
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(frame.name:GetWidth(true), 120)
    ctx:unit("nameplate2", { friendly = false }, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(frame.name:GetWidth(true), 120)
end)

test("unreadable centered native resets are repaired without a layout hook", function()
    local ctx = Context()
    ctx.failLayoutHook = true
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "CastFocus")
    ctx.env.NamePlateSetupOptions.nameJustificationWhenAboveHealthBar = "CENTER"
    frame.name:SetJustifyH("CENTER")
    frame.name.GetPoint = function() return SECRET end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(#frame.name.points, 1)
    ctx:nativeLayout(frame, "CastFocus")
    ctx.env.NamePlateSetupOptions.nameJustificationWhenAboveHealthBar = "CENTER"
    frame.name:SetJustifyH("CENTER")
    ctx:tick()
    equal(#frame.name.points, 1, "CENTER justification alone does not prove our anchor is still present")
end)

test("unknown or level-dependent restricted styles remain under native control", function()
    for _, unknown in ipairs({ "unknown-style", "level-layout" }) do
        local ctx = Context()
        local _, frame = ctx:unit("nameplate1")
        ctx:nativeLayout(frame, "CastFocus")
        frame.name.GetPoint = function() error("restricted geometry") end
        frame.name:SetWidth(120)
        if unknown == "unknown-style" then
            ctx.env.NamePlateSetupOptions.unitNameAnchorStyle = "unknown"
        else
            ctx.env.NamePlateFriendlyFrameOptions.showLevel = true
        end
        local writes = frame.name.geometryWrites
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(frame.name.geometryWrites, writes)
        equal(frame.name:GetWidth(true), 120)
        assert(ctx.addon.BuildReport():find("nameCenter=layout-unavailable", 1, true))
    end
end)

test("name width diagnostics handle secret and unavailable values", function()
    for _, unknown in ipairs({ SECRET, API_ERROR }) do
        local ctx = Context()
        local _, frame = ctx:unit("nameplate1")
        frame.name.GetWidth = function()
            if unknown == API_ERROR then error("restricted width") end
            return unknown
        end
        frame.name.IsTruncated = frame.name.GetWidth
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        assert(ctx.addon.BuildReport():find("nameWidth=unavailable; explicitWidth=unavailable; truncated=unavailable", 1, true))
        ctx:command("off")
        equal(#ctx.messages, 1, "only the command acknowledgement")
    end
end)

test("a centering failure during a native style change rolls back and pauses filtering", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local setPoint = frame.name.SetPoint
    local fail = true
    frame.name.SetPoint = function(self, point, relative, relativePoint, x, y)
        if fail and relative == frame.HealthBarsContainer and point == "CENTER" then
            fail = false
            error("refused centered anchor")
        end
        return setPoint(self, point, relative, relativePoint, x, y)
    end
    ctx:nativeLayout(frame, "Block")
    equal(BarVisible(frame), 1)
    equal(frame.name:GetJustifyH(), "LEFT")
    equal(#frame.name.points, 2)
    equal(frame.name.points[2][2], frame.HealthBarsContainer.healthBar.Text)
    local writes = frame.name.geometryWrites
    ctx:tick()
    ctx:nativeNameUpdate(frame)
    equal(frame.name.geometryWrites, writes, "paused plates must not retry on every update")
    equal(#ctx.messages, 1)
    ctx.addon.Repair()
    equal(BarVisible(frame), 0)
    equal(frame.name:GetJustifyH(), "CENTER")
end)

test("long name-only names keep natural width across name updates and target changes", function()
    for _, properties in ipairs({ {}, { player = false, minion = true }, { player = false } }) do
        local ctx = Context()
        ctx.addon.SetOption("includeMinions", true)
        ctx.addon.SetOption("includeNPCs", true)
        ctx.addon.SetOption("showTarget", true)
        ctx.addon.SetOption("npcShowTarget", true)
        local _, frame = ctx:unit("nameplate1", properties)
        ctx:nativeLayout(frame, "Large")
        local function Unreadable() error("native name text must not be read or replaced") end
        frame.name.GetText, frame.name.GetStringWidth, frame.name.SetText = Unreadable, Unreadable, Unreadable
        frame.name.text = "Emissaire d'Alleria au nom beaucoup plus long que la barre"
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(#frame.name.points, 1, "long names must not be bounded by opposing anchors")
        local writes = frame.name.geometryWrites
        frame.name.text = "Un autre nom encore plus long apres une mise a jour native"
        ctx:nativeNameUpdate(frame)
        ctx:tick()
        equal(frame.name.geometryWrites, writes, "natural width follows text without measuring it")
        ctx.target = "nameplate1"
        ctx:emit("PLAYER_TARGET_CHANGED")
        equal(BarVisible(frame), 1)
        equal(#frame.name.points, 2, "full bars regain native truncation")
        equal(frame.name.points[2][2], frame.HealthBarsContainer.healthBar.Text)
        ctx.target = nil
        ctx:emit("PLAYER_TARGET_CHANGED")
        equal(BarVisible(frame), 0)
        equal(#frame.name.points, 1)
        ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
        equal(#frame.name.points, 2, "pooled frames regain native truncation")
    end
end)

test("minion and NPC name-only modes also center Large and Block names", function()
    local ctx = Context()
    ctx.addon.SetOption("includeMinions", true)
    ctx.addon.SetOption("includeNPCs", true)
    local _, minion = ctx:unit("nameplate1", { player = false, minion = true })
    local _, npc = ctx:unit("nameplate2", { player = false })
    ctx:nativeLayout(minion, "Large")
    ctx:nativeLayout(npc, "Block")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(minion.name:GetJustifyH(), "CENTER")
    equal(npc.name:GetJustifyH(), "CENTER")
    ctx.addon.SetOption("includeMinions", false)
    ctx.addon.SetOption("showNPCBars", true)
    equal(minion.name:GetJustifyH(), "LEFT")
    equal(npc.name:GetJustifyH(), "LEFT")
end)

test("zone entry scans already existing plates", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(BarVisible(frame), 0)
end)

test("only the two required friendly CVars change, then restore", function()
    local ctx = Context()
    ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = "1"
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "1")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0")
    equal(ctx.cvars.nameplateShowEnemies, "1")
    equal(ctx.cvars.nameplateShowFriendlyNpcs, "0")
    equal(#ctx.writes, 2)
    ctx:command("off")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "0")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
end)

test("original CVars survive reload and later off", function()
    local first = Context()
    first.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = "1"
    first:emit("PLAYER_ENTERING_WORLD")
    local reloaded = Context(first)
    reloaded:emit("PLAYER_ENTERING_WORLD")
    reloaded:command("off")
    equal(reloaded.cvars.nameplateShowFriendlyPlayers, "0")
    equal(reloaded.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
end)

test("every simplification selection is cleared while enabled and restored on off", function()
    for mask = 0, 15 do
        local ctx = Context()
        ctx.cvars.nameplateSimplifiedTypes = tostring(mask)
        ctx:emit("PLAYER_ENTERING_WORLD")
        equal(ctx.cvars.nameplateSimplifiedTypes, "0")
        equal(ctx.addon.GetHealthState(), "ready")
        assert(ctx.addon.BuildReport():find("nameplateSimplifiedTypes", 1, true))
        ctx:command("off")
        equal(ctx.cvars.nameplateSimplifiedTypes, tostring(mask))
        equal(ctx.addon.GetHealthState(), "disabled")
    end
end)

test("simplification stays disabled after external changes without periodic write spam", function()
    local ctx = Context()
    ctx.cvars.nameplateSimplifiedTypes = "15"
    ctx:emit("PLAYER_ENTERING_WORLD")
    local writes = #ctx.writes
    ctx.env.C_CVar.SetCVar("nameplateSimplifiedTypes", "3")
    equal(ctx.cvars.nameplateSimplifiedTypes, "0")
    equal(#ctx.writes, writes + 2, "one external write and one corrective write")
    writes = #ctx.writes
    ctx:tick()
    ctx:emit("CVAR_UPDATE", "nameplateSimplifiedTypes", "0")
    equal(#ctx.writes, writes)
    ctx:command("off")
    equal(ctx.cvars.nameplateSimplifiedTypes, "15", "keep the original selection")
    ctx.env.C_CVar.SetCVar("nameplateSimplifiedTypes", "2")
    equal(ctx.cvars.nameplateSimplifiedTypes, "2", "disabled addon does not enforce None")
end)

test("simplification restoration survives reload and profile switches", function()
    local first = Context()
    first.cvars.nameplateSimplifiedTypes = "13"
    first:emit("PLAYER_ENTERING_WORLD")
    first.addon.SetProfile("global")
    local reloaded = Context(first)
    reloaded:emit("PLAYER_ENTERING_WORLD")
    equal(reloaded.cvars.nameplateSimplifiedTypes, "0")
    reloaded.addon.SetProfile("character")
    reloaded:command("off")
    equal(reloaded.cvars.nameplateSimplifiedTypes, "13")
    reloaded:command("on")
    equal(reloaded.cvars.nameplateSimplifiedTypes, "0")
    reloaded:command("off")
    equal(reloaded.cvars.nameplateSimplifiedTypes, "13")
end)

test("simplification setup, external changes and restoration defer protected combat writes", function()
    local ctx = Context()
    ctx.cvars.nameplateSimplifiedTypes = "7"
    ctx.combat = true
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(#ctx.writes, 0)
    equal(ctx.addon.GetHealthState(), "combat")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateSimplifiedTypes, "0")
    ctx.combat = true
    local writes = #ctx.writes
    ctx.cvars.nameplateSimplifiedTypes = "15"
    ctx:emit("CVAR_UPDATE", "NAMEPLATESIMPLIFIEDTYPES", "15")
    equal(#ctx.writes, writes)
    equal(ctx.addon.GetHealthState(), "combat")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateSimplifiedTypes, "0")
    ctx.combat = true
    ctx:command("off")
    equal(ctx.cvars.nameplateSimplifiedTypes, "0")
    equal(ctx.addon.GetHealthState(), "combat")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateSimplifiedTypes, "7")
end)

test("failed simplification setup is diagnosed, retried and restored", function()
    local ctx = Context(nil, { locale = "frFR" })
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx.cvars.nameplateSimplifiedTypes = "15"
    ctx.failWrite = true
    ctx:emit("CVAR_UPDATE", "nameplateSimplifiedTypes", "15")
    equal(ctx.addon.GetHealthState(), "error")
    assert(ctx.addon.GetHealthSummary():find(ctx.addon.L.SETTING_SIMPLIFICATION, 1, true))
    ctx.failWrite = false
    ctx.addon.Repair()
    equal(ctx.cvars.nameplateSimplifiedTypes, "0")
    equal(ctx.addon.GetHealthState(), "ready")
    ctx:command("off")
    equal(ctx.cvars.nameplateSimplifiedTypes, "15")
end)

test("missing simplification setting is reported without an invalid write", function()
    local ctx = Context()
    ctx.cvars.nameplateSimplifiedTypes = nil
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(ctx.addon.GetHealthState(), "unavailable")
    for _, name in ipairs(ctx.writes) do assert(name ~= "nameplateSimplifiedTypes") end
    ctx.cvars.nameplateSimplifiedTypes = "4"
    ctx:emit("CVAR_UPDATE", "nameplateSimplifiedTypes", "4")
    equal(ctx.cvars.nameplateSimplifiedTypes, "0")
    equal(ctx.addon.GetHealthState(), "ready")
end)

test("manual CVar edits are respected on off", function()
    local ctx = Context()
    ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = "2"
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = "1"
    ctx:command("off")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
end)

test("activation during combat defers CVar writes", function()
    local ctx = Context()
    ctx:command("off")
    ctx.combat = true
    ctx:command("on")
    equal(#ctx.writes, 0)
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "1")
end)

test("deactivation during combat restores frames now and CVars later", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx.combat = true
    ctx:command("off")
    equal(BarVisible(frame), 1)
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "1")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "0")
end)

test("failed CVar writes are diagnosed and can be retried", function()
    local ctx = Context()
    ctx.failWrite = true
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx:command("status")
    assert(#ctx.messages > 0)
    ctx.failWrite = false
    ctx:command("on")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "1")
    ctx:command("off")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "0")
end)

test("disabled state survives reload", function()
    local first = Context()
    first:command("off")
    local reloaded = Context(first)
    local _, frame = reloaded:unit("nameplate1")
    reloaded:emit("PLAYER_ENTERING_WORLD")
    equal(frame.changes, 0)
    equal(#reloaded.writes, 0)
end)

test("debug output tolerates secret target values", function()
    local ctx = Context()
    ctx:unit("target", { combat = SECRET, raid = API_ERROR })
    ctx:command("debug")
    assert(ctx.messages[1]:find("unavailable", 1, true))
end)

test("Blizzard refresh while filtered is reconciled without hiding the name", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 0)
    ctx:nativeRefresh(frame)
    frame.HealthBarsContainer.alpha = 1 -- Simulate an engine visual reset.
    equal(BarVisible(frame), 1)
    ctx:tick()
    equal(BarVisible(frame), 0)
    equal(frame.name.shown, true)
    equal(frame.alpha, 1)
end)

test("a released frame is restored without layout against a cleared unit", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    frame.unit = nil
    frame.UpdateAnchors = function() error("released-frame layout") end
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(BarVisible(frame), 1)
    equal(frame.PlayerLevelDiffFrame.alpha, 0.8)
end)

test("visual filter does not depend on the unsafe component name-only helper", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    frame.AurasFrame.SetShowOnlyName = nil
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 0)
    equal(frame.name.shown, true)
    equal(frame.alpha, 1)
end)

test("regression: native frame state is read-only and native health helpers are never called", function()
    local ctx = Context()
    local unit, native, plate = ctx:unit("nameplate1")
    local proxy = setmetatable({}, {
        __index = native,
        __newindex = function(_, key) error("tainting native field: " .. key) end,
    })
    plate.UnitFrame = proxy
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(proxy), 0)
    equal(native.showOnlyName, false)
    equal(native.HealthBarsContainer.healthBar.showOnlyName, false)
    equal(native.nativeHealthValue, SECRET)
    equal(native.name.shown, true)
    unit.party = true
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(BarVisible(proxy), 1)
    equal(native.showOnlyName, false)
    equal(#ctx.messages, 0)
end)

test("off restores a pre-existing global name-only preference", function()
    local ctx = Context()
    ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = "1"
    ctx:emit("PLAYER_ENTERING_WORLD")
    local _, frame = ctx:unit("nameplate1", { party = true })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 1)
    ctx:command("off")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
    equal(BarVisible(frame), 0)
    equal(frame.name.shown, true)
end)

test("a failed visual operation restores the bar and is not retried every tick", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    local calls = 0
    function frame.decoration:SetAlpha(alpha)
        if alpha == 0 then
            calls = calls + 1
            error("simulated unsupported visual operation")
        end
        self.alpha = alpha
    end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    for _ = 1, 10 do ctx:tick() end
    equal(calls, 1)
    equal(BarVisible(frame), 1)
    equal(frame.name.shown, true)
    equal(#ctx.messages, 1)
    assert(ctx.messages[1]:find("simulated unsupported visual operation", 1, true))
end)

test("class colour applies only to a filtered name and restores with group or combat", function()
    local ctx = Context()
    local unit, frame = ctx:unit("nameplate1", { class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 0)
    equal(frame.name.vertexColor[1], 0.25)
    equal(frame.name.vertexColor[2], 0.78)
    unit.party = true
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(BarVisible(frame), 1)
    equal(frame.name.vertexColor[1], 0)
    equal(frame.name.vertexColor[2], 1)
    unit.party = false
    ctx:tick()
    equal(frame.name.vertexColor[1], 0.25)
    unit.combat = true
    ctx:tick()
    equal(BarVisible(frame), 1)
    equal(frame.name.vertexColor[1], 0)
end)

test("class colour preserves vertex alpha and off restores the original colour", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1", { class = "MAGE" })
    frame.name.vertexColor = { 0.1, 0.9, 0.2, 0.6 }
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name.vertexColor[4], 0.6)
    ctx:command("off")
    equal(frame.name.vertexColor[1], 0.1)
    equal(frame.name.vertexColor[2], 0.9)
    equal(frame.name.vertexColor[4], 0.6)
end)

test("unknown or secret class never indexes the colour table or recolours the name", function()
    for _, class in ipairs({ SECRET, API_ERROR, false, "UNKNOWN" }) do
        local ctx = Context()
        local _, frame = ctx:unit("nameplate1", { class = class })
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(BarVisible(frame), 0)
        equal(frame.name.vertexColor[1], 0)
        equal(frame.name.vertexColor[2], 1)
    end
end)

test("native colour changes while filtered are preserved on restoration", function()
    local ctx = Context()
    local unit, frame = ctx:unit("nameplate1", { class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    frame.name:SetVertexColor(0.1, 0.7, 0.1, 1)
    ctx:tick()
    equal(frame.name.vertexColor[1], 0.25)
    unit.party = true
    ctx:tick()
    equal(frame.name.vertexColor[1], 0.1)
    equal(frame.name.vertexColor[2], 0.7)
end)

test("the global class-colour setting is held off and its original survives reload", function()
    local first = Context()
    first.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames = "1"
    first:emit("PLAYER_ENTERING_WORLD")
    equal(first.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "0")
    local reloaded = Context(first)
    reloaded:emit("PLAYER_ENTERING_WORLD")
    reloaded:command("off")
    equal(reloaded.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "1")
end)

test("colors off disables only recolouring, keeping the filter active", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1", { class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:command("colors off")
    equal(BarVisible(frame), 0)
    equal(frame.name.vertexColor[1], 0)
    ctx:command("colors on")
    equal(frame.name.vertexColor[1], 0.25)
    equal(BarVisible(frame), 0)
end)

test("frame reuse for an enemy restores the name colour", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1", { class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(frame.name.vertexColor[1], 0)
    ctx:unit("nameplate2", { friendly = false }, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(frame.name.vertexColor[1], 0)
    equal(BarVisible(frame), 1)
end)

test("only the public command is registered", function()
    local ctx = Context()
    equal(ctx.env.SLASH_SMARTFRIENDLYNAMEPLATES1, "/sfn")
    equal(ctx.env.SLASH_SMARTFRIENDLYNAMEPLATES2, nil)
    equal(ctx.env.SLASH_SMARTFRIENDLYNAMEPLATES3, nil)
end)

test("mouseover colour refresh is corrected synchronously without a polling tick", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1", { class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    for _ = 1, 3 do
        ctx:nativeNameUpdate(frame)
        equal(frame.name.vertexColor[1], 0.25)
        equal(frame.name.vertexColor[2], 0.78)
        equal(BarVisible(frame), 0)
    end
    equal(#ctx.messages, 0)
    equal(ctx.env.CompactUnitFrame_UpdateName, ctx.nativeNameUpdater)
end)

test("hovering an NPC does not recolour it or flash other filtered player names", function()
    local ctx = Context()
    local _, player = ctx:unit("nameplate1", { class = "MAGE" })
    local _, npc = ctx:unit("nameplate2", { player = false, class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    ctx:nativeNameUpdate(npc)
    ctx:nativeNameUpdate(player)
    equal(npc.name.vertexColor[1], 1)
    equal(npc.name.vertexColor[2], 1)
    equal(player.name.vertexColor[1], 0.25)
    equal(npc.changes, 0)
end)

test("post-hook leaves full bars alone and stops after disabling colours or filter", function()
    local ctx = Context()
    local _, player = ctx:unit("nameplate1", { class = "MAGE" })
    local _, party = ctx:unit("nameplate2", { class = "MAGE", party = true })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    ctx:nativeNameUpdate(party)
    equal(party.name.vertexColor[1], 1)
    ctx:command("colors off")
    ctx:nativeNameUpdate(player)
    equal(player.name.vertexColor[1], 1)
    ctx:command("colors on")
    ctx:command("off")
    ctx:nativeNameUpdate(player)
    equal(player.name.vertexColor[1], 1)
end)

test("post-hook rechecks live identity when a pooled frame becomes an NPC", function()
    local ctx = Context()
    local unit, frame = ctx:unit("nameplate1", { class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    unit.player = false
    ctx:nativeNameUpdate(frame)
    equal(frame.name.vertexColor[1], 1)
    equal(frame.name.vertexColor[2], 1)
end)

test("post-hook tolerates secret class data and never writes native frame state", function()
    local ctx = Context()
    local unit, frame, plate = ctx:unit("nameplate1", { class = "MAGE" })
    local proxy = setmetatable({}, {
        __index = frame,
        __newindex = function(_, key) error("tainting native field: " .. key) end,
    })
    plate.UnitFrame = proxy
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:nativeNameUpdate(proxy)
    equal(frame.name.vertexColor[1], 0.25)
    unit.class = SECRET
    ctx:nativeNameUpdate(proxy)
    equal(frame.name.vertexColor[1], 1)
    equal(frame.showOnlyName, false)
    equal(frame.nativeHealthValue, SECRET)
    equal(#ctx.messages, 0)
end)

test("late-loaded native updater installs one hook and preserves existing settings", function()
    local ctx = Context(nil, { lateNameUpdater = true })
    equal(#ctx.nameHooks, 0)
    ctx:command("colors off")
    ctx.env.CompactUnitFrame_UpdateName = ctx.nativeNameUpdater
    ctx:emit("ADDON_LOADED", "Blizzard_UnitFrame")
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(#ctx.nameHooks, 1)
    equal(ctx.env.SmartFriendlyNameplatesDB.classColorsOnly, false)
end)

test("post-hook does not inspect untracked forbidden frames", function()
    local ctx = Context()
    equal(#ctx.nameHooks, 1)
    local forbidden = setmetatable({}, { __index = function() error("forbidden frame inspected") end })
    ctx.nameHooks[1](forbidden)
end)

local FILTER = "Enable friendly nameplate filtering"
local COLOURS = "Use class colours for names without health bars"
local GROUP = "Show health bars for group members"
local COMBAT = "Show health bars for units in combat"
local MINIONS = "Apply filtering to friendly player minions"
local TARGET = "Show health bar for current target"
local GUILD = "Show guild below name-only players"

test("options register once as native pages under Add-ons without applying game settings", function()
    local ctx = Context()
    local L = ctx.addon.L
    equal(#ctx.categories, 1)
    equal(ctx.categories[1].name, "Smart Friendly Nameplates")
    equal(ctx.env.SettingsPanel.shown, false)
    local pages = {}
    for index, category in ipairs(ctx.allCategories) do
        pages[index] = category.name
        equal(category.parent, index > 1 and ctx.categories[1] or nil, category.name .. " parent")
    end
    equal(table.concat(pages, " | "), table.concat({ "Smart Friendly Nameplates", L.UI_PAGE_PLAYERS,
        L.UI_SECTION_NPCS, L.UI_PAGE_APPEARANCE, L.UI_PAGE_ADVANCED }, " | "))
    -- Subtitle sources sit with their unit type; Appearance styles them.
    equal(ctx:widget(L.UI_GUILD).category.name, L.UI_PAGE_PLAYERS)
    equal(ctx:widget(L.UI_MINION_TITLE).category.name, L.UI_PAGE_PLAYERS)
    equal(ctx:widget(L.UI_NPC_TITLE).category.name, L.UI_SECTION_NPCS)
    equal(ctx:widget(L.UI_SUBTITLE_BRACKETS).category.name, L.UI_PAGE_APPEARANCE)
    equal(ctx:widget(FILTER):GetChecked(), true)
    equal(ctx:widget(COLOURS):GetChecked(), true)
    equal(#ctx.writes, 0)
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(#ctx.categories, 1)
    equal(#ctx.allCategories, 5)
end)

test("filter checkbox uses the same restoration path as slash commands", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    local _, frame = ctx:unit("nameplate1", { class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:click(FILTER)
    equal(ctx.env.SmartFriendlyNameplatesDB.enabled, false)
    equal(BarVisible(frame), 1)
    equal(frame.name.vertexColor[1], 0)
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "0")
    ctx:click(FILTER)
    equal(BarVisible(frame), 0)
    equal(frame.name.vertexColor[1], 0.25)
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "1")
end)

test("colour checkbox changes live names and preserves filtering", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    local _, frame = ctx:unit("nameplate1", { class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:click(COLOURS)
    equal(ctx.env.SmartFriendlyNameplatesDB.classColorsOnly, false)
    equal(BarVisible(frame), 0)
    equal(frame.name.vertexColor[1], 0)
    ctx:click(COLOURS)
    equal(frame.name.vertexColor[1], 0.25)
    equal(ctx:widget(FILTER):GetChecked(), true)
end)

test("slash commands keep an open panel in sync and panel refresh does not write CVars", function()
    local ctx = Context()
    ctx:command("options")
    ctx:command("off")
    ctx:command("colors off")
    equal(ctx:widget(FILTER):GetChecked(), false)
    equal(ctx:widget(COLOURS):GetChecked(), false)
    local writes = #ctx.writes
    ctx.addon.RefreshOptions()
    ctx:flush()
    equal(#ctx.writes, writes)
    ctx:command("on")
    equal(ctx:widget(FILTER):GetChecked(), true)
    -- Each change notifies its control once: neither a refresh nor the
    -- control's own click replays the value (and its click sound).
    local filter = ctx:widget(FILTER)
    local notifications = filter.notifications
    ctx.addon.RefreshOptions()
    ctx:flush()
    equal(filter.notifications, notifications)
    ctx:click(FILTER)
    ctx:flush()
    equal(filter.notifications, notifications + 1)
    equal(filter:GetChecked(), false)
end)

test("panel changes survive reload and a colour preference is editable while disabled", function()
    local first = Context()
    first:click(FILTER)
    first:click(COLOURS)
    local reloaded = Context(first)
    equal(reloaded:widget(FILTER):GetChecked(), false)
    equal(reloaded:widget(COLOURS):GetChecked(), false)
    reloaded:click(COLOURS)
    equal(reloaded.env.SmartFriendlyNameplatesDB.enabled, false)
    equal(reloaded.env.SmartFriendlyNameplatesDB.classColorsOnly, true)
    equal(#reloaded.writes, 0)
end)

test("panel toggles in combat defer CVars and refresh their pending message after combat", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local writes = #ctx.writes
    ctx.combat = true
    ctx:click(FILTER)
    equal(BarVisible(frame), 1)
    equal(#ctx.writes, writes)
    equal(ctx.addon.GetHealthState(), "combat")
    assert(ctx:hasText(ctx.addon.L.HEALTH_COMBAT))
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "0")
    equal(ctx.addon.GetHealthState(), "disabled")
    assert(ctx:hasText(ctx.addon.L.HEALTH_DISABLED))
    equal(ctx:hasText(ctx.addon.L.HEALTH_COMBAT), false)
    ctx.combat = true
    ctx:click(FILTER)
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "0")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "1")
    equal(ctx.addon.GetHealthState(), "ready")
    assert(ctx:hasText(ctx.addon.L.HEALTH_READY))
end)

test("default actions restore both preferences and diagnostic buttons print in chat", function()
    local ctx = Context()
    ctx:command("off")
    ctx:command("colors off")
    ctx:click("Restore defaults")
    equal(ctx:widget(FILTER):GetChecked(), true)
    equal(ctx:widget(COLOURS):GetChecked(), true)
    ctx:command("off")
    ctx:command("colors off")
    -- The native Defaults button resets only the displayed page.
    ctx:defaults("Smart Friendly Nameplates")
    equal(ctx.env.SmartFriendlyNameplatesDB.enabled, true)
    equal(ctx.env.SmartFriendlyNameplatesDB.classColorsOnly, false)
    ctx:defaults(ctx.addon.L.UI_PAGE_APPEARANCE)
    equal(ctx.env.SmartFriendlyNameplatesDB.classColorsOnly, true)
    equal(ctx:widget(FILTER):GetChecked(), true)
    equal(ctx:widget(COLOURS):GetChecked(), true)
    local messages = #ctx.messages
    ctx:click("Print status")
    assert(#ctx.messages > messages)
    ctx:unit("target")
    ctx:click("Inspect target")
    assert(ctx.messages[#ctx.messages - 1]:find("Target display:", 1, true))
    assert(ctx.messages[#ctx.messages]:find("Reason:", 1, true))
end)

test("bare sfn and options open the registered category; combat prevents opening", function()
    local ctx = Context()
    ctx:command("")
    equal(ctx.openedCategory, 42)
    ctx.openedCategory = nil
    ctx:command("options")
    equal(ctx.openedCategory, 42)
    ctx.openedCategory = nil
    ctx.combat = true
    ctx:command("")
    equal(ctx.openedCategory, nil)
    assert(ctx.messages[#ctx.messages]:find("after leaving combat", 1, true))
end)

test("late settings registration retries without interrupting the filter", function()
    local ctx = Context(nil, { lateSettings = true })
    equal(#ctx.categories, 0)
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 0)
    ctx:command("options")
    assert(ctx.messages[#ctx.messages]:find("Options > Add-ons", 1, true))
    ctx.env.Settings = ctx.settings
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(#ctx.categories, 0, "waits for the whole native settings API")
    ctx.env.CreateSettingsListSectionHeaderInitializer = ctx.headerInitializer
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(#ctx.categories, 1)
end)

test("group and combat switches are independent across membership/combat combinations", function()
    for groupRule = 0, 1 do
        for combatRule = 0, 1 do
            local ctx = Context()
            if groupRule == 0 then ctx:click(GROUP) end
            if combatRule == 0 then ctx:click(COMBAT) end
            for party = 0, 1 do
                for raid = 0, 1 do
                    for combat = 0, 1 do
                        local _, frame = ctx:unit("nameplate1", {
                            party = party == 1, raid = raid == 1 and 2 or false, combat = combat == 1,
                        })
                        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
                        local visible = (groupRule == 1 and (party == 1 or raid == 1))
                            or (combatRule == 1 and combat == 1)
                        equal(BarVisible(frame), visible and 1 or 0)
                        ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
                    end
                end
            end
        end
    end
end)

test("disabled criteria do not consult restricted group, combat or health APIs", function()
    local ctx = Context()
    ctx:click(GROUP)
    ctx:click(COMBAT)
    local calls = 0
    local function Disallowed() calls = calls + 1; error("disabled rule consulted") end
    ctx.env.UnitInParty, ctx.env.UnitInRaid, ctx.env.UnitAffectingCombat = Disallowed, Disallowed, Disallowed
    local _, frame = ctx:unit("nameplate1", { health = SECRET, maxHealth = API_ERROR })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:tick()
    equal(BarVisible(frame), 0)
    equal(calls, 0)
    equal(ctx.healthReads, 0)
    ctx:click(FILTER)
    equal(BarVisible(frame), 1)
end)

test("minion option filters pets/guardians/totems only and preserves their native name colours", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    local _, minion = ctx:unit("nameplate1", { player = false, minion = true, class = "MAGE" })
    local _, npc = ctx:unit("nameplate2", { player = false })
    local _, enemy = ctx:unit("nameplate3", { player = false, minion = true, friendly = false })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate3")
    equal(minion.changes, 0)
    equal(ctx.cvars.nameplateShowFriendlyPlayerMinions, "0")
    ctx:click(MINIONS)
    equal(ctx.cvars.nameplateShowFriendlyPlayerMinions, "1")
    equal(BarVisible(minion), 0)
    equal(minion.name.vertexColor[1], 0)
    equal(npc.changes, 0)
    equal(enemy.changes, 0)
    ctx:nativeNameUpdate(minion)
    equal(minion.name.vertexColor[1], 1)
    ctx:click(MINIONS)
    equal(BarVisible(minion), 1)
    equal(ctx.cvars.nameplateShowFriendlyPlayerMinions, "0")
    equal(ctx.cvars.nameplateShowFriendlyNpcs, "0")
end)

test("minions use pet group membership and their own combat", function()
    local ctx = Context()
    ctx:click(MINIONS)
    local unit, frame = ctx:unit("nameplate1", { player = false, minion = true, petParty = true })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 1)
    ctx:click(GROUP)
    equal(BarVisible(frame), 0)
    unit.combat = true
    ctx:tick()
    equal(BarVisible(frame), 1)
    ctx:click(COMBAT)
    equal(BarVisible(frame), 0)
    ctx:click(GROUP)
    unit.petParty, unit.petRaid = false, true
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(BarVisible(frame), 1)
end)

test("guardian/totem membership checks group owners and safely handles restricted ownership", function()
    for _, inRaid in ipairs({ false, true }) do
        local ctx = Context()
        ctx:click(MINIONS)
        ctx.groupMembers, ctx.inRaid = 2, inRaid
        local unit, frame = ctx:unit("nameplate1", {
            player = false, minion = true, owner = inRaid and "raid2" or "party1",
        })
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(BarVisible(frame), 1)
        unit.owner = "somebodyElse"
        ctx:emit("GROUP_ROSTER_UPDATE")
        equal(BarVisible(frame), 0)
        unit.owner = SECRET
        ctx:tick()
        equal(BarVisible(frame), 1)
        unit.owner = API_ERROR
        ctx:tick()
        equal(BarVisible(frame), 1)
        ctx:click(GROUP)
        equal(BarVisible(frame), 0)
    end
end)

test("uncertain minion identity leaves NPCs untouched", function()
    for _, value in ipairs({ SECRET, API_ERROR, false }) do
        local ctx = Context()
        ctx:click(MINIONS)
        local _, frame = ctx:unit("nameplate1", { player = false, minion = value })
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(frame.changes, 0)
    end
end)

test("supported options and diagnostics never query protected health APIs", function()
    local ctx = Context()
    ctx:click(MINIONS)
    local _, player = ctx:unit("nameplate1", { class = "MAGE", health = SECRET })
    local _, minion = ctx:unit("nameplate2", { player = false, minion = true, health = SECRET })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    ctx:tick()
    ctx:nativeNameUpdate(player)
    ctx:nativeNameUpdate(minion)
    ctx:unit("target", { health = SECRET })
    ctx:command("debug")
    ctx:command("status")
    ctx:click("Restore defaults")
    equal(ctx.healthReads, 0)
end)

test("minion CVar ownership survives reload and respects manual changes", function()
    local first = Context()
    first:click(MINIONS)
    local reload = Context(first)
    reload:emit("PLAYER_ENTERING_WORLD")
    equal(reload.cvars.nameplateShowFriendlyPlayerMinions, "1")
    reload:command("off")
    equal(reload.cvars.nameplateShowFriendlyPlayerMinions, "0")
    reload:command("on")
    reload.cvars.nameplateShowFriendlyPlayerMinions = "2"
    reload:click(MINIONS)
    equal(reload.cvars.nameplateShowFriendlyPlayerMinions, "2")
end)

test("minion activation and deactivation in combat defer only game-setting writes", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    local _, frame = ctx:unit("nameplate1", { player = false, minion = true })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx.combat = true
    local writes = #ctx.writes
    ctx:click(MINIONS)
    equal(BarVisible(frame), 0)
    equal(#ctx.writes, writes)
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowFriendlyPlayerMinions, "1")
    ctx.combat = true
    ctx:click(MINIONS)
    equal(BarVisible(frame), 1)
    equal(ctx.cvars.nameplateShowFriendlyPlayerMinions, "1")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowFriendlyPlayerMinions, "0")
end)

test("new preferences persist and defaults preserve the original behaviour", function()
    local first = Context()
    first:click(GROUP)
    first:click(COMBAT)
    first:click(MINIONS)
    local reload = Context(first)
    equal(reload:widget(GROUP):GetChecked(), false)
    equal(reload:widget(COMBAT):GetChecked(), false)
    equal(reload:widget(MINIONS):GetChecked(), true)
    reload:click("Restore defaults")
    equal(reload:widget(GROUP):GetChecked(), true)
    equal(reload:widget(COMBAT):GetChecked(), true)
    equal(reload:widget(MINIONS):GetChecked(), false)
    equal(reload:widget(FILTER):GetChecked(), true)
end)

test("old saved preferences survive migration and new defaults are filled in", function()
    local previous = { env = { SmartFriendlyNameplatesDB = { enabled = false, classColorsOnly = false } } }
    local ctx = Context(previous)
    equal(ctx:widget(FILTER):GetChecked(), false)
    equal(ctx:widget(COLOURS):GetChecked(), false)
    equal(ctx:widget(GROUP):GetChecked(), true)
    equal(ctx:widget(COMBAT):GetChecked(), true)
    equal(ctx:widget(MINIONS):GetChecked(), false)
end)

test("current target shows its bar immediately and previous target returns to name-only", function()
    local ctx = Context()
    ctx:click(TARGET)
    ctx:click(GUILD)
    local _, first = ctx:unit("nameplate1", { class = "MAGE", guild = "First Guild" })
    local _, second = ctx:unit("nameplate2", { guild = "Second Guild" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    ctx.target = "nameplate1"
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(BarVisible(first), 1)
    equal(first.name.vertexColor[1], 0)
    equal(first.extraRegions[1].shown, false)
    equal(BarVisible(second), 0)
    ctx.target = "nameplate2"
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(BarVisible(first), 0)
    equal(first.extraRegions[1].shown, true)
    equal(BarVisible(second), 1)
    ctx.target = nil
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(BarVisible(second), 0)
    ctx.target = "nameplate1"
    ctx:click(TARGET)
    equal(BarVisible(first), 0)
end)

test("target condition respects minion scope, NPC exclusion and unavailable comparisons", function()
    local ctx = Context()
    ctx:click(TARGET)
    ctx:click(MINIONS)
    local unit, pet = ctx:unit("nameplate1", { player = false, minion = true })
    local _, npc = ctx:unit("nameplate2", { player = false })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(BarVisible(pet), 0)
    ctx.target = "nameplate1"
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(BarVisible(pet), 1)
    equal(npc.changes, 0)
    ctx.target = nil
    for _, unknown in ipairs({ SECRET, API_ERROR }) do
        unit.target = unknown
        ctx:tick()
        equal(BarVisible(pet), 1)
    end
    ctx:click(TARGET)
    equal(BarVisible(pet), 0)
end)

test("guild labels follow centered names regardless of native justification", function()
    for _, justify in ipairs({ "LEFT", "RIGHT" }) do
        local ctx = Context()
        ctx:click(GUILD)
        local _, frame = ctx:unit("nameplate1", { guild = "Example" })
        frame.name.justification = justify
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(frame.name:GetJustifyH(), "CENTER")
        equal(frame.extraRegions[1].point[1], "TOP")
        equal(frame.extraRegions[1].point[3], "BOTTOM")
        ctx:command("off")
        equal(frame.name:GetJustifyH(), justify)
    end
end)

test("guild labels appear only in name-only mode and are not faded on later updates", function()
    local ctx = Context()
    local unit, frame = ctx:unit("nameplate1", { guild = "Example Guild" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(#frame.extraRegions, 0)
    equal(ctx.guildReads, 0)
    ctx:click(GUILD)
    local label = frame.extraRegions[1]
    equal(label.text, "<Example Guild>")
    equal(label.shown, true)
    equal(label.point[2], frame.name)
    for _ = 1, 3 do ctx:tick(); ctx:nativeNameUpdate(frame) end
    equal(label.alpha, 1)
    equal(label.shown, true)
    equal(#frame.extraRegions, 1)
    unit.party = true
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(label.text, "")
    equal(label.shown, false)
    unit.party = false
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(label.shown, true)
    ctx:click(GUILD)
    equal(label.text, "")
    equal(label.shown, false)
end)

test("late guild data and guild changes refresh without leaving stale text", function()
    local ctx = Context()
    ctx:click(GUILD)
    local unit, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(#frame.extraRegions, 0)
    unit.guild = "First"
    ctx:emit("UNIT_NAME_UPDATE", "nameplate1")
    local label = frame.extraRegions[1]
    equal(label.text, "<First>")
    unit.guild = "Second"
    ctx:emit("PLAYER_GUILD_UPDATE")
    equal(label.text, "<Second>")
    for _, unknown in ipairs({ SECRET, API_ERROR, false, "" }) do
        unit.guild = unknown
        ctx:tick()
        equal(label.text, "")
        equal(label.shown, false)
    end
end)

test("guild label follows native name visibility instead of appearing alone", function()
    local ctx = Context()
    ctx:click(GUILD)
    local _, frame = ctx:unit("nameplate1", { guild = "Example" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local label = frame.extraRegions[1]
    equal(label.shown, true)
    frame.name.shown = false
    ctx:nativeNameUpdate(frame)
    equal(label.shown, false)
    frame.name.shown = true
    ctx:nativeNameUpdate(frame)
    equal(label.shown, true)
    frame.name.IsShown = function() return SECRET end
    ctx:tick()
    equal(label.shown, false)
end)

test("guild lookup excludes minions, NPCs, enemies and forbidden frames", function()
    local ctx = Context()
    ctx:click(GUILD)
    ctx:click(MINIONS)
    for _, properties in ipairs({ { player = false, minion = true }, { player = false }, { friendly = false } }) do
        local _, frame = ctx:unit("nameplate1", properties)
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(#frame.extraRegions, 0)
    end
    ctx:unit("nameplate2")
    ctx:emit("FORBIDDEN_NAME_PLATE_UNIT_ADDED", "nameplate2")
    ctx:tick()
    equal(ctx.guildReads, 0)
end)

test("pool reuse clears the old guild before another player or NPC", function()
    local ctx = Context()
    ctx:click(GUILD)
    local _, frame = ctx:unit("nameplate1", { guild = "Previous" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local label = frame.extraRegions[1]
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(label.text, "")
    equal(label.shown, false)
    ctx:unit("nameplate2", { player = false }, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(label.text, "")
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate2")
    ctx:unit("nameplate3", { guild = "New" }, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate3")
    equal(label.text, "<New>")
end)

test("removed width setting stays removed and unreadable explicit width is untouched", function()
    local previous = { env = { SmartFriendlyNameplatesDB = {
        enabled = true, nameWidthPercent = 500, showGuild = true, showTarget = true,
    } } }
    local ctx = Context(previous)
    equal(ctx.env.SmartFriendlyNameplatesDB.nameWidthPercent, nil)
    equal(ctx:widget(GUILD):GetChecked(), true)
    equal(ctx:widget(TARGET):GetChecked(), true)
    ctx.addon.SetOption("nameWidthPercent", 500)
    equal(ctx.env.SmartFriendlyNameplatesDB.nameWidthPercent, nil)
    for _, widget in ipairs(ctx.widgets) do
        assert(widget.kind ~= "Slider" or widget.minimum ~= 100 or widget.maximum ~= 500,
            "retired name-width slider still exists")
    end
    local _, frame = ctx:unit("nameplate1", { guild = "Example" })
    local function Untouched() error("native name geometry must not be accessed") end
    frame.name.GetWidth, frame.name.SetWidth = Untouched, Untouched
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:tick()
    ctx:nativeNameUpdate(frame)
    equal(BarVisible(frame), 0)
    equal(frame.extraRegions[1].text, "<Example>")
    ctx:command("off")
    equal(BarVisible(frame), 1)
    equal(frame.extraRegions[1].shown, false)
end)

test("guild and target preferences survive reload and restore defaults", function()
    local first = Context()
    first:click(GUILD)
    first:click(TARGET)
    local reload = Context(first)
    equal(reload:widget(GUILD):GetChecked(), true)
    equal(reload:widget(TARGET):GetChecked(), true)
    reload:click("Restore defaults")
    equal(reload:widget(GUILD):GetChecked(), false)
    equal(reload:widget(TARGET):GetChecked(), false)
end)

test("name visuals do not write native frame state or call health/layout helpers", function()
    local ctx = Context()
    ctx:click(GUILD)
    local _, frame, plate = ctx:unit("nameplate1", { guild = "Example", class = "MAGE" })
    local proxy = setmetatable({}, {
        __index = frame,
        __newindex = function(_, key) error("tainting native field: " .. key) end,
    })
    plate.UnitFrame = proxy
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:nativeNameUpdate(proxy)
    equal(frame.extraRegions[1].text, "<Example>")
    ctx:command("off")
    equal(frame.extraRegions[1].shown, false)
    equal(frame.showOnlyName, false)
    equal(ctx.healthReads, 0)
    equal(#ctx.messages, 1) -- The command acknowledgement only.
end)

test("French client localizes the panel and retains stable setting keys and commands", function()
    local ctx = Context(nil, { locale = "frFR" })
    local L = ctx.addon.L
    equal(L.UI_ENABLE, "Activer le filtre des barres d’info amicales")
    equal(ctx:widget(L.UI_ENABLE):GetChecked(), true)
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:click(L.UI_ENABLE)
    equal(ctx.env.SmartFriendlyNameplatesDB.enabled, false)
    equal(BarVisible(frame), 1)
    ctx:command("on")
    equal(ctx.env.SmartFriendlyNameplatesDB.enabled, true)
    equal(BarVisible(frame), 0)
    ctx:click(L.UI_COLORS)
    equal(ctx.env.SmartFriendlyNameplatesDB.classColorsOnly, false)
    ctx:command("colors on")
    equal(ctx.env.SmartFriendlyNameplatesDB.classColorsOnly, true)
    equal(ctx.messages[#ctx.messages], "|cff66ccffSmart Friendly Nameplates:|r " .. L.CMD_COLORS_ON)
    ctx:command("help")
    assert(ctx.messages[#ctx.messages]:find(L.CMD_HELP, 1, true))
    equal(ctx.env.SLASH_SMARTFRIENDLYNAMEPLATES1, "/sfn")
end)

test("French status, target diagnostics and combat deferral use localized text", function()
    local ctx = Context(nil, { locale = "frFR" })
    local L = ctx.addon.L
    ctx:emit("PLAYER_ENTERING_WORLD") -- establish settings that actually need restoring
    ctx:unit("target", { combat = SECRET })
    ctx:command("debug")
    assert(ctx.messages[1]:find("Cible : joueur=oui", 1, true))
    assert(ctx.messages[1]:find("son combat=indisponible", 1, true))
    ctx.combat = true
    ctx:command("off")
    assert(ctx:hasText(L.HEALTH_COMBAT))
    equal(ctx.messages[#ctx.messages], "|cff66ccffSmart Friendly Nameplates:|r " .. L.CMD_PENDING)
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    assert(ctx:hasText(L.HEALTH_DISABLED))
    ctx:command("status")
    assert(ctx.messages[#ctx.messages]:find(L.UI_RESTRICTIONS, 1, true))
end)

test("unsupported locales and missing translation keys fall back to English", function()
    local unknown = Context(nil, { locale = "xxXX" })
    equal(unknown.addon.L.UI_ENABLE, FILTER)
    equal(unknown:widget(FILTER):GetChecked(), true)
    local british = Context(nil, { locale = "enGB" })
    equal(british.addon.L.UI_ENABLE, FILTER)
    local french = Context(nil, { locale = "frFR" })
    french.addon.L.UI_ENABLE = nil
    equal(french.addon.L.UI_ENABLE, FILTER)
end)

test("French warnings and protected-error labels are localized", function()
    local ctx = Context(nil, { locale = "frFR" })
    ctx.failWrite = true
    ctx:emit("PLAYER_ENTERING_WORLD")
    assert(ctx.messages[1]:find("Impossible de modifier nameplateShowFriendlyPlayers", 1, true))
    local _, frame = ctx:unit("nameplate1")
    frame.decoration.SetAlpha = function(self, alpha)
        if alpha == 0 then error(SECRET) end
        self.alpha = alpha
    end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert(ctx.messages[#ctx.messages]:find("Filtre suspendu pour cette barre d’info : erreur protégée", 1, true))
    ctx:command("status")
    local historyFound = false
    for _, message in ipairs(ctx.messages) do
        if message:find("Dernier problème :", 1, true) and message:find(ctx.addon.L.HISTORY_NOTE, 1, true) then
            historyFound = true
        end
    end
    equal(historyFound, true, "the localized historical error remains available in status")
end)

local clientLocales = { "enUS", "enGB", "frFR", "deDE", "esES", "esMX", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

test("every translated locale has all keys and valid matching format placeholders", function()
    local english = getmetatable(Context().addon.L).__index
    for _, locale in ipairs(clientLocales) do
        local ctx = Context(nil, { locale = locale })
        local L = ctx.addon.L
        for key, original in pairs(english) do
            if locale ~= "enUS" and locale ~= "enGB" then
                assert(type(rawget(L, key)) == "string", locale .. " lacks " .. key)
            end
            local signature, translatedSignature, arguments = {}, {}, {}
            for specifier in original:gmatch("%%([sdg])") do
                signature[#signature + 1] = specifier
                arguments[#arguments + 1] = specifier == "s" and "test" or 1
            end
            for specifier in L[key]:gmatch("%%([sdg])") do
                translatedSignature[#translatedSignature + 1] = specifier
            end
            equal(table.concat(translatedSignature), table.concat(signature), locale .. "/" .. key)
            local unpackValues = unpack or table.unpack
            assert(pcall(string.format, L[key], unpackValues(arguments)), locale .. "/" .. key .. " cannot be formatted")
        end
        ctx:unit("target", { combat = SECRET })
        ctx:command("debug")
        ctx:command("status")
        ctx:command("help")
        ctx:command("off")
        ctx:command("on")
        assert(ctx:widget(L.UI_ENABLE):GetChecked())
    end
end)

test("custom rows measure translated text and wrap buttons within the settings list", function()
    for _, locale in ipairs(clientLocales) do
        for _, listWidth in ipairs({ 300, 640 }) do
            local ctx = Context(nil, { locale = locale })
            ctx.listWidth = listWidth
            ctx:showSettings()
            local elementWidth = listWidth - 25
            local wrapped = false
            for _, element in ipairs(ctx.elements) do
                assert(element.extent and element.extent >= 14, locale .. " custom row without height")
                for _, button in ipairs(element.frame.sfnButtons or {}) do
                    assert(button.point[4] >= 37, locale .. " button left of the label column")
                    assert(button.point[4] + button.width <= elementWidth - 20, locale .. " button outside the list")
                    equal(button.height, 22)
                    if button.point[5] < -2 then wrapped = true end
                end
                local rows = math.floor((element.extent - 4 + 6) / 28)
                if element.frame.sfnButtons then
                    for _, button in ipairs(element.frame.sfnButtons) do
                        assert(-button.point[5] - 2 < rows * 28, locale .. " button below its row height")
                    end
                end
            end
            if listWidth == 300 then
                equal(wrapped, true, locale .. " narrow lists wrap the diagnostic buttons")
            elseif locale == "enUS" then
                equal(wrapped, false, "English buttons fit on one row of a wide list")
            end
        end
    end
end)

test("text rows grow on narrow lists and restrictions use the disabled font", function()
    local ctx = Context()
    ctx.listWidth = 640
    ctx:showSettings()
    local wide = {}
    for index, element in ipairs(ctx.elements) do wide[index] = element.extent end
    ctx.listWidth = 300
    ctx:renderSettings()
    local grew = false
    for index, element in ipairs(ctx.elements) do
        assert(element.extent >= wide[index])
        if element.extent > wide[index] then grew = true end
        if element.frame.sfnText and element.frame.sfnText.text == ctx.addon.L.UI_RESTRICTIONS then
            equal(element.frame.sfnText.fontObject, "GameFontDisableSmall")
        end
    end
    equal(grew, true)
    ctx.listWidth = 640
    ctx.addon.RefreshOptions()
    ctx:flush()
    ctx.listWidth = 300
    ctx.addon.RefreshOptions()
    ctx:flush()
    for _, element in ipairs(ctx.elements) do
        if element.frame.sfnText then
            equal(element.frame.height, element.initializer:GetExtent(), "a displayed row follows its new extent")
        end
    end
end)

test("metrics slash commands keep the advanced page in sync", function()
    local ctx = Context()
    local L = ctx.addon.L
    local check = ctx:widget(L.UI_METRICS)
    equal(check:GetChecked(), false)
    ctx:command("metrics on")
    ctx:flush()
    equal(check:GetChecked(), true)
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx:command("metrics reset")
    ctx:flush()
    assert(ctx:hasText(string.format(L.UI_METRICS_VALUES, 0, 0, 0, 0, 0, 0)))
    ctx:command("metrics off")
    ctx:flush()
    equal(check:GetChecked(), false)
end)

test("setting tooltips show localized help and live prerequisites; disabled controls ignore clicks", function()
    local ctx = Context(nil, { locale = "frFR" })
    local L = ctx.addon.L
    local options = ctx.addon.GetOptions()
    local check = ctx:widget(L.UI_NPC_BARS)
    equal(ctx:hasText(L.UI_NPC_BARS_DESC), false, "help is not printed under every setting")
    local title, body = check:Tooltip()
    equal(title, L.UI_NPC_BARS)
    assert(body:find(L.UI_NPC_BARS_DESC, 1, true))
    assert(body:find(L.UI_REQUIRES_NPCS, 1, true))
    equal(check:IsEnabled(), false)
    check:Click()
    equal(options.showNPCBars, false, "a disabled control ignores clicks")
    ctx:click(L.UI_NPCS)
    equal(check:IsEnabled(), true, "the parent setting re-evaluates its child at once")
    title, body = check:Tooltip()
    equal(body, L.UI_NPC_BARS_DESC, "the prerequisite disappears once met")
    check:Click()
    equal(options.showNPCBars, true)
    -- Subtitle appearance depends on settings shown on other pages.
    local brackets = ctx:widget(L.UI_SUBTITLE_BRACKETS)
    equal(brackets:IsEnabled(), false)
    ctx:click(L.UI_NPC_BARS)
    equal(brackets:IsEnabled(), false, "dependents refresh on the next frame")
    ctx:flush()
    equal(brackets:IsEnabled(), true, "NPC titles enable subtitle appearance")
    ctx.addon.SetOption("includeNPCs", false)
    ctx:flush()
    equal(brackets:IsEnabled(), false)
    _, body = brackets:Tooltip()
    assert(body:find(L.UI_REQUIRES_SUBTITLES, 1, true))
end)

local function NPCTooltip(title, colorblind)
    local lines = { { type = 2, leftText = "NPC name" } }
    if colorblind then lines[#lines + 1] = { type = 0, leftText = "Friendly" } end
    if title then lines[#lines + 1] = { type = 0, leftText = title } end
    lines[#lines + 1] = { type = 47, leftText = "Level 60" }
    return { lines = lines }
end

local function MinionTooltip(title, colorblind)
    local tooltip = NPCTooltip(title, colorblind)
    if title then tooltip.lines[colorblind and 3 or 2].type = 16 end
    return tooltip
end

test("name height moves an NPC's name-only layout and restores it for the target bar", function()
    local ctx = Context(nil, { locale = "frFR" })
    local L = ctx.addon.L
    ctx.addon.SetOption("includeNPCs", true)
    ctx.addon.SetOption("npcShowTarget", true)
    ctx.addon.SetOption("showLevel", true)
    local _, frame = ctx:unit("nameplate1", { player = false, level = 29, tooltip = NPCTooltip("Weaponsmith") })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local slider = ctx:slider(L.UI_NAME_OFFSET)
    equal(slider.minimum, -30)
    equal(slider.maximum, 30)
    equal(slider.value, 0)
    equal(frame.name.points[1][5], 2)
    slider:SetValue(-30)
    equal(frame.name.points[1][5], -28)
    equal(#frame.extraRegions, 2)
    for _, label in ipairs(frame.extraRegions) do
        equal(label.point[2], frame.name)
        equal(label.shown, true)
    end
    slider:SetValue(30)
    equal(frame.name.points[1][5], 32, "recompute from native position")
    ctx:nativeLayout(frame, "CastFocus")
    equal(frame.name.points[1][5], 33, "track the new native position")
    ctx.target = "nameplate1"
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(BarVisible(frame), 1)
    equal(frame.name.points[1][5], 3)
    equal(frame.name.points[1][1], "BOTTOMLEFT")
    equal(frame.name:GetJustifyH(), "LEFT")
    ctx.target = nil
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(BarVisible(frame), 0)
    equal(frame.name.points[1][5], 33)
    local reload = Context(ctx)
    equal(reload.addon.GetOptions().nameOffset, 30)
    ctx.addon.RestoreDefaults()
    ctx:flush()
    equal(slider.value, 0)
    equal(slider:Label(), "0")
    equal(frame.name.points[1][5], 3)
end)

test("changing and clearing name height under unreadable anchors uses the native style", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:nativeLayout(frame, "Large")
    frame.name.GetPoint = function() error("restricted geometry") end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx.addon.SetOption("nameOffset", 12)
    equal(frame.name.points[1][5], 12)
    local writes = frame.name.geometryWrites
    ctx:tick()
    equal(frame.name.geometryWrites, writes, "unchanged height does not rewrite anchors")
    ctx.addon.SetOption("nameOffset", 0)
    equal(frame.name.points[1][5], 0)
    ctx.addon.SetOption("nameOffset", -12)
    ctx:nativeLayout(frame, "CastFocus")
    equal(frame.name.points[1][5], -9)
    ctx:command("off")
    equal(frame.name.points[1][5], 3)
    equal(frame.name.points[1][1], "BOTTOMLEFT")
end)

test("zero restores an already centered native layout after a vertical offset", function()
    for _, temporarilyUnreadable in ipairs({ false, true }) do
        local ctx = Context()
        local _, frame = ctx:unit("nameplate1")
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        local slider = ctx:slider(ctx.addon.L.UI_NAME_OFFSET)
        slider:SetValue(12)
        equal(frame.name.points[1][5], 14)
        if temporarilyUnreadable then
            local getPoint = frame.name.GetPoint
            frame.name.GetPoint = function() error("restricted geometry") end
            ctx:tick()
            frame.name.GetPoint = getPoint
        end
        slider:SetValue(0)
        equal(frame.name.points[1][5], 2)
        ctx:tick()
        equal(frame.name.points[1][5], 2)
        ctx:command("off")
        equal(frame.name.points[1][5], 2)
    end
end)

test("gold player levels follow the name across styles independently of the guild subtitle", function()
    local ctx = Context()
    local L = ctx.addon.L
    local unit, frame = ctx:unit("nameplate1", { level = 29, guild = "Example" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(#frame.extraRegions, 0, "levels are off by default")
    ctx:click(L.UI_SHOW_LEVEL)
    local label = frame.extraRegions[1]
    equal(label.text, "29")
    equal(label.point[1], "LEFT")
    equal(label.point[2], frame.name)
    equal(label.point[3], "RIGHT")
    assert(label.point[4] > 0)
    equal(label.point[5], 0)
    equal(label.textColor[1], 0.95)
    equal(label.textColor[2], 0.72)
    equal(label.textColor[3], 0.30)
    equal(BarVisible(frame), 0)
    ctx:click(GUILD)
    local subtitle = frame.extraRegions[2]
    equal(subtitle.text, "<Example>")
    equal(subtitle.point[1], "TOP")
    ctx:click(L.UI_SUBTITLE_BRACKETS)
    equal(subtitle.text, "Example")
    equal(label.text, "29")
    frame.name.text = "A long name that extends beyond the health bar"
    for _, style in ipairs({ "Large", "Block", "CastFocus", "Thin", "Classic", "Default" }) do
        ctx:nativeLayout(frame, style)
        ctx:tick()
        equal(frame.name:IsTruncated(), false)
        equal(label.point[2], frame.name)
        equal(label.point[3], "RIGHT")
        equal(label.alpha, 1)
        equal(label.shown, true)
    end
    unit.level = 30
    ctx:tick()
    equal(label.text, "30")
    equal(subtitle.text, "Example")
    unit.party = true
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(BarVisible(frame), 1)
    equal(label.shown, false)
    unit.party = false
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(label.shown, true)
    frame.name.shown = false
    ctx:nativeNameUpdate(frame)
    equal(label.shown, false)
    equal(subtitle.shown, false)
    frame.name.shown = true
    ctx:click(L.UI_SHOW_LEVEL)
    equal(label.shown, false)
    equal(subtitle.text, "Example")
    equal(#frame.extraRegions, 2)
end)

test("level font size is independent from name font size and saved per profile", function()
    local ctx = Context()
    local L = ctx.addon.L
    local slider = ctx:slider(L.UI_LEVEL_SIZE)
    equal(slider.alpha, 0.5)
    ctx:click(L.UI_SHOW_LEVEL)
    equal(slider.alpha, 1)
    ctx.addon.SetOption("includeNPCs", true)
    ctx.addon.SetOption("showNPCTitle", false)
    local _, player = ctx:unit("nameplate1", { level = 35 })
    local _, npc = ctx:unit("nameplate2", { player = false, level = 42 })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    local playerLevel, npcLevel = player.extraRegions[1], npc.extraRegions[1]
    equal(playerLevel.fontSize, 12)
    slider:SetValue(22)
    equal(playerLevel.fontSize, 22)
    equal(npcLevel.fontSize, 22)
    ctx:click(L.UI_CUSTOM_NAME_SIZE)
    ctx:slider(L.UI_NAME_SIZE):SetValue(18)
    equal(player.name.fontSize, 18)
    equal(npc.name.fontSize, 18)
    equal(playerLevel.fontSize, 22)
    equal(npcLevel.fontSize, 22)
    local writes = playerLevel.visualWrites.font
    ctx:tick()
    equal(playerLevel.visualWrites.font, writes)
    ctx:click(L.UI_CUSTOM_NAME_SIZE)
    equal(playerLevel.fontSize, 22)
    local reload = Context(ctx)
    equal(reload.addon.GetOptions().levelSize, 22)
    reload.addon.RestoreDefaults()
    equal(reload.addon.GetOptions().levelSize, 12)
end)

test("name-only NPC levels preserve titles when the level is unavailable", function()
    local ctx = Context(nil, { locale = "frFR" })
    ctx:click(ctx.addon.L.UI_SHOW_LEVEL)
    local unit, frame = ctx:unit("nameplate1", { player = false, level = 35, tooltip = NPCTooltip("Marchand") })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(#frame.extraRegions, 0, "levels require native NPC support")
    ctx.addon.SetOption("includeNPCs", true)
    local subtitle, label = frame.extraRegions[1], frame.extraRegions[2]
    equal(label.text, "35")
    equal(subtitle.text, "<Marchand>")
    for _, unknown in ipairs({ SECRET, API_ERROR, 0, -1 }) do
        unit.level = unknown
        ctx:tick()
        equal(label.shown, false)
        equal(subtitle.text, "<Marchand>")
        equal(BarVisible(frame), 0)
    end
    ctx.addon.SetOption("showNPCTitle", false)
    equal(subtitle.shown, false)
    unit.level = 36
    ctx:tick()
    equal(label.text, "36")
    equal(label.shown, true)
    ctx.addon.SetOption("npcShowTarget", true)
    ctx.target = "nameplate1"
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(label.shown, false)
    equal(BarVisible(frame), 1)
    ctx.target = nil
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(label.shown, true)
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(label.shown, false)
    ctx.addon.SetOption("includeMinions", true)
    ctx:unit("nameplate1", { player = false, minion = true, level = 48 }, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 0)
    equal(label.shown, false, "reused minion frames do not display levels")
end)

test("minion titles read typed owner lines regardless of tooltip position or colourblind setting", function()
    for _, mode in ipairs({ "0", "1", "unavailable" }) do
        local ctx = Context()
        ctx.cvars.colorblindmode = mode
        ctx.addon.SetOption("includeMinions", true)
        ctx.addon.SetOption("showMinionTitle", true)
        local _, frame = ctx:unit("nameplate1", { player = false, minion = true, tooltip = { lines = {
            { type = 2, leftText = "Guardian" },
            { type = 0, leftText = "Friendly" },
            { type = 47, leftText = "Level 60" },
            { type = 48, leftText = "Demon" },
            { type = 16, leftText = "Serviteur de Joueur" },
        } } })
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        local label = frame.extraRegions[1]
        assert(label, "typed owner text must produce a minion subtitle")
        equal(label.text, "<Serviteur de Joueur>")
        equal(label.shown, true)
        equal(#ctx.messages, 0)
    end
end)

test("typed minion ownership titles can contain the localized level word", function()
    local ctx = Context()
    ctx.env.LEVEL = "Level"
    ctx.addon.SetOption("includeMinions", true)
    ctx.addon.SetOption("showMinionTitle", true)
    local _, frame = ctx:unit("nameplate1", { player = false, minion = true,
        tooltip = MinionTooltip("Levelup's Pet") })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.extraRegions[1].text, "<Levelup's Pet>")
end)

test("minion titles retain untyped title support when no owner line exists", function()
    for _, colorblind in ipairs({ false, true }) do
        local ctx = Context()
        ctx.cvars.colorblindmode = colorblind and "1" or "0"
        ctx.addon.SetOption("includeMinions", true)
        ctx.addon.SetOption("showMinionTitle", true)
        local _, frame = ctx:unit("nameplate1", { player = false, minion = true,
            tooltip = NPCTooltip("Guardian of the grove", colorblind) })
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(frame.extraRegions[1].text, "<Guardian of the grove>")
    end
end)

test("minion titles toggle live only beneath visible names without health bars", function()
    for _, colorblind in ipairs({ false, true }) do
        local ctx = Context()
        ctx.cvars.colorblindmode = colorblind and "1" or "0"
        ctx.addon.SetOption("includeMinions", true)
        ctx.addon.SetOption("showGuild", true)
        local unit, frame = ctx:unit("nameplate1", { player = false, minion = true,
            guild = "Not a player guild", tooltip = MinionTooltip("Familier de Joueur", colorblind) })
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(BarVisible(frame), 0)
        equal(ctx.tooltipReads, 0, "titles are off by default")
        equal(#frame.extraRegions, 0)
        ctx:click(ctx.addon.L.UI_MINION_TITLE)
        local label = frame.extraRegions[1]
        equal(label.text, "<Familier de Joueur>")
        equal(label.shown, true)
        frame.name.shown = false
        ctx:nativeNameUpdate(frame)
        equal(label.shown, false)
        frame.name.shown = true
        ctx:nativeNameUpdate(frame)
        equal(label.shown, true)
        unit.combat = true
        ctx:emit("UNIT_FLAGS", "nameplate1")
        equal(BarVisible(frame), 1)
        equal(label.shown, false)
        unit.combat = false
        ctx:emit("UNIT_FLAGS", "nameplate1")
        equal(label.shown, true)
        ctx.addon.SetOption("subtitleSize", 18)
        ctx.addon.SetOption("subtitleOffset", 7)
        ctx.addon.SetOption("subtitleBrackets", false)
        equal(label.text, "Familier de Joueur")
        equal(label.fontSize, 18)
        equal(label.point[5], -7)
        ctx.addon.SetOption("includeMinions", false)
        equal(label.shown, false)
        ctx.addon.SetOption("includeMinions", true)
        equal(label.shown, true)
        ctx:click(ctx.addon.L.UI_MINION_TITLE)
        equal(label.shown, false)
        local reads = ctx.tooltipReads
        ctx:tick()
        equal(ctx.tooltipReads, reads, "disabled titles do not scan tooltips")
    end
end)

test("minion titles do not enable NPC titles or read excluded and restricted units", function()
    for _, properties in ipairs({
        { player = true }, { player = false, minion = false },
        { player = false, minion = true, friendly = false },
        { player = SECRET, minion = true }, { player = false, minion = SECRET },
        { player = false, minion = API_ERROR },
    }) do
        local ctx = Context()
        ctx.addon.SetOption("includeMinions", true)
        ctx.addon.SetOption("showMinionTitle", true)
        ctx.addon.SetOption("includeNPCs", true)
        ctx.addon.SetOption("showNPCTitle", false)
        properties.tooltip = MinionTooltip("Excluded title")
        local _, frame = ctx:unit("nameplate1", properties)
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(#frame.extraRegions, 0)
        equal(ctx.tooltipReads, 0)
        equal(#ctx.messages, 0)
    end
end)

test("minion titles reject unavailable or non-title text and throttle retries", function()
    for _, tooltip in ipairs({ false, SECRET, API_ERROR, {}, NPCTooltip(nil),
        NPCTooltip(SECRET), NPCTooltip(""), NPCTooltip("Level 60"),
        MinionTooltip(SECRET), MinionTooltip(""),
        { lines = { { type = 2 }, { type = 0, leftText = "Friendly" },
            { type = 16, leftText = SECRET } } },
        { lines = { { type = 2 }, { type = SECRET, leftText = "Unknown type" } } },
        { lines = { { type = 2 }, { type = 48, leftText = "Beast" } } },
    }) do
        local ctx = Context()
        ctx.env.LEVEL = "Level"
        ctx.addon.SetOption("includeMinions", true)
        ctx.addon.SetOption("showMinionTitle", true)
        local unit, frame = ctx:unit("nameplate1", { player = false, minion = true, tooltip = tooltip })
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(BarVisible(frame), 0)
        equal(#frame.extraRegions, 0)
        equal(ctx.tooltipReads, 1)
        unit.tooltip = MinionTooltip("Owner's Guardian")
        for _ = 1, 5 do ctx:tick() end
        equal(ctx.tooltipReads, 1)
        for _ = 1, 5 do ctx:tick() end
        equal(ctx.tooltipReads, 2)
        equal(frame.extraRegions[1].text, "<Owner's Guardian>")
        equal(#ctx.messages, 0)
    end
end)

test("minion title cache refreshes for name, pet and colourblind changes and pooled frames", function()
    local ctx = Context()
    ctx.addon.SetOption("includeMinions", true)
    ctx.addon.SetOption("showMinionTitle", true)
    local unit, frame = ctx:unit("nameplate1", { player = false, minion = true,
        tooltip = MinionTooltip("First owner's pet") })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local label = frame.extraRegions[1]
    for _ = 1, 12 do ctx:emit("UNIT_FLAGS", "nameplate1"); ctx:tick() end
    equal(ctx.tooltipReads, 1, "unchanged titles remain cached")
    unit.tooltip = MinionTooltip("Second owner's pet")
    ctx:emit("UNIT_PET", "party1")
    equal(label.text, "<Second owner's pet>")
    unit.tooltip = MinionTooltip("Renamed pet")
    ctx:emit("UNIT_NAME_UPDATE", "nameplate1")
    equal(label.text, "<Renamed pet>")
    ctx.cvars.colorblindmode = "1"
    unit.tooltip = MinionTooltip("Colourblind pet", true)
    ctx:emit("CVAR_UPDATE", "colorblindmode", "1")
    equal(label.text, "<Colourblind pet>")
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(label.shown, false)
    ctx:unit("nameplate1", { player = false, minion = true,
        tooltip = MinionTooltip("Reused frame's pet", true) }, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(label.text, "<Reused frame's pet>")
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    ctx:unit("nameplate1", { guild = "Player guild" }, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(label.shown, false, "recycled minion subtitle does not leak onto players")
end)

test("minion title preference follows UI dependencies, profiles, reload and defaults", function()
    local ctx = Context(nil, { locale = "frFR" })
    local L = ctx.addon.L
    local check = ctx:widget(L.UI_MINION_TITLE)
    local brackets = ctx:widget(L.UI_SUBTITLE_BRACKETS)
    equal(check:GetChecked(), false)
    equal(check.alpha, 0.5)
    equal(check:IsEnabled(), false)
    ctx:click(L.UI_MINION_TITLE)
    equal(check:GetChecked(), false, "a greyed-out preference waits for minions")
    equal(ctx.addon.GetOptions().showMinionTitle, false)
    equal(brackets.alpha, 0.5)
    ctx:click(L.UI_MINIONS)
    ctx:flush()
    equal(check.alpha, 1)
    equal(brackets.alpha, 0.5, "minions alone do not activate subtitles")
    ctx:click(L.UI_MINION_TITLE)
    ctx:flush()
    equal(check:GetChecked(), true)
    equal(brackets.alpha, 1, "minion titles alone activate subtitle appearance")
    assert(ctx.addon.BuildReport():find(string.format(L.STATUS_MINION_TITLE, L.VALUE_YES), 1, true))
    ctx.addon.CopyProfile("global")
    ctx.addon.SetProfile("global")
    ctx.addon.SetOption("showMinionTitle", false)
    ctx.addon.SetProfile("character")
    equal(ctx.addon.GetOptions().showMinionTitle, true)
    local reload = Context(ctx, { locale = "frFR" })
    equal(reload.addon.GetOptions().showMinionTitle, true)
    reload.addon.RestoreDefaults()
    equal(reload.addon.GetOptions().showMinionTitle, false)
    equal(reload.addon.GetOptions().includeMinions, false)
end)

test("NPC modes are independent of player rules, minions and class colours", function()
    local ctx = Context()
    ctx.addon.SetOption("includeNPCs", true)
    ctx.addon.SetOption("showTarget", true)
    local unit, npc = ctx:unit("nameplate1", {
        player = false, combat = true, target = true, party = true, class = "MAGE",
        tooltip = NPCTooltip("Weaponsmith"),
    })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(npc), 0)
    equal(npc.name.vertexColor[1], 0, "NPC keeps native colour")
    equal(npc.extraRegions[1].text, "<Weaponsmith>")
    ctx.addon.SetOption("showNPCBars", true)
    equal(BarVisible(npc), 1)
    equal(npc.extraRegions[1].shown, false)
    ctx.addon.SetOption("showNPCBars", false)
    equal(BarVisible(npc), 0)
    equal(npc.extraRegions[1].shown, true)
    ctx.addon.SetOption("includeNPCs", false)
    equal(BarVisible(npc), 1)
    equal(npc.extraRegions[1].shown, false)
    equal(ctx.healthReads, 0)
end)

test("NPC inclusion excludes enemies, minions, players and unknown identities", function()
    local ctx = Context()
    ctx.addon.SetOption("includeNPCs", true)
    for _, properties in ipairs({
        { player = false, friendly = false }, { player = false, minion = true },
        { player = SECRET }, { player = false, minion = SECRET },
        { player = false, minion = API_ERROR }, { player = false, friendly = SECRET },
        { player = false, self = true },
    }) do
        local _, frame = ctx:unit("nameplate1", properties)
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(BarVisible(frame), 1)
        equal(#frame.extraRegions, 0)
    end
    local _, player = ctx:unit("nameplate2")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(BarVisible(player), 0, "existing player filter still applies")
    equal(ctx.tooltipReads, 0)
end)

test("NPC support and minion support remain separate", function()
    local ctx = Context()
    ctx.addon.SetOption("includeNPCs", true)
    ctx.addon.SetOption("showNPCBars", true)
    ctx.addon.SetOption("includeMinions", true)
    local _, npc = ctx:unit("nameplate1", { player = false })
    local _, pet = ctx:unit("nameplate2", { player = false, minion = true })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(BarVisible(npc), 1)
    equal(BarVisible(pet), 0)
    ctx.addon.SetOption("includeMinions", false)
    ctx.addon.SetOption("showNPCBars", false)
    equal(BarVisible(npc), 0)
    equal(BarVisible(pet), 1)
end)

test("NPC titles support colourblind tooltips and follow native name visibility", function()
    for _, colorblind in ipairs({ false, true }) do
        local ctx = Context()
        ctx.cvars.colorblindmode = colorblind and "1" or "0"
        ctx.addon.SetOption("includeNPCs", true)
        local _, frame = ctx:unit("nameplate1", { player = false,
            tooltip = NPCTooltip("Marchand d’armes", colorblind) })
        frame.name.justification = "LEFT"
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        local label = frame.extraRegions[1]
        equal(label.text, "<Marchand d’armes>")
        equal(label.point[1], "TOP")
        frame.name.shown = false
        ctx:nativeNameUpdate(frame)
        equal(label.shown, false)
        frame.name.shown = true
        ctx:nativeNameUpdate(frame)
        equal(label.shown, true)
        ctx:tick()
        equal(label.alpha, 1)
        ctx.addon.SetOption("showNPCTitle", false)
        equal(label.shown, false)
    end
end)

test("NPC title lookup rejects missing, secret, malformed and non-title lines", function()
    local samples = { false, SECRET, API_ERROR, {}, { lines = SECRET },
        { lines = { SECRET } }, { lines = { { type = SECRET } } },
        NPCTooltip(nil), NPCTooltip(SECRET), NPCTooltip(""), MinionTooltip("Owner's pet"),
        { lines = { { type = 2 }, { type = SECRET, leftText = "No" } } },
        { lines = { { type = 2 }, { type = 48, leftText = "Humanoid" } } },
        { lines = { { type = 2 }, { type = 0, leftText = SECRET } } },
    }
    for _, sample in ipairs(samples) do
        local ctx = Context()
        ctx.addon.SetOption("includeNPCs", true)
        local _, frame = ctx:unit("nameplate1", { player = false, tooltip = sample })
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(BarVisible(frame), 0)
        equal(#frame.extraRegions, 0)
        equal(#ctx.messages, 0, "unavailable titles are normal, not filter errors")
    end
end)

test("NPC titles reject localized level text even on untyped tooltip lines", function()
    for _, sample in ipairs({
        { "frFR", "Niveau", "Niveau 5" },
        { "frFR", "Niveau", "|cffffff00Niveau 5 Humanoïde|r" },
        { "enUS", "Level", "Level 60 (Elite)" },
        { "enUS", "Level", "LEVEL ??" },
        { "deDE", "Stufe", "Stufe 10" },
        { "koKR", "레벨", "5 레벨" },
        { "zhCN", "等级", "等级5" },
    }) do
        for _, colorblind in ipairs({ false, true }) do
            local ctx = Context(nil, { locale = sample[1] })
            ctx.env.LEVEL = sample[2]
            ctx.cvars.colorblindmode = colorblind and "1" or "0"
            ctx.addon.SetOption("includeNPCs", true)
            local unit, frame = ctx:unit("nameplate1", { player = false,
                tooltip = NPCTooltip("Marchand d’armes", colorblind) })
            ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
            local label = frame.extraRegions[1]
            equal(label.text, "<Marchand d’armes>")
            -- A reused title position can contain an untyped level line instead.
            unit.tooltip = NPCTooltip(sample[3], colorblind)
            unit.tooltip.lines[#unit.tooltip.lines] = { type = 0, leftText = "Not a title" }
            ctx:emit("UNIT_NAME_UPDATE", "nameplate1")
            equal(label.shown, false, "level text must hide the previous subtitle")
            equal(BarVisible(frame), 0, "NPC name-only mode stays active")
            local reads = ctx.tooltipReads
            ctx:nativeNameUpdate(frame)
            ctx:tick()
            equal(ctx.tooltipReads, reads, "rejected levels retain the missing-title retry delay")
            equal(#ctx.messages, 0)
            unit.tooltip = NPCTooltip("Marchand d’armes", colorblind)
            ctx:emit("UNIT_NAME_UPDATE", "nameplate1")
            equal(label.text, "<Marchand d’armes>")
            equal(label.shown, true)
        end
    end
end)

test("missing tooltip APIs or enum keep NPC names available without titles", function()
    for _, missing in ipairs({ "C_TooltipInfo", "Enum" }) do
        local ctx = Context()
        ctx.env[missing] = nil
        ctx.addon.SetOption("includeNPCs", true)
        local _, frame = ctx:unit("nameplate1", { player = false, tooltip = NPCTooltip("Vendor") })
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(BarVisible(frame), 0)
        equal(#frame.extraRegions, 0)
    end
end)

test("NPC tooltip cache retries late data and invalidates on name changes and removal", function()
    local ctx = Context()
    ctx.addon.SetOption("includeNPCs", true)
    local unit, frame = ctx:unit("nameplate1", { player = false })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(ctx.tooltipReads, 1)
    for _ = 1, 5 do ctx:tick(); ctx:nativeNameUpdate(frame) end
    equal(ctx.tooltipReads, 1, "unavailable titles are throttled")
    unit.tooltip = NPCTooltip("First")
    for _ = 1, 5 do ctx:tick() end
    equal(ctx.tooltipReads, 2)
    local label = frame.extraRegions[1]
    equal(label.text, "<First>")
    for _ = 1, 15 do ctx:tick(); ctx:nativeNameUpdate(frame) end
    equal(ctx.tooltipReads, 2, "known title is cached for this plate lifetime")
    unit.tooltip = NPCTooltip("Second")
    ctx:emit("UNIT_NAME_UPDATE", "nameplate1")
    equal(label.text, "<Second>")
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(label.shown, false)
    ctx:unit("nameplate1", { player = false, tooltip = NPCTooltip("Third") }, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(label.text, "<Third>")
end)

test("NPC subtitle restores cleanly when pooled for a player, enemy or forbidden frame", function()
    local ctx = Context()
    ctx.addon.SetOption("includeNPCs", true)
    ctx.addon.SetOption("showGuild", true)
    local unit, frame, plate = ctx:unit("nameplate1", { player = false, tooltip = NPCTooltip("Vendor") })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local label = frame.extraRegions[1]
    unit.player, unit.guild = true, "Player Guild"
    ctx:nativeNameUpdate(frame)
    equal(label.text, "<Player Guild>")
    unit.friendly = false
    ctx:emit("UNIT_FACTION", "nameplate1")
    equal(label.shown, false)
    equal(BarVisible(frame), 1)
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    local reads = ctx.tooltipReads
    plate.forbidden, frame.forbidden = true, true
    ctx:emit("FORBIDDEN_NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:tick()
    equal(ctx.tooltipReads, reads)
end)

test("NPC CVar ownership survives reload, respects manual edits and defers in combat", function()
    local ctx = Context()
    ctx.combat = true
    ctx.addon.SetOption("includeNPCs", true)
    equal(ctx.cvars.nameplateShowFriendlyNpcs, "0")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowFriendlyNpcs, "1")
    local reload = Context(ctx)
    reload:emit("PLAYER_ENTERING_WORLD")
    reload.combat = true
    reload.addon.SetOption("includeNPCs", false)
    equal(reload.cvars.nameplateShowFriendlyNpcs, "1")
    reload.combat = false
    reload:emit("PLAYER_REGEN_ENABLED")
    equal(reload.cvars.nameplateShowFriendlyNpcs, "0")
    reload.addon.SetOption("includeNPCs", true)
    reload.cvars.nameplateShowFriendlyNpcs = "0"
    local writes = #reload.writes
    reload:command("off")
    equal(reload.cvars.nameplateShowFriendlyNpcs, "0")
    for index = writes + 1, #reload.writes do
        assert(reload.writes[index] ~= "nameplateShowFriendlyNpcs", "manual edit overwritten")
    end
end)

test("NPC preferences are translated, persist and return to safe defaults", function()
    for _, locale in ipairs(clientLocales) do
        local ctx = Context(nil, { locale = locale })
        local L = ctx.addon.L
        equal(ctx.env.SmartFriendlyNameplatesDB.includeNPCs, false)
        equal(ctx:widget(L.UI_NPC_TITLE):IsEnabled(), false)
        ctx:click(L.UI_NPCS)
        ctx:click(L.UI_NPC_TITLE)
        ctx:click(L.UI_NPC_BARS)
        equal(ctx:widget(L.UI_NPC_TITLE):IsEnabled(), false, "titles only apply to name-only NPCs")
        ctx:click(L.UI_NPC_TITLE)
        equal(ctx.env.SmartFriendlyNameplatesDB.showNPCTitle, false)
        local reload = Context(ctx, { locale = locale })
        equal(reload.env.SmartFriendlyNameplatesDB.includeNPCs, true)
        equal(reload.env.SmartFriendlyNameplatesDB.showNPCBars, true)
        equal(reload.env.SmartFriendlyNameplatesDB.showNPCTitle, false)
        reload:click(L.UI_DEFAULTS)
        equal(reload.env.SmartFriendlyNameplatesDB.includeNPCs, false)
        equal(reload.env.SmartFriendlyNameplatesDB.showNPCBars, false)
        equal(reload.env.SmartFriendlyNameplatesDB.showNPCTitle, true)
        reload:command("status")
    end
end)

test("name-only NPCs use native selection colours and retain their vertex alpha", function()
    local ctx = Context()
    ctx.addon.SetOption("includeNPCs", true)
    local unit, frame = ctx:unit("nameplate1", { player = false })
    frame.name.vertexColor = { 1, 1, 1, 0.6 }
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name.vertexColor[1], 0)
    equal(frame.name.vertexColor[2], 1)
    equal(frame.name.vertexColor[3], 0)
    equal(frame.name.vertexColor[4], 0.6)
    ctx:nativeNameUpdate(frame)
    equal(frame.name.vertexColor[1], 0, "hover keeps the native friendly colour")
    unit.selectionColor = { 0.1, 0.8, 0.2 }
    ctx:tick()
    equal(frame.name.vertexColor[1], 0.1, "read the client's colour rather than hardcoding green")
    equal(frame.name.vertexColor[2], 0.8)
    ctx.addon.SetOption("npcNameColors", false)
    equal(frame.name.vertexColor[1], 1, "restore latest native nameplate colour")
    equal(BarVisible(frame), 0, "colour switch does not change NPC visibility")
    ctx:nativeNameUpdate(frame)
    equal(frame.name.vertexColor[1], 1)
end)

test("NPC colour is independent of player class colours and restores on full bars or off", function()
    local ctx = Context()
    ctx.addon.SetOption("includeNPCs", true)
    ctx.addon.SetOption("classColorsOnly", false)
    local _, frame = ctx:unit("nameplate1", { player = false })
    frame.name.vertexColor = { 1, 1, 1, 1 }
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name.vertexColor[1], 0)
    ctx.addon.SetOption("showNPCBars", true)
    equal(frame.name.vertexColor[1], 1)
    ctx.addon.SetOption("showNPCBars", false)
    equal(frame.name.vertexColor[1], 0)
    ctx:command("off")
    equal(frame.name.vertexColor[1], 1)
end)

test("restricted, missing or malformed NPC selection colours preserve native name colours", function()
    for _, color in ipairs({ SECRET, API_ERROR, false, { 0, SECRET, 0 }, { "0", 1, 0 }, { 0, 1 } }) do
        local ctx = Context()
        ctx.addon.SetOption("includeNPCs", true)
        local _, frame = ctx:unit("nameplate1", { player = false, selectionColor = color })
        frame.name.vertexColor = { 1, 1, 1, 1 }
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(frame.name.vertexColor[1], 1)
        equal(BarVisible(frame), 0)
    end
    local ctx = Context()
    ctx.env.UnitSelectionColor = nil
    ctx.addon.SetOption("includeNPCs", true)
    local _, frame = ctx:unit("nameplate1", { player = false })
    frame.name.vertexColor = { 1, 1, 1, 1 }
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name.vertexColor[1], 1)
end)

test("NPC green is removed on hostility or frame reuse for players and minions", function()
    local ctx = Context()
    ctx.addon.SetOption("includeNPCs", true)
    ctx.addon.SetOption("includeMinions", true)
    local unit, frame = ctx:unit("nameplate1", { player = false })
    frame.name.vertexColor = { 1, 1, 1, 1 }
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name.vertexColor[1], 0)
    unit.friendly = false
    ctx:emit("UNIT_FACTION", "nameplate1")
    equal(frame.name.vertexColor[1], 1)
    unit.friendly, unit.player, unit.class = true, true, "MAGE"
    ctx:tick()
    equal(frame.name.vertexColor[1], 0.25, "player uses class colour")
    unit.player, unit.minion = false, true
    ctx:nativeNameUpdate(frame)
    equal(frame.name.vertexColor[1], 1, "minion keeps native nameplate colour")
end)

test("NPC colour preference is translated, saved and enabled by restore defaults", function()
    for _, locale in ipairs(clientLocales) do
        local ctx = Context(nil, { locale = locale })
        equal(ctx.env.SmartFriendlyNameplatesDB.npcNameColors, true)
        ctx:click(ctx.addon.L.UI_NPC_COLORS)
        equal(ctx.env.SmartFriendlyNameplatesDB.npcNameColors, true, "the colour waits for NPC support")
        ctx:click(ctx.addon.L.UI_NPCS)
        ctx:click(ctx.addon.L.UI_NPC_COLORS)
        local reload = Context(ctx, { locale = locale })
        equal(reload.env.SmartFriendlyNameplatesDB.npcNameColors, false)
        reload:click(reload.addon.L.UI_DEFAULTS)
        equal(reload.env.SmartFriendlyNameplatesDB.npcNameColors, true)
        equal(reload.env.SmartFriendlyNameplatesDB.includeNPCs, false)
    end
end)

test("profile migration keeps existing character preferences and CVar originals", function()
    local original = { nameplateShowFriendlyPlayers = { before = "0", applied = "1" } }
    local ctx = Context({ env = { SmartFriendlyNameplatesDB = {
        enabled = false, classColorsOnly = false, includeNPCs = true, originalCVars = original,
    } } })
    equal(ctx.addon.GetProfile(), "character")
    equal(ctx.addon.GetOptions(), ctx.env.SmartFriendlyNameplatesDB)
    equal(ctx.addon.GetOptions().includeNPCs, true)
    equal(ctx.addon.GetOptions().classColorsOnly, false)
    equal(ctx.env.SmartFriendlyNameplatesDB.originalCVars, original)
    equal(ctx.env.SmartFriendlyNameplatesGlobalDB.profile, nil, "global is seeded on first use only")
    equal(#ctx.writes, 0, "registration does not change game settings")
end)

test("first global selection copies preferences once and preserves an independent character profile", function()
    local ctx = Context()
    ctx.addon.SetOption("showGuild", true)
    ctx.addon.SetOption("includeNPCs", true)
    ctx.addon.SetProfile("global")
    local shared = ctx.env.SmartFriendlyNameplatesGlobalDB.profile
    equal(ctx.addon.GetOptions(), shared)
    for key in pairs(ctx.addon.DEFAULTS) do equal(shared[key], ctx.env.SmartFriendlyNameplatesDB[key], key) end
    equal(shared.originalCVars, nil)
    equal(shared.profileScope, nil)
    ctx.addon.SetOption("showGuild", false)
    ctx.addon.SetOption("includeNPCs", false)
    ctx.addon.SetProfile("character")
    equal(ctx.addon.GetOptions().showGuild, true)
    equal(ctx.addon.GetOptions().includeNPCs, true)
    ctx.addon.SetOption("showTarget", true)
    ctx.addon.SetProfile("global")
    equal(ctx.addon.GetOptions().showGuild, false)
    equal(ctx.addon.GetOptions().includeNPCs, false)
    equal(ctx.addon.GetOptions().showTarget, false)
    equal(ctx.env.SmartFriendlyNameplatesGlobalDB.profile, shared, "later switches do not reseed")
end)

test("different characters can share the global profile without overwriting their own preferences", function()
    local first = Context()
    first.addon.SetOption("showGuild", true)
    first.addon.SetProfile("global")
    first.addon.SetOption("showTarget", true)
    local second = Context({ env = {
        SmartFriendlyNameplatesGlobalDB = first.env.SmartFriendlyNameplatesGlobalDB,
        SmartFriendlyNameplatesDB = { showGroup = false, showGuild = false },
    } })
    equal(second.addon.GetProfile(), "character")
    equal(second.addon.GetOptions().showTarget, false)
    second.addon.SetProfile("global")
    equal(second.addon.GetOptions().showTarget, true)
    equal(second.addon.GetOptions().showGuild, true)
    equal(second.addon.GetOptions().showGroup, true, "second character does not replace global settings")
    second.addon.SetOption("showCombat", false)
    second.addon.SetProfile("character")
    equal(second.addon.GetOptions().showGroup, false)
    equal(second.addon.GetOptions().showCombat, true)
    local firstAgain = Context(first)
    equal(firstAgain.addon.GetProfile(), "global")
    equal(firstAgain.addon.GetOptions().showCombat, false)
end)

test("global selection, panel edits and slash-command edits survive reload", function()
    local ctx = Context()
    ctx:click(ctx.addon.L.UI_PROFILE_GLOBAL)
    ctx:click(GUILD)
    ctx:command("off")
    ctx:command("colors off")
    equal(ctx.env.SmartFriendlyNameplatesDB.enabled, true, "personal master switch is preserved")
    equal(ctx.env.SmartFriendlyNameplatesDB.showGuild, false)
    local reload = Context(ctx)
    equal(reload.addon.GetProfile(), "global")
    equal(reload:widget(reload.addon.L.UI_PROFILE_GLOBAL):GetChecked(), true)
    equal(reload:widget(FILTER):GetChecked(), false)
    equal(reload:widget(COLOURS):GetChecked(), false)
    equal(reload:widget(GUILD):GetChecked(), true)
    reload:click(reload.addon.L.UI_PROFILE_GLOBAL)
    equal(reload:widget(FILTER):GetChecked(), true)
    equal(reload:widget(COLOURS):GetChecked(), true)
    equal(reload:widget(GUILD):GetChecked(), false)
end)

test("Restore defaults only resets the active profile without changing its selection", function()
    local ctx = Context()
    ctx.addon.SetOption("showCombat", false)
    ctx.addon.SetProfile("global")
    ctx.addon.SetOption("includeNPCs", true)
    ctx:click(ctx.addon.L.UI_DEFAULTS)
    equal(ctx.addon.GetProfile(), "global")
    equal(ctx.addon.GetOptions().showCombat, true)
    equal(ctx.addon.GetOptions().includeNPCs, false)
    equal(ctx.env.SmartFriendlyNameplatesDB.showCombat, false)
    ctx.addon.SetOption("showGuild", true)
    ctx.addon.SetProfile("character")
    ctx.addon.SetOption("showCombat", false)
    ctx:showSettings()
    ctx:defaultsAll()
    ctx:flush()
    equal(ctx.addon.GetProfile(), "character")
    equal(ctx.addon.GetOptions().showCombat, true)
    equal(ctx.env.SmartFriendlyNameplatesGlobalDB.profile.showGuild, true)
end)

test("profile switches preserve CVar ownership across enabled profiles and restore on disable", function()
    local ctx = Context()
    ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames = "1"
    ctx:emit("PLAYER_ENTERING_WORLD")
    local originals = ctx.env.SmartFriendlyNameplatesDB.originalCVars
    ctx.addon.SetProfile("global")
    ctx.addon.SetOption("includeNPCs", true)
    equal(ctx.cvars.nameplateShowFriendlyNpcs, "1")
    ctx.addon.SetProfile("character")
    equal(ctx.cvars.nameplateShowFriendlyNpcs, "0")
    ctx.addon.SetProfile("global")
    equal(ctx.cvars.nameplateShowFriendlyNpcs, "1")
    equal(ctx.env.SmartFriendlyNameplatesDB.originalCVars, originals)
    local reload = Context(ctx)
    reload:emit("PLAYER_ENTERING_WORLD")
    reload:command("off")
    equal(reload.cvars.nameplateShowFriendlyPlayers, "0")
    equal(reload.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "1")
    equal(reload.cvars.nameplateShowFriendlyNpcs, "0")
    equal(next(reload.env.SmartFriendlyNameplatesDB.originalCVars), nil)
    equal(reload.env.SmartFriendlyNameplatesGlobalDB.profile.originalCVars, nil)
end)

test("shared preferences never share another character's CVar restoration baseline", function()
    local first = Context()
    first.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames = "1"
    first:emit("PLAYER_ENTERING_WORLD")
    first.addon.SetProfile("global")
    local second = Context({ env = { SmartFriendlyNameplatesGlobalDB = first.env.SmartFriendlyNameplatesGlobalDB } })
    second:emit("PLAYER_ENTERING_WORLD")
    second.addon.SetProfile("global")
    second:command("off")
    equal(second.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "0")
    equal(first.env.SmartFriendlyNameplatesDB.originalCVars.nameplateUseClassColorForFriendlyPlayerUnitNames.before, "1")
    local firstAgain = Context(first)
    firstAgain:emit("PLAYER_ENTERING_WORLD")
    equal(firstAgain.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "1")
end)

test("profile switches in combat apply visuals now and reconcile only the final CVar state later", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx.addon.SetProfile("global")
    ctx.addon.SetOption("enabled", false)
    ctx.addon.SetProfile("character")
    local _, frame = ctx:unit("nameplate1", { class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 0)
    ctx.combat = true
    local writes = #ctx.writes
    ctx.addon.SetProfile("global")
    equal(BarVisible(frame), 1)
    equal(#ctx.writes, writes)
    ctx.addon.SetProfile("character")
    equal(BarVisible(frame), 0)
    ctx.addon.SetProfile("global")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "0")
    equal(ctx.addon.GetProfile(), "global")
    local _, pending = ctx.addon.GetOptions()
    equal(pending, false)
end)

test("switching profiles refreshes player and NPC rules, colours and subtitles immediately", function()
    local ctx = Context()
    local _, player = ctx:unit("nameplate1", { party = true, guild = "Guild", class = "MAGE" })
    local _, npc = ctx:unit("nameplate2", { player = false, tooltip = NPCTooltip("Vendor") })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(BarVisible(player), 1)
    equal(BarVisible(npc), 1)
    ctx.addon.SetProfile("global")
    ctx.addon.SetOption("showGroup", false)
    ctx.addon.SetOption("showGuild", true)
    ctx.addon.SetOption("includeNPCs", true)
    equal(BarVisible(player), 0)
    equal(player.extraRegions[1].text, "<Guild>")
    equal(player.name.vertexColor[1], 0.25)
    equal(BarVisible(npc), 0)
    equal(npc.extraRegions[1].text, "<Vendor>")
    ctx.addon.SetProfile("character")
    equal(BarVisible(player), 1)
    equal(BarVisible(npc), 1)
    equal(player.extraRegions[1].shown, false)
    equal(npc.extraRegions[1].shown, false)
end)

test("invalid saved profile data is repaired without losing valid character preferences", function()
    local ctx = Context({ env = {
        SmartFriendlyNameplatesDB = { showGuild = true, profileScope = "unknown" },
        SmartFriendlyNameplatesGlobalDB = false,
    } })
    equal(ctx.addon.GetProfile(), "character")
    equal(ctx.addon.GetOptions().showGuild, true)
    ctx.addon.SetProfile("global")
    equal(ctx.addon.GetOptions().showGuild, true)
    local invalid = Context({ env = {
        SmartFriendlyNameplatesDB = { profileScope = "global", showTarget = true },
        SmartFriendlyNameplatesGlobalDB = { profile = "broken" },
    } })
    equal(invalid.addon.GetOptions().showTarget, true)
    local incomplete = Context({ env = {
        SmartFriendlyNameplatesDB = { profileScope = "global" },
        SmartFriendlyNameplatesGlobalDB = { profile = { enabled = false, showTarget = "wrong" } },
    } })
    equal(incomplete.addon.GetOptions().enabled, false)
    equal(incomplete.addon.GetOptions().showTarget, false)
end)

test("no-op and invalid profile selections do not write settings", function()
    local ctx = Context()
    ctx.addon.SetProfile("character")
    ctx.addon.SetProfile("invalid")
    ctx.addon.SetProfile(false)
    equal(ctx.addon.GetProfile(), "character")
    equal(#ctx.writes, 0)
    equal(ctx.env.SmartFriendlyNameplatesGlobalDB.profile, nil)
end)

test("all locales expose the active profile in the panel and diagnostics", function()
    for _, locale in ipairs(clientLocales) do
        local ctx = Context(nil, { locale = locale })
        local L = ctx.addon.L
        assert(ctx:hasText(string.format(L.UI_PROFILE_CURRENT, L.VALUE_PROFILE_CHARACTER)))
        ctx:click(L.UI_PROFILE_GLOBAL)
        assert(ctx:hasText(string.format(L.UI_PROFILE_CURRENT, L.VALUE_PROFILE_GLOBAL)))
        ctx:command("status")
        local expected = string.format(L.STATUS_PROFILE, L.VALUE_PROFILE_GLOBAL)
        local found = false
        for _, message in ipairs(ctx.messages) do if message:find(expected, 1, true) then found = true end end
        equal(found, true)
    end
end)

test("unchanged polling avoids duplicate visual writes while repairing a native alpha reset", function()
    local ctx = Context()
    ctx.addon.SetOption("showGuild", true)
    local _, frame = ctx:unit("nameplate1", { class = "MAGE", guild = "Example" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local label = frame.extraRegions[1]
    local alphas, colors = frame.changes, frame.name.colorWrites
    local text, points = label.visualWrites.text, label.visualWrites.point
    for _ = 1, 8 do ctx:tick() end
    equal(frame.changes, alphas, "unchanged children need no alpha writes")
    equal(frame.name.colorWrites, colors, "unchanged name needs no colour writes")
    equal(label.visualWrites.text, text, "unchanged subtitle needs no text writes")
    equal(label.visualWrites.point, points, "unchanged subtitle needs no anchor writes")
    frame.HealthBarsContainer.alpha = 1
    ctx:tick()
    equal(BarVisible(frame), 0, "the native engine may reset alpha without changing the desired mode")
    equal(frame.changes, alphas + 1, "only the reset component is rewritten")
end)

test("unrelated unit events do not rescan all tracked nameplates", function()
    local ctx = Context()
    ctx.addon.SetMetricsEnabled(true)
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx.addon.ResetMetrics()
    for _, event in ipairs({ "UNIT_FLAGS", "UNIT_FACTION", "UNIT_NAME_UPDATE" }) do
        ctx:emit(event, "unrelatedUnit")
    end
    equal(ctx.addon.GetMetrics().updates, 0)
    equal(BarVisible(frame), 0)
    ctx.units.nameplate1.combat = true
    ctx:emit("UNIT_FLAGS", "nameplate1")
    equal(BarVisible(frame), 1, "relevant events stay immediate")
    ctx.party1 = "nameplate1"
    ctx.units.nameplate1.combat = false
    ctx:emit("UNIT_FLAGS", "party1")
    equal(BarVisible(frame), 0, "an alternate token for a tracked unit is still relevant")
end)

test("focus and mouseover bar rules act independently and default to disabled", function()
    for _, item in ipairs({ { "showFocus", "focus", "PLAYER_FOCUS_CHANGED" },
        { "showMouseover", "mouseover", "UPDATE_MOUSEOVER_UNIT" } }) do
        local ctx = Context()
        equal(ctx.addon.GetOptions()[item[1]], false)
        local _, first = ctx:unit("nameplate1")
        local _, second = ctx:unit("nameplate2")
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
        ctx[item[2]] = "nameplate1"
        ctx:emit(item[3])
        equal(BarVisible(first), 0, "disabled rule leaves names only")
        ctx.addon.SetOption(item[1], true)
        equal(BarVisible(first), 1)
        equal(BarVisible(second), 0)
        ctx[item[2]] = "nameplate2"
        ctx:emit(item[3])
        equal(BarVisible(first), 0)
        equal(BarVisible(second), 1)
        ctx[item[2]] = nil
        ctx:emit(item[3])
        equal(BarVisible(second), 0)
    end
end)

test("new comparison rules exclude unsupported units and tolerate restricted comparisons", function()
    local ctx = Context()
    ctx.addon.SetOption("showFocus", true)
    ctx.addon.SetOption("showMouseover", true)
    local unit, frame = ctx:unit("nameplate1", { focus = SECRET })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(frame), 1, "unknown comparison preserves native bar")
    unit.focus, unit.mouseover = false, API_ERROR
    ctx:tick()
    equal(BarVisible(frame), 1)
    unit.focus, unit.mouseover = false, false
    ctx:tick()
    equal(BarVisible(frame), 0)
    local _, minion = ctx:unit("nameplate2", { player = false, minion = true })
    ctx.focus = "nameplate2"
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(minion.changes, 0, "excluded minion remains native")
    ctx.addon.SetOption("includeMinions", true)
    equal(BarVisible(minion), 1)
    ctx.focus = nil
    ctx:emit("PLAYER_FOCUS_CHANGED")
    equal(BarVisible(minion), 0)
    equal(ctx.healthReads, 0)
end)

test("NPC target exception is independent of player target focus and combat rules", function()
    local ctx = Context()
    ctx.addon.SetOption("includeNPCs", true)
    ctx.addon.SetOption("showTarget", true)
    ctx.addon.SetOption("showFocus", true)
    ctx.addon.SetOption("showMouseover", true)
    local unit, npc = ctx:unit("nameplate1", { player = false, combat = true })
    ctx.target, ctx.focus, ctx.mouseover = "nameplate1", "nameplate1", "nameplate1"
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(BarVisible(npc), 0, "player conditions do not alter NPC mode")
    ctx.addon.SetOption("npcShowTarget", true)
    equal(BarVisible(npc), 1)
    ctx.target = nil
    ctx:emit("PLAYER_TARGET_CHANGED")
    equal(BarVisible(npc), 0)
    unit.target = SECRET
    ctx:tick()
    equal(BarVisible(npc), 1, "unknown target comparison stays conservative")
    ctx.addon.SetOption("showNPCBars", true)
    unit.target = false
    ctx:tick()
    equal(BarVisible(npc), 1)
end)

test("live game-setting conflicts are reported without automatic write battles", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(ctx.addon.GetHealthState(), "ready")
    local writes = #ctx.writes
    ctx.cvars.nameplateShowFriendlyPlayers = "0"
    ctx:emit("CVAR_UPDATE", "nameplateShowFriendlyPlayers", "0")
    equal(ctx.addon.GetHealthState(), "conflict")
    equal(#ctx.writes, writes, "external changes are observed without forcibly writing back")
    local report = ctx.addon.BuildReport()
    assert(report:find("nameplateShowFriendlyPlayers", 1, true))
    ctx.addon.Repair()
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "1")
    equal(ctx.addon.GetHealthState(), "ready")
    ctx:command("off")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "0", "repair retains the original restoration baseline")
end)

test("out-of-combat CVar failures and unavailable settings have truthful health states", function()
    local ctx = Context()
    ctx.failWrite = true
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(ctx.addon.GetHealthState(), "error")
    assert(ctx.addon.GetHealthSummary() ~= ctx.addon.L.UI_PENDING,
        "a refused setting is not described as waiting for combat")
    ctx.failWrite = false
    ctx.addon.Repair()
    equal(ctx.addon.GetHealthState(), "ready")
    ctx.cvars.nameplateShowFriendlyPlayers = nil
    ctx:emit("CVAR_UPDATE", "nameplateShowFriendlyPlayers")
    equal(ctx.addon.GetHealthState(), "unavailable")
    ctx.cvars.nameplateShowFriendlyPlayers = "1"
    ctx:emit("CVAR_UPDATE", "nameplateShowFriendlyPlayers", "1")
    equal(ctx.addon.GetHealthState(), "ready")
    ctx.combat = true
    ctx.addon.SetOption("includeNPCs", true)
    equal(ctx.addon.GetHealthState(), "combat")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.addon.GetHealthState(), "ready")
end)

test("manual repair recovers a latched visual failure without retrying every tick", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1", { class = "MAGE" })
    local originalSetAlpha = frame.decoration.SetAlpha
    local calls = 0
    frame.decoration.SetAlpha = function(self, alpha)
        if alpha == 0 then calls = calls + 1; error("temporary visual refusal") end
        return originalSetAlpha(self, alpha)
    end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    for _ = 1, 5 do ctx:tick() end
    equal(calls, 1)
    equal(BarVisible(frame), 1)
    local before = ctx.addon.BuildReport()
    assert(before:find("temporary visual refusal", 1, true))
    frame.decoration.SetAlpha = originalSetAlpha
    ctx.addon.Repair()
    equal(BarVisible(frame), 0)
    equal(frame.name.vertexColor[1], 0.25)
    equal(ctx.healthReads, 0)
end)

test("explicit profile copies preserve selectors and per-character game-setting ownership", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    local character = ctx.env.SmartFriendlyNameplatesDB
    local originals = character.originalCVars
    ctx.addon.SetOption("showFocus", true)
    ctx.addon.SetOption("subtitleSize", 18)
    ctx.addon.CopyProfile("global")
    equal(ctx.addon.GetProfile(), "character")
    local global = ctx.env.SmartFriendlyNameplatesGlobalDB.profile
    for key in pairs(ctx.addon.DEFAULTS) do equal(global[key], character[key], key) end
    equal(global.originalCVars, nil)
    equal(global.profileScope, nil)
    equal(character.originalCVars, originals)
    ctx.addon.SetProfile("global")
    ctx.addon.SetOption("showFocus", false)
    ctx.addon.SetOption("subtitleSize", 14)
    ctx.addon.CopyProfile("character")
    equal(ctx.addon.GetProfile(), "global")
    equal(character.showFocus, false)
    equal(character.subtitleSize, 14)
    equal(character.profileScope, "global")
    equal(character.originalCVars, originals)
    ctx.addon.SetProfile("character")
    equal(ctx.addon.GetOptions().subtitleSize, 14)
    ctx:command("off")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "0")
end)

test("subtitle appearance applies live to addon labels and survives frame recycling", function()
    local ctx = Context()
    ctx.addon.SetOption("showGuild", true)
    local unit, frame = ctx:unit("nameplate1", { guild = "Guild" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local label = frame.extraRegions[1]
    ctx.addon.SetOption("subtitleSize", 18)
    ctx.addon.SetOption("subtitleOffset", 7)
    ctx.addon.SetOption("subtitleRed", 0.2)
    ctx.addon.SetOption("subtitleGreen", 0.4)
    ctx.addon.SetOption("subtitleBlue", 0.6)
    ctx.addon.SetOption("subtitleBrackets", false)
    equal(label.fontSize, 18)
    equal(label.point[5], -7)
    equal(label.textColor[1], 0.2)
    equal(label.textColor[2], 0.4)
    equal(label.textColor[3], 0.6)
    equal(label.text, "Guild")
    unit.party = true
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(label.shown, false)
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    local _, nextFrame = ctx:unit("nameplate2", { guild = "Next" }, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(nextFrame.extraRegions[1].text, "Next")
    equal(nextFrame.extraRegions[1].fontSize, 18)
    ctx.addon.RestoreDefaults()
    equal(nextFrame.extraRegions[1].shown, false)
    ctx.addon.SetOption("showGuild", true)
    equal(nextFrame.extraRegions[1].text, "<Next>")
    equal(nextFrame.extraRegions[1].fontSize, 12)
    equal(nextFrame.extraRegions[1].point[5], -2)
end)

test("native subtitle colour swatch previews, saves across reload and keeps exact defaults", function()
    local ctx = Context()
    local L = ctx.addon.L
    ctx:emit("PLAYER_ENTERING_WORLD")
    local swatch = ctx:widget(L.UI_SUBTITLE_COLOR)
    equal(swatch.kind, "color")
    equal(swatch.value, "ffb3d9b3")
    equal(swatch:IsEnabled(), false, "the colour waits for an active subtitle")
    equal(ctx:widget(L.UI_SUBTITLE_COLOR_DEFAULT):IsEnabled(), false)
    ctx:click(L.UI_GUILD)
    local _, frame = ctx:unit("nameplate1", { guild = "Guild" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:flush()
    equal(swatch:IsEnabled(), true)
    equal(ctx:widget(L.UI_SUBTITLE_COLOR_DEFAULT):IsEnabled(), true)
    ctx.addon.SetMetricsEnabled(true)
    ctx.addon.ResetMetrics()
    local writes = #ctx.writes
    ctx.combat = true
    swatch:SetValue("ff336699")
    equal(ctx.addon.GetMetrics().fullUpdates, 1, "one reconciliation per colour change")
    equal(#ctx.writes, writes, "colour previews require no CVar writes")
    for index, byte in ipairs({ 0x33, 0x66, 0x99 }) do
        equal(frame.extraRegions[1].textColor[index], byte / 255)
    end
    local notifications = swatch.notifications
    ctx:flush()
    equal(swatch.notifications, notifications, "the swatch's own change is not replayed")
    for _, invalid in ipairs({ "zz", "ffgg0000", "ff12345" }) do
        swatch:SetValue(invalid)
        ctx:flush()
        equal(swatch.value, "ff336699", "invalid colours are refused: " .. invalid)
    end
    equal(ctx.addon.GetOptions().subtitleRed, 0x33 / 255)
    swatch:SetValue("FFB3D9B3")
    local db = ctx.addon.GetOptions()
    equal(db.subtitleRed, 0.7, "the default hex restores the exact default")
    equal(db.subtitleGreen, 0.85)
    equal(db.subtitleBlue, 0.7)
    swatch:SetValue("ff336699")
    local reload = Context(ctx)
    equal(reload.addon.GetOptions().subtitleRed, 0x33 / 255)
    equal(reload.addon.GetOptions().subtitleGreen, 0x66 / 255)
    equal(reload.addon.GetOptions().subtitleBlue, 0x99 / 255)
end)

test("subtitle colour default keeps other preferences and every reset reaches the swatch", function()
    local ctx = Context()
    local L = ctx.addon.L
    ctx.addon.SetOption("showGuild", true)
    ctx.addon.SetOption("subtitleSize", 18)
    ctx.addon.SetOption("subtitleOffset", 7)
    ctx.addon.SetOption("subtitleBrackets", false)
    ctx.addon.SetSubtitleColor(0.2, 0.4, 0.6)
    local swatch = ctx:widget(L.UI_SUBTITLE_COLOR)
    equal(swatch.value, "ff336699")
    ctx:click(L.UI_SUBTITLE_COLOR_DEFAULT)
    ctx:flush()
    equal(swatch.value, "ffb3d9b3")
    local db = ctx.addon.GetOptions()
    equal(db.subtitleRed, 0.7)
    equal(db.subtitleGreen, 0.85)
    equal(db.subtitleBlue, 0.7)
    equal(db.subtitleSize, 18)
    equal(db.subtitleOffset, 7)
    equal(db.subtitleBrackets, false)
    equal(db.showGuild, true)
    ctx.addon.SetSubtitleColor(0.2, 0.4, 0.6)
    ctx.addon.SetProfile("global")
    ctx.addon.SetSubtitleColor(0, 0.2, 1)
    ctx:flush()
    equal(swatch.value, "ff0033ff", "profile values reach the swatch")
    ctx.addon.SetProfile("character")
    ctx:flush()
    equal(swatch.value, "ff336699")
    ctx:defaults(L.UI_PAGE_APPEARANCE)
    ctx:flush()
    equal(swatch.value, "ffb3d9b3", "native defaults reset the colour")
    equal(ctx.addon.GetOptions().subtitleRed, 0.7)
    equal(ctx.addon.GetOptions().subtitleSize, 12)
end)

test("the colour picker edits only the profile that opened it and ends with outside changes", function()
    local ctx = Context()
    local L = ctx.addon.L
    ctx:emit("PLAYER_ENTERING_WORLD")
    equal(ctx.pickerHooks, 1)
    ctx.addon.SetOption("showGuild", true)
    ctx.addon.SetSubtitleColor(0.2, 0.4, 0.6)
    ctx.addon.SetProfile("global")
    ctx.addon.SetSubtitleColor(0, 0.2, 1)
    ctx.addon.SetProfile("character")
    local swatch, picker = ctx:widget(L.UI_SUBTITLE_COLOR), ctx.picker
    swatch:Click()
    equal(picker:IsShown(), true)
    picker:SetColorRGB(1, 0, 0)
    equal(ctx.addon.GetOptions().subtitleRed, 1, "live preview")
    ctx:click(L.UI_PROFILE_GLOBAL)
    equal(ctx.addon.GetProfile(), "global")
    picker:Cancel()
    local global = ctx.env.SmartFriendlyNameplatesGlobalDB.profile
    equal(global.subtitleRed, 0, "Cancel never writes into another profile")
    equal(global.subtitleGreen, 0.2)
    equal(global.subtitleBlue, 1)
    equal(ctx.env.SmartFriendlyNameplatesDB.subtitleRed, 1, "the preview stays in its own profile")

    swatch:Click()
    picker:SetColorRGB(0, 1, 0)
    ctx.addon.SetProfile("character")
    ctx:flush()
    equal(picker:IsShown(), false, "a profile switch ends the preview")
    equal(global.subtitleRed, 0)
    equal(global.subtitleGreen, 1)

    swatch:Click()
    picker:SetColorRGB(0, 0, 1)
    ctx:flush()
    equal(picker:IsShown(), true, "the picker's own changes keep it open")
    picker:Okay()
    ctx:flush()
    equal(ctx.addon.GetOptions().subtitleBlue, 1)
    equal(ctx.addon.GetOptions().subtitleRed, 0)
    swatch:Click()
    picker:SetColorRGB(1, 1, 1)
    picker:Cancel()
    ctx:flush()
    equal(ctx.addon.GetOptions().subtitleRed, 0, "Cancel restores the opening colour")
    equal(swatch.value, "ff0000ff")

    for _, preview in ipairs({ { 1, 0, 1 }, { 0.7, 0.85, 0.7 } }) do
        ctx.addon.SetSubtitleColor(0, 0, 1)
        ctx:flush()
        swatch:Click()
        picker:SetColorRGB(preview[1], preview[2], preview[3])
        ctx:click(L.UI_SUBTITLE_COLOR_DEFAULT)
        equal(picker:IsShown(), false, "the colour Default button ends the preview at once")
        equal(ctx.addon.GetOptions().subtitleRed, 0.7)
        ctx.addon.SetSubtitleColor(0, 0, 1)
        ctx:flush()
        swatch:Click()
        picker:SetColorRGB(preview[1], preview[2], preview[3])
        ctx:defaults(L.UI_PAGE_APPEARANCE)
        equal(picker:IsShown(), false, "the game's Defaults end the preview, even on the default colour")
        equal(ctx.addon.GetOptions().subtitleRed, 0.7)
        ctx.addon.SetOption("showGuild", true)
        ctx.addon.SetSubtitleColor(0, 0, 1)
        ctx:flush()
        swatch:Click()
        picker:SetColorRGB(preview[1], preview[2], preview[3])
        ctx:click(L.UI_DEFAULTS)
        equal(picker:IsShown(), false, "Restore defaults ends the preview at once")
        ctx.addon.SetOption("showGuild", true)
        ctx.addon.SetSubtitleColor(0, 0, 1)
        ctx:flush()
        swatch:Click()
        picker:SetColorRGB(preview[1], preview[2], preview[3])
        ctx:defaultsAll()
        equal(picker:IsShown(), false, "the game's Defaults for all settings end the preview")
        ctx.addon.SetOption("showGuild", true)
    end

    ctx:flush()
    swatch:Click()
    picker:SetColorRGB(1, 0, 0)
    local pooled = swatch
    ctx:renderSettings()
    equal(pooled.released, true)
    equal(picker:IsShown(), false, "a released swatch row ends the preview")
    swatch = ctx:widget(L.UI_SUBTITLE_COLOR)
    -- Blizzard pools the row: it may return for another colour setting, then for ours.
    local other = { value = "ff00ff00" }
    function other:GetValue() return self.value end
    function other:SetValue(value) self.value = value end
    pooled.setting = other
    pooled:Click()
    pooled:Release()
    equal(picker:IsShown(), true, "another setting's picker survives the pooled row's release")
    picker:Hide()
    pooled.setting = swatch.setting
    pooled:Click()
    equal(picker:IsShown(), true)
    pooled:Release()
    equal(picker:IsShown(), false, "the release hook still works when the row returns")

    swatch:Click()
    picker:SetupColorPickerAndShow({ r = 0, g = 0, b = 0, swatchFunc = function() end })
    ctx.addon.SetProfile("global")
    ctx:flush()
    equal(picker:IsShown(), true, "another addon's picker stays open")
end)

test("a greyed-out subtitle colour neither opens the picker nor saves edits", function()
    local ctx = Context()
    local L = ctx.addon.L
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx.addon.SetSubtitleColor(0.2, 0.4, 0.6)
    local swatch, picker = ctx:widget(L.UI_SUBTITLE_COLOR), ctx.picker
    equal(swatch:IsEnabled(), false)
    swatch:Click()
    equal(picker:IsShown(), false, "Blizzard's swatch has no disabled state; the addon closes it")
    swatch:SetValue("ff112233")
    ctx:flush()
    equal(swatch.value, "ff336699")
    equal(ctx.addon.GetOptions().subtitleRed, 0.2)
    swatch:SetValue("ffb3d9b3")
    equal(ctx.addon.GetOptions().subtitleRed, 0.7, "defaults still apply while greyed out")
    ctx:click(L.UI_GUILD)
    ctx:flush()
    swatch:Click()
    equal(picker:IsShown(), true)
    ctx:click(L.UI_GUILD)
    ctx:flush()
    equal(picker:IsShown(), false, "losing the last subtitle ends the preview")
end)

test("numeric preferences reject invalid values and repair malformed saved data", function()
    local ctx = Context()
    for key, values in pairs({
        nameSize = { 7, 33, false, "18", 0 / 0, math.huge },
        nameOffset = { -31, 31, false, "10", 0 / 0, math.huge },
        subtitleSize = { 7, 25, false, "18", 0 / 0, math.huge },
        subtitleOffset = { -1, 13, false, "4" },
        subtitleRed = { -0.1, 1.1, "0.5" },
    }) do
        local original = ctx.addon.GetOptions()[key]
        for _, value in ipairs(values) do
            ctx.addon.SetOption(key, value)
            equal(ctx.addon.GetOptions()[key], original, key)
        end
    end
    local reload = Context({ env = { SmartFriendlyNameplatesDB = {
        nameSize = 0 / 0, nameOffset = -31,
        subtitleSize = -100, subtitleOffset = math.huge, subtitleBlue = 0 / 0,
    } } })
    equal(reload.addon.GetOptions().subtitleSize, 12)
    equal(reload.addon.GetOptions().nameSize, 12)
    equal(reload.addon.GetOptions().nameOffset, 0)
    equal(reload.addon.GetOptions().subtitleOffset, 2)
    equal(reload.addon.GetOptions().subtitleBlue, 0.7)
end)

test("optional performance counters measure operations and can be reset independently of profiles", function()
    local ctx = Context()
    equal(ctx.addon.MetricsEnabled(), false)
    ctx.addon.SetMetricsEnabled(true)
    local _, frame = ctx:unit("nameplate1", { class = "MAGE" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local metrics = ctx.addon.GetMetrics()
    assert(metrics.updates >= 1)
    assert(metrics.alphaWrites >= 1)
    assert(metrics.colorWrites >= 1)
    ctx.addon.ResetMetrics()
    ctx:tick()
    metrics = ctx.addon.GetMetrics()
    assert(metrics.updates >= 1)
    equal(metrics.alphaWrites, 0)
    equal(metrics.colorWrites, 0)
    equal(BarVisible(frame), 0)
    ctx.addon.SetMetricsEnabled(false)
    ctx.addon.ResetMetrics()
    ctx:tick()
    equal(ctx.addon.GetMetrics().updates, 0)
    equal(ctx.addon.GetOptions().metricsEnabled, nil, "instrumentation is session-only")
end)

test("explanations distinguish visibility rules and report remains safe for restricted units", function()
    local ctx = Context()
    local unit, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local idle = ctx.addon.ExplainUnit("nameplate1")
    assert(type(idle) == "string" and idle ~= "")
    unit.party = true
    ctx:emit("GROUP_ROSTER_UPDATE")
    local grouped = ctx.addon.ExplainUnit("nameplate1")
    assert(type(grouped) == "string" and grouped ~= idle)
    ctx.target = "nameplate1"
    local report = ctx.addon.BuildReport()
    assert(type(report) == "string" and report:find(ctx.addon.VERSION, 1, true))
    assert(report:find("nameplateShowFriendlyPlayers", 1, true))
    unit.party, unit.combat = SECRET, API_ERROR
    assert(pcall(ctx.addon.BuildReport))
    equal(ctx.healthReads, 0)
    equal(frame.alpha, 1)
end)

test("copyable report dialog opens with current text and escape releases keyboard focus", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx.addon.ShowReport()
    local dialog = ctx.env.SmartFriendlyNameplatesReport
    assert(dialog and dialog:IsShown())
    local edit
    for _, widget in ipairs(ctx.widgets) do
        if widget.kind == "EditBox" and widget.text and widget.text:find(ctx.addon.VERSION, 1, true) then edit = widget end
    end
    assert(edit and edit.multiline and edit.highlighted and edit.focused)
    edit.scripts.OnEscapePressed(edit)
    equal(dialog:IsShown(), false)
    equal(edit.focused, false)
end)

test("known guardian owner is revalidated with one lookup instead of rescanning the raid", function()
    local ctx = Context()
    ctx.addon.SetOption("includeMinions", true)
    ctx.groupMembers, ctx.inRaid = 40, true
    local unit, frame = ctx:unit("nameplate1", { player = false, minion = true, owner = "raid40" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(ctx.ownerChecks, 40)
    equal(BarVisible(frame), 1)
    local checks = ctx.ownerChecks
    ctx:tick()
    equal(ctx.ownerChecks - checks, 1, "a cached owner still gets a fresh safety check")
    equal(BarVisible(frame), 1)
    unit.owner = "outsideGroup"
    ctx:tick()
    equal(BarVisible(frame), 0, "ownership changes invalidate a previous success")
    unit.owner = SECRET
    ctx:tick()
    equal(BarVisible(frame), 1, "an inaccessible owner is never treated as outside the group")
    unit.owner = "raid40"
    ctx:tick()
    equal(BarVisible(frame), 1)
    ctx.groupMembers = 2
    ctx:emit("GROUP_ROSTER_UPDATE")
    equal(BarVisible(frame), 0, "removed group tokens cannot satisfy a cached match")
end)

test("unit flag events preserve NPC title cache and missing-title retry throttle", function()
    local ctx = Context()
    ctx.addon.SetOption("includeNPCs", true)
    local _, frame = ctx:unit("nameplate1", { player = false, tooltip = NPCTooltip("Vendor") })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(ctx.tooltipReads, 1)
    for _ = 1, 4 do
        ctx:emit("UNIT_FLAGS", "nameplate1")
        ctx:emit("UNIT_FLAGS", "unrelatedUnit")
        ctx:tick()
    end
    equal(ctx.tooltipReads, 1, "a cached title does not depend on combat flags")
    equal(frame.extraRegions[1].text, "<Vendor>")
    local unit = ctx.units.nameplate1
    unit.tooltip = NPCTooltip(nil)
    ctx:emit("UNIT_NAME_UPDATE", "nameplate1")
    equal(ctx.tooltipReads, 2, "name changes legitimately invalidate the title")
    for _ = 1, 4 do ctx:emit("UNIT_FLAGS", "nameplate1"); ctx:tick() end
    equal(ctx.tooltipReads, 2, "flag events do not bypass the retry delay for a missing title")
end)

test("a native child added while filtered is hidden and retains its own restoration alpha", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local child = { alpha = 0.6 }
    function child:IsForbidden() return false end
    function child:GetAlpha() return self.alpha end
    function child:SetAlpha(value) self.alpha = value end
    local originalChildren = frame.GetChildren
    function frame:GetChildren() return child, originalChildren(self) end
    ctx:tick()
    equal(child.alpha, 0, "new native regions must not escape optimized updates")
    ctx:command("off")
    equal(child.alpha, 0.6, "the original alpha is captured at discovery")
    equal(frame.name.shown, true)
end)

test("new controls use live profile values and render localized effective states", function()
    for _, locale in ipairs(clientLocales) do
        local ctx = Context(nil, { locale = locale })
        local L = ctx.addon.L
        ctx:emit("PLAYER_ENTERING_WORLD")
        assert(ctx:hasText(L.UI_SUBTITLE_COLOR))
        assert(ctx:widget(L.UI_SUBTITLE_COLOR_DEFAULT))
        assert(ctx:hasText(L.UI_AUTO_SETUP))
        assert(ctx:hasText(L.HEALTH_READY))
        ctx:click(L.UI_FOCUS)
        equal(ctx.addon.GetOptions().showFocus, true)
        ctx:click(L.UI_MOUSEOVER)
        equal(ctx.addon.GetOptions().showMouseover, true)
        ctx:click(L.UI_METRICS)
        equal(ctx.addon.MetricsEnabled(), true)
        local slider = ctx:slider(L.UI_SUBTITLE_SIZE)
        equal(slider.minimum, 8)
        equal(slider.maximum, 24)
        slider:SetValue(16)
        equal(ctx.addon.GetOptions().subtitleSize, 12, "subtitle size waits for an active subtitle")
        ctx:click(L.UI_GUILD)
        ctx:flush()
        slider:SetValue(16)
        equal(ctx.addon.GetOptions().subtitleSize, 16)
        ctx.cvars.nameplateShowFriendlyPlayers = "0"
        ctx:emit("CVAR_UPDATE", "nameplateShowFriendlyPlayers", "0")
        assert(ctx:hasText(L.HEALTH_CONFLICT))
        ctx:click(L.UI_REPAIR)
        assert(ctx:hasText(L.HEALTH_READY))
        ctx:click(L.UI_COPY_GLOBAL)
        equal(ctx.env.SmartFriendlyNameplatesGlobalDB.profile.subtitleSize, 16)
    end
end)

test("disabling a failed plate reports disabled after successful visual restoration", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    local _, frame = ctx:unit("nameplate1")
    local nativeSetAlpha = frame.decoration.SetAlpha
    frame.decoration.SetAlpha = function(self, alpha)
        if alpha == 0 then error("temporary hide refusal") end
        nativeSetAlpha(self, alpha)
    end
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(ctx.addon.GetHealthState(), "error")
    ctx:command("off")
    equal(ctx.addon.GetHealthState(), "disabled")
    equal(BarVisible(frame), 1)
end)

test("appearance-only changes in combat do not invent pending game settings", function()
    local ctx = Context()
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx.addon.SetOption("showGuild", true)
    local _, frame = ctx:unit("nameplate1", { guild = "Example" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx.combat = true
    local writes = #ctx.writes
    ctx.addon.SetOption("customNameSize", true)
    ctx.addon.SetOption("nameSize", 20)
    equal(frame.name.fontSize, 20)
    ctx.addon.SetOption("subtitleRed", 0.2)
    ctx.addon.SetOption("showFocus", true)
    equal(#ctx.writes, writes)
    local _, pending = ctx.addon.GetOptions()
    equal(pending, false)
    equal(ctx.addon.GetHealthState(), "ready")
    equal(frame.extraRegions[1].textColor[1], 0.2)
    ctx.cvars.nameplateShowFriendlyPlayers = nil
    ctx:emit("CVAR_UPDATE", "nameplateShowFriendlyPlayers")
    ctx.addon.SetOption("subtitleGreen", 0.3)
    equal(ctx.addon.GetHealthState(), "unavailable", "unavailable is distinct from waiting for combat")
end)

test("repair preserves forbidden observations and missing plates are diagnosed explicitly", function()
    local ctx = Context()
    local _, _, protected = ctx:unit("nameplate1")
    protected.forbidden = true
    ctx:emit("FORBIDDEN_NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(ctx.addon.ExplainUnit("nameplate1"), "forbidden")
    ctx.addon.Repair()
    equal(ctx.addon.ExplainUnit("nameplate1"), "forbidden")
    local report = ctx.addon.BuildReport()
    assert(report:find(ctx.addon.L.REASON_FORBIDDEN, 1, true))
    ctx:unit("target")
    equal(ctx.addon.ExplainUnit("target"), "no-plate")
    ctx:emit("FORBIDDEN_NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(ctx.addon.ExplainUnit("nameplate1"), "no-plate")
end)

test("name-only font sizing is opt-in and independent of colours and subtitles", function()
    local ctx = Context()
    ctx.addon.SetOption("nameSize", 20)
    ctx.addon.SetOption("classColorsOnly", false)
    ctx.addon.SetOption("showGuild", true)
    ctx.addon.SetOption("subtitleSize", 16)
    local _, frame = ctx:unit("nameplate1", { guild = "Example" })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    equal(frame.name.fontWrites, 0, "existing profiles retain native sizing")
    ctx.addon.SetOption("customNameSize", true)
    equal(frame.name.fontSize, 20)
    equal(frame.extraRegions[1].fontSize, 16)
    equal(frame.name.fontFlags, "OUTLINE")
    equal(BarVisible(frame), 0)
    local writes = frame.name.fontWrites
    ctx:tick()
    ctx:nativeNameUpdate(frame)
    ctx:nativeLayout(frame, "Large")
    equal(frame.name.fontWrites, writes, "unchanged names need no font writes")
    ctx.addon.SetOption("nameSize", 22)
    equal(frame.name.fontSize, 22)
    ctx.addon.SetOption("customNameSize", false)
    equal(frame.name.fontSize, 12)
    equal(frame.extraRegions[1].fontSize, 16)
end)

test("normalized font heights do not replace the native size or trigger repeated writes", function()
    for _, exit in ipairs({ "uncheck", "group", "combat", "off" }) do
        local ctx = Context()
        ctx.addon.SetOption("customNameSize", true)
        ctx.addon.SetOption("nameSize", 20)
        local unit, frame = ctx:unit("nameplate1")
        local nativeSetFont = frame.name.SetFont
        frame.name.SetFont = function(self, path, size, flags)
            return nativeSetFont(self, path, size * 1.000001, flags)
        end
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        local writes = frame.name.fontWrites
        for _ = 1, 5 do ctx:tick(); ctx:nativeNameUpdate(frame) end
        equal(frame.name.fontWrites, writes, "GetFont need not equal the requested height")
        if exit == "uncheck" then ctx.addon.SetOption("customNameSize", false)
        elseif exit == "off" then ctx:command("off")
        else
            if exit == "group" then unit.party = true else unit.combat = true end
            ctx:tick()
        end
        assert(math.abs(frame.name.fontSize - 12) < 0.001, exit .. " must restore the native size")
        if exit ~= "uncheck" then equal(BarVisible(frame), 1, exit) end
    end
end)

test("native layout-derived font heights do not become the restoration baseline", function()
    for _, hookAvailable in ipairs({ true, false }) do
        local ctx = Context()
        ctx.failLayoutHook = not hookAvailable
        ctx.addon.SetOption("customNameSize", true)
        ctx.addon.SetOption("nameSize", 20)
        local unit, frame = ctx:unit("nameplate1")
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        ctx.deriveFontHeight = true
        for _, style in ipairs({ "Large", "Block", "Default" }) do
            ctx:nativeLayout(frame, style)
            ctx:tick()
            equal(frame.name.fontSize, 20)
        end
        ctx.addon.SetOption("customNameSize", false)
        equal(frame.name.fontSize, 12, "unchecking restores the pre-custom size")
        ctx.addon.SetOption("customNameSize", true)
        -- Switch to a full bar in the same native layout update, before any
        -- name-only update can observe the derived custom height.
        unit.party = true
        ctx:nativeLayout(frame, "Large")
        ctx:tick()
        equal(frame.name.fontSize, 12, "group bars restore the pre-custom size")
    end
end)

test("genuine native size changes update the restoration baseline", function()
    local ctx = Context()
    ctx.env.NamePlateSetupOptions.healthBarFontHeight = 12
    ctx.addon.SetOption("customNameSize", true)
    ctx.addon.SetOption("nameSize", 20)
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx.env.NamePlateSetupOptions.healthBarFontHeight = 16
    frame.name:SetFont(frame.name.fontPath, 16, frame.name.fontFlags)
    ctx:nativeLayout(frame, "Block")
    equal(frame.name.fontSize, 20)
    ctx.addon.SetOption("customNameSize", false)
    equal(frame.name.fontSize, 16, "restore the newly selected Blizzard size")
end)

test("each player visibility rule restores native font size with full bars", function()
    for _, rule in ipairs({ "group", "combat", "target", "focus", "mouseover" }) do
        local ctx = Context()
        ctx.addon.SetOption("customNameSize", true)
        ctx.addon.SetOption("nameSize", 20)
        local unit, frame = ctx:unit("nameplate1")
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(frame.name.fontSize, 20)
        if rule == "group" then unit.party = true
        elseif rule == "combat" then unit.combat = true
        else
            ctx[rule] = "nameplate1"
            ctx.addon.SetOption(rule == "target" and "showTarget" or rule == "focus" and "showFocus" or "showMouseover", true)
        end
        ctx:tick()
        equal(BarVisible(frame), 1, rule)
        equal(frame.name.fontSize, 12, rule)
        equal(frame.name.fontPath, "Fonts/FRIZQT__.TTF")
        equal(frame.name.fontFlags, "OUTLINE")
    end
end)

test("name font sizing covers eligible minions and NPCs without changing full bars", function()
    local ctx = Context()
    ctx.addon.SetOption("customNameSize", true)
    ctx.addon.SetOption("nameSize", 21)
    ctx.addon.SetOption("includeMinions", true)
    ctx.addon.SetOption("includeNPCs", true)
    local _, pet = ctx:unit("nameplate1", { player = false, minion = true })
    local _, npc = ctx:unit("nameplate2", { player = false })
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(pet.name.fontSize, 21)
    equal(npc.name.fontSize, 21)
    ctx.target = "nameplate2"
    ctx.addon.SetOption("npcShowTarget", true)
    equal(npc.name.fontSize, 12)
    ctx.target = nil
    ctx:tick()
    equal(npc.name.fontSize, 21)
    ctx.addon.SetOption("showNPCBars", true)
    equal(npc.name.fontSize, 12)
    equal(pet.name.fontSize, 21)
    ctx.addon.SetOption("includeMinions", false)
    equal(pet.name.fontSize, 12)
end)

test("native font updates are repaired and the latest native size is restored", function()
    for _, update in ipairs({ "name", "layout", "poll" }) do
        local ctx = Context()
        ctx.addon.SetOption("customNameSize", true)
        ctx.addon.SetOption("nameSize", 20)
        local _, frame = ctx:unit("nameplate1")
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        frame.name:SetFont("Fonts/NEW.TTF", 15, "THICKOUTLINE")
        if update == "name" then ctx:nativeNameUpdate(frame)
        elseif update == "layout" then ctx:nativeLayout(frame, "Block")
        else ctx:tick() end
        equal(frame.name.fontSize, 20, update)
        ctx:command("off")
        equal(frame.name.fontSize, 15, update)
        equal(frame.name.fontPath, "Fonts/NEW.TTF")
        equal(frame.name.fontFlags, "THICKOUTLINE")
    end
end)

test("restoration preserves newer native paths flags and unobserved font sizes", function()
    for _, nativeSize in ipairs({ 20, 17 }) do
        local ctx = Context()
        ctx.addon.SetOption("customNameSize", true)
        ctx.addon.SetOption("nameSize", 20)
        local _, frame = ctx:unit("nameplate1")
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        frame.name:SetFont("Fonts/NEW.TTF", nativeSize, "MONOCHROME")
        ctx:command("off")
        equal(frame.name.fontSize, nativeSize == 20 and 12 or nativeSize)
        equal(frame.name.fontPath, "Fonts/NEW.TTF")
        equal(frame.name.fontFlags, "MONOCHROME")
    end
end)

test("name font sizing restores on plate removal and pooled frame reuse", function()
    local ctx = Context()
    ctx.addon.SetOption("customNameSize", true)
    ctx.addon.SetOption("nameSize", 20)
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    equal(frame.name.fontSize, 12)
    ctx:unit("nameplate2", {}, frame)
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate2")
    equal(frame.name.fontSize, 20)
    ctx:unit("nameplate3", { friendly = false }, frame)
    ctx:nativeNameUpdate(frame)
    equal(frame.name.fontSize, 12, "enemy reuse restores before its removal event")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate3")
    equal(frame.name.fontSize, 12)
end)

test("restricted or malformed font reads skip sizing without pausing filtering", function()
    local fontReads = {
        function() error("restricted font") end,
        function() return SECRET, 12, "" end,
        function() return "Fonts/FRIZQT__.TTF", SECRET, "" end,
        function() return "Fonts/FRIZQT__.TTF", 12, SECRET end,
        function() return nil, nil, nil end,
        function() return "", 12, "" end,
        function() return "Fonts/FRIZQT__.TTF", 0 / 0, "" end,
        function() return "Fonts/FRIZQT__.TTF", math.huge, "" end,
        function() return "Fonts/FRIZQT__.TTF", -1, "" end,
    }
    for _, read in ipairs(fontReads) do
        local ctx = Context()
        ctx.addon.SetOption("customNameSize", true)
        ctx.addon.SetOption("nameSize", 20)
        local _, frame = ctx:unit("nameplate1")
        local nativeRead = frame.name.GetFont
        frame.name.GetFont = read
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        equal(frame.name.fontWrites, 0)
        equal(BarVisible(frame), 0)
        equal(#ctx.messages, 0)
        assert(ctx.addon.BuildReport():find("nameFontSize=unavailable", 1, true))
        frame.name.GetFont = nativeRead
        ctx:tick()
        equal(frame.name.fontSize, 20, "retry once the font becomes readable")
    end
end)

test("font write failures restore earlier overrides and pause repeated attempts", function()
    for _, failure in ipairs({ "false", "error", "partial" }) do
        local ctx = Context()
        ctx.addon.SetOption("customNameSize", true)
        ctx.addon.SetOption("nameSize", 20)
        local _, frame = ctx:unit("nameplate1")
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        local nativeSetFont = frame.name.SetFont
        frame.name.SetFont = function(self, path, size, flags)
            if size == 22 then
                if failure == "partial" then nativeSetFont(self, path, size, flags) end
                if failure == "false" then return false end
                error("font refused")
            end
            return nativeSetFont(self, path, size, flags)
        end
        ctx.addon.SetOption("nameSize", 22)
        equal(frame.name.fontSize, 12, failure)
        equal(BarVisible(frame), 1)
        equal(ctx.addon.ExplainUnit("nameplate1"), "failed")
        local writes = frame.name.fontWrites
        ctx:tick()
        equal(frame.name.fontWrites, writes)
        frame.name.SetFont = nativeSetFont
        ctx.addon.Repair()
        equal(frame.name.fontSize, 22)
    end
end)

test("pending font restoration retries after disable removal and failed plates", function()
    for _, exit in ipairs({ "disable", "remove", "failed" }) do
        local ctx = Context()
        ctx.addon.SetOption("customNameSize", true)
        ctx.addon.SetOption("nameSize", 20)
        local _, frame = ctx:unit("nameplate1")
        ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
        local nativeGetFont = frame.name.GetFont
        frame.name.GetFont = function() return SECRET, SECRET, SECRET end
        if exit == "disable" then ctx:command("off")
        elseif exit == "remove" then ctx:emit("NAME_PLATE_UNIT_REMOVED", "nameplate1")
        else
            frame.decoration.alpha = 1
            frame.decoration.SetAlpha = function() error("visual failure") end
            ctx:tick()
        end
        equal(frame.name.fontSize, 20, "unreadable font must not be changed")
        frame.name.GetFont = nativeGetFont
        ctx:tick()
        equal(frame.name.fontSize, 12, exit)
        local writes = frame.name.fontWrites
        ctx:tick()
        equal(frame.name.fontWrites, writes, "successful restoration clears the retry")
    end
end)

test("name font options survive profile switches copies reload and reset", function()
    local ctx = Context()
    local _, frame = ctx:unit("nameplate1")
    ctx:emit("NAME_PLATE_UNIT_ADDED", "nameplate1")
    ctx.addon.SetOption("customNameSize", true)
    ctx.addon.SetOption("nameSize", 20)
    ctx.addon.CopyProfile("global")
    ctx.addon.SetProfile("global")
    equal(frame.name.fontSize, 20)
    ctx.addon.SetOption("nameSize", 24)
    ctx.addon.SetProfile("character")
    equal(frame.name.fontSize, 20)
    ctx.addon.SetProfile("global")
    equal(frame.name.fontSize, 24)
    local reload = Context(ctx)
    equal(reload.addon.GetOptions().nameSize, 24)
    equal(reload.addon.GetOptions().customNameSize, true)
    ctx.addon.RestoreDefaults()
    equal(frame.name.fontSize, 12)
    equal(ctx.addon.GetOptions().customNameSize, false)
    equal(ctx.env.SmartFriendlyNameplatesDB.nameSize, 20, "reset changes only the active profile")
end)

test("localized name size slider shows its prerequisites and changes only names", function()
    for _, locale in ipairs(clientLocales) do
        local ctx = Context(nil, { locale = locale })
        ctx:emit("PLAYER_ENTERING_WORLD")
        local L = ctx.addon.L
        local slider = ctx:slider(L.UI_NAME_SIZE)
        equal(slider.alpha, 0.5)
        local title, body = slider:Tooltip()
        equal(title, L.UI_NAME_SIZE)
        equal(body:find(L.UI_CUSTOM_NAME_SIZE_DESC, 1, true), 1)
        assert(body:find(L.UI_REQUIRES_NAME_SIZE, 1, true), locale .. " prerequisite in the tooltip")
        slider:SetValue(19)
        equal(ctx.addon.GetOptions().nameSize, 12, locale .. " a greyed-out slider ignores input")
        ctx:click(L.UI_CUSTOM_NAME_SIZE)
        ctx:flush()
        equal(slider.alpha, 1)
        equal(select(2, slider:Tooltip()), L.UI_CUSTOM_NAME_SIZE_DESC, "a met prerequisite is not repeated")
        slider:SetValue(19)
        equal(ctx.addon.GetOptions().nameSize, 19)
        equal(ctx.addon.GetOptions().subtitleSize, 12)
        assert(ctx.addon.BuildReport():find(string.format(L.STATUS_NAME_SIZE, L.VALUE_YES, 19), 1, true))
    end
end)

test("distance controls read live settings without writes on startup refresh profiles or repair", function()
    local ctx = Context()
    ctx.cvars.nameplateMaxDistance = "27.500000"
    ctx.cvars.nameplatePlayerMaxDistance = "23.000000"
    ctx:emit("PLAYER_ENTERING_WORLD")
    ctx.addon.RefreshOptions()
    ctx.addon.SetProfile("global")
    ctx.addon.Repair()
    ctx.addon.RestoreDefaults()
    equal(ctx.addon.GetDistanceState("nameplateMaxDistance").value, 27.5)
    equal(ctx.addon.GetDistanceState("nameplatePlayerMaxDistance").value, 23)
    equal(ctx.addon.CanRestoreDistanceCVars(), false)
    for _, name in ipairs(ctx.writes) do
        assert(name ~= "nameplateMaxDistance" and name ~= "nameplatePlayerMaxDistance", "no automatic distance writes")
    end
end)

test("distance edits are independent and restore original values across reload and profiles", function()
    local ctx = Context()
    equal(ctx.addon.SetDistanceCVar("nameplateMaxDistance", 35), true)
    equal(ctx.cvars.nameplatePlayerMaxDistance, "40.000000")
    ctx.addon.SetDistanceCVar("nameplatePlayerMaxDistance", 30)
    ctx.addon.SetDistanceCVar("nameplateMaxDistance", 25)
    ctx.addon.SetProfile("global")
    ctx.addon.SetOption("enabled", false)
    ctx.addon.RestoreDefaults()
    equal(ctx.cvars.nameplateMaxDistance, "25")
    equal(ctx.cvars.nameplatePlayerMaxDistance, "30")
    local reload = Context(ctx)
    equal(reload.addon.CanRestoreDistanceCVars(), true)
    reload.addon.RestoreDistanceCVars()
    equal(reload.cvars.nameplateMaxDistance, "45.000000")
    equal(reload.cvars.nameplatePlayerMaxDistance, "40.000000")
    equal(reload.addon.CanRestoreDistanceCVars(), false)
    assert(reload.addon.BuildReport():find(string.format(reload.addon.L.STATUS_CVAR,
        "nameplatePlayerMaxDistance", "40"), 1, true))
end)

test("distance writes reject invalid input combat and unavailable or secret settings", function()
    local ctx = Context()
    local count = #ctx.writes
    for _, value in ipairs({ -1, 0, 46, 100, 20.5, "40", math.huge, 0 / 0 }) do
        equal(ctx.addon.SetDistanceCVar("nameplateMaxDistance", value), false)
    end
    equal(ctx.addon.SetDistanceCVar("nameplateShowEnemies", 1), false)
    ctx.combat = true
    ctx:emit("PLAYER_REGEN_DISABLED")
    equal(ctx.addon.GetDistanceState("nameplateMaxDistance").status, "combat")
    equal(ctx.addon.SetDistanceCVar("nameplateMaxDistance", 35), false)
    ctx.addon.RestoreDistanceCVars()
    ctx.combat = false
    ctx.cvars.nameplateMaxDistance = SECRET
    equal(ctx.addon.GetDistanceState("nameplateMaxDistance").status, "unavailable")
    equal(ctx.addon.SetDistanceCVar("nameplateMaxDistance", 35), false)
    ctx.cvars.nameplateMaxDistance = nil
    equal(ctx.addon.SetDistanceCVar("nameplateMaxDistance", 35), false)
    ctx.cvars.nameplateMaxDistance = "not a number"
    equal(ctx.addon.GetDistanceState("nameplateMaxDistance").canEdit, false)
    equal(#ctx.writes, count)
end)

test("distance readback handles normalization limits delayed events failures and recovery", function()
    local ctx = Context()
    local setter = ctx.env.C_CVar.SetCVar
    ctx.env.C_CVar.SetCVar = function(name, value)
        setter(name, string.format("%.6f", math.min(tonumber(value), 30)))
    end
    equal(ctx.addon.SetDistanceCVar("nameplateMaxDistance", 30), true)
    equal(ctx.addon.SetDistanceCVar("nameplateMaxDistance", 40), false)
    ctx:emit("CVAR_UPDATE", "nameplateMaxDistance")
    local state = ctx.addon.GetDistanceState("nameplateMaxDistance")
    equal(state.status, "limited")
    equal(state.requested, 40)
    equal(state.value, 30)
    ctx.failWrite = true
    equal(ctx.addon.SetDistanceCVar("nameplateMaxDistance", 20), false)
    equal(ctx.addon.GetDistanceState("nameplateMaxDistance").status, "limited")
    ctx.env.C_CVar.SetCVar = function() error("blocked") end
    equal(ctx.addon.SetDistanceCVar("nameplateMaxDistance", 20), false)
    equal(ctx.addon.GetDistanceState("nameplateMaxDistance").status, "error")
    ctx.env.C_CVar.SetCVar, ctx.failWrite = setter, false
    ctx.addon.RestoreDistanceCVars()
    equal(ctx.addon.GetDistanceState("nameplateMaxDistance").value, 45)
    equal(ctx.addon.CanRestoreDistanceCVars(), false)
end)

test("distance restoration preserves external edits and retries a failed restoration", function()
    local ctx = Context()
    ctx.addon.SetDistanceCVar("nameplateMaxDistance", 1)
    ctx.addon.SetDistanceCVar("nameplatePlayerMaxDistance", 45)
    ctx.cvars.nameplateMaxDistance = "30"
    ctx:emit("CVAR_UPDATE", "NAMEPLATEMAXDISTANCE")
    equal(ctx.addon.GetDistanceState("nameplateMaxDistance").status, "ready")
    ctx.failWrite = true
    ctx.addon.RestoreDistanceCVars()
    equal(ctx.cvars.nameplateMaxDistance, "30", "preserve an external edit")
    equal(ctx.addon.CanRestoreDistanceCVars(), true)
    ctx.combat = true
    local writes = #ctx.writes
    ctx.addon.RestoreDistanceCVars()
    equal(#ctx.writes, writes)
    ctx.combat, ctx.failWrite = false, false
    ctx.addon.RestoreDistanceCVars()
    equal(ctx.cvars.nameplatePlayerMaxDistance, "40.000000")
    equal(ctx.addon.CanRestoreDistanceCVars(), false)
    ctx.addon.SetDistanceCVar("nameplateMaxDistance", 1)
    ctx.cvars.nameplateMaxDistance = "35"
    ctx.addon.SetDistanceCVar("nameplateMaxDistance", 25)
    ctx.addon.RestoreDistanceCVars()
    equal(ctx.cvars.nameplateMaxDistance, "35", "a later test uses the external setting as its baseline")
end)

test("distance sliders show live values and disable in combat in all locales", function()
    for _, locale in ipairs(clientLocales) do
        local ctx = Context(nil, { locale = locale })
        local L = ctx.addon.L
        local distanceSliders = { ctx:slider(L.UI_DISTANCE_ALL), ctx:slider(L.UI_DISTANCE_PLAYERS) }
        for _, slider in ipairs(distanceSliders) do
            equal(slider.minimum, 1)
            equal(slider.maximum, 45)
        end
        equal(distanceSliders[1]:GetValue(), 45)
        equal(distanceSliders[2]:GetValue(), 40)
        distanceSliders[1]:SetValue(35)
        equal(ctx.cvars.nameplateMaxDistance, "35")
        equal(ctx.cvars.nameplatePlayerMaxDistance, "40.000000")
        ctx:flush()
        equal(distanceSliders[1]:GetValue(), 35)
        equal(distanceSliders[1]:Label(), "35")
        ctx.combat = true
        ctx:emit("PLAYER_REGEN_DISABLED")
        ctx:flush()
        equal(distanceSliders[1]:IsEnabled(), false)
        equal(ctx:widget(L.UI_DISTANCE_RESTORE):IsEnabled(), false)
        assert(ctx:hasText(L.UI_DISTANCE_COMBAT))
        distanceSliders[1]:SetValue(20)
        equal(ctx.cvars.nameplateMaxDistance, "35", "combat blocks distance edits")
        ctx.combat = false
        ctx:emit("PLAYER_REGEN_ENABLED")
        equal(ctx:widget(L.UI_DISTANCE_ALL):IsEnabled(), true)
        ctx:click(L.UI_DISTANCE_RESTORE)
        equal(ctx:widget(L.UI_DISTANCE_ALL):GetValue(), 45)
        ctx.cvars.nameplateMaxDistance = "100"
        local writes = #ctx.writes
        ctx:emit("CVAR_UPDATE", "nameplateMaxDistance")
        ctx:flush()
        equal(distanceSliders[1]:GetValue(), 45, "the thumb stays within the slider")
        equal(distanceSliders[1]:Label(), "45")
        equal(ctx.cvars.nameplateMaxDistance, "100")
        equal(#ctx.writes, writes, "an earlier test value is not overwritten on refresh")
        assert(ctx:hasText(string.format(L.UI_DISTANCE_OUT_OF_RANGE, 100)), "the status shows the stored value")
        ctx.cvars.nameplatePlayerMaxDistance = nil
        ctx:emit("CVAR_UPDATE", "nameplatePlayerMaxDistance")
        ctx:flush()
        equal(distanceSliders[2]:IsEnabled(), false)
        assert(ctx:hasText(L.UI_DISTANCE_UNAVAILABLE))
    end
end)

local function DistanceStatusRow(ctx, title)
    ctx:showSettings()
    ctx:flush()
    local initializers = ctx:page(ctx.addon.L.UI_PAGE_ADVANCED).layout.initializers
    for index, initializer in ipairs(initializers) do
        if initializer.kind == "slider" and initializer:GetName() == title then
            for _, element in ipairs(ctx.elements) do
                if element.initializer == initializers[index + 1] then return element.frame.sfnText.text end
            end
        end
    end
    error("missing distance status: " .. title)
end

test("an out-of-range distance stays visible beside combat and error states", function()
    local ctx = Context()
    local L = ctx.addon.L
    ctx.cvars.nameplateMaxDistance = "80"
    ctx:emit("PLAYER_ENTERING_WORLD")
    local outside = string.format(L.UI_DISTANCE_OUT_OF_RANGE, 80)
    equal(DistanceStatusRow(ctx, L.UI_DISTANCE_ALL), outside)
    equal(DistanceStatusRow(ctx, L.UI_DISTANCE_PLAYERS), L.UI_DISTANCE_STORED)
    ctx.env.C_CVar.SetCVar = function() error("blocked") end
    ctx:slider(L.UI_DISTANCE_ALL):SetValue(40)
    equal(DistanceStatusRow(ctx, L.UI_DISTANCE_ALL), L.UI_DISTANCE_ERROR .. "\n" .. outside)
    ctx.combat = true
    ctx:emit("PLAYER_REGEN_DISABLED")
    equal(DistanceStatusRow(ctx, L.UI_DISTANCE_ALL), L.UI_DISTANCE_COMBAT .. "\n" .. outside)
end)

test("distance labels follow the thumb and the status follows every stored change", function()
    local ctx = Context()
    local L = ctx.addon.L
    ctx.cvars.nameplateMaxDistance = "40.000000"
    ctx:emit("PLAYER_ENTERING_WORLD")
    local slider = ctx:slider(L.UI_DISTANCE_ALL)
    equal(slider:Label(), "40")
    slider:SetValue(39)
    equal(slider:Label(), "39", "the label is formatted before the setting changes")
    equal(ctx.cvars.nameplateMaxDistance, "39")
    ctx:flush()
    equal(slider:Label(), "39")
    for _, stored in ipairs({ "60", "100" }) do
        ctx.cvars.nameplateMaxDistance = stored
        ctx:emit("CVAR_UPDATE", "nameplateMaxDistance")
        ctx:flush()
        equal(slider:GetValue(), 45)
        assert(ctx:hasText(string.format(L.UI_DISTANCE_OUT_OF_RANGE, tonumber(stored))), stored)
    end
    equal(ctx:hasText(string.format(L.UI_DISTANCE_OUT_OF_RANGE, 60)), false, "an unmoved thumb still updates the status")
end)

local function EnterZone(ctx, kind)
    ctx.instanceType = kind
    ctx:emit("PLAYER_ENTERING_WORLD")
end

test("dungeon and raid mode defaults to health bars without extra writes", function()
    local ctx = Context()
    equal(ctx.addon.GetOptions().instanceMode, "bars")
    EnterZone(ctx, "none")
    local writes = #ctx.writes
    EnterZone(ctx, "party")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0")
    equal(ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "0")
    equal(#ctx.writes, writes)
    equal(ctx.addon.GetHealthState(), "ready")
end)

test("names-only mode switches native options in dungeons and raids only", function()
    local ctx = Context()
    ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames = "1"
    EnterZone(ctx, "none")
    equal(ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "0")
    ctx.addon.SetOption("instanceMode", "names")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0", "nothing changes outside instances")
    for _, kind in ipairs({ "party", "raid" }) do
        EnterZone(ctx, kind)
        equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1", kind)
        equal(ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "1", kind .. " native class colours")
        equal(ctx.addon.GetHealthState(), "ready", kind)
        EnterZone(ctx, "none")
        equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0", "leaving " .. kind)
        equal(ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "0", "leaving " .. kind)
    end
    for _, kind in ipairs({ "pvp", "arena", "scenario" }) do
        EnterZone(ctx, kind)
        equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0", "only dungeons and raids switch: " .. kind)
    end
    ctx:command("off")
    equal(ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "1", "original colour setting restored")
end)

test("names-only dungeon mode leaves name colours alone without class colours", function()
    for _, original in ipairs({ "0", "1" }) do
        local ctx = Context()
        ctx.addon.SetOption("classColorsOnly", false)
        ctx.addon.SetOption("instanceMode", "names")
        ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames = original
        EnterZone(ctx, "party")
        equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
        equal(ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, original)
    end
end)

test("disabling or reloading inside a dungeon restores the original values", function()
    for _, original in ipairs({ "0", "1" }) do
        local first = Context()
        first.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = original
        EnterZone(first, "none")
        first.addon.SetOption("instanceMode", "names")
        EnterZone(first, "party")
        equal(first.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
        local reloaded = Context(first)
        EnterZone(reloaded, "party")
        equal(reloaded.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1", "reload keeps names only")
        equal(#reloaded.writes, 0, "reload inside the dungeon writes nothing")
        reloaded:command("off")
        equal(reloaded.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, original, "original " .. original)
        equal(reloaded.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "0")
        equal(reloaded.cvars.nameplateShowFriendlyPlayers, "0")
        equal(next(reloaded.env.SmartFriendlyNameplatesDB.originalCVars), nil)
    end
end)

test("game-setting dungeon mode keeps the player's own values and remembers changes", function()
    local ctx = Context()
    ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = "1"
    ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames = "1"
    EnterZone(ctx, "none")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0")
    ctx.addon.SetOption("instanceMode", "game")
    EnterZone(ctx, "party")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1", "the player's own value returns")
    equal(ctx.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames, "1")
    equal(ctx.addon.GetHealthState(), "ready")
    local messages = #ctx.messages
    ctx.env.C_CVar.SetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits", "0")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0", "manual change is not forced back")
    equal(#ctx.messages, messages, "no conflict warning")
    equal(ctx.addon.GetHealthState(), "ready")
    EnterZone(ctx, "none")
    EnterZone(ctx, "raid")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0", "latest manual value kept")
    ctx.env.C_CVar.SetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits", "1")
    EnterZone(ctx, "none")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0", "outside rules return")
    EnterZone(ctx, "party")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1", "remembered for the next dungeon")
    EnterZone(ctx, "none")
    ctx:command("off")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1", "disabling restores the player's value")
end)

test("dungeon mode changes requested in combat wait until combat ends", function()
    local ctx = Context()
    EnterZone(ctx, "none")
    ctx.addon.SetOption("instanceMode", "names")
    ctx.combat = true
    EnterZone(ctx, "party")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0")
    equal(ctx.addon.GetHealthState(), "combat")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
    equal(ctx.addon.GetHealthState(), "ready")
    ctx.combat = true
    ctx.addon.SetOption("instanceMode", "game")
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0", "release restores the original after combat")
end)

test("zone changes reapply settings only when the dungeon state changes", function()
    local ctx = Context()
    EnterZone(ctx, "none")
    ctx.addon.SetOption("instanceMode", "names")
    ctx.env.C_CVar.SetCVar("nameplateShowFriendlyPlayers", "0")
    local writes = #ctx.writes
    ctx:emit("ZONE_CHANGED_NEW_AREA")
    equal(#ctx.writes, writes, "ordinary zone changes never force manual changes back")
    equal(ctx.cvars.nameplateShowFriendlyPlayers, "0")
    ctx.instanceType = "party"
    ctx:emit("ZONE_CHANGED_NEW_AREA")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
    ctx.instanceType = "none"
    ctx:emit("ZONE_CHANGED_NEW_AREA")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0")
end)

test("unavailable or protected instance information keeps the outside behaviour", function()
    for _, kind in ipairs({ API_ERROR, SECRET, "missing-api" }) do
        local ctx = Context()
        if kind == "missing-api" then ctx.env.IsInInstance = nil end
        ctx.addon.SetOption("instanceMode", "names")
        EnterZone(ctx, kind)
        equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0")
        equal(ctx.addon.InProtectedInstance(), false)
    end
end)

test("dungeon and raid display is a native dropdown that applies immediately", function()
    local ctx = Context()
    local L = ctx.addon.L
    EnterZone(ctx, "party")
    local dropdown = ctx:widget(L.UI_INSTANCE_MODE)
    equal(dropdown.kind, "dropdown")
    local choices = dropdown:Options()
    equal(#choices, 3)
    for index, mode in ipairs({ "bars", "names", "game" }) do
        equal(choices[index].value, mode)
        equal(choices[index].label, L["UI_INSTANCE_" .. mode:upper()])
        equal(choices[index].tooltip, L["UI_INSTANCE_" .. mode:upper() .. "_DESC"])
    end
    equal(dropdown:GetValue(), "bars")
    local title, body = dropdown:Tooltip()
    equal(title, L.UI_INSTANCE_MODE)
    equal(body, L.UI_INSTANCE_HELP)
    dropdown:SetValue("names")
    equal(ctx.addon.GetOptions().instanceMode, "names")
    equal(dropdown:GetValue(), "names")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
    dropdown:SetValue("game")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0", "the player's original value")
    dropdown:SetValue("hide")
    ctx:flush()
    equal(ctx.addon.GetOptions().instanceMode, "game")
    equal(dropdown:GetValue(), "game", "an unknown mode is refused and the dropdown follows")
    ctx.addon.SetOption("instanceMode", "names")
    ctx:flush()
    equal(dropdown:GetValue(), "names", "slash and profile changes reach the dropdown")
    ctx.addon.SetOption("enabled", false)
    ctx:flush()
    equal(dropdown.alpha, 0.5, "dimmed while filtering is disabled")
    assert(select(2, dropdown:Tooltip()):find(L.UI_REQUIRES_FILTERING, 1, true))
    dropdown:SetValue("bars")
    equal(ctx.addon.GetOptions().instanceMode, "names")
    ctx.addon.RestoreDefaults()
    equal(ctx.addon.GetOptions().instanceMode, "bars")
end)

test("invalid dungeon and raid modes are rejected and repaired", function()
    local first = Context()
    first.addon.SetOption("instanceMode", "hide")
    equal(first.addon.GetOptions().instanceMode, "bars")
    first.addon.SetOption("instanceMode", true)
    equal(first.addon.GetOptions().instanceMode, "bars")
    first.addon.SetOption("instanceMode", "game")
    first.env.SmartFriendlyNameplatesDB.instanceMode = "unknown"
    local reloaded = Context(first)
    equal(reloaded.addon.GetOptions().instanceMode, "bars")
end)

test("status and reports include the dungeon and raid mode", function()
    local ctx = Context()
    local L = ctx.addon.L
    ctx.addon.SetOption("instanceMode", "names")
    EnterZone(ctx, "raid")
    assert(ctx.addon.BuildReport():find(string.format(L.STATUS_INSTANCE, L.UI_INSTANCE_NAMES, L.VALUE_YES), 1, true))
    EnterZone(ctx, "none")
    assert(ctx.addon.BuildReport():find(string.format(L.STATUS_INSTANCE, L.UI_INSTANCE_NAMES, L.VALUE_NO), 1, true))
end)

test("a rejected dungeon mode write keeps the original for restoration", function()
    local ctx = Context()
    ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = "1"
    EnterZone(ctx, "none")
    ctx.addon.SetOption("instanceMode", "names")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0")
    ctx.failWrite = true
    EnterZone(ctx, "party")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0")
    equal(ctx.addon.GetHealthState(), "error")
    ctx.failWrite = false
    ctx:command("off")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1", "original restored")
end)

test("settings unreadable in combat are checked again after combat", function()
    local ctx = Context()
    EnterZone(ctx, "none")
    ctx.addon.SetOption("classColorsOnly", false)
    ctx.addon.SetOption("instanceMode", "names")
    ctx.combat = true
    ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = SECRET
    EnterZone(ctx, "party")
    ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = "0"
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
end)

test("unreadable instance information keeps the last known dungeon state", function()
    local ctx = Context()
    ctx.addon.SetOption("instanceMode", "game")
    EnterZone(ctx, "party")
    ctx.env.C_CVar.SetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits", "1")
    for _, kind in ipairs({ SECRET, API_ERROR }) do
        ctx.instanceType = kind
        ctx:emit("ZONE_CHANGED_NEW_AREA")
        equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1", "zone change keeps the manual value")
        EnterZone(ctx, kind)
        equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1", "world entry keeps the manual value")
        equal(ctx.addon.InProtectedInstance(), true)
    end
    ctx.instanceType = "none"
    ctx:emit("ZONE_CHANGED_NEW_AREA")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0")
end)

test("manual changes retire a pending restoration", function()
    local ctx = Context()
    ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits = "1"
    EnterZone(ctx, "none")
    ctx.addon.SetOption("instanceMode", "game")
    ctx.failWrite = true
    EnterZone(ctx, "party")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0", "restoration rejected")
    ctx.failWrite = false
    ctx.env.C_CVar.SetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits", "1")
    ctx.env.C_CVar.SetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits", "0")
    EnterZone(ctx, "raid")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "0", "latest manual value kept")
    equal(ctx.addon.GetHealthState(), "ready")
end)

test("a missing instance API keeps the last confirmed dungeon state", function()
    local ctx = Context()
    ctx.addon.SetOption("instanceMode", "game")
    EnterZone(ctx, "party")
    ctx.env.C_CVar.SetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits", "1")
    ctx.env.IsInInstance = nil
    ctx:emit("ZONE_CHANGED_NEW_AREA")
    equal(ctx.cvars.nameplateShowOnlyNameForFriendlyPlayerUnits, "1")
end)

test("an accepted write with an unreadable readback is still restored", function()
    local ctx = Context()
    local name = "nameplateShowOnlyNameForFriendlyPlayerUnits"
    ctx.addon.SetOption("instanceMode", "names")
    local api = ctx.env.C_CVar
    local get, set, hideNext = api.GetCVar, api.SetCVar, false
    api.SetCVar = function(key, value)
        set(key, value)
        if key == name then hideNext = true end
        return true
    end
    api.GetCVar = function(key)
        if key == name and hideNext then
            hideNext = false
            return SECRET
        end
        return get(key)
    end
    EnterZone(ctx, "party")
    equal(ctx.cvars[name], "1")
    local reloaded = Context(ctx)
    EnterZone(reloaded, "party")
    reloaded:command("off")
    equal(reloaded.cvars[name], "0")
end)

test("an enforced setting unreadable in combat is enforced after combat", function()
    local ctx = Context()
    EnterZone(ctx, "none")
    local name = "nameplateSimplifiedTypes"
    ctx.combat = true
    ctx.cvars[name] = SECRET
    ctx:emit("CVAR_UPDATE", name, "7")
    ctx.cvars[name] = "7"
    ctx.combat = false
    ctx:emit("PLAYER_REGEN_ENABLED")
    equal(ctx.cvars[name], "0")
end)

test("a rejected first write leaves no restoration pending", function()
    local ctx = Context()
    EnterZone(ctx, "none")
    local name = "nameplateShowOnlyNameForFriendlyPlayerUnits"
    ctx.addon.SetOption("instanceMode", "names")
    ctx.failWrite = true
    EnterZone(ctx, "party")
    equal(ctx.env.SmartFriendlyNameplatesDB.originalCVars[name], nil)
    ctx.failWrite = false
    ctx.cvars[name] = SECRET
    ctx:command("off")
    equal(ctx.addon.GetHealthState(), "disabled")
end)

test("a rejected unreadable mode switch keeps the earlier confirmed write", function()
    local ctx = Context()
    local name = "nameplateShowOnlyNameForFriendlyPlayerUnits"
    ctx.cvars[name] = "1"
    EnterZone(ctx, "none")
    ctx.addon.SetOption("instanceMode", "names")
    local api = ctx.env.C_CVar
    local get, set = api.GetCVar, api.SetCVar
    api.SetCVar = function(key, value)
        if key ~= name then return set(key, value) end
        api.GetCVar = function(k)
            if k == name then return SECRET end
            return get(k)
        end
        return false
    end
    EnterZone(ctx, "party")
    api.GetCVar, api.SetCVar = get, set
    ctx:command("off")
    equal(ctx.cvars[name], "1")
end)

test("a rejected correction leaves the player's new selection alone on off", function()
    local ctx = Context()
    local name = "nameplateSimplifiedTypes"
    ctx.cvars[name] = "15"
    EnterZone(ctx, "none")
    ctx.failWrite = true
    ctx.cvars[name] = "7"
    ctx:emit("CVAR_UPDATE", name, "7")
    ctx.failWrite = false
    ctx:command("off")
    equal(ctx.cvars[name], "7")
end)

test("off skips a value restored by a hook after a rejected correction", function()
    local ctx = Context()
    local name = "nameplateSimplifiedTypes"
    ctx.cvars[name] = "15"
    EnterZone(ctx, "none")
    local api = ctx.env.C_CVar
    local set = api.SetCVar
    api.SetCVar = function(key, value)
        if key == name and value == "0" then
            set(key, "15") -- A synchronous hook reapplies the player's preset.
            return false
        end
        return set(key, value)
    end
    set(name, "7")
    api.SetCVar = set
    local writes = #ctx.writes
    ctx:command("off")
    for index = writes + 1, #ctx.writes do
        assert(ctx.writes[index] ~= name, "off rewrote the hook's value")
    end
    equal(ctx.cvars[name], "15")
end)

print(string.format("%d/%d integration checks passed", passed, tests))
if passed ~= tests then os.exit(1) end
