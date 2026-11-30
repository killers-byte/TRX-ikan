--[[
    ████████╗██████╗ ██╗  ██╗    ██╗  ██╗██╗   ██╗██████╗
       ██╔══╝██╔══██╗╚██╗██╔╝    ██║  ██║██║   ██║██╔══██╗
       ██║   ██████╔╝ ╚███╔╝     ███████║██║   ██║██████╔╝
       ██║   ██╔══██╗ ██╔██╗     ██╔══██║██║   ██║██╔══██╗
       ██║   ██║  ██║██╔╝ ██╗    ██║  ██║╚██████╔╝██████╔╝
       ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═╝    ╚═╝  ╚═╝ ╚═════╝ ╚═════╝

    TRX//HUB  v1.0
    Schema-driven UI framework for Roblox.

    Everything on screen is generated from feature manifests.
    Register features, never touch the UI again.
]]

--====================================================================
-- GUARD / SINGLETON
--====================================================================
local GENV = (typeof(getgenv) == "function") and getgenv() or _G
if type(GENV.TRXHUB) == "table" and GENV.TRXHUB.Destroy then
    pcall(function() GENV.TRXHUB:Destroy() end)
end

--====================================================================
-- SERVICES
--====================================================================
local Players           = game:GetService("Players")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local HttpService       = game:GetService("HttpService")
local LocalPlayer       = Players.LocalPlayer

--====================================================================
-- UTIL
--====================================================================
local Connections = {}

local function new(class, props, parent)
    local inst = Instance.new(class)
    if props then
        for k, v in pairs(props) do
            inst[k] = v
        end
    end
    if parent then inst.Parent = parent end
    return inst
end

local function bind(signal, fn)
    local c = signal:Connect(fn)
    table.insert(Connections, c)
    return c
end

local tweenMap = setmetatable({}, { __mode = "k" })
local function tween(inst, props, dur, style, dir)
    local map = tweenMap[inst]
    if not map then
        map = {}
        tweenMap[inst] = map
    end
    for prop in pairs(props) do
        if map[prop] then
            pcall(function() map[prop]:Cancel() end)
        end
    end
    local info = TweenInfo.new(dur or 0.18, style or Enum.EasingStyle.Quart, dir or Enum.EasingDirection.Out)
    local t = TweenService:Create(inst, info, props)
    for prop in pairs(props) do
        map[prop] = t
    end
    t:Play()
    return t
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function isClick(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
end

local function stepDecimals(step)
    local s = tostring(step)
    local dot = s:find("%.")
    if not dot then return 0 end
    return #s - dot
end

local function roundTo(value, step)
    if not step or step <= 0 then return value end
    local d = stepDecimals(step)
    local mult = 10 ^ d
    return math.floor(value * mult + 0.5) / mult
end

local function formatValue(value, step)
    local d = stepDecimals(step or 1)
    if d > 0 then
        return string.format("%." .. d .. "f", value)
    end
    return tostring(math.floor(value + 0.5))
end

local function hexOf(color)
    return string.format("#%02X%02X%02X",
        math.floor(color.R * 255 + 0.5),
        math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5))
end

local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, val in pairs(v) do
        out[k] = deepCopy(val)
    end
    return out
end

local function protectGui(g)
    if syn and syn.protect_gui then pcall(syn.protect_gui, g) end
    if type(protect_gui) == "function" then pcall(protect_gui, g) end
end

local function guiParent()
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then return hui end
    end
    local ok, core = pcall(function() return game:GetService("CoreGui") end)
    if ok and core then return core end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local function copyColor(c)
    return Color3.new(c.R, c.G, c.B)
end

--====================================================================
-- THEME
--====================================================================
local Theme = {
    version       = "2.0",
    bg            = Color3.fromRGB(8, 8, 13),
    bg2           = Color3.fromRGB(13, 13, 21),
    panel         = Color3.fromRGB(15, 15, 23),
    panel2        = Color3.fromRGB(20, 20, 31),
    surface       = Color3.fromRGB(27, 27, 39),
    surfaceHover  = Color3.fromRGB(35, 35, 50),
    surfaceActive = Color3.fromRGB(45, 45, 63),
    stroke        = Color3.fromRGB(255, 255, 255),
    strokeAlpha   = 0.93,
    accent        = Color3.fromRGB(139, 92, 246),
    accent2       = Color3.fromRGB(34, 211, 238),
    accentSoft    = Color3.fromRGB(167, 139, 250),
    gold          = Color3.fromRGB(255, 212, 59),
    text          = Color3.fromRGB(245, 245, 250),
    muted         = Color3.fromRGB(173, 173, 195),
    dim           = Color3.fromRGB(120, 120, 145),
    danger        = Color3.fromRGB(248, 113, 113),
    success       = Color3.fromRGB(74, 222, 128),
    warning       = Color3.fromRGB(250, 204, 21),
    font          = Enum.Font.Gotham,
    fontMedium    = Enum.Font.GothamMedium,
    fontBold      = Enum.Font.GothamBold,
    radius        = 16,
    row           = 38,
    sidebar       = 200,
    header        = 62,
    width         = 800,
    height        = 520,
    minWidth      = 480,
    minHeight     = 340,
}

local function accentGradient(parent, rotation)
    return new("UIGradient", {
        Rotation = rotation or 0,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Theme.accent),
            ColorSequenceKeypoint.new(1, Theme.accent2),
        }),
    }, parent)
end

local function strokeOn(parent, transparency, thickness)
    return new("UIStroke", {
        Color = Theme.stroke,
        Transparency = transparency or Theme.strokeAlpha,
        Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function gradientStroke(parent, transparency, thickness, rotation)
    local stroke = new("UIStroke", {
        Color = Theme.accent,
        Transparency = transparency or 0.6,
        Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
    accentGradient(stroke, rotation or 45)
    return stroke
end

local function microLabel(parent, text, x, y, w)
    return new("TextLabel", {
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, 12),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 9,
        TextColor3 = Theme.dim,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
    }, parent)
end

local function chip(parent, text, size, textSize)
    local box = new("Frame", {
        Size = UDim2.fromOffset(size or 18, size or 18),
        BackgroundColor3 = Theme.surface,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, box)
    local label = new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = textSize or 9,
        TextColor3 = Theme.muted,
        Text = text or "?",
    }, box)
    return box, label
end

local function hairline(parent, position, size, transparency)
    local line = new("Frame", {
        Position = position,
        Size = size,
        BackgroundColor3 = Theme.accent,
        BackgroundTransparency = transparency or 0.55,
        BorderSizePixel = 0,
    }, parent)
    accentGradient(line, 0)
    return line
end

-- vector glyphs: no font dependency, works on every executor
local function iconPart(parent, parts, x, y, w, h, color, rotation, round)
    local p = new("Frame", {
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = color,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Rotation = rotation or 0,
    }, parent)
    if round then
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, p)
    end
    if parts then table.insert(parts, p) end
    return p
end

local function drawTabIcon(parent, tab, parts)
    local c = Theme.dim
    if tab == "Combat" then
        iconPart(parent, parts, 7, 0, 2, 4, c)
        iconPart(parent, parts, 7, 12, 2, 4, c)
        iconPart(parent, parts, 0, 7, 4, 2, c)
        iconPart(parent, parts, 12, 7, 4, 2, c)
        iconPart(parent, parts, 7, 7, 2, 2, c, 0, true)
    elseif tab == "Visual" then
        iconPart(parent, parts, 2, 3, 12, 2, c, 0, true)
        iconPart(parent, parts, 4, 7, 8, 2, c, 0, true)
        iconPart(parent, parts, 2, 11, 12, 2, c, 0, true)
    elseif tab == "Movement" then
        iconPart(parent, parts, 1, 7, 12, 2, c, 0, true)
        iconPart(parent, parts, 6, 3, 6, 2, c, -45, true)
        iconPart(parent, parts, 6, 11, 6, 2, c, 45, true)
    elseif tab == "Player" then
        iconPart(parent, parts, 5, 1, 6, 6, c, 0, true)
        iconPart(parent, parts, 3, 10, 10, 4, c, 0, true)
    elseif tab == "World" then
        iconPart(parent, parts, 5, 1, 2, 14, c, 0, true)
        iconPart(parent, parts, 9, 1, 2, 14, c, 0, true)
        iconPart(parent, parts, 1, 7, 14, 2, c, 0, true)
    else
        iconPart(parent, parts, 2, 7, 12, 2, c, 0, true)
        iconPart(parent, parts, 7, 2, 2, 12, c, 0, true)
    end
end

-- forward declarations (defined below, used by Registry:set)
local Builder, Config, Window, Notifier

--====================================================================
-- REGISTRY
--====================================================================
local Registry = {
    features         = {},
    byId             = {},
    flags            = {},
    listeners        = {},
    pressListeners   = {},
    visibility       = {},
    registration     = {},
    tabs             = {},
    tabOrder         = {},
    saved            = {},
    windowState      = nil,
}

function Registry:get(id)
    return self.flags[id]
end

function Registry:onChanged(id, fn)
    if type(fn) ~= "function" then return function() end end
    if not self.listeners[id] then self.listeners[id] = {} end
    table.insert(self.listeners[id], fn)
    return function()
        local list = self.listeners[id]
        if not list then return end
        for i = #list, 1, -1 do
            if list[i] == fn then table.remove(list, i) end
        end
    end
end

function Registry:onPress(id, fn)
    if type(fn) ~= "function" then return function() end end
    if not self.pressListeners[id] then self.pressListeners[id] = {} end
    table.insert(self.pressListeners[id], fn)
    return function()
        local list = self.pressListeners[id]
        if not list then return end
        for i = #list, 1, -1 do
            if list[i] == fn then table.remove(list, i) end
        end
    end
end

function Registry:press(id)
    local feature = self.byId[id]
    if not feature then return end
    if feature.callback then
        pcall(feature.callback, self.flags[id], "press")
    end
    local list = self.pressListeners[id]
    if list then
        for _, fn in ipairs(list) do
            pcall(fn, self.flags[id])
        end
    end
end

function Registry:register(def)
    if type(def) ~= "table" then
        warn("[TRX//HUB] feature manifest must be a table")
        return nil
    end
    local id = def.id
    if type(id) ~= "string" or id == "" then
        warn("[TRX//HUB] feature without a valid id was skipped")
        return nil
    end
    if self.byId[id] then
        warn("[TRX//HUB] duplicate feature id: " .. id)
        return nil
    end

    local f = {}
    for k, v in pairs(def) do f[k] = v end
    f.id = id
    f.name = f.name or id
    f.type = f.type or "toggle"
    f.tab = f.tab or "Main"
    f.group = f.group or "General"
    f.order = f.order or (#self.features + 1)

    if f.type == "toggle" and f.default == nil then f.default = false end
    if f.type == "slider" then
        f.min = f.min or 0
        f.max = f.max or 100
        f.step = f.step or 1
        if f.default == nil then f.default = f.min end
    end
    if f.type == "dropdown" then
        f.options = f.options or {}
        if f.default == nil then f.default = f.options[1] end
    end
    if f.type == "multi" then
        f.options = f.options or {}
        if f.default == nil then f.default = {} end
    end
    if f.type == "color" and f.default == nil then
        f.default = Color3.fromRGB(139, 92, 246)
    end
    if f.type == "keybind" and f.default == nil then
        f.default = nil
    end

    local savedValue = self.saved[id]
    if savedValue ~= nil then
        if typeof and typeof(savedValue) == "Color3" then
            self.flags[id] = copyColor(savedValue)
        elseif type(savedValue) == "table" then
            self.flags[id] = deepCopy(savedValue)
        else
            self.flags[id] = savedValue
        end
    elseif f.type == "color" then
        self.flags[id] = copyColor(f.default)
    elseif type(f.default) == "table" then
        self.flags[id] = deepCopy(f.default)
    else
        self.flags[id] = f.default
    end

    table.insert(self.features, f)
    self.byId[id] = f

    local tab = self.tabs[f.tab]
    if not tab then
        tab = { name = f.tab, groups = {}, groupOrder = {} }
        self.tabs[f.tab] = tab
        table.insert(self.tabOrder, f.tab)
    end
    local group = tab.groups[f.group]
    if not group then
        group = { name = f.group, features = {} }
        tab.groups[f.group] = group
        table.insert(tab.groupOrder, f.group)
    end
    table.insert(group.features, f)

    for _, fn in ipairs(self.registration) do
        pcall(fn, f)
    end
    return f
end

function Registry:set(id, value, silent)
    local feature = self.byId[id]
    if not feature then return end
    if type(value) == "table" and feature.type == "multi" then
        value = deepCopy(value)
    end
    self.flags[id] = value

    if feature.callback then
        pcall(feature.callback, value, "set")
    end
    local list = self.listeners[id]
    if list then
        for _, fn in ipairs(list) do
            pcall(fn, value)
        end
    end

    if not silent then
        if Builder and Builder.refreshVisibility then
            Builder:refreshVisibility()
        end
        if Config and Config.schedule then
            Config.schedule()
        end
    end
end

function Registry:onRegistered(fn)
    table.insert(self.registration, fn)
end

function Registry:defaultOf(feature)
    if feature.type == "color" then
        return copyColor(feature.default or Color3.new(1, 1, 1))
    elseif type(feature.default) == "table" then
        return deepCopy(feature.default)
    end
    return feature.default
end

--====================================================================
-- UI STATE
--====================================================================
local UI = {
    gui  = nil,
    root = nil,
    activeTab = nil,
}

--====================================================================
-- CONFIG
--====================================================================
local fs = {
    write  = (type(writefile) == "function") and writefile or nil,
    read   = (type(readfile) == "function") and readfile or nil,
    exists = (type(isfile) == "function") and isfile or nil,
    mkdir  = (type(makefolder) == "function") and makefolder or nil,
}

local function encodeValue(v)
    if typeof and typeof(v) == "Color3" then
        return { __type = "Color3", r = v.R, g = v.G, b = v.B }
    elseif type(v) == "table" then
        local out = {}
        for k, val in pairs(v) do
            out[k] = encodeValue(val)
        end
        return out
    end
    return v
end

local function decodeValue(v)
    if type(v) == "table" then
        if v.__type == "Color3" then
            return Color3.new(tonumber(v.r) or 0, tonumber(v.g) or 0, tonumber(v.b) or 0)
        end
        local out = {}
        for k, val in pairs(v) do
            out[k] = decodeValue(val)
        end
        return out
    end
    return v
end

Config = {
    dir  = "TRXHUB",
    file = "TRXHUB/config.json",
    token = 0,
    available = (fs.write ~= nil and fs.read ~= nil and fs.exists ~= nil),
}

function Config.load()
    if not Config.available then return nil end
    local ok, exists = pcall(fs.exists, Config.file)
    if not ok or not exists then return nil end
    local ok2, raw = pcall(fs.read, Config.file)
    if not ok2 or type(raw) ~= "string" or raw == "" then return nil end
    local ok3, data = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if ok3 and type(data) == "table" then
        return data
    end
    return nil
end

function Config.save(silent)
    if not Config.available then
        if not silent then
            Notifier.push("Config", "Executor has no file access.")
        end
        return
    end
    local data = { flags = {}, window = nil }
    for id, value in pairs(Registry.flags) do
        data.flags[id] = encodeValue(value)
    end
    if Window and Window.getState then
        data.window = Window.getState()
    end
    local ok, raw = pcall(function()
        return HttpService:JSONEncode(data)
    end)
    if not ok then return end
    if fs.mkdir then pcall(fs.mkdir, Config.dir) end
    pcall(fs.write, Config.file, raw)
    if not silent then
        Notifier.push("Config", "Saved to " .. Config.file)
    end
end

function Config.schedule()
    Config.token = Config.token + 1
    local token = Config.token
    task.delay(1.2, function()
        if Config.token == token then
            Config.save(true)
        end
    end)
end

function Config.apply()
    local data = Config.load()
    if not data then return end
    if type(data.flags) == "table" then
        for id, raw in pairs(data.flags) do
            if Registry.byId[id] then
                Registry:set(id, decodeValue(raw))
            end
        end
    end
    if type(data.window) == "table" and Window and Window.applyState then
        Window.applyState(data.window)
    end
end

function Config.reset(silent)
    for _, feature in ipairs(Registry.features) do
        Registry:set(feature.id, Registry:defaultOf(feature))
    end
    Config.save(true)
    if not silent then
        Notifier.push("Config", "Reset to defaults.")
    end
end

--====================================================================
-- NOTIFIER
--====================================================================
Notifier = { frame = nil, toasts = {} }

function Notifier.init(gui)
    Notifier.frame = new("Frame", {
        Name = "TRX_Notifications",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -16, 0, 16),
        Size = UDim2.fromOffset(312, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        ZIndex = 6000,
    }, gui)
    new("UIListLayout", {
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
    }, Notifier.frame)
end

function Notifier.push(title, text, duration)
    if not Notifier.frame then return end
    if #Notifier.toasts >= 4 then
        local oldest = table.remove(Notifier.toasts, 1)
        if oldest and oldest.Parent then oldest:Destroy() end
    end

    local toast = new("Frame", {
        Name = "Toast",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.panel2,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = 6001,
    }, Notifier.frame)
    new("UICorner", { CornerRadius = UDim.new(0, Theme.radius) }, toast)
    strokeOn(toast, 0.86)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 11),
        PaddingBottom = UDim.new(0, 11),
        PaddingLeft = UDim.new(0, 18),
        PaddingRight = UDim.new(0, 14),
    }, toast)

    local bar = new("Frame", {
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(0, 3, 1, 0),
        BackgroundColor3 = Theme.accent,
        BorderSizePixel = 0,
        ZIndex = 6002,
    }, toast)
    accentGradient(bar, 90)

    local titleLabel = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 16),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 13,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = tostring(title or "TRX//HUB"),
        ZIndex = 6002,
    }, toast)

    local descLabel = new("TextLabel", {
        Position = UDim2.fromOffset(0, 20),
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Font = Theme.font,
        TextSize = 11,
        TextColor3 = Theme.muted,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        Text = tostring(text or ""),
        ZIndex = 6002,
    }, toast)

    local progress = new("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
        ZIndex = 6002,
    }, toast)
    accentGradient(progress, 0)
    tween(progress, { Size = UDim2.fromOffset(0, 2) }, duration or 3.4, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut)

    local scale = new("UIScale", { Scale = 0.92 }, toast)
    tween(scale, { Scale = 1 }, 0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

    table.insert(Notifier.toasts, toast)
    task.delay(duration or 3.4, function()
        if not toast.Parent then return end
        for i = #Notifier.toasts, 1, -1 do
            if Notifier.toasts[i] == toast then table.remove(Notifier.toasts, i) end
        end
        tween(scale, { Scale = 0.94 }, 0.12)
        tween(toast, { BackgroundTransparency = 1 }, 0.14)
        tween(titleLabel, { TextTransparency = 1 }, 0.14)
        tween(descLabel, { TextTransparency = 1 }, 0.14)
        task.delay(0.16, function()
            if toast.Parent then toast:Destroy() end
        end)
    end)
end

--====================================================================
-- TOOLTIP
--====================================================================
local Tooltip = { frame = nil, label = nil, token = 0 }

function Tooltip.init(gui)
    Tooltip.frame = new("Frame", {
        Name = "TRX_Tooltip",
        Size = UDim2.fromOffset(244, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.panel2,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 7000,
    }, gui)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, Tooltip.frame)
    gradientStroke(Tooltip.frame, 0.78, 1, 45)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 8),
        PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
    }, Tooltip.frame)
    Tooltip.label = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Font = Theme.font,
        TextSize = 11,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        Text = "",
        ZIndex = 7001,
    }, Tooltip.frame)
end

function Tooltip.show(text, anchor)
    if not Tooltip.frame or not text or text == "" then return end
    Tooltip.token = Tooltip.token + 1
    local token = Tooltip.token
    task.delay(0.35, function()
        if token ~= Tooltip.token or not Tooltip.frame then return end
        Tooltip.label.Text = text
        Tooltip.frame.Visible = true
        local gpos = UI.gui.AbsolutePosition
        local vp = UI.gui.AbsoluteSize
        local apos = anchor.AbsolutePosition
        local asize = anchor.AbsoluteSize
        local w = 244
        local h = Tooltip.frame.AbsoluteSize.Y
        local x = apos.X + asize.X * 0.5 - w * 0.5
        local y = apos.Y + asize.Y + 6
        x = clamp(x, 8, math.max(8, vp.X - w - 8))
        if y + h > vp.Y - 8 then
            y = apos.Y - h - 6
        end
        Tooltip.frame.Position = UDim2.fromOffset(x - gpos.X, y - gpos.Y)
    end)
end

function Tooltip.hide()
    Tooltip.token = Tooltip.token + 1
    if Tooltip.frame then Tooltip.frame.Visible = false end
end

--====================================================================
-- POPUP MANAGER
--====================================================================
local Popup = { current = nil, owner = nil, ignoreUntil = 0, lastOwner = nil, lastClosedAt = 0 }

function Popup.close()
    if Popup.current then
        Popup.lastOwner = Popup.owner
        Popup.lastClosedAt = os.clock()
        Popup.current:Destroy()
        Popup.current = nil
        Popup.owner = nil
    end
end

function Popup.init(gui)
    bind(UserInputService.InputBegan, function(input)
        if not Popup.current then return end
        if not isClick(input) then return end
        if os.clock() < Popup.ignoreUntil then return end
        local pos = Vector2.new(input.Position.X, input.Position.Y)
        local a = Popup.current.AbsolutePosition
        local s = Popup.current.AbsoluteSize
        local inside = pos.X >= a.X and pos.X <= a.X + s.X and pos.Y >= a.Y and pos.Y <= a.Y + s.Y
        if not inside then
            Popup.close()
        end
    end)
end

function Popup.open(button, width, height, builder)
    if Popup.current and Popup.owner == button then
        Popup.close()
        return
    end
    if Popup.lastOwner == button and os.clock() - Popup.lastClosedAt < 0.15 then
        Popup.lastOwner = nil
        return
    end
    Popup.close()

    local gui = UI.gui
    local pop = new("Frame", {
        Name = "TRX_Popup",
        Size = UDim2.fromOffset(width, height),
        BackgroundColor3 = Theme.panel2,
        BackgroundTransparency = 0.1,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = 5000,
    }, gui)
    new("UICorner", { CornerRadius = UDim.new(0, Theme.radius) }, pop)
    gradientStroke(pop, 0.68, 1, 45)

    local gpos = gui.AbsolutePosition
    local vp = gui.AbsoluteSize
    local apos = button.AbsolutePosition
    local asize = button.AbsoluteSize
    local x = clamp(apos.X + asize.X - width, 8, math.max(8, vp.X - width - 8))
    local below = apos.Y + asize.Y + 5
    local y = below
    if below + height > vp.Y - 8 then
        y = math.max(8, apos.Y - height - 5)
    end
    pop.Position = UDim2.fromOffset(x - gpos.X, y - gpos.Y)

    local scale = new("UIScale", { Scale = 0.96 }, pop)
    tween(scale, { Scale = 1 }, 0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

    builder(pop)
    Popup.current = pop
    Popup.owner = button
    Popup.ignoreUntil = os.clock() + 0.12
end

--====================================================================
-- WIDGETS
--====================================================================
local Widgets = {}

local function makeRow(parent, feature, controlWidth)
    local row = new("Frame", {
        Name = "Row_" .. feature.id,
        Size = UDim2.new(1, 0, 0, Theme.row),
        BackgroundColor3 = Theme.surfaceHover,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, row)

    local accentBar = new("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(2, 18),
        BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, accentBar)
    accentGradient(accentBar, 90)

    local left = new("Frame", {
        Position = UDim2.fromOffset(11, 0),
        Size = UDim2.new(1, -(controlWidth + 32), 1, 0),
        BackgroundTransparency = 1,
    }, row)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 7),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, left)

    local nameLabel = new("TextLabel", {
        LayoutOrder = 1,
        Size = UDim2.new(0, 0, 0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Font = Theme.fontMedium,
        TextSize = 13,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = feature.name,
    }, left)

    if feature.badge then
        local badge = new("TextLabel", {
            LayoutOrder = 2,
            Size = UDim2.new(0, 0, 0, 16),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = Theme.surfaceActive,
            BackgroundTransparency = 0.35,
            Font = Theme.fontBold,
            TextSize = 9,
            TextColor3 = Theme.accentSoft,
            Text = string.upper(tostring(feature.badge)),
        }, left)
        new("UICorner", { CornerRadius = UDim.new(0, 4) }, badge)
        new("UIPadding", {
            PaddingLeft = UDim.new(0, 6),
            PaddingRight = UDim.new(0, 6),
        }, badge)
    end

    local ctrl = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.fromOffset(controlWidth, 30),
        BackgroundTransparency = 1,
    }, row)

    row.MouseEnter:Connect(function()
        tween(row, { BackgroundTransparency = 0.65 }, 0.12)
        tween(accentBar, { BackgroundTransparency = 0.15 }, 0.12)
        if feature.desc then
            Tooltip.show(feature.desc, row)
        end
    end)
    row.MouseLeave:Connect(function()
        tween(row, { BackgroundTransparency = 1 }, 0.16)
        tween(accentBar, { BackgroundTransparency = 1 }, 0.16)
        Tooltip.hide()
    end)

    return row, ctrl
end

function Widgets.toggle(parent, feature)
    local row, ctrl = makeRow(parent, feature, 46)

    local track = new("Frame", {
        Size = UDim2.fromOffset(46, 24),
        Position = UDim2.new(1, 0, 0.5, 0),
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundColor3 = Theme.surfaceActive,
        BorderSizePixel = 0,
        Active = true,
        ClipsDescendants = true,
    }, ctrl)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
    local edge = strokeOn(track, 0.9)

    local fill = new("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = Theme.accent,
        BorderSizePixel = 0,
    }, track)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
    accentGradient(fill, 0)

    local knob = new("Frame", {
        Size = UDim2.fromOffset(18, 18),
        Position = UDim2.new(0, 3, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = Theme.text,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, track)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
    new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.75, Thickness = 1 }, knob)

    local function render(value, instant)
        local target = value and UDim2.new(1, 0, 1, 0) or UDim2.new(0, 0, 1, 0)
        local knobPos = value and UDim2.new(1, -21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
        local edgeTarget = value and 0.35 or 0.9
        if instant then
            fill.Size = target
            knob.Position = knobPos
            edge.Transparency = edgeTarget
        else
            tween(fill, { Size = target }, 0.18)
            tween(knob, { Position = knobPos }, 0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
            tween(edge, { Transparency = edgeTarget }, 0.18)
        end
    end

    track.InputBegan:Connect(function(input)
        if isClick(input) then
            Registry:set(feature.id, not Registry:get(feature.id))
        end
    end)
    track.MouseEnter:Connect(function()
        tween(knob, { Size = UDim2.fromOffset(19, 19) }, 0.12)
    end)
    track.MouseLeave:Connect(function()
        tween(knob, { Size = UDim2.fromOffset(18, 18) }, 0.12)
    end)

    Registry:onChanged(feature.id, render)
    render(Registry:get(feature.id), true)
    return row
end

function Widgets.slider(parent, feature)
    local row, ctrl = makeRow(parent, feature, 220)

    local valueLabel = new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.fromOffset(50, 20),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 12,
        TextColor3 = Theme.accentSoft,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = "",
    }, ctrl)

    local barArea = new("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(1, -58, 0, 24),
        BackgroundTransparency = 1,
        Active = true,
    }, ctrl)

    local track = new("Frame", {
        Position = UDim2.new(0, 0, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        Size = UDim2.new(1, 0, 0, 5),
        BackgroundColor3 = Theme.surfaceActive,
        BorderSizePixel = 0,
    }, barArea)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)

    local fill = new("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = Theme.accent,
        BorderSizePixel = 0,
    }, track)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
    accentGradient(fill, 0)

    local knob = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(13, 13),
        BackgroundColor3 = Theme.text,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, track)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
    new("UIStroke", { Color = Theme.accentSoft, Thickness = 2 }, knob)

    local function render(value)
        local min, max = feature.min, feature.max
        local alpha = 0
        if max > min then
            alpha = clamp((value - min) / (max - min), 0, 1)
        end
        fill.Size = UDim2.new(alpha, 0, 1, 0)
        knob.Position = UDim2.new(alpha, 0, 0.5, 0)
        valueLabel.Text = formatValue(value, feature.step) .. (feature.suffix or "")
    end

    local dragging = false
    local function setFromX(x)
        local absX = track.AbsolutePosition.X
        local width = track.AbsoluteSize.X
        if width <= 0 then return end
        local alpha = clamp((x - absX) / width, 0, 1)
        local raw = feature.min + (feature.max - feature.min) * alpha
        local value = clamp(roundTo(raw, feature.step), feature.min, feature.max)
        Registry:set(feature.id, value)
    end

    barArea.InputBegan:Connect(function(input)
        if isClick(input) then
            dragging = true
            setFromX(input.Position.X)
        end
    end)
    bind(UserInputService.InputChanged, function(input)
        if dragging and isMove(input) then
            setFromX(input.Position.X)
        end
    end)
    bind(UserInputService.InputEnded, function(input)
        if isClick(input) then
            dragging = false
        end
    end)
    barArea.MouseEnter:Connect(function()
        tween(knob, { Size = UDim2.fromOffset(15, 15) }, 0.12)
    end)
    barArea.MouseLeave:Connect(function()
        tween(knob, { Size = UDim2.fromOffset(13, 13) }, 0.12)
    end)

    Registry:onChanged(feature.id, render)
    render(Registry:get(feature.id))
    return row
end

local function makeOptionRow(popup, text, y, onActivate, selected)
    local row = new("Frame", {
        Position = UDim2.fromOffset(5, y),
        Size = UDim2.new(1, -10, 0, 28),
        BackgroundColor3 = Theme.surfaceHover,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
    }, popup)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, row)

    local label = new("TextLabel", {
        Position = UDim2.fromOffset(9, 0),
        Size = UDim2.new(1, -36, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.font,
        TextSize = 12,
        TextColor3 = selected and Theme.accentSoft or Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = text,
    }, row)

    local dot = new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -9, 0.5, 0),
        Size = UDim2.fromOffset(14, 14),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 11,
        TextColor3 = Theme.accentSoft,
        Text = "v",
        Visible = selected and true or false,
    }, row)

    row.MouseEnter:Connect(function()
        tween(row, { BackgroundTransparency = 0.55 }, 0.1)
    end)
    row.MouseLeave:Connect(function()
        tween(row, { BackgroundTransparency = 1 }, 0.14)
    end)
    row.InputBegan:Connect(function(input)
        if isClick(input) then
            onActivate()
        end
    end)

    return row, label, dot
end

local function optionPopup(button, feature, onPick, isMulti)
    local options = feature.options or {}
    local height = math.min(#options * 29 + 10, 196)
    Popup.open(button, math.max(button.AbsoluteSize.X, 160), height, function(pop)
        local scroll = new("ScrollingFrame", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = Theme.muted,
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y,
        }, pop)
        new("UIPadding", {
            PaddingTop = UDim.new(0, 5),
        }, scroll)
        new("UIListLayout", {
            Padding = UDim.new(0, 1),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, scroll)

        local refs = {}
        for i, option in ipairs(options) do
            local value = Registry:get(feature.id)
            local selected
            if isMulti then
                selected = type(value) == "table" and value[option] == true
            else
                selected = value == option
            end
            local row, label, dot = makeOptionRow(scroll, tostring(option), (i - 1) * 29, function()
                onPick(option)
                if isMulti then
                    local now = Registry:get(feature.id)
                    for opt, ref in pairs(refs) do
                        local on = type(now) == "table" and now[opt] == true
                        ref.dot.Visible = on and true or false
                        ref.label.TextColor3 = on and Theme.accentSoft or Theme.text
                    end
                end
            end, selected)
            refs[option] = { label = label, dot = dot }
        end
    end)
end

function Widgets.dropdown(parent, feature)
    local row, ctrl = makeRow(parent, feature, 152)

    local button = new("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Theme.surface,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        Active = true,
    }, ctrl)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, button)
    local edge = strokeOn(button, 0.92)

    local label = new("TextLabel", {
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -30, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.font,
        TextSize = 12,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = "",
    }, button)
    local chevron = new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(14, 18),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 11,
        TextColor3 = Theme.muted,
        Text = "v",
    }, button)

    local function render(value)
        label.Text = value ~= nil and tostring(value) or "Select"
    end

    button.MouseEnter:Connect(function()
        tween(edge, { Transparency = 0.55 }, 0.12)
        tween(button, { BackgroundTransparency = 0.05 }, 0.12)
    end)
    button.MouseLeave:Connect(function()
        tween(edge, { Transparency = 0.92 }, 0.14)
        tween(button, { BackgroundTransparency = 0.2 }, 0.14)
    end)
    button.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        optionPopup(button, feature, function(option)
            Registry:set(feature.id, option)
            Popup.close()
        end, false)
    end)

    Registry:onChanged(feature.id, render)
    render(Registry:get(feature.id))
    return row
end

function Widgets.multi(parent, feature)
    local row, ctrl = makeRow(parent, feature, 152)

    local button = new("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Theme.surface,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        Active = true,
    }, ctrl)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, button)
    local edge = strokeOn(button, 0.92)

    local label = new("TextLabel", {
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -30, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.font,
        TextSize = 12,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = "",
    }, button)
    new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(14, 18),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 11,
        TextColor3 = Theme.muted,
        Text = "v",
    }, button)

    local function selectedCount()
        local value = Registry:get(feature.id)
        local count = 0
        if type(value) == "table" then
            for _, on in pairs(value) do
                if on then count = count + 1 end
            end
        end
        return count
    end

    local function render()
        local count = selectedCount()
        if count == 0 then
            label.Text = "None"
            label.TextColor3 = Theme.dim
        elseif count == 1 then
            label.TextColor3 = Theme.text
            for name, on in pairs(Registry:get(feature.id) or {}) do
                if on then label.Text = tostring(name) end
            end
        else
            label.TextColor3 = Theme.text
            label.Text = tostring(count) .. " selected"
        end
    end

    button.MouseEnter:Connect(function()
        tween(edge, { Transparency = 0.55 }, 0.12)
        tween(button, { BackgroundTransparency = 0.05 }, 0.12)
    end)
    button.MouseLeave:Connect(function()
        tween(edge, { Transparency = 0.92 }, 0.14)
        tween(button, { BackgroundTransparency = 0.2 }, 0.14)
    end)
    button.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        optionPopup(button, feature, function(option)
            local value = deepCopy(Registry:get(feature.id) or {})
            value[option] = (value[option] ~= true) and true or nil
            Registry:set(feature.id, value)
        end, true)
    end)

    Registry:onChanged(feature.id, render)
    render()
    return row
end

function Widgets.color(parent, feature)
    local row, ctrl = makeRow(parent, feature, 100)

    local button = new("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Theme.surface,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        Active = true,
    }, ctrl)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, button)
    local edge = strokeOn(button, 0.92)

    local swatch = new("Frame", {
        Position = UDim2.fromOffset(8, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
    }, button)
    swatch.Position = UDim2.new(0, 8, 0.5, 0)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, swatch)
    strokeOn(swatch, 0.75)

    local hexLabel = new("TextLabel", {
        Position = UDim2.fromOffset(28, 0),
        Size = UDim2.new(1, -32, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.fontMedium,
        TextSize = 11,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "#FFFFFF",
    }, button)

    local function paint(color)
        swatch.BackgroundColor3 = color
        hexLabel.Text = hexOf(color)
    end

    local function openPicker()
        local h, s, v = Color3.toHSV(Registry:get(feature.id))
        local ignore = false

        Popup.open(button, 224, 214, function(pop)
            local sv = new("Frame", {
                Position = UDim2.fromOffset(12, 12),
                Size = UDim2.fromOffset(184, 120),
                BackgroundColor3 = Color3.new(1, 1, 1),
                BorderSizePixel = 0,
                Active = true,
                ClipsDescendants = true,
            }, pop)
            new("UICorner", { CornerRadius = UDim.new(0, 6) }, sv)
            local svGrad = new("UIGradient", {
                Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHSV(h, 1, 1)),
            }, sv)

            local dark = new("Frame", {
                Size = UDim2.fromScale(1, 1),
                BackgroundColor3 = Color3.new(0, 0, 0),
                BorderSizePixel = 0,
            }, sv)
            new("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.new(0, 0, 0)),
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(1, 0),
                }),
            }, dark)

            local svDot = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Size = UDim2.fromOffset(10, 10),
                BackgroundColor3 = Color3.new(1, 1, 1),
                BorderSizePixel = 0,
                ZIndex = 2,
            }, sv)
            new("UICorner", { CornerRadius = UDim.new(1, 0) }, svDot)
            new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.35, Thickness = 1 }, svDot)

            local hueBar = new("Frame", {
                Position = UDim2.fromOffset(12, 142),
                Size = UDim2.fromOffset(184, 10),
                BackgroundColor3 = Color3.new(1, 1, 1),
                BorderSizePixel = 0,
                Active = true,
                ClipsDescendants = true,
            }, pop)
            new("UICorner", { CornerRadius = UDim.new(1, 0) }, hueBar)
            new("UIGradient", {
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0.000, Color3.fromRGB(255, 0, 0)),
                    ColorSequenceKeypoint.new(0.166, Color3.fromRGB(255, 255, 0)),
                    ColorSequenceKeypoint.new(0.333, Color3.fromRGB(0, 255, 0)),
                    ColorSequenceKeypoint.new(0.500, Color3.fromRGB(0, 255, 255)),
                    ColorSequenceKeypoint.new(0.666, Color3.fromRGB(0, 0, 255)),
                    ColorSequenceKeypoint.new(0.833, Color3.fromRGB(255, 0, 255)),
                    ColorSequenceKeypoint.new(1.000, Color3.fromRGB(255, 0, 0)),
                }),
            }, hueBar)

            local hueDot = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(h, 0, 0.5, 0),
                Size = UDim2.fromOffset(4, 16),
                BackgroundColor3 = Theme.text,
                BorderSizePixel = 0,
                ZIndex = 2,
            }, hueBar)
            new("UICorner", { CornerRadius = UDim.new(1, 0) }, hueDot)
            strokeOn(hueDot, 0.55)

            local preview = new("Frame", {
                Position = UDim2.fromOffset(12, 168),
                Size = UDim2.fromOffset(24, 24),
                BackgroundColor3 = Color3.new(1, 1, 1),
                BorderSizePixel = 0,
            }, pop)
            new("UICorner", { CornerRadius = UDim.new(0, 6) }, preview)
            strokeOn(preview, 0.8)

            local previewHex = new("TextLabel", {
                Position = UDim2.fromOffset(46, 168),
                Size = UDim2.new(1, -58, 0, 24),
                BackgroundTransparency = 1,
                Font = Theme.fontMedium,
                TextSize = 12,
                TextColor3 = Theme.text,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "",
            }, pop)

            local function visual()
                local color = Color3.fromHSV(h, s, v)
                svGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHSV(h, 1, 1))
                svDot.Position = UDim2.fromScale(s, 1 - v)
                hueDot.Position = UDim2.new(h, 0, 0.5, 0)
                preview.BackgroundColor3 = color
                previewHex.Text = hexOf(color)
                paint(color)
            end

            local function commit()
                visual()
                ignore = true
                Registry:set(feature.id, Color3.fromHSV(h, s, v))
                ignore = false
            end

            local function dragArea(area, onMove)
                local dragging = false
                local moveConn, endConn
                local function stop()
                    dragging = false
                    if moveConn then moveConn:Disconnect() moveConn = nil end
                    if endConn then endConn:Disconnect() endConn = nil end
                end
                area.InputBegan:Connect(function(input)
                    if not isClick(input) then return end
                    if dragging then stop() end
                    dragging = true
                    onMove(input.Position.X, input.Position.Y)
                    moveConn = UserInputService.InputChanged:Connect(function(moveInput)
                        if dragging and isMove(moveInput) then
                            onMove(moveInput.Position.X, moveInput.Position.Y)
                        end
                    end)
                    endConn = UserInputService.InputEnded:Connect(function(endInput)
                        if isClick(endInput) then stop() end
                    end)
                end)
                area.Destroying:Connect(stop)
            end

            dragArea(sv, function(x, y)
                local ap = sv.AbsolutePosition
                local as = sv.AbsoluteSize
                s = clamp((x - ap.X) / math.max(1, as.X), 0, 1)
                v = 1 - clamp((y - ap.Y) / math.max(1, as.Y), 0, 1)
                commit()
            end)
            dragArea(hueBar, function(x)
                local ap = hueBar.AbsolutePosition
                local as = hueBar.AbsoluteSize
                h = clamp((x - ap.X) / math.max(1, as.X), 0, 0.999)
                commit()
            end)

            visual()
        end)
    end

    button.MouseEnter:Connect(function()
        tween(edge, { Transparency = 0.55 }, 0.12)
        tween(button, { BackgroundTransparency = 0.05 }, 0.12)
    end)
    button.MouseLeave:Connect(function()
        tween(edge, { Transparency = 0.92 }, 0.14)
        tween(button, { BackgroundTransparency = 0.2 }, 0.14)
    end)
    button.InputBegan:Connect(function(input)
        if isClick(input) then openPicker() end
    end)

    Registry:onChanged(feature.id, function(value)
        if typeof(value) == "Color3" then paint(value) end
    end)
    paint(Registry:get(feature.id))
    return row
end

local function keyNameOf(input)
    if input.UserInputType == Enum.UserInputType.Keyboard then
        return input.KeyCode.Name
    elseif input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.MouseButton2
        or input.UserInputType == Enum.UserInputType.MouseButton3 then
        return input.UserInputType.Name
    end
    return nil
end

local function inputMatches(name, input)
    if not name then return false end
    if name:sub(1, 5) == "Mouse" then
        return input.UserInputType == Enum.UserInputType[name]
    end
    return input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode[name]
end

function Widgets.keybind(parent, feature)
    local row, ctrl = makeRow(parent, feature, 110)

    local button = new("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Theme.surface,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        Active = true,
    }, ctrl)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, button)
    local edge = strokeOn(button, 0.92)

    local label = new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = Theme.fontMedium,
        TextSize = 12,
        TextColor3 = Theme.text,
        Text = "-",
    }, button)

    local binding = false
    local bindStart = 0

    local function render(value)
        if binding then return end
        label.Text = value ~= nil and tostring(value) or "-"
        label.TextColor3 = value ~= nil and Theme.text or Theme.dim
    end

    button.MouseEnter:Connect(function()
        tween(edge, { Transparency = 0.55 }, 0.12)
        tween(button, { BackgroundTransparency = 0.05 }, 0.12)
    end)
    button.MouseLeave:Connect(function()
        tween(edge, { Transparency = 0.92 }, 0.14)
        tween(button, { BackgroundTransparency = 0.2 }, 0.14)
    end)
    button.InputBegan:Connect(function(input)
        if isClick(input) then
            binding = true
            bindStart = os.clock()
            label.Text = "press..."
            label.TextColor3 = Theme.accent2
        end
    end)

    bind(UserInputService.InputBegan, function(input)
        if binding then
            if os.clock() - bindStart < 0.2 then return end
            if UserInputService:GetFocusedTextBox() then return end
            local name = keyNameOf(input)
            if input.KeyCode == Enum.KeyCode.Escape then
                binding = false
                Registry:set(feature.id, nil)
                label.Text = "-"
                label.TextColor3 = Theme.dim
                return
            end
            if name then
                binding = false
                Registry:set(feature.id, name)
                label.Text = name
                label.TextColor3 = Theme.text
            end
            return
        end

        if UserInputService:GetFocusedTextBox() then return end
        local current = Registry:get(feature.id)
        if current and inputMatches(current, input) then
            Registry:press(feature.id)
        end
    end)

    Registry:onChanged(feature.id, render)
    render(Registry:get(feature.id))
    return row
end

function Widgets.button(parent, feature)
    local row, ctrl = makeRow(parent, feature, 110)

    local button = new("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
        Active = true,
        ClipsDescendants = true,
    }, ctrl)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, button)
    accentGradient(button, 0)
    new("UIStroke", { Color = Theme.stroke, Transparency = 0.88, Thickness = 1 }, button)

    local label = new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 11,
        TextColor3 = Color3.new(1, 1, 1),
        Text = feature.buttonText or feature.name or "Run",
    }, button)

    local scale = new("UIScale", { Scale = 1 }, button)

    button.MouseEnter:Connect(function()
        tween(button, { BackgroundTransparency = 0.02 }, 0.12)
    end)
    button.MouseLeave:Connect(function()
        tween(button, { BackgroundTransparency = 0.12 }, 0.16)
    end)
    button.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        tween(scale, { Scale = 0.95 }, 0.07)
        task.delay(0.09, function()
            if button.Parent then tween(scale, { Scale = 1 }, 0.12) end
        end)
        Registry:press(feature.id)
    end)

    return row
end

function Widgets.textbox(parent, feature)
    local row, ctrl = makeRow(parent, feature, 170)

    local holder = new("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Theme.surface,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
    }, ctrl)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, holder)
    local edge = strokeOn(holder, 0.92)

    local box = new("TextBox", {
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -20, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.font,
        TextSize = 12,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        PlaceholderText = feature.placeholder or "type...",
        PlaceholderColor3 = Theme.dim,
        Text = tostring(Registry:get(feature.id) or ""),
        ClearTextOnFocus = false,
    }, holder)

    box.Focused:Connect(function()
        tween(edge, { Transparency = 0.3 }, 0.12)
    end)
    box.FocusLost:Connect(function()
        tween(edge, { Transparency = 0.92 }, 0.14)
        Registry:set(feature.id, box.Text)
    end)

    Registry:onChanged(feature.id, function(value)
        if not box:IsFocused() then
            box.Text = tostring(value or "")
        end
    end)

    return row
end

function Widgets.label(parent, feature)
    local row = new("Frame", {
        Name = "Label_" .. feature.id,
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
    }, parent)
    new("TextLabel", {
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -20, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.font,
        TextSize = 12,
        TextColor3 = Theme.muted,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        Text = feature.name,
    }, row)
    return row
end

function Widgets.divider(parent, feature)
    local row = new("Frame", {
        Name = "Divider_" .. feature.id,
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundTransparency = 1,
    }, parent)
    local line = new("Frame", {
        Position = UDim2.new(0, 10, 0.5, 0),
        Size = UDim2.new(1, -20, 0, 1),
        BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 0.82,
        BorderSizePixel = 0,
    }, row)
    accentGradient(line, 0)
    return row
end

local controlWidths = {
    toggle = 46,
    slider = 220,
    dropdown = 152,
    multi = 152,
    color = 100,
    keybind = 110,
    button = 110,
    textbox = 170,
}
--====================================================================
-- BUILDER
--====================================================================
Builder = {
    contentHost = nil,
    tabList = nil,
    tabButtons = {},
    tabData = {},
    rows = {},
    groups = {},
}

function Builder:styleTabButton(tab, active)
    local entry = self.tabButtons[tab]
    if not entry then return end
    entry.indicator.Visible = active
    entry.label.TextColor3 = active and Theme.text or Theme.muted
    entry.label.Font = active and Theme.fontMedium or Theme.font
    for _, part in ipairs(entry.parts or {}) do
        part.BackgroundColor3 = active and Theme.accent2 or Theme.dim
    end
    if entry.edge then
        entry.edge.Color = active and Theme.accent or Theme.stroke
        entry.edge.Transparency = active and 0.72 or 1
    end
    if active then
        entry.frame.BackgroundColor3 = Theme.surfaceActive
        entry.frame.BackgroundTransparency = 0.2
    else
        entry.frame.BackgroundColor3 = Theme.surfaceHover
        entry.frame.BackgroundTransparency = 1
    end
end

function Builder:addTabButton(tab)
    if self.tabButtons[tab] or not self.tabList then return end
    local btn = new("Frame", {
        Name = "Tab_" .. tab,
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = Theme.surfaceHover,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
    }, self.tabList)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, btn)
    local tabEdge = strokeOn(btn, 1)

    local indicator = new("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(3, 20),
        BackgroundColor3 = Theme.accent,
        BorderSizePixel = 0,
        Visible = false,
    }, btn)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, indicator)
    accentGradient(indicator, 90)

    local icon = new("Frame", {
        Position = UDim2.fromOffset(15, 10),
        Size = UDim2.fromOffset(18, 18),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, btn)
    local iconParts = {}
    drawTabIcon(icon, tab, iconParts)

    local label = new("TextLabel", {
        Position = UDim2.fromOffset(42, 0),
        Size = UDim2.new(1, -50, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.font,
        TextSize = 13,
        TextColor3 = Theme.muted,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = tab,
    }, btn)

    btn.MouseEnter:Connect(function()
        if UI.activeTab ~= tab then
            tween(btn, { BackgroundTransparency = 0.55 }, 0.12)
            label.TextColor3 = Theme.text
            for _, part in ipairs(iconParts) do part.BackgroundColor3 = Theme.muted end
        end
    end)
    btn.MouseLeave:Connect(function()
        if UI.activeTab ~= tab then
            tween(btn, { BackgroundTransparency = 1 }, 0.16)
            label.TextColor3 = Theme.muted
            for _, part in ipairs(iconParts) do part.BackgroundColor3 = Theme.dim end
        end
    end)
    btn.InputBegan:Connect(function(input)
        if isClick(input) then
            Builder:openTab(tab)
        end
    end)

    self.tabButtons[tab] = { frame = btn, indicator = indicator, label = label, icon = icon, parts = iconParts, edge = tabEdge }
end

function Builder:createGroup(tabName, groupName)
    local tab = self.tabData[tabName]
    if not tab then return nil end
    if tab.groups[groupName] then return tab.groups[groupName] end

    local card = new("Frame", {
        Name = "Group_" .. groupName,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.panel2,
        BackgroundTransparency = 0.55,
        BorderSizePixel = 0,
    }, tab.scroll)
    new("UICorner", { CornerRadius = UDim.new(0, Theme.radius) }, card)
    strokeOn(card, 0.9)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 10),
        PaddingBottom = UDim.new(0, 12),
        PaddingLeft = UDim.new(0, 12),
        PaddingRight = UDim.new(0, 12),
    }, card)
    new("UIListLayout", {
        Padding = UDim.new(0, 4),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, card)

    local header = new("Frame", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundTransparency = 1,
        Active = true,
    }, card)

    local groupDot = iconPart(header, nil, 0, 14, 4, 4, Theme.accent2, 0, true)
    local chevron = new("TextLabel", {
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.fromOffset(16, 32),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 13,
        TextColor3 = Theme.accentSoft,
        Text = "v",
    }, header)

    local title = new("TextLabel", {
        Position = UDim2.fromOffset(28, 0),
        Size = UDim2.new(1, -80, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 12,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = string.upper(groupName),
    }, header)

    local countLabel = new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.fromOffset(46, 18),
        BackgroundColor3 = Theme.surface,
        BackgroundTransparency = 0.35,
        Font = Theme.fontBold,
        TextSize = 9,
        TextColor3 = Theme.muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        Text = "",
    }, header)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, countLabel)

    local content = new("Frame", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, card)
    new("UIListLayout", {
        Padding = UDim.new(0, 4),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, content)

    local group = {
        name = groupName,
        card = card,
        header = header,
        content = content,
        chevron = chevron,
        title = title,
        countLabel = countLabel,
        rows = {},
        collapsed = false,
    }
    tab.groups[groupName] = group
    self.groups[tabName .. "/" .. groupName] = group

    header.MouseEnter:Connect(function()
        title.TextColor3 = Theme.text
        chevron.TextColor3 = Theme.accent2
    end)
    header.MouseLeave:Connect(function()
        title.TextColor3 = Theme.muted
        chevron.TextColor3 = Theme.muted
    end)
    header.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        group.collapsed = not group.collapsed
        content.Visible = not group.collapsed
        chevron.Text = group.collapsed and ">" or "v"
    end)

    return group
end

function Builder:updateGroupVisibility(group)
    local any = false
    for _, row in ipairs(group.rows) do
        if row.Visible then
            any = true
            break
        end
    end
    group.card.Visible = any
end

function Builder:mountFeature(feature)
    local tab = self.tabData[feature.tab]
    if not tab then return nil end
    local group = tab.groups[feature.group] or self:createGroup(feature.tab, feature.group)
    if not group then return nil end

    local widget = Widgets[feature.type]
    if not widget then
        warn("[TRX//HUB] unknown widget type: " .. tostring(feature.type))
        return nil
    end

    local ok, row = pcall(widget, group.content, feature)
    if not ok or not row then
        warn("[TRX//HUB] failed to build " .. feature.id .. ": " .. tostring(row))
        return nil
    end

    table.insert(group.rows, row)
    self.rows[feature.id] = row
    group.countLabel.Text = tostring(#group.rows)

    Registry.visibility[feature.id] = {
        row = row,
        fn = feature.visibleIf,
        group = group,
    }

    local visible = true
    if feature.visibleIf then
        local okv, result = pcall(feature.visibleIf, Registry.flags)
        visible = okv and result ~= false
    end
    row.Visible = visible
    self:updateGroupVisibility(group)
    return row
end

function Builder:buildTab(tabName)
    if self.tabData[tabName] then return self.tabData[tabName] end
    local tabInfo = Registry.tabs[tabName]
    if not tabInfo then return nil end

    local frame = new("Frame", {
        Name = "TabFrame_" .. tabName,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
    }, self.contentHost)

    local headerBar = new("Frame", {
        Name = "TabHeader",
        Size = UDim2.new(1, 0, 0, 54),
        BackgroundTransparency = 1,
    }, frame)

    microLabel(headerBar, "TRX//HUB  /  " .. string.upper(tabName), 18, 6, 260)

    local dot = new("Frame", {
        Position = UDim2.fromOffset(18, 30),
        Size = UDim2.fromOffset(6, 6),
        BackgroundColor3 = Theme.accent2,
        BorderSizePixel = 0,
    }, headerBar)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)

    local title = new("TextLabel", {
        Position = UDim2.fromOffset(32, 20),
        Size = UDim2.new(1, -180, 0, 28),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 18,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = tabName,
    }, headerBar)

    local count = 0
    for _, group in pairs(tabInfo.groups) do
        count = count + #group.features
    end

    local pill = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -16, 0.5, 0),
        Size = UDim2.fromOffset(92, 22),
        BackgroundColor3 = Theme.surface,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
    }, headerBar)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)
    strokeOn(pill, 0.93)
    new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = Theme.fontMedium,
        TextSize = 11,
        TextColor3 = Theme.muted,
        Text = tostring(count) .. " features",
    }, pill)

    local divider = new("Frame", {
        Position = UDim2.fromOffset(18, 53),
        Size = UDim2.new(1, -36, 0, 1),
        BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 0.8,
        BorderSizePixel = 0,
    }, frame)
    accentGradient(divider, 0)

    local scroll = new("ScrollingFrame", {
        Position = UDim2.fromOffset(0, 58),
        Size = UDim2.new(1, 0, 1, -58),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.accent,
        ScrollBarImageTransparency = 0.45,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ClipsDescendants = true,
    }, frame)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 6),
        PaddingBottom = UDim.new(0, 16),
        PaddingLeft = UDim.new(0, 16),
        PaddingRight = UDim.new(0, 16),
    }, scroll)
    new("UIListLayout", {
        Padding = UDim.new(0, 10),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, scroll)

    local data = {
        frame = frame,
        scroll = scroll,
        title = title,
        groups = {},
    }
    self.tabData[tabName] = data

    for _, groupName in ipairs(tabInfo.groupOrder) do
        local groupInfo = tabInfo.groups[groupName]
        self:createGroup(tabName, groupName)
        local ordered = {}
        for index, feature in ipairs(groupInfo.features) do
            table.insert(ordered, { feature = feature, index = index })
        end
        table.sort(ordered, function(a, b)
            if a.feature.order == b.feature.order then
                return a.index < b.index
            end
            return a.feature.order < b.feature.order
        end)
        for _, entry in ipairs(ordered) do
            self:mountFeature(entry.feature)
        end
    end

    return data
end

function Builder:openTab(tabName)
    if not Registry.tabs[tabName] then return end
    if not self.tabData[tabName] then
        self:buildTab(tabName)
    end
    for name, data in pairs(self.tabData) do
        data.frame.Visible = (name == tabName)
    end
    UI.activeTab = tabName
    for name in pairs(self.tabButtons) do
        self:styleTabButton(name, name == tabName)
    end
    local data = self.tabData[tabName]
    if data then
        data.frame.Visible = true
        data.scroll.Position = UDim2.new(0, 8, 0, 58)
        tween(data.scroll, { Position = UDim2.fromOffset(0, 58) }, 0.18)
    end
    Popup.close()
    Tooltip.hide()
end

function Builder:refreshVisibility()
    for id, entry in pairs(Registry.visibility) do
        local visible = true
        if entry.fn then
            local ok, result = pcall(entry.fn, Registry.flags)
            visible = ok and result ~= false
        end
        if entry.row and entry.row.Parent then
            entry.row.Visible = visible
        end
    end
    for _, group in pairs(self.groups) do
        if group.card and group.card.Parent then
            self:updateGroupVisibility(group)
        end
    end
end

function Builder:scrollToFeature(feature)
    local row = self.rows[feature.id]
    local data = self.tabData[feature.tab]
    if not row or not data then return end
    local group = data.groups[feature.group]
    if group and group.collapsed then
        group.collapsed = false
        group.content.Visible = true
        group.chevron.Text = "v"
    end
    task.defer(function()
        task.wait(0.05)
        if not row.Parent then return end
        local scroll = data.scroll
        local target = row.AbsolutePosition.Y - scroll.AbsolutePosition.Y + scroll.CanvasPosition.Y - 76
        local maxY = math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteSize.Y)
        scroll.CanvasPosition = Vector2.new(0, clamp(target, 0, maxY))
        local flash = new("Frame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Theme.accent,
            BackgroundTransparency = 0.8,
            BorderSizePixel = 0,
            ZIndex = 5,
        }, row)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }, flash)
        tween(flash, { BackgroundTransparency = 1 }, 0.55)
        task.delay(0.6, function()
            if flash.Parent then flash:Destroy() end
        end)
    end)
end

function Builder:init(contentHost, tabList)
    self.contentHost = contentHost
    self.tabList = tabList
    for _, tabName in ipairs(Registry.tabOrder) do
        self:addTabButton(tabName)
    end
    Registry:onRegistered(function(feature)
        if not self.tabButtons[feature.tab] then
            self:addTabButton(feature.tab)
        end
        if self.tabData[feature.tab] then
            self:mountFeature(feature)
        end
    end)
end

--====================================================================
-- SEARCH
--====================================================================
local Search = { box = nil, overlay = nil }

function Search.init(parent)
    Search.overlay = new("Frame", {
        Name = "TRX_Search",
        Position = UDim2.fromOffset(14, 60),
        Size = UDim2.new(1, -28, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.panel2,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 500,
        ClipsDescendants = true,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, Search.overlay)
    gradientStroke(Search.overlay, 0.7, 1, 45)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 5),
        PaddingBottom = UDim.new(0, 5),
        PaddingLeft = UDim.new(0, 5),
        PaddingRight = UDim.new(0, 5),
    }, Search.overlay)
    new("UIListLayout", {
        Padding = UDim.new(0, 2),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, Search.overlay)
end

function Search.hide()
    if Search.overlay then
        Search.overlay.Visible = false
        for _, child in ipairs(Search.overlay:GetChildren()) do
            if child:IsA("Frame") then child:Destroy() end
        end
    end
end

function Search.query(text)
    if not Search.overlay then return end
    Search.hide()
    local query = string.lower(text or "")
    if query == "" then return end

    local results = {}
    for _, feature in ipairs(Registry.features) do
        local haystack = string.lower(feature.name .. " " .. feature.id .. " " .. feature.tab .. " " .. feature.group)
        if string.find(haystack, query, 1, true) then
            table.insert(results, feature)
        end
    end

    if #results == 0 then
        local empty = new("Frame", {
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundTransparency = 1,
        }, Search.overlay)
        new("TextLabel", {
            Position = UDim2.fromOffset(10, 0),
            Size = UDim2.new(1, -20, 1, 0),
            BackgroundTransparency = 1,
            Font = Theme.font,
            TextSize = 12,
            TextColor3 = Theme.dim,
            TextXAlignment = Enum.TextXAlignment.Left,
            Text = "No features match \"" .. tostring(text) .. "\"",
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, empty)
        Search.overlay.Visible = true
        return
    end

    for i = 1, math.min(#results, 8) do
        local feature = results[i]
        local row = new("Frame", {
            LayoutOrder = i,
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = Theme.surfaceHover,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Active = true,
        }, Search.overlay)
        new("UICorner", { CornerRadius = UDim.new(0, 7) }, row)

        local dot = new("Frame", {
            Position = UDim2.fromOffset(10, 13),
            Size = UDim2.fromOffset(6, 6),
            BackgroundColor3 = Theme.accent2,
            BorderSizePixel = 0,
        }, row)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)

        new("TextLabel", {
            Position = UDim2.fromOffset(24, 0),
            Size = UDim2.new(0.58, -24, 1, 0),
            BackgroundTransparency = 1,
            Font = Theme.fontMedium,
            TextSize = 12,
            TextColor3 = Theme.text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = feature.name,
        }, row)
        new("TextLabel", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.new(0.42, -10, 1, 0),
            BackgroundTransparency = 1,
            Font = Theme.font,
            TextSize = 10,
            TextColor3 = Theme.muted,
            TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = feature.tab .. " / " .. feature.group,
        }, row)
        row.MouseEnter:Connect(function()
            tween(row, { BackgroundTransparency = 0.45 }, 0.1)
        end)
        row.MouseLeave:Connect(function()
            tween(row, { BackgroundTransparency = 1 }, 0.14)
        end)
        row.InputBegan:Connect(function(input)
            if not isClick(input) then return end
            if Search.box then Search.box.Text = "" end
            Search.hide()
            Builder:openTab(feature.tab)
            Builder:scrollToFeature(feature)
        end)
    end
    Search.overlay.Visible = true
end

--====================================================================
-- WATERMARK
--====================================================================
local Watermark = { frame = nil }

function Watermark.build(gui)
    local frame = new("Frame", {
        Name = "TRX_Watermark",
        Position = UDim2.fromOffset(16, 16),
        Size = UDim2.fromOffset(252, 30),
        BackgroundColor3 = Theme.panel2,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
        ZIndex = 20,
    }, gui)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
    gradientStroke(frame, 0.78, 1, 45)
    local bar = new("Frame", {
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromOffset(3, 30),
        BackgroundColor3 = Theme.accent,
        BorderSizePixel = 0,
    }, frame)
    accentGradient(bar, 90)
    new("TextLabel", {
        Position = UDim2.fromOffset(13, 0),
        Size = UDim2.fromOffset(100, 30),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 11,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        RichText = true,
        Text = 'TRX<font color="rgb(167,139,250)">//</font>HUB',
    }, frame)
    new("Frame", {
        Position = UDim2.fromOffset(112, 9),
        Size = UDim2.fromOffset(1, 12),
        BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 0.82,
        BorderSizePixel = 0,
    }, frame)
    new("TextLabel", {
        Position = UDim2.fromOffset(122, 0),
        Size = UDim2.new(1, -130, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.font,
        TextSize = 11,
        TextColor3 = Theme.muted,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = tostring(LocalPlayer.Name),
    }, frame)
    Watermark.frame = frame
    return frame
end

--====================================================================
-- WINDOW
--====================================================================
Window = { root = nil, minimized = false, restoreSize = nil }

local function pointIn(input, frame)
    local pos = Vector2.new(input.Position.X, input.Position.Y)
    local a = frame.AbsolutePosition
    local s = frame.AbsoluteSize
    return pos.X >= a.X and pos.X <= a.X + s.X and pos.Y >= a.Y and pos.Y <= a.Y + s.Y
end

local function viewportOf(gui)
    local vp = gui.AbsoluteSize
    if vp.X <= 0 or vp.Y <= 0 then
        local camera = workspace and workspace.CurrentCamera
        vp = (camera and camera.ViewportSize) or Vector2.new(1280, 720)
    end
    return vp
end

local function detectGameName()
    local ok, info = pcall(function()
        return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
    end)
    if ok and type(info) == "table" and type(info.Name) == "string" and info.Name ~= "" then
        return info.Name
    end
    local placeId = nil
    pcall(function() placeId = game.PlaceId end)
    if placeId then return "PLACE  " .. tostring(placeId) end
    return "ROBLOX EXPERIENCE"
end

function Window.build(gui)
    local viewport = viewportOf(gui)
    local width = math.min(Theme.width, math.max(Theme.minWidth, viewport.X - 24))
    local height = math.min(Theme.height, math.max(Theme.minHeight, viewport.Y - 24))
    local startX = math.floor((viewport.X - width) * 0.5)
    local startY = math.floor((viewport.Y - height) * 0.5)

    local root = new("Frame", {
        Name = "TRX_Root",
        AnchorPoint = Vector2.new(0, 0),
        Position = UDim2.fromOffset(startX, startY),
        Size = UDim2.fromOffset(width, height),
        BackgroundColor3 = Theme.bg,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = 1,
    }, gui)
    new("UICorner", { CornerRadius = UDim.new(0, Theme.radius) }, root)
    new("UIGradient", {
        Rotation = 45,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Theme.bg2),
            ColorSequenceKeypoint.new(1, Theme.bg),
        }),
    }, root)
    local rootStroke = gradientStroke(root, 0.55, 1, 45)
    UI.root = root
    Window.root = root
    Window.x, Window.y, Window.w, Window.h = startX, startY, width, height

    local header = new("Frame", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, Theme.header),
        BackgroundColor3 = Theme.panel,
        BorderSizePixel = 0,
        Active = true,
    }, root)
    new("UICorner", { CornerRadius = UDim.new(0, 14) }, header)
    new("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Theme.panel2),
            ColorSequenceKeypoint.new(1, Theme.panel),
        }),
    }, header)

    local headerGlow = new("Frame", {
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 0.32,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, header)
    accentGradient(headerGlow, 0)

    local headerLine = new("Frame", {
        Position = UDim2.fromOffset(0, Theme.header - 1),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 0.78,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, header)
    accentGradient(headerLine, 0)

    local logo = new("Frame", {
        Position = UDim2.fromOffset(18, 15),
        Size = UDim2.fromOffset(32, 32),
        BackgroundColor3 = Theme.accent,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, header)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, logo)
    accentGradient(logo, 45)
    local logoInner = new("Frame", {
        Position = UDim2.fromOffset(1, 1),
        Size = UDim2.new(1, -2, 1, -2),
        BackgroundColor3 = Theme.panel,
        BackgroundTransparency = 0.82,
        BorderSizePixel = 0,
    }, logo)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, logoInner)
    new("TextLabel", {
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 17,
        TextColor3 = Theme.text,
        Text = "T",
        ZIndex = 4,
    }, logo)

    local brand = new("TextLabel", {
        Position = UDim2.fromOffset(62, 10),
        Size = UDim2.fromOffset(200, 24),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 18,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        RichText = true,
        Text = 'TRX<font color="rgb(167,139,250)">//</font>HUB',
        ZIndex = 3,
    }, header)
    local gameLabel = microLabel(header, "DETECTING EXPERIENCE...", 63, 35, 300)
    gameLabel.ZIndex = 3
    task.spawn(function()
        local name = detectGameName()
        if gameLabel.Parent then
            gameLabel.Text = string.upper(name) .. "  /  v" .. Theme.version
        end
    end)

    local closeBtn = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.fromOffset(30, 30),
        BackgroundColor3 = Theme.surfaceHover,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
        ZIndex = 3,
    }, header)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, closeBtn)
    local closeLabel = new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 17,
        TextColor3 = Theme.muted,
        Text = "X",
    }, closeBtn)

    local minBtn = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -52, 0.5, 0),
        Size = UDim2.fromOffset(30, 30),
        BackgroundColor3 = Theme.surfaceHover,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
        ZIndex = 3,
    }, header)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, minBtn)
    local minLabel = new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 19,
        TextColor3 = Theme.muted,
        Text = "-",
    }, minBtn)

    local sidebar = new("Frame", {
        Name = "Sidebar",
        Position = UDim2.fromOffset(0, Theme.header),
        Size = UDim2.new(0, Theme.sidebar, 1, -Theme.header),
        BackgroundColor3 = Theme.panel2,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
    }, root)
    new("UICorner", { CornerRadius = UDim.new(0, Theme.radius) }, sidebar)

    local sideEdge = new("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0, 1, 1, 0),
        BackgroundColor3 = Theme.accent,
        BackgroundTransparency = 0.82,
        BorderSizePixel = 0,
    }, sidebar)
    accentGradient(sideEdge, 90)

    local searchHolder = new("Frame", {
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 36),
        BackgroundColor3 = Theme.surface,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
    }, sidebar)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, searchHolder)
    local searchEdge = strokeOn(searchHolder, 0.9)
    local searchIcon = new("Frame", {
        Position = UDim2.fromOffset(10, 10),
        Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, searchHolder)
    local ring = iconPart(searchIcon, nil, 0, 0, 12, 12, Theme.accentSoft, 0, true)
    ring.BackgroundTransparency = 1
    new("UIStroke", {
        Color = Theme.accentSoft,
        Thickness = 2,
        Transparency = 0.05,
    }, ring)
    iconPart(searchIcon, nil, 9, 9, 2, 8, Theme.accentSoft, -45, true)
    local searchBox = new("TextBox", {
        Position = UDim2.fromOffset(34, 0),
        Size = UDim2.new(1, -40, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.font,
        TextSize = 12,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        PlaceholderText = "search features...",
        PlaceholderColor3 = Theme.dim,
        Text = "",
        ClearTextOnFocus = false,
    }, searchHolder)
    Search.box = searchBox

    searchBox.Focused:Connect(function()
        tween(searchEdge, { Transparency = 0.35 }, 0.12)
    end)
    searchBox.FocusLost:Connect(function()
        tween(searchEdge, { Transparency = 0.92 }, 0.14)
    end)

    microLabel(sidebar, "NAVIGATION", 16, 58, 120)
    local navDash = new("Frame", {
        Position = UDim2.fromOffset(10, 62),
        Size = UDim2.fromOffset(3, 3),
        BackgroundColor3 = Theme.accent2,
        BorderSizePixel = 0,
    }, sidebar)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, navDash)

    local tabList = new("ScrollingFrame", {
        Position = UDim2.fromOffset(10, 74),
        Size = UDim2.new(1, -20, 1, -218),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Theme.accent,
        ScrollBarImageTransparency = 0.6,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
    }, sidebar)
    new("UIListLayout", {
        Padding = UDim.new(0, 3),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, tabList)

    local profile = new("Frame", {
        Name = "ProfileCard",
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 12, 1, -78),
        Size = UDim2.new(1, -24, 0, 62),
        BackgroundColor3 = Theme.panel2,
        BackgroundTransparency = 0.4,
        BorderSizePixel = 0,
    }, sidebar)
    new("UICorner", { CornerRadius = UDim.new(0, 12) }, profile)
    gradientStroke(profile, 0.78, 1, 45)

    local avatarHolder = new("Frame", {
        Position = UDim2.fromOffset(8, 13),
        Size = UDim2.fromOffset(36, 36),
        BackgroundColor3 = Theme.surfaceActive,
        BorderSizePixel = 0,
    }, profile)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, avatarHolder)
    iconPart(avatarHolder, nil, 13, 7, 10, 10, Theme.accentSoft, 0, true)
    iconPart(avatarHolder, nil, 7, 20, 22, 12, Theme.accentSoft, 0, true)
    local avatarImage = new("ImageLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Image = "",
        ZIndex = 2,
    }, avatarHolder)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, avatarImage)
    task.spawn(function()
        local ok, image = pcall(function()
            return game:GetService("Players"):GetUserThumbnailAsync(
                LocalPlayer.UserId,
                Enum.ThumbnailType.HeadShot,
                Enum.ThumbnailSize.Size48x48
            )
        end)
        if ok and avatarImage.Parent then avatarImage.Image = image end
    end)

    local nameLabel = new("TextLabel", {
        Position = UDim2.fromOffset(52, 7),
        Size = UDim2.new(1, -60, 0, 15),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 11,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = tostring(LocalPlayer.Name),
    }, profile)
    microLabel(profile, "ID  " .. tostring(LocalPlayer.UserId), 52, 23, 116)
    local charLabel = microLabel(profile, "CHAR  " .. tostring(LocalPlayer.Character and LocalPlayer.Character.Name or "SPAWNING"), 52, 35, 116)
    task.spawn(function()
        local character = LocalPlayer.Character
        if not character then return end
        if charLabel.Parent then charLabel.Text = "CHAR  " .. tostring(character.Name) end
    end)
    local onlineDot = iconPart(profile, nil, 53, 53, 5, 5, Theme.success, 0, true)
    local onlineLabel = microLabel(profile, "ONLINE", 63, 48, 60)
    onlineLabel.TextColor3 = Theme.success

    new("TextLabel", {
        AnchorPoint = Vector2.new(0.5, 1),
        Position = UDim2.new(0.5, 0, 1, -66),
        Size = UDim2.new(1, -24, 0, 10),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 8,
        TextColor3 = Theme.dim,
        Text = "TRX//HUB  |  v" .. Theme.version,
    }, sidebar)

    local function sidebarButton(text, x, w, callback)
        local btn = new("Frame", {
            Position = UDim2.new(0, x, 1, -42),
            Size = UDim2.fromOffset(w, 30),
            BackgroundColor3 = Theme.surface,
            BackgroundTransparency = 0.35,
            BorderSizePixel = 0,
            Active = true,
        }, sidebar)
        new("UICorner", { CornerRadius = UDim.new(0, 8) }, btn)
        strokeOn(btn, 0.9)
        new("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Font = Theme.fontBold,
            TextSize = 10,
            TextColor3 = Theme.text,
            Text = text,
        }, btn)
        btn.MouseEnter:Connect(function()
            tween(btn, { BackgroundColor3 = Theme.surfaceActive, BackgroundTransparency = 0 }, 0.1)
        end)
        btn.MouseLeave:Connect(function()
            tween(btn, { BackgroundColor3 = Theme.surface, BackgroundTransparency = 0.35 }, 0.14)
        end)
        btn.InputBegan:Connect(function(input)
            if isClick(input) then callback() end
        end)
        return btn
    end

    local btnW = math.floor((Theme.sidebar - 26) / 3)
    sidebarButton("SAVE", 10, btnW, function()
        Config.save(false)
    end)
    sidebarButton("LOAD", 12 + btnW, btnW, function()
        Config.apply()
        Notifier.push("Config", "Loaded.")
    end)
    sidebarButton("RESET", 14 + btnW * 2, btnW, function()
        Config.reset(false)
    end)

    local contentHost = new("Frame", {
        Name = "Content",
        Position = UDim2.fromOffset(Theme.sidebar, Theme.header),
        Size = UDim2.new(1, -Theme.sidebar, 1, -Theme.header),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
    }, root)

    local resizeHandle = new("Frame", {
        Name = "ResizeHandle",
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -2, 1, -2),
        Size = UDim2.fromOffset(18, 18),
        BackgroundTransparency = 1,
        Active = true,
        ZIndex = 4,
    }, root)
    for i = 1, 3 do
        local tick = new("Frame", {
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -4 - (i - 1) * 5, 1, -4),
            Size = UDim2.fromOffset(14 - (i - 1) * 4, 2),
            BackgroundColor3 = Theme.accentSoft,
            BackgroundTransparency = 0.22,
            BorderSizePixel = 0,
            Rotation = -45,
            ZIndex = 5,
        }, resizeHandle)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, tick)
    end

    local miniLogo = new("TextLabel", {
        Name = "MiniLogo",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(120, 56),
        BackgroundTransparency = 1,
        Font = Theme.fontBold,
        TextSize = 30,
        TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
        RichText = true,
        Text = '<font color="rgb(255,255,255)">T</font><font color="rgb(255,212,59)">H</font>',
        Visible = false,
        ZIndex = 10,
        Active = true,
    }, root)

    -- drag: anchor is always (0,0), coordinates are absolute offsets
    local dragging = false
    local dragStart = nil
    local dragOrigin = nil
    header.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        if pointIn(input, closeBtn) or pointIn(input, minBtn) then return end
        dragging = true
        dragStart = Vector2.new(input.Position.X, input.Position.Y)
        dragOrigin = Vector2.new(Window.x, Window.y)
        Popup.close()
        Tooltip.hide()
    end)
    bind(UserInputService.InputChanged, function(input)
        if not dragging or not isMove(input) then return end
        local vp = viewportOf(gui)
        local dx = input.Position.X - dragStart.X
        local dy = input.Position.Y - dragStart.Y
        Window.x = clamp(math.floor(dragOrigin.X + dx), 0, math.max(0, vp.X - root.AbsoluteSize.X))
        Window.y = clamp(math.floor(dragOrigin.Y + dy), 0, math.max(0, vp.Y - root.AbsoluteSize.Y))
        root.Position = UDim2.fromOffset(Window.x, Window.y)
    end)
    bind(UserInputService.InputEnded, function(input)
        if isClick(input) and dragging then
            dragging = false
            Config.schedule()
        end
    end)

    -- resize
    local resizing = false
    local resizeStart = nil
    local resizeOrigin = nil
    resizeHandle.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        resizing = true
        resizeStart = Vector2.new(input.Position.X, input.Position.Y)
        resizeOrigin = Vector2.new(Window.w, Window.h)
        Popup.close()
        Tooltip.hide()
    end)
    bind(UserInputService.InputChanged, function(input)
        if not resizing or not isMove(input) then return end
        local vp = viewportOf(gui)
        local dx = input.Position.X - resizeStart.X
        local dy = input.Position.Y - resizeStart.Y
        local maxW = math.max(Theme.minWidth, vp.X - Window.x)
        local maxH = math.max(Theme.minHeight, vp.Y - Window.y)
        Window.w = clamp(math.floor(resizeOrigin.X + dx), Theme.minWidth, maxW)
        Window.h = clamp(math.floor(resizeOrigin.Y + dy), Theme.minHeight, maxH)
        root.Size = UDim2.fromOffset(Window.w, Window.h)
    end)
    bind(UserInputService.InputEnded, function(input)
        if isClick(input) and resizing then
            resizing = false
            Config.schedule()
        end
    end)

    local function hoverControl(frame, label, hoverColor)
        frame.MouseEnter:Connect(function()
            tween(frame, { BackgroundTransparency = 0.75 }, 0.1)
            label.TextColor3 = hoverColor or Theme.text
        end)
        frame.MouseLeave:Connect(function()
            tween(frame, { BackgroundTransparency = 1 }, 0.14)
            label.TextColor3 = Theme.muted
        end)
    end
    hoverControl(closeBtn, closeLabel, Theme.danger)
    hoverControl(minBtn, minLabel, Theme.accent2)

    closeBtn.InputBegan:Connect(function(input)
        if isClick(input) then
            root.Visible = false
            Popup.close()
            Tooltip.hide()
        end
    end)

    local miniW, miniH = 96, 56
    local function setMinimized(state)
        if Window.minimized == state then return end
        Window.minimized = state
        Popup.close()
        Tooltip.hide()
        sidebar.Visible = not state
        contentHost.Visible = not state
        resizeHandle.Visible = not state
        header.Visible = not state
        miniLogo.Visible = state
        root.BackgroundTransparency = state and 1 or 0
        rootStroke.Enabled = not state
        if state then
            root.Size = UDim2.fromOffset(miniW, miniH)
        else
            local vp = viewportOf(gui)
            Window.w = clamp(Window.w, Theme.minWidth, math.max(Theme.minWidth, vp.X))
            Window.h = clamp(Window.h, Theme.minHeight, math.max(Theme.minHeight, vp.Y))
            Window.x = clamp(Window.x, 0, math.max(0, vp.X - Window.w))
            Window.y = clamp(Window.y, 0, math.max(0, vp.Y - Window.h))
            root.Position = UDim2.fromOffset(Window.x, Window.y)
            root.Size = UDim2.fromOffset(Window.w, Window.h)
            Config.schedule()
        end
    end

    minBtn.InputBegan:Connect(function(input)
        if isClick(input) then setMinimized(not Window.minimized) end
    end)
    miniLogo.InputBegan:Connect(function(input)
        if isClick(input) then setMinimized(false) end
    end)

    -- search
    searchBox.TextChanged:Connect(function(text)
        Search.query(text)
    end)

    Search.init(contentHost)

    -- hide / show key
    bind(UserInputService.InputBegan, function(input)
        if input.KeyCode ~= Enum.KeyCode.RightShift then return end
        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
        if UserInputService:GetFocusedTextBox() then return end
        root.Visible = not root.Visible
        Popup.close()
        Tooltip.hide()
        if root.Visible then
            if Window.minimized then setMinimized(false) end
            local scale = root:FindFirstChildOfClass("UIScale")
            if scale then
                scale.Scale = 0.97
                tween(scale, { Scale = 1 }, 0.2)
            end
        end
    end)

    -- open animation
    local scale = new("UIScale", { Scale = 0.96 }, root)
    tween(scale, { Scale = 1 }, 0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

    Window.sidebar = sidebar
    Window.contentHost = contentHost
    Window.header = header
    Window.resizeHandle = resizeHandle

    return root, contentHost, tabList
end

function Window.getState()
    if not Window.root then return nil end
    return {
        x = Window.x,
        y = Window.y,
        w = Window.w,
        h = Window.h,
        tab = UI.activeTab,
    }
end

function Window.applyState(state)
    if type(state) ~= "table" or not Window.root then return end
    local vp = viewportOf(UI.gui)
    local w = clamp(tonumber(state.w) or Window.w, Theme.minWidth, math.max(Theme.minWidth, vp.X))
    local h = clamp(tonumber(state.h) or Window.h, Theme.minHeight, math.max(Theme.minHeight, vp.Y))
    local x = clamp(tonumber(state.x) or 0, 0, math.max(0, vp.X - w))
    local y = clamp(tonumber(state.y) or 0, 0, math.max(0, vp.Y - h))
    Window.x, Window.y, Window.w, Window.h = x, y, w, h
    Window.root.Position = UDim2.fromOffset(x, y)
    Window.root.Size = Window.minimized and UDim2.fromOffset(96, 56) or UDim2.fromOffset(w, h)
    if type(state.tab) == "string" and Registry.tabs[state.tab] then
        Builder:openTab(state.tab)
    end
end

--====================================================================
-- PUBLIC API
--====================================================================
local API = {
    Version = Theme.version,
    Flags = Registry.flags,
    Registry = Registry,
    Theme = Theme,
}

function API:Register(def)
    return Registry:register(def)
end

API.Feature = API.Register

function API:Get(id)
    return Registry:get(id)
end

function API:Set(id, value)
    Registry:set(id, value)
end

function API:OnChanged(id, fn)
    return Registry:onChanged(id, fn)
end

function API:OnPress(id, fn)
    return Registry:onPress(id, fn)
end

function API:Notify(title, text, duration)
    Notifier.push(title, text, duration)
end

function API:OpenTab(tab)
    Builder:openTab(tab)
end

function API:Toggle()
    if Window.root then
        Window.root.Visible = not Window.root.Visible
    end
end

function API:SaveConfig()
    Config.save(false)
end

function API:LoadConfig()
    Config.apply()
end

function API:ResetConfig()
    Config.reset(false)
end

function API:Destroy()
    pcall(function() Popup.close() end)
    for _, connection in ipairs(Connections) do
        pcall(function() connection:Disconnect() end)
    end
    Connections = {}
    if UI.gui then
        pcall(function() UI.gui:Destroy() end)
    end
    GENV.TRXHUB = nil
    GENV.TRXHUB_LOADED = nil
end

--====================================================================
-- DEMO FEATURES (delete this block and register your own)
--====================================================================
local function registerDemo()
    -- COMBAT / AIMBOT
    Registry:register({
        id = "aim_enabled", name = "Enabled", type = "toggle", default = false,
        tab = "Combat", group = "Aimbot", order = 1,
        desc = "Master switch for the aimbot module.",
    })
    Registry:register({
        id = "aim_key", name = "Aim Key", type = "keybind", default = "E",
        tab = "Combat", group = "Aimbot", order = 2,
        desc = "Hold or press to engage the aimbot.",
    })
    Registry:register({
        id = "aim_fov", name = "FOV", type = "slider", min = 0, max = 360, step = 1,
        default = 90, suffix = "deg", tab = "Combat", group = "Aimbot", order = 3,
        desc = "Field of view used for target selection.",
    })
    Registry:register({
        id = "aim_smooth", name = "Smoothing", type = "slider", min = 0, max = 100, step = 1,
        default = 35, suffix = "%", tab = "Combat", group = "Aimbot", order = 4,
        desc = "Higher values make the aim path softer.",
    })
    Registry:register({
        id = "aim_part", name = "Hitbox", type = "dropdown",
        options = { "Head", "Neck", "Chest", "Pelvis" }, default = "Head",
        tab = "Combat", group = "Aimbot", order = 5,
        desc = "Bone priority for the aimbot.",
    })
    Registry:register({
        id = "aim_visible", name = "Visible Check", type = "toggle", default = true,
        tab = "Combat", group = "Aimbot", order = 6,
        desc = "Only target players with line of sight.",
    })
    Registry:register({
        id = "aim_team", name = "Team Check", type = "toggle", default = true,
        tab = "Combat", group = "Aimbot", order = 7,
        desc = "Skip teammates when selecting targets.",
    })
    Registry:register({
        id = "aim_color", name = "FOV Color", type = "color",
        default = Color3.fromRGB(139, 92, 246),
        tab = "Combat", group = "Aimbot", order = 8,
        desc = "Color of the FOV circle overlay.",
    })

    -- COMBAT / TRIGGERBOT
    Registry:register({
        id = "trig_enabled", name = "Enabled", type = "toggle", default = false,
        tab = "Combat", group = "Triggerbot", order = 1,
        desc = "Fire automatically when the crosshair is on a target.",
    })
    Registry:register({
        id = "trig_delay", name = "Delay", type = "slider", min = 0, max = 500, step = 10,
        default = 80, suffix = "ms", tab = "Combat", group = "Triggerbot", order = 2,
        desc = "Wait time before firing.",
    })
    Registry:register({
        id = "trig_key", name = "Trigger Key", type = "keybind", default = "MouseButton2",
        tab = "Combat", group = "Triggerbot", order = 3,
        desc = "Key that arms the triggerbot.",
    })

    -- VISUAL / ESP
    Registry:register({
        id = "esp_enabled", name = "Enabled", type = "toggle", default = true,
        tab = "Visual", group = "ESP", order = 1,
        desc = "Master switch for player visuals.",
    })
    Registry:register({
        id = "esp_box", name = "Boxes", type = "toggle", default = true,
        tab = "Visual", group = "ESP", order = 2, visibleIf = function(f) return f.esp_enabled end,
        desc = "Draw a 2D box around players.",
    })
    Registry:register({
        id = "esp_name", name = "Names", type = "toggle", default = true,
        tab = "Visual", group = "ESP", order = 3, visibleIf = function(f) return f.esp_enabled end,
        desc = "Show player names above boxes.",
    })
    Registry:register({
        id = "esp_health", name = "Health Bar", type = "toggle", default = true,
        tab = "Visual", group = "ESP", order = 4, visibleIf = function(f) return f.esp_enabled end,
        desc = "Draw a health bar next to boxes.",
    })
    Registry:register({
        id = "esp_skeleton", name = "Skeleton", type = "toggle", default = false,
        tab = "Visual", group = "ESP", order = 5, visibleIf = function(f) return f.esp_enabled end,
        desc = "Draw bone connections.",
    })
    Registry:register({
        id = "esp_distance", name = "Max Distance", type = "slider", min = 50, max = 2000, step = 50,
        default = 500, suffix = "m", tab = "Visual", group = "ESP", order = 6,
        visibleIf = function(f) return f.esp_enabled end,
        desc = "Players further than this are ignored.",
    })
    Registry:register({
        id = "esp_color", name = "ESP Color", type = "color",
        default = Color3.fromRGB(34, 211, 238),
        tab = "Visual", group = "ESP", order = 7, visibleIf = function(f) return f.esp_enabled end,
        desc = "Primary color for all ESP elements.",
    })
    Registry:register({
        id = "esp_team", name = "Team Color", type = "toggle", default = false,
        tab = "Visual", group = "ESP", order = 8, visibleIf = function(f) return f.esp_enabled end,
        desc = "Color players by their team.",
    })

    -- VISUAL / WORLD
    Registry:register({
        id = "world_night", name = "Night Mode", type = "toggle", default = false,
        tab = "Visual", group = "World", order = 1,
        desc = "Darken the world for better contrast.",
    })
    Registry:register({
        id = "world_fov", name = "Camera FOV", type = "slider", min = 70, max = 120, step = 1,
        default = 90, tab = "Visual", group = "World", order = 2,
        desc = "Camera field of view.",
    })
    Registry:register({
        id = "world_fog", name = "Remove Fog", type = "toggle", default = true,
        tab = "Visual", group = "World", order = 3,
        desc = "Clear distance fog.",
    })

    -- MOVEMENT
    Registry:register({
        id = "move_speed", name = "Walk Speed", type = "slider", min = 16, max = 200, step = 1,
        default = 16, tab = "Movement", group = "Movement", order = 1,
        desc = "Character walk speed.",
    })
    Registry:register({
        id = "move_jump", name = "Jump Power", type = "slider", min = 50, max = 200, step = 5,
        default = 50, tab = "Movement", group = "Movement", order = 2,
        desc = "Character jump power.",
    })
    Registry:register({
        id = "move_fly", name = "Fly", type = "toggle", default = false,
        tab = "Movement", group = "Movement", order = 3,
        desc = "Enable flight.",
    })
    Registry:register({
        id = "move_fly_key", name = "Fly Key", type = "keybind", default = "F",
        tab = "Movement", group = "Movement", order = 4,
        desc = "Toggle flight with this key.",
    })
    Registry:register({
        id = "move_noclip", name = "Noclip", type = "toggle", default = false,
        tab = "Movement", group = "Movement", order = 5,
        desc = "Walk through walls.",
    })
    Registry:register({
        id = "move_bhop", name = "Bunny Hop", type = "toggle", default = true,
        tab = "Movement", group = "Movement", order = 6,
        desc = "Auto jump on landing.",
    })

    -- MOVEMENT / UTILITY
    Registry:register({
        id = "tp_button", name = "Teleport to Spawn", type = "button",
        buttonText = "Teleport", tab = "Movement", group = "Utility", order = 1,
        desc = "Demo button wired to a notification.",
        callback = function(_, reason)
            if reason == "press" then
                Notifier.push("Teleport", "Demo action fired.")
            end
        end,
    })
    Registry:register({
        id = "tp_waypoint", name = "Waypoint", type = "textbox",
        placeholder = "x, y, z", default = "",
        tab = "Movement", group = "Utility", order = 2,
        desc = "Store a custom waypoint string.",
    })

    -- MISC / INTERFACE
    Registry:register({
        id = "ui_watermark", name = "Watermark", type = "toggle", default = true,
        tab = "Misc", group = "Interface", order = 1,
        desc = "Show the TRX//HUB watermark.",
        callback = function(value)
            if Watermark.frame then
                Watermark.frame.Visible = value ~= false
            end
        end,
    })
    Registry:register({
        id = "ui_notify", name = "Test Notification", type = "button",
        buttonText = "Notify", tab = "Misc", group = "Interface", order = 2,
        desc = "Push a toast to the notifier.",
        callback = function(_, reason)
            if reason == "press" then
                Notifier.push("TRX//HUB", "UI framework is alive.")
            end
        end,
    })
    Registry:register({
        id = "ui_hide", name = "Hide UI", type = "button",
        buttonText = "Hide", tab = "Misc", group = "Interface", order = 3,
        desc = "Hide the window. Press RightShift to bring it back.",
        callback = function(_, reason)
            if reason == "press" and Window.root then
                Window.root.Visible = false
            end
        end,
    })

    -- MISC / CONFIG
    Registry:register({
        id = "cfg_save", name = "Save Config", type = "button",
        buttonText = "Save", tab = "Misc", group = "Config", order = 1,
        desc = "Write current flags to disk.",
        callback = function(_, reason)
            if reason == "press" then Config.save(false) end
        end,
    })
    Registry:register({
        id = "cfg_load", name = "Load Config", type = "button",
        buttonText = "Load", tab = "Misc", group = "Config", order = 2,
        desc = "Read flags from disk and apply them.",
        callback = function(_, reason)
            if reason == "press" then
                Config.apply()
                Notifier.push("Config", "Loaded.")
            end
        end,
    })
    Registry:register({
        id = "cfg_reset", name = "Reset Config", type = "button", badge = "DANGER",
        buttonText = "Reset", tab = "Misc", group = "Config", order = 3,
        desc = "Restore every feature to its default value.",
        callback = function(_, reason)
            if reason == "press" then Config.reset(false) end
        end,
    })
    Registry:register({
        id = "cfg_unload", name = "Unload UI", type = "button", badge = "DANGER",
        buttonText = "Unload", tab = "Misc", group = "Config", order = 4,
        desc = "Destroy the interface and release connections.",
        callback = function(_, reason)
            if reason == "press" then
                task.defer(function() API:Destroy() end)
            end
        end,
    })

    -- MISC / FUN
    Registry:register({
        id = "fun_multi", name = "Panels", type = "multi",
        options = { "FPS", "Ping", "Time", "Server" },
        default = { FPS = true },
        tab = "Misc", group = "Fun", order = 1,
        desc = "Multi-select demo widget.",
    })
    Registry:register({
        id = "fun_tag", name = "Custom Tag", type = "textbox",
        placeholder = "TRX//HUB", default = "",
        tab = "Misc", group = "Fun", order = 2,
        desc = "Free text stored in the flag table.",
    })
    Registry:register({
        id = "fun_copy", name = "Copy Invite", type = "button",
        buttonText = "Copy", tab = "Misc", group = "Fun", order = 3,
        desc = "Copy the demo string to clipboard.",
        callback = function(_, reason)
            if reason ~= "press" then return end
            local text = "TRX//HUB"
            if type(setclipboard) == "function" then
                pcall(setclipboard, text)
                Notifier.push("Clipboard", "Copied: " .. text)
            else
                Notifier.push("Clipboard", "Executor has no setclipboard.")
            end
        end,
    })
    Registry:register({
        id = "fun_divider", name = "divider", type = "divider",
        tab = "Misc", group = "Fun", order = 4,
    })
    Registry:register({
        id = "fun_note", name = "Semua widget di atas dibangun dari manifest.", type = "label",
        tab = "Misc", group = "Fun", order = 5,
    })
end

--====================================================================
-- GAME PROFILE — Ikan untuk Hewan Rahasia! (107192230357786)
-- Manifest ini ikut ter-upload bersama GUI. Loader hanya perlu
-- memasang TRXFISH agar callback di bawah menemukan aksi nyata.
--====================================================================

local function fishAction(name, ...)
    local fish = GENV.TRXFISH
    if type(fish) ~= "table" or type(fish.Action) ~= "table" then return end
    local fn = fish.Action[name]
    if type(fn) ~= "function" then return end
    local ok, err = pcall(fn, ...)
    if not ok then print("[TRX//HUB] " .. tostring(name) .. ": " .. tostring(err)) end
end

local function fishRunner(action)
    local fish = GENV.TRXFISH
    if type(fish) ~= "table" or type(fish.Runner) ~= "table" then return end
    local fn = fish.Runner[action]
    if type(fn) == "function" then pcall(fn) end
end

local function fishRefresh()
    local fish = GENV.TRXFISH
    if type(fish) == "table" and type(fish.Refresh) == "function" then pcall(fish.Refresh) end
end

local GAME_PROFILE = {
    placeId = 107192230357786,
    name = "Ikan untuk Hewan Rahasia!",
    manifests = {
        { id = "fish_auto", name = "Auto Cast", type = "toggle", tab = "Fishing", group = "Casting", order = 1, default = false, badge = "CORE", desc = "Otomatis lempar kail, tunggu bite, lalu klaim hasil." },
        { id = "fish_bug", name = "Fish Cast Bug", type = "toggle", tab = "Fishing", group = "Casting", order = 2, default = false, badge = "OPT", desc = "Optimasi cast lewat SetSetting + PlayerCast." },
        { id = "fish_strategy", name = "Cast Strategy", type = "dropdown", tab = "Fishing", group = "Casting", order = 3, default = "Basic", options = { "Basic", "Fast", "Perfect", "Safe" }, desc = "Basic aman, Fast delay minimum, Perfect power penuh." },
        { id = "fish_cast_delay", name = "Cast Delay", type = "slider", tab = "Fishing", group = "Casting", order = 4, default = 1.4, min = 0.2, max = 5, step = 0.1, suffix = "s", desc = "Jeda sebelum CastEnd dipanggil." },
        { id = "fish_bite_timeout", name = "Bite Timeout", type = "slider", tab = "Fishing", group = "Casting", order = 5, default = 6, min = 1, max = 20, step = 1, suffix = "s", desc = "Batas tunggu bite sebelum siklus diulang." },
        { id = "fish_castnow", name = "Cast Sekarang", type = "button", tab = "Fishing", group = "Casting", order = 6, buttonText = "CAST", desc = "Satu siklus cast tanpa Auto Cast." },
        { id = "fish_claim", name = "Auto Claim Catch", type = "toggle", tab = "Fishing", group = "Catch", order = 1, default = true, desc = "Klaim hasil tangkapan otomatis." },
        { id = "fish_store", name = "Auto Store Beast", type = "toggle", tab = "Fishing", group = "Catch", order = 2, default = true, desc = "Simpan beast ke pen lalu isi pen." },
        { id = "fish_sell", name = "Auto Sell", type = "toggle", tab = "Fishing", group = "Catch", order = 3, default = false, desc = "Jual hasil tiap siklus." },
        { id = "fish_sellall", name = "Sell All", type = "button", tab = "Fishing", group = "Catch", order = 4, buttonText = "SELL ALL", desc = "Jual seluruh inventory." },

        { id = "up_auto", name = "Auto Upgrade", type = "toggle", tab = "Progression", group = "Upgrade", order = 1, default = false, badge = "AUTO", desc = "Beli tier saat currency melewati threshold." },
        { id = "up_target", name = "Target Tier", type = "slider", tab = "Progression", group = "Upgrade", order = 2, default = 10, min = 1, max = 50, step = 1, desc = "Tier yang akan dibeli." },
        { id = "up_threshold", name = "Min Currency", type = "slider", tab = "Progression", group = "Upgrade", order = 3, default = 50, min = 0, max = 100000, step = 50, desc = "Jangan upgrade di bawah nilai ini." },
        { id = "up_tier", name = "Buy Tier", type = "button", tab = "Progression", group = "Upgrade", order = 4, buttonText = "UPGRADE", desc = "Beli tier sekarang." },
        { id = "code_list", name = "Kode Redeem", type = "textbox", tab = "Progression", group = "Boost", order = 1, default = "", placeholder = "CODE1, CODE2, CODE3", desc = "Pisahkan kode dengan koma/spasi." },
        { id = "code_redeem", name = "Redeem", type = "button", tab = "Progression", group = "Boost", order = 2, buttonText = "REDEEM", desc = "Redeem semua kode." },
        { id = "boost_double", name = "Double Rep", type = "toggle", tab = "Progression", group = "Boost", order = 3, default = false, desc = "Aktifkan DoubleRep tiap loop." },
        { id = "boost_training", name = "Auto Training", type = "toggle", tab = "Progression", group = "Boost", order = 4, default = false, desc = "Training otomatis." },

        { id = "mut_all", name = "Mutation All", type = "toggle", tab = "Inventory", group = "Mutation", order = 1, default = false, badge = "MASS", desc = "Mutasi seluruh beast yang cocok filter." },
        { id = "mut_filter", name = "Filter Beast", type = "multi", tab = "Inventory", group = "Mutation", order = 2, default = { All = true }, options = { "All", "Frog", "Abyss Crab", "Other" }, desc = "All atau kosong = semua beast." },
        { id = "mut_delay", name = "Mutation Delay", type = "slider", tab = "Inventory", group = "Mutation", order = 3, default = 0.6, min = 0.1, max = 5, step = 0.1, suffix = "s", desc = "Jeda antar mutasi." },
        { id = "mut_now", name = "Mutasi Sekarang", type = "button", tab = "Inventory", group = "Mutation", order = 4, buttonText = "MUTATE ALL", desc = "Mutasi massal sekali jalan." },
        { id = "equip_best", name = "Equip Best", type = "toggle", tab = "Inventory", group = "Equip", order = 1, default = false, badge = "SMART", desc = "Pasang beast statistik terbaik." },
        { id = "equip_stat", name = "Sort By", type = "dropdown", tab = "Inventory", group = "Equip", order = 2, default = "Power", options = { "Power", "Rarity", "Level" }, desc = "Acuan urutan beast." },
        { id = "equip_count", name = "Slot Count", type = "slider", tab = "Inventory", group = "Equip", order = 3, default = 3, min = 1, max = 8, step = 1, desc = "Jumlah beast yang dipasang." },
        { id = "equip_now", name = "Equip Best Now", type = "button", tab = "Inventory", group = "Equip", order = 4, buttonText = "EQUIP BEST", desc = "Equip terbaik sekali jalan." },

        { id = "grind_master", name = "Grind Master", type = "toggle", tab = "Grind", group = "Loop", order = 1, default = false, badge = "LOOP", desc = "Loop grinding tanpa pengawasan." },
        { id = "grind_delay", name = "Loop Delay", type = "slider", tab = "Grind", group = "Loop", order = 2, default = 2, min = 0.5, max = 15, step = 0.5, suffix = "s", desc = "Jeda tiap siklus loop." },
        { id = "grind_hatch", name = "Auto Hatch", type = "toggle", tab = "Grind", group = "Loop", order = 3, default = false, desc = "NestHatch otomatis." },
        { id = "grind_nest", name = "Nest Insta", type = "toggle", tab = "Grind", group = "Loop", order = 4, default = false, desc = "NestInsta otomatis." },
        { id = "grind_pirate", name = "Pirate Raid", type = "toggle", tab = "Grind", group = "Loop", order = 5, default = false, desc = "PirateRaid otomatis." },
        { id = "grind_ghost", name = "Ghost Sea", type = "toggle", tab = "Grind", group = "Loop", order = 6, default = false, desc = "GhostSea otomatis." },
        { id = "grind_rejoin", name = "AFK Rejoin", type = "toggle", tab = "Grind", group = "Loop", order = 7, default = false, desc = "Rejoin saat loop terlalu lama." },
        { id = "grind_status", name = "Status", type = "label", tab = "Grind", group = "Loop", order = 8 },

        { id = "set_safe", name = "Safe Mode", type = "toggle", tab = "Settings", group = "Advanced", order = 1, default = true, badge = "SAFE", desc = "Pattern remote konservatif saja." },
        { id = "set_debug", name = "Debug Log", type = "toggle", tab = "Settings", group = "Advanced", order = 2, default = false, desc = "Print tiap pemanggilan remote." },
        { id = "set_min_gap", name = "Min Gap", type = "slider", tab = "Settings", group = "Advanced", order = 3, default = 0.08, min = 0.02, max = 1, step = 0.02, suffix = "s", desc = "Jeda minimal antar remote." },
        { id = "set_masterkey", name = "Master Key", type = "keybind", tab = "Settings", group = "Advanced", order = 4, default = "RightControl", desc = "Start/stop semua loop." },
        { id = "stop_all", name = "Stop Semua", type = "button", tab = "Settings", group = "Advanced", order = 5, buttonText = "STOP", desc = "Hentikan runner." },
        { id = "reload_remote", name = "Refresh Remote", type = "button", tab = "Settings", group = "Advanced", order = 6, buttonText = "RESCAN", desc = "Pindai ulang remote." },
        { id = "set_info", name = "Info", type = "label", tab = "Settings", group = "Advanced", order = 7 },
    },
    callbacks = {
        fish_auto = function(v, reason) if reason == "set" and v then fishRunner("start") end end,
        fish_castnow = function(_, reason) if reason == "press" then fishAction("cast", true) end end,
        fish_sellall = function(_, reason) if reason == "press" then fishAction("sellAll") end end,
        up_auto = function(v, reason) if reason == "set" and v then fishRunner("start") end end,
        up_tier = function(_, reason) if reason == "press" then fishAction("buyTier") end end,
        code_redeem = function(_, reason) if reason == "press" then fishAction("redeem") end end,
        boost_double = function(v, reason) if reason == "set" and v then fishRunner("start") end end,
        boost_training = function(v, reason) if reason == "set" and v then fishRunner("start") end end,
        mut_all = function(v, reason) if reason == "set" and v then fishRunner("start") end end,
        mut_now = function(_, reason) if reason == "press" then fishAction("mutateAll") end end,
        equip_best = function(v, reason) if reason == "set" and v then fishRunner("start") end end,
        equip_now = function(_, reason) if reason == "press" then fishAction("equipBest") end end,
        grind_master = function(v, reason) if reason == "set" and v then fishRunner("start") end end,
        stop_all = function(_, reason) if reason == "press" then fishRunner("stop") end end,
        reload_remote = function(_, reason) if reason == "press" then fishRefresh() end end,
    },
}

local function registerGameProfile()
    for _, manifest in ipairs(GAME_PROFILE.manifests) do
        local copy = {}
        for key, value in pairs(manifest) do copy[key] = value end
        local cb = GAME_PROFILE.callbacks[manifest.id]
        if cb then copy.callback = cb end
        Registry:register(copy)
    end
    if type(GENV.TRXFISH) == "table" then
        Registry:set("set_info", "TRX//FISH v" .. tostring(GENV.TRXFISH.Version) .. " | Place " .. tostring(GAME_PROFILE.placeId))
    end
end

local function currentPlaceId()
    local ok, id = pcall(function() return game.PlaceId end)
    return ok and id or nil
end

--====================================================================
-- BOOT
--====================================================================
local function boot()
    local data = Config.load()
    if data then
        if type(data.flags) == "table" then
            local decoded = {}
            for id, raw in pairs(data.flags) do
                decoded[id] = decodeValue(raw)
            end
            Registry.saved = decoded
        end
        Registry.windowState = data.window
    end

    local placeId = currentPlaceId()
    local external = GENV.TRXFISH_MANIFESTS
    if type(external) == "table" and #external > 0 then
        for _, manifest in ipairs(external) do
            Registry:register(manifest)
        end
    elseif placeId == GAME_PROFILE.placeId then
        registerGameProfile()
    else
        registerDemo()
    end

    local gui = new("ScreenGui", {
        Name = "TRXHUB",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 9999,
    })
    protectGui(gui)
    local parent = guiParent()
    local ok = pcall(function() gui.Parent = parent end)
    if not ok then
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
    UI.gui = gui

    Notifier.init(gui)
    Tooltip.init(gui)
    Popup.init(gui)

    local root, contentHost, tabList = Window.build(gui)
    Builder:init(contentHost, tabList)
    Watermark.build(gui)

    if Registry.tabOrder[1] then
        Builder:openTab(Registry.tabOrder[1])
    end
    if type(Registry.windowState) == "table" then
        Window.applyState(Registry.windowState)
    end

    for _, feature in ipairs(Registry.features) do
        if feature.callback then
            pcall(feature.callback, Registry.flags[feature.id], "init")
        end
    end

    Builder:refreshVisibility()
    Config.schedule()

    API.Gui = gui
    GENV.TRXHUB = API
    GENV.TRXHUB_LOADED = true

    Notifier.push("TRX//HUB", "Loaded. RightShift toggles the window.")
end

boot()

