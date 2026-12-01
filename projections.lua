--[[
╔══════════════════════════════════════════════════════════════════╗
║           haXLite v3.0 — Project Delta                          ║
║   Delta Executor Android · iQOO Neo 10                          ║
║   Layout: Sidebar иконки → Контент справа                       ║
║                                                                  ║
║   ФИЧИ v3.0:                                                     ║
║   AIM: Silent Aim, Aimbot, Prediction, FOV, Smoothing           ║
║   ESP: Players/NPC/Loot/Vehicle/Corpse/Mine/Extraction          ║
║   VISUAL: Fullbright, XHair, NoFog, NoRecoil, Chams            ║
║   MOVEMENT: WalkSpeed, JumpPower, Fly, NoClip, SpiderClimb      ║
║   PLAYER: Godmode stub, InfStamina, Invisible stub              ║
║   STAFF: Detect, Alert, Stealth, AutoDisable                    ║
║   RADAR: MiniMap с точками игроков                              ║
║   INFO: Server, Target, LootZones, EventLog                     ║
║   CONFIG: Themes × 6, Slots × 3, Opacity                       ║
╚══════════════════════════════════════════════════════════════════╝
]]

-- ═══════════════════════════════════════════════════════════════
-- SERVICES
-- ═══════════════════════════════════════════════════════════════
local Players         = game:GetService("Players")
local RunService      = game:GetService("RunService")
local UserInputService= game:GetService("UserInputService")
local TweenService    = game:GetService("TweenService")
local CoreGui         = game:GetService("CoreGui")
local Workspace       = game:GetService("Workspace")
local Lighting        = game:GetService("Lighting")
local Camera          = Workspace.CurrentCamera
local LP              = Players.LocalPlayer
local LChar           = LP.Character or LP.CharacterAdded:Wait()

-- ═══════════════════════════════════════════════════════════════
-- CLEANUP
-- ═══════════════════════════════════════════════════════════════
for _,v in ipairs({"haXLite_v3","haXLite_HL3"}) do
    if CoreGui:FindFirstChild(v) then CoreGui[v]:Destroy() end
    if Workspace:FindFirstChild(v) then Workspace[v]:Destroy() end
end

-- ═══════════════════════════════════════════════════════════════
-- STATE
-- ═══════════════════════════════════════════════════════════════
local S = {
    -- AIM
    silentAim=false, aimbot=false, teamCheck=true,
    smoothing=22, fov=130, btnSize=78,
    targetPart="Head", prediction=false,
    noRecoil=false, noSpread=false, instantBullet=false,
    -- ESP
    espPlr=false, espNPC=false, espLoot=false, espVeh=false,
    espCorpse=false, espMine=false, espExtract=false,
    box=true, nickname=true, dist=true, hp=true,
    tracer=false, skel=false, chams=false,
    espFill=0.55, maxDist=500,
    rgb=false, rgbSpeed=2,
    espColor=Color3.fromRGB(0,229,255),
    -- VISUAL
    fb=false, noFog=false,
    xh=false, xhStyle="Cross", xhSize=12, xhThick=2,
    xhColor=Color3.fromRGB(255,255,255),
    xhDot=false,
    -- MOVEMENT
    walkSpeed=false, wsValue=22,
    jumpPower=false, jpValue=50,
    fly=false, noClip=false, spiderClimb=false,
    -- PLAYER
    godMode=false, infStamina=false, invisible=false,
    -- STAFF
    stf=false, stfAlert=false, autoDis=false, stealth=false,
    -- RADAR
    radar=false, radarRange=150,
    -- UI
    opacity=100, theme="Cyan", aborder=true,
    -- CONFIG
    slots={{name="Default",saved=false},{name="Пусто",saved=false},{name="Пусто",saved=false}},
    activeSlot=1,
}

-- ═══════════════════════════════════════════════════════════════
-- THEMES
-- ═══════════════════════════════════════════════════════════════
local T={
    Cyan   ={a=Color3.fromRGB(0,229,255),  a2=Color3.fromRGB(100,60,255),
             bg=Color3.fromRGB(5,7,13),   b1=Color3.fromRGB(9,12,21),
             b2=Color3.fromRGB(13,17,30), b3=Color3.fromRGB(18,23,40),
             tx=Color3.fromRGB(210,228,248), mu=Color3.fromRGB(50,65,100)},
    Hacker ={a=Color3.fromRGB(50,255,15),  a2=Color3.fromRGB(0,195,70),
             bg=Color3.fromRGB(3,7,3),    b1=Color3.fromRGB(5,12,5),
             b2=Color3.fromRGB(8,18,8),   b3=Color3.fromRGB(12,25,12),
             tx=Color3.fromRGB(180,245,180),mu=Color3.fromRGB(40,80,40)},
    Violet ={a=Color3.fromRGB(210,0,255),  a2=Color3.fromRGB(80,0,255),
             bg=Color3.fromRGB(7,3,13),   b1=Color3.fromRGB(12,5,22),
             b2=Color3.fromRGB(17,8,33),  b3=Color3.fromRGB(24,12,46),
             tx=Color3.fromRGB(230,210,255),mu=Color3.fromRGB(70,40,110)},
    Crimson={a=Color3.fromRGB(255,28,65),  a2=Color3.fromRGB(255,95,0),
             bg=Color3.fromRGB(11,3,5),   b1=Color3.fromRGB(20,5,9),
             b2=Color3.fromRGB(30,7,14),  b3=Color3.fromRGB(42,10,20),
             tx=Color3.fromRGB(255,215,220),mu=Color3.fromRGB(90,35,45)},
    Ice    ={a=Color3.fromRGB(90,205,255), a2=Color3.fromRGB(0,155,255),
             bg=Color3.fromRGB(3,7,13),   b1=Color3.fromRGB(5,12,22),
             b2=Color3.fromRGB(8,18,34),  b3=Color3.fromRGB(12,25,48),
             tx=Color3.fromRGB(210,235,255),mu=Color3.fromRGB(40,70,110)},
    Gold   ={a=Color3.fromRGB(255,205,45), a2=Color3.fromRGB(255,125,0),
             bg=Color3.fromRGB(11,8,2),   b1=Color3.fromRGB(20,14,3),
             b2=Color3.fromRGB(30,21,5),  b3=Color3.fromRGB(42,29,7),
             tx=Color3.fromRGB(255,240,200),mu=Color3.fromRGB(100,75,20)},
}
local function th() return T[S.theme] or T.Cyan end

-- ═══════════════════════════════════════════════════════════════
-- INSTANCE HELPER
-- ═══════════════════════════════════════════════════════════════
local function N(c,p) local o=Instance.new(c); for k,v in pairs(p or {}) do o[k]=v end; return o end
local function Tw(o,pr,t,s,d)
    TweenService:Create(o,TweenInfo.new(t or .16,s or Enum.EasingStyle.Quad,d or Enum.EasingDirection.Out),pr):Play()
end
local function Cr(r,p) local c=N("UICorner",{CornerRadius=UDim.new(0,r)}); c.Parent=p; return c end
local function St(c,t,tr,p) local s=N("UIStroke",{Color=c,Thickness=t,Transparency=tr or 0}); s.Parent=p; return s end
local function Pd(l,r,t,b,p) local u=N("UIPadding",{PaddingLeft=UDim.new(0,l),PaddingRight=UDim.new(0,r),PaddingTop=UDim.new(0,t),PaddingBottom=UDim.new(0,b)}); u.Parent=p; return u end
local function LL(fd,ha,va,pad,so,p)
    local l=N("UIListLayout",{FillDirection=fd or Enum.FillDirection.Vertical,
        HorizontalAlignment=ha or Enum.HorizontalAlignment.Center,
        VerticalAlignment=va or Enum.VerticalAlignment.Top,
        Padding=UDim.new(0,pad or 0),SortOrder=so or Enum.SortOrder.LayoutOrder})
    l.Parent=p; return l
end

-- ═══════════════════════════════════════════════════════════════
-- ROOT SCREENGUI
-- ═══════════════════════════════════════════════════════════════
local SG=N("ScreenGui",{Name="haXLite_v3",ResetOnSpawn=false,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling,DisplayOrder=999,Parent=CoreGui})

-- ═══════════════════════════════════════════════════════════════
-- DIMENSIONS
-- ═══════════════════════════════════════════════════════════════
local NAV=68
local CON=350
local WW=NAV+CON   -- 418
local WH=560
local HH=54

-- ═══════════════════════════════════════════════════════════════
-- MAIN WINDOW
-- ═══════════════════════════════════════════════════════════════
local Win=N("Frame",{Name="Win",Size=UDim2.new(0,WW,0,WH),
    Position=UDim2.new(.5,-WW/2,.5,-WH/2),
    BackgroundColor3=th().bg,BorderSizePixel=0,ZIndex=10,Parent=SG})
Cr(18,Win)
local WinStroke=St(th().a,1.5,.5,Win)

-- ── HEADER ──────────────────────────────────────────────────
local Hdr=N("Frame",{Size=UDim2.new(1,0,0,HH),BackgroundColor3=th().b1,
    BorderSizePixel=0,ZIndex=11,Parent=Win})
Cr(18,Hdr)
N("Frame",{Size=UDim2.new(1,0,0,18),Position=UDim2.new(0,0,1,-18),
    BackgroundColor3=th().b1,BorderSizePixel=0,ZIndex=11,Parent=Hdr})
-- separator line
N("Frame",{Size=UDim2.new(1,0,0,1),Position=UDim2.new(0,0,1,-1),
    BackgroundColor3=th().b3,BorderSizePixel=0,ZIndex=12,Parent=Hdr})

-- Logo
local LogoBg=N("Frame",{Size=UDim2.new(0,36,0,36),Position=UDim2.new(0,12,0.5,-18),
    BackgroundColor3=th().b3,BorderSizePixel=0,ZIndex=12,Parent=Hdr})
Cr(10,LogoBg); St(th().a,1.5,.3,LogoBg)
N("TextLabel",{Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,
    Text="hX",TextColor3=th().a,TextSize=14,Font=Enum.Font.GothamBold,ZIndex=13,Parent=LogoBg})

N("TextLabel",{Size=UDim2.new(0,180,0,20),Position=UDim2.new(0,56,0,8),
    BackgroundTransparency=1,Text="haXLite v3.0",
    TextColor3=th().tx,TextSize=15,Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left,ZIndex=12,Parent=Hdr})
N("TextLabel",{Size=UDim2.new(0,230,0,13),Position=UDim2.new(0,56,0,27),
    BackgroundTransparency=1,Text="Project Delta  ·  Delta Executor Android",
    TextColor3=th().mu,TextSize=9,Font=Enum.Font.Gotham,
    TextXAlignment=Enum.TextXAlignment.Left,ZIndex=12,Parent=Hdr})

-- Header badges
local function mkHBadge(txt,xo,col)
    local b=N("TextButton",{Size=UDim2.new(0,28,0,28),Position=UDim2.new(1,xo,0.5,-14),
        BackgroundColor3=th().b3,BorderSizePixel=0,Text=txt,
        TextColor3=col or th().mu,TextSize=14,Font=Enum.Font.GothamBold,ZIndex=13,Parent=Hdr})
    Cr(9,b); return b
end
local BClose=mkHBadge("✕",-40)
local BMin  =mkHBadge("−",-74)

-- Status pills
local PRow=N("Frame",{Size=UDim2.new(0,0,0,22),Position=UDim2.new(0,310,0.5,-11),
    BackgroundTransparency=1,AutomaticSize=Enum.AutomaticSize.X,ZIndex=12,Parent=Hdr})
LL(Enum.FillDirection.Horizontal,Enum.HorizontalAlignment.Left,Enum.VerticalAlignment.Center,4,nil,PRow)

local PILL_DEF={
    {id="aim",lb="AIM"},{id="esp",lb="ESP"},{id="move",lb="MOV"},
    {id="xh",lb="XH"},{id="safe",lb="SAFE"}
}
local Pills={}
for _,pd in ipairs(PILL_DEF) do
    local pf=N("Frame",{Size=UDim2.new(0,36,0,18),BackgroundColor3=th().b3,BorderSizePixel=0,ZIndex=13,Parent=PRow})
    Cr(9,pf)
    local pl=N("TextLabel",{Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,
        Text=pd.lb,TextColor3=th().mu,TextSize=8,Font=Enum.Font.GothamBold,ZIndex=14,Parent=pf})
    Pills[pd.id]={f=pf,l=pl}
end

local function pill(id,on,clr)
    local p=Pills[id]; if not p then return end
    local c=clr or th().a
    if on then
        local r,g,b=math.floor(c.R*255),math.floor(c.G*255),math.floor(c.B*255)
        p.f.BackgroundColor3=Color3.fromRGB(math.floor(r*.1),math.floor(g*.1),math.floor(b*.1))
        p.l.TextColor3=c
        local ex=p.f:FindFirstChildOfClass("UIStroke"); if ex then ex:Destroy() end
        St(c,1,.35,p.f)
    else
        p.f.BackgroundColor3=th().b3
        p.l.TextColor3=th().mu
        local ex=p.f:FindFirstChildOfClass("UIStroke"); if ex then ex:Destroy() end
    end
end

-- ═══════════════════════════════════════════════════════════════
-- LEFT NAV PANEL
-- ═══════════════════════════════════════════════════════════════
local Nav=N("Frame",{Name="Nav",Size=UDim2.new(0,NAV,1,-HH),Position=UDim2.new(0,0,0,HH),
    BackgroundColor3=th().b1,BorderSizePixel=0,ZIndex=11,Parent=Win})
N("Frame",{Size=UDim2.new(0,1,1,0),Position=UDim2.new(1,-1,0,0),
    BackgroundColor3=th().b3,BorderSizePixel=0,ZIndex=12,Parent=Nav})
N("Frame",{Size=UDim2.new(0,18,0,18),Position=UDim2.new(0,0,1,-18),
    BackgroundColor3=th().b1,BorderSizePixel=0,ZIndex=12,Parent=Nav})
LL(Enum.FillDirection.Vertical,Enum.HorizontalAlignment.Center,Enum.VerticalAlignment.Top,3,nil,Nav)
Pd(0,0,10,0,Nav)

-- ═══════════════════════════════════════════════════════════════
-- CONTENT PANEL
-- ═══════════════════════════════════════════════════════════════
local Con=N("Frame",{Name="Con",Size=UDim2.new(0,CON,1,-HH),Position=UDim2.new(0,NAV,0,HH),
    BackgroundColor3=th().bg,BorderSizePixel=0,ZIndex=11,Parent=Win})
Cr(18,Con)
N("Frame",{Size=UDim2.new(0,18,0,18),BackgroundColor3=th().bg,BorderSizePixel=0,ZIndex=12,Parent=Con})
N("Frame",{Size=UDim2.new(0,18,0,18),Position=UDim2.new(0,0,1,-18),
    BackgroundColor3=th().bg,BorderSizePixel=0,ZIndex=12,Parent=Con})

-- ═══════════════════════════════════════════════════════════════
-- TABS
-- ═══════════════════════════════════════════════════════════════
local TABS={
    {id="combat",  ic="⊕", lb="AIM"},
    {id="esp",     ic="◎", lb="ESP"},
    {id="visual",  ic="◈", lb="VFX"},
    {id="movement",ic="▶", lb="MOVE"},
    {id="player",  ic="◉", lb="PLAYER"},
    {id="staff",   ic="⊛", lb="STAFF"},
    {id="radar",   ic="◭", lb="RADAR"},
    {id="info",    ic="◫", lb="INFO"},
    {id="config",  ic="⊙", lb="CFG"},
}

local TabBtns={}
local Pages={}
local ActiveTab="combat"

for _,td in ipairs(TABS) do
    local sc=N("ScrollingFrame",{Name="page_"..td.id,
        Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,
        ScrollBarThickness=3,ScrollBarImageColor3=th().a,
        ScrollingDirection=Enum.ScrollingDirection.Y,
        BorderSizePixel=0,Visible=false,ZIndex=13,Parent=Con})
    LL(Enum.FillDirection.Vertical,Enum.HorizontalAlignment.Center,Enum.VerticalAlignment.Top,6,nil,sc)
    Pd(10,10,10,14,sc)
    Pages[td.id]=sc
end

local function setTab(id)
    ActiveTab=id
    for tid,page in pairs(Pages) do page.Visible=(tid==id) end
    for tid,btn in pairs(TabBtns) do
        local on=(tid==id)
        local ic=btn:FindFirstChild("ic"); local lb=btn:FindFirstChild("lb")
        if on then
            Tw(btn,{BackgroundColor3=Color3.fromRGB(
                math.floor(th().a.R*255*.13),
                math.floor(th().a.G*255*.13),
                math.floor(th().a.B*255*.13))})
            if ic then ic.TextColor3=th().a end
            if lb then lb.TextColor3=th().a end
            local ex=btn:FindFirstChildOfClass("UIStroke"); if ex then ex:Destroy() end
            St(th().a,1.5,.4,btn)
        else
            btn.BackgroundTransparency=1; btn.BackgroundColor3=Color3.new(0,0,0)
            if ic then ic.TextColor3=th().mu end
            if lb then lb.TextColor3=th().mu end
            local ex=btn:FindFirstChildOfClass("UIStroke"); if ex then ex:Destroy() end
        end
    end
end

for _,td in ipairs(TABS) do
    local btn=N("TextButton",{Name="nb_"..td.id,Size=UDim2.new(0,56,0,58),
        BackgroundTransparency=1,Text="",BorderSizePixel=0,ZIndex=13,Parent=Nav})
    Cr(13,btn)
    local ic=N("TextLabel",{Name="ic",Size=UDim2.new(1,0,0,32),Position=UDim2.new(0,0,0,6),
        BackgroundTransparency=1,Text=td.ic,TextColor3=th().mu,
        TextSize=22,Font=Enum.Font.GothamBold,ZIndex=14,Parent=btn})
    local lb=N("TextLabel",{Name="lb",Size=UDim2.new(1,0,0,13),Position=UDim2.new(0,0,0,38),
        BackgroundTransparency=1,Text=td.lb,TextColor3=th().mu,
        TextSize=7.5,Font=Enum.Font.GothamBold,ZIndex=14,Parent=btn})
    TabBtns[td.id]=btn
    btn.MouseButton1Click:Connect(function() setTab(td.id) end)
end

-- ═══════════════════════════════════════════════════════════════
-- TOAST
-- ═══════════════════════════════════════════════════════════════
local TH=N("Frame",{Size=UDim2.new(0,320,0,200),Position=UDim2.new(.5,-160,1,-210),
    BackgroundTransparency=1,ZIndex=500,Parent=SG})
LL(Enum.FillDirection.Vertical,Enum.HorizontalAlignment.Center,Enum.VerticalAlignment.Bottom,4,nil,TH)

local function toast(ic,msg,dur,isW)
    dur=dur or 1.8
    local t=N("Frame",{Size=UDim2.new(0,308,0,38),BackgroundColor3=th().b2,
        BorderSizePixel=0,ZIndex=501,Parent=TH})
    Cr(11,t)
    local c=isW and Color3.fromRGB(255,30,70) or th().a
    St(c,1,.5,t)
    N("TextLabel",{Size=UDim2.new(1,-16,1,0),Position=UDim2.new(0,8,0,0),
        BackgroundTransparency=1,Text=ic.."  "..msg,TextColor3=th().tx,
        TextSize=11.5,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,
        ZIndex=502,Parent=t})
    local bar=N("Frame",{Size=UDim2.new(1,0,0,2),Position=UDim2.new(0,0,1,-2),
        BackgroundColor3=c,BorderSizePixel=0,ZIndex=503,Parent=t})
    Cr(2,bar)
    Tw(bar,{Size=UDim2.new(0,0,0,2)},dur-.12)
    task.delay(dur,function()
        Tw(t,{BackgroundTransparency=1,Size=UDim2.new(0,308,0,0)},.14)
        task.delay(.15,function() t:Destroy() end)
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- EVENT LOG
-- ═══════════════════════════════════════════════════════════════
local EventLog={}
local EventLogFrame=nil -- will be set when INFO page is built

local function addLog(type,msg)
    local t=os.date("%H:%M:%S")
    local entry={tp=type,msg=msg,time=t}
    table.insert(EventLog,1,entry)
    if #EventLog>40 then table.remove(EventLog) end
    if EventLogFrame then
        EventLogFrame:ClearAllChildren()
        LL(Enum.FillDirection.Vertical,Enum.HorizontalAlignment.Left,Enum.VerticalAlignment.Top,2,nil,EventLogFrame)
        for _,e in ipairs(EventLog) do
            local c=th().mu
            if e.tp=="ok" then c=Color3.fromRGB(0,200,80)
            elseif e.tp=="warn" then c=Color3.fromRGB(255,200,0)
            elseif e.tp=="err" then c=Color3.fromRGB(255,30,70) end
            N("TextLabel",{Size=UDim2.new(1,0,0,16),BackgroundTransparency=1,
                Text="["..e.time.."] "..e.msg,TextColor3=c,
                TextSize=9,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,
                ZIndex=15,Parent=EventLogFrame})
        end
        EventLogFrame.CanvasSize=UDim2.new(0,0,0,#EventLog*18+4)
    end
end

-- ═══════════════════════════════════════════════════════════════
-- UI COMPONENTS
-- ═══════════════════════════════════════════════════════════════
local TogRefs={}

local function secLbl(pg,txt)
    local f=N("Frame",{Size=UDim2.new(1,0,0,24),BackgroundTransparency=1,ZIndex=14,Parent=pg})
    N("TextLabel",{Size=UDim2.new(1,-16,1,0),BackgroundTransparency=1,Text=txt,
        TextColor3=th().a,TextSize=9,Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=f})
    N("Frame",{Size=UDim2.new(1,0,0,1),Position=UDim2.new(0,0,1,-1),
        BackgroundColor3=th().a,BackgroundTransparency=.8,BorderSizePixel=0,ZIndex=15,Parent=f})
    return f
end

local function addToggle(pg,ic,lb,desc,key,pillId,cb)
    local row=N("Frame",{Size=UDim2.new(1,0,0,52),BackgroundColor3=th().b1,
        BorderSizePixel=0,ZIndex=14,Parent=pg})
    Cr(11,row)
    -- left accent
    local acBar=N("Frame",{Size=UDim2.new(0,3,0,28),Position=UDim2.new(0,0,0.5,-14),
        BackgroundColor3=th().a,BorderSizePixel=0,
        BackgroundTransparency=S[key] and 0 or 1,ZIndex=15,Parent=row})
    Cr(2,acBar)
    N("TextLabel",{Size=UDim2.new(0,28,0,28),Position=UDim2.new(0,10,0.5,-14),
        BackgroundTransparency=1,Text=ic,TextColor3=th().a,TextSize=18,
        Font=Enum.Font.Gotham,ZIndex=15,Parent=row})
    N("TextLabel",{Size=UDim2.new(1,-90,0,19),Position=UDim2.new(0,44,0,9),
        BackgroundTransparency=1,Text=lb,TextColor3=th().tx,
        TextSize=12.5,Font=Enum.Font.GothamSemibold,
        TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=row})
    N("TextLabel",{Size=UDim2.new(1,-90,0,14),Position=UDim2.new(0,44,0,28),
        BackgroundTransparency=1,Text=desc,TextColor3=th().mu,
        TextSize=9,Font=Enum.Font.Gotham,
        TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=row})
    -- toggle track
    local track=N("Frame",{Size=UDim2.new(0,46,0,25),Position=UDim2.new(1,-55,0.5,-12),
        BackgroundColor3=th().b3,BorderSizePixel=0,ZIndex=15,Parent=row})
    Cr(13,track)
    local thumb=N("Frame",{Size=UDim2.new(0,19,0,19),Position=UDim2.new(0,2,0.5,-9.5),
        BackgroundColor3=Color3.fromRGB(240,245,255),BorderSizePixel=0,ZIndex=16,Parent=track})
    Cr(10,thumb)
    local function setOn(on)
        if on then
            Tw(track,{BackgroundColor3=th().a},.14)
            Tw(thumb,{Position=UDim2.new(0,25,0.5,-9.5)},.14,Enum.EasingStyle.Back,Enum.EasingDirection.Out)
            Tw(acBar,{BackgroundTransparency=0},.14)
        else
            Tw(track,{BackgroundColor3=th().b3},.14)
            Tw(thumb,{Position=UDim2.new(0,2,0.5,-9.5)},.14)
            Tw(acBar,{BackgroundTransparency=1},.14)
        end
    end
    setOn(S[key])
    local btn=N("TextButton",{Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,Text="",ZIndex=16,Parent=row})
    btn.MouseButton1Click:Connect(function()
        S[key]=not S[key]; setOn(S[key])
        if pillId then pill(pillId,S[key]) end
        if cb then cb(S[key]) end
        addLog(S[key] and "ok" or "info",(S[key] and "[ON] " or "[OFF] ")..lb)
        toast(S[key] and "✅" or "⭕",lb..(S[key] and " вкл" or " выкл"))
    end)
    TogRefs[key]={track=track,thumb=thumb,bar=acBar,setOn=setOn}
    return row
end

local function addSlider(pg,ic,lb,key,mn,mx,suf,cb)
    local row=N("Frame",{Size=UDim2.new(1,0,0,62),BackgroundColor3=th().b1,
        BorderSizePixel=0,ZIndex=14,Parent=pg})
    Cr(11,row)
    N("TextLabel",{Size=UDim2.new(0,22,0,22),Position=UDim2.new(0,10,0,10),
        BackgroundTransparency=1,Text=ic,TextColor3=th().a,TextSize=16,Font=Enum.Font.Gotham,ZIndex=15,Parent=row})
    N("TextLabel",{Size=UDim2.new(0,160,0,19),Position=UDim2.new(0,38,0,12),
        BackgroundTransparency=1,Text=lb,TextColor3=th().tx,TextSize=12,
        Font=Enum.Font.GothamSemibold,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=row})
    local vb=N("Frame",{Size=UDim2.new(0,52,0,21),Position=UDim2.new(1,-60,0,10),
        BackgroundColor3=th().b3,BorderSizePixel=0,ZIndex=15,Parent=row})
    Cr(8,vb); St(th().a,1,.6,vb)
    local vl=N("TextLabel",{Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,
        Text=tostring(S[key])..suf,TextColor3=th().a,TextSize=10.5,Font=Enum.Font.GothamBold,ZIndex=16,Parent=vb})
    -- slider bg
    local sbg=N("Frame",{Size=UDim2.new(1,-24,0,4),Position=UDim2.new(0,12,0,44),
        BackgroundColor3=th().b3,BorderSizePixel=0,ZIndex=15,Parent=row})
    Cr(2,sbg)
    local r0=(S[key]-mn)/(mx-mn)
    local sfill=N("Frame",{Size=UDim2.new(r0,0,1,0),BackgroundColor3=th().a,
        BorderSizePixel=0,ZIndex=16,Parent=sbg})
    Cr(2,sfill)
    local sthumb=N("Frame",{Size=UDim2.new(0,16,0,16),
        Position=UDim2.new(r0,-8,0.5,-8),BackgroundColor3=Color3.fromRGB(240,245,255),
        BorderSizePixel=0,ZIndex=17,Parent=sbg})
    Cr(8,sthumb); St(th().a,2,.2,sthumb)
    local drag=false
    local hb=N("TextButton",{Size=UDim2.new(1,0,0,30),Position=UDim2.new(0,0,0,-13),
        BackgroundTransparency=1,Text="",ZIndex=18,Parent=sbg})
    local function upd(x)
        local abs=sbg.AbsolutePosition.X; local w=sbg.AbsoluteSize.X
        local r=math.clamp((x-abs)/w,0,1)
        local v=math.floor(mn+r*(mx-mn))
        S[key]=v; vl.Text=tostring(v)..suf
        sfill.Size=UDim2.new(r,0,1,0); sthumb.Position=UDim2.new(r,-8,0.5,-8)
        if cb then cb(v) end
    end
    hb.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            drag=true; upd(inp.Position.X) end
    end)
    hb.InputEnded:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then drag=false end
    end)
    UserInputService.InputChanged:Connect(function(inp)
        if drag and (inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseMove) then
            upd(inp.Position.X) end
    end)
    return row
end

local function addDD(pg,ic,lb,key,opts)
    local row=N("Frame",{Size=UDim2.new(1,0,0,50),BackgroundColor3=th().b1,
        BorderSizePixel=0,ZIndex=14,Parent=pg})
    Cr(11,row)
    N("TextLabel",{Size=UDim2.new(0,22,0,22),Position=UDim2.new(0,10,0.5,-11),
        BackgroundTransparency=1,Text=ic,TextColor3=th().a,TextSize=17,Font=Enum.Font.Gotham,ZIndex=15,Parent=row})
    N("TextLabel",{Size=UDim2.new(0,150,0,22),Position=UDim2.new(0,38,0.5,-11),
        BackgroundTransparency=1,Text=lb,TextColor3=th().tx,TextSize=12,
        Font=Enum.Font.GothamSemibold,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=row})
    local idx=1; for i,v in ipairs(opts) do if v==S[key] then idx=i end end
    local db=N("TextButton",{Size=UDim2.new(0,112,0,28),Position=UDim2.new(1,-120,0.5,-14),
        BackgroundColor3=th().b3,BorderSizePixel=0,
        Text=opts[idx].."  ▾",TextColor3=th().a,TextSize=10.5,Font=Enum.Font.GothamBold,ZIndex=15,Parent=row})
    Cr(9,db); St(th().a,1,.6,db)
    db.MouseButton1Click:Connect(function()
        idx=idx%#opts+1; S[key]=opts[idx]; db.Text=opts[idx].."  ▾"
        toast("🔀",lb..": "..opts[idx])
    end)
    return row
end

local function addInfoCard(pg,rows)
    local card=N("Frame",{Size=UDim2.new(1,0,0,12+#rows*28),BackgroundColor3=th().b1,
        BorderSizePixel=0,ZIndex=14,Parent=pg})
    Cr(11,card); local refs={}
    for i,r in ipairs(rows) do
        local y=4+(i-1)*28
        N("TextLabel",{Size=UDim2.new(0,100,0,20),Position=UDim2.new(0,12,0,y+4),
            BackgroundTransparency=1,Text=r.lbl,TextColor3=th().mu,
            TextSize=9.5,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=card})
        if i<#rows then
            N("Frame",{Size=UDim2.new(1,-24,0,1),Position=UDim2.new(0,12,0,y+27),
                BackgroundColor3=th().b3,BorderSizePixel=0,ZIndex=15,Parent=card})
        end
        local vl=N("TextLabel",{Size=UDim2.new(1,-115,0,20),Position=UDim2.new(0,108,0,y+4),
            BackgroundTransparency=1,Text=r.val or "—",TextColor3=th().tx,
            TextSize=11.5,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=card})
        refs[r.id]=vl
    end
    return card,refs
end

-- ═══════════════════════════════════════════════════════════════
-- ══ COMBAT PAGE ════════════════════════════════════════════════
-- ═══════════════════════════════════════════════════════════════
do
    local pg=Pages["combat"]
    secLbl(pg,"◎  SILENT AIM / AIMBOT")
    addToggle(pg,"◎","Silent Aim","Пуля летит в цель без видимого прицеливания","silentAim","aim",nil)
    addToggle(pg,"⊕","Aimbot","Автоматическое прицеливание на цель","aimbot","aim",nil)
    addToggle(pg,"◉","Prediction","Предсказание траектории движения","prediction",nil,nil)
    addSlider(pg,"〜","Smoothing","smoothing",1,100,"%",nil)
    addSlider(pg,"◯","FOV Radius","fov",20,350,"px",nil)
    addDD(pg,"◈","Target Part","targetPart",{"Head","Neck","Torso","HumanoidRootPart","LeftArm","RightArm"})
    secLbl(pg,"⊛  ОРУЖИЕ")
    addToggle(pg,"◈","No Recoil","Убирает отдачу оружия","noRecoil",nil,nil)
    addToggle(pg,"◎","No Spread","Убирает разброс пуль","noSpread",nil,nil)
    addToggle(pg,"⚡","Instant Bullet","Мгновенная скорость пуль","instantBullet",nil,nil)
    secLbl(pg,"◈  ОПЦИИ")
    addToggle(pg,"🤝","Team Check","Не атаковать союзников","teamCheck",nil,nil)
    secLbl(pg,"▣  КНОПКА AIM")
    addSlider(pg,"▣","Button Size","btnSize",40,130,"px",function(v)
        -- обновляется в runtime
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- ══ ESP PAGE ═══════════════════════════════════════════════════
-- ═══════════════════════════════════════════════════════════════
do
    local pg=Pages["esp"]
    secLbl(pg,"◉  ЦЕЛИ")
    addToggle(pg,"◉","Players ESP","Подсветка живых игроков","espPlr","esp",nil)
    addToggle(pg,"⊛","Bots / NPC","Зомби, бандиты, NPC","espNPC",nil,nil)
    addToggle(pg,"📦","Loot ESP","Оружие, аптечки, снаряга","espLoot",nil,nil)
    addToggle(pg,"🚗","Vehicle ESP","Транспорт на карте","espVeh",nil,nil)
    addToggle(pg,"💀","Corpse ESP","Трупы и дроп с них","espCorpse",nil,nil)
    addToggle(pg,"⚠","Mine ESP","Мины на карте (красные)","espMine",nil,nil)
    addToggle(pg,"◭","Extraction ESP","Точки эвакуации","espExtract",nil,nil)
    secLbl(pg,"◎  ОТОБРАЖЕНИЕ")
    addToggle(pg,"□","Box","Прямоугольная рамка","box",nil,nil)
    addToggle(pg,"💬","Nickname","Имя игрока","nickname",nil,nil)
    addToggle(pg,"📏","Distance","Расстояние до цели","dist",nil,nil)
    addToggle(pg,"♥","Health Bar","Полоска HP","hp",nil,nil)
    addToggle(pg,"╱","Tracers","Линии от экрана до цели","tracer",nil,nil)
    addToggle(pg,"⋯","Skeleton","Скелет персонажа","skel",nil,nil)
    addToggle(pg,"◈","Chams","Сквозная подсветка сквозь стены","chams",nil,nil)
    secLbl(pg,"⚙  ПАРАМЕТРЫ")
    addSlider(pg,"◭","Max Distance","maxDist",50,1000,"m",nil)
    addSlider(pg,"◈","Fill Alpha","espFill",0,100,"%",function(v) S.espFill=v/100 end)
    addToggle(pg,"🌈","RGB Mode","Автосмена цвета ESP","rgb",nil,nil)
    addSlider(pg,"⚡","RGB Speed","rgbSpeed",1,10,"",nil)
end

-- ═══════════════════════════════════════════════════════════════
-- ══ VISUAL PAGE ════════════════════════════════════════════════
-- ═══════════════════════════════════════════════════════════════
do
    local pg=Pages["visual"]
    secLbl(pg,"☀  МИР")
    addToggle(pg,"☀","Fullbright","Убирает темноту и ночь","fb",nil,function(on)
        if on then Lighting.Brightness=2.2;Lighting.ClockTime=14;Lighting.FogEnd=1e6
        else Lighting.Brightness=1;Lighting.ClockTime=10;Lighting.FogEnd=1000 end
    end)
    addToggle(pg,"🌫","No Fog","Убирает туман","noFog",nil,function(on)
        Lighting.FogEnd=on and 1e6 or 1000
        Lighting.FogStart=on and 1e6 or 0
    end)
    secLbl(pg,"➕  ПРИЦЕЛ")
    addToggle(pg,"➕","Crosshair","Кастомный прицел","xh","xh",function() end)
    addDD(pg,"◈","Style","xhStyle",{"Cross","Dot","T-Shape","Circle","X-Shape"})
    addSlider(pg,"↔","Size","xhSize",4,40,"px",nil)
    addSlider(pg,"─","Thickness","xhThick",1,8,"px",nil)
    addToggle(pg,"·","Center Dot","Точка в центре прицела","xhDot",nil,nil)
    secLbl(pg,"🎨  ТЕМЫ")
    local thNames={"Cyan","Hacker","Violet","Crimson","Ice","Gold"}
    local thDesc={Cyan="Неон-циан",Hacker="Матрица",Violet="Фиолетовый",Crimson="Огонь",Ice="Лёд",Gold="Золото"}
    for _,tn in ipairs(thNames) do
        local tc=T[tn]
        local row=N("Frame",{Size=UDim2.new(1,0,0,46),BackgroundColor3=th().b1,
            BorderSizePixel=0,ZIndex=14,Parent=pg})
        Cr(11,row)
        -- color strip left
        N("Frame",{Size=UDim2.new(0,4,0,30),Position=UDim2.new(0,0,0.5,-15),
            BackgroundColor3=tc.a,BorderSizePixel=0,ZIndex=15,Parent=row})
        N("TextLabel",{Size=UDim2.new(0,100,0,20),Position=UDim2.new(0,14,0,8),
            BackgroundTransparency=1,Text=tn,TextColor3=th().tx,TextSize=12.5,
            Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=row})
        N("TextLabel",{Size=UDim2.new(0,120,0,14),Position=UDim2.new(0,14,0,26),
            BackgroundTransparency=1,Text=thDesc[tn],TextColor3=th().mu,TextSize=9,
            Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=row})
        -- dual dots
        local d1=N("Frame",{Size=UDim2.new(0,10,0,10),Position=UDim2.new(0,138,0.5,-5),
            BackgroundColor3=tc.a,BorderSizePixel=0,ZIndex=15,Parent=row}); Cr(5,d1)
        local d2=N("Frame",{Size=UDim2.new(0,10,0,10),Position=UDim2.new(0,153,0.5,-5),
            BackgroundColor3=tc.a2,BorderSizePixel=0,ZIndex=15,Parent=row}); Cr(5,d2)
        local selLbl=N("TextLabel",{Size=UDim2.new(0,56,0,20),Position=UDim2.new(1,-64,0.5,-10),
            BackgroundTransparency=1,
            Text=(S.theme==tn and "✓ ACTIVE" or "APPLY"),
            TextColor3=(S.theme==tn and tc.a or th().mu),
            TextSize=8.5,Font=Enum.Font.GothamBold,ZIndex=15,Parent=row})
        local sb=N("TextButton",{Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,Text="",ZIndex=16,Parent=row})
        sb.MouseButton1Click:Connect(function()
            S.theme=tn; selLbl.Text="✓ ACTIVE"; selLbl.TextColor3=tc.a
            toast("🎨","Тема: "..tn.." — перезапусти для полного эффекта",2.5)
        end)
    end
end

-- ═══════════════════════════════════════════════════════════════
-- ══ MOVEMENT PAGE ══════════════════════════════════════════════
-- ═══════════════════════════════════════════════════════════════
do
    local pg=Pages["movement"]
    secLbl(pg,"▶  ДВИЖЕНИЕ")
    addToggle(pg,"▶","WalkSpeed","Увеличенная скорость бега","walkSpeed","move",function(on)
        local ch=LP.Character
        local hum=ch and ch:FindFirstChild("Humanoid")
        if hum then hum.WalkSpeed=on and S.wsValue or 16 end
    end)
    addSlider(pg,"〜","Walk Speed Value","wsValue",16,100,"",function(v)
        if S.walkSpeed then
            local ch=LP.Character; local hum=ch and ch:FindFirstChild("Humanoid")
            if hum then hum.WalkSpeed=v end
        end
    end)
    addToggle(pg,"↑","Jump Power","Увеличенная высота прыжка","jumpPower","move",function(on)
        local ch=LP.Character; local hum=ch and ch:FindFirstChild("Humanoid")
        if hum then hum.JumpPower=on and S.jpValue or 50 end
    end)
    addSlider(pg,"↑","Jump Power Value","jpValue",50,300,"",function(v)
        if S.jumpPower then
            local ch=LP.Character; local hum=ch and ch:FindFirstChild("Humanoid")
            if hum then hum.JumpPower=v end
        end
    end)
    secLbl(pg,"◈  ОСОБЫЕ")
    addToggle(pg,"✈","Fly Mode","Полёт — удерживай прыжок","fly","move",function(on)
        local ch=LP.Character; local root=ch and ch:FindFirstChild("HumanoidRootPart")
        if not root then return end
        if on then
            local bg=N("BodyGyro",{D=100,P=9000,CFrame=root.CFrame,MaxTorque=Vector3.new(9e9,9e9,9e9),Parent=root})
            local bv=N("BodyVelocity",{Velocity=Vector3.new(0,0,0),MaxForce=Vector3.new(9e9,9e9,9e9),Parent=root})
            addLog("ok","Fly включён")
        else
            local bg=root:FindFirstChildOfClass("BodyGyro"); if bg then bg:Destroy() end
            local bv=root:FindFirstChildOfClass("BodyVelocity"); if bv then bv:Destroy() end
            addLog("info","Fly выключен")
        end
    end)
    addToggle(pg,"◈","NoClip","Проходить сквозь стены","noClip","move",function(on)
        addLog(on and "ok" or "info","NoClip "..(on and "вкл" or "выкл"))
    end)
    addToggle(pg,"⊛","Spider Climb","Прилипание к стенам","spiderClimb","move",function(on)
        addLog(on and "ok" or "info","SpiderClimb "..(on and "вкл" or "выкл"))
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- ══ PLAYER PAGE ════════════════════════════════════════════════
-- ═══════════════════════════════════════════════════════════════
do
    local pg=Pages["player"]
    secLbl(pg,"◉  ПЕРСОНАЖ")
    addToggle(pg,"🛡","God Mode","Защита от урона (stub)","godMode",nil,function(on)
        local ch=LP.Character; local hum=ch and ch:FindFirstChild("Humanoid")
        if hum then hum.MaxHealth=on and math.huge or 100; hum.Health=hum.MaxHealth end
        addLog(on and "ok" or "info","GodMode "..(on and "ON" or "OFF"))
    end)
    addToggle(pg,"⚡","Inf Stamina","Бесконечная выносливость","infStamina",nil,function(on)
        addLog(on and "ok" or "info","InfStamina "..(on and "ON" or "OFF"))
    end)
    addToggle(pg,"👻","Invisible","Невидимость (stub)","invisible",nil,function(on)
        local ch=LP.Character
        if ch then
            for _,p in ipairs(ch:GetDescendants()) do
                if p:IsA("BasePart") and p.Name~="HumanoidRootPart" then
                    p.LocalTransparencyModifier=on and 1 or 0
                end
            end
        end
        addLog(on and "ok" or "info","Invisible "..(on and "ON" or "OFF"))
    end)
    secLbl(pg,"📦  ИНВЕНТАРЬ VIEWER (X-Ray)")
    -- Target inventory display
    local invCard=N("Frame",{Size=UDim2.new(1,0,0,100),BackgroundColor3=th().b1,
        BorderSizePixel=0,ZIndex=14,Parent=pg})
    Cr(11,invCard)
    local invLbl=N("TextLabel",{Size=UDim2.new(1,-20,1,-16),Position=UDim2.new(0,10,0,8),
        BackgroundTransparency=1,
        Text="Выбери цель в игре для просмотра инвентаря.\n\nHP: —\nОружие: —\nБронежилет: —\nПатроны: —",
        TextColor3=th().mu,TextSize=10,Font=Enum.Font.Gotham,
        TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=invCard})
end

-- ═══════════════════════════════════════════════════════════════
-- ══ STAFF PAGE ═════════════════════════════════════════════════
-- ═══════════════════════════════════════════════════════════════
local STAFF_KW={"mod","admin","staff","dev","developer","owner","support",
    "helper","vgmod","anticheat","moderator","gamemaster","qa","tester","judge"}
local function isStaff(n)
    local l=n:lower(); for _,kw in ipairs(STAFF_KW) do if l:find(kw) then return true end end
    return false
end

do
    local pg=Pages["staff"]
    secLbl(pg,"⊛  ДЕТЕКЦИЯ")
    addToggle(pg,"⊛","Staff Detect","Мониторинг staff игроков","stf","safe",nil)
    addToggle(pg,"🔔","Alert on Join","Toast при входе staff","stfAlert",nil,nil)
    addToggle(pg,"⚡","Auto Disable","Выключить всё при обнаружении","autoDis",nil,nil)
    addToggle(pg,"👻","Stealth Mode","Снизить активность при staff","stealth",nil,nil)
    secLbl(pg,"📋  KEYWORDS")
    local kwCard=N("Frame",{Size=UDim2.new(1,0,0,78),BackgroundColor3=th().b1,BorderSizePixel=0,ZIndex=14,Parent=pg})
    Cr(11,kwCard)
    N("TextLabel",{Size=UDim2.new(1,-20,1,-16),Position=UDim2.new(0,10,0,8),
        BackgroundTransparency=1,
        Text="mod · admin · staff · dev · developer\nowner · support · helper · vgmod\nmoderator · gamemaster · qa · tester · judge",
        TextColor3=th().mu,TextSize=9.5,Font=Enum.Font.Gotham,
        TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=kwCard})
    secLbl(pg,"🛡  ОБНАРУЖЕННЫЕ")
    local detCard=N("Frame",{Size=UDim2.new(1,0,0,38),BackgroundColor3=th().b1,BorderSizePixel=0,ZIndex=14,Parent=pg})
    Cr(11,detCard)
    N("TextLabel",{Size=UDim2.new(1,-20,1,0),Position=UDim2.new(0,10,0,0),
        BackgroundTransparency=1,Text="✓  Угроз не обнаружено",
        TextColor3=Color3.fromRGB(0,200,80),TextSize=11,Font=Enum.Font.GothamBold,
        TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=detCard})
end

-- ═══════════════════════════════════════════════════════════════
-- ══ RADAR PAGE ═════════════════════════════════════════════════
-- ═══════════════════════════════════════════════════════════════
local RadarDots={}
local RadarBg=nil
local RADAR_SIZE=240

do
    local pg=Pages["radar"]
    addToggle(pg,"◭","Mini Radar","Показывает игроков на карте","radar","move",nil)
    addSlider(pg,"◎","Radar Range","radarRange",50,500,"m",nil)

    -- Radar display frame (всегда видна на странице)
    local rOuter=N("Frame",{Size=UDim2.new(0,RADAR_SIZE,0,RADAR_SIZE),
        BackgroundColor3=th().b1,BorderSizePixel=0,ZIndex=14,Parent=pg})
    Cr(RADAR_SIZE/2,rOuter)
    St(th().a,1.5,.5,rOuter)
    RadarBg=rOuter

    -- Concentric rings
    for _,rad in ipairs({0.75,0.5,0.25}) do
        local ring=N("Frame",{
            Size=UDim2.new(rad,0,rad,0),
            Position=UDim2.new((1-rad)/2,0,(1-rad)/2,0),
            BackgroundTransparency=1,BorderSizePixel=0,ZIndex=15,Parent=rOuter})
        Cr(RADAR_SIZE*rad/2,ring)
        St(th().a,1,.8,ring)
    end
    -- Cross lines
    N("Frame",{Size=UDim2.new(1,0,0,1),Position=UDim2.new(0,0,0.5,0),
        BackgroundColor3=th().a,BackgroundTransparency=.8,BorderSizePixel=0,ZIndex=15,Parent=rOuter})
    N("Frame",{Size=UDim2.new(0,1,1,0),Position=UDim2.new(0.5,0,0,0),
        BackgroundColor3=th().a,BackgroundTransparency=.8,BorderSizePixel=0,ZIndex=15,Parent=rOuter})
    -- Self dot
    local selfDot=N("Frame",{Size=UDim2.new(0,8,0,8),Position=UDim2.new(0.5,-4,0.5,-4),
        BackgroundColor3=Color3.fromRGB(0,229,255),BorderSizePixel=0,ZIndex=17,Parent=rOuter})
    Cr(4,selfDot)

    -- Legend
    local legCard=N("Frame",{Size=UDim2.new(1,0,0,38),BackgroundColor3=th().b1,
        BorderSizePixel=0,ZIndex=14,Parent=pg})
    Cr(11,legCard)
    local legRow=N("Frame",{Size=UDim2.new(1,-20,0,24),Position=UDim2.new(0,10,0.5,-12),
        BackgroundTransparency=1,ZIndex=15,Parent=legCard})
    LL(Enum.FillDirection.Horizontal,Enum.HorizontalAlignment.Left,Enum.VerticalAlignment.Center,14,nil,legRow)
    local function mkLeg(col,txt)
        local f=N("Frame",{Size=UDim2.new(0,0,0,20),BackgroundTransparency=1,
            AutomaticSize=Enum.AutomaticSize.X,ZIndex=16,Parent=legRow})
        LL(Enum.FillDirection.Horizontal,Enum.HorizontalAlignment.Left,Enum.VerticalAlignment.Center,5,nil,f)
        local d=N("Frame",{Size=UDim2.new(0,8,0,8),BackgroundColor3=col,BorderSizePixel=0,ZIndex=17,Parent=f}); Cr(4,d)
        N("TextLabel",{Size=UDim2.new(0,60,0,16),BackgroundTransparency=1,Text=txt,
            TextColor3=th().mu,TextSize=9,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=17,Parent=f})
    end
    mkLeg(Color3.fromRGB(0,229,255),"Self")
    mkLeg(Color3.fromRGB(255,30,70),"Enemy")
    mkLeg(Color3.fromRGB(0,200,80),"Ally")
    mkLeg(Color3.fromRGB(255,200,0),"NPC")
end

-- ═══════════════════════════════════════════════════════════════
-- ══ INFO PAGE ══════════════════════════════════════════════════
-- ═══════════════════════════════════════════════════════════════
local InfoRefs={}
do
    local pg=Pages["info"]
    secLbl(pg,"🌐  SERVER")
    local _,sr=addInfoCard(pg,{
        {id="ping",lbl="PING",val="— ms"},
        {id="players",lbl="PLAYERS",val="—/—"},
        {id="region",lbl="REGION",val="—"},
        {id="uptime",lbl="UPTIME",val="—"},
        {id="fps",lbl="FPS CLIENT",val="—"},
    })
    for k,v in pairs(sr) do InfoRefs[k]=v end

    secLbl(pg,"👤  ТЕКУЩАЯ ЦЕЛЬ")
    local _,tr=addInfoCard(pg,{
        {id="tName",lbl="NAME",val="Нет цели"},
        {id="tHp",lbl="HP",val="—"},
        {id="tDist",lbl="DIST",val="—"},
        {id="tVis",lbl="VIS",val="—"},
        {id="tGear",lbl="GEAR",val="—"},
        {id="tTeam",lbl="TEAM",val="—"},
    })
    for k,v in pairs(tr) do InfoRefs[k]=v end

    secLbl(pg,"📍  ЗОНЫ ЛУТА")
    local zones={
        {ico="🏭",n="Factory",        d="Оружие, броня, военный лут",   t="S",  tc=Color3.fromRGB(255,215,0)},
        {ico="🏥",n="Hospital",       d="Мед. припасы, аптечки",         t="A",  tc=Color3.fromRGB(0,229,255)},
        {ico="🗼",n="Lighthouse",     d="Массивный лут, нужен ключ",     t="A",  tc=Color3.fromRGB(0,229,255)},
        {ico="🏗",n="Lumber",         d="Лес, NPC-босс Anton",           t="B+", tc=Color3.fromRGB(0,200,80)},
        {ico="🏰",n="Castle",         d="Удалённо, отличный лут",        t="A",  tc=Color3.fromRGB(0,229,255)},
        {ico="📡",n="Radio Station",  d="Лут, нет NPC",                  t="B",  tc=Color3.fromRGB(0,200,80)},
        {ico="🏚",n="Bunker",         d="Скрытый, хороший лут",          t="A-", tc=Color3.fromRGB(0,229,255)},
        {ico="💀",n="Radiation Zone", d="Редкий лут, максимальная угроза",t="S+", tc=Color3.fromRGB(255,30,70)},
        {ico="🏪",n="Store",          d="Еда, базовый лут",              t="C",  tc=Color3.fromRGB(150,150,150)},
        {ico="⛽",n="Fuel Station",   d="Почти нет лута, безопасно",     t="D",  tc=Color3.fromRGB(100,100,100)},
    }
    for _,z in ipairs(zones) do
        local row=N("Frame",{Size=UDim2.new(1,0,0,46),BackgroundColor3=th().b1,BorderSizePixel=0,ZIndex=14,Parent=pg})
        Cr(11,row)
        N("Frame",{Size=UDim2.new(0,3,0,30),Position=UDim2.new(0,0,0.5,-15),
            BackgroundColor3=z.tc,BorderSizePixel=0,ZIndex=15,Parent=row})
        N("TextLabel",{Size=UDim2.new(0,22,0,22),Position=UDim2.new(0,12,0.5,-11),
            BackgroundTransparency=1,Text=z.ico,TextSize=15,Font=Enum.Font.Gotham,ZIndex=15,Parent=row})
        N("TextLabel",{Size=UDim2.new(1,-90,0,18),Position=UDim2.new(0,38,0,8),
            BackgroundTransparency=1,Text=z.n,TextColor3=th().tx,TextSize=12,
            Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=row})
        N("TextLabel",{Size=UDim2.new(1,-90,0,13),Position=UDim2.new(0,38,0,26),
            BackgroundTransparency=1,Text=z.d,TextColor3=th().mu,TextSize=9,
            Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=row})
        local tf=N("Frame",{Size=UDim2.new(0,30,0,22),Position=UDim2.new(1,-38,0.5,-11),
            BackgroundColor3=Color3.fromRGB(math.floor(z.tc.R*255*.1),math.floor(z.tc.G*255*.1),math.floor(z.tc.B*255*.1)),
            BorderSizePixel=0,ZIndex=15,Parent=row})
        Cr(8,tf); St(z.tc,1,.4,tf)
        N("TextLabel",{Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,Text=z.t,
            TextColor3=z.tc,TextSize=9.5,Font=Enum.Font.GothamBold,ZIndex=16,Parent=tf})
    end

    secLbl(pg,"📋  EVENT LOG")
    local logScroll=N("ScrollingFrame",{Size=UDim2.new(1,0,0,120),BackgroundColor3=th().b1,
        BorderSizePixel=0,ScrollBarThickness=2,ScrollBarImageColor3=th().a,
        ZIndex=14,Parent=pg})
    Cr(11,logScroll)
    Pd(8,8,6,6,logScroll)
    EventLogFrame=logScroll
    addLog("ok","haXLite v3.0 — GUI инициализирован")
end

-- ═══════════════════════════════════════════════════════════════
-- ══ CONFIG PAGE ════════════════════════════════════════════════
-- ═══════════════════════════════════════════════════════════════
do
    local pg=Pages["config"]
    secLbl(pg,"👁  ИНТЕРФЕЙС")
    addSlider(pg,"◎","UI Opacity","opacity",20,100,"%",function(v)
        Win.BackgroundTransparency=(100-v)/100
    end)
    addToggle(pg,"◉","Animated Border","Пульсирующий glow border","aborder",nil,nil)
    secLbl(pg,"💾  ПРОФИЛИ")
    local slotRow=N("Frame",{Size=UDim2.new(1,0,0,52),BackgroundTransparency=1,ZIndex=14,Parent=pg})
    LL(Enum.FillDirection.Horizontal,Enum.HorizontalAlignment.Center,Enum.VerticalAlignment.Center,6,nil,slotRow)
    local SBtns={}
    for i=1,3 do
        local sb=N("TextButton",{Size=UDim2.new(0,96,0,48),
            BackgroundColor3=i==S.activeSlot and th().b3 or th().b1,
            BorderSizePixel=0,
            Text="SLOT "..i.."\n"..S.slots[i].name,
            TextColor3=i==S.activeSlot and th().a or th().mu,
            TextSize=9.5,Font=Enum.Font.GothamBold,ZIndex=15,Parent=slotRow})
        Cr(11,sb)
        if i==S.activeSlot then St(th().a,1.5,.4,sb) end
        SBtns[i]=sb
        sb.MouseButton1Click:Connect(function()
            S.activeSlot=i
            for j,b in ipairs(SBtns) do
                if j==i then b.TextColor3=th().a; b.BackgroundColor3=th().b3
                    local ex=b:FindFirstChildOfClass("UIStroke"); if ex then ex:Destroy() end
                    St(th().a,1.5,.4,b)
                else b.TextColor3=th().mu; b.BackgroundColor3=th().b1
                    local ex=b:FindFirstChildOfClass("UIStroke"); if ex then ex:Destroy() end
                end
            end
            toast("📂","Слот "..i.." выбран")
        end)
    end
    local actRow=N("Frame",{Size=UDim2.new(1,0,0,42),BackgroundTransparency=1,ZIndex=14,Parent=pg})
    LL(Enum.FillDirection.Horizontal,Enum.HorizontalAlignment.Center,Enum.VerticalAlignment.Center,6,nil,actRow)
    local acts={
        {t="💾 Сохранить",fn=function()
            S.slots[S.activeSlot].saved=true
            SBtns[S.activeSlot].Text="SLOT "..S.activeSlot.."\n"..S.slots[S.activeSlot].name.." ✓"
            toast("💾","Слот "..S.activeSlot.." сохранён"); addLog("ok","Слот "..S.activeSlot.." сохранён")
        end},
        {t="📂 Загрузить",fn=function()
            if not S.slots[S.activeSlot].saved then toast("⚠","Слот пустой",1.5,true) return end
            toast("📂","Слот "..S.activeSlot.." загружен"); addLog("info","Слот "..S.activeSlot.." загружен")
        end},
        {t="🗑 Удалить",fn=function()
            if S.activeSlot==1 then toast("✕","Нельзя удалить слот 1",1.5,true) return end
            S.slots[S.activeSlot]={name="Пусто",saved=false}
            SBtns[S.activeSlot].Text="SLOT "..S.activeSlot.."\nПусто"
            toast("🗑","Слот удалён"); addLog("warn","Слот "..S.activeSlot.." удалён")
        end},
    }
    for _,a in ipairs(acts) do
        local ab=N("TextButton",{Size=UDim2.new(0,96,0,38),BackgroundColor3=th().b1,
            BorderSizePixel=0,Text=a.t,TextColor3=th().tx,TextSize=9.5,Font=Enum.Font.GothamBold,ZIndex=15,Parent=actRow})
        Cr(10,ab); ab.MouseButton1Click:Connect(a.fn)
    end
    secLbl(pg,"ℹ  О ПРОГРАММЕ")
    local ab2=N("Frame",{Size=UDim2.new(1,0,0,80),BackgroundColor3=th().b1,BorderSizePixel=0,ZIndex=14,Parent=pg})
    Cr(11,ab2)
    N("TextLabel",{Size=UDim2.new(1,-20,1,-16),Position=UDim2.new(0,10,0,8),
        BackgroundTransparency=1,
        Text="haXLite v3.0  ·  Project Delta\nDelta Executor Android  ·  iQOO Neo 10\n\nAIM · ESP · MOVE · STAFF · RADAR\nGUI only — функции подключаются",
        TextColor3=th().mu,TextSize=10,Font=Enum.Font.Gotham,
        TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=15,Parent=ab2})
end

-- ═══════════════════════════════════════════════════════════════
-- CROSSHAIR
-- ═══════════════════════════════════════════════════════════════
local XHF=N("Frame",{Size=UDim2.new(0,0,0,0),Position=UDim2.new(.5,0,.5,0),
    BackgroundTransparency=1,Visible=false,ZIndex=200,Parent=SG})
local XHH=N("Frame",{BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0,ZIndex=201,Parent=XHF})
local XHV=N("Frame",{BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0,ZIndex=201,Parent=XHF})
local XHDOT=N("Frame",{Size=UDim2.new(0,4,0,4),Position=UDim2.new(0,-2,0,-2),
    BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0,ZIndex=202,Parent=XHF})
Cr(2,XHDOT)

local function updateXH()
    XHF.Visible=S.xh
    local s=S.xhSize; local tk=math.max(1,S.xhThick)
    XHH.Size=UDim2.new(0,s*2,0,tk); XHH.Position=UDim2.new(0,-s,0,-tk/2)
    XHV.Size=UDim2.new(0,tk,0,s*2); XHV.Position=UDim2.new(0,-tk/2,0,-s)
    XHH.BackgroundColor3=S.xhColor; XHV.BackgroundColor3=S.xhColor
    XHDOT.BackgroundColor3=S.xhColor; XHDOT.Visible=S.xhDot
end

-- ═══════════════════════════════════════════════════════════════
-- DRAG WINDOW
-- ═══════════════════════════════════════════════════════════════
do
    local drag=false; local ds,sp
    Hdr.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            drag=true; ds=inp.Position; sp=Win.Position end
    end)
    Hdr.InputEnded:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then drag=false end
    end)
    UserInputService.InputChanged:Connect(function(inp)
        if drag and (inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseMove) then
            local d=inp.Position-ds
            Win.Position=UDim2.new(sp.X.Scale,sp.X.Offset+d.X,sp.Y.Scale,sp.Y.Offset+d.Y)
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════
-- HEADER CLOSE / MIN
-- ═══════════════════════════════════════════════════════════════
local minned=false
BMin.MouseButton1Click:Connect(function()
    minned=not minned
    Nav.Visible=not minned; Con.Visible=not minned
    Tw(Win,{Size=UDim2.new(0,WW,0,minned and HH or WH)},.18,Enum.EasingStyle.Quad)
    toast(minned and "−" or "⊕",minned and "GUI свёрнут" or "GUI развёрнут")
end)
BClose.MouseButton1Click:Connect(function()
    Tw(Win,{BackgroundTransparency=1,Size=UDim2.new(0,WW,0,0)},.18)
    task.delay(.2,function() SG:Destroy() end)
end)

-- ═══════════════════════════════════════════════════════════════
-- FLOATING AIM BUTTON  (чистая геометрия)
-- ═══════════════════════════════════════════════════════════════
local AimW=N("Frame",{Name="AimW",Size=UDim2.new(0,S.btnSize,0,S.btnSize+28),
    Position=UDim2.new(0,24,0.5,-50),
    BackgroundTransparency=1,ZIndex=100,Parent=SG})

local AimOuter=N("Frame",{Size=UDim2.new(0,S.btnSize,0,S.btnSize),
    BackgroundColor3=th().b1,BorderSizePixel=0,ZIndex=101,Parent=AimW})
Cr(S.btnSize/2,AimOuter)
local AimStroke=St(th().a,2,.25,AimOuter)

-- Middle ring
local MRing=N("Frame",{Size=UDim2.new(0,S.btnSize-18,0,S.btnSize-18),
    Position=UDim2.new(0.5,-(S.btnSize-18)/2,0.5,-(S.btnSize-18)/2),
    BackgroundColor3=th().b2,BorderSizePixel=0,ZIndex=102,Parent=AimOuter})
Cr((S.btnSize-18)/2,MRing)
-- Inner dot
local IDot=N("Frame",{Size=UDim2.new(0,S.btnSize-38,0,S.btnSize-38),
    Position=UDim2.new(0.5,-(S.btnSize-38)/2,0.5,-(S.btnSize-38)/2),
    BackgroundColor3=th().b3,BorderSizePixel=0,ZIndex=103,Parent=MRing})
Cr((S.btnSize-38)/2,IDot)
-- Crosshair lines on button
local ACH=N("Frame",{Size=UDim2.new(.5,0,0,1),Position=UDim2.new(.25,0,0.5,0),
    BackgroundColor3=th().a,BackgroundTransparency=.4,BorderSizePixel=0,ZIndex=104,Parent=IDot})
local ACV=N("Frame",{Size=UDim2.new(0,1,0.5,0),Position=UDim2.new(0.5,0,0.25,0),
    BackgroundColor3=th().a,BackgroundTransparency=.4,BorderSizePixel=0,ZIndex=104,Parent=IDot})
-- Status dot
local StatDot=N("Frame",{Size=UDim2.new(0,10,0,10),Position=UDim2.new(1,-2,0,2),
    BackgroundColor3=th().mu,BorderSizePixel=0,ZIndex=105,Parent=AimOuter})
Cr(5,StatDot); St(th().bg,2,0,StatDot)
-- Label
local AimLbl=N("TextLabel",{Size=UDim2.new(1,0,0,20),Position=UDim2.new(0,0,0,S.btnSize+4),
    BackgroundTransparency=1,Text="AIM",TextColor3=th().mu,TextSize=10,Font=Enum.Font.GothamBold,ZIndex=101,Parent=AimW})

-- Drag AIM button
do
    local d=false; local ds2,sp2
    AimOuter.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            d=true; ds2=inp.Position; sp2=AimW.Position end
    end)
    AimOuter.InputEnded:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then d=false end
    end)
    UserInputService.InputChanged:Connect(function(inp)
        if d and (inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseMove) then
            local delta=inp.Position-ds2
            AimW.Position=UDim2.new(sp2.X.Scale,sp2.X.Offset+delta.X,sp2.Y.Scale,sp2.Y.Offset+delta.Y)
        end
    end)
end

local AimClickBtn=N("TextButton",{Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,Text="",ZIndex=106,Parent=AimOuter})
AimClickBtn.MouseButton1Click:Connect(function()
    -- Toggle silentAim or aimbot together
    local anyAim = S.silentAim or S.aimbot
    S.silentAim = not anyAim; S.aimbot = not anyAim
    if TogRefs["silentAim"] then TogRefs["silentAim"].setOn(S.silentAim) end
    if TogRefs["aimbot"] then TogRefs["aimbot"].setOn(S.aimbot) end
    local on=S.silentAim
    if on then
        Tw(AimOuter,{BackgroundColor3=Color3.fromRGB(math.floor(th().a.R*255*.15),math.floor(th().a.G*255*.15),math.floor(th().a.B*255*.15))})
        Tw(StatDot,{BackgroundColor3=th().a}); AimLbl.TextColor3=th().a
        Tw(IDot,{BackgroundColor3=Color3.fromRGB(math.floor(th().a.R*255*.2),math.floor(th().a.G*255*.2),math.floor(th().a.B*255*.2))})
    else
        Tw(AimOuter,{BackgroundColor3=th().b1}); Tw(StatDot,{BackgroundColor3=th().mu})
        AimLbl.TextColor3=th().mu; Tw(IDot,{BackgroundColor3=th().b3})
    end
    pill("aim",on)
    toast(on and "✅" or "⭕","Aim "..(on and "включён" or "выключен"))
    addLog(on and "ok" or "info","Aim "..(on and "ON" or "OFF"))
end)

-- ═══════════════════════════════════════════════════════════════
-- ESP — HIGHLIGHTS + DRAWING
-- ═══════════════════════════════════════════════════════════════
local HLFolder=N("Folder",{Name="haXLite_HL3",Parent=Workspace})
local HLCache={}

local function clearHL()
    for _,h in pairs(HLCache) do pcall(function() h:Destroy() end) end
    table.clear(HLCache)
end

local function mkHL(adornee,fillCol,outCol,fillTrans,outTrans)
    local hl=Instance.new("Highlight")
    hl.Adornee=adornee; hl.FillColor=fillCol; hl.OutlineColor=outCol
    hl.FillTransparency=fillTrans or S.espFill
    hl.OutlineTransparency=outTrans or 0.1
    hl.DepthMode=S.chams and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
    hl.Parent=HLFolder
    table.insert(HLCache,hl)
    return hl
end

local function getESPCol()
    if S.rgb then return Color3.fromHSV(tick()*S.rgbSpeed*.1%1,1,1) end
    return S.espColor
end

-- ═══════════════════════════════════════════════════════════════
-- NOCLICK (passive features loop)
-- ═══════════════════════════════════════════════════════════════
local frameN=0
local glowDir=1; local glowT=0.5
local uptimeStart=tick()

-- FPS counter
local fpsCounter=0; local fpsLast=tick(); local fpsValue=60

RunService.Heartbeat:Connect(function(dt)
    frameN=frameN+1

    -- FPS
    fpsCounter=fpsCounter+1
    if tick()-fpsLast>=1 then
        fpsValue=fpsCounter; fpsCounter=0; fpsLast=tick()
        if InfoRefs["fps"] then InfoRefs["fps"].Text=tostring(fpsValue).." fps" end
    end

    -- ESP каждые 3 кадра
    if frameN%3==0 then
        clearHL()
        local c=getESPCol()
        for _,plr in ipairs(Players:GetPlayers()) do
            if plr~=LP and plr.Character then
                local ch=plr.Character
                local root=ch:FindFirstChild("HumanoidRootPart")
                local hum=ch:FindFirstChild("Humanoid")
                if root and hum and hum.Health>0 then
                    local dist=(Camera.CFrame.Position-root.Position).Magnitude
                    if dist<=S.maxDist and S.espPlr then
                        local skipT=false
                        if S.teamCheck and plr.Team and LP.Team and plr.Team==LP.Team then skipT=true end
                        if not skipT then
                            local ec=c
                            if S.stf and isStaff(plr.Name) then
                                ec=Color3.fromRGB(255,30,70)
                                if S.stfAlert then toast("🛡","Staff: "..plr.Name,2.5) end
                                if S.autoDis then S.espPlr=false; S.silentAim=false; S.aimbot=false end
                            end
                            mkHL(ch,ec,ec)
                        end
                    end
                end
            end
        end
        -- NPC ESP
        if S.espNPC then
            for _,v in ipairs(Workspace:GetDescendants()) do
                if v:IsA("Model") and v~=LP.Character then
                    local hum=v:FindFirstChild("Humanoid")
                    local root=v:FindFirstChild("HumanoidRootPart")
                    if hum and root and not Players:GetPlayerFromCharacter(v) then
                        local dist=(Camera.CFrame.Position-root.Position).Magnitude
                        if dist<=S.maxDist then
                            mkHL(v,Color3.fromRGB(255,200,0),Color3.fromRGB(255,200,0))
                        end
                    end
                end
            end
        end
    end

    -- Radar update каждые 5 кадров
    if frameN%5==0 and S.radar and RadarBg then
        for _,dot in ipairs(RadarDots) do dot:Destroy() end
        table.clear(RadarDots)
        local myRoot=LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if myRoot then
            local myCF=myRoot.CFrame
            for _,plr in ipairs(Players:GetPlayers()) do
                if plr~=LP and plr.Character then
                    local root=plr.Character:FindFirstChild("HumanoidRootPart")
                    if root then
                        local rel=myCF:PointToObjectSpace(root.Position)
                        local range=S.radarRange
                        local rx=math.clamp(rel.X/range,-.45,.45)
                        local ry=math.clamp(rel.Z/range,-.45,.45)
                        local dot=N("Frame",{Size=UDim2.new(0,7,0,7),
                            Position=UDim2.new(.5+rx,-3,.5+ry,-3),
                            BackgroundColor3=(plr.Team and LP.Team and plr.Team==LP.Team)
                                and Color3.fromRGB(0,200,80) or Color3.fromRGB(255,30,70),
                            BorderSizePixel=0,ZIndex=18,Parent=RadarBg})
                        Cr(4,dot)
                        table.insert(RadarDots,dot)
                    end
                end
            end
        end
    end

    -- Server info каждые 90 кадров
    if frameN%90==0 then
        local pc=#Players:GetPlayers()
        if InfoRefs["players"] then InfoRefs["players"].Text=pc.."/"..Players.MaxPlayers end
        local ok,ping=pcall(function()
            return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
        end)
        if InfoRefs["ping"] then InfoRefs["ping"].Text=ok and string.format("%.0fms",ping) or "—" end
        local up=math.floor(tick()-uptimeStart)
        if InfoRefs["uptime"] then
            InfoRefs["uptime"].Text=string.format("%02d:%02d:%02d",math.floor(up/3600),math.floor(up/60)%60,up%60)
        end
    end

    -- Animated border glow
    if S.aborder then
        glowT=glowT+glowDir*dt*0.6
        if glowT>=0.85 then glowDir=-1 end
        if glowT<=0.15 then glowDir=1 end
        WinStroke.Transparency=glowT
    end

    -- Crosshair
    updateXH()

    -- WalkSpeed restore
    if S.walkSpeed then
        local ch=LP.Character; local hum=ch and ch:FindFirstChild("Humanoid")
        if hum and hum.WalkSpeed~=S.wsValue then hum.WalkSpeed=S.wsValue end
    end

    -- InfStamina (если в игре есть stamina attribute)
    if S.infStamina then
        local ch=LP.Character
        if ch then pcall(function() ch:SetAttribute("Stamina",100) end) end
    end

    -- Fly
    if S.fly then
        local ch=LP.Character; local root=ch and ch:FindFirstChild("HumanoidRootPart")
        local bv=root and root:FindFirstChildOfClass("BodyVelocity")
        local bg=root and root:FindFirstChildOfClass("BodyGyro")
        if bv and bg then
            local cd=Camera.CFrame.LookVector
            local mv=Vector3.new(0,0,0)
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then mv=mv+cd*40 end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then mv=mv-cd*40 end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then mv=mv-Camera.CFrame.RightVector*40 end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then mv=mv+Camera.CFrame.RightVector*40 end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then mv=mv+Vector3.new(0,40,0) end
            bv.Velocity=mv; bg.CFrame=Camera.CFrame
        end
    end

    -- NoClip
    if S.noClip then
        local ch=LP.Character
        if ch then
            for _,p in ipairs(ch:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide=false end
            end
        end
    end
end)

-- ═══════════════════════════════════════════════════════════════
-- PLAYER JOIN STAFF CHECK
-- ═══════════════════════════════════════════════════════════════
Players.PlayerAdded:Connect(function(plr)
    if S.stf and S.stfAlert and isStaff(plr.Name) then
        toast("🛡","⚠ STAFF вошёл: "..plr.Name,3,true)
        pill("safe",true,Color3.fromRGB(255,30,70))
        addLog("err","STAFF DETECTED: "..plr.Name)
        if S.autoDis then
            S.espPlr=false; S.silentAim=false; S.aimbot=false
            if TogRefs["espPlr"] then TogRefs["espPlr"].setOn(false) end
            if TogRefs["silentAim"] then TogRefs["silentAim"].setOn(false) end
            if TogRefs["aimbot"] then TogRefs["aimbot"].setOn(false) end
            addLog("warn","Auto Disable сработал")
        end
    end
end)

-- ═══════════════════════════════════════════════════════════════
-- CHARACTER RESPAWN — RESTORE SETTINGS
-- ═══════════════════════════════════════════════════════════════
LP.CharacterAdded:Connect(function(ch)
    task.wait(.5)
    if S.walkSpeed then
        local hum=ch:WaitForChild("Humanoid",3)
        if hum then hum.WalkSpeed=S.wsValue end
    end
    if S.godMode then
        local hum=ch:WaitForChild("Humanoid",3)
        if hum then hum.MaxHealth=math.huge; hum.Health=math.huge end
    end
    addLog("info","Персонаж заспавнен — настройки восстановлены")
end)

-- ═══════════════════════════════════════════════════════════════
-- CANVAS AUTO-SIZE
-- ═══════════════════════════════════════════════════════════════
task.delay(.15,function()
    for _,page in pairs(Pages) do
        local ll=page:FindFirstChildOfClass("UIListLayout")
        if ll then
            page.CanvasSize=UDim2.new(0,0,0,ll.AbsoluteContentSize.Y+20)
            ll:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
                page.CanvasSize=UDim2.new(0,0,0,ll.AbsoluteContentSize.Y+20)
            end)
        end
    end
end)

-- ═══════════════════════════════════════════════════════════════
-- ENTRANCE ANIMATION
-- ═══════════════════════════════════════════════════════════════
Win.Size=UDim2.new(0,WW,0,0)
Win.BackgroundTransparency=1
task.defer(function()
    Tw(Win,{Size=UDim2.new(0,WW,0,WH),BackgroundTransparency=0},.28,Enum.EasingStyle.Back,Enum.EasingDirection.Out)
end)

-- ═══════════════════════════════════════════════════════════════
-- INIT
-- ═══════════════════════════════════════════════════════════════
setTab("combat")
for id,_ in pairs(Pills) do pill(id,false) end
updateXH()

toast("⬡","haXLite v3.0 — Project Delta",3)
print("[haXLite v3.0] Loaded · Delta Executor Android · iQOO Neo 10 · "..os.date("%H:%M:%S"))
