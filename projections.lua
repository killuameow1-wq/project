--[[
╔══════════════════════════════════════════════════════════════════╗
║  haXLite v4.0 — GUI ONLY (UI Preview)                            ║
║  Delta Executor · Android · Landscape / Wide layout              ║
║                                                                  ║
║  • Только интерфейс — НИКАКИХ рабочих функций внутри.            ║
║  • Все переключатели/слайдеры меняют только внешний вид.         ║
║  • Адаптивный размер: окно всегда ШИРЕ, чем выше, и всегда       ║
║    помещается в экран (Camera.ViewportSize + UIScale).           ║
║  • 6 тем, живая смена цвета, анимированная рамка, поиск,         ║
║    тосты, свайп-скролл, плавающая кнопка, перетаскивание.        ║
║                                                                  ║
║  Запуск (как Rayfield):                                          ║
║    loadstring(game:HttpGet("ТВОЯ_ССЫЛКА/haXLite_v4_0_GUI.lua"))()║
╚══════════════════════════════════════════════════════════════════╝
]]

local __lib
local __stage = "init"
local __ok, __err = xpcall(function()

-- ═══════════════════════════════════════════════════════════════
-- SERVICES
-- ═══════════════════════════════════════════════════════════════
local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService   = game:GetService("GuiService")
local CoreGui      = game:GetService("CoreGui")
local LP           = Players.LocalPlayer
local Camera       = workspace.CurrentCamera

local NAME    = "haXLite_v4"
local VERSION = "4.2"

-- ═══════════════════════════════════════════════════════════════
-- HOST / CLEANUP
-- ═══════════════════════════════════════════════════════════════
local function getHost()
    local ok, h = pcall(function() return gethui and gethui() end)
    if ok and h then return h end
    local ok2 = pcall(function() return CoreGui.Name end)
    if ok2 then return CoreGui end
    return LP:WaitForChild("PlayerGui")
end

local Host = getHost()
for _, p in ipairs({ Host, CoreGui, LP:FindFirstChild("PlayerGui") }) do
    pcall(function()
        local old = p:FindFirstChild(NAME)
        if old then old:Destroy() end
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- THEMES
-- ═══════════════════════════════════════════════════════════════
local function C(r, g, b) return Color3.fromRGB(r, g, b) end

local Themes = {
    Cyan    = { Accent = C(0,229,255),  Accent2 = C(110,70,255), Bg = C(6,8,15),   Panel = C(10,13,23), Card = C(13,17,30), Elem = C(19,24,41), Line = C(34,44,72),  Text = C(218,232,250), Muted = C(104,118,152) },
    Hacker  = { Accent = C(60,255,90),  Accent2 = C(0,190,120),  Bg = C(4,8,5),    Panel = C(7,13,8),   Card = C(10,18,11), Elem = C(15,26,16), Line = C(30,58,34),  Text = C(190,245,196), Muted = C(84,128,90) },
    Violet  = { Accent = C(206,92,255), Accent2 = C(90,60,255),  Bg = C(8,5,15),   Panel = C(13,8,24),  Card = C(18,11,34), Elem = C(26,16,48), Line = C(52,34,92),  Text = C(236,220,255), Muted = C(128,104,170) },
    Crimson = { Accent = C(255,64,92),  Accent2 = C(255,130,40), Bg = C(12,5,7),   Panel = C(20,8,12),  Card = C(27,11,16), Elem = C(38,16,23), Line = C(72,32,42),  Text = C(255,226,230), Muted = C(160,104,114) },
    Sunset  = { Accent = C(255,170,40), Accent2 = C(255,80,120), Bg = C(12,8,5),   Panel = C(20,13,8),  Card = C(27,18,11), Elem = C(38,26,16), Line = C(74,52,32),  Text = C(255,238,216), Muted = C(160,128,100) },
    Ice     = { Accent = C(130,200,255),Accent2 = C(190,140,255),Bg = C(7,10,16),  Panel = C(11,16,26), Card = C(15,22,36), Elem = C(22,31,50), Line = C(40,56,86),  Text = C(228,238,252), Muted = C(120,138,170) },
    Ocean   = { Accent = C(50,150,255), Accent2 = C(0,225,205),  Bg = C(5,9,18),   Panel = C(8,15,28),  Card = C(12,21,38), Elem = C(18,30,54), Line = C(34,58,98),  Text = C(220,234,252), Muted = C(104,130,170) },
    Rose    = { Accent = C(255,105,180),Accent2 = C(255,150,90), Bg = C(14,6,11),  Panel = C(22,9,17),  Card = C(30,13,24), Elem = C(42,19,34), Line = C(80,38,64),  Text = C(255,226,240), Muted = C(168,110,140) },
    Mint    = { Accent = C(60,255,190), Accent2 = C(60,170,255), Bg = C(4,11,10),  Panel = C(7,18,16),  Card = C(10,25,22), Elem = C(15,36,32), Line = C(30,70,62),  Text = C(206,252,240), Muted = C(88,140,128) },
    Gold    = { Accent = C(255,205,70), Accent2 = C(255,140,40), Bg = C(11,9,4),   Panel = C(18,15,7),  Card = C(25,21,10), Elem = C(36,30,15), Line = C(72,62,30),  Text = C(255,244,214), Muted = C(156,140,96) },
    Toxic   = { Accent = C(190,255,40), Accent2 = C(40,220,120), Bg = C(7,10,3),   Panel = C(12,17,5),  Card = C(17,24,8),  Elem = C(25,35,12), Line = C(52,72,26),  Text = C(236,252,200), Muted = C(118,138,80) },
    Mono    = { Accent = C(235,235,240),Accent2 = C(140,140,160),Bg = C(7,7,9),    Panel = C(12,12,15), Card = C(17,17,21), Elem = C(25,25,31), Line = C(50,50,60),  Text = C(235,235,240), Muted = C(120,120,134) },
}
local ThemeOrder = { "Cyan", "Hacker", "Violet", "Crimson", "Sunset", "Ice", "Ocean", "Rose", "Mint", "Gold", "Toxic", "Mono" }
local ThemeDesc  = { Cyan = "Neon / Cyber", Hacker = "Matrix", Violet = "Cosmic", Crimson = "Blood", Sunset = "Warm", Ice = "Frost",
                     Ocean = "Deep Sea", Rose = "Soft Pink", Mint = "Fresh", Gold = "Luxury", Toxic = "Acid", Mono = "Minimal" }

local Theme = {}
for k, v in pairs(Themes.Cyan) do Theme[k] = v end
local CurrentTheme = "Cyan"

local bindings, gradients, refreshers = {}, {}, {}

local function bind(o, prop, key)
    o[prop] = Theme[key]
    table.insert(bindings, { o = o, p = prop, k = key })
    return o
end

-- ═══════════════════════════════════════════════════════════════
-- HELPERS
-- ═══════════════════════════════════════════════════════════════
local F = {
    Reg  = Enum.Font.Gotham,
    Med  = Enum.Font.GothamMedium,
    Semi = Enum.Font.GothamSemibold,
    Bold = Enum.Font.GothamBold,
}

local function tw(o, props, t, style, dir)
    local tween = TweenService:Create(o,
        TweenInfo.new(t or 0.2, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
    tween:Play()
    return tween
end

local function new(class, props, parent)
    local o = Instance.new(class)
    if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
    if class == "TextButton" then o.AutoButtonColor = false; o.Text = "" end
    for k, v in pairs(props or {}) do o[k] = v end
    o.Parent = parent
    return o
end

local function corner(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = (typeof(r) == "UDim") and r or UDim.new(0, r)
    c.Parent = o
    return c
end

local function stroke(o, key, th, tr)
    local s = Instance.new("UIStroke")
    s.Thickness = th or 1
    s.Transparency = tr or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = o
    bind(s, "Color", key)
    return s
end

local function pad(o, l, r, t, b)
    local p = Instance.new("UIPadding")
    p.PaddingLeft, p.PaddingRight = UDim.new(0, l or 0), UDim.new(0, r or 0)
    p.PaddingTop, p.PaddingBottom = UDim.new(0, t or 0), UDim.new(0, b or 0)
    p.Parent = o
    return p
end

local function vlist(o, gap)
    local l = Instance.new("UIListLayout")
    l.Padding = UDim.new(0, gap or 0)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Parent = o
    return l
end

local function accentGrad(o, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
    g.Rotation = rot or 0
    g.Parent = o
    table.insert(gradients, g)
    return g
end

-- key: имя цвета темы ИЛИ Color3
local function text(parent, txt, size, key, font, props)
    local l = new("TextLabel", {
        BackgroundTransparency = 1, Text = txt, TextSize = size,
        Font = font or F.Reg, TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
    if typeof(key) == "Color3" then l.TextColor3 = key else bind(l, "TextColor3", key) end
    for k, v in pairs(props or {}) do l[k] = v end
    return l
end

local function hit(parent)
    return new("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10 }, parent)
end

local function isPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function isMove(i)
    return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch
end

local function draggable(handle, target, onTap)
    local dragging, startIn, startPos, moved = false, nil, nil, 0
    handle.InputBegan:Connect(function(i)
        if isPress(i) then
            dragging, startIn, startPos, moved = true, i.Position, target.Position, 0
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if onTap and moved < 6 then onTap() end
                end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and isMove(i) then
            local d = i.Position - startIn
            moved = math.max(moved, d.Magnitude)
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- ROOT + MAIN WINDOW  (ШИРОКОЕ окно, адаптивный масштаб)
-- ═══════════════════════════════════════════════════════════════
local DW, DH   = 800, 340      -- дизайн-размер: ширина >> высота
local HDR, SIDE, FOOT = 44, 152, 24

__stage = "root"
local Root = new("ScreenGui", {
    Name = NAME, ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
}, Host)

local Main = new("Frame", {
    Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(DW, DH),
}, Root)
bind(Main, "BackgroundColor3", "Bg")
corner(Main, 14)
local MainStroke = stroke(Main, "Accent", 1.5, 0.15)
local StrokeGrad = Instance.new("UIGradient")
StrokeGrad.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
StrokeGrad.Parent = MainStroke
table.insert(gradients, StrokeGrad)

local BgGrad = Instance.new("UIGradient")
BgGrad.Rotation = 90
BgGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.25) })
BgGrad.Parent = Main

local Body = new("Frame", { Name = "Body", BackgroundTransparency = 1, Size = UDim2.fromOffset(DW, DH) }, Main)
local Scale = Instance.new("UIScale"); Scale.Parent = Body

local userScale = 1
local function layout()
    local vp = Camera.ViewportSize
    local base = math.min(vp.X * 0.72 / DW, vp.Y * 0.78 / DH, 1.4)
    local fit  = math.min(vp.X * 0.97 / DW, vp.Y * 0.95 / DH)
    local s = math.max(0.5, math.min(base * userScale, fit))
    Scale.Scale = s
    Main.Size = UDim2.fromOffset(DW * s, DH * s)
end
layout()
Camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

-- ═══════════════════════════════════════════════════════════════
-- HEADER
-- ═══════════════════════════════════════════════════════════════
__stage = "header"
local Header = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, HDR) }, Body)
new("Frame", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1) }, Header)
bind(Header:FindFirstChildWhichIsA("Frame"), "BackgroundColor3", "Line")

local Logo = new("Frame", { Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.new(1, 1, 1) }, Header)
corner(Logo, 8); accentGrad(Logo, 45)
text(Logo, "hX", 13, Color3.new(1, 1, 1), F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })

text(Header, "haXLite", 15, "Text", F.Bold, { Position = UDim2.fromOffset(50, 6), Size = UDim2.fromOffset(90, 18) })
text(Header, "Project Delta  ·  UI Preview", 9.5, "Muted", F.Med, { Position = UDim2.fromOffset(50, 24), Size = UDim2.fromOffset(170, 12) })

local Chip = new("Frame", { Position = UDim2.fromOffset(124, 9), Size = UDim2.fromOffset(34, 16), BackgroundTransparency = 0.8 }, Header)
bind(Chip, "BackgroundColor3", "Accent"); corner(Chip, 8)
text(Chip, "v" .. VERSION, 9, "Accent", F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })

-- кнопки окна
local function winBtn(sym, xoff, hoverCol)
    local b = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xoff, 0.5, 0), Size = UDim2.fromOffset(28, 28) }, Header)
    bind(b, "BackgroundColor3", "Elem"); corner(b, 8)
    local l = text(b, sym, 14, "Muted", F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
    b.MouseEnter:Connect(function() tw(l, { TextColor3 = hoverCol }, 0.15) end)
    b.MouseLeave:Connect(function() tw(l, { TextColor3 = Theme.Muted }, 0.15) end)
    return b
end
local CloseBtn = winBtn("x", -10, C(255, 80, 96))
local MinBtn   = winBtn("-", -44, C(255, 200, 70))

-- поиск
local SearchBox = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -82, 0.5, 0), Size = UDim2.fromOffset(190, 28) }, Header)
bind(SearchBox, "BackgroundColor3", "Elem"); corner(SearchBox, 8)
local SearchStroke = stroke(SearchBox, "Line", 1, 0.2)
text(SearchBox, "?", 12, "Accent", F.Bold, { Position = UDim2.fromOffset(9, 0), Size = UDim2.fromOffset(14, 28), TextXAlignment = Enum.TextXAlignment.Center })
local SearchInput = new("TextBox", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -34, 1, 0),
    PlaceholderText = "Поиск функций...", Text = "", ClearTextOnFocus = false,
    Font = F.Med, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
}, SearchBox)
bind(SearchInput, "TextColor3", "Text"); bind(SearchInput, "PlaceholderColor3", "Muted")
SearchInput.Focused:Connect(function() tw(SearchStroke, { Transparency = 0 }, 0.15); SearchStroke.Color = Theme.Accent end)
SearchInput.FocusLost:Connect(function() tw(SearchStroke, { Transparency = 0.2 }, 0.15); SearchStroke.Color = Theme.Line end)

-- ═══════════════════════════════════════════════════════════════
-- SIDEBAR / CONTENT / FOOTER
-- ═══════════════════════════════════════════════════════════════
__stage = "sidebar"
local Sidebar = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, HDR), Size = UDim2.fromOffset(SIDE, DH - HDR - FOOT) }, Body)
local sbLine = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 1, 1, 0) }, Sidebar)
bind(sbLine, "BackgroundColor3", "Line")

local TabList = new("ScrollingFrame", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, -1, 1, -52),
    ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, Sidebar)
pad(TabList, 8, 8, 8, 14); vlist(TabList, 4)

-- профиль (только имя и аватар из Roblox, чисто визуально)
local Prof = new("Frame", { Position = UDim2.new(0, 8, 1, -46), Size = UDim2.new(1, -17, 0, 40) }, Sidebar)
bind(Prof, "BackgroundColor3", "Card"); corner(Prof, 10); stroke(Prof, "Line", 1, 0.3)
local Av = new("ImageLabel", { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 0 }, Prof)
bind(Av, "BackgroundColor3", "Elem"); corner(Av, 14)
task.spawn(function()
    local ok, img = pcall(function()
        return Players:GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
    end)
    if ok and img then Av.Image = img end
end)
text(Prof, LP.DisplayName, 11, "Text", F.Semi, { Position = UDim2.fromOffset(40, 5), Size = UDim2.new(1, -46, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
local Online = text(Prof, "• UI ready", 9, "Accent", F.Med, { Position = UDim2.fromOffset(40, 21), Size = UDim2.new(1, -46, 0, 12) })

local Content = new("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromOffset(SIDE, HDR), Size = UDim2.fromOffset(DW - SIDE, DH - HDR - FOOT) }, Body)

local Footer = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 0, 1, -FOOT), Size = UDim2.new(1, 0, 0, FOOT) }, Body)
local ftLine = new("Frame", { Size = UDim2.new(1, 0, 0, 1) }, Footer)
bind(ftLine, "BackgroundColor3", "Line")
text(Footer, "haXLite v" .. VERSION .. "  ·  GUI only  ·  RightShift — скрыть/показать", 9, "Muted", F.Med, { Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(380, FOOT) })
local FpsLbl = text(Footer, "FPS 60  ·  00:00", 9, "Accent", F.Bold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(160, FOOT), TextXAlignment = Enum.TextXAlignment.Right })

-- ═══════════════════════════════════════════════════════════════
-- TOASTS
-- ═══════════════════════════════════════════════════════════════
__stage = "toasts"
local ToastHost = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(250, 0), AutomaticSize = Enum.AutomaticSize.Y }, Root)
do
    local l = vlist(ToastHost, 6)
    l.HorizontalAlignment = Enum.HorizontalAlignment.Right
end

local function Notify(title, msg, dur, col)
    dur = dur or 2.6
    local wrap = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(250, 46) }, ToastHost)
    local t = new("Frame", { Position = UDim2.fromOffset(280, 0), Size = UDim2.fromScale(1, 1) }, wrap)
    bind(t, "BackgroundColor3", "Card"); corner(t, 10); stroke(t, "Line", 1, 0.2)
    local bar = new("Frame", { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(0, 3, 1, -16), BackgroundColor3 = col or Theme.Accent }, t)
    corner(bar, 2)
    text(t, title, 11.5, "Text", F.Bold, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -22, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
    text(t, msg, 10, "Muted", F.Reg, { Position = UDim2.fromOffset(14, 23), Size = UDim2.new(1, -22, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
    local prog = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = col or Theme.Accent, BackgroundTransparency = 0.4 }, t)
    tw(t, { Position = UDim2.fromOffset(0, 0) }, 0.35, Enum.EasingStyle.Back)
    tw(prog, { Size = UDim2.new(0, 0, 0, 2) }, dur, Enum.EasingStyle.Linear)
    task.delay(dur, function()
        if not wrap.Parent then return end
        tw(t, { Position = UDim2.fromOffset(280, 0) }, 0.25)
        task.wait(0.27)
        wrap:Destroy()
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- RIPPLE (эффект нажатия) + TOOLTIP (подсказка по удержанию)
-- ═══════════════════════════════════════════════════════════════
local function ripple(target, pos)
    local ab, sc = target.AbsolutePosition, math.max(Scale.Scale, 0.1)
    local d = math.max(target.AbsoluteSize.X, target.AbsoluteSize.Y) / sc * 2.2
    local r = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((pos.X - ab.X) / sc, (pos.Y - ab.Y) / sc),
        Size = UDim2.fromOffset(0, 0), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.7, ZIndex = 3,
    }, target)
    corner(r, UDim.new(0.5, 0))
    tw(r, { Size = UDim2.fromOffset(d, d), BackgroundTransparency = 1 }, 0.55)
    task.delay(0.6, function() r:Destroy() end)
end

local TipF = new("Frame", { Visible = false, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), AnchorPoint = Vector2.new(0.5, 1), ZIndex = 60 }, Root)
bind(TipF, "BackgroundColor3", "Card"); corner(TipF, 9); stroke(TipF, "Accent", 1, 0.3); pad(TipF, 10, 10, 6, 6)
local TipL = text(TipF, "", 10.5, "Text", F.Med, { AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), TextWrapped = true, ZIndex = 61 })
do local c = Instance.new("UISizeConstraint"); c.MaxSize = Vector2.new(230, 1000); c.Parent = TipL end
local tipToken = 0
local function hideTip() tipToken = tipToken + 1; TipF.Visible = false end
local function showTip(txt, pos)
    tipToken = tipToken + 1
    local id = tipToken
    TipL.Text = txt
    local vp = Camera.ViewportSize
    TipF.Position = UDim2.fromOffset(math.clamp(pos.X, 130, vp.X - 130), math.max(pos.Y - 16, 70))
    TipF.BackgroundTransparency, TipL.TextTransparency = 1, 1
    TipF.Visible = true
    tw(TipF, { BackgroundTransparency = 0 }, 0.18); tw(TipL, { TextTransparency = 0 }, 0.18)
    task.delay(2.6, function() if id == tipToken then TipF.Visible = false end end)
end

local function attachTip(row, tip)
    if not tip or tip == "" then return end
    local hid, startP = 0, nil
    row.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch then
            hid = hid + 1; local id = hid; startP = i.Position
            task.delay(0.5, function()
                if id == hid and row.Parent then row:SetAttribute("tipHold", true); showTip(tip, startP) end
            end)
        elseif i.UserInputType == Enum.UserInputType.MouseMovement then
            hid = hid + 1; local id = hid
            task.delay(0.7, function()
                if id == hid and row.Parent then showTip(tip, UIS:GetMouseLocation() - GuiService:GetGuiInset()) end
            end)
        end
    end)
    row.InputChanged:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch and startP and (i.Position - startP).Magnitude > 10 then hid = hid + 1 end
    end)
    row.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch then
            hid = hid + 1
            task.delay(0.25, function() if row.Parent then row:SetAttribute("tipHold", nil) end end)
        elseif i.UserInputType == Enum.UserInputType.MouseMovement then
            hid = hid + 1; hideTip()
        end
    end)
end

local function bindBar(area, bar, scroller, onRatio)
    local dragging = false
    local function setX(x) onRatio(math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)) end
    area.InputBegan:Connect(function(i)
        if isPress(i) then
            dragging = true; scroller.ScrollingEnabled = false; setX(i.Position.X)
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then dragging = false; scroller.ScrollingEnabled = true end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(i) if dragging and isMove(i) then setX(i.Position.X) end end)
end

local FavHub   -- заполняется во вкладке Favorites

-- ═══════════════════════════════════════════════════════════════
-- SECTIONS / COMPONENTS
-- ═══════════════════════════════════════════════════════════════
__stage = "components"
local Sec = {}; Sec.__index = Sec
local allSections, tabs = {}, {}
local ActiveTab

local function badge(row, icon)
    local b = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 0.82 }, row)
    bind(b, "BackgroundColor3", "Accent"); corner(b, 7)
    text(b, icon, 10.5, "Accent", F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
    return b
end

function Sec:_row(h, name, desc, tip)
    local row = new("Frame", { Size = UDim2.new(1, 0, 0, h), ClipsDescendants = true }, self.card)
    bind(row, "BackgroundColor3", "Elem"); corner(row, 9)
    local st = stroke(row, "Line", 1, 0.45)
    row.MouseEnter:Connect(function() tw(st, { Transparency = 0.05 }, 0.15) end)
    row.MouseLeave:Connect(function() tw(st, { Transparency = 0.45 }, 0.2) end)
    attachTip(row, tip)
    table.insert(self.items, { row = row, key = string.lower((name or "") .. " " .. (desc or "")) })
    row.LayoutOrder = #self.items
    return row
end

function Sec:Toggle(o)
    local h = o.Desc and 46 or 36
    local tip = o.Tip or (o.Desc and (o.Desc .. "\n(демо: функция не подключена)")) or nil
    local row = self:_row(h, o.Name, o.Desc, tip)
    local bar = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 0) }, row)
    corner(bar, 2)
    badge(row, o.Icon or string.upper(string.sub(o.Name, 1, 1)))
    text(row, o.Name, 12.5, "Text", F.Semi, {
        Position = UDim2.fromOffset(40, o.Desc and 6 or 0),
        Size = UDim2.new(1, -120, 0, o.Desc and 17 or h), TextTruncate = Enum.TextTruncate.AtEnd })
    if o.Desc then
        text(row, o.Desc, 9.5, "Muted", F.Reg, { Position = UDim2.fromOffset(40, 24), Size = UDim2.new(1, -120, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd })
    end
    local track = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(40, 21) }, row)
    corner(track, 11)
    local thumb = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(15, 15), BackgroundColor3 = Color3.fromRGB(245, 248, 255) }, track)
    corner(thumb, 8)

    -- ромбик «избранное»
    local star = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -56, 0.5, 0), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, ZIndex = 12 }, row)
    local dia = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(9, 9), Rotation = 45, BackgroundTransparency = 1, ZIndex = 12 }, star)
    local diaSt = Instance.new("UIStroke"); diaSt.Thickness = 1.5; diaSt.Parent = dia
    local starOn = o.StarOn == true
    local function paintStar()
        tw(dia, { BackgroundTransparency = starOn and 0 or 1, BackgroundColor3 = Theme.Accent }, 0.15)
        tw(diaSt, { Color = starOn and Theme.Accent or Theme.Muted }, 0.15)
    end
    paintStar(); table.insert(refreshers, paintStar)

    local state = o.Default == true
    local obj = { Row = row, listeners = {} }
    local function paint(anim)
        local d = anim and 0.18 or 0
        tw(track, { BackgroundColor3 = state and Theme.Accent or Theme.Line }, d)
        tw(thumb, { Position = state and UDim2.new(0, 22, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }, d, Enum.EasingStyle.Back)
        tw(bar, { Size = UDim2.fromOffset(3, state and 20 or 0), BackgroundColor3 = Theme.Accent }, d)
    end
    paint(false)
    table.insert(refreshers, function() paint(true) end)

    local function apply(v)
        v = v and true or false
        if v == state then return end
        state = v; paint(true)
        if o.Callback then o.Callback(state) end
        for _, fn in pairs(obj.listeners) do fn(state) end
    end
    obj.Set = apply
    obj.Get = function() return state end

    local favObj
    local function toggleFav()
        if not FavHub then return end
        if favObj then
            local fo = favObj; favObj = nil
            obj.listeners[fo] = nil
            FavHub.remove(fo)
            starOn = false
        else
            local fo = FavHub.add({
                Name = o.Name, Desc = o.Desc, Icon = o.Icon, Tip = tip, Default = state, StarOn = true,
                Callback = function(v) obj.Set(v) end,
                StarAction = function() toggleFav() end,
            })
            favObj = fo
            obj.listeners[fo] = function(v) fo.Set(v) end
            starOn = true
        end
        paintStar()
    end
    star.Activated:Connect(function()
        if o.StarAction then o.StarAction() else toggleFav() end
    end)

    local b = hit(row)
    b.InputBegan:Connect(function(i) if isPress(i) then ripple(row, i.Position) end end)
    b.Activated:Connect(function()
        if row:GetAttribute("tipHold") then return end
        apply(not state)
    end)
    return obj
end

function Sec:Slider(o)
    local min, max, step = o.Min, o.Max, o.Step or 1
    local val = o.Default or min
    local row = self:_row(50, o.Name, nil, o.Tip)
    text(row, o.Name, 12, "Text", F.Semi, { Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -90, 0, 18) })
    local vb = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(56, 20), BackgroundTransparency = 0.84 }, row)
    bind(vb, "BackgroundColor3", "Accent"); corner(vb, 6)
    local vl = text(vb, "", 10.5, "Accent", F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })

    local bar = new("Frame", { Position = UDim2.new(0, 10, 0, 36), Size = UDim2.new(1, -20, 0, 5) }, row)
    bind(bar, "BackgroundColor3", "Line"); corner(bar, 3)
    local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, bar)
    corner(fill, 3); accentGrad(fill, 0)
    local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(15, 15), BackgroundColor3 = Color3.fromRGB(245, 248, 255) }, bar)
    corner(knob, 8); stroke(knob, "Accent", 2, 0)

    local function render(anim)
        local r = (val - min) / (max - min)
        local d = anim and 0.06 or 0
        tw(fill, { Size = UDim2.fromScale(r, 1) }, d)
        tw(knob, { Position = UDim2.fromScale(r, 0.5) }, d)
        vl.Text = tostring(math.floor(val * 100 + 0.5) / 100) .. (o.Suffix or "")
    end
    render(false)

    local function setFromX(x)
        local r = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        local v = min + (max - min) * r
        v = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
        if v ~= val then
            val = v; render(true)
            if o.Callback then o.Callback(val) end
        end
    end

    local dragging = false
    local area = new("TextButton", { BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 0, 28), ZIndex = 10 }, row)
    area.InputBegan:Connect(function(i)
        if isPress(i) then
            dragging = true
            self.page.ScrollingEnabled = false
            setFromX(i.Position.X)
            tw(knob, { Size = UDim2.fromOffset(19, 19) }, 0.12)
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    self.page.ScrollingEnabled = true
                    tw(knob, { Size = UDim2.fromOffset(15, 15) }, 0.12)
                end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and isMove(i) then setFromX(i.Position.X) end
    end)
    return { Set = function(v) val = math.clamp(v, min, max); render(true) end, Get = function() return val end }
end

function Sec:Dropdown(o)
    local opts, cur = o.Options, o.Default or o.Options[1]
    local row = self:_row(38, o.Name, nil, o.Tip)
    badge(row, o.Icon or "v")
    text(row, o.Name, 12.5, "Text", F.Semi, { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -150, 0, 38) })
    local btn = new("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 7), Size = UDim2.fromOffset(108, 24), ZIndex = 5 }, row)
    bind(btn, "BackgroundColor3", "Panel"); corner(btn, 7); stroke(btn, "Accent", 1, 0.55)
    local valL = text(btn, cur, 10.5, "Accent", F.Bold, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -28, 1, 0), ZIndex = 6, TextTruncate = Enum.TextTruncate.AtEnd })
    local arrow = text(btn, "v", 10, "Accent", F.Bold, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(14, 14), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })

    local list = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 42), Size = UDim2.new(1, -16, 0, #opts * 28) }, row)
    vlist(list, 2)
    local optBtns = {}
    local open = false
    local fullH = 38 + #opts * 28 + 8
    local function paint()
        for name, b in pairs(optBtns) do
            local on = (name == cur)
            tw(b.l, { TextColor3 = on and Theme.Accent or Theme.Text }, 0.15)
            tw(b.f, { BackgroundTransparency = on and 0.85 or 1 }, 0.15)
        end
        valL.Text = cur
    end
    for _, name in ipairs(opts) do
        local f = new("TextButton", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, ZIndex = 5 }, list)
        bind(f, "BackgroundColor3", "Accent"); corner(f, 6)
        local l = text(f, name, 11, "Text", F.Med, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -10, 1, 0), ZIndex = 6 })
        optBtns[name] = { f = f, l = l }
        f.Activated:Connect(function()
            cur = name; paint()
            open = false
            tw(row, { Size = UDim2.new(1, 0, 0, 38) }, 0.22)
            tw(arrow, { Rotation = 0 }, 0.2)
            if o.Callback then o.Callback(cur) end
        end)
    end
    paint()
    table.insert(refreshers, paint)
    btn.Activated:Connect(function()
        open = not open
        tw(row, { Size = UDim2.new(1, 0, 0, open and fullH or 38) }, 0.22)
        tw(arrow, { Rotation = open and 180 or 0 }, 0.2)
    end)
    return { Get = function() return cur end }
end

function Sec:Segment(o)
    local opts, idx = o.Options, 1
    for i, v in ipairs(opts) do if v == o.Default then idx = i end end
    local row = self:_row(56, o.Name, nil, o.Tip)
    text(row, o.Name, 12, "Text", F.Semi, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 18) })
    local track = new("Frame", { Position = UDim2.new(0, 8, 0, 25), Size = UDim2.new(1, -16, 0, 25) }, row)
    bind(track, "BackgroundColor3", "Panel"); corner(track, 8)
    local n = #opts
    local pill = new("Frame", { Size = UDim2.new(1 / n, -4, 1, -4), Position = UDim2.new((idx - 1) / n, 2, 0, 2), BackgroundTransparency = 0.78 }, track)
    bind(pill, "BackgroundColor3", "Accent"); corner(pill, 6); stroke(pill, "Accent", 1, 0.4)
    local labels = {}
    for i, name in ipairs(opts) do
        local b = new("TextButton", { BackgroundTransparency = 1, Position = UDim2.fromScale((i - 1) / n, 0), Size = UDim2.fromScale(1 / n, 1), ZIndex = 5 }, track)
        labels[i] = text(b, name, 10.5, "Muted", F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
        b.Activated:Connect(function()
            idx = i
            tw(pill, { Position = UDim2.new((i - 1) / n, 2, 0, 2) }, 0.22, Enum.EasingStyle.Back)
            for j, l in ipairs(labels) do tw(l, { TextColor3 = (j == idx) and Theme.Accent or Theme.Muted }, 0.15) end
            if o.Callback then o.Callback(name) end
        end)
    end
    local function paint() for j, l in ipairs(labels) do tw(l, { TextColor3 = (j == idx) and Theme.Accent or Theme.Muted }, 0.2) end end
    paint(); table.insert(refreshers, paint)
    return { Get = function() return opts[idx] end }
end

function Sec:Colors(o)
    local row = self:_row(52, o.Name, nil, o.Tip)
    text(row, o.Name, 12, "Text", F.Semi, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 18) })
    local holder = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -20, 0, 20) }, row)
    local l = Instance.new("UIListLayout")
    l.FillDirection = Enum.FillDirection.Horizontal; l.Padding = UDim.new(0, 8); l.Parent = holder
    local sel, ring = o.Default or 1, {}
    for i, col in ipairs(o.Colors) do
        local s = new("TextButton", { Size = UDim2.fromOffset(20, 20), BackgroundColor3 = col }, holder)
        corner(s, 10)
        local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.new(1, 1, 1)
        st.Transparency = (i == sel) and 0 or 1; st.Parent = s
        ring[i] = st
        s.Activated:Connect(function()
            sel = i
            for j, r in ipairs(ring) do tw(r, { Transparency = (j == sel) and 0 or 1 }, 0.15) end
            if o.Callback then o.Callback(col) end
        end)
    end
end

function Sec:Button(o)
    local row = self:_row(34, o.Name, nil, o.Tip)
    local col = o.Color
    local lbl = text(row, o.Name, 12, col or "Accent", F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
    local b = hit(row)
    b.InputBegan:Connect(function(i) if isPress(i) then ripple(row, i.Position) end end)
    b.Activated:Connect(function()
        row.BackgroundTransparency = 0.5
        tw(row, { BackgroundTransparency = 0 }, 0.35)
        if o.Callback then o.Callback() end
    end)
    return lbl
end

function Sec:Label(txt)
    local l = text(self.card, txt, 10, "Muted", F.Reg, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true })
    l.LayoutOrder = #self.items + 1
    return l
end

function Sec:Info(k, v)
    local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22) }, self.card)
    table.insert(self.items, { row = row, key = string.lower(k .. " " .. v) })
    row.LayoutOrder = #self.items
    text(row, k, 10.5, "Muted", F.Semi, { Position = UDim2.fromOffset(4, 0), Size = UDim2.new(0.45, 0, 1, 0) })
    local val = text(row, v, 11, "Text", F.Bold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 0), Size = UDim2.new(0.55, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right })
    return val
end

function Sec:Custom(h, builder)
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, h) }, self.card)
    table.insert(self.items, { row = f, key = "" })
    f.LayoutOrder = #self.items
    builder(f)
    return f
end


function Sec:Input(o)
    local row = self:_row(40, o.Name, nil, o.Tip)
    badge(row, o.Icon or "T")
    text(row, o.Name, 12.5, "Text", F.Semi, { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(0.4, -40, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
    local box = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0.6, -18, 0, 26) }, row)
    bind(box, "BackgroundColor3", "Panel"); corner(box, 7)
    local bs = stroke(box, "Line", 1, 0.2)
    local tb = new("TextBox", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0),
        Text = o.Default or "", PlaceholderText = o.Placeholder or "...", ClearTextOnFocus = false,
        Font = F.Bold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
    }, box)
    bind(tb, "TextColor3", "Accent"); bind(tb, "PlaceholderColor3", "Muted")
    tb.Focused:Connect(function() bs.Color = Theme.Accent; tw(bs, { Transparency = 0 }, 0.15) end)
    if o.Numeric then
        tb:GetPropertyChangedSignal("Text"):Connect(function()
            local clean = string.gsub(tb.Text, "[^%d%.%-]", "")
            if clean ~= tb.Text then tb.Text = clean end
        end)
    end
    tb.FocusLost:Connect(function()
        bs.Color = Theme.Line; tw(bs, { Transparency = 0.2 }, 0.15)
        if o.Numeric then
            local n = tonumber(tb.Text)
            if n then
                if o.Min then n = math.max(n, o.Min) end
                if o.Max then n = math.min(n, o.Max) end
                tb.Text = tostring(n)
            else
                tb.Text = tostring(o.Default or "")
            end
        end
        if o.Callback then o.Callback(tb.Text) end
    end)
    return { Get = function() return tb.Text end, Set = function(v) tb.Text = tostring(v) end }
end

function Sec:Stepper(o)
    local min, max, step, val = o.Min, o.Max, o.Step or 1, o.Default or o.Min
    local row = self:_row(36, o.Name, nil, o.Tip)
    badge(row, o.Icon or "#")
    text(row, o.Name, 12.5, "Text", F.Semi, { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -160, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
    local box = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(108, 26) }, row)
    bind(box, "BackgroundColor3", "Panel"); corner(box, 8)
    local vl = text(box, "", 11.5, "Accent", F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
    local function render() vl.Text = tostring(math.floor(val * 100 + 0.5) / 100) .. (o.Suffix or "") end
    render()
    local function mk(sym, x, d)
        local b = new("TextButton", { Position = UDim2.fromOffset(x, 2), Size = UDim2.fromOffset(26, 22), ZIndex = 5, ClipsDescendants = true }, box)
        bind(b, "BackgroundColor3", "Elem"); corner(b, 6)
        text(b, sym, 15, "Text", F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
        b.InputBegan:Connect(function(i) if isPress(i) then ripple(b, i.Position) end end)
        b.Activated:Connect(function()
            val = math.clamp(val + d * step, min, max); render()
            if o.Callback then o.Callback(val) end
        end)
    end
    mk("-", 2, -1); mk("+", 80, 1)
    return { Get = function() return val end }
end

function Sec:MultiSelect(o)
    local opts, sel = o.Options, {}
    for _, v in ipairs(o.Default or {}) do sel[v] = true end
    local row = self:_row(38, o.Name, nil, o.Tip)
    badge(row, o.Icon or "MS")
    text(row, o.Name, 12.5, "Text", F.Semi, { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -165, 0, 38), TextTruncate = Enum.TextTruncate.AtEnd })
    local btn = new("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 7), Size = UDim2.fromOffset(114, 24), ZIndex = 5 }, row)
    bind(btn, "BackgroundColor3", "Panel"); corner(btn, 7); stroke(btn, "Accent", 1, 0.55)
    local valL = text(btn, "", 10.5, "Accent", F.Bold, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -28, 1, 0), ZIndex = 6 })
    local arrow = text(btn, "v", 10, "Accent", F.Bold, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(14, 14), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
    local list = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 42), Size = UDim2.new(1, -16, 0, #opts * 28) }, row)
    vlist(list, 2)
    local fills = {}
    local function count() local n = 0; for _ in pairs(sel) do n = n + 1 end; return n end
    local function paint()
        local n = 0
        for name, f in pairs(fills) do
            local on = sel[name] == true
            if on then n = n + 1 end
            tw(f.fill, { BackgroundTransparency = on and 0 or 1 }, 0.15)
            tw(f.lbl, { TextColor3 = on and Theme.Accent or Theme.Text }, 0.15)
        end
        valL.Text = n .. " выбрано"
    end
    for _, name in ipairs(opts) do
        local f = new("TextButton", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, ZIndex = 5 }, list)
        local lbl = text(f, name, 11, "Text", F.Med, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -40, 1, 0), ZIndex = 6 })
        local cb = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(15, 15), BackgroundTransparency = 1, ZIndex = 6 }, f)
        corner(cb, 5); stroke(cb, "Accent", 1.5, 0.1)
        local fill = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(7, 7), BackgroundTransparency = 1, ZIndex = 7 }, cb)
        bind(fill, "BackgroundColor3", "Accent"); corner(fill, 3)
        fills[name] = { fill = fill, lbl = lbl }
        f.Activated:Connect(function()
            sel[name] = (not sel[name]) or nil
            paint()
            if o.Callback then o.Callback(sel) end
        end)
    end
    paint(); table.insert(refreshers, paint)
    local open, fullH = false, 38 + #opts * 28 + 8
    btn.Activated:Connect(function()
        open = not open
        tw(row, { Size = UDim2.new(1, 0, 0, open and fullH or 38) }, 0.22)
        tw(arrow, { Rotation = open and 180 or 0 }, 0.2)
    end)
    return { Get = function() return sel end }
end

function Sec:ColorPicker(o)
    local h, s, v = Color3.toHSV(o.Default or Theme.Accent)
    local row = self:_row(104, o.Name, nil, o.Tip)
    text(row, o.Name, 12, "Text", F.Semi, { Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -130, 0, 18) })
    local hex = text(row, "", 10, "Muted", F.Bold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 6), Size = UDim2.fromOffset(70, 16), TextXAlignment = Enum.TextXAlignment.Right })
    local sw = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 5), Size = UDim2.fromOffset(28, 18) }, row)
    corner(sw, 5)
    local sws = Instance.new("UIStroke"); sws.Thickness = 1; sws.Color = Color3.new(1, 1, 1); sws.Transparency = 0.6; sws.Parent = sw

    local grads, knobs = {}, {}
    local rainbow = {}
    for i = 0, 6 do table.insert(rainbow, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 * 0.999, 1, 1))) end

    local function render()
        local c = Color3.fromHSV(math.clamp(h, 0, 0.999), s, v)
        sw.BackgroundColor3 = c
        hex.Text = string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
        grads[1].Color = ColorSequence.new(rainbow)
        grads[2].Color = ColorSequence.new(Color3.fromHSV(math.clamp(h, 0, 0.999), 0, v), Color3.fromHSV(math.clamp(h, 0, 0.999), 1, v))
        grads[3].Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(math.clamp(h, 0, 0.999), s, 1))
        knobs[1].Position = UDim2.fromScale(h, 0.5); knobs[2].Position = UDim2.fromScale(s, 0.5); knobs[3].Position = UDim2.fromScale(v, 0.5)
        return c
    end

    local names = { "H", "S", "V" }
    for i = 1, 3 do
        local y = 32 + (i - 1) * 22
        text(row, names[i], 9.5, "Muted", F.Bold, { Position = UDim2.fromOffset(10, y - 4), Size = UDim2.fromOffset(14, 16) })
        local bar = new("Frame", { Position = UDim2.new(0, 28, 0, y), Size = UDim2.new(1, -40, 0, 8), BackgroundColor3 = Color3.new(1, 1, 1) }, row)
        corner(bar, 4)
        local g = Instance.new("UIGradient"); g.Parent = bar; grads[i] = g
        local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.fromRGB(245, 248, 255), ZIndex = 4 }, bar)
        corner(knob, 7); stroke(knob, "Accent", 2, 0); knobs[i] = knob
        local area = new("TextButton", { BackgroundTransparency = 1, Position = UDim2.new(0, 28, 0, y - 8), Size = UDim2.new(1, -40, 0, 24), ZIndex = 10 }, row)
        bindBar(area, bar, self.page, function(r)
            if i == 1 then h = r elseif i == 2 then s = r else v = r end
            local c = render()
            if o.Callback then o.Callback(c) end
        end)
    end
    render()
    return { Get = function() return Color3.fromHSV(math.clamp(h, 0, 0.999), s, v) end }
end

-- ═══════════════════════════════════════════════════════════════
-- TABS
-- ═══════════════════════════════════════════════════════════════
local function animateTab(t)
    for i, sc in ipairs(t.sections) do
        sc.card.GroupTransparency = 1
        task.delay((i - 1) * 0.07, function()
            if sc.card.Parent then tw(sc.card, { GroupTransparency = 0 }, 0.4) end
        end)
    end
end

local function selectTab(t, instant)
    if ActiveTab == t then return end
    ActiveTab = t
    for _, x in ipairs(tabs) do
        local on = (x == t)
        x.page.Visible = on
        tw(x.btn, { BackgroundTransparency = on and 0.86 or 1 }, 0.2)
        tw(x.ind, { Size = UDim2.fromOffset(3, on and 18 or 0) }, 0.2)
        tw(x.lbl, { TextColor3 = on and Theme.Accent or Theme.Muted }, 0.2)
        tw(x.ico, { BackgroundTransparency = on and 0.75 or 0.92 }, 0.2)
    end
    if not instant then
        t.page.Position = UDim2.fromOffset(0, 14)
        tw(t.page, { Position = UDim2.fromOffset(0, 0) }, 0.35)
        animateTab(t)
    end
end

local function Tab(name, icon)
    -- страница = контейнер с ДВУМЯ независимыми колонками (у каждой свой скролл)
    local page = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, Content)

    local function column(xScale, xOff, padL, padR)
        local sc = new("ScrollingFrame", {
            BackgroundTransparency = 1, Position = UDim2.new(xScale, xOff, 0, 0), Size = UDim2.new(0.5, -5, 1, 0),
            ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarImageTransparency = 0.2,
            ElasticBehavior = Enum.ElasticBehavior.Always,
        }, page)
        bind(sc, "ScrollBarImageColor3", "Accent")
        pad(sc, padL, padR, 10, 18)
        vlist(sc, 10)
        return sc
    end
    local left  = column(0, 0, 10, 8)
    local right = column(0.5, 5, 8, 12)

    local btn = new("TextButton", { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = #tabs + 1 }, TabList)
    bind(btn, "BackgroundColor3", "Accent"); corner(btn, 9); btn.ClipsDescendants = true
    btn.InputBegan:Connect(function(i) if isPress(i) then ripple(btn, i.Position) end end)
    local ind = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 0) }, btn)
    bind(ind, "BackgroundColor3", "Accent"); corner(ind, 2)
    local ico = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 0.92 }, btn)
    bind(ico, "BackgroundColor3", "Accent"); corner(ico, 7)
    text(ico, icon, 10, "Accent", F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
    local lbl = text(btn, name, 12, "Muted", F.Semi, { Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -44, 1, 0) })

    local t = { name = name, page = page, btn = btn, ind = ind, lbl = lbl, ico = ico, sections = {} }
    function t:Section(title, side)
        local col = (side == "Right") and right or left
        local card = new("CanvasGroup", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, col)
        bind(card, "BackgroundColor3", "Card"); corner(card, 12); stroke(card, "Line", 1, 0.3)
        pad(card, 8, 8, 8, 10); vlist(card, 6)
        local head = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 0 }, card)
        local dot = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), Size = UDim2.fromOffset(6, 6) }, head)
        bind(dot, "BackgroundColor3", "Accent"); corner(dot, 3)
        text(head, string.upper(title), 10.5, "Accent", F.Bold, { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -16, 1, 0) })
        local s = setmetatable({ card = card, page = col, items = {}, tab = t }, Sec)
        table.insert(allSections, s); table.insert(t.sections, s)
        return s
    end

    btn.Activated:Connect(function() selectTab(t) end)
    table.insert(refreshers, function() tw(lbl, { TextColor3 = (ActiveTab == t) and Theme.Accent or Theme.Muted }, 0.2) end)
    table.insert(tabs, t)
    return t
end

-- поиск
local function applySearch(q)
    q = string.lower(q or "")
    local counts = {}
    for _, s in ipairs(allSections) do
        local any = false
        for _, it in ipairs(s.items) do
            local m = (q == "") or (it.key ~= "" and string.find(it.key, q, 1, true) ~= nil)
            it.row.Visible = m
            if m then any = true end
        end
        s.card.Visible = (q == "") or any
        counts[s.tab] = (counts[s.tab] or 0) + (any and 1 or 0)
    end
    if q ~= "" and ActiveTab and (counts[ActiveTab] or 0) == 0 then
        for _, t in ipairs(tabs) do
            if (counts[t] or 0) > 0 then selectTab(t); break end
        end
    end
end
SearchInput:GetPropertyChangedSignal("Text"):Connect(function() applySearch(SearchInput.Text) end)

-- ═══════════════════════════════════════════════════════════════
-- THEME APPLY
-- ═══════════════════════════════════════════════════════════════
local function applyTheme(name)
    local t = Themes[name]
    if not t then return end
    CurrentTheme = name
    for k, v in pairs(t) do Theme[k] = v end
    for i = #bindings, 1, -1 do
        local b = bindings[i]
        if b.o.Parent then tw(b.o, { [b.p] = Theme[b.k] }, 0.35) else table.remove(bindings, i) end
    end
    for _, g in ipairs(gradients) do
        if g.Parent then g.Color = ColorSequence.new(Theme.Accent, Theme.Accent2) end
    end
    for _, f in ipairs(refreshers) do pcall(f) end
end

-- ═══════════════════════════════════════════════════════════════
-- ВКЛАДКИ  (все callback'и — пустые, только визуал)
-- ═══════════════════════════════════════════════════════════════
local noop = function() end
local swatch = { C(0,229,255), C(255,255,255), C(255,64,92), C(60,255,90), C(255,200,60), C(206,92,255), C(255,140,60), C(90,140,255) }

-- ── AIM ────────────────────────────────────────────────────────
__stage = "tab_aim"
local tAim = Tab("Aim", "A")
do
    local a = tAim:Section("Silent Aim / Aimbot", "Left")
    a:Toggle({ Name = "Silent Aim",  Icon = "SA", Desc = "Пуля летит в цель без видимого прицеливания" })
    a:Toggle({ Name = "Aimbot",      Icon = "AB", Desc = "Автоматическое прицеливание на цель" })
    a:Toggle({ Name = "Prediction",  Icon = "PR", Desc = "Предсказание траектории движения", Default = true })
    a:Slider({ Name = "Smoothing", Min = 0, Max = 100, Default = 22, Suffix = "%" })
    a:Slider({ Name = "FOV Radius", Min = 20, Max = 400, Default = 130, Suffix = "px" })
    a:Dropdown({ Name = "Target Part", Options = { "Head", "Torso", "Nearest", "Random" }, Default = "Head" })
    a:MultiSelect({ Name = "Target Filters", Icon = "TF", Options = { "Players", "NPC", "Bosses", "Downed" }, Default = { "Players" }, Tip = "Выбор типов целей (демо-элемент, без функции)" })

    local b = tAim:Section("FOV / Кнопка AIM", "Right")
    b:Toggle({ Name = "Show FOV Circle", Icon = "FC", Desc = "Круг области прицеливания", Default = true })
    b:Toggle({ Name = "Team Check",      Icon = "TC", Desc = "Игнорировать союзников", Default = true })
    b:Slider({ Name = "FOV Thickness", Min = 1, Max = 6, Default = 2, Suffix = "px" })
    b:Slider({ Name = "AIM Button Size", Min = 50, Max = 120, Default = 78, Suffix = "px" })
    b:Colors({ Name = "FOV Color", Colors = swatch, Default = 1 })
    b:Segment({ Name = "Режим кнопки", Options = { "Hold", "Toggle", "Always" }, Default = "Hold" })
    b:Stepper({ Name = "Max Targets", Icon = "MT", Min = 1, Max = 5, Default = 1, Tip = "Степпер: нажимай − и +" })
end

-- ── ESP ────────────────────────────────────────────────────────
local tEsp = Tab("ESP", "E")
do
    local a = tEsp:Section("ESP Targets", "Left")
    a:Toggle({ Name = "Players",    Icon = "PL", Desc = "Игроки" })
    a:Toggle({ Name = "NPC",        Icon = "NP", Desc = "Боты / мобы" })
    a:Toggle({ Name = "Loot",       Icon = "LT", Desc = "Предметы на земле" })
    a:Toggle({ Name = "Vehicles",   Icon = "VH", Desc = "Транспорт" })
    a:Toggle({ Name = "Corpses",    Icon = "CP", Desc = "Трупы" })
    a:Toggle({ Name = "Extraction", Icon = "EX", Desc = "Точки эвакуации" })
    a:MultiSelect({ Name = "Loot Filter", Icon = "LF", Options = { "Weapons", "Ammo", "Meds", "Armor", "Valuables" }, Default = { "Weapons", "Meds" } })

    local b = tEsp:Section("ESP Style", "Right")
    b:Toggle({ Name = "Box", Default = true })
    b:Toggle({ Name = "Nickname", Default = true })
    b:Toggle({ Name = "Distance", Default = true })
    b:Toggle({ Name = "Health Bar", Default = true })
    b:Toggle({ Name = "Tracer" })
    b:Toggle({ Name = "Skeleton" })
    b:Slider({ Name = "Max Distance", Min = 50, Max = 2000, Step = 10, Default = 500, Suffix = "m" })
    b:Slider({ Name = "Fill", Min = 0, Max = 100, Default = 55, Suffix = "%" })
    b:Colors({ Name = "ESP Color", Colors = swatch, Default = 1 })
    b:Toggle({ Name = "Rainbow", Desc = "Анимированный цвет" })
end

-- ── VISUAL ─────────────────────────────────────────────────────
local tVis = Tab("Visual", "V")
do
    local a = tVis:Section("World", "Left")
    a:Toggle({ Name = "Fullbright", Icon = "FB", Desc = "Яркое освещение" })
    a:Toggle({ Name = "No Fog",     Icon = "NF", Desc = "Убрать туман" })
    a:Slider({ Name = "Field of View", Min = 50, Max = 120, Default = 80, Suffix = "°" })
    a:Slider({ Name = "Brightness", Min = 0, Max = 10, Step = 0.5, Default = 2 })
    a:ColorPicker({ Name = "Ambient Color", Default = C(120, 160, 255), Tip = "Палитра H / S / V — тяни ползунки" })

    local b = tVis:Section("Crosshair", "Right")
    b:Toggle({ Name = "Custom Crosshair", Icon = "XH", Default = true })
    b:Segment({ Name = "Style", Options = { "Cross", "Dot", "Circle", "Plus" }, Default = "Cross" })
    b:Slider({ Name = "Size", Min = 4, Max = 40, Default = 12, Suffix = "px" })
    b:Slider({ Name = "Thickness", Min = 1, Max = 6, Default = 2, Suffix = "px" })
    b:Colors({ Name = "Color", Colors = swatch, Default = 2 })
end

-- ── MOVE ───────────────────────────────────────────────────────
local tMove = Tab("Move", "M")
do
    local a = tMove:Section("Movement", "Left")
    a:Toggle({ Name = "Walk Speed", Icon = "WS" })
    a:Slider({ Name = "Speed", Min = 16, Max = 60, Default = 22 })
    a:Toggle({ Name = "Jump Power", Icon = "JP" })
    a:Slider({ Name = "Power", Min = 50, Max = 150, Default = 50 })
    a:Stepper({ Name = "Fly Speed", Icon = "FS", Min = 10, Max = 100, Step = 5, Default = 40 })

    local b = tMove:Section("Player", "Right")
    b:Toggle({ Name = "Fly", Icon = "FL" })
    b:Toggle({ Name = "NoClip", Icon = "NC" })
    b:Toggle({ Name = "Spider Climb", Icon = "SC" })
    b:Toggle({ Name = "Infinite Stamina", Icon = "IS" })
end

-- ── RADAR / INFO ───────────────────────────────────────────────
__stage = "tab_radar"
local tRad = Tab("Radar", "R")
local sweepRef
do
    local a = tRad:Section("Radar Preview", "Left")
    a:Toggle({ Name = "Enable Radar", Icon = "RD", Default = true })
    a:Custom(170, function(f)
        local disc = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(156, 156), ClipsDescendants = true }, f)
        bind(disc, "BackgroundColor3", "Panel"); corner(disc, UDim.new(0.5, 0)); stroke(disc, "Accent", 1.5, 0.2)
        for _, d in ipairs({ 104, 52 }) do
            local r = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(d, d), BackgroundTransparency = 1 }, disc)
            corner(r, UDim.new(0.5, 0)); stroke(r, "Line", 1, 0.2)
        end
        local h = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 1) }, disc)
        bind(h, "BackgroundColor3", "Line")
        local v = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 1, 1, 0) }, disc)
        bind(v, "BackgroundColor3", "Line")
        local sweep = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.new(1, 1, 1) }, disc)
        local sg = Instance.new("UIGradient")
        sg.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
        sg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 0) })
        sg.Parent = sweep; table.insert(gradients, sg)
        sweepRef = sweep
        for _, p in ipairs({ { 0.3, 0.3 }, { 0.68, 0.4 }, { 0.55, 0.72 }, { 0.38, 0.64 } }) do
            local dot = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = C(255, 80, 96) }, disc)
            corner(dot, 3)
        end
        local me = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(8, 8) }, disc)
        bind(me, "BackgroundColor3", "Accent"); corner(me, 4)
    end)
    a:Slider({ Name = "Radar Range", Min = 50, Max = 500, Step = 10, Default = 150, Suffix = "m" })

    local b = tRad:Section("Info", "Right")
    b:Info("Server", "NA · #1186")
    b:Info("Players", "19 / 40")
    b:Info("Target", "—")
    b:Info("Loot Zones", "7")
    b:Info("Режим", "UI Preview")
    local c = tRad:Section("Event Log", "Right")
    c:Label("• 12:04  Интерфейс загружен\n• 12:04  Тема: Cyan\n• 12:05  Все функции отключены (UI only)")
end

-- ── FAVORITES ──────────────────────────────────────────────────
__stage = "tab_fav"
local tFav = Tab("Favorites", "F")
local FavSec = tFav:Section("Избранное", "Left")
local FavEmpty = FavSec:Label("Пока пусто. Нажми на ромбик справа у любого тумблера — он появится здесь.")
do
    local info = tFav:Section("Как пользоваться", "Right")
    info:Label("• Ромбик у тумблера — добавить / убрать из избранного\n• Удерживай элемент 0.5 сек — появится подсказка\n• Состояние синхронизируется с исходным тумблером")
end
local favCount = 0
FavHub = {
    add = function(o)
        local fo = FavSec:Toggle(o)
        favCount = favCount + 1
        FavEmpty.Visible = false
        Notify("Избранное", "Добавлено: " .. o.Name, 1.8)
        return fo
    end,
    remove = function(fo)
        for i, it in ipairs(FavSec.items) do
            if it.row == fo.Row then table.remove(FavSec.items, i); break end
        end
        fo.Row:Destroy()
        favCount = favCount - 1
        if favCount <= 0 then FavEmpty.Visible = true end
    end,
}

-- ── CONFIG ─────────────────────────────────────────────────────
__stage = "tab_config"
local tCfg = Tab("Config", "C")
do
    local a = tCfg:Section("Themes", "Left")
    local rows = math.ceil(#ThemeOrder / 2)
    a:Custom(rows * 40 + (rows - 1) * 8, function(f)
        local g = Instance.new("UIGridLayout")
        g.CellSize = UDim2.new(0.5, -4, 0, 40); g.CellPadding = UDim2.fromOffset(8, 8)
        g.SortOrder = Enum.SortOrder.LayoutOrder; g.Parent = f
        local cards = {}
        for i, name in ipairs(ThemeOrder) do
            local th = Themes[name]
            local c = new("TextButton", { LayoutOrder = i, BackgroundColor3 = th.Elem }, f)
            corner(c, 9)
            local st = Instance.new("UIStroke"); st.Thickness = 1.5; st.Color = th.Accent; st.Transparency = 0.8; st.Parent = c
            local d1 = new("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(10, 24), BackgroundColor3 = th.Accent }, c); corner(d1, 4)
            local d2 = new("Frame", { Position = UDim2.fromOffset(21, 8), Size = UDim2.fromOffset(10, 24), BackgroundColor3 = th.Accent2 }, c); corner(d2, 4)
            text(c, name, 11, th.Text, F.Bold, { Position = UDim2.fromOffset(38, 4), Size = UDim2.new(1, -40, 0, 18) })
            text(c, ThemeDesc[name], 8.5, th.Muted, F.Reg, { Position = UDim2.fromOffset(38, 21), Size = UDim2.new(1, -40, 0, 14) })
            cards[name] = st
            c.Activated:Connect(function()
                applyTheme(name)
                Notify("Тема изменена", name .. " · " .. ThemeDesc[name], 2)
            end)
        end
        local function mark() for n, st in pairs(cards) do tw(st, { Transparency = (n == CurrentTheme) and 0 or 0.8 }, 0.25) end end
        mark(); table.insert(refreshers, mark)
    end)

    local b = tCfg:Section("Interface", "Left")
    b:Slider({ Name = "UI Scale", Min = 70, Max = 130, Step = 5, Default = 100, Suffix = "%", Callback = function(v) userScale = v / 100; layout() end })
    b:Slider({ Name = "Opacity", Min = 40, Max = 100, Step = 5, Default = 100, Suffix = "%", Callback = function(v) Main.BackgroundTransparency = 1 - v / 100 end })
    b:Input({ Name = "Config Name", Icon = "CN", Placeholder = "Введи имя...", Default = "Default", Tip = "Текстовое поле (демо)" })
    b:Toggle({ Name = "Animated Border", Icon = "AB", Desc = "Вращающаяся рамка окна", Default = true, Callback = function(v) MainStroke.Enabled = v end })

    local c = tCfg:Section("Config Slots", "Right")
    local slotNames = { "Slot 1", "Slot 2", "Slot 3" }
    local slot = c:Segment({ Name = "Слот", Options = slotNames, Default = "Slot 1" })
    c:Button({ Name = "Save", Callback = function() Notify("Config", slot.Get() .. " — сохранено (демо)", 2) end })
    c:Button({ Name = "Load", Callback = function() Notify("Config", slot.Get() .. " — загружено (демо)", 2) end })

    local d = tCfg:Section("About", "Right")
    d:Info("Версия", "v" .. VERSION)
    d:Info("Платформа", "Delta · Android")
    d:Info("Тип", "GUI only")
    d:Button({ Name = "Unload UI", Color = C(255, 80, 96), Callback = function()
        Notify("haXLite", "Закрытие...", 1)
        task.delay(0.8, function() if Root then Root:Destroy() end end)
    end })
end

-- ═══════════════════════════════════════════════════════════════
-- ПЛАВАЮЩАЯ КНОПКА + СВОРАЧИВАНИЕ + ГОРЯЧАЯ КЛАВИША
-- ═══════════════════════════════════════════════════════════════
__stage = "orb"
local Orb = new("Frame", { Visible = false, Position = UDim2.fromOffset(24, 90), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Color3.new(1, 1, 1) }, Root)
corner(Orb, UDim.new(0.5, 0)); accentGrad(Orb, 45)
local OrbStroke = Instance.new("UIStroke"); OrbStroke.Thickness = 2; OrbStroke.Color = Color3.new(1, 1, 1); OrbStroke.Transparency = 0.6; OrbStroke.Parent = Orb
text(Orb, "hX", 15, Color3.new(1, 1, 1), F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })

local isOpen = true
local function setOpen(v)
    isOpen = v
    if v then
        Orb.Visible = false
        Main.Visible = true
        Body.Position = UDim2.fromOffset(0, 18)
        tw(Body, { Position = UDim2.fromOffset(0, 0) }, 0.4, Enum.EasingStyle.Back)
    else
        Main.Visible = false
        Orb.Visible = true
        Orb.Size = UDim2.fromOffset(10, 10)
        tw(Orb, { Size = UDim2.fromOffset(46, 46) }, 0.35, Enum.EasingStyle.Back)
    end
end
draggable(Orb, Orb, function() setOpen(true) end)
MinBtn.Activated:Connect(function() setOpen(false) end)
CloseBtn.Activated:Connect(function() Root:Destroy() end)
draggable(Header, Main)

UIS.InputBegan:Connect(function(i, gp)
    if not gp and i.KeyCode == Enum.KeyCode.RightShift then setOpen(not isOpen) end
end)

-- ═══════════════════════════════════════════════════════════════
-- АНИМАЦИИ (только визуал): рамка, радар, FPS/время в футере
-- ═══════════════════════════════════════════════════════════════
local SplashGrad
local acc, frames = 0, 0
local conn
conn = RunService.RenderStepped:Connect(function(dt)
    if not Root.Parent then conn:Disconnect(); return end
    local t = os.clock()
    StrokeGrad.Rotation = (t * 45) % 360
    if SplashGrad and SplashGrad.Parent then SplashGrad.Rotation = (t * 180) % 360 end
    if sweepRef and ActiveTab == tRad then sweepRef.Rotation = (t * 120) % 360 end
    acc = acc + dt; frames = frames + 1
    if acc >= 0.5 then
        FpsLbl.Text = string.format("FPS %d  ·  %s", math.floor(frames / acc + 0.5), os.date("%H:%M"))
        acc, frames = 0, 0
    end
end)

-- ═══════════════════════════════════════════════════════════════
-- START
-- ═══════════════════════════════════════════════════════════════
__stage = "start"
selectTab(tAim, true)
for _, t in ipairs(tabs) do t.lbl.TextColor3 = (t == ActiveTab) and Theme.Accent or Theme.Muted end
Main.Visible = false

__stage = "splash"
local Splash = new("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 156), GroupTransparency = 1, ZIndex = 100 }, Root)
bind(Splash, "BackgroundColor3", "Bg"); corner(Splash, 16)
local spSt = stroke(Splash, "Accent", 1.5, 0.1)
SplashGrad = Instance.new("UIGradient"); SplashGrad.Color = ColorSequence.new(Theme.Accent, Theme.Accent2); SplashGrad.Parent = spSt
table.insert(gradients, SplashGrad)
local spLogo = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 18), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Color3.new(1, 1, 1) }, Splash)
corner(spLogo, 13); accentGrad(spLogo, 45)
text(spLogo, "hX", 18, Color3.new(1, 1, 1), F.Bold, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
TweenService:Create(spLogo, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Size = UDim2.fromOffset(52, 52) }):Play()
text(Splash, "haXLite", 16, "Text", F.Bold, { Position = UDim2.fromOffset(0, 74), Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Center })
local spStatus = text(Splash, "Инициализация...", 10, "Muted", F.Med, { Position = UDim2.fromOffset(0, 98), Size = UDim2.new(1, 0, 0, 14), TextXAlignment = Enum.TextXAlignment.Center })
local spBar = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 126), Size = UDim2.fromOffset(220, 5) }, Splash)
bind(spBar, "BackgroundColor3", "Line"); corner(spBar, 3)
local spFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, spBar)
corner(spFill, 3); accentGrad(spFill, 0)

task.spawn(function()
    tw(Splash, { GroupTransparency = 0 }, 0.35)
    local steps = { "Инициализация интерфейса...", "Загрузка тем...", "Сборка вкладок...", "Готово" }
    for i, st in ipairs(steps) do
        spStatus.Text = st
        tw(spFill, { Size = UDim2.fromScale(i / #steps, 1) }, 0.3)
        task.wait(0.4)
    end
    tw(Splash, { GroupTransparency = 1 }, 0.3)
    task.wait(0.32)
    Splash:Destroy()
    setOpen(true)
    animateTab(ActiveTab)
    Notify("haXLite v" .. VERSION, "Интерфейс загружен · GUI only", 3)
end)

__stage = "done"
__lib = {
    Notify = Notify,
    SetTheme = applyTheme,
    Destroy = function() if Root then Root:Destroy() end end,
}

end, function(e) return debug.traceback(tostring(e), 2) end)

if not __ok then
    local msg = "haXLite ERROR [" .. tostring(__stage) .. "]\n" .. tostring(__err)
    warn(msg)
    pcall(function()
        local host
        local okH, h = pcall(function() return gethui and gethui() end)
        if okH and h then host = h else host = game:GetService("CoreGui") end
        local old = host:FindFirstChild("haXLite_error"); if old then old:Destroy() end
        local g = Instance.new("ScreenGui")
        g.Name = "haXLite_error"; g.ResetOnSpawn = false; g.IgnoreGuiInset = true; g.DisplayOrder = 1000
        local l = Instance.new("TextLabel")
        l.AnchorPoint = Vector2.new(0.5, 0.5); l.Position = UDim2.fromScale(0.5, 0.5); l.Size = UDim2.fromScale(0.8, 0.6)
        l.BackgroundColor3 = Color3.fromRGB(40, 8, 12); l.BorderSizePixel = 0
        l.TextColor3 = Color3.fromRGB(255, 200, 205); l.TextSize = 13; l.Font = Enum.Font.Code
        l.TextWrapped = true; l.TextXAlignment = Enum.TextXAlignment.Left; l.TextYAlignment = Enum.TextYAlignment.Top
        l.Text = string.sub(msg, 1, 900); l.Parent = g
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 12); c.Parent = l
        local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 12); p.PaddingTop = UDim.new(0, 12); p.PaddingRight = UDim.new(0, 12); p.Parent = l
        g.Parent = host
    end)
end

return __lib
