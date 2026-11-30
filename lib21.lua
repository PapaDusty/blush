--!nocheck
--[[ ==========================================================================
     Library.lua — "lowercase dark dashboard" UI library
     Self-contained. Returns the Library table. No demo UI. No prints on load.
     ========================================================================== ]]

local Library = {}
Library.Flags = {}
Library._autoloadIcons = {}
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
    Text     = Color3.fromHex("f2f2f4"),
    Muted    = Color3.fromHex("5d5d65"),
    Hint     = Color3.fromHex("5d5d65"),
    Accent   = Color3.fromRGB(93, 63, 211),
    Danger   = Color3.fromHex("f0525f"),
    Divider  = Color3.fromRGB(255, 255, 255),
    DividerT = 0.93,
}
Library.Theme = Theme

local function lighten(c, a)
    return c:Lerp(Color3.new(1, 1, 1), a)
end

local function shade(inst, top, bottom, rotation)
    return new("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = rotation or 90 }, inst)
end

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

Library.Themes = {
    { Name = "Callback", Color = Color3.fromRGB(93, 63, 211) },
    { Name = "Rose",   Color = Color3.fromRGB(255, 80, 100) },
    { Name = "Gold",   Color = Color3.fromRGB(255, 200, 87) },
    { Name = "Ocean",  Color = Color3.fromRGB(87, 170, 255) },
    { Name = "White",  Color = Color3.fromRGB(235, 235, 235) },
}
Library._themeName = "Callback"

function Library:AddTheme(name, color)
    table.insert(self.Themes, { Name = name, Color = color })
end

function Library:SetTheme(name)
    for _, th in ipairs(self.Themes) do
        if th.Name == name then
            self._themeName = name
            self:SetAccent(th.Color)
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
        BackgroundColor3 = Color3.fromRGB(12, 12, 14),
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
                chip.Size = UDim2.fromOffset(math.max(18, textWidth("...", T(13), FONT_MED) + 12), 18)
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

        control.Keybind = {
            Get = function() return bindKey end,
            GetName = function() return bindName end,
        }
        Library:_registerBind(flag, opts.Name, function() return bindName end, function() return value end)
    end

    control:Set(value == true and true or false)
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
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34),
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
        BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 18),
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
    shade(fill, Color3.new(1, 1, 1), Color3.new(0.72, 0.72, 0.72), 0)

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
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
    }, host.RowsFrame)
    new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, row)
    markRow(host, row, opts.Name)

    local nameRow = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1,
    }, row)
    local nameX = 0
    if opts.Icon then
        makeIcon(nameRow, opts.Icon, 14, Theme.Muted, UDim2.new(0, 0, 0.5, 0), Vector2.new(0, 0.5), 2)
        nameX = 20
    end
    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, nameX, 0, 0),
        Size = UDim2.new(1, -nameX, 1, 0),
        Font = FONT_MED, TextSize = T(host.TextBase or 13), TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, Text = opts.Name or "Dropdown",
    }, nameRow)

    local box = new("TextButton", {
        BackgroundColor3 = Theme.Input, Size = UDim2.new(1, 0, 0, 26),
        AutoButtonColor = false, Text = "", LayoutOrder = 2,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, box)

    local selLbl = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 10, 0, 0),
        Size = UDim2.new(1, -34, 1, 0), Font = FONT_MED, TextSize = T(host.TextBase or 13),
        TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = "",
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
        listW = absSize.X / scale

        listHolder = new("ScrollingFrame", {
            BackgroundColor3 = Theme.Input,
            AnchorPoint = Vector2.new(0, 0),
            Position = UDim2.fromOffset(absPos.X, absPos.Y + absSize.Y + 66),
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
            chip.Size = UDim2.fromOffset(math.max(18, textWidth("...", T(13), FONT_MED) + 12), 18)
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

    local pressed = false
    local function matches(input)
        return bindKey ~= nil and (input.KeyCode == bindKey or input.UserInputType == bindKey)
    end
    connect(UserInputService.InputBegan, function(input)
        if not listening and matches(input) then
            pressed = true
            Library:_refreshBinds()
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if pressed and matches(input) then
            pressed = false
            Library:_refreshBinds()
        end
    end)
    Library:_registerBind(flag, opts.Name, function() return bindName end, function() return pressed end)

    function control:Set(v)
        bindName = v
        render()
        Library:_setFlag(flag, bindName)
        Library:_refreshBinds()
    end
    function control:Get() return bindKey end
    function control:GetName() return bindName end
    function control:SetVisible(v) row.Visible = v and true or false end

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
        tween(btn, { BackgroundColor3 = Color3.fromRGB(0x2a, 0x2a, 0x2f) }, 0.12)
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
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34),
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
        BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 18),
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
    shade(range, Color3.new(1, 1, 1), Color3.new(0.72, 0.72, 0.72), 0)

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

    commit(true)
    applyOnlyIf(control, opts)
    return control
end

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
    shade(infoBar, lighten(Theme.Card, 0.05), Theme.Card, 90)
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
            BackgroundTransparency = 1, Position = UDim2.fromOffset(-2, 0),
            Size = UDim2.fromScale(1, 1),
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
        BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 10),
        Size = UDim2.new(1, -24, 0, 20), Font = FONT_MED, TextSize = T(13),
        TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
        Text = "keybinds",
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
    new("UIPadding", { PaddingBottom = UDim.new(0, 10) }, bindsRowsHolder)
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
        if keyName then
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
local CONFIG_GREY = Theme.Hint
local CONFIG_ICONS = {
    autoload = "rbxassetid://80543677639086",
    rename = "rbxassetid://116061195824555",
    delete = "rbxassetid://116863849368916",
    textbox = "rbxassetid://72853759957534",
    gear = "rbxassetid://127981208161831",
    plus = "rbxassetid://110447004737066",
    menuKey = "rbxassetid://97380075743900",
}

Library._autoloadConfig = nil
Library._autoloadIcons = {}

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

function Library:SaveConfigFull(name)
    if not configApiOk() then return false end
    if not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end
    local ok, data = pcall(function()
        return game:GetService("HttpService"):JSONEncode({
            flags = self.Flags,
            theme = self._themeName,
            scale = self._scale,
            textSize = self._textBoost,
        })
    end)
    if not ok then return false end
    writefile(CONFIG_DIR .. "/" .. name .. ".json", data)
    return true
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
    if type(decoded.flags) == "table" then
        for k, v in pairs(decoded.flags) do self:_setFlag(k, v) end
    end
    if decoded.theme then self:SetTheme(decoded.theme) end
    if decoded.scale then self:SetScale(decoded.scale) end
    if decoded.textSize then self:SetTextSize(decoded.textSize) end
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
        self:_refreshAutoloadIcons()
    end
    return true
end

function Library:SetAutoloadConfig(name)
    self._autoloadConfig = name
    writeAutoloadName(name)
    self:_refreshAutoloadIcons()
end

function Library:_refreshAutoloadIcons()
    for _, icon in ipairs(self._autoloadIcons) do
        if icon.Parent then
            icon.Visible = icon:GetAttribute("Config") == self._autoloadConfig
        end
    end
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

    local winSize = opts.Size or Vector2.new(840, 560)
    local SIDEBAR_W = 200

    local holder = new("Frame", {
        Name = "Window",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(winSize.X, winSize.Y),
        BackgroundTransparency = 1,
        ZIndex = 2,
    }, gui)
    new("UISizeConstraint", { MinSize = Vector2.new(640, 420), MaxSize = Vector2.new(1500, 950) }, holder)

    -- glow ------------------------------------------------------------------
    local shadow = new("ImageLabel", {
        Name = "Shadow", BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 12),
        Size = UDim2.new(1, 80, 1, 80),
        Image = "rbxassetid://5028857084",
        ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.45,
        ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(24, 24, 276, 276),
        ZIndex = 1,
    }, holder)
    local glow = new("ImageLabel", {
        Name = "Glow", BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, 36, 1, 36),
        Image = "rbxassetid://5028857084",
        ImageColor3 = Theme.Accent, ImageTransparency = 0.87,
        ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(24, 24, 276, 276),
        ZIndex = 1,
    }, holder)
    onAccentChange(function(c) if glow.Parent then glow.ImageColor3 = c end end)

    -- main window ------------------------------------------------------------
    local main = new("CanvasGroup", {
        Name = "Main",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Theme.Window,
        GroupTransparency = 0,
        ZIndex = 2,
    }, holder)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, main)

    local mainStroke = new("UIStroke", { Color = Theme.Accent, Thickness = 1.5 }, main)
    new("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.7),
            NumberSequenceKeypoint.new(0.5, 0.93),
            NumberSequenceKeypoint.new(1, 0.97),
        }),
    }, mainStroke)
    onAccentChange(function(c) if mainStroke.Parent then mainStroke.Color = c end end)

    local wash = new("Frame", {
        Name = "Wash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0, ZIndex = 2,
    }, main)
    new("UIGradient", {
        Rotation = 115,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.9),
            NumberSequenceKeypoint.new(0.55, 0.975),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, wash)
    onAccentChange(function(c) if wash.Parent then wash.BackgroundColor3 = c end end)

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
        BackgroundColor3 = Color3.fromRGB(12, 12, 14), ZIndex = 4,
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

    local gearBtn = new("TextButton", {
        Name = "SettingsButton",
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0),
        Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Theme.Card,
        Text = "", AutoButtonColor = false, ZIndex = 5,
    }, header)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, gearBtn)
    local gearIcon = makeIcon(gearBtn, "settings", 18, Theme.Hint, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 6)

    local searchBox = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -100, 0.5, 0),
        Size = UDim2.fromOffset(164, 34), BackgroundColor3 = Theme.Card, ZIndex = 5,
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

    local pageHolder = new("Frame", {
        Name = "PageHolder",
        Position = UDim2.new(0, 0, 0, HEADER_H),
        Size = UDim2.new(1, 0, 1, -HEADER_H),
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
                    math.clamp((startSize.X + dx) / sc, 640, 1500),
                    math.clamp((startSize.Y + dy) / sc, 420, 950)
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
    }, WindowMethods)

    function Window:SelectTab(tab)
        Window.ActiveTab = tab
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
    end

    connect(searchInput:GetPropertyChangedSignal("Text"), function()
        Window:ApplyFilter(searchInput.Text)
    end)

    -- settings popup (opened by the gear next to the search bar) ----------------
    do
        local isOpen = false
        local POPUP_W, SUB_W = 210, 180

        -- darkens the rest of the menu while the settings are open
        local dim = new("Frame", {
            Name = "SettingsDim", BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            BorderSizePixel = 0, Active = true, Visible = false, ZIndex = 50,
        }, main)

        local catcher = new("TextButton", {
            Name = "SettingsCatcher", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            Text = "", AutoButtonColor = false, Visible = false, ZIndex = 59,
        }, content)

        local popup = new("CanvasGroup", {
            Name = "Settings",
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, HEADER_H + 4),
            Size = UDim2.new(0, POPUP_W, 0, 0), ClipsDescendants = true,
            BackgroundColor3 = Theme.Card, Visible = false, ZIndex = 60,
        }, main)
        new("UICorner", { CornerRadius = UDim.new(0, 10) }, popup)

        local rowsFrame = new("Frame", {
            BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
        }, popup)
        new("UIPadding", {
            PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
            PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
        }, rowsFrame)
        new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, rowsFrame)

        local host = extend({ RowsFrame = rowsFrame, _rows = {}, TextBase = 13, RowH = 26 }, ControlMethods)

        -- keep the popup tall enough when an inline dropdown expands inside it
        connect(rowsFrame:GetPropertyChangedSignal("AbsoluteSize"), function()
            if isOpen then
                popup.Size = UDim2.new(0, POPUP_W, 0, rowsFrame.AbsoluteSize.Y / (Library._scale or 1))
            end
        end)

        local submenus = {}
        local function closeSubmenus(except)
            for _, sm in ipairs(submenus) do
                if sm ~= except then sm.Close() end
            end
        end

        local function addSubmenu(build, row, onState)
            local sub = new("CanvasGroup", {
                Name = "SettingsSubmenu",
                AnchorPoint = Vector2.new(0, 0),
                Size = UDim2.new(0, SUB_W, 0, 0), ClipsDescendants = true,
                BackgroundColor3 = Theme.Card, Visible = false, ZIndex = 620,
            }, gui)
            local subScale = new("UIScale", { Scale = Library._scale or 1 }, sub)
            new("UICorner", { CornerRadius = UDim.new(0, 10) }, sub)

            local subRows = new("Frame", {
                BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
            }, sub)
            new("UIPadding", {
                PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
                PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
            }, subRows)
            new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, subRows)
            local subHost = extend({ RowsFrame = subRows, _rows = {}, TextBase = 13 }, ControlMethods)
            build(subHost)

            local open = false
            local sm = {}
            function sm.Open()
                closeSubmenus(sm)
                open = true
                if onState then onState(true) end
                local sc = Library._scale or 1
                subScale.Scale = sc
                local pPos = popup.AbsolutePosition
                local pSize = popup.AbsoluteSize
                local topY = (row and row.AbsolutePosition.Y or pPos.Y) + 59
                sub.Position = UDim2.fromOffset(pPos.X + pSize.X + 8, topY)
                sub.Visible = true
                sub.Size = UDim2.new(0, SUB_W, 0, 0)
                task.defer(function()
                    if open and sub.Parent then
                        local h = subRows.AbsoluteSize.Y / sc
                        tween(sub, { Size = UDim2.new(0, SUB_W, 0, h) },
                            0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
                    end
                end)
            end
            function sm.Close()
                if not open then return end
                open = false
                if onState then onState(false) end
                tween(sub, { Size = UDim2.new(0, SUB_W, 0, 0) }, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                task.delay(0.16, function()
                    if not open and sub.Parent then sub.Visible = false end
                end)
            end
            function sm.Toggle()
                if open then sm.Close() else sm.Open() end
            end
            function sm.IsOpen() return open end
            return sm
        end

        local function addTriggerRow(name, icon, build)
            local row = new("TextButton", {
                BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26),
                Text = "", AutoButtonColor = false,
            }, rowsFrame)
            markRow(host, row, name)
            local textX = 0
            if icon then
                makeIcon(row, icon, 14, Theme.Muted, UDim2.new(0, 0, 0.5, 0), Vector2.new(0, 0.5), 6)
                textX = 20
            end
            new("TextLabel", {
                BackgroundTransparency = 1, Position = UDim2.new(0, textX, 0, 0),
                Size = UDim2.new(1, -(24 + textX), 1, 0),
                Font = FONT_MED, TextSize = T(13), TextColor3 = Theme.Text,
                TextXAlignment = Enum.TextXAlignment.Left, Text = name,
            }, row)
            local arrow = makeIcon(row, "arrowRight", 14, Theme.Muted,
                UDim2.new(1, 0, 0.5, 0), Vector2.new(1, 0.5), 6)
            local sm = addSubmenu(build, row, function(isOpenState)
                tween(arrow, { Rotation = isOpenState and 180 or 0 }, 0.2, Enum.EasingStyle.Quint)
            end)
            table.insert(submenus, sm)
            connect(row.MouseButton1Click, function()
                sm.Toggle()
            end)
            return sm
        end

        local scaleSlider, textSlider
        addTriggerRow("Menu Scale", "rbxassetid://79488381804566", function(sub)
            scaleSlider = sub:AddSlider({
                Name = "Menu Scale", Min = 0.75, Max = 1.35, Default = Library._scale, Increment = 0.05,
                Suffix = "x", Flag = "ui_scale",
                Callback = function(v) Library:SetScale(v) end,
            })
            textSlider = sub:AddSlider({
                Name = "Text Size", Min = 0.1, Max = 5.0, Default = Library._textBoost or 2, Increment = 0.1,
                Flag = "ui_textsize",
                Callback = function(v) Library:SetTextSize(v) end,
            })
            sub:AddButton({
                Name = "Reset Menu",
                Callback = function()
                    Library:SetScale(1)
                    Library:SetTextSize(2)
                    holder.Size = UDim2.fromOffset(winSize.X, winSize.Y)
                    if scaleSlider then scaleSlider:Set(1, true) end
                    if textSlider then textSlider:Set(2, true) end
                end,
            })
        end)

        addTriggerRow("Theme", "rbxassetid://125466825378195", function(sub)
            local labels = {}
            for _, th in ipairs(Library.Themes) do
                local item = new("TextButton", {
                    BackgroundTransparency = 1, BackgroundColor3 = Theme.Input,
                    Size = UDim2.new(1, 0, 0, 26), Text = "", AutoButtonColor = false,
                }, sub.RowsFrame)
                local lbl = new("TextLabel", {
                    BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
                    Font = FONT_MED, TextSize = T(13),
                    TextColor3 = (Library._themeName == th.Name) and Theme.Accent or Theme.Text,
                    TextXAlignment = Enum.TextXAlignment.Left, Text = th.Name,
                }, item)
                labels[th.Name] = lbl
                if Library._themeName == th.Name then accent(lbl, "TextColor3") end
                connect(item.MouseEnter, function()
                    tween(item, { BackgroundTransparency = 0.92 }, 0.1)
                    item.BackgroundColor3 = Theme.Input
                end)
                connect(item.MouseLeave, function()
                    tween(item, { BackgroundTransparency = 1 }, 0.1)
                end)
                connect(item.MouseButton1Click, function()
                    Library:SetTheme(th.Name)
                    for _, l in pairs(labels) do
                        l.TextColor3 = Theme.Text
                    end
                    lbl.TextColor3 = Theme.Accent
                end)
            end
        end)

        host:AddCheckbox({
            Name = "Info Bar", Icon = "rbxassetid://75124785455239",
            Default = true, Flag = "ui_infobar", CheckboxRight = true,
            Callback = function(v) Library:SetInfoBar(v) end,
        })
        host:AddCheckbox({
            Name = "Keybinds List", Icon = "rbxassetid://128432930981042",
            Default = true, Flag = "ui_keybinds", CheckboxRight = true,
            Callback = function(v) Library:SetKeybindList(v) end,
        })
        host:AddCheckbox({
            Name = "Notifications", Icon = "rbxassetid://77602804292712",
            Default = true, Flag = "ui_notifications", CheckboxRight = true,
            Callback = function(v) Library:SetNotifications(v) end,
        })
        host:AddCheckbox({
            Name = "Hide Info", Icon = "rbxassetid://91965394124227",
            Default = false, Flag = "ui_hideinfo", CheckboxRight = true,
            Callback = function(v)
                if footerNameLbl and footerNameLbl.Parent then
                    footerNameLbl.Text = v
                        and string.rep("*", math.max(3, #LocalPlayer.Name))
                        or LocalPlayer.Name
                end
            end,
        })

        host:AddKeybind({
            Name = "Menu", Default = Library._toggleKey, Flag = "ui_menukey",
            Callback = function(key) Library:SetToggleKey(key) end,
        })

        local function setOpen(open)
            open = open and true or false
            if open == isOpen then return end
            isOpen = open
            if open then
                local sc = Library._scale or 1
                dim.Visible = true
                tween(dim, { BackgroundTransparency = 0.7 }, 0.18)
                catcher.Visible = true
                popup.Visible = true
                popup.Size = UDim2.new(0, POPUP_W, 0, 0)
                task.defer(function()
                    if isOpen and popup.Parent then
                        local h = rowsFrame.AbsoluteSize.Y / sc
                        tween(popup, { Size = UDim2.new(0, POPUP_W, 0, h) },
                            0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
                    end
                end)
            else
                closeSubmenus()
                tween(dim, { BackgroundTransparency = 1 }, 0.15)
                task.delay(0.17, function()
                    if not isOpen and dim.Parent then dim.Visible = false end
                end)
                catcher.Visible = false
                tween(popup, { Size = UDim2.new(0, POPUP_W, 0, 0) }, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                task.delay(0.16, function()
                    if not isOpen and popup.Parent then popup.Visible = false end
                end)
            end
        end

        connect(gearBtn.MouseButton1Click, function() setOpen(not isOpen) end)
        connect(catcher.MouseButton1Click, function() setOpen(false) end)
        connect(gearBtn.MouseEnter, function() tween(gearBtn, { BackgroundColor3 = Color3.fromRGB(0x2a, 0x2a, 0x2f) }, 0.12) end)
        connect(gearBtn.MouseLeave, function() tween(gearBtn, { BackgroundColor3 = Theme.Card }, 0.12) end)

        Window.Settings = {
            Host = host, Popup = popup, Button = gearBtn,
            Open = function() setOpen(true) end,
            Close = function() setOpen(false) end,
            Toggle = function() setOpen(not isOpen) end,
            IsOpen = function() return isOpen end,
        }
    end

    -- config menu (opened by the button left of the search bar) -----------------
    do
        local cfgOpen = false
        local CFG_W = 210
        local cfgBtn = new("TextButton", {
            Name = "ConfigButton",
            AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -58, 0.5, 0),
            Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Theme.Card,
            Text = "", AutoButtonColor = false, ZIndex = 5,
        }, header)
        new("UICorner", { CornerRadius = UDim.new(0, 8) }, cfgBtn)
        local cfgBtnIcon = makeIcon(cfgBtn, CONFIG_ICONS.menuKey, 18, CONFIG_GREY,
            UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 6)
        connect(cfgBtn.MouseEnter, function() tween(cfgBtn, { BackgroundColor3 = Color3.fromRGB(0x2a, 0x2a, 0x2f) }, 0.12) end)
        connect(cfgBtn.MouseLeave, function() tween(cfgBtn, { BackgroundColor3 = Theme.Card }, 0.12) end)

        local cfgCatcher = new("TextButton", {
            BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            Text = "", AutoButtonColor = false, Visible = false, ZIndex = 58,
        }, content)

        local cfgDim = new("Frame", {
            Name = "ConfigDim", BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
            BorderSizePixel = 0, Active = true, Visible = false, ZIndex = 50,
        }, main)

        local cfgBox = new("CanvasGroup", {
            Name = "ConfigMenu",
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -100, 0, HEADER_H + 4),
            Size = UDim2.new(0, CFG_W, 0, 0), ClipsDescendants = true,
            BackgroundColor3 = Theme.Card, Visible = false, ZIndex = 60,
        }, main)
        new("UICorner", { CornerRadius = UDim.new(0, 10) }, cfgBox)

        local cfgRows = new("Frame", {
            BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
        }, cfgBox)
        new("UIPadding", {
            PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
            PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
        }, cfgRows)
        new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, cfgRows)

        local headerRow = new("Frame", {
            BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 1,
        }, cfgRows)
        local nameInputRow = new("Frame", {
            BackgroundColor3 = Theme.Input, Size = UDim2.new(1, -34, 1, 0),
        }, headerRow)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }, nameInputRow)
        makeIcon(nameInputRow, CONFIG_ICONS.textbox, 14, CONFIG_GREY,
            UDim2.new(0, 5, 0.5, 0), Vector2.new(0, 0.5), 2)
        local nameInput = new("TextBox", {
            BackgroundTransparency = 1, Position = UDim2.new(0, 24, 0, 0),
            Size = UDim2.new(1, -28, 1, 0), Font = FONT_MED, TextSize = T(13),
            TextColor3 = Theme.Text, PlaceholderText = "Config name here...",
            PlaceholderColor3 = CONFIG_GREY, Text = "",
            ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
        }, nameInputRow)
        local createBtn = new("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Theme.Input,
            Text = "", AutoButtonColor = false,
        }, headerRow)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }, createBtn)
        makeIcon(createBtn, CONFIG_ICONS.plus, 16, Color3.new(1, 1, 1),
            UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 2)
        connect(createBtn.MouseEnter, function()
            tween(createBtn, { BackgroundColor3 = Color3.fromRGB(0x2a, 0x2a, 0x2f) }, 0.12)
        end)
        connect(createBtn.MouseLeave, function()
            tween(createBtn, { BackgroundColor3 = Theme.Input }, 0.12)
        end)

        new("Frame", {
            BackgroundColor3 = Theme.Divider, BackgroundTransparency = 0.9,
            Size = UDim2.new(1, 0, 0, 1), LayoutOrder = 2,
        }, cfgRows)

        local listHolder = new("Frame", {
            BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3,
        }, cfgRows)
        new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, listHolder)

        connect(cfgRows:GetPropertyChangedSignal("AbsoluteSize"), function()
            if cfgOpen then
                tween(cfgBox, { Size = UDim2.new(0, CFG_W, 0, cfgRows.AbsoluteSize.Y / (Library._scale or 1)) },
                    0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
            end
        end)

        local activeSub = nil
        local function closeActiveSub()
            if activeSub then activeSub:Destroy() activeSub = nil end
        end

        local function optionRow(parent, opt)
            local row = new("TextButton", {
                BackgroundTransparency = 1, BackgroundColor3 = Theme.Input,
                Size = UDim2.new(1, 0, 0, 26), Text = "", AutoButtonColor = false,
            }, parent)
            if opt.Icon then
                makeIcon(row, opt.Icon, 14, opt.IconColor or Color3.new(1, 1, 1),
                    UDim2.new(0, 4, 0.5, 0), Vector2.new(0, 0.5), 2)
            end
            new("TextLabel", {
                BackgroundTransparency = 1,
                Position = opt.Icon and UDim2.new(0, 24, 0, 0) or UDim2.new(0, 4, 0, 0),
                Size = UDim2.new(1, opt.Icon and -28 or -8, 1, 0),
                Font = FONT_MED, TextSize = T(13), TextColor3 = Color3.new(1, 1, 1),
                TextXAlignment = Enum.TextXAlignment.Left, Text = opt.Name,
            }, row)
            connect(row.MouseEnter, function()
                tween(row, { BackgroundTransparency = 0.92 }, 0.1)
            end)
            connect(row.MouseLeave, function()
                tween(row, { BackgroundTransparency = 1 }, 0.1)
            end)
            connect(row.MouseButton1Click, function()
                closeActiveSub()
                if opt.Callback then pcall(opt.Callback) end
            end)
            return row
        end

        local function openSubBox(rowY, options)
            closeActiveSub()
            local sub = new("CanvasGroup", {
                Name = "ConfigSubmenu",
                AnchorPoint = Vector2.new(0, 0),
                Size = UDim2.new(0, 176, 0, 0), ClipsDescendants = true,
                BackgroundColor3 = Theme.Card, Visible = false, ZIndex = 620,
            }, gui)
            new("UICorner", { CornerRadius = UDim.new(0, 10) }, sub)
            new("UIScale", { Scale = Library._scale or 1 }, sub)
            local subRows = new("Frame", {
                BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
            }, sub)
            new("UIPadding", {
                PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
                PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
            }, subRows)
            new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, subRows)
            for _, opt in ipairs(options) do
                optionRow(subRows, opt)
            end

            local cfgPos = cfgBox.AbsolutePosition
            local cfgSize = cfgBox.AbsoluteSize
            sub.Position = UDim2.fromOffset(cfgPos.X + cfgSize.X + 8, rowY + 60)
            sub.Visible = true
            activeSub = sub
            task.defer(function()
                if sub.Parent then
                    sub.Size = UDim2.new(0, 176, 0, subRows.AbsoluteSize.Y / (Library._scale or 1))
                end
            end)
        end

        local function openCreateSub(prefill, confirmName, onConfirm)
            closeActiveSub()
            local cfgPos = cfgBox.AbsolutePosition
            local cfgSize = cfgBox.AbsoluteSize
            local sub = new("CanvasGroup", {
                Name = "ConfigCreate",
                AnchorPoint = Vector2.new(0, 0),
                Size = UDim2.new(0, 176, 0, 0), ClipsDescendants = true,
                BackgroundColor3 = Theme.Card, Visible = false, ZIndex = 620,
            }, gui)
            new("UICorner", { CornerRadius = UDim.new(0, 10) }, sub)
            new("UIScale", { Scale = Library._scale or 1 }, sub)
            local subRows = new("Frame", {
                BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
            }, sub)
            new("UIPadding", {
                PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
                PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
            }, subRows)
            new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, subRows)

            local inputRow = new("Frame", {
                BackgroundColor3 = Theme.Input, Size = UDim2.new(1, 0, 0, 26),
            }, subRows)
            new("UICorner", { CornerRadius = UDim.new(0, 6) }, inputRow)
            makeIcon(inputRow, CONFIG_ICONS.textbox, 14, CONFIG_GREY,
                UDim2.new(0, 5, 0.5, 0), Vector2.new(0, 0.5), 2)
            local input = new("TextBox", {
                BackgroundTransparency = 1, Position = UDim2.new(0, 24, 0, 0),
                Size = UDim2.new(1, -28, 1, 0), Font = FONT_MED, TextSize = T(13),
                TextColor3 = Theme.Text, PlaceholderText = "Config name here...",
                PlaceholderColor3 = CONFIG_GREY, Text = prefill or "",
                ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
            }, inputRow)

            local confirmBtn = new("TextButton", {
                BackgroundColor3 = Theme.Input, Size = UDim2.new(1, 0, 0, 26),
                Text = "", AutoButtonColor = false,
            }, subRows)
            new("UICorner", { CornerRadius = UDim.new(0, 6) }, confirmBtn)
            new("TextLabel", {
                BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0),
                Font = FONT_MED, TextSize = T(13), TextColor3 = Color3.new(1, 1, 1),
                Text = confirmName,
            }, confirmBtn)

            sub.Position = UDim2.fromOffset(cfgPos.X + cfgSize.X + 8, cfgPos.Y + 60)
            sub.Visible = true
            activeSub = sub
            task.defer(function()
                if sub.Parent then
                    sub.Size = UDim2.new(0, 176, 0, subRows.AbsoluteSize.Y / (Library._scale or 1))
                end
            end)

            connect(confirmBtn.MouseButton1Click, function()
                local name = string.gsub(input.Text, "^%s*(.-)%s*$", "%1")
                if name == "" then return end
                closeActiveSub()
                if onConfirm then onConfirm(name) end
            end)
        end

        local configRows = {}
        local function refreshConfigList()
            for _, r in ipairs(configRows) do r:Destroy() end
            configRows = {}
            for i, name in ipairs(listConfigs()) do
                local row = new("TextButton", {
                    BackgroundColor3 = Theme.Input, Size = UDim2.new(1, 0, 0, 26),
                    Text = "", AutoButtonColor = false, LayoutOrder = i,
                }, listHolder)
                new("UICorner", { CornerRadius = UDim.new(0, 6) }, row)
                local autoIco = makeIcon(row, CONFIG_ICONS.autoload, 14, Color3.new(1, 1, 1),
                    UDim2.new(1, -28, 0.5, 0), Vector2.new(1, 0.5), 2)
                autoIco:SetAttribute("Config", name)
                autoIco.Visible = Library._autoloadConfig == name
                table.insert(Library._autoloadIcons, autoIco)
                new("TextLabel", {
                    BackgroundTransparency = 1, Position = UDim2.new(0, 8, 0, 0),
                    Size = UDim2.new(1, -58, 1, 0), Font = FONT_MED, TextSize = T(13),
                    TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
                    Text = name,
                }, row)
                local gearIco = makeIcon(row, CONFIG_ICONS.gear, 14, CONFIG_GREY,
                    UDim2.new(1, -8, 0.5, 0), Vector2.new(1, 0.5), 3)
                local gearHit = new("TextButton", {
                    BackgroundTransparency = 1, Size = UDim2.fromOffset(22, 26),
                    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -2, 0.5, 0),
                    Text = "", AutoButtonColor = false,
                }, row)
                local function openMenu()
                    local rPos = row.AbsolutePosition
                    local isAuto = Library._autoloadConfig == name
                    openSubBox(rPos.Y, {
                        { Name = isAuto and "Remove as Autoload" or "Set as Autoload",
                            Icon = CONFIG_ICONS.autoload, IconColor = Color3.new(1, 1, 1),
                            Callback = function()
                                if isAuto then
                                    Library:SetAutoloadConfig(nil)
                                else
                                    Library:SetAutoloadConfig(name)
                                end
                            end },
                        { Name = "Rename", Icon = CONFIG_ICONS.rename, IconColor = Color3.new(1, 1, 1),
                            Callback = function()
                                openCreateSub(name, "Rename", function(newName)
                                    Library:RenameConfig(name, newName)
                                    refreshConfigList()
                                end)
                            end },
                        { Name = "Delete", Icon = CONFIG_ICONS.delete, IconColor = Color3.fromRGB(255, 80, 80),
                            Callback = function()
                                Library:DeleteConfig(name)
                                if Library._autoloadConfig == name then
                                    Library._autoloadConfig = nil
                                    writeAutoloadName(nil)
                                    Library:_refreshAutoloadIcons()
                                end
                                refreshConfigList()
                            end },
                    })
                end
                connect(row.MouseButton1Click, function()
                    Library:LoadConfigFull(name)
                end)
                connect(row.MouseButton2Click, openMenu)
                connect(gearHit.MouseButton1Click, openMenu)
                connect(row.MouseEnter, function()
                    tween(row, { BackgroundColor3 = Color3.fromRGB(0x2a, 0x2a, 0x2f) }, 0.12)
                end)
                connect(row.MouseLeave, function()
                    tween(row, { BackgroundColor3 = Theme.Input }, 0.12)
                end)
                table.insert(configRows, row)
            end
        end

        local function setCfgOpen(open)
            open = open and true or false
            if open == cfgOpen then return end
            cfgOpen = open
            if open then
                cfgDim.Visible = true
                tween(cfgDim, { BackgroundTransparency = 0.7 }, 0.18)
                cfgCatcher.Visible = true
                cfgBox.Visible = true
                cfgBox.Size = UDim2.new(0, CFG_W, 0, 0)
                task.defer(function()
                    if cfgOpen and cfgBox.Parent then
                        local h = cfgRows.AbsoluteSize.Y / (Library._scale or 1)
                        tween(cfgBox, { Size = UDim2.new(0, CFG_W, 0, h) },
                            0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
                    end
                end)
            else
                closeActiveSub()
                tween(cfgDim, { BackgroundTransparency = 1 }, 0.15)
                task.delay(0.17, function()
                    if not cfgOpen and cfgDim.Parent then cfgDim.Visible = false end
                end)
                cfgCatcher.Visible = false
                tween(cfgBox, { Size = UDim2.new(0, CFG_W, 0, 0) }, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                task.delay(0.16, function()
                    if not cfgOpen and cfgBox.Parent then cfgBox.Visible = false end
                end)
            end
        end

        connect(createBtn.MouseButton1Click, function()
            local name = string.gsub(nameInput.Text, "^%s*(.-)%s*$", "%1")
            if name == "" then return end
            Library:SaveConfigFull(name)
            nameInput.Text = ""
            refreshConfigList()
        end)
        connect(cfgBtn.MouseButton1Click, function() setCfgOpen(not cfgOpen) end)
        connect(cfgCatcher.MouseButton1Click, function() setCfgOpen(false) end)

        local autoName = readAutoloadName()
        if autoName then
            Library._autoloadConfig = autoName
            Library:LoadConfigFull(autoName)
            Library:_refreshAutoloadIcons()
        end
        refreshConfigList()
    end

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
            if Window.Settings then Window.Settings.Close() end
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
    shade(highlight, lighten(Theme.Card, 0.06), Theme.Card, 0)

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

    local col1 = new("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 16, 0, 0),
        Size = UDim2.new(0.5, -22, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 4,
    }, scroll)
    new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, col1)

    local col2 = new("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0.5, 6, 0, 0),
        Size = UDim2.new(0.5, -22, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 4,
    }, scroll)
    new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, col2)

    tab.Col1, tab.Col2 = col1, col2

    local function relayout()
        if not scroll.Parent then return end
        local narrow = scroll.AbsoluteSize.X < 520
        if narrow then
            col1.Size = UDim2.new(1, -32, 0, 0)
            col2.Visible = false
            for _, card in ipairs(tab.Cards) do
                card.Frame.Parent = col1
            end
        else
            col1.Size = UDim2.new(0.5, -22, 0, 0)
            col2.Visible = true
            for _, card in ipairs(tab.Cards) do
                card.Frame.Parent = (card.Column == 2) and col2 or col1
            end
        end
    end
    connect(scroll:GetPropertyChangedSignal("AbsoluteSize"), relayout)

    if not window.ActiveTab then
        window:SelectTab(tab)
    end

    return tab
end

--============================================================================
-- CARD
--============================================================================
function TabMethods:AddSection(opts)
    opts = opts or {}
    local tab = self
    local column = (opts.Column == 2) and 2 or 1

    local frame = new("Frame", {
        BackgroundColor3 = Theme.Card,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = #tab.Cards + 1,
        ZIndex = 5,
    }, (column == 2) and tab.Col2 or tab.Col1)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, frame)
    shade(frame, lighten(Theme.Card, 0.035), Theme.Card, 90)
    local cardStroke = new("UIStroke", {
        Color = Color3.new(1, 1, 1), Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, frame)
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.9, 0.97) }, cardStroke)

    local body = new("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 5,
    }, frame)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14),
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
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 13),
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
        Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder,
    }, wrapper)

    local card = extend({
        Frame = frame,
        Body = body,
        RowsFrame = wrapper,
        Column = column,
        Name = opts.Name or "Card",
        Tab = tab,
        _rows = {},
        Collapsed = false,
    }, CardMethods)
    extend(card, ControlMethods)

    table.insert(tab.Cards, card)

    local token = 0
    local function setCollapsed(state, animate)
        token = token + 1
        local my = token
        card.Collapsed = state
        local sc = Library._scale or 1
        local current = clip.AbsoluteSize.Y / sc
        local dividerH = state and 0 or 13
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
            frame.Visible = true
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
        frame.Visible = anyVisible or (#self._rows == 0 and cardMatches)
    end

    function card:SetCollapsed(v) setCollapsed(v, true) end

    return card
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
    for k, v in pairs(decoded) do
        self:_setFlag(k, v)
    end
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
