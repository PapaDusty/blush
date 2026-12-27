--!nocheck
--[[ ==========================================================================
     Library.lua — "lowercase dark dashboard" UI library
     Self-contained. Returns the Library table. No demo UI. No prints on load.
     ========================================================================== ]]

local Library = {}
Library.Flags = {}
Library.Version = "1.0.0"

--============================================================================
-- SERVICES / SAFE GLOBALS
--============================================================================
local Players          = game:GetService("Players")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local TextService      = game:GetService("TextService")
local RunService       = game:GetService("RunService")
local StatsService     = game:GetService("Stats")
local LocalPlayer      = Players.LocalPlayer

local function tryCall(fn, ...)
    local ok, res = pcall(fn, ...)
    if ok then return res end
    return nil
end

local MarketplaceService = tryCall(function() return game:GetService("MarketplaceService") end)

-- executor globals, all guarded ------------------------------------------------
local cloneref = (function()
    local f = tryCall(function() return getgenv and getgenv().cloneref end)
    if type(f) == "function" then return f end
    f = tryCall(function() return getfenv().cloneref end)
    if type(f) == "function" then return f end
    return function(o) return o end
end)()

--============================================================================
-- SMALL HELPERS
--============================================================================
-- {inst, base} pairs, so the Text Size setting can retune every label at once
local TextSizeBindings = {}

-- applied before Text so labels never render a frame in the fallback font
local TEXT_PROPS_FIRST = {
    Font = true, TextSize = true, TextColor3 = true,
    RichText = true, TextScaled = true, LineHeight = true,
}

local function new(class, props, parent)
    local inst = Instance.new(class)
    if props then
        for k, v in pairs(props) do
            if k ~= "Parent" and TEXT_PROPS_FIRST[k] then
                pcall(function() inst[k] = v end)
            end
        end
        for k, v in pairs(props) do
            if k ~= "Parent" and not TEXT_PROPS_FIRST[k] then
                pcall(function() inst[k] = v end)
            end
        end
        if props.TextSize and (inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")) then
            table.insert(TextSizeBindings, { inst = inst, base = props.TextSize - (Library._textBoost or 2) })
        end
    end
    if parent then inst.Parent = parent end
    return inst
end

local function tween(inst, props, time, style, dir)
    local t = TweenService:Create(
        inst,
        TweenInfo.new(time or 0.15, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
        props
    )
    t:Play()
    return t
end

local function textWidth(text, size, font)
    local ok, v = pcall(function()
        return TextService:GetTextSize(text, size, font, Vector2.new(4000, 200))
    end)
    if ok and v then return v.X end
    return #tostring(text) * (size * 0.55)
end

--============================================================================
-- THEME
--============================================================================
local Theme = {
    Window   = Color3.fromHex("111113"),
    Sidebar  = Color3.fromHex("0c0c0e"),
    Card     = Color3.fromHex("18181b"),
    Input    = Color3.fromHex("202024"),
    Hover    = Color3.fromHex("2a2a2f"),
    Text     = Color3.fromHex("f2f2f4"),
    Muted    = Color3.fromHex("5d5d65"),
    Hint     = Color3.fromHex("5d5d65"),
    Accent   = Color3.fromRGB(93, 63, 211),
    Danger   = Color3.fromHex("f0525f"),
    Divider  = Color3.fromRGB(255, 255, 255),
    DividerT = 0.93,
}
Library.Theme = Theme

local FONT_MED    = Enum.Font.BuilderSansMedium
local FONT_BOLD   = Enum.Font.BuilderSansBold

Library._textBoost = 2
Library._pickerClosers = {}
local function T(n) return n + (Library._textBoost or 2) end

--============================================================================
-- ACCENT REGISTRY
--============================================================================
local AccentBindings   = {}   -- {inst=, prop=}
local AccentCallbacks  = {}   -- function(color)

local function accent(inst, prop)
    inst[prop] = Theme.Accent
    table.insert(AccentBindings, {inst = inst, prop = prop})
    return inst
end

local function onAccentChange(fn)
    table.insert(AccentCallbacks, fn)
end

function Library:SetAccent(color)
    Theme.Accent = color
    for i = #AccentBindings, 1, -1 do
        local b = AccentBindings[i]
        if b.inst and b.inst.Parent then
            pcall(function() b.inst[b.prop] = color end)
        else
            table.remove(AccentBindings, i)
        end
    end
    for _, fn in ipairs(AccentCallbacks) do
        pcall(fn, color)
    end
end

-- every theme recolours the surfaces as well as the accent
local SURFACES = { "Window", "Sidebar", "Card", "Input", "Hover" }

local function tintedSurfaces(color, strength)
    local h, s = color:ToHSV()
    s = math.min(s, 1) * (strength or 0.45)
    return {
        Window  = Color3.fromHSV(h, s, 0.085),
        Sidebar = Color3.fromHSV(h, s, 0.062),
        Card    = Color3.fromHSV(h, s * 0.9, 0.125),
        Input   = Color3.fromHSV(h, s * 0.85, 0.17),
        Hover   = Color3.fromHSV(h, s * 0.8, 0.215),
    }
end

local function neutralSurfaces(window, sidebar, card, input, hover)
    return {
        Window = Color3.fromHex(window), Sidebar = Color3.fromHex(sidebar),
        Card = Color3.fromHex(card), Input = Color3.fromHex(input), Hover = Color3.fromHex(hover),
    }
end

Library.Themes = {}
Library._themeName = "Callback"
Library._themeListeners = {}

function Library:AddTheme(name, color, description, surfaces)
    local theme = surfaces or tintedSurfaces(color)
    theme.Name, theme.Color, theme.Description = name, color, description or "Custom theme"
    table.insert(self.Themes, theme)
    for _, fn in ipairs(self._themeListeners) do pcall(fn) end
end

do
    local rgb = Color3.fromRGB
    local original = neutralSurfaces("111113", "0c0c0e", "18181b", "202024", "2a2a2f")
    Library:AddTheme("Callback", rgb(93, 63, 211), "The original violet", original)
    Library:AddTheme("Vault",    rgb(128, 112, 255), "Deep navy and violet", tintedSurfaces(rgb(100, 110, 255), 0.6))
    Library:AddTheme("Nova",     rgb(22, 211, 234), "Synthwave cyan glow")
    Library:AddTheme("Rose",     rgb(255, 80, 100), "Soft rose red")
    Library:AddTheme("Sakura",   rgb(244, 63, 160), "Pink blossom")
    Library:AddTheme("Ember",    rgb(249, 115, 22), "Molten amber glow")
    Library:AddTheme("Forest",   rgb(16, 185, 129), "Emerald canopy")
    Library:AddTheme("Indigo",   rgb(99, 102, 241), "Twilight indigo")
    Library:AddTheme("Magenta",  rgb(217, 70, 239), "Neon orchid")
    Library:AddTheme("Ocean",    rgb(87, 170, 255), "Open-water sapphire")
    Library:AddTheme("Crimson",  rgb(239, 68, 68), "Blood-velvet red")
    Library:AddTheme("Lime",     rgb(132, 204, 22), "Radioactive lime")
    Library:AddTheme("Gold",     rgb(255, 200, 87), "Gilded glow")
    Library:AddTheme("Aurora",   rgb(77, 234, 212), "Northern lights")
    Library:AddTheme("Lavender", rgb(183, 148, 246), "Quiet purple haze")
    Library:AddTheme("White",    rgb(235, 235, 235), "Clean monochrome",
        neutralSurfaces("121212", "0b0b0b", "1a1a1a", "242424", "2e2e2e"))
    Library:AddTheme("Slate",    rgb(59, 130, 246), "Cool steel grey",
        neutralSurfaces("1b1e25", "15171d", "23272f", "2e333d", "383e4a"))
    Library:AddTheme("Mocha",    rgb(250, 179, 135), "Warm coffee",
        tintedSurfaces(rgb(200, 130, 90), 0.55))
end

function Library:SetTheme(name)
    for _, th in ipairs(self.Themes) do
        if th.Name == name then
            self._themeName = name
            -- repaint anything still wearing one of the old surface colours
            local map = {}
            for _, key in ipairs(SURFACES) do
                map[Theme[key]:ToHex()] = th[key]
            end
            for _, key in ipairs(SURFACES) do Theme[key] = th[key] end
            if self.Gui then
                for _, obj in ipairs(self.Gui:GetDescendants()) do
                    if obj:IsA("GuiObject") and not obj:GetAttribute("NoRecolor") then
                        local replacement = map[obj.BackgroundColor3:ToHex()]
                        if replacement then obj.BackgroundColor3 = replacement end
                    end
                end
            end
            self:SetAccent(th.Color)
            for _, fn in ipairs(self._themeListeners) do pcall(fn) end
            return true
        end
    end
    return false
end

Library._scale = 1
function Library:SetScale(s)
    s = math.clamp(tonumber(s) or 1, 0.6, 1.6)
    self._scale = s
    if self._scaleObj and self._scaleObj.Parent then
        tween(self._scaleObj, { Scale = s }, 0.18, Enum.EasingStyle.Quint)
    end
end

function Library:SetTextSize(b)
    b = math.clamp(tonumber(b) or 2, 0, 8)
    self._textBoost = b
    for i = #TextSizeBindings, 1, -1 do
        local t = TextSizeBindings[i]
        if t.inst and t.inst.Parent then
            pcall(function() t.inst.TextSize = t.base + b end)
        else
            table.remove(TextSizeBindings, i)
        end
    end
end

--============================================================================
-- CONNECTION REGISTRY
--============================================================================
Library._connections = {}
function Library:_connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(self._connections, c)
    return c
end
local function connect(signal, fn)
    return Library:_connect(signal, fn)
end

--============================================================================
-- FLAGS
--============================================================================
Library._flagListeners = {}

function Library:_onFlag(flag, fn)
    if not flag then return end
    self._flagListeners[flag] = self._flagListeners[flag] or {}
    table.insert(self._flagListeners[flag], fn)
end

function Library:_setFlag(flag, value)
    if not flag then return end
    self.Flags[flag] = value
    local list = self._flagListeners[flag]
    if list then
        for _, fn in ipairs(list) do pcall(fn, value) end
    end
end

--============================================================================
-- ICONS  —  "rbxassetid://1234567890"
--============================================================================
local Icons = {
    -- built-in UI icons
    logo       = "rbxassetid://109028225963082",
    settings   = "rbxassetid://101463883805422",
    search     = "rbxassetid://125618569555993",
    arrowDown  = "rbxassetid://95086910949405",
    arrowUp    = "rbxassetid://124630674114245",
    arrowRight = "rbxassetid://126507964682213",
    resize     = "rbxassetid://90927792586571",

}
Library.Icons = Icons

local SHADOW_IMAGE = ""

-- accepts "rbxassetid://123", "123", 123, a name from Library.Icons, or {Image=...}
local function normalizeId(v)
    if type(v) == "number" then return "rbxassetid://" .. tostring(math.floor(v)) end
    if type(v) == "string" then
        if v == "" then return nil end
        if v:match("^%d+$") then return "rbxassetid://" .. v end
        return v
    end
    return nil
end

-- accepts an id, a Library.Icons name, {Image=...} or a list of fallback ids
local function resolveIcon(def)
    local candidates = {}
    local function push(v)
        local id = normalizeId(v)
        if id then table.insert(candidates, id) end
    end
    if type(def) == "string" then
        local named = Icons[def]
        if type(named) == "table" then
            for _, v in ipairs(named) do push(v) end
        elseif named ~= nil then
            push(named)
        end
        if def:match("^rbxasset") or def:match("^%d+$") then push(def) end
    elseif type(def) == "number" then
        push(def)
    elseif type(def) == "table" then
        if def.Image ~= nil then
            push(def.Image)
        else
            for _, v in ipairs(def) do push(v) end
            if type(def.Fallbacks) == "table" then
                for _, v in ipairs(def.Fallbacks) do push(v) end
            end
        end
    end
    if #candidates == 0 then return nil end
    return { Candidates = candidates }
end

local function makeIcon(parent, def, size, color, position, anchorPoint, zindex)
    local holder = new("Frame", {
        Name = "Icon",
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(size, size),
        Position = position or UDim2.fromOffset(0, 0),
        AnchorPoint = anchorPoint or Vector2.new(0, 0),
        ZIndex = zindex or 2,
    }, parent)

    local resolved = resolveIcon(def)
    if resolved then
        new("ImageLabel", {
            Name = "IconImage",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Image = resolved.Candidates[1],
            ImageColor3 = color,
            ScaleType = Enum.ScaleType.Fit,
            ZIndex = holder.ZIndex,
        }, holder)
    end
    return holder
end

local function setIconColor(icon, color)
    local img = icon:FindFirstChild("IconImage")
    if img then img.ImageColor3 = color end
end

local function tweenIconColor(icon, color, time)
    local img = icon:FindFirstChild("IconImage")
    if img then
        tween(img, { ImageColor3 = color }, time or 0.15)
        return
    end
    setIconColor(icon, color)
end

-- one arrowDown icon, rotated 180° when open — a single clean flip
local function makeArrow(parent, size, color, position, anchorPoint, zindex)
    local holder = makeIcon(parent, "arrowDown", size, color, position, anchorPoint, zindex)
    local arrow = { Icon = holder, Open = false }

    function arrow:Set(open, animate)
        open = open and true or false
        self.Open = open
        local rot = open and 180 or 0
        if animate == false then
            holder.Rotation = rot
        else
            tween(holder, { Rotation = rot }, 0.2, Enum.EasingStyle.Quint)
        end
    end

    function arrow:SetColor(c) setIconColor(holder, c) end
    return arrow
end

--============================================================================
-- SINGLE-INSTANCE SAFETY
--============================================================================
local ENV = (function()
    local g = tryCall(function() return getgenv() end)
    if type(g) == "table" then return g end
    return _G
end)()

if ENV.__LowerCaseDashboard then
    pcall(function() ENV.__LowerCaseDashboard:Unload() end)
end
ENV.__LowerCaseDashboard = Library

--============================================================================
-- ROOT GUI
--============================================================================
local gui = new("ScreenGui", {
    Name = "ui_" .. tostring(math.random(100000, 999999)),
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
    DisplayOrder = 2147483000,
})
Library.Gui = gui

-- the menu lives directly in CoreGui (no executor hide/protect wrapper), so it
-- can be found and tweaked at runtime through the executor
do
    local placed = pcall(function()
        gui.Parent = game:GetService("CoreGui")
    end)
end

-- pre-warm the font files so text never flashes in the fallback font
do
    local warm = {}
    for _, f in ipairs({ FONT_MED, FONT_BOLD }) do
        table.insert(warm, new("TextLabel", {
            Text = "warmup", Font = f, TextSize = 12,
            Position = UDim2.fromOffset(-200, -200), Size = UDim2.fromOffset(120, 20),
            BackgroundTransparency = 1,
        }, gui))
    end
    for _ = 1, 3 do
        pcall(function() RunService.Heartbeat:Wait() end)
    end
    for _, l in ipairs(warm) do pcall(function() l:Destroy() end) end
end

local notifyHolder = new("Frame", {
    Name = "Notifs",
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -16, 1, -16),
    Size = UDim2.new(0, 310, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    ZIndex = 800,
}, gui)
new("UIListLayout", {
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
    VerticalAlignment = Enum.VerticalAlignment.Bottom,
    HorizontalAlignment = Enum.HorizontalAlignment.Right,
}, notifyHolder)

Library._alive = true

--============================================================================
-- NOTIFICATIONS
--============================================================================
local notifyOrder = 0
Library._notifyEnabled = true
function Library:SetNotifications(state)
    self._notifyEnabled = state and true or false
end

function Library:Notify(opts)
    if self._notifyEnabled == false then return end
    opts = opts or {}
    notifyOrder = notifyOrder + 1

    local card = new("Frame", {
        Name = "Toast",
        BackgroundColor3 = Theme.Sidebar,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = notifyOrder,
        ZIndex = 801,
    }, notifyHolder)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, card)
    local stroke = new("UIStroke", {
        Color = Theme.Divider, Transparency = 0.92, Thickness = 1,
    }, card)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 16), PaddingBottom = UDim.new(0, 16),
        PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16),
    }, card)
    new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, card)

    local titleRow = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24),
        LayoutOrder = 1, ZIndex = 802,
    }, card)

    local titleX = 0
    local logo = nil
    if self._logoImage then
        logo = new("ImageLabel", {
            BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(22, 22),
            Image = self._logoImage,
            ImageColor3 = self._logoColoring and Theme.Accent or Color3.new(1, 1, 1),
            ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 803,
        }, titleRow)
        titleX = 30
    end

    local titleLbl = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, titleX, 0, 0),
        Size = UDim2.new(1, -titleX, 1, 0),
        Font = FONT_MED, TextSize = T(14), TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, Text = opts.Title or "notice",
        TextTransparency = 1, ZIndex = 803,
    }, titleRow)

    local contentLbl = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, Font = FONT_MED, TextSize = T(13),
        TextColor3 = Theme.Muted, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
        Text = opts.Content or "", TextTransparency = 1, LayoutOrder = 2, ZIndex = 802,
    }, card)

    stroke.Transparency = 1

    tween(card, { BackgroundTransparency = 0 }, 0.15)
    tween(titleLbl, { TextTransparency = 0 }, 0.15)
    tween(contentLbl, { TextTransparency = 0 }, 0.15)
    tween(stroke, { Transparency = 0.92 }, 0.15)
    if logo then tween(logo, { ImageTransparency = 0 }, 0.15) end

    task.delay(opts.Duration or 4, function()
        if not card or not card.Parent then return end
        tween(card, { BackgroundTransparency = 1 }, 0.2)
        tween(titleLbl, { TextTransparency = 1 }, 0.2)
        tween(contentLbl, { TextTransparency = 1 }, 0.2)
        tween(stroke, { Transparency = 1 }, 0.2)
        if logo then tween(logo, { ImageTransparency = 1 }, 0.2) end
        task.delay(0.25, function()
            if card then card:Destroy() end
        end)
    end)
end

--============================================================================
-- CONTROL FACTORY (shared by cards and tab-strip containers)
--============================================================================
local ControlMethods = {}

local function markRow(host, row, name)
    row:SetAttribute("RowName", tostring(name or ""))
    -- a card is its own host; tab-strip containers point back at their card via host.Card
    local card = host.Card or host
    table.insert(card._rows, row)
    return row
end

local function applyOnlyIf(control, opts)
    local dep = opts.OnlyIf
    if not dep then return end
    local depFlag  = dep.Flag or dep.flag or dep[1]
    local depValue = dep.Value
    if depValue == nil then depValue = dep.value end
    if depValue == nil then depValue = true end
    local function check()
        local show = Library.Flags[depFlag] == depValue
        -- remembered on the row so the search filter doesn't un-hide it
        if control.Frame then control.Frame:SetAttribute("DepHidden", not show) end
        control:SetVisible(show)
    end
    Library:_onFlag(depFlag, check)
    check()
end

local MOUSE_BINDS = {
    MouseButton1 = "MB1", MouseButton2 = "MB2", MouseButton3 = "MB3",
    MouseButton4 = "MB4", MouseButton5 = "MB5",
}
local SIDE_VK = { MB4 = 0x05, MB5 = 0x06 }
local sideListeners = {}
local sideDown = {}

local function onSideButton(fn)
    table.insert(sideListeners, fn)
end

connect(RunService.Heartbeat, function()
    if #sideListeners == 0 or type(iskeypressed) ~= "function" then return end
    if type(isrbxactive) == "function" and not isrbxactive() then return end
    for name, vk in pairs(SIDE_VK) do
        local ok, down = pcall(iskeypressed, vk)
        down = ok and down == true
        if down and not sideDown[name] then
            for _, fn in ipairs(sideListeners) do pcall(fn, name) end
        end
        sideDown[name] = down
    end
end)

-- flag -> function(savedValue). Lets a config update the control, not just the table
Library._loaders = {}
Library._noSave = {}

local function keyFromName(name)
    if type(name) ~= "string" or name == "" then return nil end
    for enumName, short in pairs(MOUSE_BINDS) do
        if short == name then
            local ok, v = pcall(function() return Enum.UserInputType[enumName] end)
            return ok and v or name
        end
    end
    local ok, key = pcall(function() return Enum.KeyCode[name] end)
    return ok and key or nil
end

-- ---------------------------------------------------------------- TOGGLE ----
local function createToggleBase(host, opts, isSwitch)
    opts = opts or {}
    local flag = opts.Flag or opts.Name
    local row = new("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, host.RowH or 18),
    }, host.RowsFrame)
    markRow(host, row, opts.Name)

    local btn = new("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        Text = "", AutoButtonColor = false,
    }, row)

    local SW_W, SW_H, KNOB, KNOB_PAD = 34, 18, 12, 3
    local checkRight = not isSwitch
    local box, check, knob
    if isSwitch then
        box = new("Frame", {
            Size = UDim2.fromOffset(SW_W, SW_H),
            Position = UDim2.new(1, 0, 0.5, 0),
            AnchorPoint = Vector2.new(1, 0.5),
            BackgroundColor3 = Theme.Input,
        }, row)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, box)
        knob = new("Frame", {
            Size = UDim2.fromOffset(KNOB, KNOB),
            Position = UDim2.new(0, KNOB_PAD, 0.5, 0),
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundColor3 = Color3.new(1, 1, 1),
        }, box)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
    else
        box = new("Frame", {
            Size = UDim2.fromOffset(18, 18),
            Position = checkRight and UDim2.new(1, 0, 0.5, 0) or UDim2.new(0, 0, 0.5, 0),
            AnchorPoint = checkRight and Vector2.new(1, 0.5) or Vector2.new(0, 0.5),
            BackgroundColor3 = Theme.Input,
        }, row)
        new("UICorner", { CornerRadius = UDim.new(0, 4) }, box)

        check = new("ImageLabel", {
            BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 1), Size = UDim2.fromOffset(13, 13),
            Image = "rbxassetid://98637737663707", ImageColor3 = Color3.new(0, 0, 0),
            ImageTransparency = 1,
        }, box)
    end

    local iconX = 0
    if opts.Icon then
        makeIcon(row, opts.Icon, 14, Theme.Muted, UDim2.new(0, 0, 0.5, 0), Vector2.new(0, 0.5), 2)
        iconX = 20
    end

    local labelX = ((isSwitch or checkRight) and 0 or 28) + iconX
    local rightReserve = isSwitch and (SW_W + 8) or (checkRight and 28 or 0)
    local chipOffset = isSwitch and (SW_W + 8) or (checkRight and 26 or 0)
    local labelColor = opts.Danger and Theme.Danger or Theme.Text
    local label = new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, labelX, 0, 0),
        Size = UDim2.new(1, -(labelX + rightReserve), 1, 0),
        Font = FONT_MED, TextSize = T(host.TextBase or 13), TextColor3 = labelColor,
        TextXAlignment = Enum.TextXAlignment.Left, Text = opts.Name or "Toggle",
    }, row)

    local labelW = textWidth(label.Text, T(host.TextBase or 13), FONT_MED)

    if opts.Badge then
        local txt = string.upper(opts.Badge)
        local bw = textWidth(txt, T(9), FONT_MED) + 12
        local badge = new("Frame", {
            Position = UDim2.new(0, labelX + labelW + 8, 0.5, -9),
            Size = UDim2.fromOffset(bw, 18),
            BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.75,
        }, row)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, badge)
        new("TextLabel", {
            BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            Font = FONT_MED, TextSize = T(9), TextColor3 = Color3.new(1, 1, 1), Text = txt,
        }, badge)
        onAccentChange(function(c)
            if badge.Parent then badge.BackgroundColor3 = c end
        end)
    end

    local value = opts.Default == true
    local control = { Frame = row, Flag = flag }

    local keybindObj
    if opts.Keybind ~= nil or opts.Keybind == nil and opts.Name and opts.WithKeybind then
        -- handled below
    end

    local function render(animate)
        local t = animate and 0.12 or 0
        tween(box, { BackgroundColor3 = value and Theme.Accent or Theme.Input }, t)
        if isSwitch then
            tween(knob, {
                Position = UDim2.new(0, value and (SW_W - KNOB - KNOB_PAD) or KNOB_PAD, 0.5, 0),
            }, t, Enum.EasingStyle.Quint)
        else
            tween(check, { ImageTransparency = value and 0 or 1 }, t)
        end
    end

    onAccentChange(function(c)
        if box and box.Parent then box.BackgroundColor3 = value and c or Theme.Input end
    end)

    function control:Set(v)
        value = v and true or false
        render(true)
        Library:_setFlag(flag, value)
        if opts.Callback then
            local ok, err = pcall(opts.Callback, value)
            if not ok then warn("[library] toggle callback error: " .. tostring(err)) end
        end
        Library:_refreshBinds()
    end
    function control:Get() return value end
    function control:SetVisible(v) row.Visible = v and true or false end

    connect(btn.MouseButton1Click, function()
        control:Set(not value)
    end)

    -- keybind chip on the toggle row
    if opts.Keybind ~= nil then
        local chipHolder = new("Frame", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -chipOffset, 0.5, 0),
            Size = UDim2.fromOffset(0, 18),
            AutomaticSize = Enum.AutomaticSize.X,
        }, row)
        new("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            Padding = UDim.new(0, 4),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, chipHolder)

        local chip = new("TextButton", {
            BackgroundColor3 = Theme.Input,
            AutoButtonColor = false,
            Size = UDim2.fromOffset(0, 18),
            Text = "", TextSize = T(13), Font = FONT_MED,
            TextColor3 = Theme.Muted,
        }, chipHolder)
        new("UICorner", { CornerRadius = UDim.new(0, 4) }, chip)
        local noneIcon = new("ImageLabel", {
            BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 12),
            Image = "rbxassetid://116061195824555", ImageColor3 = Theme.Hint, Visible = false,
        }, chip)
        local bindKey, bindName = nil, nil
        local listening = false
        local listenConn
        local lastStop = 0

        local function chipRender()
            if listening then
                noneIcon.Visible = false
                chip.Text = "..."
                chip.TextColor3 = Theme.Accent
                chip.Size = UDim2.fromOffset(math.max(18, textWidth(chip.Text, T(13), FONT_MED) + 12), 18)
            elseif bindName then
                noneIcon.Visible = false
                chip.Text = bindName
                chip.TextColor3 = Theme.Muted
                chip.Size = UDim2.fromOffset(math.max(18, textWidth(chip.Text, T(13), FONT_MED) + 12), 18)
            else
                chip.Text = ""
                noneIcon.Visible = true
                chip.Size = UDim2.fromOffset(18, 18)
            end
        end

        local function stopListening()
            listening = false
            lastStop = os.clock()
            if listenConn then
                pcall(function() listenConn:Disconnect() end)
                listenConn = nil
            end
            chipRender()
        end

        local function startListening()
            if listening then return end
            listening = true
            chipRender()
            listenConn = UserInputService.InputBegan:Connect(function(input, gp)
                if not listening then return end
                if input.UserInputType == Enum.UserInputType.Keyboard then
                    if input.KeyCode == Enum.KeyCode.Escape then
                        stopListening()
                        return
                    elseif input.KeyCode == Enum.KeyCode.Backspace then
                        bindKey, bindName = nil, nil
                    else
                        bindKey, bindName = input.KeyCode, input.KeyCode.Name
                    end
                elseif MOUSE_BINDS[input.UserInputType.Name] then
                    bindKey, bindName = input.UserInputType, MOUSE_BINDS[input.UserInputType.Name]
                else
                    return
                end
                stopListening()
                if opts.KeybindCallback then pcall(opts.KeybindCallback, bindKey, bindName) end
                Library:_setFlag((flag or "toggle") .. "_keybind", bindName)
                Library:_refreshBinds()
            end)
            table.insert(Library._connections, listenConn)
        end

        connect(chip.MouseButton1Click, function()
            if listening then stopListening() else startListening() end
        end)

        onSideButton(function(name)
            if listening then
                bindKey, bindName = name, name
                stopListening()
                if opts.KeybindCallback then pcall(opts.KeybindCallback, bindKey, bindName) end
                Library:_setFlag((flag or "toggle") .. "_keybind", bindName)
                Library:_refreshBinds()
            elseif bindName == name and os.clock() - lastStop >= 0.15 then
                control:Set(not value)
            end
        end)

        -- pressing the bound key flips the toggle
        connect(UserInputService.InputBegan, function(input, gp)
            if gp or listening or not bindKey then return end
            if os.clock() - lastStop < 0.15 then return end -- ignore the press that just set the bind
            if input.KeyCode == bindKey or input.UserInputType == bindKey then
                control:Set(not value)
            end
        end)

        if typeof(opts.Keybind) == "EnumItem" then
            bindKey, bindName = opts.Keybind, opts.Keybind.Name
        elseif type(opts.Keybind) == "string" and opts.Keybind ~= "" then
            bindName = opts.Keybind
        end
        chipRender()

        Library._loaders[(flag or "toggle") .. "_keybind"] = function(name)
            bindKey, bindName = keyFromName(name), name
            chipRender()
            Library:_setFlag((flag or "toggle") .. "_keybind", name)
            Library:_refreshBinds()
        end

        control.Keybind = {
            Get = function() return bindKey end,
            GetName = function() return bindName end,
        }
        Library:_registerBind(flag, opts.Name, function() return bindName end, function() return value end)
    end

    control:Set(value == true and true or false)
    Library._loaders[flag] = function(v) control:Set(v) end
    applyOnlyIf(control, opts)
    return control
end

local function createCheckbox(host, opts)
    return createToggleBase(host, opts, false)
end

local function createToggle(host, opts)
    return createToggleBase(host, opts, true)
end

-- ---------------------------------------------------------------- SLIDER ----
local function decimalsFor(step)
    local s = tostring(step)
    local dot = s:find("%.")
    if dot then return #s - dot end
    return 0
end

local function createSlider(host, opts)
    opts = opts or {}
    local flag    = opts.Flag or opts.Name
    local min     = opts.Min or 0
    local max     = opts.Max or 100
    local inc     = opts.Increment or 1
    local suffix  = opts.Suffix or ""
    local decimals = decimalsFor(inc)
    local value   = opts.Default or min

    local row = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40),
    }, host.RowsFrame)
    markRow(host, row, opts.Name)

    local label = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(1, -64, 0, 18), Font = FONT_MED, TextSize = T(host.TextBase or 13),
        TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
        Text = opts.Name or "Slider",
    }, row)

    local valueLbl = new("TextLabel", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 64, 0, 18),
        Font = FONT_MED, TextSize = T(host.TextBase or 13), TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Right, Text = "",
    }, row)

    local hit = new("TextButton", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 24),
        Size = UDim2.new(1, 0, 0, 16), Text = "", AutoButtonColor = false,
    }, row)

    local track = new("Frame", {
        BackgroundColor3 = Theme.Input, AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, 0, 0, 4),
    }, hit)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)

    local fill = new("Frame", {
        BackgroundColor3 = Theme.Accent, Size = UDim2.new(0, 0, 1, 0),
    }, track)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)

    local thumb = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(11, 11), BackgroundColor3 = Color3.new(1, 1, 1),
    }, track)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, thumb)

    onAccentChange(function(c)
        if fill and fill.Parent then fill.BackgroundColor3 = c end
    end)

    local control = { Frame = row, Flag = flag }

    local function alpha()
        if max == min then return 0 end
        return (value - min) / (max - min)
    end

    local function renderValue()
        local txt
        if decimals > 0 then
            txt = string.format("%." .. decimals .. "f", value) .. suffix
        else
            txt = tostring(math.floor(value + 0.5)) .. suffix
        end
        valueLbl.Text = txt
        tween(fill, { Size = UDim2.new(alpha(), 0, 1, 0) }, 0.08)
        tween(thumb, { Position = UDim2.new(alpha(), 0, 0.5, 0) }, 0.08)
    end

    function control:Set(v, silent)
        v = tonumber(v) or min
        v = math.clamp(v, min, max)
        if inc > 0 then
            v = math.floor(v / inc + 0.5) * inc
        end
        value = v
        renderValue()
        Library:_setFlag(flag, value)
        if not silent and opts.Callback then
            local ok, err = pcall(opts.Callback, value)
            if not ok then warn("[library] slider callback error: " .. tostring(err)) end
        end
    end
    function control:Get() return value end
    function control:SetVisible(v) row.Visible = v and true or false end

    local dragging = false
    local function updateFromX(px)
        local rel = (px - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
        rel = math.clamp(rel, 0, 1)
        control:Set(min + (max - min) * rel)
    end

    connect(hit.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            updateFromX(input.Position.X)
            tween(thumb, { Size = UDim2.fromOffset(13, 13) }, 0.1)
        end
    end)
    connect(hit.MouseEnter, function()
        tween(thumb, { Size = UDim2.fromOffset(13, 13) }, 0.12)
    end)
    connect(hit.MouseLeave, function()
        if not dragging then tween(thumb, { Size = UDim2.fromOffset(11, 11) }, 0.12) end
    end)
    connect(UserInputService.InputChanged, function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            updateFromX(input.Position.X)
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            if dragging then
                dragging = false
                tween(thumb, { Size = UDim2.fromOffset(11, 11) }, 0.12)
            end
        end
    end)

    control:Set(value, true)
    Library._loaders[flag] = function(v) control:Set(v) end
    applyOnlyIf(control, opts)
    return control
end

-- -------------------------------------------------------------- DROPDOWN ----
local function createDropdown(host, opts)
    opts = opts or {}
    local flag = opts.Flag or opts.Name
    local options = opts.Options or {}
    local multi = opts.Multi == true

    local row = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28),
    }, host.RowsFrame)
    markRow(host, row, opts.Name)

    local nameX = 0
    if opts.Icon then
        makeIcon(row, opts.Icon, 14, Theme.Muted, UDim2.new(0, 0, 0.5, 0), Vector2.new(0, 0.5), 2)
        nameX = 20
    end
    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, nameX, 0, 0),
        Size = UDim2.new(0.52, -(nameX + 8), 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
        Font = FONT_MED, TextSize = T(host.TextBase or 13), TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, Text = opts.Name or "Dropdown",
    }, row)

    -- the box sits on the far right, level with the name
    local box = new("TextButton", {
        BackgroundColor3 = Theme.Input, AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(0.48, 0, 0, 28),
        AutoButtonColor = false, Text = "",
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, box)
    new("UISizeConstraint", { MaxSize = Vector2.new(220, 28) }, box)

    local selLbl = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 10, 0, 0),
        Size = UDim2.new(1, -34, 1, 0), Font = FONT_MED, TextSize = T(host.TextBase or 13),
        TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = "",
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, box)

    local arrow = makeArrow(box, 16, Theme.Muted, UDim2.new(1, -14, 0.5, 0), Vector2.new(0.5, 0.5), 2)

    local control = { Frame = row, Flag = flag }
    local value = opts.Default
    if multi then
        value = type(value) == "table" and value or {}
    end

    local listHolder, catcher
    local listW = 0

    local function displayText()
        if multi then
            if #value == 0 then return "none" end
            return table.concat(value, ", ")
        end
        return tostring(value or "none")
    end

    local function render()
        selLbl.Text = displayText()
        selLbl.TextColor3 = (value == nil or (multi and #value == 0)) and Theme.Muted or Theme.Text
    end

    local function closeList(instant)
        local lh, ct = listHolder, catcher
        listHolder, catcher = nil, nil
        if ct then ct:Destroy() end
        arrow:Set(false, not instant)
        if lh then
            if instant then
                lh:Destroy()
            else
                tween(lh, { Size = UDim2.new(0, listW, 0, 0) }, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                task.delay(0.16, function() if lh then lh:Destroy() end end)
            end
        end
    end

    local function openList(instant)
        if listHolder then closeList(); return end
        arrow:Set(true, not instant)

        catcher = new("TextButton", {
            BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            Text = "", AutoButtonColor = false, ZIndex = 629,
        }, gui)
        connect(catcher.MouseButton1Click, function() closeList() end)

        local scale = Library._scale or 1
        local rowH = 26
        local listH = math.min(#options * rowH + 8, 180)

        local absPos = box.AbsolutePosition
        local absSize = box.AbsoluteSize
        listW = math.max(absSize.X / scale, 150)

        listHolder = new("ScrollingFrame", {
            BackgroundColor3 = Theme.Input,
            AnchorPoint = Vector2.new(0, 0),
            Position = UDim2.fromOffset(absPos.X + absSize.X - listW * scale, absPos.Y + absSize.Y + 66),
            Size = UDim2.new(0, listW, 0, instant and listH or 0),
            ScrollBarThickness = 2, ScrollBarImageColor3 = Theme.Muted,
            CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            BorderSizePixel = 0, ZIndex = 630,
        }, gui)
        new("UIScale", { Scale = scale }, listHolder)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }, listHolder)
        new("UIPadding", {
            PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4),
            PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4),
        }, listHolder)
        new("UIListLayout", { Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder }, listHolder)

        if not instant then
            tween(listHolder, { Size = UDim2.new(0, listW, 0, listH) }, 0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        end

        for i, opt in ipairs(options) do
            local optStr = tostring(opt)
            local isSel = multi and table.find(value, optStr) ~= nil or (not multi and value == opt)

            local item = new("TextButton", {
                BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, rowH),
                Text = "", AutoButtonColor = false, LayoutOrder = i, ZIndex = 631,
            }, listHolder)

            local lbl = new("TextLabel", {
                BackgroundTransparency = 1, Position = UDim2.new(0, 6, 0, 0),
                Size = UDim2.new(1, -12, 1, 0), Font = FONT_MED, TextSize = T(host.TextBase or 13),
                TextColor3 = isSel and Theme.Accent or Theme.Text,
                TextXAlignment = Enum.TextXAlignment.Left, Text = optStr, ZIndex = 632,
            }, item)
            if isSel then accent(lbl, "TextColor3") end

            connect(item.MouseEnter, function()
                tween(item, { BackgroundTransparency = 0.92 }, 0.1)
                item.BackgroundColor3 = Theme.Card
            end)
            connect(item.MouseLeave, function()
                tween(item, { BackgroundTransparency = 1 }, 0.1)
            end)

            connect(item.MouseButton1Click, function()
                if multi then
                    local idx = table.find(value, optStr)
                    if idx then table.remove(value, idx) else table.insert(value, optStr) end
                    render()
                    Library:_setFlag(flag, value)
                    if opts.Callback then pcall(opts.Callback, value) end
                    closeList(true)
                    openList(true)
                else
                    value = opt
                    render()
                    Library:_setFlag(flag, value)
                    if opts.Callback then pcall(opts.Callback, value) end
                    closeList()
                end
            end)
        end
    end

    connect(box.MouseButton1Click, function() openList() end)
    table.insert(Library._pickerClosers, function() closeList(true) end)

    function control:SetOptions(list)
        closeList(true)
        options = list or {}
        if not multi and value ~= nil and not table.find(options, value) then
            value = nil
            Library:_setFlag(flag, value)
        end
        render()
    end

    function control:Set(v)
        value = v
        if multi and type(value) ~= "table" then value = {} end
        render()
        Library:_setFlag(flag, value)
    end
    function control:Get() return value end
    function control:SetVisible(v)
        row.Visible = v and true or false
        if not row.Visible then closeList(true) end
    end

    render()
    Library:_setFlag(flag, value)
    Library._loaders[flag] = function(v)
        if multi and type(v) == "table" then v = table.clone(v) end
        control:Set(v)
        if opts.Callback then pcall(opts.Callback, value) end
    end
    applyOnlyIf(control, opts)
    return control
end

-- --------------------------------------------------------------- KEYBIND ----
local function createKeybindRow(host, opts)
    opts = opts or {}
    local flag = opts.Flag or opts.Name

    local row = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, host.RowH or 18),
    }, host.RowsFrame)
    markRow(host, row, opts.Name)

    new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, -80, 1, 0),
        Font = FONT_MED, TextSize = T(host.TextBase or 13), TextColor3 = opts.Danger and Theme.Danger or Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, Text = opts.Name or "Keybind",
    }, row)

    local chip = new("TextButton", {
        BackgroundColor3 = Theme.Input, AutoButtonColor = false,
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.fromOffset(18, 18), Text = "", Font = FONT_MED, TextSize = T(13),
        TextColor3 = Theme.Muted,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 4) }, chip)
    local noneIcon = new("ImageLabel", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 12),
        Image = "rbxassetid://116061195824555", ImageColor3 = Theme.Hint, Visible = false,
    }, chip)

    local control = { Frame = row, Flag = flag }
    local bindKey, bindName, listening, listenConn

    local function render()
        if listening then
            noneIcon.Visible = false
            chip.Text = "..."
            chip.TextColor3 = Theme.Accent
            chip.Size = UDim2.fromOffset(math.max(18, textWidth(chip.Text, T(13), FONT_MED) + 12), 18)
        elseif bindName then
            noneIcon.Visible = false
            chip.Text = bindName
            chip.TextColor3 = Theme.Muted
            chip.Size = UDim2.fromOffset(math.max(18, textWidth(chip.Text, T(13), FONT_MED) + 12), 18)
        else
            chip.Text = ""
            noneIcon.Visible = true
            chip.Size = UDim2.fromOffset(18, 18)
        end
    end

    local function stop()
        listening = false
        if listenConn then
            pcall(function() listenConn:Disconnect() end)
            listenConn = nil
        end
        render()
    end

    local function start()
        if listening then return end
        listening = true
        render()
        listenConn = UserInputService.InputBegan:Connect(function(input)
            if not listening then return end
            if input.UserInputType == Enum.UserInputType.Keyboard then
                if input.KeyCode == Enum.KeyCode.Escape then
                    stop(); return
                elseif input.KeyCode == Enum.KeyCode.Backspace then
                    bindKey, bindName = nil, nil
                else
                    bindKey, bindName = input.KeyCode, input.KeyCode.Name
                end
            elseif MOUSE_BINDS[input.UserInputType.Name] then
                bindKey, bindName = input.UserInputType, MOUSE_BINDS[input.UserInputType.Name]
            else
                return
            end
            stop()
            Library:_setFlag(flag, bindName)
            if opts.Callback then pcall(opts.Callback, bindKey, bindName) end
            Library:_refreshBinds()
        end)
        table.insert(Library._connections, listenConn)
    end

    connect(chip.MouseButton1Click, function()
        if listening then stop() else start() end
    end)

    onSideButton(function(name)
        if not listening then return end
        bindKey, bindName = name, name
        stop()
        Library:_setFlag(flag, bindName)
        if opts.Callback then pcall(opts.Callback, bindKey, bindName) end
        Library:_refreshBinds()
    end)

    if typeof(opts.Default) == "EnumItem" then
        bindKey, bindName = opts.Default, opts.Default.Name
    elseif type(opts.Default) == "string" then
        bindName = opts.Default
    end
    render()
    Library:_setFlag(flag, bindName)

    local held = false
    local function matchesBind(input)
        return bindKey ~= nil and (input.KeyCode == bindKey or input.UserInputType == bindKey)
    end
    Library:_registerBind(flag, opts.Name, function()
        if bindName == nil or bindName == "" then return nil end
        return bindName
    end, function() return held end)
    connect(UserInputService.InputBegan, function(input, gp)
        if gp or listening or not matchesBind(input) then return end
        held = true
        Library:_refreshBinds()
    end)
    connect(UserInputService.InputEnded, function(input)
        if held and matchesBind(input) then
            held = false
            Library:_refreshBinds()
        end
    end)

    function control:Set(v)
        bindName = v
        render()
        Library:_setFlag(flag, bindName)
        Library:_refreshBinds()
    end
    function control:Get() return bindKey end
    function control:GetName() return bindName end
    function control:SetVisible(v) row.Visible = v and true or false end

    Library._loaders[flag] = function(name)
        bindKey = keyFromName(name)
        control:Set(name)
        if bindKey and opts.Callback then pcall(opts.Callback, bindKey, name) end
    end

    applyOnlyIf(control, opts)
    return control
end

-- ---------------------------------------------------------------- BUTTON ----
local function createButton(host, opts)
    opts = opts or {}
    local row = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, host.ButtonH or 26),
    }, host.RowsFrame)
    markRow(host, row, opts.Name)

    local btn = new("TextButton", {
        BackgroundColor3 = Theme.Input, Size = UDim2.fromScale(1, 1),
        AutoButtonColor = false, Text = "", TextSize = T(host.TextBase or 13), Font = FONT_MED,
        TextColor3 = Theme.Text,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
    new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        Font = FONT_MED, TextSize = T(host.TextBase or 13),
        TextColor3 = opts.Danger and Theme.Danger or Theme.Text,
        Text = opts.Name or "Button",
    }, btn)

    connect(btn.MouseEnter, function()
        tween(btn, { BackgroundColor3 = Theme.Hover }, 0.12)
    end)
    connect(btn.MouseLeave, function()
        tween(btn, { BackgroundColor3 = Theme.Input }, 0.12)
    end)
    connect(btn.MouseButton1Click, function()
        if opts.Callback then
            local ok, err = pcall(opts.Callback)
            if not ok then warn("[library] button error: " .. tostring(err)) end
        end
    end)

    local control = { Frame = row }
    function control:Set() end
    function control:Get() return nil end
    function control:SetVisible(v) row.Visible = v and true or false end
    applyOnlyIf(control, opts)
    return control
end

-- ------------------------------------------------------------------ LABEL ----
local function createLabel(host, opts)
    opts = opts or {}
    local row = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, Font = FONT_MED, TextSize = T(13),
        TextColor3 = Theme.Text, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, Text = opts.Text or opts.Name or "",
    }, host.RowsFrame)
    markRow(host, row, opts.Name or opts.Text)

    local control = { Frame = row }
    function control:SetVisible(v)
        row.Visible = v and true or false
    end
    function control:Set(t) row.Text = tostring(t) end
    function control:Get() return row.Text end
    applyOnlyIf(control, opts)
    return control
end

-- ------------------------------------------------------------------ CAPTION ----
local function createCaption(host, opts)
    opts = opts or {}
    local row = new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, Font = FONT_MED, TextSize = T(11),
        TextColor3 = Theme.Hint, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, Text = opts.Text or opts.Name or "",
    }, host.RowsFrame)
    markRow(host, row, opts.Name or opts.Text)

    local control = { Frame = row }
    function control:SetVisible(v)
        row.Visible = v and true or false
    end
    function control:Set(t) row.Text = tostring(t) end
    function control:Get() return row.Text end
    applyOnlyIf(control, opts)
    return control
end

-- --------------------------------------------------------- MULTI SLIDER ----
local function createMultiSlider(host, opts)
    opts = opts or {}
    local flag = opts.Flag or opts.Name
    local min = opts.Min or 0
    local max = opts.Max or 100
    local inc = opts.Increment or 1
    local suffix = opts.Suffix or ""
    local decimals = decimalsFor(inc)
    local lo = math.clamp(opts.DefaultMin or min, min, max)
    local hi = math.clamp(opts.DefaultMax or max, min, max)

    local row = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40),
    }, host.RowsFrame)
    markRow(host, row, opts.Name)

    local label = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(1, -110, 0, 18), Font = FONT_MED, TextSize = T(host.TextBase or 13),
        TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
        Text = opts.Name or "Range",
    }, row)

    local valueLbl = new("TextLabel", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 110, 0, 18),
        Font = FONT_MED, TextSize = T(host.TextBase or 13), TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Right, Text = "",
    }, row)

    local hit = new("TextButton", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 24),
        Size = UDim2.new(1, 0, 0, 16), Text = "", AutoButtonColor = false,
    }, row)

    local track = new("Frame", {
        BackgroundColor3 = Theme.Input, AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, 0, 0, 4),
    }, hit)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)

    local range = new("Frame", {
        BackgroundColor3 = Theme.Accent, AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(0, 0, 1, 0),
    }, track)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, range)

    local function makeKnob()
        local knob = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.fromOffset(11, 11), BackgroundColor3 = Color3.new(1, 1, 1),
        }, track)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
        return knob
    end
    local knobLo, knobHi = makeKnob(), makeKnob()

    onAccentChange(function(c)
        if range and range.Parent then range.BackgroundColor3 = c end
    end)

    local control = { Frame = row, Flag = flag }

    local function snap(v)
        v = math.clamp(v, min, max)
        if inc > 0 then v = math.floor(v / inc + 0.5) * inc end
        return v
    end

    local function fmt(v)
        if decimals > 0 then
            return string.format("%." .. decimals .. "f", v) .. suffix
        end
        return tostring(math.floor(v + 0.5)) .. suffix
    end

    local function renderValues()
        valueLbl.Text = fmt(lo) .. " - " .. fmt(hi)
        local span = math.max(max - min, 1e-9)
        local a = (lo - min) / span
        local b = (hi - min) / span
        range.Position = UDim2.new(a, 0, 0.5, 0)
        range.Size = UDim2.new(b - a, 0, 1, 0)
        knobLo.Position = UDim2.new(a, 0, 0.5, 0)
        knobHi.Position = UDim2.new(b, 0, 0.5, 0)
    end

    function control:Set(v, silent)
        if type(v) ~= "table" then return end
        lo = snap(tonumber(v[1]) or lo)
        hi = snap(tonumber(v[2]) or hi)
        if lo > hi then lo, hi = hi, lo end
        renderValues()
        Library:_setFlag(flag, { lo, hi })
        if not silent and opts.Callback then
            local ok, err = pcall(opts.Callback, { lo, hi })
            if not ok then warn("[library] multi slider callback error: " .. tostring(err)) end
        end
    end
    function control:Get() return { lo, hi } end
    function control:SetVisible(v) row.Visible = v and true or false end

    local dragging = nil
    local function valueFromX(px)
        local rel = math.clamp((px - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        return min + (max - min) * rel
    end

    connect(hit.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            local v = valueFromX(input.Position.X)
            local dLo = math.abs(v - lo)
            local dHi = math.abs(v - hi)
            dragging = (dLo < dHi or (dLo == dHi and v < lo)) and "lo" or "hi"
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            local v = snap(valueFromX(input.Position.X))
            if dragging == "lo" then
                lo = math.min(v, hi)
            else
                hi = math.max(v, lo)
            end
            renderValues()
            Library:_setFlag(flag, { lo, hi })
            if opts.Callback then pcall(opts.Callback, { lo, hi }) end
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = nil
        end
    end)

    control:Set({ lo, hi }, true)
    Library._loaders[flag] = function(v) control:Set(v) end
    applyOnlyIf(control, opts)
    return control
end

-- ------------------------------------------------------------ COLORPICKER ----
local PICKER_W, PICKER_H = 210, 212
local PICKER_INSET_Y = 59

local function colorHex(c)
    return string.format("%02X%02X%02X",
        math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function createColorpicker(host, opts)
    opts = opts or {}
    local flag = opts.Flag or opts.Name

    local row = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, host.RowH or 18),
    }, host.RowsFrame)
    markRow(host, row, opts.Name)

    local iconX = 0
    if opts.Icon then
        makeIcon(row, opts.Icon, 14, Theme.Muted, UDim2.new(0, 0, 0.5, 0), Vector2.new(0, 0.5), 2)
        iconX = 20
    end

    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, iconX, 0, 0),
        Size = UDim2.new(1, -(iconX + 26), 1, 0),
        Font = FONT_MED, TextSize = T(host.TextBase or 13), TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, Text = opts.Name or "Color",
    }, row)

    local swatch = new("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.new(1, 1, 1),
        Text = "", AutoButtonColor = false,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 4) }, swatch)
    new("UIStroke", {
        Color = Theme.Divider, Transparency = 0.85, Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, swatch)

    local initial = typeof(opts.Default) == "Color3" and opts.Default or Color3.new(1, 1, 1)
    local h, s, v = initial:ToHSV()
    local tr = math.clamp(tonumber(opts.Transparency) or 0, 0, 1)

    local pick = new("CanvasGroup", {
        Name = "Colorpicker", Size = UDim2.new(0, PICKER_W, 0, 0), ClipsDescendants = true,
        BackgroundColor3 = Theme.Card, Visible = false, ZIndex = 630,
    }, gui)
    local pickScale = new("UIScale", { Scale = Library._scale or 1 }, pick)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, pick)

    local innerW = PICKER_W - 16

    local svBox = new("Frame", {
        Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(innerW, 120),
        BackgroundColor3 = Color3.fromHSV(h, 1, 1), BorderSizePixel = 0, ZIndex = 631,
    }, pick)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, svBox)
    local whiteLayer = new("Frame", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, ZIndex = 632,
    }, svBox)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, whiteLayer)
    new("UIGradient", { Transparency = NumberSequence.new(0, 1) }, whiteLayer)
    local blackLayer = new("Frame", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
        BorderSizePixel = 0, ZIndex = 633,
    }, svBox)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, blackLayer)
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }, blackLayer)
    local svCursor = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10),
        BackgroundTransparency = 1, ZIndex = 635,
    }, svBox)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, svCursor)
    new("UIStroke", {
        Color = Color3.new(1, 1, 1), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, svCursor)
    local svHit = new("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        Text = "", AutoButtonColor = false, ZIndex = 636,
    }, svBox)

    local hueBar = new("Frame", {
        Position = UDim2.fromOffset(8, 136), Size = UDim2.fromOffset(innerW, 12),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 631,
    }, pick)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, hueBar)
    new("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
            ColorSequenceKeypoint.new(1 / 6, Color3.fromRGB(255, 255, 0)),
            ColorSequenceKeypoint.new(2 / 6, Color3.fromRGB(0, 255, 0)),
            ColorSequenceKeypoint.new(3 / 6, Color3.fromRGB(0, 255, 255)),
            ColorSequenceKeypoint.new(4 / 6, Color3.fromRGB(0, 0, 255)),
            ColorSequenceKeypoint.new(5 / 6, Color3.fromRGB(255, 0, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
        }),
    }, hueBar)
    local hueMarker = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(4, 16),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 634,
    }, hueBar)
    new("UICorner", { CornerRadius = UDim.new(0, 2) }, hueMarker)
    new("UIStroke", {
        Color = Color3.new(0, 0, 0), Transparency = 0.5, Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, hueMarker)
    local hueHit = new("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        Text = "", AutoButtonColor = false, ZIndex = 635,
    }, hueBar)

    local alphaBar = new("Frame", {
        Position = UDim2.fromOffset(8, 156), Size = UDim2.fromOffset(innerW, 12),
        BackgroundColor3 = Theme.Input, BorderSizePixel = 0, ZIndex = 631,
    }, pick)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, alphaBar)
    local alphaOverlay = new("Frame", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = initial,
        BorderSizePixel = 0, ZIndex = 632,
    }, alphaBar)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, alphaOverlay)
    new("UIGradient", { Transparency = NumberSequence.new(0, 1) }, alphaOverlay)
    local alphaMarker = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(4, 16),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 634,
    }, alphaBar)
    new("UICorner", { CornerRadius = UDim.new(0, 2) }, alphaMarker)
    new("UIStroke", {
        Color = Color3.new(0, 0, 0), Transparency = 0.5, Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, alphaMarker)
    local alphaHit = new("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        Text = "", AutoButtonColor = false, ZIndex = 635,
    }, alphaBar)

    local hexRow = new("Frame", {
        Position = UDim2.fromOffset(8, 178), Size = UDim2.fromOffset(innerW, 26),
        BackgroundColor3 = Theme.Input, BorderSizePixel = 0, ZIndex = 631,
    }, pick)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, hexRow)
    local hexBox = new("TextBox", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        Font = FONT_MED, TextSize = T(13), TextColor3 = Theme.Text,
        PlaceholderText = "#RRGGBB", PlaceholderColor3 = Theme.Hint,
        Text = "", ClearTextOnFocus = false, ZIndex = 632,
    }, hexRow)

    local control = { Frame = row, Flag = flag }

    local function currentColor()
        return Color3.fromHSV(h, s, v)
    end

    local function render()
        local c = currentColor()
        swatch.BackgroundColor3 = c
        svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        svCursor.Position = UDim2.fromScale(s, 1 - v)
        hueMarker.Position = UDim2.new(h, 0, 0.5, 0)
        alphaOverlay.BackgroundColor3 = c
        alphaMarker.Position = UDim2.new(tr, 0, 0.5, 0)
        if not hexBox:IsFocused() then
            hexBox.Text = "#" .. colorHex(c)
        end
    end

    local function commit(silent)
        render()
        local c = currentColor()
        Library:_setFlag(flag, { Hex = colorHex(c), Transparency = tr })
        if not silent and opts.Callback then
            local ok, err = pcall(opts.Callback, c, tr)
            if not ok then warn("[library] colorpicker callback error: " .. tostring(err)) end
        end
    end

    function control:Set(color, transparency, silent)
        if typeof(color) == "Color3" then
            local nh, ns, nv = color:ToHSV()
            h, s, v = nh, ns, nv
        end
        if transparency ~= nil then tr = math.clamp(tonumber(transparency) or tr, 0, 1) end
        commit(silent)
    end
    function control:Get() return currentColor(), tr end

    local dragging = nil
    local function updateFrom(pos)
        if dragging == "sv" then
            s = math.clamp((pos.X - svBox.AbsolutePosition.X) / math.max(svBox.AbsoluteSize.X, 1), 0, 1)
            v = 1 - math.clamp((pos.Y - svBox.AbsolutePosition.Y) / math.max(svBox.AbsoluteSize.Y, 1), 0, 1)
        elseif dragging == "hue" then
            h = math.clamp((pos.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
        elseif dragging == "alpha" then
            tr = math.clamp((pos.X - alphaBar.AbsolutePosition.X) / math.max(alphaBar.AbsoluteSize.X, 1), 0, 1)
        else
            return
        end
        commit()
    end

    local function bindDrag(hit, mode)
        connect(hit.InputBegan, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                dragging = mode
                updateFrom(input.Position)
            end
        end)
    end
    bindDrag(svHit, "sv")
    bindDrag(hueHit, "hue")
    bindDrag(alphaHit, "alpha")
    connect(UserInputService.InputChanged, function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            updateFrom(input.Position)
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = nil
        end
    end)

    connect(hexBox.FocusLost, function()
        local txt = string.gsub(hexBox.Text, "[^%x]", "")
        if #txt == 3 then
            txt = string.gsub(txt, "%x", function(ch) return ch .. ch end)
        end
        if #txt == 6 then
            local r = tonumber(string.sub(txt, 1, 2), 16)
            local g = tonumber(string.sub(txt, 3, 4), 16)
            local b = tonumber(string.sub(txt, 5, 6), 16)
            control:Set(Color3.fromRGB(r, g, b))
        else
            render()
        end
    end)

    local catcher = new("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        Text = "", AutoButtonColor = false, Visible = false, ZIndex = 629,
    }, gui)

    local isOpen = false
    local dimFrame = nil

    local function closePicker()
        if not isOpen then return end
        isOpen = false
        dragging = nil
        catcher.Visible = false
        local d = dimFrame
        dimFrame = nil
        if d then
            tween(d, { BackgroundTransparency = 1 }, 0.15)
            task.delay(0.17, function() d:Destroy() end)
        end
        tween(pick, { Size = UDim2.new(0, PICKER_W, 0, 0) }, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        task.delay(0.16, function()
            if not isOpen and pick.Parent then pick.Visible = false end
        end)
    end
    table.insert(Library._pickerClosers, closePicker)

    local function openPicker()
        if isOpen then closePicker() return end
        isOpen = true
        local sc = Library._scale or 1
        pickScale.Scale = sc

        local abs = swatch.AbsolutePosition
        local absSize = swatch.AbsoluteSize
        local screen = tryCall(function() return gui.AbsoluteSize end)
        local x = abs.X + absSize.X + 8
        local y = abs.Y + PICKER_INSET_Y
        if screen and screen.X > 0 and screen.Y > 0 then
            if x + PICKER_W * sc > screen.X - 8 then
                x = abs.X - 8 - PICKER_W * sc
            end
            y = math.clamp(y, 8, math.max(8, screen.Y - PICKER_H * sc - 8))
        end

        local win = Library.Window
        if win and win.Main then
            dimFrame = new("Frame", {
                Name = "PickerDim", BackgroundColor3 = Color3.new(0, 0, 0),
                BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
                BorderSizePixel = 0, Active = true, ZIndex = 50,
            }, win.Main)
            tween(dimFrame, { BackgroundTransparency = 0.7 }, 0.18)
        end

        catcher.Visible = true
        pick.Position = UDim2.fromOffset(x, y)
        pick.Size = UDim2.new(0, PICKER_W, 0, 0)
        pick.Visible = true
        tween(pick, { Size = UDim2.new(0, PICKER_W, 0, PICKER_H) }, 0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    end

    connect(swatch.MouseButton1Click, openPicker)
    connect(catcher.MouseButton1Click, closePicker)

    function control:SetVisible(vis)
        row.Visible = vis and true or false
        if not row.Visible then closePicker() end
    end

    swatch:SetAttribute("NoRecolor", true)
    svBox:SetAttribute("NoRecolor", true)
    alphaOverlay:SetAttribute("NoRecolor", true)

    commit(true)
    Library._loaders[flag] = function(saved)
        if type(saved) ~= "table" or type(saved.Hex) ~= "string" then return end
        control:Set(Color3.fromHex(saved.Hex), saved.Transparency)
    end
    applyOnlyIf(control, opts)
    return control
end

-- ---------------------------------------------------------------- TEXTBOX ----
local function createTextbox(host, opts)
    opts = opts or {}
    local flag = opts.Flag or opts.Name

    local row = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28),
    }, host.RowsFrame)
    markRow(host, row, opts.Name)

    new("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(0.52, -8, 1, 0),
        Font = FONT_MED, TextSize = T(host.TextBase or 13), TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, Text = opts.Name or "Input",
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)

    local holder = new("Frame", {
        BackgroundColor3 = Theme.Input, AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(0.48, 0, 0, 28),
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, holder)
    new("UISizeConstraint", { MaxSize = Vector2.new(220, 28) }, holder)

    local input = new("TextBox", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 10, 0, 0),
        Size = UDim2.new(1, -20, 1, 0), Font = FONT_MED, TextSize = T(host.TextBase or 13),
        TextColor3 = Theme.Text, PlaceholderText = opts.Placeholder or "",
        PlaceholderColor3 = Theme.Hint, Text = opts.Default or "", ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true,
    }, holder)

    local control = { Frame = row, Flag = flag }
    function control:Set(v)
        input.Text = tostring(v or "")
        Library:_setFlag(flag, input.Text)
    end
    function control:Get() return input.Text end
    function control:SetVisible(v) row.Visible = v and true or false end

    connect(input:GetPropertyChangedSignal("Text"), function()
        Library:_setFlag(flag, input.Text)
    end)
    connect(input.FocusLost, function()
        if opts.Callback then pcall(opts.Callback, input.Text) end
    end)

    Library:_setFlag(flag, input.Text)
    Library._loaders[flag] = function(v) control:Set(v) end
    applyOnlyIf(control, opts)
    return control
end

ControlMethods.AddTextbox     = createTextbox
ControlMethods.AddCheckbox    = createCheckbox
ControlMethods.AddToggle      = createToggle
ControlMethods.AddColorpicker = createColorpicker
ControlMethods.AddSlider      = createSlider
ControlMethods.AddMultiSlider = createMultiSlider
ControlMethods.AddDropdown    = createDropdown
ControlMethods.AddKeybind     = createKeybindRow
ControlMethods.AddButton      = createButton
ControlMethods.AddLabel       = createLabel
ControlMethods.AddCaption        = createCaption

--============================================================================
-- BINDS HUD REGISTRY
--============================================================================
Library._bindEntries = {}
function Library:_registerBind(flag, name, getKeyName, getEnabled)
    if not name then return end
    for _, e in ipairs(self._bindEntries) do
        if e.name == name and e.flag == flag then return end
    end
    table.insert(self._bindEntries, {
        flag = flag, name = name,
        getKeyName = getKeyName, getEnabled = getEnabled,
    })
end

--============================================================================
-- DRAGGING
--============================================================================
local function makeDraggable(handle, target)
    local dragging, startMouse, startPos = false, nil, nil
    connect(handle.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            startMouse = Vector2.new(input.Position.X, input.Position.Y)
            startPos = target.Position
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            local dx = input.Position.X - startMouse.X
            local dy = input.Position.Y - startMouse.Y
            target.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + dx,
                startPos.Y.Scale, startPos.Y.Offset + dy
            )
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

--============================================================================
-- HUD
--============================================================================
local infoBar, infoLabels = nil, {}
local bindsPanel, bindsRowsHolder = nil, nil
local bindsEmpty = true

local function buildInfoBar()
    if infoBar then return end
    infoBar = new("Frame", {
        Name = "InfoBar",
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 14),
        Size = UDim2.new(0, 0, 0, 35),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Card,
        ZIndex = 400,
    }, gui)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, infoBar)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
        PaddingTop = UDim.new(0, 0), PaddingBottom = UDim.new(0, 0),
    }, infoBar)
    local layout = new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, infoBar)

    local infoText = Theme.Hint
    local order = 0
    local function addLabel(key, color, font, parent, labelOrder)
        if not labelOrder then
            order = order + 1
            labelOrder = order
        end
        local lbl = new("TextLabel", {
            BackgroundTransparency = 1, Size = UDim2.new(0, 0, 0, 35),
            AutomaticSize = Enum.AutomaticSize.X, Font = font or FONT_MED, TextSize = T(13),
            TextColor3 = color, Text = "", LayoutOrder = labelOrder, ZIndex = 401,
        }, parent or infoBar)
        infoLabels[key] = lbl
        return lbl
    end
    local function addDivider()
        order = order + 1
        new("Frame", {
            BackgroundColor3 = Color3.fromRGB(50, 50, 56), BackgroundTransparency = 0,
            BorderSizePixel = 0,
            Size = UDim2.fromOffset(1, 16), LayoutOrder = order, ZIndex = 401,
        }, infoBar)
    end

    order = order + 1
    local brandGroup = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(0, 0, 0, 35),
        AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order, ZIndex = 401,
    }, infoBar)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, brandGroup)
    if Library._logoImage then
        local logoColoring = Library._logoColoring
        local logoHolder = new("Frame", {
            BackgroundTransparency = 1, Size = UDim2.fromOffset(22, 22),
            LayoutOrder = 1, ZIndex = 401,
        }, brandGroup)
        local logoImg = new("ImageLabel", {
            BackgroundTransparency = 1, Position = UDim2.new(0, -2, 0, 0),
            Size = UDim2.fromOffset(22, 22),
            Image = Library._logoImage,
            ImageColor3 = logoColoring and Theme.Accent or Color3.new(1, 1, 1),
            ScaleType = Enum.ScaleType.Fit, ZIndex = 401,
        }, logoHolder)
        if logoColoring then
            onAccentChange(function(c)
                if logoImg.Parent then logoImg.ImageColor3 = c end
            end)
        end
    end
    addLabel("brand", Color3.new(1, 1, 1), FONT_BOLD, brandGroup, 2)
    addDivider()
    addLabel("game", infoText)
    addDivider()
    addLabel("fps", infoText)
    addDivider()
    addLabel("ping", infoText)
    addDivider()
    addLabel("clock", infoText)

    makeDraggable(infoBar, infoBar)
end

local function buildBindsPanel()
    if bindsPanel then return end
    bindsPanel = new("Frame", {
        Name = "BindsPanel",
        Position = UDim2.new(0, 12, 0, 12),
        Size = UDim2.new(0, 240, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Card,
        BackgroundTransparency = 1,
        ZIndex = 400,
    }, gui)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, bindsPanel)

    local title = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 0),
        Size = UDim2.new(1, -24, 0, 36), Font = FONT_BOLD, TextSize = T(13),
        TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
        Text = "Keybinds",
    }, bindsPanel)

    local divider = new("Frame", {
        BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.35,
        Position = UDim2.new(0, 0, 0, 36), Size = UDim2.new(1, 0, 0, 1),
        BorderSizePixel = 0,
    }, bindsPanel)
    onAccentChange(function(c)
        if divider.Parent then divider.BackgroundColor3 = c end
    end)

    bindsRowsHolder = new("Frame", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 44),
        Size = UDim2.new(1, -24, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
    }, bindsPanel)
    new("UIPadding", { PaddingBottom = UDim.new(0, 8) }, bindsRowsHolder)
    new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, bindsRowsHolder)

    makeDraggable(bindsPanel, bindsPanel)
end

function Library:_refreshBinds()
    if not Library._showBinds then return end
    buildBindsPanel()

    -- every option that has a keybind shows up here, bound or not; the ones
    -- that are currently enabled light up in the accent colour
    local entries = {}
    for _, e in ipairs(self._bindEntries) do
        local keyName = e.getKeyName and e.getKeyName()
        if keyName and keyName ~= "" then
            table.insert(entries, {
                name = e.name,
                key = keyName,
                enabled = (e.getEnabled and e.getEnabled()) == true,
            })
        end
    end

    for _, ch in ipairs(bindsRowsHolder:GetChildren()) do
        if ch:IsA("Frame") then ch:Destroy() end
    end

    for i, e in ipairs(entries) do
        local r = new("Frame", {
            BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = i,
        }, bindsRowsHolder)
        new("TextLabel", {
            BackgroundTransparency = 1, Size = UDim2.new(0.6, 0, 1, 0),
            Font = FONT_MED, TextSize = T(13),
            TextColor3 = e.enabled and Theme.Accent or Theme.Muted,
            TextXAlignment = Enum.TextXAlignment.Left, Text = e.name,
        }, r)
        new("TextLabel", {
            BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.4, 0, 1, 0),
            Font = FONT_MED, TextSize = T(13),
            TextColor3 = e.enabled and Theme.Accent or Theme.Muted,
            TextXAlignment = Enum.TextXAlignment.Right, Text = "[" .. e.key .. "]",
        }, r)
    end

    bindsPanel.BackgroundTransparency = 0
end

-- keep the enabled rows in the accent colour when the theme changes
onAccentChange(function()
    if Library._showBinds then Library:_refreshBinds() end
end)

function Library:SetInfoBar(state)
    self._showInfo = state and true or false
    if self._showInfo then buildInfoBar() ; infoBar.Visible = true
    elseif infoBar then infoBar.Visible = false end
end

function Library:SetKeybindList(state)
    self._showBinds = state and true or false
    if self._showBinds then
        buildBindsPanel()
        bindsPanel.Visible = true
        self:_refreshBinds()
    elseif bindsPanel then
        bindsPanel.Visible = false
    end
end

do
    local frames, accum, fps = 0, 0, 0
    connect(RunService.RenderStepped, function(dt)
        frames = frames + 1
        accum = accum + dt
        if accum >= 0.5 then
            fps = math.floor(frames / accum + 0.5)
            frames, accum = 0, 0
        end
    end)

    local sessionStart = os.clock()

    -- the info bar shows the name of the game you're in
    local gameName = tryCall(function() return game.Name end) or "game"
    task.spawn(function()
        local info = tryCall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
        if type(info) == "table" and type(info.Name) == "string" and info.Name ~= "" then
            gameName = info.Name
        end
    end)
    local function shortName(n)
        n = tostring(n)
        if (utf8.len(n) or #n) > 28 then
            local cut = utf8.offset(n, 28)
            if cut then return n:sub(1, cut - 1) .. "…" end
        end
        return n
    end

    task.spawn(function()
        while Library._alive do
            if Library._showInfo and infoLabels.brand then
                infoLabels.brand.Text = Library._brandName
                infoLabels.game.Text  = shortName(gameName)
                infoLabels.fps.Text   = tostring(fps) .. " fps"
                local ping = tryCall(function()
                    return math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue())
                end)
                infoLabels.ping.Text  = tostring(ping or 0) .. " ms"
                infoLabels.clock.Text = os.date("%H:%M")
            end
            task.wait(0.5)
        end
    end)
end

--============================================================================
-- CONFIG SYSTEM
--============================================================================
local CONFIG_DIR = "lowercase_ui"
Library._autoloadConfig = nil
local function configApiOk()
    return type(isfolder) == "function" and type(listfiles) == "function"
        and type(readfile) == "function" and type(writefile) == "function"
        and type(delfile) == "function"
end

local function listConfigs()
    local out = {}
    if configApiOk() and isfolder(CONFIG_DIR) then
        for _, path in ipairs(listfiles(CONFIG_DIR)) do
            local file = string.match(path, "[^/\\]+$") or ""
            local name = string.match(file, "^(.*)%.json$")
            if name and string.sub(name, 1, 1) ~= "_" then
                table.insert(out, name)
            end
        end
    end
    table.sort(out)
    return out
end

local function readAutoloadName()
    if configApiOk() and isfile(CONFIG_DIR .. "/_autoload") then
        local ok, data = pcall(readfile, CONFIG_DIR .. "/_autoload")
        if ok and type(data) == "string" and data ~= "" then return data end
    end
    return nil
end

local function writeAutoloadName(name)
    if not configApiOk() then return end
    if not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end
    if name then
        writefile(CONFIG_DIR .. "/_autoload", name)
    elseif isfile(CONFIG_DIR .. "/_autoload") then
        delfile(CONFIG_DIR .. "/_autoload")
    end
end

function Library:_applyFlags(flags)
    for flag, saved in pairs(flags) do
        if not self._noSave[flag] then
            local loader = self._loaders[flag]
            if loader then
                local ok, err = pcall(loader, saved)
                if not ok then warn("[library] could not load " .. tostring(flag) .. ": " .. tostring(err)) end
            else
                self:_setFlag(flag, saved)
            end
        end
    end
end

function Library:SaveConfigFull(name)
    if not configApiOk() then return false end
    if not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end
    local ok, data = pcall(function()
        local flags = {}
        for flag, v in pairs(self.Flags) do
            if not self._noSave[flag] then flags[flag] = v end
        end
        return game:GetService("HttpService"):JSONEncode({
            flags = flags,
            theme = self._themeName,
        })
    end)
    if not ok then return false end
    return (pcall(writefile, CONFIG_DIR .. "/" .. name .. ".json", data))
end

function Library:LoadConfigFull(name)
    if not configApiOk() then return false end
    local path = CONFIG_DIR .. "/" .. name .. ".json"
    if not isfile(path) then return false end
    local ok, data = pcall(readfile, path)
    if not ok then return false end
    local ok2, decoded = pcall(function()
        return game:GetService("HttpService"):JSONDecode(data)
    end)
    if not ok2 or type(decoded) ~= "table" then return false end
    if decoded.theme then self:SetTheme(decoded.theme) end
    if type(decoded.flags) == "table" then self:_applyFlags(decoded.flags) end
    return true
end

function Library:DeleteConfig(name)
    if not configApiOk() then return end
    local path = CONFIG_DIR .. "/" .. name .. ".json"
    if isfile(path) then delfile(path) end
end

function Library:RenameConfig(oldName, newName)
    if not configApiOk() then return false end
    local oldPath = CONFIG_DIR .. "/" .. oldName .. ".json"
    if not isfile(oldPath) then return false end
    local ok, data = pcall(readfile, oldPath)
    if not ok then return false end
    writefile(CONFIG_DIR .. "/" .. newName .. ".json", data)
    delfile(oldPath)
    if self._autoloadConfig == oldName then
        self._autoloadConfig = newName
        writeAutoloadName(newName)
    end
    return true
end

function Library:SetAutoloadConfig(name)
    self._autoloadConfig = name
    writeAutoloadName(name)
end

--============================================================================
-- WINDOW
--============================================================================
local WindowMethods = {}
local SectionMethods = {}
local TabMethods = {}
local CardMethods = {}

local function extend(dest, src)
    for k, v in pairs(src) do dest[k] = v end
    return dest
end

function Library:CreateWindow(opts)
    opts = opts or {}
    local brandName = opts.Title
    self._brandName = brandName

    -- the minimum width keeps two columns readable, so they never have to collapse
    local MIN_W, MIN_H, MAX_W, MAX_H = 800, 460, 1500, 950
    local requested = opts.Size or Vector2.new(840, 560)
    local winSize = Vector2.new(math.clamp(requested.X, MIN_W, MAX_W), math.clamp(requested.Y, MIN_H, MAX_H))
    local SIDEBAR_W = 200

    local holder = new("Frame", {
        Name = "Window",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(winSize.X, winSize.Y),
        BackgroundTransparency = 1,
        ZIndex = 2,
    }, gui)
    new("UISizeConstraint", { MinSize = Vector2.new(MIN_W, MIN_H), MaxSize = Vector2.new(MAX_W, MAX_H) }, holder)

    -- glow ------------------------------------------------------------------
    local glow = nil
    if SHADOW_IMAGE ~= "" then
        glow = new("ImageLabel", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(1, 60, 1, 60),
            Image = SHADOW_IMAGE,
            ImageColor3 = Theme.Accent,
            ImageTransparency = 0.72,
            ScaleType = Enum.ScaleType.Slice,
            SliceCenter = Rect.new(30, 30, 30, 30),
            ZIndex = 1,
        }, holder)
        onAccentChange(function(c) if glow and glow.Parent then glow.ImageColor3 = c end end)
    end

    -- main window ------------------------------------------------------------
    local main = new("CanvasGroup", {
        Name = "Main",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Theme.Window,
        GroupTransparency = 0,
        ZIndex = 2,
    }, holder)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, main)

    if not glow then
        new("UIStroke", {
            Color = Theme.Accent, Transparency = 0.93, Thickness = 1.5,
        }, main)
    end

    local uiScale = new("UIScale", { Scale = 1 }, main)
    main.BackgroundTransparency = 0
    main.GroupTransparency = 1
    tween(main, { GroupTransparency = 0 }, 0.18)

    -- sidebar ----------------------------------------------------------------
    local sidebar = new("Frame", {
        Name = "Sidebar",
        Size = UDim2.new(0, SIDEBAR_W, 1, 0),
        BackgroundColor3 = Theme.Sidebar,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, main)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, sidebar)
    -- square off the right corners so the sidebar meets the content area cleanly
    for _, anchor in ipairs({ Vector2.new(1, 0), Vector2.new(1, 1) }) do
        new("Frame", {
            AnchorPoint = anchor,
            Position = UDim2.fromScale(anchor.X, anchor.Y),
            Size = UDim2.fromOffset(10, 10),
            BackgroundColor3 = Theme.Sidebar,
            BorderSizePixel = 0,
            ZIndex = 3,
        }, sidebar)
    end

    local brand = new("Frame", {
        Name = "Brand",
        Size = UDim2.new(1, 0, 0, 56),
        BackgroundTransparency = 1,
        ZIndex = 4,
    }, sidebar)

    new("Frame", {
        BackgroundColor3 = Theme.Divider, BackgroundTransparency = 0.9,
        Position = UDim2.new(0, 12, 0, 56), Size = UDim2.new(1, -24, 0, 1),
        ZIndex = 4,
    }, sidebar)

    local logoBg = new("Frame", {
        Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(12, 10),
        BackgroundColor3 = Theme.Sidebar, ZIndex = 4,
    }, brand)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, logoBg)
    local logoDef = resolveIcon(opts.Logo or "logo")
    Library._logoImage = logoDef and logoDef.Candidates[1] or nil
    Library._logoColoring = opts.Coloring and true or false
    if logoDef then
        local logoImg = new("ImageLabel", {
            BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            Image = logoDef.Candidates[1],
            ImageColor3 = opts.Coloring and Theme.Accent or Color3.new(1, 1, 1),
            ScaleType = Enum.ScaleType.Fit, ZIndex = 5,
        }, logoBg)
        new("UICorner", { CornerRadius = UDim.new(0, 8) }, logoImg)
        if opts.Coloring then
            onAccentChange(function(c)
                if logoImg.Parent then logoImg.ImageColor3 = c end
            end)
        end
    else
        logoBg.BackgroundTransparency = 1
    end

    local brandNameLbl = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 58, 0, 9),
        Size = UDim2.new(1, -64, 0, 22), Font = FONT_BOLD, TextSize = T(15),
        TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
        Text = brandName, ZIndex = 5,
    }, brand)

    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 58, 0, 31),
        Size = UDim2.new(1, -64, 0, 16), Font = FONT_MED, TextSize = T(11),
        TextColor3 = Theme.Muted, TextXAlignment = Enum.TextXAlignment.Left,
        Text = opts.Subtitle or "v1.0.0", ZIndex = 5,
    }, brand)

    -- nav --------------------------------------------------------------------
    local nav = new("ScrollingFrame", {
        Name = "Nav",
        Position = UDim2.new(0, 0, 0, 62),
        Size = UDim2.new(1, 0, 1, -126),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 0,
        ZIndex = 4,
    }, sidebar)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
        PaddingTop = UDim.new(0, 2),
    }, nav)
    new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, nav)

    -- footer -----------------------------------------------------------------
    local footer = new("Frame", {
        Name = "Footer",
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 62),
        BackgroundTransparency = 1,
        ZIndex = 4,
    }, sidebar)

    new("Frame", {
        BackgroundColor3 = Theme.Divider, BackgroundTransparency = 0.9,
        Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -24, 0, 1),
        ZIndex = 4,
    }, footer)

    local avatar = new("ImageLabel", {
        BackgroundColor3 = Theme.Input, Position = UDim2.fromOffset(12, 13),
        Size = UDim2.fromOffset(36, 36), Image = "", ZIndex = 5,
    }, footer)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, avatar)

    local footerNameLbl = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 58, 0, 13),
        Size = UDim2.new(1, -64, 0, 18), Font = FONT_BOLD, TextSize = T(12),
        TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
        Text = LocalPlayer.Name, ZIndex = 5,
    }, footer)
    footerNameLbl.Visible = not Library.Flags["ui_hideinfo"]

    local sessionLbl = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 58, 0, 32),
        Size = UDim2.new(1, -64, 0, 16), Font = FONT_MED, TextSize = T(11),
        TextColor3 = Theme.Muted, TextXAlignment = Enum.TextXAlignment.Left,
        Text = "Expires In - ", ZIndex = 5,
    }, footer)
    local sessionVal = new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 58 + textWidth("Expires In - ", T(11), FONT_MED), 0, 32),
        Size = UDim2.new(1, -110, 0, 16), Font = FONT_MED, TextSize = T(11),
        TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Left,
        Text = "Lifetime", ZIndex = 5,
    }, footer)
    accent(sessionVal, "TextColor3")

    task.spawn(function()
        local ok, img = pcall(function()
            return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
        if ok and img and avatar and avatar.Parent then
            avatar.Image = img
        end
    end)

    -- content area -----------------------------------------------------------
    local content = new("Frame", {
        Name = "Content",
        Position = UDim2.new(0, SIDEBAR_W, 0, 0),
        Size = UDim2.new(1, -SIDEBAR_W, 1, 0),
        BackgroundTransparency = 1,
        ZIndex = 3,
    }, main)

    local HEADER_H = 60

    local header = new("Frame", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, HEADER_H),
        BackgroundTransparency = 1,
        ZIndex = 4,
    }, content)

    local headerTitle = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 18, 0, 0),
        Size = UDim2.new(0, 220, 1, 0), Font = FONT_MED, TextSize = T(15),
        TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
        Text = "home", ZIndex = 5,
    }, header)

    local searchBox = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0),
        Size = UDim2.fromOffset(180, 34), BackgroundColor3 = Theme.Card, ZIndex = 5,
    }, header)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, searchBox)
    local searchIcon = makeIcon(searchBox, "search", 15, Theme.Hint, UDim2.new(0, 12, 0.5, 0), Vector2.new(0, 0.5))

    local searchInput = new("TextBox", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 36, 0, 0),
        Size = UDim2.new(1, -44, 1, 0), Font = FONT_MED, TextSize = T(14),
        TextColor3 = Theme.Text, PlaceholderText = "Search...",
        PlaceholderColor3 = Theme.Hint, Text = "", ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
    }, searchBox)

    -- toolbar: subtabs on the left, layout switch on the right
    local TOOLBAR_H = 48
    local toolbar = new("Frame", {
        Name = "Toolbar", BackgroundTransparency = 1,
        Position = UDim2.new(0, 16, 0, HEADER_H), Size = UDim2.new(1, -32, 0, 34), ZIndex = 5,
    }, content)
    local subTabArea = new("ScrollingFrame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, -92, 1, 0),
        CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 0, ZIndex = 5,
    }, toolbar)

    local pageHolder = new("Frame", {
        Name = "PageHolder",
        Position = UDim2.new(0, 0, 0, HEADER_H + TOOLBAR_H),
        Size = UDim2.new(1, 0, 1, -(HEADER_H + TOOLBAR_H)),
        BackgroundTransparency = 1,
        ZIndex = 3,
    }, content)

    local scaleObj = new("UIScale", { Scale = Library._scale or 1 }, holder)
    Library._scaleObj = scaleObj

    makeDraggable(header, holder)
    makeDraggable(headerTitle, holder)
    makeDraggable(brand, holder)
    makeDraggable(brandNameLbl, holder)

    local grip = new("TextButton", {
        AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -4),
        Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1,
        Text = "", AutoButtonColor = false, ZIndex = 20,
    }, main)
    local gripBg = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 1),
        Size = UDim2.fromOffset(46, 46), Rotation = -42,
        BackgroundColor3 = Theme.Window, BorderSizePixel = 0, ZIndex = 19,
    }, main)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, gripBg)
    local gripIcon = makeIcon(grip, "resize", 14, Theme.Hint, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 21)
    connect(grip.MouseEnter, function() tweenIconColor(gripIcon, Theme.Accent, 0.12) end)
    connect(grip.MouseLeave, function() tweenIconColor(gripIcon, Theme.Hint, 0.12) end)
    do
        local resizing, startMouse, startSize = false, nil, nil
        connect(grip.InputBegan, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                resizing = true
                startMouse = Vector2.new(input.Position.X, input.Position.Y)
                startSize = holder.AbsoluteSize
            end
        end)
        connect(UserInputService.InputChanged, function(input)
            if not resizing then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch then
                -- AbsoluteSize / mouse deltas are in screen pixels; Size is pre-scale
                local sc = Library._scale or 1
                local dx, dy = input.Position.X - startMouse.X, input.Position.Y - startMouse.Y
                holder.Size = UDim2.fromOffset(
                    math.clamp((startSize.X + dx) / sc, MIN_W, MAX_W),
                    math.clamp((startSize.Y + dy) / sc, MIN_H, MAX_H)
                )
            end
        end)
        connect(UserInputService.InputEnded, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                resizing = false
            end
        end)
    end

    local Window = extend({
        Holder = holder,
        Main = main,
        Sidebar = sidebar,
        Content = content,
        HeaderTitle = headerTitle,
        SearchInput = searchInput,
        PageHolder = pageHolder,
        Nav = nav,
        Sections = {},
        Tabs = {},
        ActiveTab = nil,
        ToggleKey = opts.ToggleKey or Enum.KeyCode.RightShift,
        _navOrder = 0,
        SubTabArea = subTabArea,
        Layout = (tostring(opts.Layout):lower() == "list") and "List" or "Grid",
    }, WindowMethods)

    -- layout switch: full-width boxes, or two side by side
    local layoutControl = new("Frame", {
        BackgroundColor3 = Theme.Card, AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(78, 34), ZIndex = 5,
    }, toolbar)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, layoutControl)

    local layoutButtons = {}
    local function paintLayout()
        for mode, b in pairs(layoutButtons) do
            local on = Window.Layout == mode
            b.Button.BackgroundColor3 = Theme.Accent
            tween(b.Button, { BackgroundTransparency = on and 0 or 1 }, 0.15)
            tweenIconColor(b.Icon, on and Library._onAccent() or Theme.Hint, 0.15)
        end
    end

    function Window:SetLayout(mode)
        Window.Layout = (tostring(mode):lower() == "list") and "List" or "Grid"
        Library:_setFlag("ui_layout", Window.Layout)
        for _, t in ipairs(Window.Tabs) do t._relayout() end
        paintLayout()
    end

    for i, def in ipairs({
        { Mode = "List", Icon = "rbxassetid://132031535015871" },
        { Mode = "Grid", Icon = "rbxassetid://103141714561641" },
    }) do
        local b = new("TextButton", {
            BackgroundTransparency = 1, BackgroundColor3 = Theme.Accent,
            Position = UDim2.fromOffset(3 + (i - 1) * 37, 3), Size = UDim2.fromOffset(35, 28),
            Text = "", AutoButtonColor = false, ZIndex = 6,
        }, layoutControl)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
        local icon = makeIcon(b, def.Icon, 16, Theme.Hint, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 7)
        layoutButtons[def.Mode] = { Button = b, Icon = icon }
        connect(b.MouseButton1Click, function() Window:SetLayout(def.Mode) end)
    end
    onAccentChange(paintLayout)
    Library._loaders["ui_layout"] = function(v) Window:SetLayout(v) end
    Library:_setFlag("ui_layout", Window.Layout)
    paintLayout()

    function Window:_updateToolbar()
        local active = Window.ActiveTab
        layoutControl.Visible = active ~= nil and #active.Cards > 0
        for _, t in ipairs(Window.Tabs) do
            if t._subBar then t._subBar.Visible = t == active end
        end
    end

    function Window:SetHideInfo(hidden)
        footerNameLbl.Text = hidden and string.rep("*", math.max(3, #LocalPlayer.Name)) or LocalPlayer.Name
    end

    function Window:ResetSize()
        holder.Size = UDim2.fromOffset(winSize.X, winSize.Y)
    end

    function Window:SelectTab(tab)
        for _, closer in ipairs(Library._pickerClosers) do pcall(closer) end
        Window.ActiveTab = tab
        Window:_updateToolbar()
        for _, t in ipairs(Window.Tabs) do
            t:SetActive(t == tab)
            if t.Frame then t.Frame.Visible = (t == tab) end
        end
        if headerTitle.Text ~= tab.Name then
            headerTitle.Text = tab.Name
            headerTitle.TextTransparency = 1
            headerTitle.Position = UDim2.new(0, 30, 0, 0)
            tween(headerTitle, { TextTransparency = 0, Position = UDim2.new(0, 18, 0, 0) }, 0.28, Enum.EasingStyle.Quint)
        end
        if tab.Frame then
            tab.Frame.GroupTransparency = 1
            tab.Frame.Position = UDim2.fromOffset(0, 16)
            tab.Frame.Visible = true
            tween(tab.Frame, { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) }, 0.28,
                Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        end
        Window:ApplyFilter(Window.SearchInput.Text)
    end

    function Window:ApplyFilter(query)
        query = tostring(query or ""):lower()
        local tab = Window.ActiveTab
        if not tab then return end
        for _, card in ipairs(tab.Cards) do
            card:ApplyFilter(query)
        end
        for _, extra in ipairs(tab.Extras) do
            extra:ApplyFilter(query)
        end
        tab._relayout()
    end

    connect(searchInput:GetPropertyChangedSignal("Text"), function()
        Window:ApplyFilter(searchInput.Text)
    end)

    function Window:AddDivider(nameOrOpts, iconArg)
        local sOpts = type(nameOrOpts) == "table" and nameOrOpts or { Name = nameOrOpts, Icon = iconArg }
        local section = {
            Name = sOpts.Name or "Section",
            Tabs = {},
            Window = Window,
        }
        extend(section, SectionMethods)
        table.insert(Window.Sections, section)

        Window._navOrder = Window._navOrder + 1
        local first = #Window.Sections == 1
        local labelHolder = new("Frame", {
            BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, first and 24 or 28),
            LayoutOrder = Window._navOrder, ZIndex = 4,
        }, nav)
        local labelRow = new("Frame", {
            BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 24), ZIndex = 4,
        }, labelHolder)

        local textX = 6
        if resolveIcon(sOpts.Icon) then
            section.Icon = makeIcon(labelRow, sOpts.Icon, 14, Theme.Hint, UDim2.new(0, 6, 0.5, 0), Vector2.new(0, 0.5), 4)
            textX = 26
        end
        new("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(textX, 0),
            Size = UDim2.new(1, -textX, 1, 0),
            Font = FONT_MED, TextSize = T(10), TextColor3 = Theme.Hint,
            TextXAlignment = Enum.TextXAlignment.Left, Text = section.Name,
            ZIndex = 4,
        }, labelRow)

        return section
    end

    function Window:Toggle()
        if Window._closed then
            Window._closed = false
            holder.Visible = true
            main.GroupTransparency = 1
            tween(main, { GroupTransparency = 0 }, 0.18)
        else
            Window._closed = true
            for _, closer in ipairs(Library._pickerClosers) do pcall(closer) end
            tween(main, { GroupTransparency = 1 }, 0.16)
            task.delay(0.18, function()
                if Window._closed then holder.Visible = false end
            end)
        end
    end

    function Window:SetToggleKey(key)
        Window.ToggleKey = key
        Library:SetToggleKey(key)
    end

    Library.Window = Window
    Library._toggleKey = Window.ToggleKey
    Library:_refreshBinds()
    return Window
end

--============================================================================
-- SECTION
--============================================================================
function SectionMethods:AddTab(opts)
    opts = opts or {}
    local window = self.Window
    local tab = {
        Name = opts.Name or "Tab",
        Icon = opts.Icon,
        Section = self,
        Window = window,
    }
    extend(tab, TabMethods)
    table.insert(self.Tabs, tab)
    table.insert(window.Tabs, tab)

    window._navOrder = window._navOrder + 1
    local item = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40),
        LayoutOrder = window._navOrder, ZIndex = 5,
    }, window.Nav)

    local highlight = new("Frame", {
        BackgroundColor3 = Theme.Card, BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0.5, -18),
        Size = UDim2.new(1, 0, 0, 36), ZIndex = 5,
    }, item)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, highlight)

    local btn = new("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        Text = "", AutoButtonColor = false, ZIndex = 8,
    }, item)

    local ICON_X, LABEL_X = 12, 42
    local tabIdle = Theme.Hint
    local icon = makeIcon(item, tab.Icon, 18, tabIdle, UDim2.new(0, ICON_X, 0.5, -9), nil, 7)
    local label = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, LABEL_X, 0, 0),
        Size = UDim2.new(1, -(LABEL_X + 6), 1, 0), Font = FONT_MED, TextSize = T(13),
        TextColor3 = tabIdle, TextXAlignment = Enum.TextXAlignment.Left,
        Text = tab.Name, ZIndex = 7,
    }, item)

    tab.Button = item
    tab.Highlight = highlight
    tab.Icon = icon
    tab.Label = label

    connect(btn.MouseEnter, function()
        if window.ActiveTab ~= tab then
            tween(highlight, { BackgroundTransparency = 0.93 }, 0.12)
        end
    end)
    connect(btn.MouseLeave, function()
        if window.ActiveTab ~= tab then
            tween(highlight, { BackgroundTransparency = 1 }, 0.12)
        end
    end)
    connect(btn.MouseButton1Click, function()
        window:SelectTab(tab)
    end)

    function tab:SetActive(active)
        local nudge = active and 4 or 0
        local ease = Enum.EasingStyle.Quint
        tween(highlight, { BackgroundTransparency = active and 0 or 1 }, 0.2)
        tween(label, {
            TextColor3 = active and Theme.Text or Theme.Muted,
            Position = UDim2.new(0, LABEL_X + nudge, 0, 0),
        }, 0.25, ease)
        tween(icon, { Position = UDim2.new(0, ICON_X + nudge, 0.5, -9) }, 0.25, ease)
        tweenIconColor(icon, active and Theme.Accent or tabIdle, 0.2)
    end

    onAccentChange(function(c)
        if window.ActiveTab == tab and icon.Parent then
            setIconColor(icon, c)
        end
    end)

    tab.Cards = {}
    tab.Extras = {}
    tab.SubTabs = {}
    tab.ActiveSub = nil

    local group = new("CanvasGroup", {
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        Visible = false,
        ZIndex = 4,
    }, window.PageHolder)
    tab.Frame = group

    local scroll = new("ScrollingFrame", {
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        BorderSizePixel = 0,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Theme.Muted,
        ScrollBarImageTransparency = 0.6,
        ZIndex = 4,
    }, group)
    tab.Scroll = scroll

    local root = new("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 16, 0, 0),
        Size = UDim2.new(1, -32, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 4,
    }, scroll)
    new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }, root)
    new("UIPadding", { PaddingBottom = UDim.new(0, 18) }, root)
    tab.Root = root

    local columns = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 4,
    }, root)
    local function newColumn(position)
        local col = new("Frame", {
            BackgroundTransparency = 1, Position = position,
            Size = UDim2.new(0.5, -7, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 4,
        }, columns)
        new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }, col)
        return col
    end
    local col1 = newColumn(UDim2.new(0, 0, 0, 0))
    local col2 = newColumn(UDim2.new(0.5, 7, 0, 0))

    -- Grid: visible boxes alternate left, right. List: one full-width column
    local function relayout()
        local list = window.Layout == "List"
        col1.Size = list and UDim2.new(1, 0, 0, 0) or UDim2.new(0.5, -7, 0, 0)
        col2.Visible = not list
        local shown = 0
        for i, card in ipairs(tab.Cards) do
            local visible = card.Sub == tab.ActiveSub and card.Matches ~= false
            card.Frame.LayoutOrder = i
            card.Frame.Visible = visible
            if visible then
                shown = shown + 1
                card.Frame.Parent = (not list and shown % 2 == 0) and col2 or col1
            end
        end
    end
    tab._relayout = relayout

    if not window.ActiveTab then
        window:SelectTab(tab)
    end

    return tab
end

--============================================================================
-- SUBTABS
--============================================================================
function TabMethods:SelectSubTab(subTab)
    for _, closer in ipairs(Library._pickerClosers) do pcall(closer) end
    self.ActiveSub = subTab
    self.Scroll.CanvasPosition = Vector2.new(0, 0)
    self._paintSubTabs()
    self.Window:ApplyFilter(self.Window.SearchInput.Text)
    self._relayout()
end

function TabMethods:AddSubTab(opts)
    opts = type(opts) == "table" and opts or { Name = opts }
    local tab = self
    local window = tab.Window

    if not tab._subBar then
        local bar = new("Frame", {
            BackgroundColor3 = Theme.Card, Size = UDim2.fromOffset(0, 34),
            AutomaticSize = Enum.AutomaticSize.X, ZIndex = 5,
        }, window.SubTabArea)
        new("UICorner", { CornerRadius = UDim.new(0, 8) }, bar)
        new("UIPadding", {
            PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3),
            PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3),
        }, bar)
        new("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder,
        }, bar)
        tab._subBar = bar
        tab._paintSubTabs = function()
            for _, st in ipairs(tab.SubTabs) do
                local on = tab.ActiveSub == st
                st.Button.BackgroundColor3 = Theme.Accent
                tween(st.Button, { BackgroundTransparency = on and 0 or 1 }, 0.15)
                st.Button.TextColor3 = on and Library._onAccent() or Theme.Muted
            end
        end
        onAccentChange(tab._paintSubTabs)
    end

    local subTab = { Name = opts.Name or "Subtab", Tab = tab }
    subTab.Button = new("TextButton", {
        BackgroundTransparency = 1, BackgroundColor3 = Theme.Accent,
        Size = UDim2.fromOffset(math.max(64, textWidth(subTab.Name, T(12), FONT_MED) + 26), 28),
        Font = FONT_MED, TextSize = T(12), TextColor3 = Theme.Muted,
        Text = subTab.Name, AutoButtonColor = false, LayoutOrder = #tab.SubTabs + 1, ZIndex = 6,
    }, tab._subBar)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, subTab.Button)
    connect(subTab.Button.MouseButton1Click, function() tab:SelectSubTab(subTab) end)

    function subTab:AddSection(sectionOpts)
        return tab:AddSection(sectionOpts, subTab)
    end

    table.insert(tab.SubTabs, subTab)
    if #tab.SubTabs == 1 then
        -- sections made before the first subtab move into it
        for _, card in ipairs(tab.Cards) do card.Sub = subTab end
        tab.ActiveSub = subTab
    end
    tab._paintSubTabs()
    tab._relayout()
    window:_updateToolbar()
    return subTab
end

--============================================================================
-- CARD
--============================================================================
function TabMethods:AddSection(opts, subTab)
    opts = opts or {}
    local tab = self
    local layoutOrder = #tab.Cards + 1

    local frame = new("Frame", {
        BackgroundColor3 = Theme.Card,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = layoutOrder,
        ZIndex = 5,
    }, tab.Root)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, frame)

    local body = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 5,
    }, frame)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 18),
        PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16),
    }, body)
    new("UIListLayout", { Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }, body)

    -- header
    local headerRow = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26),
        LayoutOrder = 1, ZIndex = 6,
    }, body)
    local headerBtn = new("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        Text = "", AutoButtonColor = false, ZIndex = 6,
    }, headerRow)

    local hIcon = makeIcon(headerRow, opts.Icon, 18, Theme.Accent, UDim2.new(0, 0, 0.5, -9), nil, 7)
    onAccentChange(function(c)
        if hIcon.Parent then setIconColor(hIcon, c) end
    end)
    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 28, 0, 0),
        Size = UDim2.new(1, -56, 1, 0), Font = FONT_MED, TextSize = T(13),
        TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
        Text = opts.Name or "Card", ZIndex = 7,
    }, headerRow)

    local chevron = makeArrow(headerRow, 16, Theme.Muted, UDim2.new(1, -8, 0.5, 0), Vector2.new(0.5, 0.5), 7)
    chevron:Set(true, false)

    local dividerHolder = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 27),
        ClipsDescendants = true, LayoutOrder = 2, ZIndex = 6,
    }, body)
    local divider = new("Frame", {
        BackgroundColor3 = Theme.Divider, BackgroundTransparency = Theme.DividerT,
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(1, 0, 0, 1), ZIndex = 6,
    }, dividerHolder)

    local clip = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ClipsDescendants = true, LayoutOrder = 3, ZIndex = 6,
    }, body)
    local wrapper = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 6,
    }, clip)
    new("UIListLayout", {
        Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder,
    }, wrapper)

    local card = extend({
        Frame = frame,
        Body = body,
        RowsFrame = wrapper,
        Sub = subTab or tab.SubTabs[1],
        Name = opts.Name or "Card",
        Tab = tab,
        _rows = {},
        Collapsed = false,
    }, CardMethods)
    extend(card, ControlMethods)

    table.insert(tab.Cards, card)
    tab._relayout()
    tab.Window:_updateToolbar()

    local token = 0
    local function setCollapsed(state, animate)
        token = token + 1
        local my = token
        card.Collapsed = state
        local sc = Library._scale or 1
        local current = clip.AbsoluteSize.Y / sc
        local dividerH = state and 0 or 27
        clip.AutomaticSize = Enum.AutomaticSize.None
        if animate == false then
            dividerHolder.Size = UDim2.new(1, 0, 0, dividerH)
            clip.Size = UDim2.new(1, 0, 0, 0)
            if not state then
                clip.AutomaticSize = Enum.AutomaticSize.Y
            end
        else
            local target = state and 0 or wrapper.AbsoluteSize.Y / sc
            clip.Size = UDim2.new(1, 0, 0, current)
            tween(clip, { Size = UDim2.new(1, 0, 0, target) }, 0.26, Enum.EasingStyle.Quint)
            tween(dividerHolder, { Size = UDim2.new(1, 0, 0, dividerH) }, 0.26, Enum.EasingStyle.Quint)
            if not state then
                task.delay(0.3, function()
                    if token == my and not card.Collapsed and clip.Parent then
                        clip.Size = UDim2.new(1, 0, 0, 0)
                        clip.AutomaticSize = Enum.AutomaticSize.Y
                    end
                end)
            end
        end
        chevron:Set(not state, animate ~= false)
    end

    connect(headerBtn.MouseButton1Click, function()
        setCollapsed(not card.Collapsed, true)
    end)

    if opts.Collapsed then
        card.Collapsed = true
        task.defer(function() setCollapsed(true, false) end)
    end

    function card:ApplyFilter(query)
        query = tostring(query or ""):lower()
        if query == "" then
            for _, r in ipairs(self._rows) do
                r.Visible = not r:GetAttribute("DepHidden")
            end
            self.Matches = true
            return
        end

        local cardMatches = tostring(self.Name):lower():find(query, 1, true) ~= nil
        local anyVisible = false
        for _, r in ipairs(self._rows) do
            local rowName = tostring(r:GetAttribute("RowName") or ""):lower()
            local match = (cardMatches or rowName:find(query, 1, true) ~= nil)
                and not r:GetAttribute("DepHidden")
            r.Visible = match
            if match then anyVisible = true end
        end
        self.Matches = anyVisible or (#self._rows == 0 and cardMatches)
    end

    function card:SetCollapsed(v) setCollapsed(v, true) end

    return card
end

--============================================================================
-- PRESET TABS  (InterfaceManager / ThemeManager / SaveManager)
--============================================================================
function Library._onAccent()
    local c = Theme.Accent
    return (c.R * 0.299 + c.G * 0.587 + c.B * 0.114 > 0.65) and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
end

Icons.themes  = "rbxassetid://125466825378195"
Icons.configs = "rbxassetid://97380075743900"

local InterfaceManager, ThemeManager, SaveManager = {}, {}, {}
Library.InterfaceManager = InterfaceManager
Library.ThemeManager = ThemeManager
Library.SaveManager = SaveManager

function InterfaceManager:BuildInterfaceSection(tab)
    local window = tab.Window
    local menu = tab:AddSection({ Name = "Menu", Icon = Icons.settings })

    local scaleSlider = menu:AddSlider({
        Name = "Menu Scale", Min = 0.75, Max = 1.35, Default = Library._scale, Increment = 0.05,
        Suffix = "x", Flag = "ui_scale",
        Callback = function(v) Library:SetScale(v) end,
    })
    local textSlider = menu:AddSlider({
        Name = "Text Size", Min = 0.1, Max = 5.0, Default = Library._textBoost or 2, Increment = 0.1,
        Flag = "ui_textsize",
        Callback = function(v) Library:SetTextSize(v) end,
    })
    menu:AddKeybind({
        Name = "Menu Key", Default = Library._toggleKey, Flag = "ui_menukey",
        Callback = function(key) Library:SetToggleKey(key) end,
    })
    menu:AddButton({
        Name = "Reset Menu",
        Callback = function()
            Library:SetScale(1)
            Library:SetTextSize(2)
            window:ResetSize()
            scaleSlider:Set(1, true)
            textSlider:Set(2, true)
        end,
    })

    local interface = tab:AddSection({ Name = "Interface", Icon = Icons.settings })
    local function check(name, flag, default, callback)
        interface:AddCheckbox({ Name = name, Flag = flag, Default = default, Callback = callback })
    end
    check("Info Bar", "ui_infobar", true, function(v) Library:SetInfoBar(v) end)
    check("Keybinds List", "ui_keybinds", true, function(v) Library:SetKeybindList(v) end)
    check("Notifications", "ui_notifications", true, function(v) Library:SetNotifications(v) end)
    check("Hide Info", "ui_hideinfo", false, function(v) window:SetHideInfo(v) end)
end

function ThemeManager:BuildThemeSection(tab)
    local CARD_H, GAP = 104, 12
    local grid = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, ZIndex = 4,
    }, tab.Root)
    local layout = new("UIGridLayout", {
        CellPadding = UDim2.fromOffset(GAP, GAP),
        CellSize = UDim2.new(1 / 3, -GAP * 2 / 3, 0, CARD_H),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    local function resize()
        local width = grid.AbsoluteSize.X / (Library._scale or 1)
        local n = math.clamp(math.floor(width / 180), 3, 6)
        layout.CellSize = UDim2.new(1 / n, -math.ceil(GAP * (n - 1) / n), 0, CARD_H)
    end
    connect(grid:GetPropertyChangedSignal("AbsoluteSize"), resize)

    local boxes = {}
    local function paint()
        for name, b in pairs(boxes) do
            local on = Library._themeName == name
            b.Stroke.Color = on and Theme.Accent or Theme.Divider
            b.Stroke.Transparency = on and 0.15 or 0.93
            b.Stroke.Thickness = on and 1.5 or 1
            b.Check.Visible = on
            b.Check.BackgroundColor3 = Theme.Accent
            b.Tick.ImageColor3 = Library._onAccent()
        end
    end

    local function addBox(th, order)
        local box = new("TextButton", {
            BackgroundColor3 = Theme.Card, Text = "", AutoButtonColor = false,
            LayoutOrder = order, ZIndex = 5,
        }, grid)
        new("UICorner", { CornerRadius = UDim.new(0, 10) }, box)
        local stroke = new("UIStroke", {
            Color = Theme.Divider, Transparency = 0.93, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        }, box)

        -- five hard-edged colour blocks drawn with one gradient
        local swatch = new("Frame", {
            BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
            Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 32), ZIndex = 6,
        }, box)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }, swatch)
        local colors = { th.Window, th.Card, th.Color, th.Card:Lerp(th.Color, 0.22), th.Hover }
        local points = {}
        for i, c in ipairs(colors) do
            local from, to = (i - 1) / 5, i / 5
            table.insert(points, ColorSequenceKeypoint.new(i == 1 and 0 or from + 0.001, c))
            table.insert(points, ColorSequenceKeypoint.new(to, c))
        end
        new("UIGradient", { Color = ColorSequence.new(points) }, swatch)

        new("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 52),
            Size = UDim2.new(1, -38, 0, 18), Font = FONT_BOLD, TextSize = T(13),
            TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
            Text = th.Name, ZIndex = 6,
        }, box)
        new("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 74),
            Size = UDim2.new(1, -20, 0, 16), Font = FONT_MED, TextSize = T(10),
            TextColor3 = Color3.fromRGB(145, 145, 155), TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, Text = th.Description, ZIndex = 6,
        }, box)

        local check = new("Frame", {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 52),
            Size = UDim2.fromOffset(18, 18), Visible = false, ZIndex = 7,
        }, box)
        check:SetAttribute("NoRecolor", true)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, check)
        local tick = new("ImageLabel", {
            BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(11, 11),
            Image = "rbxassetid://98637737663707", ZIndex = 8,
        }, check)

        connect(box.MouseButton1Click, function() Library:SetTheme(th.Name) end)
        boxes[th.Name] = { Frame = box, Stroke = stroke, Check = check, Tick = tick }
    end

    local function refresh()
        for i, th in ipairs(Library.Themes) do
            if not boxes[th.Name] then addBox(th, i) end
        end
        paint()
    end

    table.insert(tab.Extras, {
        ApplyFilter = function(_, query)
            query = tostring(query or ""):lower()
            for name, b in pairs(boxes) do
                b.Frame.Visible = query == "" or name:lower():find(query, 1, true) ~= nil
            end
        end,
    })
    table.insert(Library._themeListeners, refresh)
    onAccentChange(paint)
    refresh()
    resize()
end

function SaveManager:LoadAutoloadConfig()
    local name = readAutoloadName()
    if not name then return false end
    Library._autoloadConfig = name
    local ok = Library:LoadConfigFull(name)
    if ok then Library:Notify({ Title = "Config", Content = "Autoloaded " .. name, Duration = 3 }) end
    return ok
end

function SaveManager:BuildConfigSection(tab)
    Library._autoloadConfig = readAutoloadName()
    Library._noSave["cfg_name"] = true
    Library._noSave["cfg_selected"] = true

    local create = tab:AddSection({ Name = "Create config", Icon = Icons.configs })
    local manage = tab:AddSection({ Name = "Saved configs", Icon = Icons.configs })

    local function say(text)
        Library:Notify({ Title = "Config", Content = text, Duration = 3 })
    end
    local nameBox = create:AddTextbox({ Name = "Config name", Placeholder = "name...", Flag = "cfg_name" })
    local list = manage:AddDropdown({ Name = "Config", Options = listConfigs(), Flag = "cfg_selected" })
    local autoLabel

    local function refresh(select)
        list:SetOptions(listConfigs())
        if select then list:Set(select) end
        if autoLabel then autoLabel:Set("Autoload: " .. (Library._autoloadConfig or "none")) end
    end
    local function typedName()
        local name = tostring(nameBox:Get()):gsub("[/\\%.]", ""):gsub("^[%s_]+", ""):gsub("%s+$", "")
        if name == "" then say("Type a config name first.") return nil end
        return name
    end
    local function selected()
        local name = list:Get()
        if not name then say("Pick a config first.") end
        return name
    end
    local function button(section, name, callback, danger)
        section:AddButton({ Name = name, Callback = callback, Danger = danger })
    end

    button(create, "Create config", function()
        local name = typedName()
        if not name then return end
        if Library:SaveConfigFull(name) then
            nameBox:Set("")
            refresh(name)
            say("Saved " .. name)
        else
            say("Could not save. Your executor may not support files.")
        end
    end)
    button(create, "Rename selected to this name", function()
        local old = selected()
        local name = old and typedName()
        if not name or name == old then return end
        if table.find(listConfigs(), name) then say(name .. " already exists.") return end
        if Library:RenameConfig(old, name) then
            nameBox:Set("")
            refresh(name)
            say("Renamed to " .. name)
        end
    end)
    button(create, "Refresh list", function() refresh() end)

    button(manage, "Load config", function()
        local name = selected()
        if name then say(Library:LoadConfigFull(name) and ("Loaded " .. name) or "Could not load that config.") end
    end)
    button(manage, "Overwrite config", function()
        local name = selected()
        if name then say(Library:SaveConfigFull(name) and ("Saved " .. name) or "Could not save.") end
    end)
    button(manage, "Set as autoload", function()
        local name = selected()
        if name then Library:SetAutoloadConfig(name) refresh() end
    end)
    button(manage, "Remove autoload", function()
        Library:SetAutoloadConfig(nil)
        refresh()
    end)
    button(manage, "Delete config", function()
        local name = selected()
        if not name then return end
        Library:DeleteConfig(name)
        if Library._autoloadConfig == name then Library:SetAutoloadConfig(nil) end
        refresh()
        say("Deleted " .. name)
    end, true)
    autoLabel = manage:AddCaption({ Text = "" })
    refresh()
end

--============================================================================
-- TOGGLE KEY / API
--============================================================================
function Library:SetToggleKey(key)
    self._toggleKey = key
    if self.Window then self.Window.ToggleKey = key end
end

Library._toggleKey = Enum.KeyCode.RightShift

connect(UserInputService.InputBegan, function(input, gameProcessed)
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    local key = Library._toggleKey
    if key and input.KeyCode == key then
        if Library.Window then Library.Window:Toggle() end
    end
end)

--============================================================================
-- TOUCH TOGGLE BUTTON (only visible on touch devices)
--============================================================================
do
    local touchBtn = new("TextButton", {
        Name = "TouchToggle",
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 10, 0.5, 0),
        Size = UDim2.fromOffset(34, 34),
        BackgroundColor3 = Theme.Card,
        Text = "≡",
        Font = FONT_MED,
        TextSize = T(16),
        TextColor3 = Theme.Text,
        AutoButtonColor = false,
        Visible = false,
        ZIndex = 420,
    }, gui)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, touchBtn)
    new("UIStroke", { Color = Theme.Divider, Transparency = 0.9, Thickness = 1 }, touchBtn)
    Library._touchButton = touchBtn

    local function isTouch()
        local ok = tryCall(function()
            return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
        end)
        return ok == true
    end
    touchBtn.Visible = isTouch()

    connect(UserInputService.LastInputTypeChanged, function(t)
        touchBtn.Visible = (t == Enum.UserInputType.Touch)
    end)

    connect(touchBtn.MouseButton1Click, function()
        if Library.Window then Library.Window:Toggle() end
    end)

    -- draggable
    do
        local dragging, startMouse, startPos = false, nil, nil
        connect(touchBtn.InputBegan, function(input)
            if input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = true
                startMouse = input.Position
                startPos = touchBtn.Position
            end
        end)
        connect(UserInputService.InputChanged, function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseMovement then
                local d = input.Position - startMouse
                if d.Magnitude > 3 then
                    touchBtn.Position = UDim2.new(
                        startPos.X.Scale, startPos.X.Offset + d.X,
                        startPos.Y.Scale, startPos.Y.Offset + d.Y
                    )
                end
            end
        end)
        connect(UserInputService.InputEnded, function(input)
            if input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = false
            end
        end)
    end
end

--============================================================================
-- CONFIG SAVE / LOAD (optional, executor-guarded)
--============================================================================
local function hasFileApi()
    return type(writefile) == "function" and type(isfolder) == "function"
        and type(makefolder) == "function" and type(isfile) == "function"
end

function Library:SaveConfig(name)
    if not hasFileApi() then return false, "no file api" end
    local ok, err = pcall(function()
        if not isfolder("lowercase_ui") then makefolder("lowercase_ui") end
        local data = game:GetService("HttpService"):JSONEncode(self.Flags)
        writefile("lowercase_ui/" .. tostring(name) .. ".json", data)
    end)
    return ok, err
end

function Library:LoadConfig(name)
    if not hasFileApi() or type(readfile) ~= "function" then return false, "no file api" end
    local ok, data = pcall(function()
        return readfile("lowercase_ui/" .. tostring(name) .. ".json")
    end)
    if not ok or not data then return false, "read failed" end
    local ok2, decoded = pcall(function()
        return game:GetService("HttpService"):JSONDecode(data)
    end)
    if not ok2 or type(decoded) ~= "table" then return false, "decode failed" end
    self:_applyFlags(decoded.flags or decoded)
    return true
end

--============================================================================
-- UNLOAD
--============================================================================
function Library:Unload()
    if self._unloaded then return end
    self._unloaded = true
    self._alive = false

    for _, c in ipairs(self._connections) do
        pcall(function() c:Disconnect() end)
    end
    self._connections = {}

    pcall(function() if gui then gui:Destroy() end end)
    self.Gui = nil
    self.Window = nil

    if ENV.__LowerCaseDashboard == self then
        ENV.__LowerCaseDashboard = nil
    end
end

return Library
