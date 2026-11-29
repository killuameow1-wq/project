-- ══════════════════════════════════════════════════════════════════════
-- ⚡ AlenaSakaji V7 · Project Delta · Mobile Ultimate
-- Language : Luau (Roblox) | Build : 2026-11-29
-- Executor : Delta Mobile (Android/iOS) | Drawing API required
-- ──────────────────────────────────────────────────────────────────────
--  Модули
--   [1]  GUI          — мобильный стеклянный UI, 7 вкладок, анимации
--   [2]  Safe Aim     — Lerp + предсказание AssemblyLinearVelocity
--   [3]  Player ESP   — box, health, name, tracer, skeleton
--   [4]  Bot ESP      — враждебные NPC tier-цвет, боссы ☠
--   [5]  Loot ESP     — авто-исчезновение при открытии
--   [6]  Player Mods  — Speed, Jump, InfJump, NoFog, NoGrass
--   [7]  Mine ESP     — мины / ловушки ⚠
--   [8]  Radar        — 2D мини-карта PointToObjectSpace
--   [9]  Lighting     — Fullbright, пресеты, восстановление
--   [10] Crosshair    — 4 стиля, RGB, outline
--   [11] RGB Engine   — плавный HSV-цикл для игроков, NPC, crosshair
-- ══════════════════════════════════════════════════════════════════════

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

-- ══════════════════════════════════════════════════════════════════════
--  СЕРВИСЫ
-- ══════════════════════════════════════════════════════════════════════
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local HttpService      = game:GetService("HttpService")
local Workspace        = game:GetService("Workspace")
local Lighting         = game:GetService("Lighting")

local lp        = Players.LocalPlayer
local pGui      = lp:WaitForChild("PlayerGui")
local Camera    = Workspace.CurrentCamera

local function safeParent()
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    return (ok and cg) or pGui
end
local function safe(fn, ...) local ok, e = pcall(fn, ...); if not ok then warn("[V7] "..tostring(e)) end end

-- ══════════════════════════════════════════════════════════════════════
--  КОНФИГ
-- ══════════════════════════════════════════════════════════════════════
local CFG_FILE = "AlenaSakajiV7.json"
local CFG = {}
local function SaveCFG() if writefile then pcall(function() writefile(CFG_FILE, HttpService:JSONEncode(CFG)) end) end end
local function LoadCFG() if isfile and isfile(CFG_FILE) then local ok,d=pcall(function() return HttpService:JSONDecode(readfile(CFG_FILE)) end); if ok and type(d)=="table" then CFG=d end end end
LoadCFG()
local function cfgGet(k,def) return CFG[k]~=nil and CFG[k] or def end
local function cfgSet(k,v) CFG[k]=v; SaveCFG() end

-- ══════════════════════════════════════════════════════════════════════
--  DRAWING
-- ══════════════════════════════════════════════════════════════════════
local D = Drawing
local CIRCLE_OK = pcall(function() local c=D.new("Circle"); c.Filled=true; c:Destroy() end)
local DFONT = 2
pcall(function()
    if Drawing.Fonts.Plex then DFONT=Drawing.Fonts.Plex
    elseif Drawing.Fonts.Monospace then DFONT=Drawing.Fonts.Monospace end
end)
local function newDraw(cls,props)
    local o=D.new(cls); for k,v in pairs(props) do o[k]=v end; return o
end
local function newText(sz) local t=D.new("Text"); t.Visible=false; t.Center=true; t.Outline=true; t.OutlineColor=Color3.new(0,0,0); t.Font=DFONT; t.Size=sz or 13; return t end
local function newLine(th,col) local l=D.new("Line"); l.Visible=false; l.Thickness=th or 1; l.Color=col or Color3.new(1,1,1); return l end
local function newSquare(th,filled) local s=D.new("Square"); s.Visible=false; s.Filled=filled or false; s.Thickness=th or 1; return s end
local function hpColor(r) r=math.clamp(r,0,1); return r>.5 and Color3.new(1-(r-.5)*2,1,0) or Color3.new(1,r*2,0) end

-- ══════════════════════════════════════════════════════════════════════
--  RGB ENGINE
-- ══════════════════════════════════════════════════════════════════════
local RGB = {
    playerHue  = 0, playerSpeed = 1, playerOn = false,
    botHue     = 0, botSpeed    = 1, botOn    = false,
    crossHue   = 0, crossSpeed  = 1, crossOn  = false,

    playerColor = Color3.fromRGB(0, 255, 127),
    botColor    = Color3.fromRGB(255, 150, 30),
    crossColor  = Color3.fromRGB(0, 255, 0),
}
local function rgbTick(dt)
    if RGB.playerOn then RGB.playerHue=(RGB.playerHue+RGB.playerSpeed*dt*0.3)%1; RGB.playerColor=Color3.fromHSV(RGB.playerHue,1,1) end
    if RGB.botOn    then RGB.botHue   =(RGB.botHue   +RGB.botSpeed   *dt*0.3)%1; RGB.botColor   =Color3.fromHSV(RGB.botHue,   1,1) end
    if RGB.crossOn  then RGB.crossHue =(RGB.crossHue +RGB.crossSpeed *dt*0.3)%1; RGB.crossColor =Color3.fromHSV(RGB.crossHue, 1,1) end
end

-- ══════════════════════════════════════════════════════════════════════
--  ТЕМЫ
-- ══════════════════════════════════════════════════════════════════════
local Themes = {
    Cyber = {
        Bg       = Color3.fromRGB(8, 10, 20),   BgTr  = 0.12,
        Card     = Color3.fromRGB(16, 18, 32),   CardTr= 0.18,
        CardLite = Color3.fromRGB(26, 28, 46),
        A1       = Color3.fromRGB(0, 220, 255),  A2    = Color3.fromRGB(180, 0, 255),
        Text     = Color3.fromRGB(240, 242, 255), Dim   = Color3.fromRGB(130, 135, 165),
        Close    = Color3.fromRGB(255, 70, 70),   Good  = Color3.fromRGB(0, 255, 180),
        Sep      = Color3.fromRGB(255, 255, 255), SepTr = 0.88,
    },
    Neon = {
        Bg       = Color3.fromRGB(5, 5, 8),      BgTr  = 0.10,
        Card     = Color3.fromRGB(10, 10, 16),   CardTr= 0.15,
        CardLite = Color3.fromRGB(18, 18, 28),
        A1       = Color3.fromRGB(255, 0, 180),  A2    = Color3.fromRGB(0, 255, 200),
        Text     = Color3.fromRGB(255, 255, 255), Dim   = Color3.fromRGB(130, 130, 160),
        Close    = Color3.fromRGB(255, 50, 50),   Good  = Color3.fromRGB(0, 255, 160),
        Sep      = Color3.fromRGB(255, 0, 180),   SepTr = 0.75,
    },
    Ember = {
        Bg       = Color3.fromRGB(14, 8, 4),     BgTr  = 0.14,
        Card     = Color3.fromRGB(24, 14, 8),    CardTr= 0.22,
        CardLite = Color3.fromRGB(38, 22, 12),
        A1       = Color3.fromRGB(255, 130, 0),  A2    = Color3.fromRGB(255, 50, 0),
        Text     = Color3.fromRGB(245, 235, 220), Dim   = Color3.fromRGB(160, 140, 115),
        Close    = Color3.fromRGB(255, 70, 70),   Good  = Color3.fromRGB(80, 255, 140),
        Sep      = Color3.fromRGB(120, 80, 40),   SepTr = 0.65,
    },
}
local T   = Themes.Cyber
local FONT = Font.new("rbxassetid://11702779517", Enum.FontWeight.Bold)

-- ══════════════════════════════════════════════════════════════════════
--  ГЛАВНЫЙ ЭКРАННЫЙ GUI
-- ══════════════════════════════════════════════════════════════════════
local SG = Instance.new("ScreenGui")
SG.Name="AlenaV7"; SG.ResetOnSpawn=false; SG.IgnoreGuiInset=true
SG.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; SG.DisplayOrder=999999; SG.Parent=safeParent()

-- ── УВЕДОМЛЕНИЯ ────────────────────────────────────────────────────
local NH = Instance.new("Frame")
NH.Size=UDim2.new(0,260,0,440); NH.Position=UDim2.new(1,-278,0,56)
NH.BackgroundTransparency=1; NH.ZIndex=200; NH.Parent=SG
local nhLayout=Instance.new("UIListLayout",NH); nhLayout.Padding=UDim.new(0,6)

local function Notify(icon, title, text, dur)
    dur = dur or 3
    local f = Instance.new("Frame")
    f.Size=UDim2.new(1,0,0,70); f.BackgroundColor3=T.Card
    f.BackgroundTransparency=T.CardTr; f.BorderSizePixel=0
    f.Position=UDim2.new(1,10,0,0); f.Parent=NH
    Instance.new("UICorner",f).CornerRadius=UDim.new(0,14)
    local fs=Instance.new("UIStroke",f); fs.Color=T.Sep; fs.Thickness=1; fs.Transparency=T.SepTr

    local leftBar=Instance.new("Frame"); leftBar.Size=UDim2.new(0,3,1,-16)
    leftBar.Position=UDim2.new(0,0,0,8); leftBar.BackgroundColor3=T.A1
    leftBar.BorderSizePixel=0; leftBar.Parent=f
    Instance.new("UICorner",leftBar).CornerRadius=UDim.new(0,2)

    local iconL=Instance.new("TextLabel"); iconL.Size=UDim2.new(0,24,0,24)
    iconL.Position=UDim2.new(0,12,0,8); iconL.BackgroundTransparency=1
    iconL.Text=icon; iconL.TextSize=18; iconL.FontFace=FONT; iconL.Parent=f

    local tL=Instance.new("TextLabel"); tL.Size=UDim2.new(1,-52,0,20)
    tL.Position=UDim2.new(0,42,0,8); tL.BackgroundTransparency=1
    tL.Text=title; tL.TextColor3=T.Text; tL.FontFace=FONT; tL.TextSize=13
    tL.TextXAlignment=Enum.TextXAlignment.Left; tL.Parent=f

    local dL=Instance.new("TextLabel"); dL.Size=UDim2.new(1,-52,0,16)
    dL.Position=UDim2.new(0,42,0,30); dL.BackgroundTransparency=1
    dL.Text=text; dL.TextColor3=T.Dim; dL.FontFace=FONT; dL.TextSize=11
    dL.TextXAlignment=Enum.TextXAlignment.Left; dL.Parent=f

    local timerBar=Instance.new("Frame"); timerBar.Size=UDim2.new(1,-20,0,3)
    timerBar.Position=UDim2.new(0,10,1,-8); timerBar.BackgroundColor3=T.Bg
    timerBar.BorderSizePixel=0; timerBar.Parent=f
    Instance.new("UICorner",timerBar).CornerRadius=UDim.new(1,0)
    local tFill=Instance.new("Frame"); tFill.Size=UDim2.new(1,0,1,0)
    tFill.BackgroundColor3=T.A1; tFill.BorderSizePixel=0; tFill.Parent=timerBar
    Instance.new("UICorner",tFill).CornerRadius=UDim.new(1,0)

    local xB=Instance.new("TextButton"); xB.Size=UDim2.new(0,26,0,26)
    xB.Position=UDim2.new(1,-32,0,6); xB.BackgroundTransparency=1
    xB.Text="×"; xB.TextColor3=T.Dim; xB.TextSize=15; xB.FontFace=FONT; xB.Parent=f
    xB.MouseButton1Click:Connect(function() f:Destroy() end)

    f:TweenPosition(UDim2.new(0,0,0,0),Enum.EasingDirection.Out,Enum.EasingStyle.Back,0.4,true)
    TweenService:Create(tFill,TweenInfo.new(dur,Enum.EasingStyle.Linear),{Size=UDim2.new(0,0,1,0)}):Play()
    task.delay(dur,function()
        if f.Parent then
            f:TweenPosition(UDim2.new(1,10,0,0),Enum.EasingDirection.In,Enum.EasingStyle.Quint,0.3,true)
            task.wait(0.35); f:Destroy()
        end
    end)
end

-- ── ГЛАВНЫЙ ФРЕЙМ (мобильный — 92% ширины, до 520px) ──────────────
local PANEL_W = 420
local PANEL_H = 540

local Main = Instance.new("Frame")
Main.Name="AlenaMain"; Main.Size=UDim2.new(0,PANEL_W,0,PANEL_H)
Main.Position=UDim2.new(0.5,-PANEL_W/2,0.5,-PANEL_H/2)
Main.BackgroundColor3=T.Bg; Main.BackgroundTransparency=T.BgTr
Main.BorderSizePixel=0; Main.ClipsDescendants=true; Main.Visible=false; Main.Parent=SG
Instance.new("UICorner",Main).CornerRadius=UDim.new(0,20)
local mainStroke=Instance.new("UIStroke",Main)
mainStroke.Color=T.Sep; mainStroke.Thickness=1; mainStroke.Transparency=T.SepTr

-- Animated gradient orbs (косметика)
local function mkOrb(parent,sz,pos,col,tr)
    local o=Instance.new("ImageLabel"); o.Size=UDim2.new(0,sz,0,sz); o.Position=pos
    o.BackgroundTransparency=1; o.Image="rbxassetid://5028857084"
    o.ImageColor3=col; o.ImageTransparency=tr or 0.90; o.ZIndex=0; o.Parent=parent; return o
end
local orb1=mkOrb(Main,280,UDim2.new(-0.1,0,-0.1,0),T.A1,0.90)
local orb2=mkOrb(Main,220,UDim2.new(1,-110,1,-110),T.A2,0.92)

-- ── TOP BAR ────────────────────────────────────────────────────────
local TopBar=Instance.new("Frame"); TopBar.Size=UDim2.new(1,0,0,54)
TopBar.BackgroundColor3=T.Card; TopBar.BackgroundTransparency=T.CardTr
TopBar.BorderSizePixel=0; TopBar.Parent=Main
Instance.new("UICorner",TopBar).CornerRadius=UDim.new(0,20)
local tbFix=Instance.new("Frame"); tbFix.Size=UDim2.new(1,0,0,14)
tbFix.Position=UDim2.new(0,0,1,-14); tbFix.BackgroundColor3=T.Card
tbFix.BackgroundTransparency=T.CardTr; tbFix.BorderSizePixel=0; tbFix.Parent=TopBar

-- Gradient accent line
local accLine=Instance.new("Frame"); accLine.Size=UDim2.new(1,0,0,2)
accLine.Position=UDim2.new(0,0,1,0); accLine.BackgroundColor3=T.A1; accLine.BorderSizePixel=0; accLine.Parent=TopBar
local accGrad=Instance.new("UIGradient",accLine)
accGrad.Color=ColorSequence.new{ColorSequenceKeypoint.new(0,T.A1),ColorSequenceKeypoint.new(1,T.A2)}

-- Logo / title
local logoIcon=Instance.new("ImageLabel"); logoIcon.Size=UDim2.new(0,26,0,26)
logoIcon.Position=UDim2.new(0,14,0.5,-13); logoIcon.BackgroundTransparency=1
logoIcon.Image="rbxassetid://6031091004"; logoIcon.ImageColor3=T.A1; logoIcon.Parent=TopBar

local titleLbl=Instance.new("TextLabel"); titleLbl.Size=UDim2.new(0,180,1,0)
titleLbl.Position=UDim2.new(0,46,0,0); titleLbl.BackgroundTransparency=1
titleLbl.Text="AlenaSakaji  V7"; titleLbl.TextColor3=T.Text
titleLbl.FontFace=FONT; titleLbl.TextSize=15; titleLbl.TextXAlignment=Enum.TextXAlignment.Left; titleLbl.Parent=TopBar

-- FPS / Ping HUD (маленький)
local hudLbl=Instance.new("TextLabel"); hudLbl.Size=UDim2.new(0,100,0,20)
hudLbl.Position=UDim2.new(0.5,-50,0.5,-10); hudLbl.BackgroundTransparency=1
hudLbl.Text="FPS -- | -- ms"; hudLbl.TextColor3=T.Dim; hudLbl.FontFace=FONT; hudLbl.TextSize=10
hudLbl.Parent=TopBar
local hudAcc=0
RunService.Heartbeat:Connect(function(dt)
    hudAcc+=dt; if hudAcc<0.5 then return end; hudAcc=0
    hudLbl.Text=string.format("FPS %d | %d ms",
        math.floor(1/math.max(dt,1e-6)+.5), math.floor(lp:GetNetworkPing()*1000))
end)

-- Top buttons
local function mkTopBtn(offX,txt,col)
    local b=Instance.new("TextButton"); b.Size=UDim2.new(0,40,0,40)
    b.Position=UDim2.new(1,offX,0.5,-20); b.BackgroundColor3=T.CardLite
    b.BackgroundTransparency=0.10; b.Text=txt; b.TextColor3=col; b.TextSize=19; b.FontFace=FONT
    b.BorderSizePixel=0; b.Parent=TopBar; Instance.new("UICorner",b).CornerRadius=UDim.new(0,10)
    local bs=Instance.new("UIStroke",b); bs.Color=T.Sep; bs.Thickness=1; bs.Transparency=0.88
    return b
end
local minBtn  =mkTopBtn(-90,"—",T.Dim)
local closeBtn=mkTopBtn(-46,"×",T.Close); closeBtn.TextSize=22
closeBtn.MouseButton1Click:Connect(function() SG:Destroy() end)

-- ── SIDEBAR (мобильный — иконки без текста) ───────────────────────
local SB_W = 56
local Sidebar=Instance.new("Frame"); Sidebar.Size=UDim2.new(0,SB_W,1,-56)
Sidebar.Position=UDim2.new(0,0,0,56); Sidebar.BackgroundColor3=T.Card
Sidebar.BackgroundTransparency=T.CardTr; Sidebar.BorderSizePixel=0; Sidebar.Parent=Main
local sbLayout=Instance.new("UIListLayout",Sidebar)
sbLayout.Padding=UDim.new(0,4); sbLayout.HorizontalAlignment=Enum.HorizontalAlignment.Center
local sbPad=Instance.new("UIPadding",Sidebar); sbPad.PaddingTop=UDim.new(0,10)

-- Sidebar accent line (right border)
local sbLine=Instance.new("Frame"); sbLine.Size=UDim2.new(0,1,1,0)
sbLine.Position=UDim2.new(1,0,0,0); sbLine.BackgroundColor3=T.Sep
sbLine.BackgroundTransparency=T.SepTr; sbLine.Parent=Sidebar

local ContentArea=Instance.new("Frame"); ContentArea.Size=UDim2.new(1,-SB_W,1,-56)
ContentArea.Position=UDim2.new(0,SB_W,0,56); ContentArea.BackgroundTransparency=1; ContentArea.Parent=Main

-- ── DRAG ──────────────────────────────────────────────────────────
do
    local dr,ds,sp
    TopBar.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.MouseButton1 or inp.UserInputType==Enum.UserInputType.Touch then
            dr=true; ds=inp.Position; sp=Main.Position
            inp.Changed:Connect(function() if inp.UserInputState==Enum.UserInputState.End then dr=false end end)
        end
    end)
    UserInputService.InputChanged:Connect(function(inp)
        if dr and (inp.UserInputType==Enum.UserInputType.MouseMovement or inp.UserInputType==Enum.UserInputType.Touch) then
            local d=inp.Position-ds; local vp=Camera.ViewportSize
            local nx=math.clamp(sp.X.Offset+d.X,-PANEL_W+60,vp.X-60)
            local ny=math.clamp(sp.Y.Offset+d.Y,0,vp.Y-40)
            Main.Position=UDim2.new(0,nx,0,ny)
        end
    end)
end

-- ── SHOW / HIDE ───────────────────────────────────────────────────
local hidden=true

-- Floating показатель (анимированная кнопка внизу экрана)
local floatBtn=Instance.new("TextButton"); floatBtn.Size=UDim2.new(0,110,0,36)
floatBtn.Position=UDim2.new(0.5,-55,1,-54); floatBtn.BackgroundColor3=T.A1
floatBtn.BackgroundTransparency=0.25; floatBtn.Text="⚡ Alena V7"; floatBtn.TextColor3=Color3.new(1,1,1)
floatBtn.FontFace=FONT; floatBtn.TextSize=13; floatBtn.Visible=false; floatBtn.ZIndex=200; floatBtn.Parent=SG
Instance.new("UICorner",floatBtn).CornerRadius=UDim.new(0,18)
local fbStroke=Instance.new("UIStroke",floatBtn); fbStroke.Color=Color3.new(1,1,1); fbStroke.Thickness=1; fbStroke.Transparency=0.6

-- Анимированное свечение кнопки
local fbGlow = RunService.Heartbeat:Connect(function()
    local t2=tick()*2; floatBtn.BackgroundTransparency=0.25+math.sin(t2)*0.08
end)

local function setVis(show, notify)
    hidden=not show; Main.Visible=show; floatBtn.Visible=not show
    if notify and not show then Notify("👁","Скрыто","Нажми K или кнопку снизу",4) end
end
floatBtn.MouseButton1Click:Connect(function() setVis(true) end)
minBtn.MouseButton1Click:Connect(function() setVis(false,true) end)
UserInputService.InputBegan:Connect(function(inp,proc)
    if proc then return end
    if inp.KeyCode==Enum.KeyCode.K then setVis(hidden,true) end
end)

-- ══════════════════════════════════════════════════════════════════════
--  GUI BUILDER
-- ══════════════════════════════════════════════════════════════════════
local firstTab=true
local activeTabBtn=nil

local function AddTab(icon, name)
    -- Sidebar button
    local TabBtn=Instance.new("TextButton"); TabBtn.Size=UDim2.new(1,-8,0,46)
    TabBtn.BackgroundColor3=T.CardLite; TabBtn.BackgroundTransparency=0.6
    TabBtn.Text=""; TabBtn.Parent=Sidebar; TabBtn.BorderSizePixel=0
    Instance.new("UICorner",TabBtn).CornerRadius=UDim.new(0,10)

    local iconL=Instance.new("TextLabel"); iconL.Size=UDim2.new(1,0,0,20)
    iconL.Position=UDim2.new(0,0,0.25,-10); iconL.BackgroundTransparency=1
    iconL.Text=icon; iconL.TextColor3=T.Dim; iconL.TextSize=18; iconL.FontFace=FONT; iconL.Parent=TabBtn

    local nameL=Instance.new("TextLabel"); nameL.Size=UDim2.new(1,0,0,12)
    nameL.Position=UDim2.new(0,0,1,-14); nameL.BackgroundTransparency=1
    nameL.Text=name; nameL.TextColor3=T.Dim; nameL.FontFace=FONT; nameL.TextSize=9; nameL.Parent=TabBtn

    -- ActiveBar (левый highlight)
    local activeBar=Instance.new("Frame"); activeBar.Size=UDim2.new(0,3,0.6,0)
    activeBar.AnchorPoint=Vector2.new(0,0.5); activeBar.Position=UDim2.new(0,0,0.5,0)
    activeBar.BackgroundColor3=T.A1; activeBar.BackgroundTransparency=1; activeBar.BorderSizePixel=0; activeBar.Parent=TabBtn
    Instance.new("UICorner",activeBar).CornerRadius=UDim.new(0,2)

    -- Page
    local Page=Instance.new("ScrollingFrame"); Page.Size=UDim2.new(1,0,1,0)
    Page.BackgroundTransparency=1; Page.ScrollBarThickness=3; Page.Visible=false
    Page.AutomaticCanvasSize=Enum.AutomaticSize.Y; Page.CanvasSize=UDim2.new(0,0,0,0); Page.Parent=ContentArea
    local pp=Instance.new("UIPadding",Page); pp.PaddingLeft=UDim.new(0,12); pp.PaddingRight=UDim.new(0,12)
    pp.PaddingTop=UDim.new(0,12); pp.PaddingBottom=UDim.new(0,16)
    local pl=Instance.new("UIListLayout",Page); pl.Padding=UDim.new(0,10); pl.SortOrder=Enum.SortOrder.LayoutOrder

    local function activate()
        -- Deactivate all
        for _, c in ipairs(Sidebar:GetChildren()) do
            if c:IsA("TextButton") then
                TweenService:Create(c,TweenInfo.new(.2),{BackgroundTransparency=0.6}):Play()
                for _, cc in ipairs(c:GetChildren()) do
                    if cc:IsA("TextLabel") then cc.TextColor3=T.Dim end
                    if cc:IsA("Frame") then TweenService:Create(cc,TweenInfo.new(.2),{BackgroundTransparency=1}):Play() end
                end
            end
        end
        for _, c in ipairs(ContentArea:GetChildren()) do if c:IsA("ScrollingFrame") then c.Visible=false end end
        -- Activate this
        TweenService:Create(TabBtn,TweenInfo.new(.2),{BackgroundTransparency=0.25}):Play()
        iconL.TextColor3=T.A1; nameL.TextColor3=T.A1
        TweenService:Create(activeBar,TweenInfo.new(.25),{BackgroundTransparency=0}):Play()
        Page.Visible=true
    end
    TabBtn.MouseButton1Click:Connect(activate)
    if firstTab then firstTab=false; activate() end

    -- Section builder
    local api={}
    function api:AddSection(title)
        local sf=Instance.new("Frame"); sf.Size=UDim2.new(1,0,0,40); sf.AutomaticSize=Enum.AutomaticSize.Y
        sf.BackgroundColor3=T.Card; sf.BackgroundTransparency=T.CardTr; sf.Parent=Page
        Instance.new("UICorner",sf).CornerRadius=UDim.new(0,14)
        local ss=Instance.new("UIStroke",sf); ss.Color=T.Sep; ss.Thickness=1; ss.Transparency=T.SepTr
        local spad=Instance.new("UIPadding",sf)
        spad.PaddingLeft=UDim.new(0,14); spad.PaddingRight=UDim.new(0,14)
        spad.PaddingTop=UDim.new(0,12); spad.PaddingBottom=UDim.new(0,14)
        local slay=Instance.new("UIListLayout",sf); slay.Padding=UDim.new(0,8)

        -- Section header with gradient stripe
        local sHead=Instance.new("Frame"); sHead.Size=UDim2.new(1,0,0,22)
        sHead.BackgroundTransparency=1; sHead.LayoutOrder=0; sHead.Parent=sf
        local sStripe=Instance.new("Frame"); sStripe.Size=UDim2.new(0,3,1,0)
        sStripe.BackgroundColor3=T.A1; sStripe.BorderSizePixel=0; sStripe.Parent=sHead
        Instance.new("UICorner",sStripe).CornerRadius=UDim.new(0,2)
        local sGrad=Instance.new("UIGradient",sStripe)
        sGrad.Color=ColorSequence.new{ColorSequenceKeypoint.new(0,T.A1),ColorSequenceKeypoint.new(1,T.A2)}
        sGrad.Rotation=90
        local sTitleL=Instance.new("TextLabel"); sTitleL.Size=UDim2.new(1,-12,1,0)
        sTitleL.Position=UDim2.new(0,10,0,0); sTitleL.BackgroundTransparency=1
        sTitleL.Text=title; sTitleL.TextColor3=T.A1; sTitleL.FontFace=FONT; sTitleL.TextSize=12
        sTitleL.TextXAlignment=Enum.TextXAlignment.Left; sTitleL.Parent=sHead

        local container=Instance.new("Frame"); container.Size=UDim2.new(1,0,0,0)
        container.AutomaticSize=Enum.AutomaticSize.Y; container.BackgroundTransparency=1
        container.LayoutOrder=1; container.Parent=sf
        local clay=Instance.new("UIListLayout",container); clay.Padding=UDim.new(0,6)

        local sec={}

        -- ── TOGGLE ──────────────────────────────────────────────
        function sec:AddToggle(key, label, default, cb)
            local state=cfgGet(key,default)
            local f=Instance.new("Frame"); f.Size=UDim2.new(1,0,0,44)
            f.BackgroundColor3=T.CardLite; f.BackgroundTransparency=0.35; f.Parent=container
            Instance.new("UICorner",f).CornerRadius=UDim.new(0,10)
            local fStroke=Instance.new("UIStroke",f); fStroke.Color=T.Sep; fStroke.Thickness=1; fStroke.Transparency=0.92

            local lbl=Instance.new("TextLabel"); lbl.Size=UDim2.new(1,-68,1,0)
            lbl.Position=UDim2.new(0,12,0,0); lbl.BackgroundTransparency=1; lbl.Text=label
            lbl.TextColor3=T.Text; lbl.FontFace=FONT; lbl.TextSize=12
            lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.Parent=f

            -- Pill toggle
            local pill=Instance.new("Frame"); pill.Size=UDim2.new(0,44,0,24)
            pill.Position=UDim2.new(1,-56,0.5,-12); pill.BorderSizePixel=0
            pill.BackgroundColor3=state and T.A1 or Color3.fromRGB(50,52,70); pill.Parent=f
            Instance.new("UICorner",pill).CornerRadius=UDim.new(1,0)
            local dot=Instance.new("Frame"); dot.Size=UDim2.new(0,20,0,20)
            dot.Position=state and UDim2.new(1,-22,0.5,-10) or UDim2.new(0,2,0.5,-10)
            dot.BackgroundColor3=Color3.new(1,1,1); dot.BorderSizePixel=0; dot.Parent=pill
            Instance.new("UICorner",dot).CornerRadius=UDim.new(1,0)
            -- Dot shadow
            local ds2=Instance.new("UIStroke",dot); ds2.Color=Color3.new(0,0,0); ds2.Thickness=1; ds2.Transparency=0.8

            -- Glow on active
            local pillGlow=Instance.new("UIStroke",pill)
            pillGlow.Color=T.A1; pillGlow.Thickness=2; pillGlow.Transparency=state and 0.6 or 1

            local btn=Instance.new("TextButton"); btn.Size=UDim2.new(1,0,1,0)
            btn.BackgroundTransparency=1; btn.Text=""; btn.Parent=f
            btn.MouseButton1Click:Connect(function()
                state=not state
                TweenService:Create(pill,TweenInfo.new(.25,Enum.EasingStyle.Back),
                    {BackgroundColor3=state and T.A1 or Color3.fromRGB(50,52,70)}):Play()
                TweenService:Create(dot,TweenInfo.new(.25,Enum.EasingStyle.Back),
                    {Position=state and UDim2.new(1,-22,0.5,-10) or UDim2.new(0,2,0.5,-10)}):Play()
                TweenService:Create(pillGlow,TweenInfo.new(.2),{Transparency=state and 0.6 or 1}):Play()
                cfgSet(key,state); if cb then safe(cb,state) end
            end)
        end

        -- ── SLIDER ──────────────────────────────────────────────
        function sec:AddSlider(key, label, min, max, default, suffix, cb)
            if type(suffix)=="function" then cb=suffix; suffix="" end
            suffix=suffix or ""
            local value=cfgGet(key,default)
            local f=Instance.new("Frame"); f.Size=UDim2.new(1,0,0,54)
            f.BackgroundColor3=T.CardLite; f.BackgroundTransparency=0.35; f.Parent=container
            Instance.new("UICorner",f).CornerRadius=UDim.new(0,10)

            local lbl=Instance.new("TextLabel"); lbl.Size=UDim2.new(1,-70,0,22)
            lbl.Position=UDim2.new(0,12,0,4); lbl.BackgroundTransparency=1; lbl.Text=label
            lbl.TextColor3=T.Text; lbl.FontFace=FONT; lbl.TextSize=12
            lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.Parent=f

            local valL=Instance.new("TextLabel"); valL.Size=UDim2.new(0,56,0,22)
            valL.Position=UDim2.new(1,-68,0,4); valL.BackgroundTransparency=1
            valL.Text=tostring(value)..suffix; valL.TextColor3=T.A1; valL.FontFace=FONT; valL.TextSize=12
            valL.TextXAlignment=Enum.TextXAlignment.Right; valL.Parent=f

            -- Track
            local track=Instance.new("Frame"); track.Size=UDim2.new(1,-24,0,8)
            track.Position=UDim2.new(0,12,0,36); track.BackgroundColor3=T.Bg
            track.BackgroundTransparency=0.4; track.BorderSizePixel=0; track.Parent=f
            Instance.new("UICorner",track).CornerRadius=UDim.new(1,0)

            -- Fill gradient
            local fill=Instance.new("Frame"); fill.Size=UDim2.new((value-min)/math.max(max-min,1),0,1,0)
            fill.BackgroundColor3=T.A1; fill.BorderSizePixel=0; fill.Parent=track
            Instance.new("UICorner",fill).CornerRadius=UDim.new(1,0)
            local fillGrad=Instance.new("UIGradient",fill)
            fillGrad.Color=ColorSequence.new{ColorSequenceKeypoint.new(0,T.A1),ColorSequenceKeypoint.new(1,T.A2)}

            -- Thumb
            local thumb=Instance.new("Frame"); thumb.Size=UDim2.new(0,16,0,16)
            thumb.AnchorPoint=Vector2.new(0.5,0.5); thumb.BackgroundColor3=Color3.new(1,1,1)
            thumb.BorderSizePixel=0; thumb.ZIndex=2
            local pct0=(value-min)/math.max(max-min,1)
            thumb.Position=UDim2.new(pct0,0,0.5,0); thumb.Parent=track
            Instance.new("UICorner",thumb).CornerRadius=UDim.new(1,0)
            local tStroke=Instance.new("UIStroke",thumb); tStroke.Color=T.A1; tStroke.Thickness=2; tStroke.Transparency=0.5

            local hitBtn=Instance.new("TextButton"); hitBtn.Size=UDim2.new(1,0,2.4,0)
            hitBtn.Position=UDim2.new(0,0,-0.7,0); hitBtn.BackgroundTransparency=1; hitBtn.Text=""; hitBtn.Parent=track

            local sliding=false
            hitBtn.MouseButton1Down:Connect(function() sliding=true end)
            UserInputService.InputEnded:Connect(function(inp)
                if inp.UserInputType==Enum.UserInputType.MouseButton1 or inp.UserInputType==Enum.UserInputType.Touch then sliding=false end
            end)
            UserInputService.InputChanged:Connect(function(inp)
                if sliding and (inp.UserInputType==Enum.UserInputType.MouseMovement or inp.UserInputType==Enum.UserInputType.Touch) then
                    local mx=UserInputService:GetMouseLocation().X
                    local bap=track.AbsolutePosition; local bas=track.AbsoluteSize
                    local pct=math.clamp((mx-bap.X)/math.max(bas.X,1),0,1)
                    value=math.floor(min+(max-min)*pct)
                    fill.Size=UDim2.new(pct,0,1,0); thumb.Position=UDim2.new(pct,0,0.5,0)
                    valL.Text=tostring(value)..suffix; cfgSet(key,value)
                    if cb then safe(cb,value) end
                end
            end)
        end

        -- ── DROPDOWN ────────────────────────────────────────────
        function sec:AddDropdown(key, label, options, default, cb)
            local sel=cfgGet(key,default or options[1])
            local f=Instance.new("Frame"); f.Size=UDim2.new(1,0,0,44)
            f.BackgroundColor3=T.CardLite; f.BackgroundTransparency=0.35; f.Parent=container
            Instance.new("UICorner",f).CornerRadius=UDim.new(0,10)

            local lbl=Instance.new("TextLabel"); lbl.Size=UDim2.new(1,-110,1,0)
            lbl.Position=UDim2.new(0,12,0,0); lbl.BackgroundTransparency=1; lbl.Text=label
            lbl.TextColor3=T.Text; lbl.FontFace=FONT; lbl.TextSize=12
            lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.Parent=f

            local valBox=Instance.new("Frame"); valBox.Size=UDim2.new(0,100,0,30)
            valBox.Position=UDim2.new(1,-108,0.5,-15); valBox.BackgroundColor3=T.Bg
            valBox.BackgroundTransparency=0.5; valBox.BorderSizePixel=0; valBox.Parent=f
            Instance.new("UICorner",valBox).CornerRadius=UDim.new(0,8)
            local vs=Instance.new("UIStroke",valBox); vs.Color=T.A1; vs.Thickness=1; vs.Transparency=0.7

            local valL=Instance.new("TextLabel"); valL.Size=UDim2.new(1,-20,1,0)
            valL.Position=UDim2.new(0,8,0,0); valL.BackgroundTransparency=1; valL.Text=tostring(sel)
            valL.TextColor3=T.A1; valL.FontFace=FONT; valL.TextSize=11
            valL.TextXAlignment=Enum.TextXAlignment.Left; valL.Parent=valBox

            local arrow=Instance.new("TextLabel"); arrow.Size=UDim2.new(0,16,1,0)
            arrow.Position=UDim2.new(1,-18,0,0); arrow.BackgroundTransparency=1; arrow.Text="›"
            arrow.TextColor3=T.A1; arrow.FontFace=FONT; arrow.TextSize=14; arrow.Parent=valBox

            local btn=Instance.new("TextButton"); btn.Size=UDim2.new(1,0,1,0)
            btn.BackgroundTransparency=1; btn.Text=""; btn.Parent=f
            btn.MouseButton1Click:Connect(function()
                local idx=1; for i,v in ipairs(options) do if v==sel then idx=i end end
                idx=idx%#options+1; sel=options[idx]; valL.Text=tostring(sel)
                cfgSet(key,sel); if cb then safe(cb,sel) end
            end)
        end

        -- ── BUTTON ──────────────────────────────────────────────
        function sec:AddButton(label, cb)
            local btn=Instance.new("TextButton"); btn.Size=UDim2.new(1,0,0,42)
            btn.BackgroundColor3=T.A1; btn.BackgroundTransparency=0.60
            btn.Text=""; btn.Parent=container; btn.BorderSizePixel=0
            Instance.new("UICorner",btn).CornerRadius=UDim.new(0,10)
            local bGrad=Instance.new("UIGradient",btn)
            bGrad.Color=ColorSequence.new{ColorSequenceKeypoint.new(0,T.A1),ColorSequenceKeypoint.new(1,T.A2)}
            local bText=Instance.new("TextLabel"); bText.Size=UDim2.new(1,0,1,0)
            bText.BackgroundTransparency=1; bText.Text=label; bText.TextColor3=Color3.new(1,1,1)
            bText.FontFace=FONT; bText.TextSize=12; bText.Parent=btn
            btn.MouseButton1Click:Connect(function()
                TweenService:Create(btn,TweenInfo.new(.1),{BackgroundTransparency=0.35}):Play()
                task.delay(.15,function() TweenService:Create(btn,TweenInfo.new(.15),{BackgroundTransparency=0.60}):Play() end)
                if cb then safe(cb) end
            end)
        end

        -- ── COLOR PREVIEW (для RGB picker) ───────────────────────
        function sec:AddColorRow(label, getColorFn, cycleFn)
            local f=Instance.new("Frame"); f.Size=UDim2.new(1,0,0,42)
            f.BackgroundColor3=T.CardLite; f.BackgroundTransparency=0.35; f.Parent=container
            Instance.new("UICorner",f).CornerRadius=UDim.new(0,10)
            local lbl=Instance.new("TextLabel"); lbl.Size=UDim2.new(1,-68,1,0)
            lbl.Position=UDim2.new(0,12,0,0); lbl.BackgroundTransparency=1; lbl.Text=label
            lbl.TextColor3=T.Text; lbl.FontFace=FONT; lbl.TextSize=12
            lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.Parent=f
            local swatch=Instance.new("Frame"); swatch.Size=UDim2.new(0,30,0,30)
            swatch.Position=UDim2.new(1,-42,0.5,-15); swatch.BackgroundColor3=getColorFn()
            swatch.BorderSizePixel=0; swatch.Parent=f
            Instance.new("UICorner",swatch).CornerRadius=UDim.new(0,8)
            local ss2=Instance.new("UIStroke",swatch); ss2.Color=Color3.new(1,1,1); ss2.Thickness=1.5; ss2.Transparency=0.6
            local btn=Instance.new("TextButton"); btn.Size=UDim2.new(1,0,1,0)
            btn.BackgroundTransparency=1; btn.Text=""; btn.Parent=f
            btn.MouseButton1Click:Connect(function() if cycleFn then safe(cycleFn) end end)
            RunService.RenderStepped:Connect(function()
                swatch.BackgroundColor3=getColorFn()
            end)
        end

        return sec
    end
    return api
end

-- ══════════════════════════════════════════════════════════════════════
--  NPC DATA  (Project Delta wiki 2026)
-- ══════════════════════════════════════════════════════════════════════
local FRIENDLY = {
    anna=true, robert=true, george=true, tarmo=true, seryozha=true, sofia=true,
    nurse=true, blaze=true, boss=true, designer=true, mihkel=true, jake=true,
    ["the broker"]=true, ["food machine"]=true, ["water machine"]=true,
    ["uno peace keeper"]=true, ["uno peacekeeper"]=true,
}
local HOSTILE = {
    ["Highway Rat"]                 ={hp=100,tier=1,color=Color3.fromRGB(255,210,80)},
    ["Highway Bandit"]              ={hp=100,tier=2,color=Color3.fromRGB(255,155,30)},
    ["Wasteland Rat"]               ={hp=100,tier=1,color=Color3.fromRGB(255,210,80)},
    ["Wasteland Bandit"]            ={hp=100,tier=2,color=Color3.fromRGB(255,155,30)},
    ["Sniper Bandit"]               ={hp=100,tier=2,color=Color3.fromRGB(255,110,0)},
    ["Marksman Bandit"]             ={hp=100,tier=2,color=Color3.fromRGB(255,110,0)},
    ["Tunnel Bandit"]               ={hp=100,tier=2,color=Color3.fromRGB(255,120,0)},
    ["Tunnel Bandit (PM)"]          ={hp=100,tier=2,color=Color3.fromRGB(255,120,0)},
    ["Tunnel Bandit (AKM-I)"]       ={hp=100,tier=2,color=Color3.fromRGB(255,120,0)},
    ["Scav"]                        ={hp=100,tier=2,color=Color3.fromRGB(220,120,0)},
    ["Anton Guard"]                 ={hp=140,tier=3,color=Color3.fromRGB(230,60,60)},
    ["Occupant Survey Team Member"] ={hp=100,tier=2,color=Color3.fromRGB(100,120,230)},
    ["Occupant Soldier"]            ={hp=140,tier=3,color=Color3.fromRGB(80,90,220)},
    ["Occupant Sniper"]             ={hp=110,tier=3,color=Color3.fromRGB(80,90,220)},
    ["Anton"]     ={hp=400, tier=4,color=Color3.fromRGB(255,30,0)},
    ["Whisper"]   ={hp=600, tier=4,color=Color3.fromRGB(220,0,180)},
    ["Dozer"]     ={hp=400, tier=4,color=Color3.fromRGB(180,0,0)},
    ["Scav King"] ={hp=400, tier=4,color=Color3.fromRGB(255,60,0)},
    ["Grif"]      ={hp=350, tier=4,color=Color3.fromRGB(255,30,0)},
    ["DEATH"]     ={hp=2000,tier=4,color=Color3.fromRGB(100,0,255)},
    ["Death"]     ={hp=2000,tier=4,color=Color3.fromRGB(100,0,255)},
    ["BTR-80"]    ={hp=800, tier=4,color=Color3.fromRGB(0,180,0)},
    ["MI-24V"]    ={hp=600, tier=4,color=Color3.fromRGB(0,180,80)},
}
local function isHostile(model)
    if not model or not model:IsA("Model") then return false,nil end
    if FRIENDLY[model.Name:lower()] then return false,nil end
    local d=HOSTILE[model.Name]; if d then return true,d end
    local h=model:FindFirstChildOfClass("Humanoid")
    if h and not Players:GetPlayerFromCharacter(model) then
        return true,{hp=h.MaxHealth,tier=1,color=Color3.fromRGB(255,180,60)}
    end
    return false,nil
end

-- ══════════════════════════════════════════════════════════════════════
--  ESP UTILS
-- ══════════════════════════════════════════════════════════════════════
local function getRoot()
    local c=lp.Character; return c and c:FindFirstChild("HumanoidRootPart")
end
local function w2s(pos)
    local p,v=Camera:WorldToViewportPoint(pos); return Vector2.new(p.X,p.Y),v,p.Z
end
local function getBBox(char)
    local mnX,mnY,mxX,mxY=math.huge,math.huge,-math.huge,-math.huge; local any=false
    for _,p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") and p.Name~="HumanoidRootPart" then
            local sz,cf=p.Size,p.CFrame
            for _,c in ipairs({
                Vector3.new(sz.X/2,sz.Y/2,sz.Z/2),Vector3.new(-sz.X/2,sz.Y/2,sz.Z/2),
                Vector3.new(sz.X/2,-sz.Y/2,sz.Z/2),Vector3.new(-sz.X/2,-sz.Y/2,sz.Z/2),
                Vector3.new(sz.X/2,sz.Y/2,-sz.Z/2),Vector3.new(-sz.X/2,sz.Y/2,-sz.Z/2),
                Vector3.new(sz.X/2,-sz.Y/2,-sz.Z/2),Vector3.new(-sz.X/2,-sz.Y/2,-sz.Z/2),
            }) do
                local s,v2,d=w2s((cf*CFrame.new(c)).Position)
                if v2 and d>0 then any=true; mnX=math.min(mnX,s.X); mnY=math.min(mnY,s.Y); mxX=math.max(mxX,s.X); mxY=math.max(mxY,s.Y) end
            end
        end
    end
    if not any then return nil,nil end
    return Vector2.new(mnX,mnY), Vector2.new(mxX-mnX,mxY-mnY)
end
local R15={"Head","UpperTorso","LowerTorso","RightUpperArm","RightLowerArm","RightHand","LeftUpperArm","LeftLowerArm","LeftHand","RightUpperLeg","RightLowerLeg","RightFoot","LeftUpperLeg","LeftLowerLeg","LeftFoot"}
local R15_BONES={{"Head","UpperTorso"},{"UpperTorso","LowerTorso"},{"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},{"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},{"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},{"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"}}
local function boneScreen(char,name)
    local p=char:FindFirstChild(name); if not p then return nil,false end; return w2s(p.Position)
end

-- ══════════════════════════════════════════════════════════════════════
--  СОСТОЯНИЯ МОДУЛЕЙ
-- ══════════════════════════════════════════════════════════════════════
local AIM={enabled=false,smooth=0.12,fov=180,part="Head",bots=true,players=false,predict=true,predictFactor=0.08}
local PESP={enabled=true,box=true,health=true,name=true,dist=true,tracer=true,skeleton=false,renderDist=500,teamCheck=false}
local BESP={enabled=true,box=true,health=true,name=true,dist=true,tracer=true,skeleton=false,renderDist=400}
local LOOT={enabled=false,renderDist=300,showEmpty=false}
local MODS={enabled=false,walkSpeed=16,jumpPower=50,infiniteJump=false,noFog=false,noGrass=false}
local MINE={enabled=false,maxDist=200}
local RADAR={enabled=false,radius=120,showNPC=true,showPlayers=true}
local LIGHT={fullbright=false}
local CROSS={enabled=true,style="Dot",thick=2,len=8,gap=4,opacity=1.0,outline=true}

-- ══════════════════════════════════════════════════════════════════════
--  [3] PLAYER ESP
-- ══════════════════════════════════════════════════════════════════════
local playerESP={}
local function makePObj()
    local o={}
    o.BoxOut=newSquare(3,false); o.BoxOut.Color=Color3.new(0,0,0); o.Box=newSquare(1,false)
    o.HPbg=newSquare(0,true); o.HPbg.Color=Color3.fromRGB(20,20,20); o.HPfill=newSquare(0,true)
    o.Name=newText(14); o.Dist=newText(12); o.Tracer=newLine(1)
    o.Skel={}; for _=1,#R15_BONES do table.insert(o.Skel,newLine(1)) end
    return o
end
local function hideP(o)
    if not o then return end
    for _,k in ipairs({"BoxOut","Box","HPbg","HPfill","Name","Dist","Tracer"}) do o[k].Visible=false end
    for _,l in ipairs(o.Skel) do l.Visible=false end
end
local function removePlayerESP(plr)
    local o=playerESP[plr]; if not o then return end
    for _,v in pairs(o) do
        if type(v)=="userdata" and v.Remove then v:Remove()
        elseif type(v)=="table" then for _,l in pairs(v) do if type(l)=="userdata" and l.Remove then l:Remove() end end end
    end; playerESP[plr]=nil
end
local function addPlayerESP(plr) if plr==lp or playerESP[plr] then return end; playerESP[plr]=makePObj() end
for _,p in ipairs(Players:GetPlayers()) do addPlayerESP(p) end
Players.PlayerAdded:Connect(addPlayerESP); Players.PlayerRemoving:Connect(removePlayerESP)

-- ══════════════════════════════════════════════════════════════════════
--  [4] BOT ESP
-- ══════════════════════════════════════════════════════════════════════
local botESP={}
local function makeBObj()
    local o={}
    o.BoxOut=newSquare(3,false); o.BoxOut.Color=Color3.new(0,0,0); o.Box=newSquare(1,false)
    o.HPbg=newSquare(0,true); o.HPbg.Color=Color3.fromRGB(20,20,20); o.HPfill=newSquare(0,true)
    o.Name=newText(13); o.Dist=newText(11); o.Tracer=newLine(1)
    o.Skel={}; for _=1,#R15_BONES do table.insert(o.Skel,newLine(1)) end
    return o
end
local function hideB(o)
    if not o then return end
    for _,k in ipairs({"BoxOut","Box","HPbg","HPfill","Name","Dist","Tracer"}) do o[k].Visible=false end
    for _,l in ipairs(o.Skel) do l.Visible=false end
end
local function removeBotESP(m)
    local b=botESP[m]; if not b then return end
    for _,v in pairs(b.obj) do
        if type(v)=="userdata" and v.Remove then v:Remove()
        elseif type(v)=="table" then for _,l in pairs(v) do if type(l)=="userdata" and l.Remove then l:Remove() end end end
    end; botESP[m]=nil
end
local function addBotESP(m)
    if botESP[m] then return end
    local hostile,data=isHostile(m); if not hostile then return end
    local obj=makeBObj(); botESP[m]={obj=obj,data=data}
    m.AncestryChanged:Connect(function() if not m.Parent then removeBotESP(m) end end)
end
for _,c in ipairs(Workspace:GetDescendants()) do if c:IsA("Model") then addBotESP(c) end end
Workspace.DescendantAdded:Connect(function(d) if d:IsA("Model") then task.wait(.1); addBotESP(d) end end)
Workspace.DescendantRemoving:Connect(function(d) if d:IsA("Model") then removeBotESP(d) end end)

-- ══════════════════════════════════════════════════════════════════════
--  [5] LOOT ESP
-- ══════════════════════════════════════════════════════════════════════
local ItemValue={["6B45"]=16,["AS Val"]=16,["M4A1"]=12,["Saiga 12"]=8,["Altyn"]=16,["Altyn Visor"]=8,["JPC"]=10,["Fast MT"]=10,["DAGR"]=8,["Flare Gun"]=8,["ATC Key"]=4,["Airfield Key"]=6,["Crane Key"]=6,["Garage Key"]=4,["Lighthouse Key"]=6,["Village Key"]=4,["Attak-5 60L"]=16}
local function lootColor(v) if v>=32 then return Color3.fromRGB(255,36,0) end; if v>=16 then return Color3.fromRGB(233,116,81) end; if v>=8 then return Color3.fromRGB(218,112,214) end; if v>=4 then return Color3.fromRGB(76,187,23) end; return Color3.fromRGB(200,200,200) end
local CIcons={["Military Crate"]="🟫",["KGB Cache"]="🔴",["Safe"]="🔒",["Medbag"]="🩺",["Cash Register"]="💰",["Backpack"]="🎒",["Weapon Cache"]="🔫",["Ammo Box"]="📦",["Dead Body"]="💀",["Satchel Bag"]="🎽",["Hidden Cache"]="🗝"}
local function getIcon(dn) if not dn then return "📦" end; for k,v in pairs(CIcons) do if dn:find(k) then return v end end; return "📦" end
local function readInv(c)
    local inv=c:FindFirstChild("Inventory"); if not inv then return 0,0,"" end
    local tv,tp,lines=0,0,{}
    for _,item in ipairs(inv:GetChildren()) do
        local props=item:FindFirstChild("ItemProperties"); if props then
            local name=props:GetAttribute("CallSign") or item.Name
            local amt=props:GetAttribute("Amount") or 1; local price=props:GetAttribute("Price") or 0
            local val=(ItemValue[name] or 0)*amt; tv+=val; tp+=price
            table.insert(lines,(val>=8 and "★ " or "")..name.." x"..amt)
        end
    end
    return tv,tp,table.concat(lines,"\n")
end
local lootESP={}
local function makeLootObj()
    local lbl=D.new("Text"); lbl.Visible=false; lbl.Center=true; lbl.Outline=true
    lbl.OutlineColor=Color3.new(0,0,0); lbl.Font=DFONT; lbl.Size=13
    local line=D.new("Line"); line.Visible=false; line.Thickness=1
    return{lbl=lbl,line=line,hidden=false}
end
local function hideLoot(c) local b=lootESP[c]; if not b or b.hidden then return end; b.hidden=true; b.lbl.Visible=false; b.line.Visible=false end
local function removeLoot(c) local b=lootESP[c]; if not b then return end; b.lbl:Remove(); b.line:Remove(); lootESP[c]=nil end
local function addLoot(c)
    if lootESP[c] or not c:IsA("Model") then return end
    local b=makeLootObj(); lootESP[c]=b
    for _,d in ipairs(c:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            d.Triggered:Connect(function(p) if p==lp then hideLoot(c) end end); break
        end
    end
    for _,attr in ipairs({"Opened","IsOpen","Open","CanSpawnLoot"}) do
        pcall(function()
            c:GetAttributeChangedSignal(attr):Connect(function()
                local v=c:GetAttribute(attr)
                if attr=="CanSpawnLoot" and v==false then hideLoot(c)
                elseif v==true or v==1 then hideLoot(c) end
            end)
        end)
    end
    c.AncestryChanged:Connect(function() if not c.Parent then removeLoot(c) end end)
end
local function scanLoot()
    for _,rn in ipairs({"Containers","Map","World","Level","Props","Loot","Objects","Interactables","Buildings"}) do
        local rf=Workspace:FindFirstChild(rn)
        if rf then
            for _,c in ipairs(rf:GetDescendants()) do if c:IsA("Model") then addLoot(c) end end
            rf.DescendantAdded:Connect(function(c) if c:IsA("Model") then task.wait(.15); addLoot(c) end end)
            rf.DescendantRemoving:Connect(function(c) if c:IsA("Model") then removeLoot(c) end end)
        end
    end
end
task.spawn(scanLoot)

-- ══════════════════════════════════════════════════════════════════════
--  [6] PLAYER MODS
-- ══════════════════════════════════════════════════════════════════════
local origWS=16; local origJP=50; local infJConn=nil; local fogConn=nil
local function applyMods(char)
    if not char or not MODS.enabled then return end
    local h=char:FindFirstChildOfClass("Humanoid"); if not h then return end
    h.WalkSpeed=MODS.walkSpeed; h.JumpPower=MODS.jumpPower
end
local function restoreMods()
    local c=lp.Character; if not c then return end
    local h=c:FindFirstChildOfClass("Humanoid"); if not h then return end
    h.WalkSpeed=origWS; h.JumpPower=origJP
end
local function setupInfJump(en)
    if infJConn then infJConn:Disconnect(); infJConn=nil end
    if en then
        infJConn=UserInputService.JumpRequest:Connect(function()
            local c=lp.Character; local h=c and c:FindFirstChildOfClass("Humanoid")
            if h and h:GetState()~=Enum.HumanoidStateType.Dead then h:ChangeState(Enum.HumanoidStateType.Jumping) end
        end)
    end
end
local function setNoFog(en)
    MODS.noFog=en
    if en then fogConn=RunService.Heartbeat:Connect(function() Lighting.FogEnd=1e9; Lighting.FogStart=0 end)
    else if fogConn then fogConn:Disconnect(); fogConn=nil end end
end
local function setNoGrass(en)
    MODS.noGrass=en; local t=Workspace:FindFirstChildOfClass("Terrain"); if not t then return end; t.Decoration=not en
end
lp.CharacterAdded:Connect(function(char)
    task.wait(.5); applyMods(char); if MODS.infiniteJump then setupInfJump(true) end
end)

-- ══════════════════════════════════════════════════════════════════════
--  [7] MINE ESP
-- ══════════════════════════════════════════════════════════════════════
local MINE_KEYS={"mine","trap","claymore","tripwire","explosive","sensor","ied","pgm","pom","landmine","pressure"}
local function isMine(name) local lo=name:lower(); for _,k in ipairs(MINE_KEYS) do if lo:find(k,1,true) then return true end end; return false end
local mineDraw={}; local mineCache={}; local lastMineScan=0
local function killMine(obj) local d=mineDraw[obj]; if not d then return end; pcall(function() d.c:Remove() end); pcall(function() d.l:Remove() end); pcall(function() d.t:Remove() end); mineDraw[obj]=nil end
local function ensureMine(obj,col)
    if mineDraw[obj] then return end
    local c2,l2,t2
    if CIRCLE_OK then c2=D.new("Circle"); c2.Filled=true; c2.Color=col; c2.Visible=false; c2.NumSides=16
    else c2=D.new("Square"); c2.Filled=true; c2.Color=col; c2.Visible=false end
    l2=D.new("Text"); l2.Size=11; l2.Center=true; l2.Outline=true; l2.Color=col; l2.Visible=false
    t2=D.new("Line"); t2.Thickness=1; t2.Color=col; t2.Visible=false
    mineDraw[obj]={c=c2,l=l2,t=t2}
end

-- ══════════════════════════════════════════════════════════════════════
--  [8] RADAR
-- ══════════════════════════════════════════════════════════════════════
local RSZ=180
local radarGui=Instance.new("ScreenGui"); radarGui.Name="AlenaRadarV7"; radarGui.IgnoreGuiInset=true
radarGui.ResetOnSpawn=false; radarGui.DisplayOrder=999997; radarGui.Enabled=false; radarGui.Parent=safeParent()
local radarFrame=Instance.new("Frame"); radarFrame.Size=UDim2.new(0,RSZ,0,RSZ)
radarFrame.Position=UDim2.new(0,20,1,-(RSZ+70))
radarFrame.BackgroundColor3=Color3.fromRGB(8,10,18); radarFrame.BackgroundTransparency=0.10
radarFrame.BorderSizePixel=0; radarFrame.ClipsDescendants=true; radarFrame.Parent=radarGui
Instance.new("UICorner",radarFrame).CornerRadius=UDim.new(1,0)
local rs2=Instance.new("UIStroke",radarFrame); rs2.Color=T.A1; rs2.Thickness=1.5; rs2.Transparency=0.5
local function mkRL(ax,ay,bx,by)
    local f=Instance.new("Frame"); f.BackgroundColor3=T.A1; f.BackgroundTransparency=0.78; f.BorderSizePixel=0; f.Parent=radarFrame
    if ax==bx then f.Size=UDim2.new(0,1,0,by-ay); f.Position=UDim2.new(0,ax,0,ay)
    else f.Size=UDim2.new(0,bx-ax,0,1); f.Position=UDim2.new(0,ax,0,ay) end
end
local h2r=RSZ/2; mkRL(h2r,0,h2r,RSZ); mkRL(0,h2r,RSZ,h2r)
local northL=Instance.new("TextLabel"); northL.Size=UDim2.new(0,14,0,14); northL.Position=UDim2.new(.5,-7,0,2)
northL.BackgroundTransparency=1; northL.Text="N"; northL.TextColor3=T.A1; northL.FontFace=FONT; northL.TextSize=10; northL.Parent=radarFrame
local selfDot=Instance.new("Frame"); selfDot.Size=UDim2.new(0,10,0,10); selfDot.AnchorPoint=Vector2.new(.5,.5)
selfDot.Position=UDim2.new(.5,0,.5,0); selfDot.BackgroundColor3=Color3.fromRGB(0,255,180); selfDot.BorderSizePixel=0; selfDot.Parent=radarFrame
Instance.new("UICorner",selfDot).CornerRadius=UDim.new(1,0)
local radarPool={}; for i=1,80 do local d=Instance.new("Frame"); d.Size=UDim2.new(0,6,0,6); d.AnchorPoint=Vector2.new(.5,.5); d.BorderSizePixel=0; d.Visible=false; d.Parent=radarFrame; Instance.new("UICorner",d).CornerRadius=UDim.new(1,0); radarPool[i]=d end
-- Radar drag
do
    local dr,ds,sp
    radarFrame.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.MouseButton1 then
            dr=true; ds=inp.Position; sp=radarFrame.Position
            inp.Changed:Connect(function() if inp.UserInputState==Enum.UserInputState.End then dr=false end end)
        end
    end)
    UserInputService.InputChanged:Connect(function(inp)
        if dr and inp.UserInputType==Enum.UserInputType.MouseMovement then
            local d=inp.Position-ds; radarFrame.Position=UDim2.new(0,sp.X.Offset+d.X,0,sp.Y.Offset+d.Y)
        end
    end)
end
local function updateRadar()
    if not RADAR.enabled then return end
    local mc=lp.Character; local mr=mc and mc:FindFirstChild("HumanoidRootPart"); if not mr then return end
    local mCF=mr.CFrame; local mPos=mCF.Position; local wr=RADAR.radius; local bi=0
    local function placeBlip(wPos,col,big)
        local rel=mCF:PointToObjectSpace(wPos); local rx=-rel.X; local rz=-rel.Z
        if math.abs(rx)>wr or math.abs(rz)>wr then return end
        local px=h2r+(rx/wr)*h2r; local py=h2r+(rz/wr)*h2r
        bi+=1; if bi>80 then return end
        local dot=radarPool[bi]; dot.Position=UDim2.new(0,px,0,py); dot.BackgroundColor3=col
        dot.Size=big and UDim2.new(0,10,0,10) or UDim2.new(0,6,0,6); dot.Visible=true
    end
    if RADAR.showPlayers then
        for _,p in ipairs(Players:GetPlayers()) do
            if p==lp or not p.Character then continue end
            local root=p.Character:FindFirstChild("HumanoidRootPart"); if not root then continue end
            local hum=p.Character:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health>0 then
                local d=(root.Position-mPos).Magnitude
                placeBlip(root.Position,d<=60 and Color3.fromRGB(255,0,0) or RGB.playerColor,false)
            end
        end
    end
    if RADAR.showNPC then
        for model,b in pairs(botESP) do
            local root=model:FindFirstChild("HumanoidRootPart"); if not root then continue end
            local hum=model:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health>0 then
                local col=RGB.botOn and RGB.botColor or b.data.color
                placeBlip(root.Position,col,b.data.tier==4)
            end
        end
    end
    for i=bi+1,80 do radarPool[i].Visible=false end
end

-- ══════════════════════════════════════════════════════════════════════
--  [9] LIGHTING
-- ══════════════════════════════════════════════════════════════════════
local origL={Brightness=Lighting.Brightness,Ambient=Lighting.Ambient,OutdoorAmbient=Lighting.OutdoorAmbient,GlobalShadows=Lighting.GlobalShadows,ClockTime=Lighting.ClockTime,FogEnd=Lighting.FogEnd,FogStart=Lighting.FogStart}
local function applyFB(en)
    if en then
        Lighting.Brightness=3; Lighting.ClockTime=14; Lighting.FogEnd=1e9
        Lighting.Ambient=Color3.new(1,1,1); Lighting.OutdoorAmbient=Color3.new(1,1,1); Lighting.GlobalShadows=false
        for _,fx in ipairs(Lighting:GetChildren()) do if fx:IsA("PostEffect") then fx.Enabled=false end end
    else
        for k,v in pairs(origL) do Lighting[k]=v end
        for _,fx in ipairs(Lighting:GetChildren()) do if fx:IsA("PostEffect") then fx.Enabled=true end end
    end
end
local lAcc=0
RunService.Heartbeat:Connect(function(dt)
    lAcc+=dt; if lAcc<0.3 then return end; lAcc=0
    if LIGHT.fullbright then Lighting.Brightness=3; Lighting.FogEnd=1e9; Lighting.Ambient=Color3.new(1,1,1); Lighting.OutdoorAmbient=Color3.new(1,1,1); Lighting.GlobalShadows=false end
    if MODS.noFog then Lighting.FogEnd=1e9; Lighting.FogStart=0 end
end)

-- ══════════════════════════════════════════════════════════════════════
--  [10] CROSSHAIR
-- ══════════════════════════════════════════════════════════════════════
local crossGui=Instance.new("ScreenGui"); crossGui.Name="AlenaV7Cross"; crossGui.IgnoreGuiInset=true; crossGui.ResetOnSpawn=false; crossGui.DisplayOrder=999; crossGui.Parent=safeParent()
local crossRoot=Instance.new("Frame"); crossRoot.AnchorPoint=Vector2.new(.5,.5); crossRoot.Position=UDim2.new(.5,0,.5,0); crossRoot.Size=UDim2.new(0,200,0,200); crossRoot.BackgroundTransparency=1; crossRoot.Parent=crossGui
local cDot=Instance.new("Frame"); cDot.AnchorPoint=Vector2.new(.5,.5); cDot.Position=UDim2.new(.5,0,.5,0); cDot.BorderSizePixel=0; cDot.Parent=crossRoot
local cdStroke=Instance.new("UIStroke",cDot); cdStroke.Color=Color3.new(0,0,0); cdStroke.Thickness=1.5
local cLines={}; local cStrokes={}
for i=1,4 do local f=Instance.new("Frame"); f.AnchorPoint=Vector2.new(.5,.5); f.BorderSizePixel=0; f.Parent=crossRoot; cLines[i]=f; local s=Instance.new("UIStroke"); s.Color=Color3.new(0,0,0); s.Thickness=1.5; s.Parent=f; cStrokes[i]=s end
local function applyCross()
    crossGui.Enabled=CROSS.enabled; if not CROSS.enabled then return end
    local col=RGB.crossColor; local th=math.max(1,CROSS.thick); local len=math.max(2,CROSS.len); local gap=math.max(0,CROSS.gap); local tr=1-math.clamp(CROSS.opacity,0,1); local ol=CROSS.outline
    local showDot=CROSS.style=="Dot" or CROSS.style=="CrossDot"
    local showCross=CROSS.style=="Cross" or CROSS.style=="CrossDot" or CROSS.style=="T"
    local hideUp=CROSS.style=="T"
    cDot.Visible=showDot; cDot.Size=UDim2.new(0,th+2,0,th+2); cDot.BackgroundColor3=col; cDot.BackgroundTransparency=tr; cdStroke.Enabled=ol and showDot
    cLines[1].Visible=showCross and not hideUp; cLines[1].Size=UDim2.new(0,th,0,len); cLines[1].Position=UDim2.new(.5,0,.5,-(gap+len/2)); cLines[1].BackgroundColor3=col; cLines[1].BackgroundTransparency=tr; cStrokes[1].Enabled=ol and showCross and not hideUp
    cLines[2].Visible=showCross; cLines[2].Size=UDim2.new(0,th,0,len); cLines[2].Position=UDim2.new(.5,0,.5,(gap+len/2)); cLines[2].BackgroundColor3=col; cLines[2].BackgroundTransparency=tr; cStrokes[2].Enabled=ol and showCross
    cLines[3].Visible=showCross; cLines[3].Size=UDim2.new(0,len,0,th); cLines[3].Position=UDim2.new(.5,-(gap+len/2),.5,0); cLines[3].BackgroundColor3=col; cLines[3].BackgroundTransparency=tr; cStrokes[3].Enabled=ol and showCross
    cLines[4].Visible=showCross; cLines[4].Size=UDim2.new(0,len,0,th); cLines[4].Position=UDim2.new(.5,(gap+len/2),.5,0); cLines[4].BackgroundColor3=col; cLines[4].BackgroundTransparency=tr; cStrokes[4].Enabled=ol and showCross
end
applyCross()
local fovCircle=newDraw("Circle",{Filled=false,Thickness=1,Color=Color3.fromRGB(255,255,255),Visible=false})

-- ══════════════════════════════════════════════════════════════════════
--  ГЛАВНЫЙ RENDER LOOP
-- ══════════════════════════════════════════════════════════════════════
RunService.RenderStepped:Connect(function(dt)
    rgbTick(dt)
    if CROSS.enabled then applyCross() end

    local vp=Camera.ViewportSize; local center=vp/2; local root=getRoot()
    fovCircle.Visible=AIM.enabled
    if AIM.enabled then fovCircle.Position=center; fovCircle.Radius=AIM.fov end

    local aimTarget,aimBestDist=nil,AIM.fov+1

    -- ── PLAYER ESP ───────────────────────────────────────────────
    local pColor=RGB.playerOn and RGB.playerColor or Color3.fromRGB(0,255,127)
    for plr,o in pairs(playerESP) do
        if not plr or not plr.Parent or plr==lp then hideP(o); continue end
        if PESP.teamCheck and plr.Team==lp.Team then hideP(o); continue end
        local char=plr.Character; if not char then hideP(o); continue end
        local hum=char:FindFirstChildOfClass("Humanoid"); local rp=char:FindFirstChild("HumanoidRootPart")
        if not hum or not rp or hum.Health<=0 then hideP(o); continue end
        if not root then hideP(o); continue end
        local dist=(rp.Position-root.Position).Magnitude
        if not PESP.enabled or dist>PESP.renderDist then hideP(o); continue end
        local sp,onScreen=Camera:WorldToViewportPoint(rp.Position)
        if not onScreen then hideP(o); continue end
        local spos=Vector2.new(sp.X,sp.Y)

        if AIM.enabled and AIM.players then
            local ap=char:FindFirstChild(AIM.part) or rp
            local pp=AP.predict and (ap.Position+rp.AssemblyLinearVelocity*AIM.predictFactor) or ap.Position
            local asp,avis=Camera:WorldToViewportPoint(pp)
            if avis then local sd=(Vector2.new(asp.X,asp.Y)-center).Magnitude; if sd<aimBestDist then aimBestDist=sd; aimTarget={pos=pp} end end
        end

        local bp,bs=getBBox(char); if not bp then hideP(o); continue end
        local col=pColor

        if PESP.box then
            o.BoxOut.Visible=true; o.BoxOut.Position=bp-Vector2.new(1,1); o.BoxOut.Size=bs+Vector2.new(2,2)
            o.Box.Visible=true; o.Box.Position=bp; o.Box.Size=bs; o.Box.Color=col
        else o.BoxOut.Visible=false; o.Box.Visible=false end
        if PESP.health then
            local ratio=math.clamp(hum.Health/math.max(hum.MaxHealth,1),0,1)
            local bw=4; local bx=bp.X-bw-2; local bh=bs.Y
            o.HPbg.Visible=true; o.HPbg.Position=Vector2.new(bx,bp.Y); o.HPbg.Size=Vector2.new(bw,bh)
            o.HPfill.Visible=true; o.HPfill.Position=Vector2.new(bx,bp.Y+bh*(1-ratio))
            o.HPfill.Size=Vector2.new(bw,bh*ratio); o.HPfill.Color=hpColor(ratio)
        else o.HPbg.Visible=false; o.HPfill.Visible=false end
        if PESP.name then o.Name.Visible=true; o.Name.Text=plr.DisplayName; o.Name.Color=col; o.Name.Position=Vector2.new(spos.X,bp.Y-16) else o.Name.Visible=false end
        if PESP.dist then o.Dist.Visible=true; o.Dist.Text=math.floor(dist).."m"; o.Dist.Color=Color3.fromRGB(180,180,180); o.Dist.Position=Vector2.new(spos.X,bp.Y+bs.Y+2) else o.Dist.Visible=false end
        if PESP.tracer then
            local foot,fv=Camera:WorldToViewportPoint(rp.Position-Vector3.new(0,3,0))
            if fv then o.Tracer.Visible=true; o.Tracer.From=Vector2.new(vp.X/2,vp.Y); o.Tracer.To=Vector2.new(foot.X,foot.Y); o.Tracer.Color=col else o.Tracer.Visible=false end
        else o.Tracer.Visible=false end
        if PESP.skeleton then
            for i,pair in ipairs(R15_BONES) do
                local l=o.Skel[i]; local sA,okA=boneScreen(char,pair[1]); local sB,okB=boneScreen(char,pair[2])
                if okA and okB then l.Visible=true; l.From=sA; l.To=sB; l.Color=col else l.Visible=false end
            end
        else for _,l in ipairs(o.Skel) do l.Visible=false end end
    end

    -- ── BOT ESP ──────────────────────────────────────────────────
    for model,b in pairs(botESP) do
        local o=b.obj; local data=b.data
        if not model or not model.Parent then hideB(o); continue end
        local hum=model:FindFirstChildOfClass("Humanoid"); local rp=model:FindFirstChild("HumanoidRootPart")
        if not hum or not rp or hum.Health<=0 then hideB(o); continue end
        if not root then hideB(o); continue end
        local dist=(rp.Position-root.Position).Magnitude
        if not BESP.enabled or dist>BESP.renderDist then hideB(o); continue end
        local sp,onScreen=Camera:WorldToViewportPoint(rp.Position)
        if not onScreen then hideB(o); continue end
        local spos=Vector2.new(sp.X,sp.Y)
        local col=RGB.botOn and RGB.botColor or data.color

        if AIM.enabled and AIM.bots then
            local ap=model:FindFirstChild(AIM.part) or rp
            local pp=AIM.predict and (ap.Position+rp.AssemblyLinearVelocity*AIM.predictFactor) or ap.Position
            local asp,avis=Camera:WorldToViewportPoint(pp)
            if avis then local sd=(Vector2.new(asp.X,asp.Y)-center).Magnitude; if sd<aimBestDist then aimBestDist=sd; aimTarget={pos=pp} end end
        end

        local bp,bs=getBBox(model); if not bp then hideB(o); continue end
        if BESP.box then
            o.BoxOut.Visible=true; o.BoxOut.Position=bp-Vector2.new(1,1); o.BoxOut.Size=bs+Vector2.new(2,2)
            o.Box.Visible=true; o.Box.Position=bp; o.Box.Size=bs; o.Box.Color=col
        else o.BoxOut.Visible=false; o.Box.Visible=false end
        if BESP.health then
            local ratio=math.clamp(hum.Health/math.max(data.hp,hum.MaxHealth,1),0,1)
            local bw=4; local bx=bp.X-bw-2; local bh=bs.Y
            o.HPbg.Visible=true; o.HPbg.Position=Vector2.new(bx,bp.Y); o.HPbg.Size=Vector2.new(bw,bh)
            o.HPfill.Visible=true; o.HPfill.Position=Vector2.new(bx,bp.Y+bh*(1-ratio))
            o.HPfill.Size=Vector2.new(bw,bh*ratio); o.HPfill.Color=hpColor(ratio)
        else o.HPbg.Visible=false; o.HPfill.Visible=false end
        if BESP.name then
            local icon=data.tier==4 and " ☠" or data.tier==3 and " ⚠" or ""
            o.Name.Visible=true; o.Name.Text=model.Name..icon; o.Name.Color=col; o.Name.Position=Vector2.new(spos.X,bp.Y-16)
        else o.Name.Visible=false end
        if BESP.dist then
            o.Dist.Visible=true; o.Dist.Text=math.floor(dist).."m  "..math.floor(hum.Health).."hp"
            o.Dist.Color=Color3.fromRGB(180,180,180); o.Dist.Position=Vector2.new(spos.X,bp.Y+bs.Y+2)
        else o.Dist.Visible=false end
        if BESP.tracer then
            local foot,fv=Camera:WorldToViewportPoint(rp.Position-Vector3.new(0,3,0))
            if fv then o.Tracer.Visible=true; o.Tracer.From=Vector2.new(vp.X/2,vp.Y); o.Tracer.To=Vector2.new(foot.X,foot.Y); o.Tracer.Color=col else o.Tracer.Visible=false end
        else o.Tracer.Visible=false end
        if BESP.skeleton then
            for i,pair in ipairs(R15_BONES) do
                local l=o.Skel[i]; local sA,okA=boneScreen(model,pair[1]); local sB,okB=boneScreen(model,pair[2])
                if okA and okB then l.Visible=true; l.From=sA; l.To=sB; l.Color=col else l.Visible=false end
            end
        else for _,l in ipairs(o.Skel) do l.Visible=false end end
    end

    -- ── SAFE AIM ─────────────────────────────────────────────────
    if AIM.enabled and aimTarget and root then
        Camera.CFrame=Camera.CFrame:Lerp(CFrame.lookAt(Camera.CFrame.Position,aimTarget.pos),AIM.smooth)
    end

    -- ── LOOT ESP ─────────────────────────────────────────────────
    if LOOT.enabled then
        for c,b in pairs(lootESP) do
            if b.hidden then b.lbl.Visible=false; b.line.Visible=false; continue end
            if not c or not c.Parent then b.lbl.Visible=false; b.line.Visible=false; continue end
            local primary=c.PrimaryPart or c:FindFirstChildWhichIsA("BasePart")
            if not primary or not root then b.lbl.Visible=false; b.line.Visible=false; continue end
            local dist=(primary.Position-root.Position).Magnitude
            if dist>LOOT.renderDist then b.lbl.Visible=false; b.line.Visible=false; continue end
            local sp2,on2=Camera:WorldToViewportPoint(primary.Position)
            if not on2 then b.lbl.Visible=false; b.line.Visible=false; continue end
            local tv,tp,items=readInv(c)
            if not LOOT.showEmpty and tv==0 and tp==0 then b.lbl.Visible=false; b.line.Visible=false; continue end
            local dn=c:GetAttribute("DisplayName") or c.Name; local col=lootColor(tv)
            b.lbl.Color=col; b.lbl.Text=getIcon(dn).." "..dn.."\n$"..tp.." ["..tv.."pts]"..(items~="" and "\n"..items or "")
            b.lbl.Position=Vector2.new(sp2.X,sp2.Y-10); b.lbl.Visible=true
            b.line.From=Vector2.new(vp.X/2,vp.Y); b.line.To=Vector2.new(sp2.X,sp2.Y); b.line.Color=col; b.line.Visible=true
        end
    else for _,b in pairs(lootESP) do b.lbl.Visible=false; b.line.Visible=false end end

    -- ── MINE ESP ─────────────────────────────────────────────────
    if MINE.enabled then
        local now=tick()
        if now-lastMineScan>=1.5 then
            lastMineScan=now; local newC={}
            if root then
                for _,obj in ipairs(Workspace:GetDescendants()) do
                    if (obj:IsA("Model") or obj:IsA("BasePart")) and isMine(obj.Name) then
                        local pos=obj:IsA("Model") and (function()
                            local ok2,p=pcall(function() return obj:GetPivot().Position end)
                            if ok2 then return p end; local pb=obj:FindFirstChildWhichIsA("BasePart",true); return pb and pb.Position
                        end)() or (obj:IsA("BasePart") and obj.Position)
                        if pos then local d=(pos-root.Position).Magnitude; if d<=MINE.maxDist then newC[obj]={pos=pos,dist=d,name=obj.Name} end end
                    end
                end
            end
            for obj in pairs(mineDraw) do if not newC[obj] then killMine(obj) end end
            mineCache=newC
        end
        local mc2=Color3.fromRGB(255,50,50)
        for obj,data in pairs(mineCache) do
            ensureMine(obj,mc2); local dd=mineDraw[obj]
            local msp,mon=w2s(data.pos+Vector3.new(0,.5,0))
            if mon then
                if CIRCLE_OK then dd.c.Position=msp; dd.c.Radius=7 else dd.c.Size=Vector2.new(14,14); dd.c.Position=Vector2.new(msp.X-7,msp.Y-7) end
                dd.c.Visible=true
                dd.l.Text=string.format("⚠ %s [%dm]",data.name,math.floor(data.dist)); dd.l.Position=Vector2.new(msp.X,msp.Y-20); dd.l.Visible=true
                dd.t.From=Vector2.new(vp.X/2,vp.Y); dd.t.To=msp; dd.t.Visible=true
            else dd.c.Visible=false; dd.l.Visible=false; dd.t.Visible=false end
        end
    else for _,dd in pairs(mineDraw) do dd.c.Visible=false; dd.l.Visible=false; dd.t.Visible=false end end

    -- ── RADAR ────────────────────────────────────────────────────
    radarGui.Enabled=RADAR.enabled; if RADAR.enabled then safe(updateRadar) end

    -- ── PLAYER MODS keepalive ────────────────────────────────────
    if MODS.enabled then
        local mc3=lp.Character; local h3=mc3 and mc3:FindFirstChildOfClass("Humanoid")
        if h3 then
            if h3.WalkSpeed~=MODS.walkSpeed then h3.WalkSpeed=MODS.walkSpeed end
            if h3.JumpPower~=MODS.jumpPower then h3.JumpPower=MODS.jumpPower end
        end
    end
end)

-- ══════════════════════════════════════════════════════════════════════
--  СБОРКА ВКЛАДОК
-- ══════════════════════════════════════════════════════════════════════

-- ── 🎯 COMBAT ─────────────────────────────────────────────────────
local CT=AddTab("🎯","AIM")
local aimSec=CT:AddSection("Safe Aim")
aimSec:AddToggle("aim_on","Включить Safe Aim",false,function(s) AIM.enabled=s end)
aimSec:AddSlider("aim_smooth","Плавность",1,99,88,function(v) AIM.smooth=(100-v)/100 end)
aimSec:AddSlider("aim_fov","FOV (px)",30,400,180,"px",function(v) AIM.fov=v end)
aimSec:AddDropdown("aim_part","Часть тела",{"Head","UpperTorso","HumanoidRootPart"},"Head",function(v) AIM.part=v end)
aimSec:AddToggle("aim_bots","Цель: NPC",true,function(s) AIM.bots=s end)
aimSec:AddToggle("aim_plrs","Цель: Игроки",false,function(s) AIM.players=s end)
aimSec:AddToggle("aim_pred","Предсказание",true,function(s) AIM.predict=s end)
aimSec:AddSlider("aim_predf","Сила предсказания",0,20,8,function(v) AIM.predictFactor=v/100 end)

-- ── 👁 ESP ────────────────────────────────────────────────────────
local ET=AddTab("👁","ESP")
local pespSec=ET:AddSection("Игроки (Player ESP)")
pespSec:AddToggle("pesp_on","Включить",true,function(s) PESP.enabled=s end)
pespSec:AddToggle("pesp_box","Рамка",true,function(s) PESP.box=s end)
pespSec:AddToggle("pesp_hp","Здоровье",true,function(s) PESP.health=s end)
pespSec:AddToggle("pesp_name","Имя",true,function(s) PESP.name=s end)
pespSec:AddToggle("pesp_dist","Дистанция",true,function(s) PESP.dist=s end)
pespSec:AddToggle("pesp_trac","Трейсер",true,function(s) PESP.tracer=s end)
pespSec:AddToggle("pesp_skel","Скелет",false,function(s) PESP.skeleton=s end)
pespSec:AddSlider("pesp_rd","Макс. дист.",100,2000,500,"st",function(v) PESP.renderDist=v end)
-- RGB игроков
local rgbPSec=ET:AddSection("🌈 RGB Игроки")
rgbPSec:AddToggle("rgb_p_on","RGB Цикл",false,function(s) RGB.playerOn=s end)
rgbPSec:AddSlider("rgb_p_spd","Скорость RGB",1,20,5,function(v) RGB.playerSpeed=v end)
rgbPSec:AddColorRow("Текущий цвет",function() return RGB.playerColor end, function()
    if not RGB.playerOn then local h,sv,v2=RGB.playerColor:ToHSV(); h=(h+0.1)%1; RGB.playerColor=Color3.fromHSV(h,sv,v2) end
end)

local bespSec=ET:AddSection("Враждебные NPC (Bot ESP)")
bespSec:AddToggle("besp_on","Включить",true,function(s) BESP.enabled=s end)
bespSec:AddToggle("besp_box","Рамка (tier-цвет)",true,function(s) BESP.box=s end)
bespSec:AddToggle("besp_hp","Здоровье",true,function(s) BESP.health=s end)
bespSec:AddToggle("besp_name","Имя + ☠/⚠",true,function(s) BESP.name=s end)
bespSec:AddToggle("besp_dist","Дист + HP",true,function(s) BESP.dist=s end)
bespSec:AddToggle("besp_trac","Трейсер",true,function(s) BESP.tracer=s end)
bespSec:AddToggle("besp_skel","Скелет",false,function(s) BESP.skeleton=s end)
bespSec:AddSlider("besp_rd","Макс. дист.",100,1500,400,"st",function(v) BESP.renderDist=v end)
-- RGB NPC
local rgbNSec=ET:AddSection("🌈 RGB NPC")
rgbNSec:AddToggle("rgb_n_on","RGB Цикл",false,function(s) RGB.botOn=s end)
rgbNSec:AddSlider("rgb_n_spd","Скорость RGB",1,20,5,function(v) RGB.botSpeed=v end)
rgbNSec:AddColorRow("Текущий цвет",function() return RGB.botColor end, function()
    if not RGB.botOn then local h,sv,v2=RGB.botColor:ToHSV(); h=(h+0.1)%1; RGB.botColor=Color3.fromHSV(h,sv,v2) end
end)

-- ── 📦 LOOT ───────────────────────────────────────────────────────
local LT=AddTab("📦","LOOT")
local lootSec=LT:AddSection("Loot ESP")
lootSec:AddToggle("loot_on","Включить Loot ESP",false,function(s) LOOT.enabled=s end)
lootSec:AddToggle("loot_empty","Показать пустые",false,function(s) LOOT.showEmpty=s end)
lootSec:AddSlider("loot_dist","Макс. дист.",50,800,300,"m",function(v) LOOT.renderDist=v end)
lootSec:AddButton("🔄 Пересканировать",function() task.spawn(scanLoot); Notify("📦","Loot ESP","Пересканирование...",2) end)

-- ── 🧍 PLAYER ─────────────────────────────────────────────────────
local PT=AddTab("🧍","MODS")
local modsSec=PT:AddSection("Параметры игрока")
modsSec:AddToggle("mods_on","Применить моды",false,function(s) MODS.enabled=s; if s then applyMods(lp.Character) else restoreMods() end end)
modsSec:AddSlider("mods_ws","WalkSpeed",16,100,16,function(v) MODS.walkSpeed=v; if MODS.enabled then applyMods(lp.Character) end end)
modsSec:AddSlider("mods_jp","JumpPower",50,250,50,function(v) MODS.jumpPower=v; if MODS.enabled then applyMods(lp.Character) end end)
modsSec:AddToggle("mods_inf","Infinite Jump",false,function(s) MODS.infiniteJump=s; setupInfJump(s) end)
modsSec:AddToggle("mods_fog","No Fog",false,function(s) setNoFog(s) end)
modsSec:AddToggle("mods_grass","No Grass",false,function(s) setNoGrass(s) end)
modsSec:AddButton("🔄 Сбросить всё",function() MODS.enabled=false; restoreMods(); setupInfJump(false); setNoFog(false); setNoGrass(false); Notify("🧍","Mods","Сброшено.",2) end)
local mineSec=PT:AddSection("⚠ Mine/Trap Detector")
mineSec:AddToggle("mine_on","Мины / Ловушки ESP",false,function(s) MINE.enabled=s end)
mineSec:AddSlider("mine_dist","Макс. дист.",20,500,200,"m",function(v) MINE.maxDist=v end)

-- ── 🗺 RADAR ──────────────────────────────────────────────────────
local RT=AddTab("🗺","RADAR")
local radarSec=RT:AddSection("Мини-карта")
radarSec:AddToggle("radar_on","Включить радар",false,function(s) RADAR.enabled=s; radarGui.Enabled=s end)
radarSec:AddToggle("radar_npc","Показать NPC",true,function(s) RADAR.showNPC=s end)
radarSec:AddToggle("radar_plr","Показать игроков",true,function(s) RADAR.showPlayers=s end)
radarSec:AddSlider("radar_r","Радиус мира",50,400,120,"st",function(v) RADAR.radius=v end)

-- ── ✨ VISUAL ─────────────────────────────────────────────────────
local VT=AddTab("✨","VISUAL")
local lightSec=VT:AddSection("Освещение")
lightSec:AddToggle("fb_on","Fullbright",false,function(s) LIGHT.fullbright=s; applyFB(s) end)
lightSec:AddButton("🌅 Рассвет 06:00",function() Lighting.ClockTime=6; Notify("✨","Lighting","Рассвет.",2) end)
lightSec:AddButton("☀ Полдень 14:00",function() Lighting.ClockTime=14; Notify("✨","Lighting","Полдень.",2) end)
lightSec:AddButton("🌙 Ночь 00:00",function() Lighting.ClockTime=0; Notify("✨","Lighting","Ночь.",2) end)
lightSec:AddButton("🔄 Восстановить",function() LIGHT.fullbright=false; applyFB(false); Notify("✨","Lighting","Восстановлено.",2) end)

local crossSec=VT:AddSection("Прицел")
crossSec:AddToggle("cross_on","Включить прицел",true,function(s) CROSS.enabled=s; applyCross() end)
crossSec:AddDropdown("cross_sty","Стиль",{"Dot","Cross","CrossDot","T"},"Dot",function(v) CROSS.style=v; applyCross() end)
crossSec:AddSlider("cross_th","Толщина",1,8,2,function(v) CROSS.thick=v; applyCross() end)
crossSec:AddSlider("cross_ln","Длина",2,30,8,function(v) CROSS.len=v; applyCross() end)
crossSec:AddSlider("cross_gp","Зазор",0,20,4,function(v) CROSS.gap=v; applyCross() end)
crossSec:AddSlider("cross_op","Opacity %",10,100,100,"%",function(v) CROSS.opacity=v/100; applyCross() end)
crossSec:AddToggle("cross_ol","Обводка",true,function(s) CROSS.outline=s; applyCross() end)
-- RGB прицела
local rgbCSec=VT:AddSection("🌈 RGB Прицел")
rgbCSec:AddToggle("rgb_c_on","RGB Прицел",false,function(s) RGB.crossOn=s end)
rgbCSec:AddSlider("rgb_c_spd","Скорость RGB",1,20,5,function(v) RGB.crossSpeed=v end)
rgbCSec:AddColorRow("Текущий цвет",function() return RGB.crossColor end, function()
    if not RGB.crossOn then local h,sv,v2=RGB.crossColor:ToHSV(); h=(h+0.1)%1; RGB.crossColor=Color3.fromHSV(h,sv,v2) end
end)
crossSec:AddButton("● Dot",function() CROSS.style="Dot"; CROSS.thick=4; CROSS.gap=0; CROSS.len=0; CROSS.opacity=1; applyCross() end)
crossSec:AddButton("+ Cross",function() CROSS.style="Cross"; CROSS.thick=1; CROSS.gap=4; CROSS.len=10; CROSS.opacity=1; applyCross() end)
crossSec:AddButton("⊙ CrossDot",function() CROSS.style="CrossDot"; CROSS.thick=1; CROSS.gap=3; CROSS.len=8; CROSS.opacity=1; applyCross() end)

-- ── ⚙ SETTINGS ───────────────────────────────────────────────────
local ST=AddTab("⚙","SET")
local themeSec=ST:AddSection("Тема оформления")
themeSec:AddDropdown("theme","Тема",{"Cyber","Neon","Ember"},"Cyber",function(v)
    if Themes[v] then
        T=Themes[v]
        Main.BackgroundColor3=T.Bg; Main.BackgroundTransparency=T.BgTr
        mainStroke.Color=T.Sep; mainStroke.Transparency=T.SepTr
        TopBar.BackgroundColor3=T.Card; Sidebar.BackgroundColor3=T.Card
        accLine.BackgroundColor3=T.A1; logoIcon.ImageColor3=T.A1; titleLbl.TextColor3=T.Text
        orb1.ImageColor3=T.A1; orb2.ImageColor3=T.A2
        floatBtn.BackgroundColor3=T.A1; rs2.Color=T.A1
        accGrad.Color=ColorSequence.new{ColorSequenceKeypoint.new(0,T.A1),ColorSequenceKeypoint.new(1,T.A2)}
        Notify("⚙","Тема",v.." применена.",2)
    end
end)
local keySec=ST:AddSection("Управление")
keySec:AddButton("💾 Сохранить конфиг",function() SaveCFG(); Notify("⚙","Конфиг","Сохранён.",2) end)
keySec:AddButton("🗑 Сбросить конфиг",function()
    if writefile then pcall(function() writefile(CFG_FILE,"{}") end); CFG={}; Notify("⚙","Конфиг","Сброшен. Перезапусти скрипт.",3) end
end)
keySec:AddButton("K — Показать/Скрыть GUI",function() setVis(hidden,true) end)

-- ══════════════════════════════════════════════════════════════════════
--  CLEANUP
-- ══════════════════════════════════════════════════════════════════════
lp.AncestryChanged:Connect(function()
    applyFB(false); restoreMods(); setupInfJump(false); setNoFog(false); setNoGrass(false)
    for p in pairs(playerESP) do removePlayerESP(p) end
    for m in pairs(botESP)    do removeBotESP(m)    end
    for c in pairs(lootESP)   do removeLoot(c)      end
    for obj in pairs(mineDraw) do killMine(obj) end
    fovCircle.Visible=false
    if SG and SG.Parent then SG:Destroy() end
    if crossGui and crossGui.Parent then crossGui:Destroy() end
    if radarGui and radarGui.Parent then radarGui:Destroy() end
end)

-- ══════════════════════════════════════════════════════════════════════
--  ЗАПУСК
-- ══════════════════════════════════════════════════════════════════════
setVis(true)
task.wait(0.4)
Notify("⚡","AlenaSakaji V7","Все модули готовы — Aim · ESP · RGB · Radar · Mine",5)
