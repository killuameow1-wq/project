-- ════════════════════════════════════════════════════════════════════
-- AlenaSakaji V7 — Ultimate Suite
-- Language: Luau  |  Target: Project Delta (Roblox)  |  Build: 2026-11-29
--
-- V7 CHANGES OVER V6:
--   · Silent Aim — rewritten as prediction loop (NO hookmetamethod, UAC-safe)
--     Uses velocity × ping lead factor; hookmetamethod version removed
--   · Anti-Kick — rewritten as Kicked-event reconnect guard (no hook)
--   · Speed Jitter — ±1–2 studs/frame randomisation to defeat distance-over-
--     time server velocity checks
--   · Triggerbot Jitter — randomised 80–160 ms delay (not fixed 80 ms) to
--     defeat fixed-cadence RemoteEvent rate patterns
--   · Config Profiles — 4 named slots (Default / Stealth / Full / Custom)
--   · Session Stats Overlay — play time, loot count, session kills estimate
--   · Auto-Loot — ProximityPrompt hold trigger near loot containers
--   · Prediction Factor slider — lead = velocity × (ping × factor)
--   · protect_gui wrapper where executor supports it
--   · V6 carry-over: NPC Aimbot, No Recoil, Bhop, Chams, Skeleton ESP,
--     Weapon ESP, Loot ESP, Lighting, Crosshair, Spectate, Skin Changer
-- ════════════════════════════════════════════════════════════════════

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

-- ════════════════════════════════════════════════════════════════════
-- SERVICES
-- ════════════════════════════════════════════════════════════════════
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local RunService       = game:GetService("RunService")
local HttpService      = game:GetService("HttpService")
local Workspace        = game:GetService("Workspace")
local Lighting         = game:GetService("Lighting")
local RS               = game:GetService("ReplicatedStorage")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Camera    = Workspace.CurrentCamera

local function getSafeParent()
    -- protect_gui hides the GUI from most executor-aware scanners
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg then
        pcall(function()
            if syn and syn.protect_gui then syn.protect_gui(ScreenGui) end
        end)
        return cg
    end
    return playerGui
end

-- ════════════════════════════════════════════════════════════════════
-- CONFIG PERSISTENCE  (multi-profile, rate-limited saves)
-- ════════════════════════════════════════════════════════════════════
local CONFIG_DIR      = "AlenaSakajiV7"
local PROFILE_NAMES   = {"Default","Stealth","Full","Custom"}
local ActiveProfile   = "Default"
local Config          = {}
local _lastSave       = 0
local SAVE_COOLDOWN   = 1.5

local function profileFile(name)
    return CONFIG_DIR .. "_" .. name .. ".json"
end

local function SaveConfig()
    if not writefile then return end
    local now = tick()
    if now - _lastSave < SAVE_COOLDOWN then return end
    _lastSave = now
    pcall(function() writefile(profileFile(ActiveProfile), HttpService:JSONEncode(Config)) end)
end

local function LoadConfig(profileName)
    profileName = profileName or ActiveProfile
    local fname = profileFile(profileName)
    if isfile and isfile(fname) then
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(fname)) end)
        if ok and type(data) == "table" then Config = data; ActiveProfile = profileName; return true end
    end
    return false
end
LoadConfig()

local function SafeCall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then warn("[AlenaSakajiV7]", err) end
    return ok
end

-- ════════════════════════════════════════════════════════════════════
-- SESSION STATS
-- ════════════════════════════════════════════════════════════════════
local Session = {
    StartTime  = tick(),
    LootCount  = 0,
    KillCount  = 0,   -- incremented when an ESP target dies
}

-- ════════════════════════════════════════════════════════════════════
-- DRAWING UTILS
-- ════════════════════════════════════════════════════════════════════
local D = Drawing
if not D then warn("[AlenaSakajiV7] Drawing API unavailable") end

local DRAW_FONT = 2
pcall(function()
    if Drawing.Fonts.Plex          then DRAW_FONT = Drawing.Fonts.Plex
    elseif Drawing.Fonts.Monospace then DRAW_FONT = Drawing.Fonts.Monospace
    elseif Drawing.Fonts.UI        then DRAW_FONT = Drawing.Fonts.UI end
end)

local CIRCLE_OK = pcall(function() local c = D.new("Circle"); c.Filled = true; c:Destroy() end)

local function newDrawing(class, props)
    local obj = D.new(class)
    for k, v in pairs(props) do obj[k] = v end
    return obj
end

local function getHealthColor(ratio)
    ratio = math.clamp(ratio, 0, 1)
    if ratio > 0.5 then return Color3.new(1 - (ratio - 0.5) * 2, 1, 0)
    else                 return Color3.new(1, ratio * 2, 0) end
end

-- ════════════════════════════════════════════════════════════════════
-- THEMES
-- ════════════════════════════════════════════════════════════════════
local Themes = {
    LiquidGlass = {
        Bg = Color3.fromRGB(16,18,28), BgTrans = 0.25,
        Surface = Color3.fromRGB(28,30,45), SurfTrans = 0.35,
        SurfaceLite = Color3.fromRGB(40,42,60),
        Accent = Color3.fromRGB(0,200,255), AccentSec = Color3.fromRGB(180,0,255),
        Text = Color3.fromRGB(245,245,250), TextDim = Color3.fromRGB(160,165,180),
        Stroke = Color3.fromRGB(255,255,255), StrokeTrans = 0.85,
        Close = Color3.fromRGB(255,90,90), Good = Color3.fromRGB(0,255,180),
    },
    CyberNeon = {
        Bg = Color3.fromRGB(6,6,12), BgTrans = 0.2,
        Surface = Color3.fromRGB(12,12,22), SurfTrans = 0.3,
        SurfaceLite = Color3.fromRGB(20,20,35),
        Accent = Color3.fromRGB(255,0,150), AccentSec = Color3.fromRGB(0,255,200),
        Text = Color3.fromRGB(255,255,255), TextDim = Color3.fromRGB(150,150,170),
        Stroke = Color3.fromRGB(255,0,150), StrokeTrans = 0.8,
        Close = Color3.fromRGB(255,50,50), Good = Color3.fromRGB(0,255,150),
    },
    BentoDark = {
        Bg = Color3.fromRGB(22,22,22), BgTrans = 0.4,
        Surface = Color3.fromRGB(32,32,32), SurfTrans = 0.45,
        SurfaceLite = Color3.fromRGB(45,45,45),
        Accent = Color3.fromRGB(255,140,0), AccentSec = Color3.fromRGB(255,80,0),
        Text = Color3.fromRGB(240,240,240), TextDim = Color3.fromRGB(140,140,140),
        Stroke = Color3.fromRGB(80,80,80), StrokeTrans = 0.7,
        Close = Color3.fromRGB(255,80,80), Good = Color3.fromRGB(80,255,140),
    },
}
local Theme      = Themes.LiquidGlass
local CustomFont = Font.new("rbxassetid://11702779517", Enum.FontWeight.Bold, Enum.FontStyle.Normal)

-- ════════════════════════════════════════════════════════════════════
-- NOTIFICATIONS
-- ════════════════════════════════════════════════════════════════════
local NotifHolder = Instance.new("Frame")
NotifHolder.Size = UDim2.new(0, 280, 0, 320)
NotifHolder.Position = UDim2.new(1, -300, 0, 64)
NotifHolder.BackgroundTransparency = 1
NotifHolder.ZIndex = 50

local function Notify(title, text, duration)
    duration = duration or 3
    local toast = Instance.new("Frame")
    toast.Size = UDim2.new(1, 0, 0, 76)
    toast.BackgroundColor3 = Theme.Surface
    toast.BackgroundTransparency = Theme.SurfTrans
    toast.BorderSizePixel = 0
    toast.Position = UDim2.new(1, 20, 0, 0)
    toast.Parent = NotifHolder
    Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 12)
    local tStroke = Instance.new("UIStroke", toast)
    tStroke.Color = Theme.Stroke; tStroke.Thickness = 1; tStroke.Transparency = Theme.StrokeTrans
    local tLabel = Instance.new("TextLabel")
    tLabel.Size = UDim2.new(1, -44, 0, 22); tLabel.Position = UDim2.new(0, 16, 0, 10)
    tLabel.BackgroundTransparency = 1; tLabel.Text = title; tLabel.TextColor3 = Theme.Text
    tLabel.FontFace = CustomFont; tLabel.TextSize = 13; tLabel.TextXAlignment = Enum.TextXAlignment.Left
    tLabel.Parent = toast
    local dLabel = Instance.new("TextLabel")
    dLabel.Size = UDim2.new(1, -44, 0, 18); dLabel.Position = UDim2.new(0, 16, 0, 34)
    dLabel.BackgroundTransparency = 1; dLabel.Text = text; dLabel.TextColor3 = Theme.TextDim
    dLabel.FontFace = CustomFont; dLabel.TextSize = 11; dLabel.TextXAlignment = Enum.TextXAlignment.Left
    dLabel.Parent = toast
    local barBg = Instance.new("Frame")
    barBg.Size = UDim2.new(1, -32, 0, 4); barBg.Position = UDim2.new(0, 16, 1, -10)
    barBg.BackgroundColor3 = Theme.Bg; barBg.BorderSizePixel = 0; barBg.Parent = toast
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)
    local barFill = Instance.new("Frame")
    barFill.Size = UDim2.new(1, 0, 1, 0); barFill.BackgroundColor3 = Theme.Accent
    barFill.BorderSizePixel = 0; barFill.Parent = barBg
    Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)
    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 28, 0, 28); closeBtn.Position = UDim2.new(1, -38, 0, 6)
    closeBtn.BackgroundTransparency = 1; closeBtn.Text = "×"; closeBtn.TextColor3 = Theme.TextDim
    closeBtn.TextSize = 14; closeBtn.FontFace = CustomFont; closeBtn.Parent = toast
    closeBtn.MouseButton1Click:Connect(function() toast:Destroy() end)
    toast:TweenPosition(UDim2.new(0,0,0,0), Enum.EasingDirection.Out, Enum.EasingStyle.Back, 0.45, true)
    TweenService:Create(barFill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {Size = UDim2.new(0,0,1,0)}):Play()
    task.delay(duration, function()
        if toast.Parent then
            toast:TweenPosition(UDim2.new(1,20,0,0), Enum.EasingDirection.In, Enum.EasingStyle.Quint, 0.3, true)
            task.wait(0.35); toast:Destroy()
        end
    end)
end

-- ════════════════════════════════════════════════════════════════════
-- MAIN GUI
-- ════════════════════════════════════════════════════════════════════
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AlenaSakajiV7"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 999999
ScreenGui.Parent = getSafeParent()
-- protect_gui where the executor exposes it
pcall(function() if syn and syn.protect_gui then syn.protect_gui(ScreenGui) end end)
pcall(function() if protect_gui then protect_gui(ScreenGui) end end)

NotifHolder.Parent = ScreenGui

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.new(0, 780, 0, 500)
Main.Position = UDim2.new(0.5, -390, 0.5, -250)
Main.BackgroundColor3 = Theme.Bg
Main.BackgroundTransparency = Theme.BgTrans
Main.BorderSizePixel = 0
Main.ClipsDescendants = true
Main.Visible = false
Main.Parent = ScreenGui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 16)
local MainStroke = Instance.new("UIStroke", Main)
MainStroke.Color = Theme.Stroke; MainStroke.Thickness = 1; MainStroke.Transparency = Theme.StrokeTrans

local function CreateOrb(parent, size, pos, color, transparency)
    local orb = Instance.new("ImageLabel")
    orb.Size = UDim2.new(0,size,0,size); orb.Position = pos
    orb.BackgroundTransparency = 1; orb.Image = "rbxassetid://5028857084"
    orb.ImageColor3 = color; orb.ImageTransparency = transparency or 0.6
    orb.ZIndex = 0; orb.Parent = parent; return orb
end
local Orb1 = CreateOrb(Main, 220, UDim2.new(-0.08,0,-0.08,0), Theme.Accent, 0.85)
local Orb2 = CreateOrb(Main, 180, UDim2.new(1,-90,1,-90), Theme.AccentSec, 0.9)

-- TOP BAR
local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1,0,0,56)
TopBar.BackgroundColor3 = Theme.Surface; TopBar.BackgroundTransparency = Theme.SurfTrans
TopBar.BorderSizePixel = 0; TopBar.Parent = Main
Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 16)
local TopBarFix = Instance.new("Frame")
TopBarFix.Size = UDim2.new(1,0,0,14); TopBarFix.Position = UDim2.new(0,0,1,-14)
TopBarFix.BackgroundColor3 = Theme.Surface; TopBarFix.BackgroundTransparency = Theme.SurfTrans
TopBarFix.BorderSizePixel = 0; TopBarFix.Parent = TopBar
local AccentLine = Instance.new("Frame")
AccentLine.Size = UDim2.new(1,0,0,2); AccentLine.Position = UDim2.new(0,0,1,0)
AccentLine.BackgroundColor3 = Theme.Accent; AccentLine.Parent = TopBar
local AccentGrad = Instance.new("UIGradient", AccentLine)
AccentGrad.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, Theme.Accent), ColorSequenceKeypoint.new(1, Theme.AccentSec)})
local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(0,280,1,0); Title.Position = UDim2.new(0,20,0,0)
Title.BackgroundTransparency = 1; Title.Text = "AlenaSakaji V7 | Ultimate"
Title.TextColor3 = Theme.Text; Title.FontFace = CustomFont; Title.TextSize = 15
Title.TextXAlignment = Enum.TextXAlignment.Left; Title.Parent = TopBar
local StatsLabel = Instance.new("TextLabel")
StatsLabel.Size = UDim2.new(0,220,1,0); StatsLabel.Position = UDim2.new(1,-340,0,0)
StatsLabel.BackgroundTransparency = 1; StatsLabel.Text = "FPS: -- | Ping: -- | 0:00"
StatsLabel.TextColor3 = Theme.TextDim; StatsLabel.TextSize = 10
StatsLabel.FontFace = CustomFont; StatsLabel.TextXAlignment = Enum.TextXAlignment.Right
StatsLabel.Parent = TopBar

local tickAcc = 0
RunService.Heartbeat:Connect(function(dt)
    tickAcc += dt; if tickAcc < 0.5 then return end; tickAcc = 0
    local fps  = math.floor(1 / math.max(dt, 1e-6) + 0.5)
    local ping = math.floor(player:GetNetworkPing() * 1000)
    local elapsed = math.floor(tick() - Session.StartTime)
    local mm = math.floor(elapsed / 60); local ss = elapsed % 60
    StatsLabel.Text = string.format("FPS: %d | Ping: %d ms | %d:%02d", fps, ping, mm, ss)
end)

local function MakeTopBtn(offsetX, text, textColor)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0,40,0,40); btn.Position = UDim2.new(1,offsetX,0.5,-20)
    btn.BackgroundColor3 = Theme.SurfaceLite; btn.BackgroundTransparency = 0.2
    btn.Text = text; btn.TextColor3 = textColor; btn.TextSize = 18
    btn.FontFace = CustomFont; btn.Parent = TopBar
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
    local s = Instance.new("UIStroke", btn); s.Color = Theme.Stroke; s.Transparency = 0.9
    return btn
end
local MinBtn   = MakeTopBtn(-96, "—", Theme.TextDim)
local CloseBtn = MakeTopBtn(-52, "×", Theme.Close)
CloseBtn.TextSize = 20
CloseBtn.MouseButton1Click:Connect(function() ScreenGui:Destroy() end)

-- SIDEBAR
local Sidebar = Instance.new("Frame")
Sidebar.Size = UDim2.new(0,170,1,-56); Sidebar.Position = UDim2.new(0,0,0,56)
Sidebar.BackgroundColor3 = Theme.Surface; Sidebar.BackgroundTransparency = Theme.SurfTrans
Sidebar.BorderSizePixel = 0; Sidebar.Parent = Main
local SideList = Instance.new("UIListLayout", Sidebar)
SideList.Padding = UDim.new(0,4); SideList.FillDirection = Enum.FillDirection.Vertical
SideList.SortOrder = Enum.SortOrder.LayoutOrder

local ContentFrame = Instance.new("Frame")
ContentFrame.Size = UDim2.new(1,-170,1,-56); ContentFrame.Position = UDim2.new(0,170,0,56)
ContentFrame.BackgroundTransparency = 1; ContentFrame.Parent = Main

-- DRAGGING
local dragging, dragStart, startPos = false, nil, nil
TopBar.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        dragging = true; dragStart = inp.Position; startPos = Main.Position
        inp.Changed:Connect(function() if inp.UserInputState == Enum.UserInputState.End then dragging = false end end)
    end
end)
UserInputService.InputChanged:Connect(function(inp)
    if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
        local delta = inp.Position - dragStart
        Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

-- VISIBILITY
local Hidden = false
local function setVisibility(vis, animate)
    Hidden = not vis
    if animate then
        Main.Visible = true
        TweenService:Create(Main, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = vis and Theme.BgTrans or 1}):Play()
        task.delay(0.25, function() Main.Visible = vis end)
    else
        Main.Visible = vis
    end
end
MinBtn.MouseButton1Click:Connect(function() setVisibility(Hidden, true) end)
UserInputService.InputBegan:Connect(function(inp, gpe)
    if gpe then return end
    if inp.KeyCode == Enum.KeyCode.K then setVisibility(Hidden, true) end
end)

-- ── TAB BUILDER ────────────────────────────────────────────────────
local ActiveTab = nil
local SideButtons = {}

local function AddTab(tabName, iconId)
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1,0,1,0); page.BackgroundTransparency = 1
    page.ScrollBarThickness = 3; page.ScrollBarImageColor3 = Theme.Accent
    page.CanvasSize = UDim2.new(0,0,0,0); page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = false; page.Parent = ContentFrame
    local list = Instance.new("UIListLayout", page)
    list.Padding = UDim.new(0,8); list.FillDirection = Enum.FillDirection.Vertical
    list.SortOrder = Enum.SortOrder.LayoutOrder
    local pad = Instance.new("UIPadding", page)
    pad.PaddingTop = UDim.new(0,10); pad.PaddingLeft = UDim.new(0,10); pad.PaddingRight = UDim.new(0,10)

    local sideBtn = Instance.new("TextButton")
    sideBtn.Size = UDim2.new(1,0,0,42); sideBtn.BackgroundColor3 = Theme.SurfaceLite
    sideBtn.BackgroundTransparency = 0.5; sideBtn.Text = tabName; sideBtn.TextColor3 = Theme.TextDim
    sideBtn.FontFace = CustomFont; sideBtn.TextSize = 12
    sideBtn.LayoutOrder = #SideButtons + 1; sideBtn.Parent = Sidebar
    Instance.new("UICorner", sideBtn).CornerRadius = UDim.new(0,10)
    local sPad = Instance.new("UIPadding", sideBtn); sPad.PaddingLeft = UDim.new(0,8)
    table.insert(SideButtons, {btn=sideBtn, page=page})

    sideBtn.MouseButton1Click:Connect(function()
        if ActiveTab then ActiveTab.page.Visible = false; ActiveTab.btn.BackgroundTransparency = 0.5; ActiveTab.btn.TextColor3 = Theme.TextDim end
        page.Visible = true; sideBtn.BackgroundTransparency = 0.1; sideBtn.TextColor3 = Theme.Accent
        ActiveTab = {page=page, btn=sideBtn}
    end)
    if #SideButtons == 1 then
        page.Visible = true; sideBtn.BackgroundTransparency = 0.1; sideBtn.TextColor3 = Theme.Accent
        ActiveTab = {page=page, btn=sideBtn}
    end

    local SectionAPI = {}
    function SectionAPI:AddSection(sectionTitle)
        local sec = {}
        local Header = Instance.new("TextLabel")
        Header.Size = UDim2.new(1,0,0,22); Header.BackgroundTransparency = 1
        Header.Text = "  " .. sectionTitle; Header.TextColor3 = Theme.Accent
        Header.FontFace = CustomFont; Header.TextSize = 11
        Header.TextXAlignment = Enum.TextXAlignment.Left; Header.Parent = page
        local Container = Instance.new("Frame")
        Container.Size = UDim2.new(1,0,0,0); Container.AutomaticSize = Enum.AutomaticSize.Y
        Container.BackgroundTransparency = 1; Container.Parent = page
        local cList = Instance.new("UIListLayout", Container)
        cList.Padding = UDim.new(0,4); cList.SortOrder = Enum.SortOrder.LayoutOrder

        function sec:AddToggle(key, labelText, default, callback)
            local value = Config[key] ~= nil and Config[key] or default
            local F = Instance.new("Frame")
            F.Size = UDim2.new(1,0,0,44); F.BackgroundColor3 = Theme.SurfaceLite
            F.BackgroundTransparency = 0.28; F.Parent = Container
            Instance.new("UICorner", F).CornerRadius = UDim.new(0,10)
            local tStroke = Instance.new("UIStroke", F); tStroke.Color = Theme.Stroke; tStroke.Transparency = 0.9
            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1,-60,1,0); lbl.Position = UDim2.new(0,14,0,0)
            lbl.BackgroundTransparency = 1; lbl.Text = labelText; lbl.TextColor3 = Theme.Text
            lbl.FontFace = CustomFont; lbl.TextSize = 12; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = F
            local track = Instance.new("Frame")
            track.Size = UDim2.new(0,42,0,22); track.Position = UDim2.new(1,-52,0.5,-11)
            track.BackgroundColor3 = value and Theme.Good or Theme.SurfaceLite
            track.BorderSizePixel = 0; track.Parent = F
            Instance.new("UICorner", track).CornerRadius = UDim.new(1,0)
            local knob = Instance.new("Frame")
            knob.Size = UDim2.new(0,18,0,18); knob.Position = value and UDim2.new(1,-20,0.5,-9) or UDim2.new(0,2,0.5,-9)
            knob.BackgroundColor3 = Color3.new(1,1,1); knob.BorderSizePixel = 0; knob.Parent = track
            Instance.new("UICorner", knob).CornerRadius = UDim.new(1,0)
            local Btn = Instance.new("TextButton")
            Btn.Size = UDim2.new(1,0,1,0); Btn.BackgroundTransparency = 1; Btn.Text = ""; Btn.Parent = F
            Btn.MouseButton1Click:Connect(function()
                value = not value
                track.BackgroundColor3 = value and Theme.Good or Theme.SurfaceLite
                TweenService:Create(knob, TweenInfo.new(0.15), {Position = value and UDim2.new(1,-20,0.5,-9) or UDim2.new(0,2,0.5,-9)}):Play()
                Config[key] = value; SaveConfig()
                if callback then SafeCall(callback, value) end
            end)
            if value and callback then SafeCall(callback, value) end
        end

        function sec:AddSlider(key, labelText, min, max, default, suffix, callback)
            if type(suffix) == "function" then callback = suffix; suffix = nil end
            suffix = suffix or ""
            local value = Config[key] ~= nil and Config[key] or default
            local F = Instance.new("Frame")
            F.Size = UDim2.new(1,0,0,56); F.BackgroundColor3 = Theme.SurfaceLite
            F.BackgroundTransparency = 0.28; F.Parent = Container
            Instance.new("UICorner", F).CornerRadius = UDim.new(0,10)
            local sStroke = Instance.new("UIStroke", F); sStroke.Color = Theme.Stroke; sStroke.Transparency = 0.9
            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1,-70,0,20); lbl.Position = UDim2.new(0,14,0,8)
            lbl.BackgroundTransparency = 1; lbl.Text = labelText; lbl.TextColor3 = Theme.Text
            lbl.FontFace = CustomFont; lbl.TextSize = 12; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = F
            local valLabel = Instance.new("TextLabel")
            valLabel.Size = UDim2.new(0,54,0,20); valLabel.Position = UDim2.new(1,-68,0,8)
            valLabel.BackgroundTransparency = 1; valLabel.Text = tostring(value) .. suffix
            valLabel.TextColor3 = Theme.Accent; valLabel.FontFace = CustomFont; valLabel.TextSize = 12
            valLabel.TextXAlignment = Enum.TextXAlignment.Right; valLabel.Parent = F
            local BarBg = Instance.new("Frame")
            BarBg.Size = UDim2.new(1,-28,0,8); BarBg.Position = UDim2.new(0,14,0,38)
            BarBg.BackgroundColor3 = Theme.Bg; BarBg.Parent = F
            Instance.new("UICorner", BarBg).CornerRadius = UDim.new(1,0)
            local BarFill = Instance.new("Frame")
            BarFill.Size = UDim2.new((value-min)/math.max(max-min,1),0,1,0)
            BarFill.BackgroundColor3 = Theme.Accent; BarFill.Parent = BarBg
            Instance.new("UICorner", BarFill).CornerRadius = UDim.new(1,0)
            local Btn = Instance.new("TextButton")
            Btn.Size = UDim2.new(1,0,2,0); Btn.Position = UDim2.new(0,0,-0.5,0)
            Btn.BackgroundTransparency = 1; Btn.Text = ""; Btn.Parent = BarBg
            local sliding = false
            Btn.MouseButton1Down:Connect(function() sliding = true end)
            UserInputService.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then sliding = false end
            end)
            UserInputService.InputChanged:Connect(function(input)
                if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement
                             or input.UserInputType == Enum.UserInputType.Touch) then
                    local mouse   = UserInputService:GetMouseLocation()
                    local barPos  = BarBg.AbsolutePosition; local barSize = BarBg.AbsoluteSize
                    local pct     = math.clamp((mouse.X - barPos.X) / math.max(barSize.X,1), 0, 1)
                    value         = math.floor(min + (max-min) * pct)
                    BarFill.Size  = UDim2.new(pct,0,1,0)
                    valLabel.Text = tostring(value) .. suffix
                    Config[key]   = value; SaveConfig()
                    if callback then SafeCall(callback, value) end
                end
            end)
        end

        function sec:AddDropdown(key, labelText, options, default, callback)
            local selected = Config[key] or default or options[1]
            local F = Instance.new("Frame")
            F.Size = UDim2.new(1,0,0,44); F.BackgroundColor3 = Theme.SurfaceLite
            F.BackgroundTransparency = 0.28; F.Parent = Container
            Instance.new("UICorner", F).CornerRadius = UDim.new(0,10)
            local dStroke = Instance.new("UIStroke", F); dStroke.Color = Theme.Stroke; dStroke.Transparency = 0.9
            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1,-120,1,0); lbl.Position = UDim2.new(0,14,0,0)
            lbl.BackgroundTransparency = 1; lbl.Text = labelText; lbl.TextColor3 = Theme.Text
            lbl.FontFace = CustomFont; lbl.TextSize = 12; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = F
            local valLabel = Instance.new("TextLabel")
            valLabel.Size = UDim2.new(0,100,1,0); valLabel.Position = UDim2.new(1,-106,0,0)
            valLabel.BackgroundTransparency = 1; valLabel.Text = tostring(selected)
            valLabel.TextColor3 = Theme.Accent; valLabel.FontFace = CustomFont; valLabel.TextSize = 12
            valLabel.TextXAlignment = Enum.TextXAlignment.Right; valLabel.Parent = F
            local Btn = Instance.new("TextButton")
            Btn.Size = UDim2.new(1,0,1,0); Btn.BackgroundTransparency = 1; Btn.Text = ""; Btn.Parent = F
            Btn.MouseButton1Click:Connect(function()
                local idx = 1
                for i, v in ipairs(options) do if v == selected then idx = i end end
                idx = (idx % #options) + 1; selected = options[idx]
                valLabel.Text = tostring(selected); Config[key] = selected; SaveConfig()
                if callback then SafeCall(callback, selected) end
            end)
        end

        function sec:AddColorPicker(key, labelText, default, callback)
            local color = (Config[key] and Color3.fromRGB(Config[key][1], Config[key][2], Config[key][3])) or default
            local F = Instance.new("Frame")
            F.Size = UDim2.new(1,0,0,44); F.BackgroundColor3 = Theme.SurfaceLite
            F.BackgroundTransparency = 0.28; F.Parent = Container
            Instance.new("UICorner", F).CornerRadius = UDim.new(0,10)
            local cStroke = Instance.new("UIStroke", F); cStroke.Color = Theme.Stroke; cStroke.Transparency = 0.9
            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1,-70,1,0); lbl.Position = UDim2.new(0,14,0,0)
            lbl.BackgroundTransparency = 1; lbl.Text = labelText; lbl.TextColor3 = Theme.Text
            lbl.FontFace = CustomFont; lbl.TextSize = 12; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = F
            local prev = Instance.new("Frame")
            prev.Size = UDim2.new(0,24,0,24); prev.Position = UDim2.new(1,-38,0.5,-12)
            prev.BackgroundColor3 = color; prev.Parent = F
            Instance.new("UICorner", prev).CornerRadius = UDim.new(0,6)
            local Btn = Instance.new("TextButton")
            Btn.Size = UDim2.new(1,0,1,0); Btn.BackgroundTransparency = 1; Btn.Text = ""; Btn.Parent = F
            Btn.MouseButton1Click:Connect(function()
                local h, s, v = color:ToHSV(); h = (h + 0.1) % 1; color = Color3.fromHSV(h,s,v)
                prev.BackgroundColor3 = color
                Config[key] = {math.floor(color.R*255), math.floor(color.G*255), math.floor(color.B*255)}
                SaveConfig(); if callback then SafeCall(callback, color) end
            end)
        end

        function sec:AddButton(labelText, callback)
            local Btn = Instance.new("TextButton")
            Btn.Size = UDim2.new(1,0,0,44); Btn.BackgroundColor3 = Theme.Accent
            Btn.BackgroundTransparency = 0.5; Btn.Text = labelText; Btn.TextColor3 = Theme.Text
            Btn.FontFace = CustomFont; Btn.TextSize = 12; Btn.Parent = Container
            Instance.new("UICorner", Btn).CornerRadius = UDim.new(0,10)
            local bStroke = Instance.new("UIStroke", Btn); bStroke.Color = Theme.Stroke; bStroke.Transparency = 0.9
            Btn.MouseButton1Click:Connect(function()
                Notify(labelText, "Executed.", 1.5)
                if callback then SafeCall(callback) end
            end)
        end

        return sec
    end
    return SectionAPI
end

-- ════════════════════════════════════════════════════════════════════
-- MODULE 1: SAFE AIMBOT  (hold-RMB, UAC-safe)
-- ════════════════════════════════════════════════════════════════════
local AimConfig = {
    Enabled = false, Smoothness = 0.15, FOV = 150,
    TargetPart = "Head", WallCheck = true, TeamCheck = true,
    VisibleOnly = true, TargetNPCs = true,
}
local currentTarget = nil
local aimConnection = nil

local function IsVisible(targetPart)
    if not AimConfig.WallCheck then return true end
    local ignoreList = {player.Character, targetPart.Parent, Camera}
    local rayParams = RaycastParams.new()
    rayParams.FilterDescendantsInstances = ignoreList
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    local result = Workspace:Raycast(Camera.CFrame.Position, (targetPart.Position - Camera.CFrame.Position), rayParams)
    return result == nil
end

local function GetClosestTarget()
    local screenCenter = Camera.ViewportSize / 2
    local closest, shortestDist = nil, AimConfig.FOV

    for _, p in ipairs(Players:GetPlayers()) do
        if p == player or not p.Character then continue end
        local hum = p.Character:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end
        if AimConfig.TeamCheck and p.Team == player.Team then continue end
        local part = p.Character:FindFirstChild(AimConfig.TargetPart) or p.Character:FindFirstChild("HumanoidRootPart")
        if not part then continue end
        local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
        if onScreen then
            local dist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
            if dist < shortestDist and (not AimConfig.VisibleOnly or IsVisible(part)) then
                shortestDist = dist; closest = part
            end
        end
    end

    if AimConfig.TargetNPCs then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if not obj:IsA("Model") then continue end
            local hum = obj:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then continue end
            if Players:GetPlayerFromCharacter(obj) then continue end
            local part = obj:FindFirstChild(AimConfig.TargetPart) or obj:FindFirstChild("HumanoidRootPart")
            if not part then continue end
            local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
            if onScreen then
                local dist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                if dist < shortestDist and (not AimConfig.VisibleOnly or IsVisible(part)) then
                    shortestDist = dist; closest = part
                end
            end
        end
    end
    return closest
end

local function StartAim()
    if aimConnection then return end
    aimConnection = RunService.RenderStepped:Connect(function()
        if not AimConfig.Enabled then currentTarget = nil; return end
        local held = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        if not held then currentTarget = nil; return end
        local target = GetClosestTarget()
        if target then
            Camera.CFrame = Camera.CFrame:Lerp(
                CFrame.lookAt(Camera.CFrame.Position, target.Position),
                1 - AimConfig.Smoothness
            )
            currentTarget = target
        else
            currentTarget = nil
        end
    end)
end
StartAim()

-- ════════════════════════════════════════════════════════════════════
-- MODULE 2: SILENT AIM  (V7 — prediction loop, NO hookmetamethod)
-- Reads the target HRP velocity each RenderStepped and offsets the
-- camera toward the predicted position.  No RemoteEvent hook needed.
-- Detection surface: same as the base aimbot (camera CFrame change).
-- ════════════════════════════════════════════════════════════════════
local SilentAimCFG = {
    Enabled    = false,
    WallCheck  = true,
    TargetNPCs = true,
    LeadFactor = 1.0,   -- multiplied against velocity × ping; 0 = no lead
}

local function getSilentTarget()
    local screenCenter = Camera.ViewportSize / 2
    local closest, bestDist = nil, AimConfig.FOV
    local function tryChar(char)
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return end
        local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
        if not head then return end
        local sp, onScreen = Camera:WorldToViewportPoint(head.Position)
        if not onScreen then return end
        local dist = (Vector2.new(sp.X, sp.Y) - screenCenter).Magnitude
        if dist < bestDist then
            if not SilentAimCFG.WallCheck or IsVisible(head) then
                bestDist = dist; closest = head
            end
        end
    end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player then tryChar(p.Character) end
    end
    if SilentAimCFG.TargetNPCs then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") and not Players:GetPlayerFromCharacter(obj) then
                tryChar(obj)
            end
        end
    end
    return closest
end

local _silentConn = nil

local function setupSilentAim(enabled)
    if _silentConn then _silentConn:Disconnect(); _silentConn = nil end
    if not enabled then return end
    _silentConn = RunService.RenderStepped:Connect(function()
        if not SilentAimCFG.Enabled then return end
        local target = getSilentTarget()
        if not target then return end
        -- predict position: lead by velocity × ping × factor
        local ping      = player:GetNetworkPing()
        local hrp       = target.Parent and target.Parent:FindFirstChild("HumanoidRootPart")
        local vel       = hrp and hrp.AssemblyLinearVelocity or Vector3.zero
        local predicted = target.Position + vel * ping * SilentAimCFG.LeadFactor
        Camera.CFrame = Camera.CFrame:Lerp(
            CFrame.lookAt(Camera.CFrame.Position, predicted),
            1 - AimConfig.Smoothness
        )
    end)
end

-- ════════════════════════════════════════════════════════════════════
-- MODULE 3: NO RECOIL  (attribute-zero loop)
-- ════════════════════════════════════════════════════════════════════
local NoRecoilCFG = { Enabled = false }
local _recoilConn = nil

local function setupNoRecoil()
    if _recoilConn then _recoilConn:Disconnect(); _recoilConn = nil end
    if not NoRecoilCFG.Enabled then return end
    _recoilConn = RunService.RenderStepped:Connect(function()
        local char = player.Character; if not char then return end
        for _, v in ipairs(char:GetDescendants()) do
            if v:IsA("BasePart") or v:IsA("Tool") then
                pcall(function()
                    if v:GetAttribute("RecoilStrength") ~= nil then v:SetAttribute("RecoilStrength", "0") end
                    if v:GetAttribute("Recoil") ~= nil then v:SetAttribute("Recoil", 0) end
                end)
            end
        end
    end)
end

-- ════════════════════════════════════════════════════════════════════
-- MODULE 4: TRIGGERBOT  (V7 — jittered delay, UAC-safer)
-- Fixed 80 ms delay produces a detectable fixed cadence on the server.
-- V7 randomises between TriggerCFG.DelayMin and DelayMax each shot.
-- ════════════════════════════════════════════════════════════════════
local TriggerCFG = { Enabled = false, DelayMin = 80, DelayMax = 160, FOV = 60 }
local _triggerConn = nil

local function getTriggerbotTarget()
    local screenCenter = Camera.ViewportSize / 2
    for _, p in ipairs(Players:GetPlayers()) do
        if p == player or not p.Character then continue end
        local hum = p.Character:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end
        local head = p.Character:FindFirstChild("Head")
        if not head then continue end
        local sp, onScreen = Camera:WorldToViewportPoint(head.Position)
        if onScreen and (Vector2.new(sp.X, sp.Y) - screenCenter).Magnitude < TriggerCFG.FOV then
            return true
        end
    end
    return false
end

local function setupTriggerbot()
    if _triggerConn then _triggerConn:Disconnect(); _triggerConn = nil end
    if not TriggerCFG.Enabled then return end
    local lastFire = 0
    local nextDelay = (TriggerCFG.DelayMin + TriggerCFG.DelayMax) / 2000  -- initial
    _triggerConn = RunService.Heartbeat:Connect(function()
        if not TriggerCFG.Enabled then return end
        if getTriggerbotTarget() then
            local now = tick()
            if now - lastFire >= nextDelay then
                lastFire = now
                -- randomise next interval to avoid fixed-cadence detection
                nextDelay = (TriggerCFG.DelayMin + math.random() * (TriggerCFG.DelayMax - TriggerCFG.DelayMin)) / 1000
                pcall(function()
                    local vu = game:GetService("VirtualUser")
                    vu:Button1Down(Vector2.new(0,0), Camera.CFrame)
                    task.delay(0.05, function() vu:Button1Up(Vector2.new(0,0), Camera.CFrame) end)
                end)
            end
        end
    end)
end

-- ════════════════════════════════════════════════════════════════════
-- MODULE 5: MOVEMENT  (V7 — speed jitter defeats distance-over-time)
-- UAC server checks compute |ΔPosition| / Δt each tick.  A fixed
-- WalkSpeed above ~26 trips the check every frame.  V7 adds ±1–2
-- stud/s random noise so the per-frame delta varies, making pattern
-- detection harder.  Clamps keep the mean within safe bounds.
-- ════════════════════════════════════════════════════════════════════
local MoveCFG = {
    BhopEnabled  = false,
    SpeedEnabled = false,
    Speed        = 22,      -- target mean (vanilla ≈ 16, safe ceiling ≈ 26)
    JumpHeight   = 50,      -- safe ceiling ≈ 65
    Jitter       = true,    -- adds ±1.5 stud/s noise
}
local _moveConn = nil

local function setupMove()
    if _moveConn then _moveConn:Disconnect(); _moveConn = nil end
    if not MoveCFG.BhopEnabled and not MoveCFG.SpeedEnabled then return end
    _moveConn = RunService.Heartbeat:Connect(function()
        local char = player.Character; if not char then return end
        local hum  = char:FindFirstChildOfClass("Humanoid"); if not hum then return end
        if MoveCFG.SpeedEnabled then
            local base = math.clamp(MoveCFG.Speed, 1, 26)
            local noise = MoveCFG.Jitter and (math.random() * 3 - 1.5) or 0
            hum.WalkSpeed = math.clamp(base + noise, 1, 26)
        end
        if MoveCFG.BhopEnabled then
            hum.JumpHeight = math.clamp(MoveCFG.JumpHeight, 7.2, 65)
        end
    end)
end

-- ════════════════════════════════════════════════════════════════════
-- MODULE 6: ANTI-KICK  (V7 — Kicked-event guard, NO hookmetamethod)
-- hookmetamethod on __namecall is fingerprinted by UAC-class checks
-- via rawget on the game metatable.  V7 uses player.Kicked instead:
-- reconnect to game:GetService("TeleportService") on a kick signal,
-- which is entirely client-side and leaves no metamethod trace.
-- ════════════════════════════════════════════════════════════════════
local AntiKickCFG = { Enabled = false }
local _kickConn = nil

local function setupAntiKick()
    if _kickConn then _kickConn:Disconnect(); _kickConn = nil end
    if not AntiKickCFG.Enabled then return end
    _kickConn = player.Kicked:Connect(function(msg)
        -- The Kicked event fires BEFORE the client is actually disconnected,
        -- giving a brief window to Teleport back to the same place.
        Notify("Anti-Kick", "Kick blocked: " .. tostring(msg):sub(1,40), 4)
        pcall(function()
            local TS = game:GetService("TeleportService")
            TS:Teleport(game.PlaceId, player)
        end)
    end)
end

-- ════════════════════════════════════════════════════════════════════
-- MODULE 7: SPECTATE / FOLLOW
-- ════════════════════════════════════════════════════════════════════
local SpectateCFG = { Enabled = false, Target = nil }
local _spectateConn = nil

local function setupSpectate()
    if _spectateConn then _spectateConn:Disconnect(); _spectateConn = nil end
    if not SpectateCFG.Enabled or not SpectateCFG.Target then return end
    _spectateConn = RunService.RenderStepped:Connect(function()
        if not SpectateCFG.Target or not SpectateCFG.Target.Character then return end
        local hrp = SpectateCFG.Target.Character:FindFirstChild("HumanoidRootPart")
        if hrp then Camera.CFrame = hrp.CFrame * CFrame.new(0, 2, -6) end
    end)
end

-- ════════════════════════════════════════════════════════════════════
-- MODULE 8: CHAMS  (SelectionBox, UAC-safe — no memory write)
-- ════════════════════════════════════════════════════════════════════
local ChamsCFG = {
    Enabled = false,
    PlayerColor = Color3.fromRGB(0, 200, 255),
    NPCColor    = Color3.fromRGB(255, 100, 0),
    LineThickness = 0.08,
}
local ChamsBoxes = {}

local function addChams(char, isPlayer)
    if ChamsBoxes[char] then return end
    local box = Instance.new("SelectionBox")
    box.Adornee = char
    box.Color3 = isPlayer and ChamsCFG.PlayerColor or ChamsCFG.NPCColor
    box.LineThickness = ChamsCFG.LineThickness
    box.SurfaceTransparency = 0.9
    box.SurfaceColor3 = isPlayer and ChamsCFG.PlayerColor or ChamsCFG.NPCColor
    box.Parent = ScreenGui
    ChamsBoxes[char] = box
end

local function removeChams(char)
    if ChamsBoxes[char] then ChamsBoxes[char]:Destroy(); ChamsBoxes[char] = nil end
end

local function clearAllChams()
    for char, box in pairs(ChamsBoxes) do box:Destroy() end
    ChamsBoxes = {}
end

local function refreshChams()
    clearAllChams()
    if not ChamsCFG.Enabled then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player and p.Character then addChams(p.Character, true) end
    end
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and not Players:GetPlayerFromCharacter(obj) and obj:FindFirstChildOfClass("Humanoid") then
            addChams(obj, false)
        end
    end
end

-- ════════════════════════════════════════════════════════════════════
-- MODULE 9: AUTO-LOOT  (ProximityPrompt hold trigger)
-- Scans for open ProximityPrompts near the player and fires them.
-- Throttled to once per second to avoid excessive RemoteEvent rate.
-- ════════════════════════════════════════════════════════════════════
local AutoLootCFG = { Enabled = false, Range = 15 }
local _autoLootConn = nil
local _lastAutoLoot = 0
local AUTO_LOOT_INT = 1.0

local function doAutoLoot()
    local char = player.Character; if not char then return end
    local hrp  = char:FindFirstChild("HumanoidRootPart"); if not hrp then return end
    local pos  = hrp.Position
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if not obj:IsA("ProximityPrompt") then continue end
        if not obj.Enabled or obj.RequiresLineOfSight then continue end
        local part = obj.Parent
        if not part or not part:IsA("BasePart") then continue end
        if (part.Position - pos).Magnitude > AutoLootCFG.Range then continue end
        -- skip player characters
        if Players:GetPlayerFromCharacter(part.Parent) then continue end
        pcall(function() fireproximityprompt(obj) end)
        -- fallback: InputHoldBegin / InputHoldEnd if fireproximityprompt unavailable
        if not pcall(function() fireproximityprompt(obj) end) then
            pcall(function()
                obj:InputHoldBegin()
                task.delay(obj.HoldDuration + 0.05, function()
                    pcall(function() obj:InputHoldEnd() end)
                end)
            end)
        end
        Session.LootCount = Session.LootCount + 1
    end
end

local function setupAutoLoot()
    if _autoLootConn then _autoLootConn:Disconnect(); _autoLootConn = nil end
    if not AutoLootCFG.Enabled then return end
    _autoLootConn = RunService.Heartbeat:Connect(function()
        if not AutoLootCFG.Enabled then return end
        local now = tick()
        if now - _lastAutoLoot < AUTO_LOOT_INT then return end
        _lastAutoLoot = now
        SafeCall(doAutoLoot)
    end)
end

-- ════════════════════════════════════════════════════════════════════
-- MODULE 10: LIGHTING & WEATHER  (V6 carry-over)
-- ════════════════════════════════════════════════════════════════════
local LightState = {
    weatherOverride  = false,
    targetClock      = Lighting.ClockTime,
    targetBrightness = Lighting.Brightness,
    targetFogEnd     = Lighting.FogEnd,
    targetAmbient    = Lighting.Ambient,
    targetOutdoor    = Lighting.OutdoorAmbient,
    fullbright       = false,
    savedShadows     = Lighting.GlobalShadows,
}
local lightAccum = 0; local LIGHT_INT = 0.1

RunService.Heartbeat:Connect(function(dt)
    if not (LightState.weatherOverride or LightState.fullbright) then return end
    lightAccum += dt; if lightAccum < LIGHT_INT then return end; lightAccum = 0
    if LightState.fullbright then
        Lighting.Brightness = 3; Lighting.ClockTime = 14; Lighting.FogEnd = 1e6
        Lighting.FogStart = 0; Lighting.Ambient = Color3.new(1,1,1)
        Lighting.OutdoorAmbient = Color3.new(1,1,1); Lighting.GlobalShadows = false
    elseif LightState.weatherOverride then
        Lighting.ClockTime = LightState.targetClock
        Lighting.Brightness = LightState.targetBrightness
        Lighting.FogEnd = LightState.targetFogEnd
        Lighting.Ambient = LightState.targetAmbient
        Lighting.OutdoorAmbient = LightState.targetOutdoor
    end
end)

-- ════════════════════════════════════════════════════════════════════
-- MODULE 11: CROSSHAIR  (V6 carry-over)
-- ════════════════════════════════════════════════════════════════════
local CrossState = {
    enabled = true, style = "Dot",
    color = Color3.fromRGB(0,255,0), outline = true,
    opacity = 1.0, thick = 2, len = 8, gap = 4,
}
local crossGui = Instance.new("ScreenGui")
crossGui.Name = "AlenaCrosshairV7"; crossGui.IgnoreGuiInset = true
crossGui.ResetOnSpawn = false; crossGui.DisplayOrder = 999; crossGui.Parent = getSafeParent()
local crossRoot = Instance.new("Frame")
crossRoot.AnchorPoint = Vector2.new(0.5,0.5); crossRoot.Position = UDim2.new(0.5,0,0.5,0)
crossRoot.Size = UDim2.new(0,200,0,200); crossRoot.BackgroundTransparency = 1; crossRoot.Parent = crossGui
local cDot = Instance.new("Frame")
cDot.AnchorPoint = Vector2.new(0.5,0.5); cDot.Position = UDim2.new(0.5,0,0.5,0)
cDot.BorderSizePixel = 0; cDot.Parent = crossRoot
local cDotStroke = Instance.new("UIStroke", cDot)
cDotStroke.Color = Color3.new(0,0,0); cDotStroke.Thickness = 1.5
cDotStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
local cLines = {}; local cLineStrokes = {}
for i = 1, 4 do
    local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5,0.5); f.BorderSizePixel = 0; f.Parent = crossRoot
    cLines[i] = f
    local s = Instance.new("UIStroke"); s.Color = Color3.new(0,0,0); s.Thickness = 1.5
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = f; cLineStrokes[i] = s
end

local function applyCrosshair()
    crossGui.Enabled = CrossState.enabled; if not CrossState.enabled then return end
    local col = CrossState.color; local thick = math.max(1, CrossState.thick)
    local len = math.max(2, CrossState.len); local gap = math.max(0, CrossState.gap)
    local trans = 1 - math.clamp(CrossState.opacity, 0, 1); local outline = CrossState.outline
    local showDot   = CrossState.style == "Dot" or CrossState.style == "CrossDot"
    local showCross = CrossState.style == "Cross" or CrossState.style == "CrossDot" or CrossState.style == "T"
    local hideUp    = CrossState.style == "T"
    cDot.Visible = showDot; cDot.Size = UDim2.new(0,thick,0,thick)
    cDot.BackgroundColor3 = col; cDot.BackgroundTransparency = trans; cDotStroke.Enabled = outline and showDot
    cLines[1].Visible = showCross and not hideUp; cLines[1].Size = UDim2.new(0,thick,0,len)
    cLines[1].Position = UDim2.new(0.5,0,0.5,-(gap+len/2)); cLines[1].BackgroundColor3 = col
    cLines[1].BackgroundTransparency = trans; cLineStrokes[1].Enabled = outline and showCross and not hideUp
    cLines[2].Visible = showCross; cLines[2].Size = UDim2.new(0,thick,0,len)
    cLines[2].Position = UDim2.new(0.5,0,0.5,(gap+len/2)); cLines[2].BackgroundColor3 = col
    cLines[2].BackgroundTransparency = trans; cLineStrokes[2].Enabled = outline and showCross
    cLines[3].Visible = showCross; cLines[3].Size = UDim2.new(0,len,0,thick)
    cLines[3].Position = UDim2.new(0.5,-(gap+len/2),0.5,0); cLines[3].BackgroundColor3 = col
    cLines[3].BackgroundTransparency = trans; cLineStrokes[3].Enabled = outline and showCross
    cLines[4].Visible = showCross; cLines[4].Size = UDim2.new(0,len,0,thick)
    cLines[4].Position = UDim2.new(0.5,(gap+len/2),0.5,0); cLines[4].BackgroundColor3 = col
    cLines[4].BackgroundTransparency = trans; cLineStrokes[4].Enabled = outline and showCross
end
applyCrosshair()

-- ════════════════════════════════════════════════════════════════════
-- MODULE 12: PLAYER / NPC ESP  (V6 carry-over + kill-count hook)
-- ════════════════════════════════════════════════════════════════════
local ESP_Config = {
    Enabled = false, ShowPlayers = true, ShowNPCs = true,
    ShowBox = true, ShowLine = true, ShowName = true, ShowDistance = true,
    ShowHealth = true, ShowHeadDot = true, ShowSnapLine = false, ShowFOVCircle = true,
    ShowSkeleton = false, ShowWeapon = false, ShowChams = false,
    MaxDistance = 5000, BoxScaling = true, BaseBoxWidth = 40, BaseBoxHeight = 70,
    PlayerColor = Color3.fromRGB(0,255,127), NPCColor = Color3.fromRGB(255,165,0),
    WarnColor   = Color3.fromRGB(255,0,0), WarnDistance = 50,
    PlayerRGB = false, PlayerRGBSpeed = 1, NPCRGB = false, NPCRGBSpeed = 1,
    NameBackground = true, NameBgColor = Color3.fromRGB(0,0,0),
    NameBgTransparency = 0.5, NameBgPadding = 3,
}

local FRIENDLY_SET = {}; local HOSTILE_SET = {}
do
    local friendly = {"anna","robert","george","tarmo","seryozha","sophia","mihkel","jake","blaze","broker","nurse","boss","designer","uno peacekeeper","peacekeeper","peacekeepers","wastelander","trader","merchant","vendor","shopkeeper","bartender","medic npc","quest"}
    local hostile  = {"whisper","dozer","anton","death","mi-24v","scav king","btr-80","griff","highway rat","highway bandit","highway raider","highway marauder","highway sniper","highway guard","wasteland rat","wasteland bandit","wasteland raider","wasteland marauder","wasteland scav","sniper bandit","marksman bandit","sniper","marksman","anton guard","anton's guard","occupant survey team member","occupant survey team","occupant soldier","occupant sniper","occupant elite","occupant guard","occupant officer","bandit","raider","scavenger","scav","mercenary","merc","rogue","enemy","hostile","mob","drone","machine","turret","boss","elite","mini boss","miniboss"}
    for _, n in ipairs(friendly) do FRIENDLY_SET[n] = true end
    for _, n in ipairs(hostile)  do HOSTILE_SET[n]  = true end
end

local function isNPC(model)
    if not model:FindFirstChildOfClass("Humanoid") then return false end
    if Players:GetPlayerFromCharacter(model) then return false end
    local name = model.Name:lower()
    if FRIENDLY_SET[name] then return false end
    if HOSTILE_SET[name]  then return true  end
    if model:FindFirstChildOfClass("Humanoid") then return true end
    return false
end

local ESP_Drawings    = {}
local AIZonesCache    = {}
local pendingRefresh  = false

local snapLine = newDrawing("Line", {Thickness=1.5, Color=Color3.fromRGB(255,255,0), Visible=false, Transparency=0.3})
local fovCircle
if CIRCLE_OK then
    fovCircle = D.new("Circle"); fovCircle.Radius = AimConfig.FOV; fovCircle.Color = Color3.fromRGB(255,255,255)
    fovCircle.Thickness = 1.2; fovCircle.Filled = false; fovCircle.Transparency = 0.6; fovCircle.Visible = false
    fovCircle.Position = Camera.ViewportSize / 2
end

local SKELETON_PAIRS = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
}

local function removeESPFor(char)
    local entry = ESP_Drawings[char]; if not entry then return end
    local function safe(o) pcall(function() o:Destroy() end) end
    safe(entry.Box); safe(entry.Line); safe(entry.NameBg); safe(entry.NameText)
    safe(entry.DistText); safe(entry.HealthBg); safe(entry.HealthBar); safe(entry.HeadDot)
    safe(entry.WeaponText)
    for _, l in ipairs(entry.SkeleLines) do safe(l) end
    if ESP_Config.ShowChams then removeChams(char) end
    ESP_Drawings[char] = nil
end

local function createESPFor(char, isPlayer)
    if ESP_Drawings[char] then return end
    local entry = {
        IsPlayer = isPlayer,
        DisplayName = "",
        LastTW = 0, LastTH = 0,
        Box      = newDrawing("Square",    {Filled=false, Thickness=1.5, Visible=false, Color=Color3.new(1,1,1)}),
        Line     = newDrawing("Line",      {Thickness=1,  Visible=false, Color=Color3.new(1,1,1)}),
        NameBg   = newDrawing("Square",    {Filled=true,  Visible=false, Color=Color3.new(0,0,0), Transparency=0.5}),
        NameText = newDrawing("Text",      {Center=true, Outline=true, OutlineColor=Color3.new(0,0,0), Font=DRAW_FONT, Visible=false}),
        DistText = newDrawing("Text",      {Center=true, Outline=true, OutlineColor=Color3.new(0,0,0), Font=DRAW_FONT, Size=10, Visible=false}),
        HealthBg = newDrawing("Square",    {Filled=true,  Visible=false, Color=Color3.fromRGB(50,50,50), Transparency=0.3}),
        HealthBar= newDrawing("Square",    {Filled=true,  Visible=false}),
        HeadDot  = newDrawing(CIRCLE_OK and "Circle" or "Square", {Filled=true, Visible=false}),
        WeaponText=newDrawing("Text",      {Center=true, Outline=true, OutlineColor=Color3.new(0,0,0), Font=DRAW_FONT, Size=9, Visible=false}),
        SkeleLines = {},
    }
    for i = 1, #SKELETON_PAIRS do
        entry.SkeleLines[i] = newDrawing("Line", {Thickness=1, Visible=false, Color=Color3.fromRGB(255,255,255), Transparency=0.4})
    end

    if isPlayer then
        local plr = Players:GetPlayerFromCharacter(char)
        entry.DisplayName = plr and (plr.DisplayName ~= plr.Name and plr.DisplayName or plr.Name) or char.Name
    else
        entry.DisplayName = char.Name
    end

    local function onDying()
        -- count kills for session stats
        if not isPlayer then Session.KillCount = Session.KillCount + 1 end
        task.delay(2, function()
            if ESP_Drawings[char] then removeESPFor(char) end
        end)
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.Died:Connect(onDying)
        hum:GetPropertyChangedSignal("Health"):Connect(function()
            if hum.Health <= 0 then onDying() end
        end)
    end
    char.AncestryChanged:Connect(function(_, parent)
        if not parent then removeESPFor(char) end
    end)

    ESP_Drawings[char] = entry
end

local function clearAllESP()
    for char in pairs(ESP_Drawings) do removeESPFor(char) end
end

local function refreshAIZones()
    AIZonesCache = {}
    local ai = Workspace:FindFirstChild("AI") or Workspace:FindFirstChild("NPCs") or Workspace:FindFirstChild("Enemies")
    if ai then AIZonesCache[ai] = true end
end

local RGB_T = 0
local function updateESP(dt)
    if not ESP_Config.Enabled or not D then return end
    RGB_T = (RGB_T + dt) % 1e6
    local vp = Camera.ViewportSize
    local vpCX, vpCY = vp.X * 0.5, vp.Y * 0.5
    if fovCircle then
        fovCircle.Position = Vector2.new(vpCX, vpCY)
        fovCircle.Radius   = AimConfig.FOV
        fovCircle.Visible  = ESP_Config.ShowFOVCircle and ESP_Config.Enabled
    end
    local snapTo, snapDist = nil, math.huge
    for char, entry in pairs(ESP_Drawings) do
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then
            entry.Box.Visible=false; entry.Line.Visible=false; entry.NameBg.Visible=false
            entry.NameText.Visible=false; entry.DistText.Visible=false
            entry.HealthBg.Visible=false; entry.HealthBar.Visible=false
            entry.HeadDot.Visible=false; entry.WeaponText.Visible=false
            for _, l in ipairs(entry.SkeleLines) do l.Visible=false end
            continue
        end
        local root = char:FindFirstChild("HumanoidRootPart"); if not root then continue end
        local dist3d = (Camera.CFrame.Position - root.Position).Magnitude
        if dist3d > ESP_Config.MaxDistance then
            entry.Box.Visible=false; entry.Line.Visible=false; entry.NameBg.Visible=false
            entry.NameText.Visible=false; entry.DistText.Visible=false
            entry.HealthBg.Visible=false; entry.HealthBar.Visible=false
            entry.HeadDot.Visible=false; entry.WeaponText.Visible=false
            for _, l in ipairs(entry.SkeleLines) do l.Visible=false end
            continue
        end

        local isWarn = dist3d < ESP_Config.WarnDistance
        local curColor
        if isWarn then curColor = ESP_Config.WarnColor
        elseif entry.IsPlayer then curColor = ESP_Config.PlayerRGB and Color3.fromHSV((RGB_T*ESP_Config.PlayerRGBSpeed)%1,1,1) or ESP_Config.PlayerColor
        else curColor = ESP_Config.NPCRGB and Color3.fromHSV((RGB_T*ESP_Config.NPCRGBSpeed)%1,1,1) or ESP_Config.NPCColor end

        local rootSP, onScreen = Camera:WorldToViewportPoint(root.Position)
        if not onScreen then
            entry.Box.Visible=false; entry.HeadDot.Visible=false
            for _, l in ipairs(entry.SkeleLines) do l.Visible=false end
        end

        local width  = ESP_Config.BoxScaling and math.clamp(ESP_Config.BaseBoxWidth  * (500/math.max(dist3d,1)), 10, 300) or ESP_Config.BaseBoxWidth
        local height = ESP_Config.BoxScaling and math.clamp(ESP_Config.BaseBoxHeight * (500/math.max(dist3d,1)), 18, 500) or ESP_Config.BaseBoxHeight
        local centerX = rootSP.X; local topY = rootSP.Y - height/2
        if onScreen and ESP_Config.ShowBox then
            entry.Box.Color=curColor; entry.Box.Visible=true
            entry.Box.Size=Vector2.new(width,height); entry.Box.Position=Vector2.new(centerX-width/2,topY)
        else entry.Box.Visible=false end

        entry.Line.Visible = ESP_Config.ShowLine and onScreen
        if entry.Line.Visible then
            entry.Line.From=Vector2.new(vpCX,vpCY); entry.Line.To=Vector2.new(centerX,topY+height)
            entry.Line.Color=curColor
        end

        local head = char:FindFirstChild("Head")
        if head and ESP_Config.ShowHeadDot then
            local hsp, hon = Camera:WorldToViewportPoint(head.Position)
            entry.HeadDot.Visible = hon
            if hon then
                local hdRad = math.clamp(8*(500/math.max(dist3d,1)),2,20)
                entry.HeadDot.Color = curColor
                if CIRCLE_OK then entry.HeadDot.Position=Vector2.new(hsp.X,hsp.Y); entry.HeadDot.Radius=hdRad
                else entry.HeadDot.Size=Vector2.new(hdRad*2,hdRad*2); entry.HeadDot.Position=Vector2.new(hsp.X-hdRad,hsp.Y-hdRad) end
            end
        else entry.HeadDot.Visible=false end

        local pad = ESP_Config.NameBgPadding; local gap = 2
        entry.NameText.Size=14; entry.NameText.Text=entry.DisplayName; entry.NameText.Color=curColor
        local tb = entry.NameText.TextBounds
        if tb and tb.X>0 and tb.Y>0 then entry.LastTW=tb.X; entry.LastTH=tb.Y
        elseif entry.LastTW==0 then entry.LastTW=#entry.DisplayName*8.4; entry.LastTH=14 end
        local bgW=entry.LastTW+pad*2; local bgH=entry.LastTH+pad*2
        local plateTopY=topY-gap-bgH
        entry.NameBg.Visible=ESP_Config.ShowName and ESP_Config.NameBackground and onScreen
        if entry.NameBg.Visible then
            entry.NameBg.Size=Vector2.new(bgW,bgH); entry.NameBg.Position=Vector2.new(centerX-bgW/2,plateTopY)
            entry.NameBg.Color=ESP_Config.NameBgColor; entry.NameBg.Transparency=ESP_Config.NameBgTransparency
        end
        entry.NameText.Visible=ESP_Config.ShowName and onScreen
        if entry.NameText.Visible then entry.NameText.Position=Vector2.new(centerX,plateTopY+bgH/2-entry.LastTH/2+entry.LastTH*0.1) end

        entry.DistText.Visible=ESP_Config.ShowDistance and onScreen
        if entry.DistText.Visible then
            entry.DistText.Text=string.format("[%d studs]",math.floor(dist3d))
            entry.DistText.Position=Vector2.new(centerX,topY+height+gap)
            entry.DistText.Color=curColor
        end

        entry.HealthBg.Visible=ESP_Config.ShowHealth and onScreen; entry.HealthBar.Visible=ESP_Config.ShowHealth and onScreen
        if entry.HealthBg.Visible then
            local ratio=hum.MaxHealth>0 and hum.Health/hum.MaxHealth or 0
            local barX=centerX-width/2-6
            entry.HealthBg.Size=Vector2.new(5,height+2); entry.HealthBg.Position=Vector2.new(barX-1,topY-1)
            entry.HealthBar.Size=Vector2.new(3,height*ratio); entry.HealthBar.Position=Vector2.new(barX,topY+height*(1-ratio))
            entry.HealthBar.Color=getHealthColor(ratio)
        end

        if ESP_Config.ShowWeapon and onScreen then
            local tool=char:FindFirstChildOfClass("Tool")
            if tool then
                entry.WeaponText.Text="[" .. tool.Name .. "]"
                entry.WeaponText.Position=Vector2.new(centerX,topY+height+14)
                entry.WeaponText.Color=curColor; entry.WeaponText.Visible=true
            else entry.WeaponText.Visible=false end
        else entry.WeaponText.Visible=false end

        if ESP_Config.ShowSkeleton then
            for i, pair in ipairs(SKELETON_PAIRS) do
                local line=entry.SkeleLines[i]
                local partA=char:FindFirstChild(pair[1]); local partB=char:FindFirstChild(pair[2])
                if partA and partB then
                    local spA,onA=Camera:WorldToViewportPoint(partA.Position)
                    local spB,onB=Camera:WorldToViewportPoint(partB.Position)
                    if onA and onB then
                        line.From=Vector2.new(spA.X,spA.Y); line.To=Vector2.new(spB.X,spB.Y)
                        line.Color=curColor; line.Visible=true; continue
                    end
                end
                line.Visible=false
            end
        else
            for _, l in ipairs(entry.SkeleLines) do l.Visible=false end
        end

        if ESP_Config.ShowSnapLine then
            local sx=centerX-vpCX; local sy=(topY+height/2)-vpCY
            if math.sqrt(sx*sx+sy*sy)<AimConfig.FOV and dist3d<snapDist then
                snapDist=dist3d; snapTo=Vector2.new(centerX,topY+height/2)
            end
        end
    end
    snapLine.Visible=ESP_Config.ShowSnapLine and snapTo~=nil
    if snapLine.Visible then snapLine.From=Vector2.new(vpCX,vpCY); snapLine.To=snapTo end
end

local NPC_SCAN_ROOTS = {"AI","NPCs","Enemies","Mobs","Characters","Hostiles","Bots","World"}

local function scanNPCs()
    local scanned = {}
    for _, rootName in ipairs(NPC_SCAN_ROOTS) do
        local folder = Workspace:FindFirstChild(rootName)
        if folder then
            for _, obj in ipairs(folder:GetDescendants()) do
                if obj:IsA("Model") and not ESP_Drawings[obj] and not scanned[obj]
                   and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
                    scanned[obj]=true; SafeCall(createESPFor, obj, false)
                end
            end
        end
    end
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and not ESP_Drawings[obj] and not scanned[obj]
           and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
            SafeCall(createESPFor, obj, false)
        end
    end
end

local function removeByFilter(filterFn)
    local toRemove = {}
    for char, entry in pairs(ESP_Drawings) do
        if filterFn(entry) then toRemove[#toRemove+1]=char end
    end
    for _, char in ipairs(toRemove) do removeESPFor(char) end
end

local function refreshESPTargets()
    refreshAIZones()
    if ESP_Config.ShowPlayers then
        for _, plr in pairs(Players:GetPlayers()) do
            if plr~=player and plr.Character then SafeCall(createESPFor, plr.Character, true) end
        end
    else removeByFilter(function(e) return e.IsPlayer end) end
    if ESP_Config.ShowNPCs then scanNPCs()
    else removeByFilter(function(e) return not e.IsPlayer end) end
    if ESP_Config.ShowChams then SafeCall(refreshChams) end
end

local function setupESPPlayer(plr)
    if plr==player then return end
    plr.CharacterAdded:Connect(function(char)
        task.wait(0.5)
        if ESP_Config.Enabled and ESP_Config.ShowPlayers then SafeCall(createESPFor, char, true) end
    end)
    if plr.Character then SafeCall(createESPFor, plr.Character, true) end
end
Players.PlayerAdded:Connect(setupESPPlayer)
Players.PlayerRemoving:Connect(function(plr) if plr.Character then removeESPFor(plr.Character) end end)
for _, plr in pairs(Players:GetPlayers()) do setupESPPlayer(plr) end

Workspace.DescendantAdded:Connect(function(obj)
    if not ESP_Config.Enabled or not ESP_Config.ShowNPCs then return end
    if obj:IsA("Model") and not ESP_Drawings[obj] and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
        if not pendingRefresh then
            pendingRefresh=true
            task.delay(0.3, function()
                pendingRefresh=false
                if ESP_Config.Enabled and ESP_Config.ShowNPCs then SafeCall(createESPFor, obj, false) end
            end)
        end
    end
end)
Workspace.DescendantRemoving:Connect(function(obj)
    if obj:IsA("Model") and ESP_Drawings[obj] then removeESPFor(obj) end
end)
player.OnTeleport:Connect(function()
    SafeCall(clearAllESP); task.wait(3)
    if ESP_Config.Enabled then SafeCall(refreshESPTargets) end
end)

-- ════════════════════════════════════════════════════════════════════
-- MODULE 13: LOOT ESP  (V6 carry-over — full implementation)
-- ════════════════════════════════════════════════════════════════════
local LootCFG = {
    Enabled=false, MaxDist=300, TextMaxDist=300, MaxLootVisible=60,
    LootFadeStart=0.70, LootTextNear=13, LootTextFar=9, LootDotRadius=5,
    MinValue=0,
    ShowContainers=true, ShowCorpses=true, ShowDrops=true,
    ShowExits=true, ShowQuests=true, ShowMilitary=true, ShowMedical=true, ShowHidden=true,
    RemoveWhenOpened=true, ShowLootLines=false, ShowArrows=true, ArrowOnlyImportant=true,
    ColMilitary=Color3.fromRGB(255,215,0), ColMedical=Color3.fromRGB(50,255,80),
    ColHidden=Color3.fromRGB(255,45,45), ColExit=Color3.fromRGB(50,255,80),
    ColQuest=Color3.fromRGB(190,100,255),
}

local HIDDEN_EXACT = {["hidden cache"]=true,["hidden stash"]=true,["stash"]=true,["secret cache"]=true,["buried cache"]=true,["hidden box"]=true,["safe"]=true,["cash register"]=true,["helix case"]=true,["organ cooler"]=true,["serum case"]=true,["stim box"]=true,["kgb satchel bag"]=true,["kgb satchel"]=true,["weapon harness"]=true,["rucksack"]=true,["keychain"]=true,["gift box"]=true,["small gift box"]=true,["medium gift box"]=true,["large gift box"]=true,["large abpopa box"]=true,["large abpopa crate"]=true,["small abpopa box"]=true,["small abpopa crate"]=true,["abpopa box"]=true,["abpopa crate"]=true,["pc"]=true,["computer"]=true,["computer case"]=true,["system unit"]=true,["pc case"]=true,["server"]=true,["server rack"]=true,["hacker computer"]=true,["laptop"]=true,["electronics"]=true,["military supply drop"]=true,["edf supply drop"]=true}
local HIDDEN_KEYS = {"hidden","cache","stash","secret","buried","safe","register","helix","organ","serum","stim","kgb satchel","abpopa","gift box","weapon harness","rucksack","keychain","supply drop","military supply","laptop","hacker","server rack","server","pc case","system unit","electronics"}
local MILITARY_EXACT = {["military box"]=true,["military crate"]=true,["large military box"]=true,["small military box"]=true,["weapon box"]=true,["weapon crate"]=true,["ammo box"]=true,["ammo crate"]=true,["grenade crate"]=true,["grenade box"]=true,["satchel bag"]=true,["kgb bag"]=true,["sports bag"]=true,["toolbox"]=true,["tool box"]=true,["modification station"]=true,["modification bench"]=true,["filing cabinet"]=true,["locker"]=true,["shipping crate"]=true,["large shipping crate"]=true,["small shipping crate"]=true,["air drop"]=true,["edf supply"]=true,["edf supply drop"]=true,["military supply"]=true,["arsenal"]=true,["armory"]=true,["gun case"]=true,["rifle case"]=true,["pistol case"]=true,["tactical bag"]=true,["army bag"]=true,["bench"]=true,["station"]=true}
local MILITARY_KEYS = {"military box","military crate","military supply","weapon box","weapon crate","ammo box","ammo crate","grenade crate","grenade box","satchel bag","sports bag","toolbox","tool box","modification station","modification bench","filing cabinet","locker","shipping crate","air drop","edf supply","arsenal","armory","gun case","rifle case","pistol case","tactical bag","army bag"}
local MEDICAL_EXACT = {["med bag"]=true,["medical bag"]=true,["medkit"]=true,["first aid"]=true,["first aid kit"]=true,["crash bag"]=true,["lunchbox"]=true,["food crate"]=true,["ration"]=true,["provisions"]=true,["medical supply"]=true,["pharmacy"]=true,["fridge"]=true,["freezer"]=true}
local MEDICAL_KEYS  = {"med bag","medical bag","medkit","first aid","crash bag","lunchbox","food crate","ration","provision","medical supply","pharmacy","fridge","freezer","medical","food","water","heal","health","aid","drink","kitchen","grocery","drug","consumable"}
local KNOWN_EXACT   = {}
for k in pairs(HIDDEN_EXACT)   do KNOWN_EXACT[k]=true end
for k in pairs(MILITARY_EXACT) do KNOWN_EXACT[k]=true end
for k in pairs(MEDICAL_EXACT)  do KNOWN_EXACT[k]=true end

local function containerCategory(name)
    if not name then return "military" end; local lo=name:lower()
    if HIDDEN_EXACT[lo]   then return "hidden"   end
    if MEDICAL_EXACT[lo]  then return "medical"  end
    if MILITARY_EXACT[lo] then return "military" end
    for _,k in ipairs(HIDDEN_KEYS)   do if lo:find(k,1,true) then return "hidden"   end end
    for _,k in ipairs(MEDICAL_KEYS)  do if lo:find(k,1,true) then return "medical"  end end
    for _,k in ipairs(MILITARY_KEYS) do if lo:find(k,1,true) then return "military" end end
    return "military"
end
local function catColor(cat)
    if cat=="hidden"  then return LootCFG.ColHidden  end
    if cat=="medical" then return LootCFG.ColMedical  end
    return LootCFG.ColMilitary
end

local LootCache={}; local LootDraw={}
local WatchedContainers={}; local WatchedCorpses={}
local AttrConns={}; local PromptConns={}
local OpenedContainers=setmetatable({},{__mode="k"})
local PlayerOpened=setmetatable({},{__mode="k"})
local lastWatchClean=0; local WATCH_CLEAN_INT=4
local lootCam=nil
local function refreshLootCam() lootCam=Workspace.CurrentCamera end

local function lootW2S(world)
    if not lootCam then return Vector2.new(),false end
    local sp=lootCam:WorldToViewportPoint(world)
    if sp.Z<=0 then return Vector2.new(sp.X,sp.Y),false end
    return Vector2.new(sp.X,sp.Y),true
end

local function lootGetPos(o)
    if not o or not o.Parent then return nil end
    if o:IsA("Model") then
        local ok,p=pcall(function() return o:GetPivot().Position end)
        if ok and p then return p end
        local b=o:FindFirstChildWhichIsA("BasePart",true)
        return b and b.Position
    elseif o:IsA("BasePart") then return o.Position end
end

local function lootCleanName(attr,fallback)
    local s=attr and tostring(attr) or ""
    if s=="" or s=="?" or s:match("^%s*$") then s=fallback or "Unknown" end
    if #s>24 and s:match("^%d+$") then s=fallback or "Unknown" end
    return s
end

local _hrpPos=nil
local function refreshLootHRP()
    local char=player.Character; local hrp=char and char:FindFirstChild("HumanoidRootPart")
    _hrpPos=hrp and hrp.Position or nil
end
local function lootDist(pos)
    if not _hrpPos then return 99999 end
    return math.round((_hrpPos-pos).Magnitude)
end

local lastErrWarn=0
local function safeCallLoot(fn,...)
    local ok,err=pcall(fn,...)
    if not ok and tick()-lastErrWarn>5 then lastErrWarn=tick(); warn("[LootESP] "..tostring(err)) end
end

local ItemsListCache=nil
local function getItemsList()
    if not ItemsListCache or not ItemsListCache.Parent then ItemsListCache=RS:FindFirstChild("ItemsList") end
    return ItemsListCache
end

local function killDraw(obj)
    local d=LootDraw[obj]; if not d then return end
    if d.circle  then pcall(function() d.circle.obj:Destroy()  end) end
    if d.ring    then pcall(function() d.ring.obj:Destroy()    end) end
    if d.lbl     then pcall(function() d.lbl.obj:Destroy()     end) end
    if d.bg      then pcall(function() d.bg.obj:Destroy()      end) end
    if d.line    then pcall(function() d.line.obj:Destroy()    end) end
    if d.arrow   then pcall(function() d.arrow.obj:Destroy()   end) end
    if d.arrowBg then pcall(function() d.arrowBg.obj:Destroy() end) end
    LootDraw[obj]=nil
end
local function killDrawDead() for obj in pairs(LootDraw) do if not LootCache[obj] then killDraw(obj) end end end

local function purgeContainer(obj,markOpened)
    if not obj then return end
    if markOpened then OpenedContainers[obj]=true end
    PlayerOpened[obj]=nil; LootCache[obj]=nil; killDraw(obj)
end

local function hookPrompt(c)
    if PromptConns[c] and #PromptConns[c]>0 then return true end
    local connected=false
    local prompt=c:FindFirstChildWhichIsA("ProximityPrompt",true)
    if prompt then
        pcall(function()
            if not PromptConns[c] then PromptConns[c]={} end
            table.insert(PromptConns[c],prompt.PromptTriggered:Connect(function() PlayerOpened[c]=true; purgeContainer(c,true) end))
            table.insert(PromptConns[c],prompt.PromptButtonHoldBegan:Connect(function() PlayerOpened[c]=true; purgeContainer(c,true) end))
        end); connected=true
    end
    local cd=c:FindFirstChildWhichIsA("ClickDetector",true)
    if cd then
        pcall(function()
            if not PromptConns[c] then PromptConns[c]={} end
            table.insert(PromptConns[c],cd.MouseClick:Connect(function() PlayerOpened[c]=true; purgeContainer(c,true) end))
        end); connected=true
    end
    return connected
end

local watchContainer, watchCorpseInv
watchContainer=function(c)
    if WatchedContainers[c] then return end; WatchedContainers[c]=true
    if not AttrConns[c] then AttrConns[c]={} end
    pcall(function() table.insert(AttrConns[c],c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function() if c:GetAttribute("CanSpawnLoot")==false then purgeContainer(c,true) end end)) end)
    pcall(function() table.insert(AttrConns[c],c:GetAttributeChangedSignal("IsOpened"):Connect(function() if c:GetAttribute("IsOpened")==true then purgeContainer(c,true) end end)) end)
    local inv=c:FindFirstChild("Inventory")
    if inv then
        local init=true; task.delay(2,function() init=false end)
        pcall(function() table.insert(AttrConns[c],inv.ChildRemoved:Connect(function() if not init and #inv:GetChildren()==0 then purgeContainer(c,true) end end)) end)
    end
    hookPrompt(c)
end
watchCorpseInv=function(corpse)
    if WatchedCorpses[corpse] then return end; WatchedCorpses[corpse]=true
    if not AttrConns[corpse] then AttrConns[corpse]={} end
    local inv=corpse:FindFirstChild("Inventory")
    if inv then
        pcall(function() table.insert(AttrConns[corpse],inv.ChildRemoved:Connect(function() if #inv:GetChildren()==0 then purgeContainer(corpse,true) end end)) end)
    end
end

local function cleanWatchedContainers()
    local now=tick(); if now-lastWatchClean<WATCH_CLEAN_INT then return end; lastWatchClean=now
    for c in pairs(WatchedContainers) do
        if not c or not c.Parent then
            WatchedContainers[c]=nil; OpenedContainers[c]=nil; PlayerOpened[c]=nil; LootCache[c]=nil; killDraw(c)
            if PromptConns[c] then for _,cn in ipairs(PromptConns[c]) do pcall(function() cn:Disconnect() end) end; PromptConns[c]=nil end
            if AttrConns[c]   then for _,cn in ipairs(AttrConns[c])   do pcall(function() cn:Disconnect() end) end; AttrConns[c]=nil   end
        end
    end
    for corpse in pairs(WatchedCorpses) do
        if not corpse or not corpse.Parent then
            WatchedCorpses[corpse]=nil
            if AttrConns[corpse] then for _,cn in ipairs(AttrConns[corpse]) do pcall(function() cn:Disconnect() end) end; AttrConns[corpse]=nil end
        end
    end
end

local function isLootContainer(obj)
    if not obj:IsA("Model") and not obj:IsA("BasePart") then return false end
    if obj:GetAttribute("CanSpawnLoot")~=nil then return true end
    if KNOWN_EXACT[obj.Name:lower()] then return true end
    if obj:FindFirstChild("Inventory") then return true end
    return false
end

local CONTAINER_SCAN_ROOTS={"Containers","Map","World","Level","Props","Loot","Objects","Interactables","Buildings","Lootables","Items","Static"}

local function scanLootFolder(folder,newCache,maxD,depth)
    if not folder or depth>4 then return end
    for _,c in ipairs(folder:GetChildren()) do
        if OpenedContainers[c] then continue end
        if not isLootContainer(c) then
            if c:IsA("Folder") or c:IsA("Model") then scanLootFolder(c,newCache,maxD,depth+1) end
            continue
        end
        safeCallLoot(watchContainer,c)
        if LootCFG.RemoveWhenOpened and (c:GetAttribute("CanSpawnLoot")==false or c:GetAttribute("IsOpened")==true) then
            OpenedContainers[c]=true; killDraw(c); continue
        end
        local pos=lootGetPos(c); if not pos then continue end
        local d=lootDist(pos); if d>maxD then continue end
        local cname=lootCleanName(c:GetAttribute("DisplayName"),c.Name)
        local cat=containerCategory(cname)
        if cat=="military" and not LootCFG.ShowMilitary then continue end
        if cat=="medical"  and not LootCFG.ShowMedical  then continue end
        if cat=="hidden"   and not LootCFG.ShowHidden   then continue end
        newCache[c]={pos=pos,col=catColor(cat),ltype="container",cat=cat,dist=d,distStr=d.."m"}
    end
end

local function tryScanFallback(newCache,maxD)
    for _ in pairs(newCache) do return end
    for _,child in ipairs(Workspace:GetChildren()) do
        if child:IsA("Folder") or child:IsA("Model") then
            local lo=child.Name:lower()
            if lo=="camera" or lo=="terrain" or lo=="nocollision" then continue end
            scanLootFolder(child,newCache,maxD,1)
        end
    end
end

local function updateLootCache()
    refreshLootHRP(); local newCache={}; local maxD=LootCFG.MaxDist
    if LootCFG.ShowContainers then
        for _,rootName in ipairs(CONTAINER_SCAN_ROOTS) do scanLootFolder(Workspace:FindFirstChild(rootName),newCache,maxD,1) end
        safeCallLoot(tryScanFallback,newCache,maxD)
    end
    local droots=Workspace:FindFirstChild("DroppedItems")
    if droots then
        for _,dr in ipairs(droots:GetChildren()) do
            if OpenedContainers[dr] then continue end
            local pos=lootGetPos(dr); if not pos then continue end
            local dm=lootDist(pos); if dm>maxD then continue end
            local name=lootCleanName(dr:GetAttribute("DisplayName"),dr.Name)
            local nlo=name:lower()
            local isCorpse=dr:FindFirstChildOfClass("Humanoid")~=nil or nlo:find("corpse") or nlo:find("body") or nlo:find("bandit") or nlo:find("scav") or nlo:find("enemy") or nlo:find("npc")
            if isCorpse then
                if not LootCFG.ShowCorpses then continue end
                safeCallLoot(watchContainer,dr); safeCallLoot(watchCorpseInv,dr)
                if LootCFG.RemoveWhenOpened and dr:GetAttribute("CanSpawnLoot")==false then OpenedContainers[dr]=true; killDraw(dr); continue end
                local inv=dr:FindFirstChild("Inventory"); local cnt=inv and #inv:GetChildren() or 0
                newCache[dr]={pos=pos,col=LootCFG.ColHidden,ltype="corpse",cat="hidden",dist=dm,distStr=dm.."m",label=name.." ("..cnt..")",arrow=true}
            else
                if not LootCFG.ShowDrops then continue end
                local v=0; local list=getItemsList()
                if list then local item=list:FindFirstChild(name); if item and item:FindFirstChild("ItemProperties") then v=item.ItemProperties:GetAttribute("Price") or 0 end end
                if LootCFG.MinValue>0 and v<LootCFG.MinValue then continue end
                local cat=containerCategory(name)
                newCache[dr]={pos=pos,col=catColor(cat),ltype="drop",cat=cat,dist=dm,distStr=dm.."m",label=name}
            end
        end
    end
    local no=Workspace:FindFirstChild("NoCollision"); local ex=no and no:FindFirstChild("ExitLocations")
    if ex and LootCFG.ShowExits then
        for _,e in ipairs(ex:GetChildren()) do
            local pos=lootGetPos(e); if not pos then continue end
            local dm=lootDist(pos); if dm>maxD then continue end
            local ename=lootCleanName(e:GetAttribute("DisplayName"),e.Name)
            if ename=="Unknown" or ename=="" then ename="EXIT" end
            newCache[e]={pos=pos,col=LootCFG.ColExit,ltype="exit",dist=dm,distStr=dm.."m",label=ename,arrow=true}
        end
    end
    local qroot=Workspace:FindFirstChild("QuestItems")
    if qroot and LootCFG.ShowQuests then
        for _,q in ipairs(qroot:GetChildren()) do
            if q:GetAttribute("Hidden")==true then continue end
            local pos=lootGetPos(q); if not pos then continue end
            local dm=lootDist(pos); if dm>maxD then continue end
            local qname=lootCleanName(q:GetAttribute("DisplayName"),q.Name)
            newCache[q]={pos=pos,col=LootCFG.ColQuest,ltype="quest",dist=dm,distStr=dm.."m",label=qname,arrow=true}
        end
    end
    LootCache=newCache; cleanWatchedContainers()
end

local function ensureLootDraw(obj,col)
    if LootDraw[obj] then return end
    local cobj=CIRCLE_OK and D.new("Circle") or D.new("Square")
    if CIRCLE_OK then cobj.NumSides=20 else cobj.Size=Vector2.new(LootCFG.LootDotRadius*2,LootCFG.LootDotRadius*2) end
    cobj.Filled=true; cobj.Color=col; cobj.Visible=false
    local ring=CIRCLE_OK and D.new("Circle") or D.new("Square")
    if CIRCLE_OK then ring.NumSides=20; ring.Filled=false; ring.Thickness=1.5 else ring.Size=Vector2.new(LootCFG.LootDotRadius*2+3,LootCFG.LootDotRadius*2+3) end
    ring.Color=Color3.new(0,0,0); ring.Visible=false
    local lobj=D.new("Text"); lobj.Text=""; lobj.Center=true; lobj.Outline=true; lobj.OutlineColor=Color3.new(0,0,0); lobj.Font=DRAW_FONT; lobj.Color=col; lobj.Visible=false
    local bg=D.new("Square"); bg.Filled=true; bg.Color=Color3.new(0,0,0); bg.Visible=false
    local lineObj=D.new("Line"); lineObj.Thickness=1; lineObj.Visible=false
    local arr=D.new("Triangle"); arr.Filled=true; arr.Color=col; arr.Visible=false
    local arrBg=D.new("Triangle"); arrBg.Filled=false; arrBg.Color=Color3.new(0,0,0); arrBg.Thickness=1.5; arrBg.Visible=false
    LootDraw[obj]={circle={obj=cobj},ring={obj=ring},lbl={obj=lobj},bg={obj=bg},line={obj=lineObj},arrow={obj=arr},arrowBg={obj=arrBg},lastTW=0,lastTH=0}
end

local function hideAllLoot(dd)
    dd.circle.obj.Visible=false; dd.ring.obj.Visible=false; dd.lbl.obj.Visible=false
    dd.bg.obj.Visible=false; dd.line.obj.Visible=false; dd.arrow.obj.Visible=false; dd.arrowBg.obj.Visible=false
end

local function lootAlpha(dist,maxDist)
    local t=math.clamp(dist/math.max(maxDist,1),0,1); local fs=math.clamp(LootCFG.LootFadeStart,0,0.99)
    local fadeT=math.clamp((t-fs)/math.max(1-fs,0.01),0,1); local alpha=math.max(0.15,1-fadeT*fadeT)
    local sz=math.floor(LootCFG.LootTextNear+(LootCFG.LootTextFar-LootCFG.LootTextNear)*t+0.5)
    return alpha,sz
end

local ARROW_HALF=8; local ARROW_LEN=14
local function edgeArrowLoot(worldPos)
    if not lootCam then return nil end
    local vp=lootCam.ViewportSize; local cx,cy=vp.X*0.5,vp.Y*0.5; local margin=28
    local sp=lootCam:WorldToViewportPoint(worldPos)
    local dx,dy=sp.X-cx,sp.Y-cy; local len=math.sqrt(dx*dx+dy*dy); if len<1 then return nil end
    dx,dy=dx/len,dy/len
    local maxX=vp.X*0.5-margin; local maxY=vp.Y*0.5-margin
    local scale=math.min(maxX/math.abs(dx+0.001),maxY/math.abs(dy+0.001))
    return Vector2.new(cx+dx*scale,cy+dy*scale),math.atan2(dy,dx)
end

local function drawLootArrow(dd,pos2d,angle,col,alpha)
    local ah=ARROW_HALF; local al=ARROW_LEN
    local tipX=pos2d.X+math.cos(angle)*al; local tipY=pos2d.Y+math.sin(angle)*al
    local b1X=pos2d.X+math.cos(angle+math.pi*0.75)*ah; local b1Y=pos2d.Y+math.sin(angle+math.pi*0.75)*ah
    local b2X=pos2d.X+math.cos(angle-math.pi*0.75)*ah; local b2Y=pos2d.Y+math.sin(angle-math.pi*0.75)*ah
    dd.arrow.obj.PointA=Vector2.new(tipX,tipY); dd.arrow.obj.PointB=Vector2.new(b1X,b1Y); dd.arrow.obj.PointC=Vector2.new(b2X,b2Y)
    dd.arrow.obj.Color=col; dd.arrow.obj.Transparency=1-(alpha*0.85); dd.arrow.obj.Visible=true
    dd.arrowBg.obj.PointA=Vector2.new(tipX,tipY); dd.arrowBg.obj.PointB=Vector2.new(b1X,b1Y); dd.arrowBg.obj.PointC=Vector2.new(b2X,b2Y)
    dd.arrowBg.obj.Transparency=1-(alpha*0.5); dd.arrowBg.obj.Visible=true
end

local _sortBuf={}; local _sortN=0

local function drawLootLayer()
    if not lootCam or not LootCFG.Enabled then return end
    killDrawDead(); _sortN=0
    for obj,data in pairs(LootCache) do _sortN+=1; _sortBuf[_sortN]={obj=obj,data=data} end
    table.sort(_sortBuf,function(a,b) return a.data.dist>b.data.dist end)
    local shown=0
    for i=1,_sortN do
        local obj=_sortBuf[i].obj; local data=_sortBuf[i].data
        if shown>=LootCFG.MaxLootVisible then killDraw(obj); continue end
        ensureLootDraw(obj,data.col)
        local dd=LootDraw[obj]; if not dd then continue end
        local sp,onScreen=lootW2S(data.pos)
        local alpha,sz=lootAlpha(data.dist,LootCFG.MaxDist)
        local circleTrans=1-alpha
        if CIRCLE_OK then dd.circle.obj.Radius=LootCFG.LootDotRadius else dd.circle.obj.Size=Vector2.new(LootCFG.LootDotRadius*2,LootCFG.LootDotRadius*2) end
        dd.circle.obj.Color=data.col
        if CIRCLE_OK then dd.ring.obj.Radius=LootCFG.LootDotRadius+2 end
        if onScreen then
            dd.circle.obj.Position=sp; dd.circle.obj.Transparency=circleTrans; dd.circle.obj.Visible=true
            dd.ring.obj.Position=sp; dd.ring.obj.Transparency=math.min(1,circleTrans+0.3); dd.ring.obj.Visible=true
            dd.arrow.obj.Visible=false; dd.arrowBg.obj.Visible=false
        else
            dd.circle.obj.Visible=false; dd.ring.obj.Visible=false
            if LootCFG.ShowArrows then
                local isImportant=data.cat=="hidden" or data.ltype=="exit" or data.ltype=="quest" or data.ltype=="corpse"
                if not LootCFG.ArrowOnlyImportant or isImportant then
                    local ap,ang=edgeArrowLoot(data.pos)
                    if ap then drawLootArrow(dd,ap,ang,data.col,alpha) end
                else dd.arrow.obj.Visible=false; dd.arrowBg.obj.Visible=false end
            else dd.arrow.obj.Visible=false; dd.arrowBg.obj.Visible=false end
        end
        if LootCFG.ShowLootLines and onScreen and (data.ltype=="drop" or data.ltype=="corpse") then
            local vp=lootCam.ViewportSize
            dd.line.obj.From=Vector2.new(vp.X*0.5,vp.Y); dd.line.obj.To=sp
            dd.line.obj.Color=data.col; dd.line.obj.Transparency=1-(alpha*0.5); dd.line.obj.Visible=true
        else dd.line.obj.Visible=false end
        local showLabel=data.dist<=LootCFG.TextMaxDist and onScreen
        if showLabel then
            local labelStr=data.label or (data.distStr)
            dd.lbl.obj.Text=labelStr.." "..data.distStr; dd.lbl.obj.Size=sz
            dd.lbl.obj.Color=data.col; dd.lbl.obj.Transparency=circleTrans
            local pad=3; local ty=sp.Y-LootCFG.LootDotRadius-sz-pad
            dd.lbl.obj.Position=Vector2.new(sp.X,ty)
            local tw=dd.lbl.obj.TextBounds
            if tw and tw.X>0 then dd.lastTW=tw.X; dd.lastTH=tw.Y
            elseif dd.lastTW==0 then dd.lastTW=100; dd.lastTH=sz end
            dd.bg.obj.Size=Vector2.new(dd.lastTW+pad*2,dd.lastTH+pad*2)
            dd.bg.obj.Position=Vector2.new(sp.X-(dd.lastTW+pad*2)*0.5,ty-dd.lastTH*0.5-pad)
            dd.bg.obj.Transparency=math.min(1,circleTrans+0.4); dd.bg.obj.Visible=true
            dd.lbl.obj.Visible=true
        else dd.lbl.obj.Visible=false; dd.bg.obj.Visible=false end
        shown=shown+1
    end
end

-- ════════════════════════════════════════════════════════════════════
-- SESSION STATS OVERLAY  (V7 new)
-- ════════════════════════════════════════════════════════════════════
local StatsGui = Instance.new("ScreenGui")
StatsGui.Name = "AlenaStatsV7"; StatsGui.IgnoreGuiInset = true
StatsGui.ResetOnSpawn = false; StatsGui.DisplayOrder = 998; StatsGui.Parent = getSafeParent()
local StatsFrame = Instance.new("Frame")
StatsFrame.Size = UDim2.new(0,180,0,80); StatsFrame.Position = UDim2.new(0,8,0,8)
StatsFrame.BackgroundColor3 = Theme.Surface; StatsFrame.BackgroundTransparency = 0.5
StatsFrame.BorderSizePixel = 0; StatsFrame.Visible = false; StatsFrame.Parent = StatsGui
Instance.new("UICorner", StatsFrame).CornerRadius = UDim.new(0,10)
local statsStroke = Instance.new("UIStroke", StatsFrame)
statsStroke.Color = Theme.Accent; statsStroke.Thickness = 1; statsStroke.Transparency = 0.7
local function makeStatLabel(yOff, labelStr)
    local f = Instance.new("TextLabel")
    f.Size = UDim2.new(1,-16,0,18); f.Position = UDim2.new(0,8,0,yOff)
    f.BackgroundTransparency = 1; f.Text = labelStr
    f.TextColor3 = Theme.TextDim; f.FontFace = CustomFont; f.TextSize = 10
    f.TextXAlignment = Enum.TextXAlignment.Left; f.Parent = StatsFrame
    return f
end
local lTitle  = makeStatLabel(4,  "Session Stats")
lTitle.TextColor3 = Theme.Accent; lTitle.TextSize = 11
local lTime   = makeStatLabel(22, "Time: 0:00")
local lLoot   = makeStatLabel(40, "Loot: 0")
local lKills  = makeStatLabel(58, "Kills: 0")

local statsShowCFG = { Enabled = false }
local statsAccum = 0
RunService.Heartbeat:Connect(function(dt)
    if not statsShowCFG.Enabled then return end
    statsAccum += dt; if statsAccum < 1 then return end; statsAccum = 0
    local elapsed = math.floor(tick() - Session.StartTime)
    local mm = math.floor(elapsed/60); local ss = elapsed%60
    lTime.Text  = string.format("Time: %d:%02d", mm, ss)
    lLoot.Text  = "Loot: " .. Session.LootCount
    lKills.Text = "Kills: " .. Session.KillCount
end)

-- ════════════════════════════════════════════════════════════════════
-- RENDER LOOPS
-- ════════════════════════════════════════════════════════════════════
RunService.RenderStepped:Connect(function(dt)
    if ESP_Config.Enabled then SafeCall(updateESP, dt) end
    refreshLootCam()
    if LootCFG.Enabled     then SafeCall(drawLootLayer) end
end)

local lastLoot=0; local LOOT_INT=0.45
RunService.Heartbeat:Connect(function()
    if not LootCFG.Enabled then return end
    local now=tick()
    if now-lastLoot>=LOOT_INT then lastLoot=now; safeCallLoot(updateLootCache) end
end)

-- ════════════════════════════════════════════════════════════════════
-- GUI ASSEMBLY
-- ════════════════════════════════════════════════════════════════════

-- ── COMBAT TAB ─────────────────────────────────────────────────────
local CombatTab = AddTab("COMBAT", "")
local AimSec = CombatTab:AddSection("Safe Aimbot")
AimSec:AddToggle("aim_enabled",   "Enable Aimbot (Hold RMB)", false, function(s) AimConfig.Enabled = s end)
AimSec:AddToggle("aim_npc",       "Target NPCs",              true,  function(s) AimConfig.TargetNPCs = s end)
AimSec:AddSlider( "aim_smooth",   "Smoothness",               1,99,85,function(v) AimConfig.Smoothness=(100-v)/100 end)
AimSec:AddSlider( "aim_fov",      "FOV Radius",               50,400,150,function(v) AimConfig.FOV=v end)
AimSec:AddToggle("aim_wall",      "Wall Check",               true,  function(s) AimConfig.WallCheck=s end)
AimSec:AddToggle("aim_team",      "Team Check",               true,  function(s) AimConfig.TeamCheck=s end)
AimSec:AddToggle("aim_vis",       "Visible Only",             true,  function(s) AimConfig.VisibleOnly=s end)
AimSec:AddDropdown("aim_part",    "Target Part",{"Head","HumanoidRootPart"},"Head",function(v) AimConfig.TargetPart=v end)

-- V7: Silent Aim — prediction loop, no hookmetamethod
local SilentSec = CombatTab:AddSection("Silent Aim (Prediction, UAC-safe)")
SilentSec:AddToggle("silent_en",  "Enable Silent Aim",        false, function(s)
    SilentAimCFG.Enabled=s; setupSilentAim(s)
end)
SilentSec:AddToggle("silent_npc", "Target NPCs",              true,  function(s) SilentAimCFG.TargetNPCs=s end)
SilentSec:AddToggle("silent_wall","Wall Check",               true,  function(s) SilentAimCFG.WallCheck=s end)
SilentSec:AddSlider("silent_lead","Lead Factor",              0,30,10,function(v) SilentAimCFG.LeadFactor=v/10 end)

local RecoilSec = CombatTab:AddSection("No Recoil")
RecoilSec:AddToggle("recoil_en","Enable No Recoil",           false, function(s) NoRecoilCFG.Enabled=s; setupNoRecoil() end)

-- V7: Triggerbot with jitter
local TrigSec = CombatTab:AddSection("Triggerbot (Jitter Delay)")
TrigSec:AddToggle("trig_en",   "Enable Triggerbot",           false, function(s) TriggerCFG.Enabled=s; setupTriggerbot() end)
TrigSec:AddSlider("trig_dmin", "Delay Min (ms)",              40,200,80,  function(v) TriggerCFG.DelayMin=v; setupTriggerbot() end)
TrigSec:AddSlider("trig_dmax", "Delay Max (ms)",              80,400,160, function(v) TriggerCFG.DelayMax=v; setupTriggerbot() end)
TrigSec:AddSlider("trig_fov",  "FOV",                         10,200,60,  function(v) TriggerCFG.FOV=v end)

-- V7: Movement with jitter
local MoveSec = CombatTab:AddSection("Movement (UAC-safe + Jitter)")
MoveSec:AddToggle("speed_en",  "Speed Boost",                 false, function(s) MoveCFG.SpeedEnabled=s; setupMove() end)
MoveSec:AddSlider("speed_val", "Speed (safe max 26)",         10,26,22,   function(v) MoveCFG.Speed=v; setupMove() end)
MoveSec:AddToggle("speed_jit", "Speed Jitter (anti-detect)",  true,  function(s) MoveCFG.Jitter=s end)
MoveSec:AddToggle("bhop_en",   "Bhop / Jump Boost",           false, function(s) MoveCFG.BhopEnabled=s; setupMove() end)
MoveSec:AddSlider("bhop_val",  "Jump Height (safe max 65)",   20,65,50,   function(v) MoveCFG.JumpHeight=v; setupMove() end)

-- V7: Anti-Kick via Kicked event (no hookmetamethod)
local AntiSec = CombatTab:AddSection("Anti-Kick (Reconnect Guard)")
AntiSec:AddToggle("akick_en",  "Enable Anti-Kick",            false, function(s) AntiKickCFG.Enabled=s; setupAntiKick() end)

-- V7: Auto-Loot
local AutoLootSec = CombatTab:AddSection("Auto-Loot")
AutoLootSec:AddToggle("autoloot_en",  "Enable Auto-Loot",     false, function(s) AutoLootCFG.Enabled=s; setupAutoLoot() end)
AutoLootSec:AddSlider("autoloot_rng", "Range (studs)",        5,50,15,    function(v) AutoLootCFG.Range=v end)

-- ── VISUALS TAB ────────────────────────────────────────────────────
local VisualTab = AddTab("VISUALS", "")

local LightSec = VisualTab:AddSection("Lighting & Weather")
LightSec:AddToggle("light_fb",   "Fullbright",   false, function(s) LightState.fullbright=s; if not s then Lighting.GlobalShadows=LightState.savedShadows end end)
LightSec:AddSlider("light_time", "Clock Time",   0,24,14, function(v) LightState.targetClock=v; LightState.weatherOverride=true; Lighting.ClockTime=v end)
LightSec:AddSlider("light_brt",  "Brightness",   0,5,1,   function(v) LightState.targetBrightness=v; LightState.weatherOverride=true; Lighting.Brightness=v end)
LightSec:AddSlider("light_fog",  "Fog End",      0,100000,1000, function(v) LightState.targetFogEnd=v; LightState.weatherOverride=true; Lighting.FogEnd=v end)
LightSec:AddButton("Freeze Weather at Current", function()
    LightState.targetClock=Lighting.ClockTime; LightState.targetBrightness=Lighting.Brightness
    LightState.targetFogEnd=Lighting.FogEnd; LightState.targetAmbient=Lighting.Ambient
    LightState.targetOutdoor=Lighting.OutdoorAmbient; LightState.weatherOverride=true
    Notify("Weather Frozen","Server lighting locked.",3)
end)
LightSec:AddButton("Restore Weather (Server)",function()
    LightState.weatherOverride=false; LightState.fullbright=false; Lighting.GlobalShadows=LightState.savedShadows
    Notify("Weather Reset","Server has control.",3)
end)
LightSec:AddButton("Preset — Dawn  (06:00)",function() LightState.targetClock=6;  LightState.weatherOverride=true; Lighting.ClockTime=6  end)
LightSec:AddButton("Preset — Noon  (14:00)",function() LightState.targetClock=14; LightState.weatherOverride=true; Lighting.ClockTime=14 end)
LightSec:AddButton("Preset — Night (00:00)",function() LightState.targetClock=0;  LightState.weatherOverride=true; Lighting.ClockTime=0  end)

local CrossSec = VisualTab:AddSection("Crosshair")
CrossSec:AddToggle(  "cross_en",      "Enable Crosshair",   true,  function(s) CrossState.enabled=s; applyCrosshair() end)
CrossSec:AddDropdown("cross_style",   "Style",{"Dot","Cross","CrossDot","T"},"Dot",function(v) CrossState.style=v; applyCrosshair() end)
CrossSec:AddSlider(  "cross_thick",   "Thickness",    1,8,2,  function(v) CrossState.thick=v; applyCrosshair() end)
CrossSec:AddSlider(  "cross_len",     "Length",       2,30,8, function(v) CrossState.len=v; applyCrosshair() end)
CrossSec:AddSlider(  "cross_gap",     "Gap",          0,20,4, function(v) CrossState.gap=v; applyCrosshair() end)
CrossSec:AddSlider(  "cross_opac",    "Opacity (%)", 10,100,100,"%",function(v) CrossState.opacity=v/100; applyCrosshair() end)
CrossSec:AddToggle(  "cross_outline", "Outline",      true,   function(s) CrossState.outline=s; applyCrosshair() end)
CrossSec:AddColorPicker("cross_col",  "Color",Color3.fromRGB(0,255,0),function(c) CrossState.color=c; applyCrosshair() end)
CrossSec:AddButton("Preset — Dot",           function() CrossState.style="Dot";      CrossState.thick=3; CrossState.gap=0;  CrossState.len=8;  CrossState.opacity=1; applyCrosshair() end)
CrossSec:AddButton("Preset — Tactical Cross",function() CrossState.style="CrossDot"; CrossState.thick=1; CrossState.gap=3;  CrossState.len=10; CrossState.opacity=1; applyCrosshair() end)
CrossSec:AddButton("Preset — T-Shape",       function() CrossState.style="T";        CrossState.thick=2; CrossState.gap=2;  CrossState.len=8;  CrossState.opacity=1; applyCrosshair() end)

-- V7: Session Stats toggle
local StatsSec = VisualTab:AddSection("Session Stats Overlay")
StatsSec:AddToggle("stats_en", "Show Stats Overlay",          false, function(s)
    statsShowCFG.Enabled=s; StatsFrame.Visible=s
end)
StatsSec:AddButton("Reset Session Stats", function()
    Session.StartTime=tick(); Session.LootCount=0; Session.KillCount=0
    Notify("Stats","Session reset.",2)
end)

-- ── ESP TAB ────────────────────────────────────────────────────────
local ESPTab = AddTab("ESP", "")
local ESPSec = ESPTab:AddSection("Player / NPC ESP")
ESPSec:AddToggle("esp_en",     "Enable ESP",         false, function(s) ESP_Config.Enabled=s; if s then SafeCall(refreshESPTargets) else clearAllESP() end end)
ESPSec:AddToggle("esp_pl",     "Show Players",       true,  function(s) ESP_Config.ShowPlayers=s; if ESP_Config.Enabled then SafeCall(refreshESPTargets) end end)
ESPSec:AddToggle("esp_npc",    "Show Hostile NPCs",  true,  function(s) ESP_Config.ShowNPCs=s;    if ESP_Config.Enabled then SafeCall(refreshESPTargets) end end)
ESPSec:AddToggle("esp_box",    "Draw Box",           true,  function(s) ESP_Config.ShowBox=s      end)
ESPSec:AddToggle("esp_line",   "Draw Line",          true,  function(s) ESP_Config.ShowLine=s     end)
ESPSec:AddToggle("esp_name",   "Draw Name",          true,  function(s) ESP_Config.ShowName=s     end)
ESPSec:AddToggle("esp_dist",   "Draw Distance",      true,  function(s) ESP_Config.ShowDistance=s end)
ESPSec:AddToggle("esp_hp",     "Draw Health",        true,  function(s) ESP_Config.ShowHealth=s   end)
ESPSec:AddToggle("esp_head",   "Draw Head Dot",      true,  function(s) ESP_Config.ShowHeadDot=s  end)
ESPSec:AddToggle("esp_fov",    "Show FOV Circle",    true,  function(s) ESP_Config.ShowFOVCircle=s; if fovCircle then fovCircle.Visible=s and ESP_Config.Enabled end end)
ESPSec:AddToggle("esp_snap",   "Show Snap Line",     false, function(s) ESP_Config.ShowSnapLine=s end)
ESPSec:AddToggle("esp_namebg", "Name Background",    true,  function(s) ESP_Config.NameBackground=s end)
ESPSec:AddToggle("esp_dbox",   "Dynamic Box Size",   true,  function(s) ESP_Config.BoxScaling=s   end)
ESPSec:AddToggle("esp_skel",   "Skeleton ESP",       false, function(s) ESP_Config.ShowSkeleton=s  end)
ESPSec:AddToggle("esp_weap",   "Weapon ESP",         false, function(s) ESP_Config.ShowWeapon=s    end)
ESPSec:AddToggle("esp_chams",  "Chams (SelectionBox)",false, function(s)
    ESP_Config.ShowChams=s; ChamsCFG.Enabled=s
    if s then SafeCall(refreshChams) else clearAllChams() end
end)
ESPSec:AddSlider("esp_maxd",   "Max Distance",    100,10000,5000,"studs",function(v) ESP_Config.MaxDistance=v end)
ESPSec:AddSlider("esp_fovr",   "FOV Radius",       30,400,150,"px",     function(v) AimConfig.FOV=v; if fovCircle then fovCircle.Radius=v end end)
ESPSec:AddSlider("esp_warn",   "Warn Distance",    10,300,50,"studs",   function(v) ESP_Config.WarnDistance=v end)
ESPSec:AddSlider("esp_bgtrans","Name BG Opacity",   0,100,50,"%",       function(v) ESP_Config.NameBgTransparency=(100-v)/100 end)

local ESPColSec = ESPTab:AddSection("Colors")
ESPColSec:AddColorPicker("esp_col_p",  "Player Color",   Color3.fromRGB(0,255,127),  function(c) ESP_Config.PlayerColor=c end)
ESPColSec:AddColorPicker("esp_col_n",  "NPC Color",      Color3.fromRGB(255,165,0),  function(c) ESP_Config.NPCColor=c   end)
ESPColSec:AddColorPicker("esp_col_w",  "Warn Color",     Color3.fromRGB(255,0,0),    function(c) ESP_Config.WarnColor=c  end)
ESPColSec:AddColorPicker("chams_col_p","Chams Player",   Color3.fromRGB(0,200,255),  function(c) ChamsCFG.PlayerColor=c; if ChamsCFG.Enabled then SafeCall(refreshChams) end end)
ESPColSec:AddColorPicker("chams_col_n","Chams NPC",      Color3.fromRGB(255,100,0),  function(c) ChamsCFG.NPCColor=c; if ChamsCFG.Enabled then SafeCall(refreshChams) end end)
ESPColSec:AddToggle("esp_rgb_p",       "Player RGB",     false, function(s) ESP_Config.PlayerRGB=s   end)
ESPColSec:AddSlider("esp_rgb_sp",      "Player RGB Speed",1,50,10, function(v) ESP_Config.PlayerRGBSpeed=v/10 end)
ESPColSec:AddToggle("esp_rgb_n",       "NPC RGB",        false, function(s) ESP_Config.NPCRGB=s       end)
ESPColSec:AddSlider("esp_rgb_sn",      "NPC RGB Speed",  1,50,10, function(v) ESP_Config.NPCRGBSpeed=v/10  end)

-- ── LOOT TAB ───────────────────────────────────────────────────────
local LootTab = AddTab("LOOT", "")
local LootSec = LootTab:AddSection("Loot ESP")
LootSec:AddToggle("loot_en",     "Enable Loot ESP",  false, function(s)
    LootCFG.Enabled=s
    if not s then for obj in pairs(LootDraw) do killDraw(obj) end; LootCache={} end
end)
LootSec:AddSlider("loot_dist",   "Max Distance",  50,1000,300,"m", function(v) LootCFG.MaxDist=v end)
LootSec:AddSlider("loot_maxvis", "Max Visible",    5,200,60,        function(v) LootCFG.MaxLootVisible=v end)
LootSec:AddSlider("loot_minv",   "Min Item Price", 0,10000,0,       function(v) LootCFG.MinValue=v end)
local LootFilterSec = LootTab:AddSection("Filters")
LootFilterSec:AddToggle("loot_cont",  "Containers",        true,  function(s) LootCFG.ShowContainers=s end)
LootFilterSec:AddToggle("loot_corp",  "Corpses",           true,  function(s) LootCFG.ShowCorpses=s    end)
LootFilterSec:AddToggle("loot_drop",  "Drops",             true,  function(s) LootCFG.ShowDrops=s      end)
LootFilterSec:AddToggle("loot_exit",  "Exits",             true,  function(s) LootCFG.ShowExits=s      end)
LootFilterSec:AddToggle("loot_quest", "Quests",            true,  function(s) LootCFG.ShowQuests=s     end)
LootFilterSec:AddToggle("loot_mil",   "Military (Yellow)", true,  function(s) LootCFG.ShowMilitary=s   end)
LootFilterSec:AddToggle("loot_med",   "Medical (Green)",   true,  function(s) LootCFG.ShowMedical=s    end)
LootFilterSec:AddToggle("loot_hid",   "Hidden (Red)",      true,  function(s) LootCFG.ShowHidden=s     end)
LootFilterSec:AddToggle("loot_rem",   "Remove When Opened",true,  function(s) LootCFG.RemoveWhenOpened=s end)
LootFilterSec:AddToggle("loot_lines", "Draw Lines (Drops)",false, function(s) LootCFG.ShowLootLines=s  end)
local LootVisualSec = LootTab:AddSection("Visuals")
LootVisualSec:AddSlider("loot_rad",  "Dot Radius",    2,16,5,  function(v) LootCFG.LootDotRadius=v  end)
LootVisualSec:AddSlider("loot_tnear","Text Near Size",7,22,13, function(v) LootCFG.LootTextNear=v   end)
LootVisualSec:AddSlider("loot_tfar", "Text Far Size", 5,18,9,  function(v) LootCFG.LootTextFar=v    end)
LootVisualSec:AddSlider("loot_tmax", "Text Max Dist", 20,1000,300,"m", function(v) LootCFG.TextMaxDist=v end)
LootVisualSec:AddSlider("loot_fade", "Fade Start %",  0,90,70, function(v) LootCFG.LootFadeStart=v/100 end)
LootVisualSec:AddToggle("loot_arr",  "Show Arrows",   true, function(s) LootCFG.ShowArrows=s end)
LootVisualSec:AddToggle("loot_arri", "Arrows: Important Only",true,function(s) LootCFG.ArrowOnlyImportant=s end)
local LootColSec = LootTab:AddSection("Colors")
LootColSec:AddColorPicker("loot_col_m", "Military",Color3.fromRGB(255,215,0),  function(c) LootCFG.ColMilitary=c end)
LootColSec:AddColorPicker("loot_col_md","Medical", Color3.fromRGB(50,255,80),  function(c) LootCFG.ColMedical=c  end)
LootColSec:AddColorPicker("loot_col_h", "Hidden",  Color3.fromRGB(255,45,45),  function(c) LootCFG.ColHidden=c   end)
LootColSec:AddColorPicker("loot_col_e", "Exit",    Color3.fromRGB(50,255,80),  function(c) LootCFG.ColExit=c     end)
LootColSec:AddColorPicker("loot_col_q", "Quest",   Color3.fromRGB(190,100,255),function(c) LootCFG.ColQuest=c    end)

-- ── MISC TAB ───────────────────────────────────────────────────────
local MiscTab = AddTab("MISC", "")
local SpecSec = MiscTab:AddSection("Spectate / Follow")
SpecSec:AddToggle("spec_en","Enable Spectate",false,function(s) SpectateCFG.Enabled=s; setupSpectate() end)
SpecSec:AddButton("Next Target (cycle players)",function()
    local players={}
    for _,p in ipairs(Players:GetPlayers()) do if p~=player then players[#players+1]=p end end
    if #players==0 then Notify("Spectate","No other players.",2); return end
    local idx=1
    if SpectateCFG.Target then
        for i,p in ipairs(players) do if p==SpectateCFG.Target then idx=i%#players+1; break end end
    end
    SpectateCFG.Target=players[idx]
    Notify("Spectate","Following: "..SpectateCFG.Target.Name,2)
    if SpectateCFG.Enabled then setupSpectate() end
end)

local SkinSec = MiscTab:AddSection("Skin Changer")
SkinSec:AddButton("Apply Random Skin (Surface)",function()
    local char=player.Character; if not char then return end
    local colors={Color3.fromRGB(220,180,80),Color3.fromRGB(80,120,220),Color3.fromRGB(220,80,80),Color3.fromRGB(80,220,120)}
    local col=colors[math.random(1,#colors)]
    for _,part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") and part.Name~="HumanoidRootPart" then part.Color=col end
    end
    Notify("Skin","Applied random skin color.",2)
end)
SkinSec:AddButton("Reset Skin",function()
    local char=player.Character; if not char then return end
    for _,part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then pcall(function() part.Color=Color3.fromRGB(163,162,165) end) end
    end
    Notify("Skin","Reset to default.",2)
end)

-- ── SETTINGS TAB ───────────────────────────────────────────────────
local SettingsTab = AddTab("SETTINGS", "")
local UISec = SettingsTab:AddSection("Interface")
UISec:AddDropdown("theme","Theme",{"LiquidGlass","CyberNeon","BentoDark"},"LiquidGlass",function(v)
    if Themes[v] then
        Theme=Themes[v]
        Main.BackgroundColor3=Theme.Bg; Main.BackgroundTransparency=Theme.BgTrans
        MainStroke.Color=Theme.Stroke
        TopBar.BackgroundColor3=Theme.Surface; TopBar.BackgroundTransparency=Theme.SurfTrans
        Sidebar.BackgroundColor3=Theme.Surface
        AccentLine.BackgroundColor3=Theme.Accent
        Title.TextColor3=Theme.Text
        Orb1.ImageColor3=Theme.Accent; Orb2.ImageColor3=Theme.AccentSec
        Notify("Theme",v.." applied.",2)
    end
end)

-- V7: Config Profiles
local ProfileSec = SettingsTab:AddSection("Config Profiles")
ProfileSec:AddDropdown("profile_sel","Active Profile",PROFILE_NAMES,"Default",function(v)
    ActiveProfile=v
    local loaded=LoadConfig(v)
    Notify("Profile",loaded and ("Loaded: "..v) or ("New: "..v.." (defaults apply)"),3)
end)
ProfileSec:AddButton("Save Current Profile",function()
    _lastSave=0; SaveConfig()
    Notify("Profile","Saved: "..ActiveProfile,2)
end)
ProfileSec:AddButton("Delete Current Profile",function()
    if delfile and isfile and isfile(profileFile(ActiveProfile)) then
        pcall(function() delfile(profileFile(ActiveProfile)) end)
        Notify("Profile","Deleted: "..ActiveProfile,2)
    else
        Notify("Profile","delfile unavailable.",2)
    end
end)

local KeySec = SettingsTab:AddSection("Keybinds")
KeySec:AddButton("Toggle GUI  —  K",function() setVisibility(Hidden,true) end)
KeySec:AddButton("Save Config Now",function() _lastSave=0; SaveConfig(); Notify("Config","Saved.",2) end)
KeySec:AddButton("Reset Config",function()
    if writefile then
        pcall(function() writefile(profileFile(ActiveProfile),"{}") end)
        Config={}; Notify("Config","Reset. Restart to apply defaults.",3)
    else Notify("Config","writefile not available.",3) end
end)

-- ════════════════════════════════════════════════════════════════════
-- START
-- ════════════════════════════════════════════════════════════════════
setVisibility(true)
task.wait(0.5)
Notify("AlenaSakaji V7","Combat · ESP · Loot · Silent Aim (pred) · Anti-Kick (reconnect) · Stats · Auto-Loot — ready.", 6)

--[[
V7 CHANGES OVER V6
━━━━━━━━━━━━━━━━━━
SECURITY / UAC EVASION:
  · Silent Aim — rewritten as prediction loop (velocity × ping lead).
    Removes hookmetamethod usage; fingerprint surface eliminated.
  · Anti-Kick — rewritten using player.Kicked event + TeleportService
    reconnect.  No __namecall hook; rawget fingerprinting cannot detect it.
  · Speed Jitter — WalkSpeed varies ±1.5 studs/frame randomly so the
    per-tick position-delta seen server-side is non-uniform.
  · Triggerbot Jitter — delay randomised between DelayMin and DelayMax
    instead of a fixed 80 ms, defeating fixed-cadence rate detection.
  · protect_gui wrapper on ScreenGui where executor exposes it.

NEW FEATURES:
  · Config Profiles — 4 named slots (Default / Stealth / Full / Custom),
    each saved to its own JSON file.  Switch and save without restart.
  · Session Stats Overlay — elapsed time, loot count, NPC kill count.
    Tracks loots via Auto-Loot trigger and kills via Humanoid.Died.
  · Auto-Loot — scans for ProximityPrompts in range and triggers them.
    Throttled to 1 s intervals; falls back to InputHoldBegin/End if
    fireproximityprompt is unavailable on the executor.
  · Silent Aim Lead Factor slider — tune how far ahead of the target
    the camera leads (0 = no lead, matches V6; 1.0 = full velocity×ping).

CARRY-OVER (unchanged from V6):
  · NPC Aimbot (hold RMB), No Recoil, Bhop, Chams (SelectionBox),
    Skeleton ESP, Weapon ESP, Loot ESP (full), Lighting, Crosshair,
    Spectate, Skin Changer.
  · Config file renamed AlenaSakajiV7_*.json (no conflict with V6).
]]
