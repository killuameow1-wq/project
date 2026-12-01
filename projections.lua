-- ═══════════════════════════════════════════════════════════════════════════
-- Project Delta — Unified Mobile v27
-- olliE bench / Delta Executor / Android
-- UAC-safe: no speed, no jump, no teleport
--
-- v27 изменения vs v26:
--   [LOOT ESP v7] Полная переработка карточки:
--             - Угловые маркеры вместо размытого квадрат-фона.
--               Четыре пары уголков обрамляют текстовый блок.
--             - Разделитель "──" между именем и дистанцией.
--             - Badge-pill: увеличена высота до 15px, шрифт GothamBold(5).
--             - Dot-пульс: dot радиус анимируется ±1.5px для tier>=4.
--             - Ring2: толщина пульсирует 0.9–2.0 вместо постоянной.
--             - GlowLine расширен: теперь tier>=2 (COM тоже) слабый glow.
--   [LOOT DB] Расширена база контейнеров:
--             - Large/Small ABPOPA Box подняты до tier 5.
--             - Grenade Crate, Grenade Box добавлены tier 4.
--             - PC, Computer, Laptop, Server, GPU, CPU, RAM → tier 5.
--             - 20+ новых вариантов имён контейнеров.
--   [GROUND LOOT] Новый сканер предметов на земле (BasePart/Model):
--             - RPG-7, SPSh-44 flare gun, PG-7V ракета → tier 5.
--             - Golden KGB Pistol, AS Val → tier 5.
--             - Ценности: Gold Watch, OONTAIN, Anton Plushie и др. → tier 5.
--             - Оружие на земле (AK, SVD, PKM…) → tier 4.
--             - Аптечки на земле → tier 3.
--             - Ground scan отдельный ESP слой (G_ESP), scan DescendantAdded.
--   [NPC DB] Расширен список ботов:
--             - Добавлены: Drone, Guard Dog, Prisoner,
--               Distress Prisoner (tier 1).
--             - Добавлены мирные: Enzo, Zara, The Storekeeper.
--             - Новые имена T2: Guerrilla, Hunter, Armed Scav.
--             - Новые имена T3: Militia Commander, Occupant Heavy,
--               EDF Heavy, EDF Marksman, Raider Captain.
--   [FIX] Single-instance guard добавлен PD_V27.
--   [FIX] B_FIELDS sync с полем skel.
--   [FIX] Ground ESP purge при AncestryChanged.
-- ═══════════════════════════════════════════════════════════════════════════

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local CoreGui    = game:GetService("CoreGui")
local LP         = Players.LocalPlayer
local Camera     = Workspace.CurrentCamera

-- ── single-instance guard ────────────────────────────────────────────────
for _, ver in ipairs({"V23","V24","V25","V26","V27"}) do
    local kl = "PD_"..ver.."_LOADED"
    local kd = "PD_"..ver.."_DESTROY"
    if getgenv()[kl] then
        pcall(function() getgenv()[kd]() end)
        task.wait(0.3)
    end
end
getgenv().PD_V27_LOADED = true

local CONN, DRAWN, GUI_OBJ = {}, {}, {}

local STUB_MT = {}
STUB_MT.__index    = function() return nil end
STUB_MT.__newindex = function() end
local function stub() return setmetatable({}, STUB_MT) end
local function isStub(d) return getmetatable(d) == STUB_MT end

local function safeDraw(class)
    local ok, obj = pcall(Drawing.new, class)
    if ok and obj then table.insert(DRAWN, obj); return obj end
    return stub()
end
local function safeRemove(d)
    if d and not isStub(d) then pcall(function() d:Remove() end) end
end

-- ── LootConns/WatchedContainers ─────────────────────────────────────────
local LootConns         = {}
local WatchedContainers = {}

local function clearAll()
    for _, o in ipairs(DRAWN)   do pcall(function() o:Remove()    end) end
    for _, c in ipairs(CONN)    do pcall(function() c:Disconnect() end) end
    for _, g in ipairs(GUI_OBJ) do pcall(function() g:Destroy()   end) end
    for _, conns in pairs(LootConns) do
        for _, cc in ipairs(conns) do pcall(function() cc:Disconnect() end) end
    end
    DRAWN, CONN, GUI_OBJ = {}, {}, {}
    LootConns         = {}
    WatchedContainers = {}
    if _G.PD_Rayfield23 and _G.PD_Rayfield23.Destroy then
        pcall(function() _G.PD_Rayfield23:Destroy() end)
    end
end
getgenv().PD_V23_DESTROY = function() clearAll(); getgenv().PD_V23_LOADED = false end
getgenv().PD_V24_DESTROY = function() clearAll(); getgenv().PD_V24_LOADED = false end
getgenv().PD_V25_DESTROY = function() clearAll(); getgenv().PD_V25_LOADED = false end
getgenv().PD_V26_DESTROY = function() clearAll(); getgenv().PD_V26_LOADED = false end
getgenv().PD_V27_DESTROY = function() clearAll(); getgenv().PD_V27_LOADED = false end

-- ═══════════════════════════════════════════════════════════════════════════
-- CONFIG
-- ═══════════════════════════════════════════════════════════════════════════
local CFG = {
    -- ── Player ESP ──
    PlayerESP=true,
    P_CornerBox=true, P_Fill=true,
    P_Health=true, P_Name=true, P_Dist=true,
    P_Tracer=false, P_Skeleton=true, P_Weapon=true,
    P_TeamColor=false,
    P_RenderDist=500,

    P_BoxColor    = Color3.fromRGB(0,200,255),
    P_FillColor   = Color3.fromRGB(0,200,255),
    P_SkelColor   = Color3.fromRGB(255,180,0),
    P_NameColor   = Color3.fromRGB(255,255,255),
    P_DistColor   = Color3.fromRGB(160,160,160),
    P_TracerColor = Color3.fromRGB(255,60,60),

    P_RGB_Box=false, P_RGB_Fill=false, P_RGB_Skel=false,
    P_RGB_Name=false, P_RGB_Dist=false, P_RGB_Tracer=false,
    P_RgbSpeed=0.6,

    -- ── Bot ESP ──
    BotESP=true,
    B_CornerBox=true, B_Fill=true,
    B_Health=true, B_Name=true, B_Dist=true,
    B_Tracer=false, B_Skeleton=true,
    B_RenderDist=350,

    B_BoxColor    = Color3.fromRGB(180,180,180),
    B_FillColor   = Color3.fromRGB(180,180,180),
    B_NameColor   = Color3.fromRGB(220,220,220),
    B_DistColor   = Color3.fromRGB(165,165,165),
    B_TracerColor = Color3.fromRGB(255,80,80),

    B_RGB_Box=false, B_RGB_Fill=false,
    B_RGB_Name=false, B_RGB_Dist=false, B_RGB_Tracer=false,
    B_RgbSpeed=0.6,

    -- ── Loot ──
    LootESP=true, L_RenderDist=250,
    L_MinBright=0.15,

    -- ── Ground Loot (v27) ──
    GroundESP=true, G_RenderDist=120,

    -- ── Mine ──
    MineESP=true, M_RenderDist=200,

    -- ── Aim ──
    Aim=false,
    AimSmooth=0.12, AimFOV=160, AimPart="Head",
    AimBots=true, AimPlayers=false,
    AimHumanize=0.35, AimPrediction=0.045,
    AimMaxAngle=8, AimStickyTime=0.15,
    AimMinDt=1/60,

    -- ── Misc ──
    NoRecoil=false, NoSpread=false, InstantReload=false,
    Fullbright=false, StaffProtection=true,

    -- ── Internal ──
    _aimVel=Vector3.new(0,0,0), _aimPrevPos=nil, _aimPrevTime=0,
    _aimHolding=false,
    _aimStickyObj=nil, _aimStickyT=0,
    _aimLastUpdate=0,
    _lastStaffCheck=0,
}

-- ── Rainbow hue clocks ───────────────────────────────────────────────────
local _pHue, _bHue = 0, 0
local pRGB = Color3.fromHSV(0,1,1)
local bRGB = Color3.fromHSV(0.5,1,1)

local function pCol(flag, staticCol) return CFG[flag] and pRGB or staticCol end
local function bCol(flag, staticCol) return CFG[flag] and bRGB or staticCol end

-- ═══════════════════════════════════════════════════════════════════════════
-- NPC DATABASE  — v27: расширен
-- ═══════════════════════════════════════════════════════════════════════════
local PEACEFUL = {
    Tarmo=true, Mihkel=true, George=true, Seryozha=true,
    Jake=true, Broker=true, Designer=true, Guide=true,
    Anna=true, Nurse=true, Mechanic=true, Vasily=true,
    Piotr=true, Igor=true, Viktor=true, Sofia=true,
    Doctor=true, Trader=true, Vendor=true, Blaze=true,
    Enzo=true, Zara=true,
    ["The Broker"]=true, ["The Guide"]=true, ["The Mechanic"]=true,
    ["The Nurse"]=true, ["The Designer"]=true, ["The Storekeeper"]=true,
    Quartermaster=true, Storekeeper=true, Innkeeper=true,
    Bartender=true, Medic=true, Engineer=true, Technician=true,
    Scout=true, Courier=true, Pilot=true,
}

local HOSTILE = {
    -- ── Tier 1 — обычные бандиты (жёлтый) ──────────────────────────────
    ["Highway Rat"]          ={tier=1,color=Color3.fromRGB(255,200,100)},
    ["Wasteland Rat"]        ={tier=1,color=Color3.fromRGB(255,200,100)},
    ["East Bandit"]          ={tier=1,color=Color3.fromRGB(255,180,80)},
    ["West Bandit"]          ={tier=1,color=Color3.fromRGB(255,180,80)},
    ["North Bandit"]         ={tier=1,color=Color3.fromRGB(255,180,80)},
    ["South Bandit"]         ={tier=1,color=Color3.fromRGB(255,180,80)},
    ["Forest Bandit"]        ={tier=1,color=Color3.fromRGB(180,220,80)},
    ["Cave Bandit"]          ={tier=1,color=Color3.fromRGB(160,180,80)},
    ["Scavenger"]            ={tier=1,color=Color3.fromRGB(230,180,70)},
    ["Raider"]               ={tier=1,color=Color3.fromRGB(255,180,80)},
    ["Wanderer"]             ={tier=1,color=Color3.fromRGB(220,190,90)},
    ["Looter"]               ={tier=1,color=Color3.fromRGB(220,185,80)},
    ["Drifter"]              ={tier=1,color=Color3.fromRGB(210,180,75)},
    ["Outlaw"]               ={tier=1,color=Color3.fromRGB(240,180,70)},
    ["Thug"]                 ={tier=1,color=Color3.fromRGB(230,170,60)},
    ["Bandit"]               ={tier=1,color=Color3.fromRGB(255,185,80)},
    -- [v27] дополнительные tier-1
    ["Zombie"]               ={tier=1,color=Color3.fromRGB(100,200,80)},
    ["Infected"]             ={tier=1,color=Color3.fromRGB(80,200,100)},
    ["Drone"]                ={tier=1,color=Color3.fromRGB(200,200,80)},
    ["Guard Dog"]            ={tier=1,color=Color3.fromRGB(210,160,60)},
    ["Prisoner"]             ={tier=1,color=Color3.fromRGB(180,180,120)},
    ["Distress Prisoner"]    ={tier=1,color=Color3.fromRGB(180,180,120)},

    -- ── Tier 2 — вооружённые (оранжевый) ────────────────────────────────
    ["Highway Bandit"]       ={tier=2,color=Color3.fromRGB(255,140,0)},
    ["Wasteland Bandit"]     ={tier=2,color=Color3.fromRGB(255,140,0)},
    ["Sniper Bandit"]        ={tier=2,color=Color3.fromRGB(255,100,0)},
    ["Marksman Bandit"]      ={tier=2,color=Color3.fromRGB(255,100,0)},
    ["Armed Bandit"]         ={tier=2,color=Color3.fromRGB(255,120,0)},
    ["Tunnel Bandit"]        ={tier=2,color=Color3.fromRGB(200,120,30)},
    ["Scav"]                 ={tier=2,color=Color3.fromRGB(200,130,50)},
    ["Outpost Guard"]        ={tier=2,color=Color3.fromRGB(220,130,30)},
    ["Raider Guard"]         ={tier=2,color=Color3.fromRGB(230,130,40)},
    ["Militia"]              ={tier=2,color=Color3.fromRGB(210,140,40)},
    ["Armed Scav"]           ={tier=2,color=Color3.fromRGB(205,125,45)},
    ["Rogue"]                ={tier=2,color=Color3.fromRGB(220,125,35)},
    ["Hunter"]               ={tier=2,color=Color3.fromRGB(180,160,50)},
    ["Guerrilla"]            ={tier=2,color=Color3.fromRGB(160,190,50)},

    -- ── Tier 3 — солдаты (красный/синий) ────────────────────────────────
    ["Anton Guard"]          ={tier=3,color=Color3.fromRGB(230,60,60)},
    ["Occupant Soldier"]     ={tier=3,color=Color3.fromRGB(80,80,220)},
    ["Occupant Sniper"]      ={tier=3,color=Color3.fromRGB(80,80,220)},
    ["Occupant Survey Team"] ={tier=3,color=Color3.fromRGB(80,80,220)},
    ["UNO Soldier"]          ={tier=3,color=Color3.fromRGB(100,210,100)},
    ["EDF Soldier"]          ={tier=3,color=Color3.fromRGB(60,180,255)},
    ["EDF Sniper"]           ={tier=3,color=Color3.fromRGB(60,180,255)},
    ["Militia Soldier"]      ={tier=3,color=Color3.fromRGB(160,200,80)},
    ["Militia Sniper"]       ={tier=3,color=Color3.fromRGB(140,200,70)},
    ["Militia Commander"]    ={tier=3,color=Color3.fromRGB(120,210,60)},
    ["Occupant Commander"]   ={tier=3,color=Color3.fromRGB(100,100,240)},
    ["Occupant Heavy"]       ={tier=3,color=Color3.fromRGB(90,90,230)},
    ["EDF Heavy"]            ={tier=3,color=Color3.fromRGB(50,160,255)},
    ["EDF Marksman"]         ={tier=3,color=Color3.fromRGB(55,170,255)},
    ["Raider Captain"]       ={tier=3,color=Color3.fromRGB(240,80,40)},
    ["Helicopter Pilot"]     ={tier=3,color=Color3.fromRGB(100,180,220)},

    -- ── Tier 4 — боссы (пульсируют) ─────────────────────────────────────
    ["Anton"]                ={tier=4,color=Color3.fromRGB(255,36,0)},
    ["Dozer"]                ={tier=4,color=Color3.fromRGB(180,0,0)},
    ["Whisper"]              ={tier=4,color=Color3.fromRGB(200,0,255)},
    ["Death"]                ={tier=4,color=Color3.fromRGB(255,0,0)},
    ["DEATH"]                ={tier=4,color=Color3.fromRGB(255,0,0)},
    ["Griff"]                ={tier=4,color=Color3.fromRGB(255,36,0)},
    ["Scav King"]            ={tier=4,color=Color3.fromRGB(255,100,0)},
    ["ScavKing"]             ={tier=4,color=Color3.fromRGB(255,100,0)},
    ["MI-24V"]               ={tier=4,color=Color3.fromRGB(255,50,50)},
    ["MI-24"]                ={tier=4,color=Color3.fromRGB(255,55,55)},
    ["BTR-80"]               ={tier=4,color=Color3.fromRGB(200,50,50)},
    ["BTR-80A"]              ={tier=4,color=Color3.fromRGB(210,55,55)},
    ["APC"]                  ={tier=4,color=Color3.fromRGB(205,52,52)},
    ["Reaper"]               ={tier=4,color=Color3.fromRGB(220,0,180)},
    ["Shadow"]               ={tier=4,color=Color3.fromRGB(160,0,255)},
    ["EDF Commander"]        ={tier=4,color=Color3.fromRGB(0,80,255)},
    ["Juggernaut"]           ={tier=4,color=Color3.fromRGB(255,20,20)},
    ["Colossus"]             ={tier=4,color=Color3.fromRGB(255,30,30)},
    ["Zombie Boss"]          ={tier=4,color=Color3.fromRGB(50,180,50)},
}

local function classify(m)
    if Players:GetPlayerFromCharacter(m) then return nil end
    if PEACEFUL[m.Name] then return nil end
    local d = HOSTILE[m.Name]; if d then return d end
    local lo = m.Name:lower()
    for k, v in pairs(HOSTILE) do
        if lo:find(k:lower(), 1, true) then return v end
    end
    for pk in pairs(PEACEFUL) do
        if lo:find(pk:lower(), 1, true) then return nil end
    end
    if m:FindFirstChildOfClass("Humanoid") then
        return nil  -- unknown NPC hidden
    end
    return nil
end

local function getNPCName(m)
    local dn = m:GetAttribute("DisplayName") or m:GetAttribute("Name")
    if dn and type(dn)=="string" and #dn > 0 then return dn end
    return (m.Name:gsub("_%d+$",""):gsub("%d+$",""))
end

local TIER_ICON = {
    [1] = "",
    [2] = " [!]",
    [3] = " [!!]",
    [4] = " [BOSS]",
}

-- ═══════════════════════════════════════════════════════════════════════════
-- DRAWING PRIMITIVES
-- ═══════════════════════════════════════════════════════════════════════════
local function w2s(pos)
    local p, vis = Camera:WorldToViewportPoint(pos)
    return Vector2.new(p.X, p.Y), vis and p.Z > 0
end
local function myRoot()
    local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart")
end

local function dLine(thick, col)
    local l = safeDraw("Line")
    l.Thickness=thick or 1; l.Color=col or Color3.new(1,1,1); l.Visible=false
    return l
end
local function dSquare(thick, filled)
    local s = safeDraw("Square")
    s.Thickness=thick or 1; s.Filled=filled or false; s.Visible=false
    return s
end
local function dText(sz, font)
    local t = safeDraw("Text")
    t.Size=sz or 13; t.Center=true; t.Outline=true
    t.OutlineColor=Color3.new(0,0,0); t.Font=font or 3; t.Visible=false
    return t
end
local function dCircle()
    local c = safeDraw("Circle")
    c.Thickness=1.5; c.Filled=false; c.NumSides=24; c.Visible=false
    return c
end
local function dCircleFilled()
    local c = safeDraw("Circle")
    c.Filled=true; c.NumSides=20; c.Visible=false
    return c
end

-- ── Corner box ───────────────────────────────────────────────────────────
local CORNER_FRAC = 0.30
local function newCornerBox(col)
    local t = {}
    for i = 1, 8 do t[i] = dLine(1.8, col or Color3.fromRGB(0,200,255)) end
    return t
end
local function hideCorners(cb)
    for i = 1, 8 do local l = rawget(cb,i); if l then l.Visible=false end end
end
local function drawCornerBox(cb, bp, bs, col, show)
    if not show then hideCorners(cb); return end
    local lx = math.max(bs.X * CORNER_FRAC, 6)
    local ly = math.max(bs.Y * CORNER_FRAC, 6)
    local x1,y1 = bp.X, bp.Y
    local x2,y2 = bp.X+bs.X, bp.Y+bs.Y
    local function set(i,fx,fy,tx,ty)
        local l=cb[i]
        if l then l.From=Vector2.new(fx,fy); l.To=Vector2.new(tx,ty); l.Color=col; l.Visible=true end
    end
    set(1,x1,y1,x1+lx,y1); set(2,x1,y1,x1,y1+ly)
    set(3,x2,y1,x2-lx,y1); set(4,x2,y1,x2,y1+ly)
    set(5,x1,y2,x1+lx,y2); set(6,x1,y2,x1,y2-ly)
    set(7,x2,y2,x2-lx,y2); set(8,x2,y2,x2,y2-ly)
end

-- ── HP Bar ───────────────────────────────────────────────────────────────
local function drawHpBar(bgSq, fillSq, barX, topY, boxH, ratio, show)
    if not show then
        bgSq.Visible=false; fillSq.Visible=false; return
    end
    local h   = math.max(boxH, 6)
    local BAR = 4
    bgSq.Position    = Vector2.new(barX, topY)
    bgSq.Size        = Vector2.new(BAR, h)
    bgSq.Color       = Color3.fromRGB(15,15,15)
    bgSq.Transparency= 0.25
    bgSq.Filled      = true
    bgSq.Visible     = true
    local fh = math.max(h * math.clamp(ratio, 0, 1), 1)
    fillSq.Position    = Vector2.new(barX, topY + h - fh)
    fillSq.Size        = Vector2.new(BAR, fh)
    fillSq.Color       = Color3.fromHSV(ratio * 0.33, 1, 1)
    fillSq.Transparency= 0
    fillSq.Filled      = true
    fillSq.Visible     = true
end

-- ═══════════════════════════════════════════════════════════════════════════
-- SKELETON
-- ═══════════════════════════════════════════════════════════════════════════
local R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"UpperTorso","LeftUpperArm"}, {"LeftUpperArm","LeftLowerArm"},  {"LeftLowerArm","LeftHand"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"LowerTorso","LeftUpperLeg"}, {"LeftUpperLeg","LeftLowerLeg"},  {"LeftLowerLeg","LeftFoot"},
}
local R6 = {
    {"Head","Torso"},
    {"Torso","Left Arm"}, {"Torso","Right Arm"},
    {"Torso","Left Leg"}, {"Torso","Right Leg"},
}
local SKEL_N = #R15

local function FindPartDeep(model, name)
    local c = model:FindFirstChild(name)
    if c and c:IsA("BasePart") then return c end
    for _, d in ipairs(model:GetDescendants()) do
        if d.Name == name and d:IsA("BasePart") then return d end
    end
    return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- BOUNDING BOX
-- ═══════════════════════════════════════════════════════════════════════════
local function getBBox(model)
    local mnX,mnY,mxX,mxY = math.huge,math.huge,-math.huge,-math.huge
    local any = false
    for _, part in ipairs(model:GetDescendants()) do
        if part:IsA("BasePart")
            and part.Name ~= "HumanoidRootPart"
            and part.Transparency < 0.99
        then
            local sz, cf = part.Size, part.CFrame
            local hx,hy,hz = sz.X*.5, sz.Y*.5, sz.Z*.5
            for _, ofs in ipairs({
                Vector3.new( hx, hy, hz), Vector3.new(-hx, hy, hz),
                Vector3.new( hx,-hy, hz), Vector3.new(-hx,-hy, hz),
                Vector3.new( hx, hy,-hz), Vector3.new(-hx, hy,-hz),
                Vector3.new( hx,-hy,-hz), Vector3.new(-hx,-hy,-hz),
            }) do
                local p3 = Camera:WorldToViewportPoint((cf*CFrame.new(ofs)).Position)
                if p3.Z > 0 then
                    any = true
                    if p3.X<mnX then mnX=p3.X end; if p3.Y<mnY then mnY=p3.Y end
                    if p3.X>mxX then mxX=p3.X end; if p3.Y>mxY then mxY=p3.Y end
                end
            end
        end
    end
    if any then return Vector2.new(mnX,mnY), Vector2.new(mxX-mnX, mxY-mnY) end
    local hrp = model:FindFirstChild("HumanoidRootPart")
    local hum = model:FindFirstChildOfClass("Humanoid")
    if hrp then
        local height = (hum and hum.HipHeight > 0) and (hum.HipHeight*2+0.5) or 5
        local topW  = hrp.Position + Vector3.new(0, height*0.5, 0)
        local botW  = hrp.Position - Vector3.new(0, height*0.5, 0)
        local topS  = Camera:WorldToViewportPoint(topW)
        local botS  = Camera:WorldToViewportPoint(botW)
        if topS.Z > 0 or botS.Z > 0 then
            local sw  = math.max(math.abs(topS.X-botS.X), 20)
            local sh  = math.max(math.abs(topS.Y-botS.Y), 4)
            local hrpS = Camera:WorldToViewportPoint(hrp.Position)
            return Vector2.new(hrpS.X-sw*0.5, math.min(topS.Y,botS.Y)), Vector2.new(sw, sh)
        end
    end
    return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- HIDE HELPERS
-- ═══════════════════════════════════════════════════════════════════════════
local P_FIELDS = {"fill","hpBg","hpFill","name","dist","tracer"}
local function hideAllP(o)
    hideCorners(o.corners)
    for _, k in ipairs(P_FIELDS) do o[k].Visible=false end
    for i = 1, SKEL_N do o.skel[i].Visible=false end
end

local B_FIELDS = {"fill","hpBg","hpFill","name","info","tracer"}
local function hideAllB(o)
    hideCorners(o.corners)
    for _, k in ipairs(B_FIELDS) do o[k].Visible=false end
    if o.skel then
        for i = 1, SKEL_N do if o.skel[i] then o.skel[i].Visible=false end end
    end
end

-- [v27] hideAllL — угловые маркеры + разделитель
local function hideAllL(e)
    e.dot.Visible=false; e.ring.Visible=false; e.ring2.Visible=false
    if e.glowLine  then e.glowLine.Visible=false  end
    if e.badgeBg   then e.badgeBg.Visible=false   end
    if e.badgeTxt  then e.badgeTxt.Visible=false  end
    e.lblName.Visible=false
    e.lblSep.Visible=false
    e.lblDist.Visible=false
    -- угловые маркеры карточки (8 линий)
    if e.cardCorners then
        for i=1,8 do if e.cardCorners[i] then e.cardCorners[i].Visible=false end end
    end
end

local function hideAllM(e)
    e.circle.Visible=false; e.cross1.Visible=false
    e.cross2.Visible=false; e.lbl.Visible=false
end

-- [v27] Ground loot hide
local function hideAllG(e)
    if e.dot   then e.dot.Visible=false   end
    if e.ring  then e.ring.Visible=false  end
    if e.lbl   then e.lbl.Visible=false   end
    if e.badge then e.badge.Visible=false end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- STAFF PROTECTION
-- ═══════════════════════════════════════════════════════════════════════════
local function checkStaff()
    if not CFG.StaffProtection then return false end
    local now = tick()
    if now - CFG._lastStaffCheck < 3 then return false end
    CFG._lastStaffCheck = now
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local nm, dn = p.Name:lower(), p.DisplayName:lower()
            for _, kw in ipairs({"staff","mod","admin","dev","owner","anti"}) do
                if nm:find(kw,1,true) or dn:find(kw,1,true) then
                    CFG.Aim=false; CFG.NoRecoil=false; CFG.NoSpread=false
                    CFG.InstantReload=false; CFG.PlayerESP=false
                    CFG.BotESP=false; CFG.LootESP=false; CFG.MineESP=false
                    CFG.GroundESP=false
                    pcall(function()
                        game:GetService("StarterGui"):SetCore("SendNotification",{
                            Title="[!] Staff Detected",Text="All features disabled.",Duration=8})
                    end)
                    return true
                end
            end
        end
    end
    return false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- GUN MODS
-- ═══════════════════════════════════════════════════════════════════════════
local gunTimer = 0
local function applyGunMods()
    if not (CFG.NoRecoil or CFG.NoSpread or CFG.InstantReload) then return end
    local char = LP.Character; if not char then return end
    local tool = char:FindFirstChildOfClass("Tool"); if not tool then return end
    for _, d in ipairs(tool:GetDescendants()) do
        if d:IsA("NumberValue") then
            local nm = d.Name:lower()
            if CFG.NoRecoil      and nm:find("recoil",1,true) then d.Value=0    end
            if CFG.NoSpread      and nm:find("spread",1,true) then d.Value=0    end
            if CFG.InstantReload and nm:find("reload",1,true) then d.Value=0.01 end
        end
    end
end
table.insert(CONN, RunService.Heartbeat:Connect(function(dt)
    gunTimer = gunTimer + dt
    if gunTimer >= 0.5 then gunTimer=0; applyGunMods() end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- PLAYER ESP
-- ═══════════════════════════════════════════════════════════════════════════
local P_ESP = {}

local function mkP()
    local fill   = dSquare(0, true)
    local hpBg   = dSquare(0, true)
    local hpFill = dSquare(0, true)
    local corners= newCornerBox(CFG.P_BoxColor)
    local tracer = dLine(1, CFG.P_TracerColor)
    local name   = dText(14, 3)
    local dist   = dText(11, 2)
    local skel = {}
    for i = 1, SKEL_N do skel[i] = dLine(1.4, CFG.P_SkelColor) end
    return {
        corners=corners, fill=fill,
        hpBg=hpBg, hpFill=hpFill,
        name=name, dist=dist, tracer=tracer,
        skel=skel,
    }
end
local function destroyPDrawings(o)
    for i = 1, 8 do safeRemove(o.corners[i]) end
    for _, k in ipairs(P_FIELDS) do safeRemove(o[k]) end
    for i = 1, SKEL_N do safeRemove(o.skel[i]) end
end
local function addP(p)
    if p == LP or P_ESP[p] then return end
    P_ESP[p] = mkP()
    table.insert(CONN, p.CharacterAdded:Connect(function()
        task.wait(0.15)
        local o = P_ESP[p]
        if o then destroyPDrawings(o); P_ESP[p] = mkP() end
    end))
end
local function removeP(p)
    local o = P_ESP[p]; if not o then return end
    destroyPDrawings(o); P_ESP[p] = nil
end

for _, p in ipairs(Players:GetPlayers()) do addP(p) end
table.insert(CONN, Players.PlayerAdded:Connect(addP))
table.insert(CONN, Players.PlayerRemoving:Connect(removeP))

-- ═══════════════════════════════════════════════════════════════════════════
-- BOT ESP  — v27: расширенная база NPC
-- ═══════════════════════════════════════════════════════════════════════════
local B_ESP = {}

local function mkB()
    local fill   = dSquare(0, true)
    local hpBg   = dSquare(0, true)
    local hpFill = dSquare(0, true)
    local corners= newCornerBox(CFG.B_BoxColor)
    local tracer = dLine(1, CFG.B_TracerColor)
    local name   = dText(13, 3)
    local info   = dText(10, 2)
    local skel = {}
    for i = 1, SKEL_N do skel[i] = dLine(1.2, Color3.fromRGB(180,180,180)) end
    return {
        corners=corners, fill=fill,
        hpBg=hpBg, hpFill=hpFill,
        name=name, info=info, tracer=tracer,
        skel=skel,
    }
end
local function destroyBDrawings(o)
    for i = 1, 8 do safeRemove(o.corners[i]) end
    for _, k in ipairs(B_FIELDS) do safeRemove(o[k]) end
    if o.skel then for i=1,SKEL_N do safeRemove(o.skel[i]) end end
end
local function removeB(m)
    local b = B_ESP[m]; if not b then return end
    destroyBDrawings(b.obj)
    if b.conn then pcall(function() b.conn:Disconnect() end) end
    B_ESP[m] = nil
end
local function addB(m)
    if B_ESP[m] or not m:IsA("Model") then return end
    local d = classify(m); if not d then return end
    local cn = m.AncestryChanged:Connect(function()
        if not m.Parent then removeB(m) end
    end)
    B_ESP[m] = {obj=mkB(), data=d, conn=cn}
end

local function scanForBots(parent, depth)
    if not parent or depth > 6 then return end
    for _, c in ipairs(parent:GetChildren()) do
        if c:IsA("Model") then addB(c) end
        if c:IsA("Folder") or c:IsA("Model") then
            scanForBots(c, depth+1)
        end
    end
end
scanForBots(Workspace, 1)

table.insert(CONN, Workspace.DescendantAdded:Connect(function(d)
    if d:IsA("Model") then
        task.wait(0.2); if d and d.Parent then addB(d) end
    end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- MINE ESP
-- ═══════════════════════════════════════════════════════════════════════════
local MINE_KW = {"mine","landmine","claymore","tripmire","trap","explosive",
                 "pmn","mon-","molniya","booby","deployable"}
local function isMine(obj)
    if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end
    local nm = obj.Name:lower()
    for _, kw in ipairs(MINE_KW) do
        if nm:find(kw,1,true) then return true end
    end
    return false
end

local M_ESP = {}
local function mkM()
    local RED = Color3.fromRGB(255,50,50)
    return {
        circle = (function() local c=dCircle(); c.Color=RED; return c end)(),
        cross1 = dLine(1.5, RED),
        cross2 = dLine(1.5, RED),
        lbl    = (function() local t=dText(12); t.Color=Color3.fromRGB(255,120,120); return t end)(),
    }
end
local function removeM(obj)
    local e = M_ESP[obj]; if not e then return end
    for _, k in ipairs({"circle","cross1","cross2","lbl"}) do safeRemove(e[k]) end
    if e.conn then pcall(function() e.conn:Disconnect() end) end
    M_ESP[obj] = nil
end
local function addM(obj)
    if M_ESP[obj] or not obj or not obj.Parent then return end
    if not isMine(obj) then return end
    local e = mkM()
    e.conn = obj.AncestryChanged:Connect(function()
        if not obj.Parent then removeM(obj) end
    end)
    M_ESP[obj] = e
end

for _, d in ipairs(Workspace:GetDescendants()) do addM(d) end
table.insert(CONN, Workspace.DescendantAdded:Connect(function(d)
    task.wait(0.1); if d and d.Parent then addM(d) end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOT DATABASE  — v27
-- ═══════════════════════════════════════════════════════════════════════════
local LOOT_PRIO = {
    -- ══ tier 5 — RARE (красный) ══════════════════════════════════════════
    Safe=5,
    ["KGB Cache"]=5, ["KGB Satchel Bag"]=5, ["KGB Satchel"]=5,
    ["Military Supply Drop"]=5, ["EDF Supply Drop"]=5,
    ["Airdrop"]=5, ["Supply Drop"]=5,
    ["Hidden Cache"]=5, ["Hidden Stash"]=5, ["Stash"]=5,
    ["Secret Cache"]=5, ["Helicopter Crash Site"]=5,
    ["Helix Case"]=5, ["Organ Cooler"]=5, ["Serum Case"]=5,
    ["Stim Box"]=5,
    ["Gift Box"]=5, ["Small Gift Box"]=5, ["Medium Gift Box"]=5, ["Large Gift Box"]=5,
    -- [v27] ABPOPA подняты до tier 5 (содержат RPG-7, AS Val)
    ["Large ABPOPA Box"]=5, ["Large ABPOPA Crate"]=5,
    ["Large Abpopa Box"]=5, ["Large Abpopa Crate"]=5,
    ["Small ABPOPA Box"]=5, ["Small ABPOPA Crate"]=5,
    ["Small Abpopa Box"]=5, ["Small Abpopa Crate"]=5,
    -- PC / Electronics
    PC=5, Computer=5, Laptop=5, Server=5,
    ["Server Rack"]=5, ["Hacker Computer"]=5, Electronics=5,
    -- Keycards / Docs
    ["Keycard Chest"]=5, ["Locked Box"]=5, ["Evidence Bag"]=5,
    ["Card Reader"]=5, Terminal=5,
    -- Weapon Cases
    ["Weapon Case"]=5, ["Rifle Case"]=5, ["Gun Case"]=5,
    ["Safe Box"]=5, ["Secure Container"]=5,
    -- Keys
    ["Marked Room Key"]=5,
    ["Red Keycard"]=5, ["Blue Keycard"]=5,
    ["Green Keycard"]=5, ["Yellow Keycard"]=5,
    ["Keycard"]=5, ["Frigate Key"]=5,
    -- Docs / drives
    ["Intelligence Folder"]=5, ["Lab Case"]=5,
    ["Encrypted Drive"]=5, ["Black Box"]=5,
    -- Special
    ["Special Loot"]=5, ["Hidden Package"]=5,
    ["Scav King's Crown"]=5, ["TIX Golden Ticket"]=5,

    -- ══ tier 4 — MIL (оранжевый) ═════════════════════════════════════════
    ["Large Military Box"]=4, ["Small Military Box"]=4,
    ["Military Crate"]=4, ["Military Box"]=4,
    ["Weapon Cache"]=4, ["Weapon Box"]=4, ["Weapon Crate"]=4,
    ["Ammo Box"]=4, ["Ammo Crate"]=4,
    -- [v27] гранатные ящики явно
    ["Grenade Crate"]=4, ["Grenade Box"]=4,
    ["Satchel Bag"]=4, ["Sports Bag"]=4, ["Tactical Bag"]=4,
    ["Gun Bag"]=4, ["Weapon Pouch"]=4,
    ["Duffel Bag"]=4, ["Duffle Bag"]=4,
    Locker=4,
    ["Modification Station"]=4, ["Modification Bench"]=4,
    Toolbox=4, ["Tool Box"]=4,
    ["Filing Cabinet"]=4,
    ["Armor Stand"]=4, ["Supply Crate"]=4,
    ["Large Shipping Crate"]=4, ["Small Shipping Crate"]=4,
    ["Shipping Crate"]=4,
    ["Grenade Bag"]=4, ["Plate Carrier"]=4,
    ["Ballistic Vest"]=4, ["Heavy Vest"]=4, ["Helmet Bag"]=4,
    ["Drop Bag"]=4, ["Cargo Box"]=4, ["Cargo Crate"]=4,
    ["Weapons Stash"]=4, ["Buried Stash"]=4,
    ["Cache Bag"]=4, ["Ammo Dump"]=4,
    ["Launcher Pouch"]=4,

    -- ══ tier 3 — MED (жёлтый) ════════════════════════════════════════════
    Medbag=3, ["Medical Bag"]=3, ["Med Bag"]=3,
    Medkit=3, ["First Aid Kit"]=3, ["Infantry First Aid Kit"]=3,
    ["Medic Bag"]=3, ["Medical Kit"]=3, ["Medic Kit"]=3,
    ["Cash Register"]=3, Lunchbox=3,
    ["Food Crate"]=3, Fridge=3, Freezer=3, Refrigerator=3,
    ["Crash Bag"]=3, ["Pharmacy Box"]=3, ["Aid Station"]=3,
    ["Blood Bag"]=3, ["Trauma Kit"]=3, ["Morphine Box"]=3,
    ["Stim Pack"]=3, ["Food Bag"]=3, ["Ration Box"]=3,
    ["Water Barrel"]=3, ["Survival Kit"]=3,
    ["Emergency Kit"]=3, ["Medical Supplies"]=3,

    -- ══ tier 2 — COM (голубой) ═══════════════════════════════════════════
    Backpack=2, Rucksack=2, Bag=2,
    Jacket=2, Barrel=2,
    ["Ammo Pouch"]=2,
    ["Dead Scav"]=2, ["Dead Bandit"]=2,
    ["Dead Soldier"]=2, ["Dead Guard"]=2, ["Dead EDF"]=2, ["Dead Pilot"]=2,
    ["Gas Can"]=2, ["Fuel Barrel"]=2,
    ["Tool Bag"]=2, ["Scrap Bag"]=2, ["Parts Bag"]=2,
    ["Storage Box"]=2, ["Storage Crate"]=2,
    Footlocker=2, Chest=2,
}

-- [v27] Ground loot — предметы на земле
-- Scan ищет BasePart/Model по имени. Не контейнер — сам предмет.
local GROUND_PRIO = {
    -- tier 5 — оружие/редкость на земле
    ["RPG-7"]=5, ["RPG"]=5, ["RPG7"]=5,
    ["SPSh-44"]=5, ["SPSh44"]=5, ["Flare Gun"]=5,
    ["PG-7V"]=5, ["PG7V"]=5,
    ["AS Val"]=5, ["ASVal"]=5,
    ["Golden Makarov"]=5, ["KGB Pistol"]=5, ["Golden Pistol"]=5,
    -- ценности
    ["Gold Watch"]=5, ["OONTAIN"]=5, ["Cat Token"]=5,
    ["Anton Plushie"]=5, ["Dozer Plushie"]=5, ["Whisper Plushie"]=5,
    ["Golden Skull"]=5, ["50g Gold"]=5, ["50G Of Gold"]=5,
    ["TIX Golden Ticket"]=5, ["Scav King Crown"]=5,
    -- tier 4 — оружие на земле
    ["PKM"]=4, ["SVD"]=4, ["AK"]=4, ["AKMN"]=4,
    ["MP5SD"]=4, ["Saiga"]=4, ["PPSH"]=4,
    -- tier 3 — аптечки на земле
    ["First Aid Kit"]=3, ["Medkit"]=3, ["AA-2"]=3,
    ["Wound Dressing"]=3, ["Bandage"]=3,
}

local function groundPrio(nm)
    if GROUND_PRIO[nm] then return GROUND_PRIO[nm] end
    local lo = nm:lower()
    for k, v in pairs(GROUND_PRIO) do
        if lo:find(k:lower(), 1, true) then return v end
    end
    return 0
end

local MIN_SHOW_PRIO = 2

local function lootColor(p)
    if p>=5 then return Color3.fromRGB(255,55,55)   end
    if p>=4 then return Color3.fromRGB(255,165,0)   end
    if p>=3 then return Color3.fromRGB(240,210,0)   end
    if p>=2 then return Color3.fromRGB(80,210,255)  end
    return               Color3.fromRGB(185,185,185)
end
local function lootPrio(dn)
    if LOOT_PRIO[dn] then return LOOT_PRIO[dn] end
    local lo = dn:lower()
    for k,v in pairs(LOOT_PRIO) do
        if lo:find(k:lower(),1,true) then return v end
    end
    return 0
end

-- [v27] badge text
local TIER_BADGE_TEXT = {[5]="RARE",[4]="MIL",[3]="MED",[2]="COM",[1]="",[0]=""}

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOT ESP  — v27 (ESP v7)
-- Карточка: угловые маркеры · разделитель · badge pill 15px
-- GlowLine: tier>=2 (COM слабый, MED/MIL/RARE яркий)
-- Dot-пульс для tier>=4. Ring2 толщина пульсирует.
-- ═══════════════════════════════════════════════════════════════════════════
local L_ESP            = {}
local OpenedContainers = setmetatable({}, {__mode="k"})

-- ── mkL: ESP v7 ──────────────────────────────────────────────────────────
local function mkL()
    local dot  = dCircleFilled(); dot.NumSides = 28
    local ring  = dCircle(); ring.NumSides=32;  ring.Thickness=1.8
    local ring2 = dCircle(); ring2.NumSides=32; ring2.Thickness=1.1

    -- glowLine — теперь tier>=2
    local gl = dLine(2, Color3.new(1,1,1)); gl.Visible=false

    -- badge pill — фон + текст тира
    local badgeBg  = dSquare(0, true)
    badgeBg.Color  = Color3.fromRGB(0,0,0)
    local badgeTxt = dText(10, 5)   -- GothamBold (font=5)
    badgeTxt.Center= true; badgeTxt.Outline=true
    badgeTxt.OutlineColor=Color3.new(0,0,0)

    -- имя
    local n = dText(13, 3)
    n.Center=true; n.Outline=true; n.OutlineColor=Color3.new(0,0,0)

    -- [v27] разделитель между именем и дистанцией
    local sep = dText(9, 2)
    sep.Text="  --  "; sep.Center=true; sep.Outline=false
    sep.Color=Color3.fromRGB(100,100,100)

    -- дистанция
    local dist = dText(10, 2)
    dist.Center=true; dist.Outline=true; dist.OutlineColor=Color3.new(0,0,0)

    -- [v27] угловые маркеры карточки (8 линий, как corner-box)
    local cc = {}
    for i=1,8 do cc[i] = dLine(1.2, Color3.fromRGB(255,255,255)) end

    return {
        dot=dot, ring=ring, ring2=ring2,
        glowLine=gl,
        badgeBg=badgeBg, badgeTxt=badgeTxt,
        lblName=n, lblSep=sep, lblDist=dist,
        cardCorners=cc,
        conns={}
    }
end

local function purgeL(c)
    local e = L_ESP[c]; if not e then return end
    safeRemove(e.dot); safeRemove(e.ring); safeRemove(e.ring2)
    if e.glowLine  then safeRemove(e.glowLine)  end
    if e.badgeBg   then safeRemove(e.badgeBg)   end
    if e.badgeTxt  then safeRemove(e.badgeTxt)  end
    safeRemove(e.lblName); safeRemove(e.lblSep); safeRemove(e.lblDist)
    if e.cardCorners then
        for i=1,8 do safeRemove(e.cardCorners[i]) end
    end
    for _, cc in ipairs(e.conns) do pcall(function() cc:Disconnect() end) end
    if LootConns[c] then
        for _, cc in ipairs(LootConns[c]) do pcall(function() cc:Disconnect() end) end
        LootConns[c] = nil
    end
    L_ESP[c] = nil
end

local function isContainerOpened(c)
    if OpenedContainers[c] then return true end
    local ok, v = pcall(function() return c:GetAttribute("BeingLooted") end)
    if ok and v == true then return true end
    if c:FindFirstChildOfClass("Highlight") then return true end
    for _, attr in ipairs({"CanSpawnLoot","Opened","IsOpened","IsOpen","Looted","Searched","Used"}) do
        local ok2, v2 = pcall(function() return c:GetAttribute(attr) end)
        if ok2 then
            if attr == "CanSpawnLoot" and v2 == false then return true end
            if attr ~= "CanSpawnLoot" and v2 == true  then return true end
        end
    end
    return false
end

local function hookContainer(c)
    if WatchedContainers[c] then return end
    WatchedContainers[c] = true
    if not LootConns[c] then LootConns[c] = {} end
    pcall(function()
        table.insert(LootConns[c], c.AttributeChanged:Connect(function(attr)
            if attr == "BeingLooted" or attr == "CanSpawnLoot"
            or attr == "Opened" or attr == "IsOpened" or attr == "Looted" then
                if isContainerOpened(c) then
                    OpenedContainers[c]=true; purgeL(c)
                end
            end
        end))
    end)
    pcall(function()
        table.insert(LootConns[c], c.ChildAdded:Connect(function(child)
            if child:IsA("Highlight") then
                OpenedContainers[c]=true; purgeL(c)
            end
        end))
    end)
    local function hookPrompt(prompt)
        if not prompt then return end
        pcall(function()
            table.insert(LootConns[c], prompt.PromptTriggered:Connect(function()
                OpenedContainers[c]=true; purgeL(c)
            end))
            table.insert(LootConns[c], prompt.PromptButtonHoldBegan:Connect(function()
                OpenedContainers[c]=true; purgeL(c)
            end))
        end)
    end
    hookPrompt(c:FindFirstChildWhichIsA("ProximityPrompt", true))
    pcall(function()
        table.insert(LootConns[c], c.DescendantAdded:Connect(function(d)
            if d:IsA("ProximityPrompt") then
                hookPrompt(d)
            elseif d:IsA("Highlight") then
                OpenedContainers[c]=true; purgeL(c)
            end
        end))
    end)
    pcall(function()
        table.insert(LootConns[c], c.DescendantRemoving:Connect(function(d)
            if d:IsA("ProximityPrompt") then
                task.delay(0.1, function()
                    if L_ESP[c] and not c:FindFirstChildWhichIsA("ProximityPrompt", true) then
                        OpenedContainers[c]=true; purgeL(c)
                    end
                end)
            end
        end))
    end)
    local inv = c:FindFirstChild("Inventory")
    if inv then
        local initializing = true
        task.delay(2, function() initializing = false end)
        local function onInvChanged()
            if initializing then return end
            if #inv:GetChildren() == 0 then
                OpenedContainers[c]=true; purgeL(c)
            end
        end
        pcall(function()
            table.insert(LootConns[c], inv.ChildRemoved:Connect(onInvChanged))
        end)
    end
    pcall(function()
        table.insert(LootConns[c], c.AncestryChanged:Connect(function()
            if not c.Parent then task.defer(function() purgeL(c) end) end
        end))
    end)
end

local function isLootContainer(obj)
    if not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end
    if obj:FindFirstChildOfClass("Humanoid") then return false end
    if Players:GetPlayerFromCharacter(obj) then return false end
    if obj:GetAttribute("CanSpawnLoot") ~= nil then return true end
    if obj:FindFirstChild("Inventory") then return true end
    local lo = obj.Name:lower()
    for k in pairs(LOOT_PRIO) do
        if lo == k:lower() or lo:find(k:lower(),1,true) then return true end
    end
    return false
end

local function addL(c)
    if L_ESP[c] then return end
    if OpenedContainers[c] then return end
    if not isLootContainer(c) then return end
    if isContainerOpened(c) then OpenedContainers[c]=true; return end
    local dn = c:GetAttribute("DisplayName")
            or c:GetAttribute("ObjectName")
            or c:GetAttribute("ItemName")
            or c.Name
    if lootPrio(dn) < MIN_SHOW_PRIO then return end
    local e = mkL(); L_ESP[c] = e
    hookContainer(c)
end

local CONTAINER_SCAN_ROOTS = {
    "Containers","Map","World","Level","Props","Loot",
    "Objects","Interactables","Buildings","Lootables","Items","Static",
}
local function scanFolder(folder, depth)
    if not folder or depth > 4 then return end
    for _, c in ipairs(folder:GetChildren()) do
        if OpenedContainers[c] then continue end
        if isLootContainer(c) then
            addL(c)
        elseif c:IsA("Folder") or c:IsA("Model") then
            scanFolder(c, depth+1)
        end
    end
end
local function initialScan()
    local found = false
    for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do
        local folder = Workspace:FindFirstChild(rootName)
        if folder then found=true; scanFolder(folder, 1) end
    end
    if not found then
        for _, child in ipairs(Workspace:GetChildren()) do
            local lo = child.Name:lower()
            if lo ~= "camera" and lo ~= "terrain" and lo ~= "nocollision" then
                if child:IsA("Folder") or child:IsA("Model") then
                    scanFolder(child, 1)
                end
            end
        end
    end
end
initialScan()

for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do
    local folder = Workspace:FindFirstChild(rootName)
    if folder then
        table.insert(CONN, folder.DescendantAdded:Connect(function(d)
            if d:IsA("Model") then
                task.wait(0.25); if d and d.Parent then addL(d) end
            end
        end))
    end
end
table.insert(CONN, Workspace.ChildAdded:Connect(function(child)
    for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do
        if child.Name == rootName then
            task.wait(0.5)
            scanFolder(child, 1)
            child.DescendantAdded:Connect(function(d)
                if d:IsA("Model") then
                    task.wait(0.25); if d and d.Parent then addL(d) end
                end
            end)
            break
        end
    end
end))

task.spawn(function()
    while task.wait(10) do
        for c in pairs(WatchedContainers) do
            if not c.Parent then
                WatchedContainers[c] = nil
                LootConns[c] = nil
            end
        end
    end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- GROUND LOOT ESP  — v27
-- Сканирует BasePart/Model по имени из GROUND_PRIO.
-- Отдельный ESP слой: dot + ring + badge + имя.
-- Не перекрывается с L_ESP — разные объекты.
-- ═══════════════════════════════════════════════════════════════════════════
local G_ESP = {}

local function mkG()
    local dot = dCircleFilled(); dot.NumSides=20
    local ring = dCircle(); ring.NumSides=28; ring.Thickness=1.4
    local lbl  = dText(11, 3); lbl.Center=true; lbl.Outline=true
                 lbl.OutlineColor=Color3.new(0,0,0)
    local badge = dText(10, 5); badge.Center=true; badge.Outline=true
                  badge.OutlineColor=Color3.new(0,0,0)
    return {dot=dot, ring=ring, lbl=lbl, badge=badge, conn=nil}
end

local function purgeG(obj)
    local e = G_ESP[obj]; if not e then return end
    safeRemove(e.dot); safeRemove(e.ring)
    safeRemove(e.lbl); safeRemove(e.badge)
    if e.conn then pcall(function() e.conn:Disconnect() end) end
    G_ESP[obj] = nil
end

local GROUND_IGNORE = {
    "Baseplate","Terrain","HumanoidRootPart","Head","Torso",
    "UpperTorso","LowerTorso","Handle","Part","Union",
    "MeshPart","SpecialMesh",
}
local GROUND_IGNORE_SET = {}
for _, v in ipairs(GROUND_IGNORE) do GROUND_IGNORE_SET[v]=true end

local function isGroundLoot(obj)
    if G_ESP[obj] or L_ESP[obj] or OpenedContainers[obj] then return false end
    if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end
    if GROUND_IGNORE_SET[obj.Name] then return false end
    if obj:FindFirstChildOfClass("Humanoid") then return false end
    if Players:GetPlayerFromCharacter(obj) then return false end
    local nm = obj:GetAttribute("DisplayName") or obj.Name
    return groundPrio(nm) >= 3
end

local function addG(obj)
    if not isGroundLoot(obj) then return end
    local e = mkG()
    e.conn = obj.AncestryChanged:Connect(function()
        if not obj.Parent then purgeG(obj) end
    end)
    G_ESP[obj] = e
end

-- начальный скан ground-объектов
task.spawn(function()
    task.wait(2) -- ждём загрузки карты
    for _, d in ipairs(Workspace:GetDescendants()) do
        addG(d)
    end
end)
table.insert(CONN, Workspace.DescendantAdded:Connect(function(d)
    task.wait(0.3)
    if d and d.Parent then addG(d) end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- AIM BUTTON
-- ═══════════════════════════════════════════════════════════════════════════
local Gui = Instance.new("ScreenGui")
Gui.Name="PD_V27"; Gui.ResetOnSpawn=false; Gui.IgnoreGuiInset=true
pcall(function() Gui.Parent=CoreGui end)
table.insert(GUI_OBJ, Gui)

local AimBtn = Instance.new("TextButton")
AimBtn.Size=UDim2.new(0,64,0,64)
AimBtn.Position=UDim2.new(1,-90,0.5,0)
AimBtn.BackgroundColor3=Color3.fromRGB(12,12,18)
AimBtn.TextColor3=Color3.fromRGB(0,200,255)
AimBtn.Font=Enum.Font.GothamBold; AimBtn.Text="AIM"; AimBtn.TextSize=14
AimBtn.BorderSizePixel=0; AimBtn.Parent=Gui
do
    local u=Instance.new("UICorner"); u.CornerRadius=UDim.new(1,0); u.Parent=AimBtn
    local s=Instance.new("UIStroke"); s.Color=Color3.fromRGB(0,200,255)
    s.Thickness=1.6; s.Transparency=0.25; s.Parent=AimBtn
    local g=Instance.new("UIGradient")
    g.Color=ColorSequence.new{
        ColorSequenceKeypoint.new(0, Color3.fromRGB(0,170,220)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(0,80,140)),
    }
    g.Rotation=90; g.Parent=AimBtn
end
do
    local drag,dragStart,startPos
    local function setActive(on)
        CFG._aimHolding=on
        AimBtn.BackgroundColor3 = on and Color3.fromRGB(0,200,255) or Color3.fromRGB(12,12,18)
        AimBtn.TextColor3       = on and Color3.fromRGB(12,12,18)  or Color3.fromRGB(0,200,255)
    end
    AimBtn.InputBegan:Connect(function(inp)
        local t=inp.UserInputType
        if t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseButton1 then
            drag=true; dragStart=inp.Position; startPos=AimBtn.Position; setActive(true)
        end
    end)
    AimBtn.InputChanged:Connect(function(inp)
        local t=inp.UserInputType
        if drag and (t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseMovement) then
            local d=inp.Position-dragStart
            AimBtn.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,
                startPos.Y.Scale,startPos.Y.Offset+d.Y)
        end
    end)
    AimBtn.InputEnded:Connect(function(inp)
        local t=inp.UserInputType
        if t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseButton1 then
            drag=false; setActive(false)
        end
    end)
end

-- ── FOV Circle ───────────────────────────────────────────────────────────
local fovCircle = dCircle()
fovCircle.Color=Color3.fromRGB(0,200,255); fovCircle.NumSides=48; fovCircle.Thickness=1.2

-- ═══════════════════════════════════════════════════════════════════════════
-- RENDER LOOP
-- ═══════════════════════════════════════════════════════════════════════════
local MINE_PHASE = 0
local BOSS_PHASE = 0
local LOOT_PHASE = 0

local function hideAll()
    for _, o  in pairs(P_ESP) do hideAllP(o)    end
    for _, b  in pairs(B_ESP) do hideAllB(b.obj) end
    for _, e  in pairs(L_ESP) do hideAllL(e)    end
    for _, e  in pairs(M_ESP) do hideAllM(e)    end
    for _, e  in pairs(G_ESP) do hideAllG(e)    end
    fovCircle.Visible=false
end

-- ── Вспомогательная функция угловых маркеров карточки ───────────────────
-- Рисует 4 угла вокруг прямоугольника (cx-hw .. cx+hw, ty .. ty+h)
local CARD_CORNER_FRAC = 0.28
local function drawCardCorners(cc, cx, ty, bw, bh, col, trans, show)
    if not show or not cc then
        if cc then for i=1,8 do if cc[i] then cc[i].Visible=false end end end
        return
    end
    local lx = math.max(bw * CARD_CORNER_FRAC, 5)
    local ly = math.max(bh * CARD_CORNER_FRAC, 4)
    local x1 = cx - bw*0.5
    local x2 = cx + bw*0.5
    local y1 = ty
    local y2 = ty + bh
    local function set(i,fx,fy,tx,ty2)
        local l=cc[i]
        if l then
            l.From=Vector2.new(fx,fy); l.To=Vector2.new(tx,ty2)
            l.Color=col; l.Transparency=trans; l.Visible=true
        end
    end
    set(1,x1,y1,x1+lx,y1); set(2,x1,y1,x1,y1+ly)
    set(3,x2,y1,x2-lx,y1); set(4,x2,y1,x2,y1+ly)
    set(5,x1,y2,x1+lx,y2); set(6,x1,y2,x1,y2-ly)
    set(7,x2,y2,x2-lx,y2); set(8,x2,y2,x2,y2-ly)
end

table.insert(CONN, RunService.RenderStepped:Connect(function(dt)
    local vp     = Camera.ViewportSize
    local center = vp * 0.5

    if checkStaff() then hideAll(); return end
    local rp = myRoot(); if not rp then hideAll(); return end

    _pHue = (_pHue + dt * CFG.P_RgbSpeed) % 1
    _bHue = (_bHue + dt * CFG.B_RgbSpeed) % 1
    pRGB  = Color3.fromHSV(_pHue, 1, 1)
    bRGB  = Color3.fromHSV(_bHue, 1, 1)

    MINE_PHASE = MINE_PHASE + dt * 3
    BOSS_PHASE = BOSS_PHASE + dt * 2.5
    LOOT_PHASE = LOOT_PHASE + dt * 2.0

    local bossPulse = math.abs(math.sin(BOSS_PHASE))
    local lootPulse = math.abs(math.sin(LOOT_PHASE))
    -- [v27] отдельный быстрый пульс для dot и ring2 thickness
    local dotPulse   = math.sin(LOOT_PHASE * 1.6) * 0.5 + 0.5  -- 0..1
    local ring2Thick = 0.9 + lootPulse * 1.1  -- 0.9..2.0

    local now  = tick()
    local aimTarget, aimWorldPos, bestPx = nil, nil, CFG.AimFOV + 1

    -- ══ PLAYERS ══════════════════════════════════════════════════════════
    for p, o in pairs(P_ESP) do
        local drawn = false
        repeat
            if not p.Parent or p==LP or not CFG.PlayerESP then break end
            local char  = p.Character; if not char then break end
            local hum   = char:FindFirstChildOfClass("Humanoid")
            local rootP = char:FindFirstChild("HumanoidRootPart")
            if not hum or not rootP or not rootP.Parent then break end
            if hum.Health<=0 then break end
            local d = (rootP.Position - rp.Position).Magnitude
            if d > CFG.P_RenderDist then break end
            local bp, bs = getBBox(char); if not bp then break end
            if Camera:WorldToViewportPoint(rootP.Position).Z <= 0 then break end

            local boxCol = pCol("P_RGB_Box", CFG.P_BoxColor)
            if CFG.P_TeamColor and not CFG.P_RGB_Box then
                pcall(function() local tc=p.TeamColor; if tc then boxCol=tc.Color end end)
            end

            if CFG.Aim and CFG.AimPlayers and CFG._aimHolding then
                local ap  = FindPartDeep(char, CFG.AimPart) or rootP
                local ap3 = Camera:WorldToViewportPoint(ap.Position)
                if ap3.Z > 0 then
                    local sd=(Vector2.new(ap3.X,ap3.Y)-center).Magnitude
                    if sd < bestPx then bestPx=sd; aimTarget=ap; aimWorldPos=ap.Position end
                end
            end

            o.fill.Visible = CFG.P_Fill
            if CFG.P_Fill then
                o.fill.Position=bp; o.fill.Size=bs
                o.fill.Color=pCol("P_RGB_Fill", CFG.P_FillColor)
                o.fill.Transparency=0.84
            end
            drawCornerBox(o.corners, bp, bs, boxCol, CFG.P_CornerBox)
            local ratio = math.clamp(hum.Health/hum.MaxHealth, 0, 1)
            drawHpBar(o.hpBg, o.hpFill, bp.X + bs.X + 3, bp.Y, bs.Y, ratio, CFG.P_Health)
            o.name.Visible = CFG.P_Name
            if CFG.P_Name then
                o.name.Text     = p.DisplayName
                o.name.Color    = pCol("P_RGB_Name", CFG.P_NameColor)
                o.name.Size     = 14
                o.name.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-24)
            end
            o.dist.Visible = CFG.P_Dist
            if CFG.P_Dist then
                local wep = char:FindFirstChildOfClass("Tool")
                local dtxt = (CFG.P_Weapon and wep)
                    and ("[" .. wep.Name .. "]  " .. math.floor(d) .. "m")
                    or  (math.floor(d) .. "m")
                o.dist.Text     = dtxt
                o.dist.Color    = pCol("P_RGB_Dist", CFG.P_DistColor)
                o.dist.Size     = 11
                o.dist.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-11)
            end
            o.tracer.Visible = CFG.P_Tracer
            if CFG.P_Tracer then
                o.tracer.From  = Vector2.new(center.X, vp.Y)
                o.tracer.To    = Vector2.new(bp.X+bs.X*0.5, bp.Y+bs.Y)
                o.tracer.Color = pCol("P_RGB_Tracer", CFG.P_TracerColor)
                o.tracer.Thickness = 1
            end
            local bones = char:FindFirstChild("LowerTorso") and R15 or R6
            for i = 1, SKEL_N do
                local line = o.skel[i]
                if CFG.P_Skeleton and bones[i] then
                    local pa = FindPartDeep(char, bones[i][1])
                    local pb = FindPartDeep(char, bones[i][2])
                    if pa and pb then
                        local sa,va = w2s(pa.Position)
                        local sb,vb = w2s(pb.Position)
                        if va and vb then
                            line.Visible=true; line.From=sa; line.To=sb
                            line.Color = CFG.P_RGB_Skel and pRGB or CFG.P_SkelColor
                            line.Thickness=1.4
                        else line.Visible=false end
                    else line.Visible=false end
                else line.Visible=false end
            end
            drawn = true
        until true
        if not drawn then hideAllP(o) end
    end

    -- ══ BOTS ═════════════════════════════════════════════════════════════
    for m, b in pairs(B_ESP) do
        local o, data = b.obj, b.data
        local drawn = false
        repeat
            if not m.Parent or not CFG.BotESP then break end
            local hum   = m:FindFirstChildOfClass("Humanoid")
            local rootP = m:FindFirstChild("HumanoidRootPart")
            if not hum or not rootP or not rootP.Parent then break end
            if hum.Health<=0 then break end
            local d = (rootP.Position - rp.Position).Magnitude
            if d > CFG.B_RenderDist then break end
            local bp, bs = getBBox(m); if not bp then break end
            if Camera:WorldToViewportPoint(rootP.Position).Z <= 0 then break end

            if CFG.Aim and CFG.AimBots and CFG._aimHolding then
                local ap  = FindPartDeep(m, CFG.AimPart) or rootP
                local ap3 = Camera:WorldToViewportPoint(ap.Position)
                if ap3.Z > 0 then
                    local sd=(Vector2.new(ap3.X,ap3.Y)-center).Magnitude
                    if sd < bestPx then bestPx=sd; aimTarget=ap; aimWorldPos=ap.Position end
                end
            end

            local boxCol
            if CFG.B_RGB_Box then
                boxCol = bRGB
            elseif data.tier == 4 then
                local pulse = bossPulse
                local r = data.color.R + (1 - data.color.R) * pulse * 0.6
                local g = data.color.G + (1 - data.color.G) * pulse * 0.6
                local bv= data.color.B + (1 - data.color.B) * pulse * 0.6
                boxCol = Color3.new(r, g, bv)
            else
                boxCol = data.color
            end

            o.fill.Visible = CFG.B_Fill
            if CFG.B_Fill then
                o.fill.Position=bp; o.fill.Size=bs
                o.fill.Color = CFG.B_RGB_Fill and bRGB or data.color
                o.fill.Transparency = data.tier==4 and 0.72 or 0.88
            end

            drawCornerBox(o.corners, bp, bs, boxCol, CFG.B_CornerBox)
            local ratio = math.clamp(hum.Health/hum.MaxHealth, 0, 1)
            drawHpBar(o.hpBg, o.hpFill, bp.X + bs.X + 3, bp.Y, bs.Y, ratio, CFG.B_Health)

            o.name.Visible = CFG.B_Name
            if CFG.B_Name then
                local icon = TIER_ICON[data.tier] or ""
                o.name.Text     = getNPCName(m) .. icon
                local nameCol
                if data.tier >= 3 then nameCol = boxCol
                else nameCol = bCol("B_RGB_Name", data.color) end
                o.name.Color    = nameCol
                o.name.Size     = data.tier==4 and 14 or 13
                o.name.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-22)
            end

            o.info.Visible = CFG.B_Dist
            if CFG.B_Dist then
                o.info.Text  = math.floor(d) .. "m"
                local distCol = data.tier >= 3
                    and Color3.fromRGB(255,230,100)
                    or bCol("B_RGB_Dist", CFG.B_DistColor)
                o.info.Color    = distCol
                o.info.Size     = 10
                o.info.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-10)
            end

            o.tracer.Visible = CFG.B_Tracer
            if CFG.B_Tracer then
                local rsp, _ = w2s(rootP.Position)
                o.tracer.From      = Vector2.new(center.X, vp.Y)
                o.tracer.To        = rsp
                o.tracer.Color     = bCol("B_RGB_Tracer", boxCol)
                o.tracer.Thickness = data.tier==4 and 1.4 or 1
            end

            if CFG.B_Skeleton and o.skel then
                local bones = m:FindFirstChild("LowerTorso") and R15 or R6
                local skelCol = data.tier==4 and boxCol or data.color
                for i = 1, SKEL_N do
                    local line = o.skel[i]
                    if bones[i] then
                        local pa = FindPartDeep(m, bones[i][1])
                        local pb = FindPartDeep(m, bones[i][2])
                        if pa and pb then
                            local sa,va = w2s(pa.Position)
                            local sb,vb = w2s(pb.Position)
                            if va and vb then
                                line.Visible=true; line.From=sa; line.To=sb
                                line.Color=skelCol; line.Thickness=1.1
                            else line.Visible=false end
                        else line.Visible=false end
                    else line.Visible=false end
                end
            else
                if o.skel then
                    for i=1,SKEL_N do if o.skel[i] then o.skel[i].Visible=false end end
                end
            end

            drawn = true
        until true
        if not drawn then hideAllB(o) end
    end

    -- ══ MINES ════════════════════════════════════════════════════════════
    if CFG.MineESP then
        local pulse = math.abs(math.sin(MINE_PHASE))
        for obj, e in pairs(M_ESP) do
            local drawn = false
            repeat
                if not obj.Parent then break end
                local pos
                if obj:IsA("BasePart") then pos=obj.Position
                elseif obj:IsA("Model") then
                    local pp=obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart")
                    if not pp then break end; pos=pp.Position
                else break end
                local md=(pos-rp.Position).Magnitude
                if md > CFG.M_RenderDist then break end
                local sp, onScr = w2s(pos); if not onScr then break end
                local bright = 100+math.floor(pulse*155)
                local mCol   = Color3.fromRGB(255,bright,bright)
                local radius = 10+pulse*5
                e.circle.Visible=true; e.circle.Position=sp; e.circle.Radius=radius
                e.circle.Color=mCol; e.circle.Thickness=1+pulse*1.5
                local cr=9
                e.cross1.Visible=true
                e.cross1.From=sp+Vector2.new(-cr,-cr); e.cross1.To=sp+Vector2.new(cr,cr)
                e.cross1.Color=Color3.fromRGB(255,60,60)
                e.cross2.Visible=true
                e.cross2.From=sp+Vector2.new(cr,-cr);  e.cross2.To=sp+Vector2.new(-cr,cr)
                e.cross2.Color=Color3.fromRGB(255,60,60)
                e.lbl.Visible=true
                e.lbl.Text="MINE  "..math.floor(md).."m"
                e.lbl.Position=sp+Vector2.new(0,radius+10); e.lbl.Color=mCol
                drawn=true
            until true
            if not drawn then hideAllM(e) end
        end
    else
        for _, e in pairs(M_ESP) do hideAllM(e) end
    end

    -- ══ LOOT v27 (ESP v7) ════════════════════════════════════════════════
    --
    -- Карточка лута:
    --
    --   [badge pill]           ← 15px, GothamBold, цвет тира
    --   Имя предмета           ← 13px, цвет тира
    --    --                    ← 9px, серый разделитель
    --   XXXm                   ← 10px, цвет тира
    --
    -- По бокам — 4 угловых маркера (8 линий, как corner-box).
    -- Dot пульсирует по радиусу для tier>=4.
    -- Ring2 толщина пульсирует 0.9..2.0.
    -- GlowLine: tier>=2 (COM — слабый glow 0.9+ trans).
    --
    if CFG.LootESP then
        for c, e in pairs(L_ESP) do
            local drawn = false
            repeat
                if not c.Parent then break end
                local pp = c.PrimaryPart or c:FindFirstChildOfClass("BasePart")
                if not pp then break end
                local ld = (pp.Position - rp.Position).Magnitude
                if ld > CFG.L_RenderDist then break end
                local sp, onScr = w2s(pp.Position + Vector3.new(0, 1.2, 0))
                if not onScr then break end

                local dn = c:GetAttribute("DisplayName")
                       or c:GetAttribute("ObjectName")
                       or c:GetAttribute("ItemName")
                       or c.Name

                local prio  = lootPrio(dn)
                if prio < MIN_SHOW_PRIO then break end

                local col      = lootColor(prio)
                local badgeLbl = TIER_BADGE_TEXT[prio] or ""

                -- яркость
                local normD = math.clamp(ld / CFG.L_RenderDist, 0, 1)
                local trans = CFG.L_MinBright * (normD ^ 0.55)

                -- [v27] dot радиус + пульс для tier>=4
                local dotRBase = prio >= 5 and 9
                              or prio >= 4 and 7
                              or prio >= 3 and 6
                              or 5
                local dotR = dotRBase + (prio >= 4 and dotPulse * 1.5 or 0)

                -- ── Dot ─────────────────────────────────────────────────
                e.dot.Visible      = true
                e.dot.Position     = sp
                e.dot.Radius       = dotR
                e.dot.Color        = col
                e.dot.Transparency = trans

                -- ── Ring1 ────────────────────────────────────────────────
                e.ring.Visible      = true
                e.ring.Position     = sp
                e.ring.Radius       = dotR + 4.5
                e.ring.Color        = col
                e.ring.Transparency = math.min(0.90, trans + 0.44)
                e.ring.Thickness    = 1.8

                -- ── Ring2: пульс RARE/MIL, [v27] толщина пульсирует ──────
                if prio >= 4 then
                    local r2Rad   = dotR + 10 + lootPulse * 5
                    local r2Trans = math.min(0.94, trans + 0.52 + lootPulse * 0.22)
                    e.ring2.Visible      = true
                    e.ring2.Position     = sp
                    e.ring2.Radius       = r2Rad
                    e.ring2.Color        = col
                    e.ring2.Transparency = r2Trans
                    e.ring2.Thickness    = ring2Thick  -- [v27] пульс 0.9..2.0
                else
                    e.ring2.Visible = false
                end

                -- ── GlowLine: [v27] tier>=2 ──────────────────────────────
                if prio >= 2 and e.glowLine then
                    local glW     = dotR * 2.4
                    -- COM слабее: добавляем +0.25 к trans
                    local glBase  = prio >= 3 and 0.72 or 0.88
                    local glTrans = math.min(0.97, trans + glBase)
                    e.glowLine.Visible    = true
                    e.glowLine.From       = Vector2.new(sp.X - glW, sp.Y + dotR + 1)
                    e.glowLine.To         = Vector2.new(sp.X + glW, sp.Y + dotR + 1)
                    e.glowLine.Color      = col
                    e.glowLine.Thickness  = prio >= 3 and 1.5 or 1.0
                    e.glowLine.Transparency = glTrans
                elseif e.glowLine then
                    e.glowLine.Visible = false
                end

                -- ── Badge-pill [v27] 15px, font GothamBold ───────────────
                local BADGE_H   = 15
                local BADGE_PAD = 5
                local badgeY    = sp.Y - dotR - BADGE_H - 5
                if badgeLbl ~= "" and e.badgeBg and e.badgeTxt then
                    local badgeW = #badgeLbl * 6.5 + BADGE_PAD * 2
                    e.badgeBg.Visible      = true
                    e.badgeBg.Position     = Vector2.new(sp.X - badgeW*0.5, badgeY)
                    e.badgeBg.Size         = Vector2.new(badgeW, BADGE_H)
                    e.badgeBg.Color        = col
                    e.badgeBg.Transparency = math.min(0.70, trans + 0.50)
                    e.badgeBg.Filled       = true

                    e.badgeTxt.Visible      = true
                    e.badgeTxt.Text         = badgeLbl
                    e.badgeTxt.Color        = Color3.fromRGB(255,255,255)
                    e.badgeTxt.Size         = 10
                    e.badgeTxt.Position     = Vector2.new(sp.X, badgeY + 1.5)
                    e.badgeTxt.Transparency = trans
                else
                    if e.badgeBg  then e.badgeBg.Visible=false  end
                    if e.badgeTxt then e.badgeTxt.Visible=false  end
                end

                -- ── Имя + разделитель + дистанция ───────────────────────
                local nameTxt = dn
                if #nameTxt > 22 then nameTxt = nameTxt:sub(1, 20) .. ".." end

                local LINE_H  = 14
                local textY   = sp.Y + dotR + 7

                e.lblName.Visible      = true
                e.lblName.Text         = nameTxt
                e.lblName.Color        = col
                e.lblName.Size         = 13
                e.lblName.Position     = Vector2.new(sp.X, textY)
                e.lblName.Center       = true
                e.lblName.Transparency = trans

                -- [v27] разделитель
                e.lblSep.Visible       = true
                e.lblSep.Text          = "  --  "
                e.lblSep.Color         = Color3.fromRGB(90,90,90)
                e.lblSep.Size          = 8
                e.lblSep.Position      = Vector2.new(sp.X, textY + LINE_H)
                e.lblSep.Transparency  = math.min(0.6, trans + 0.3)

                e.lblDist.Visible      = true
                e.lblDist.Text         = math.floor(ld) .. " m"
                e.lblDist.Color        = col
                e.lblDist.Size         = 10
                e.lblDist.Position     = Vector2.new(sp.X, textY + LINE_H + 10)
                e.lblDist.Center       = true
                e.lblDist.Transparency = math.min(0.5, trans + 0.25)

                -- ── Угловые маркеры карточки [v27] ──────────────────────
                -- Охватывают блок: (textY - 2) .. (textY + LINE_H + 10 + 10)
                local cardW = math.clamp(#nameTxt * 6.5 + 14, 56, 180)
                local cardH = LINE_H + 10 + 12  -- имя + sep + dist + padding
                local cardTrans = math.min(0.75, trans + 0.45)
                drawCardCorners(e.cardCorners, sp.X, textY - 2, cardW, cardH, col, cardTrans, true)

                drawn = true
            until true
            if not drawn then hideAllL(e) end
        end
    else
        for _, e in pairs(L_ESP) do hideAllL(e) end
    end

    -- ══ GROUND LOOT v27 ══════════════════════════════════════════════════
    -- Компактно: dot + ring + badge + имя.
    -- Нет угловых маркеров — наземный лут мельче.
    if CFG.GroundESP then
        for obj, e in pairs(G_ESP) do
            local drawn = false
            repeat
                if not obj.Parent then break end
                local pos
                if obj:IsA("BasePart") then
                    pos = obj.Position
                elseif obj:IsA("Model") then
                    local pp = obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart")
                    if not pp then break end
                    pos = pp.Position
                else break end
                local gd = (pos - rp.Position).Magnitude
                if gd > CFG.G_RenderDist then break end
                local sp, onScr = w2s(pos + Vector3.new(0, 0.5, 0))
                if not onScr then break end

                local nm = obj:GetAttribute("DisplayName") or obj.Name
                local prio = groundPrio(nm)
                if prio < 3 then break end

                local col = lootColor(prio)
                local normD = math.clamp(gd / CFG.G_RenderDist, 0, 1)
                local trans = 0.1 * (normD ^ 0.5)

                local dotR = prio >= 5 and (5 + dotPulse * 1.2) or 4

                e.dot.Visible      = true
                e.dot.Position     = sp
                e.dot.Radius       = dotR
                e.dot.Color        = col
                e.dot.Transparency = trans

                e.ring.Visible      = true
                e.ring.Position     = sp
                e.ring.Radius       = dotR + 3.5
                e.ring.Color        = col
                e.ring.Transparency = math.min(0.88, trans + 0.5)
                e.ring.Thickness    = 1.3

                -- badge — одна строка: "RARE · имя · Xm"
                local shortName = nm
                if #shortName > 16 then shortName = shortName:sub(1,14)..".." end
                local distTxt = math.floor(gd) .. "m"
                local badgeTxt = TIER_BADGE_TEXT[prio] or ""

                e.badge.Visible      = true
                e.badge.Text         = badgeTxt ~= "" and (badgeTxt .. " " .. shortName) or shortName
                e.badge.Color        = col
                e.badge.Size         = 10
                e.badge.Position     = Vector2.new(sp.X, sp.Y - dotR - 13)
                e.badge.Transparency = trans

                e.lbl.Visible        = true
                e.lbl.Text           = distTxt
                e.lbl.Color          = Color3.fromRGB(200,200,200)
                e.lbl.Size           = 9
                e.lbl.Position       = Vector2.new(sp.X, sp.Y + dotR + 4)
                e.lbl.Transparency   = math.min(0.5, trans + 0.2)

                drawn = true
            until true
            if not drawn then hideAllG(e) end
        end
    else
        for _, e in pairs(G_ESP) do hideAllG(e) end
    end

    -- ══ AIM ══════════════════════════════════════════════════════════════
    if CFG.Aim and CFG._aimHolding then
        if not aimTarget and CFG._aimStickyObj then
            local sObj = CFG._aimStickyObj
            local sOk = sObj.Parent
                and (now - CFG._aimStickyT) < CFG.AimStickyTime
            if sOk then
                local ap3 = Camera:WorldToViewportPoint(sObj.Position)
                if ap3.Z>0 then
                    local sd=(Vector2.new(ap3.X,ap3.Y)-center).Magnitude
                    local camPos2 = Camera.CFrame.Position
                    local toTgt2  = (sObj.Position-camPos2).Unit
                    local dot2    = Camera.CFrame.LookVector:Dot(toTgt2)
                    local ang2    = math.deg(math.acos(math.clamp(dot2,-1,1)))
                    if sd < CFG.AimFOV*1.4 and ang2 <= CFG.AimMaxAngle*1.5 then
                        aimTarget=sObj; aimWorldPos=sObj.Position
                    else
                        CFG._aimStickyObj=nil
                    end
                end
            else
                CFG._aimStickyObj=nil
            end
        end

        if aimTarget and aimWorldPos then
            CFG._aimStickyObj=aimTarget; CFG._aimStickyT=now
            local camPos = Camera.CFrame.Position
            local toTgt  = (aimWorldPos-camPos).Unit
            local dotVal = Camera.CFrame.LookVector:Dot(toTgt)
            local angDeg = math.deg(math.acos(math.clamp(dotVal,-1,1)))

            if angDeg <= CFG.AimMaxAngle then
                if (now - CFG._aimLastUpdate) >= CFG.AimMinDt then
                    CFG._aimLastUpdate = now
                    if CFG._aimPrevPos then
                        local el = now - CFG._aimPrevTime
                        if el>0 and el<0.5 then
                            CFG._aimVel=CFG._aimVel:Lerp((aimWorldPos-CFG._aimPrevPos)/el, 0.3)
                        end
                    end
                    CFG._aimPrevPos=aimWorldPos; CFG._aimPrevTime=now
                    local tPos = aimWorldPos + CFG._aimVel*CFG.AimPrediction
                    if CFG.AimHumanize>0 then
                        tPos=tPos+Vector3.new(
                            (math.random()-0.5)*CFG.AimHumanize,
                            (math.random()-0.5)*CFG.AimHumanize, 0)*2
                    end
                    local look  = CFrame.lookAt(camPos, tPos)
                    local alpha = math.clamp(CFG.AimSmooth*dt*60, 0.02, 0.45)
                    pcall(function() Camera.CFrame=Camera.CFrame:Lerp(look,alpha) end)
                end
            end
        else
            CFG._aimVel = CFG._aimVel * 0.85
        end
    else
        CFG._aimVel=Vector3.new(0,0,0); CFG._aimPrevPos=nil; CFG._aimStickyObj=nil
        CFG._aimLastUpdate=0
    end

    fovCircle.Visible = CFG.Aim and CFG._aimHolding
    if fovCircle.Visible then
        fovCircle.Position=center; fovCircle.Radius=CFG.AimFOV
    end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- RAYFIELD UI
-- ═══════════════════════════════════════════════════════════════════════════
local ok, Rayfield = pcall(function()
    return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)
if not ok or not Rayfield then
    warn("[PD v27] Rayfield unavailable"); Rayfield=nil
end
_G.PD_Rayfield23 = Rayfield
_G.PD_Rayfield   = _G.PD_Rayfield23

if Rayfield then
    local function hookRayfieldGui(g)
        table.insert(CONN, g:GetPropertyChangedSignal("Enabled"):Connect(function()
            if not g.Enabled then hideAll() end
        end))
    end
    local function scanRF(parent)
        for _,v in ipairs(parent:GetChildren()) do
            if v.Name:lower():find("rayfield",1,true) then hookRayfieldGui(v); return true end
        end; return false
    end
    if not scanRF(CoreGui) and not scanRF(LP.PlayerGui) then
        local c1,c2
        c1=CoreGui.ChildAdded:Connect(function(v)
            if v.Name:lower():find("rayfield",1,true) then
                hookRayfieldGui(v); c1:Disconnect(); if c2 then c2:Disconnect() end end
        end)
        c2=LP.PlayerGui.ChildAdded:Connect(function(v)
            if v.Name:lower():find("rayfield",1,true) then
                hookRayfieldGui(v); c2:Disconnect(); if c1 then c1:Disconnect() end end
        end)
        table.insert(CONN,c1); table.insert(CONN,c2)
    end

    local W=Rayfield:CreateWindow({
        Name="Project Delta v27", LoadingTitle="olliE's bench",
        LoadingSubtitle="Loot v7 · Ground Loot · NPC DB+ · v27",
        ConfigurationSaving={Enabled=true,FolderName="PD_V27",FileName="cfg"},
        Discord={Enabled=false}, KeySystem=false,
    })

    local CT  = W:CreateTab("Combat",  4483362458)
    local ET  = W:CreateTab("ESP",     4483362458)
    local RGB = W:CreateTab("RGB",     4483362458)
    local VT  = W:CreateTab("Visuals", 4483362458)
    local ST  = W:CreateTab("Safety",  4483362458)

    -- ── Combat ──────────────────────────────────────────────────────────
    CT:CreateSection("Aimbot")
    CT:CreateToggle({Name="Enable Aim",     CurrentValue=false, Flag="Aim_On",     Callback=function(v) CFG.Aim=v end})
    CT:CreateSlider({Name="Smoothness",     Range={0.02,0.30},  Increment=0.01,    CurrentValue=0.12, Flag="Aim_Smooth",  Callback=function(v) CFG.AimSmooth=v end})
    CT:CreateSlider({Name="FOV Radius",     Range={30,300},     Increment=5,       CurrentValue=160,  Flag="Aim_FOV",     Callback=function(v) CFG.AimFOV=v end})
    CT:CreateSlider({Name="Max Angle",      Range={1,30},       Increment=1,       CurrentValue=8,    Flag="Aim_Angle",   Callback=function(v) CFG.AimMaxAngle=v end})
    CT:CreateDropdown({Name="Target Part",  Options={"Head","UpperTorso","HumanoidRootPart"}, CurrentOption={"Head"}, Flag="Aim_Part",
        Callback=function(opt) CFG.AimPart=type(opt)=="table" and opt[1] or opt end})
    CT:CreateSlider({Name="Humanization",   Range={0,1},        Increment=0.05,    CurrentValue=0.35, Flag="Aim_Human",   Callback=function(v) CFG.AimHumanize=v end})
    CT:CreateSlider({Name="Prediction",     Range={0,0.15},     Increment=0.005,   CurrentValue=0.045,Flag="Aim_Pred",    Callback=function(v) CFG.AimPrediction=v end})
    CT:CreateSlider({Name="Sticky Time",    Range={0,0.5},      Increment=0.05,    CurrentValue=0.15, Flag="Aim_Sticky",  Callback=function(v) CFG.AimStickyTime=v end})
    CT:CreateToggle({Name="Aim Bots",       CurrentValue=true,  Flag="Aim_Bots",   Callback=function(v) CFG.AimBots=v end})
    CT:CreateToggle({Name="Aim Players",    CurrentValue=false, Flag="Aim_Players",Callback=function(v) CFG.AimPlayers=v end})
    CT:CreateSection("Gun Mods (UAC-safe)")
    CT:CreateToggle({Name="No Recoil",      CurrentValue=false, Flag="G_Recoil",   Callback=function(v) CFG.NoRecoil=v end})
    CT:CreateToggle({Name="No Spread",      CurrentValue=false, Flag="G_Spread",   Callback=function(v) CFG.NoSpread=v end})
    CT:CreateToggle({Name="Instant Reload", CurrentValue=false, Flag="G_Reload",   Callback=function(v) CFG.InstantReload=v end})

    -- ── ESP ──────────────────────────────────────────────────────────────
    ET:CreateSection("Players")
    ET:CreateToggle({Name="Player ESP",     CurrentValue=true,  Flag="P_ESP",    Callback=function(v) CFG.PlayerESP=v end})
    ET:CreateToggle({Name="Corner Box",     CurrentValue=true,  Flag="P_CBox",   Callback=function(v) CFG.P_CornerBox=v end})
    ET:CreateToggle({Name="Fill",           CurrentValue=true,  Flag="P_Fill",   Callback=function(v) CFG.P_Fill=v end})
    ET:CreateToggle({Name="Name",           CurrentValue=true,  Flag="P_Name",   Callback=function(v) CFG.P_Name=v end})
    ET:CreateToggle({Name="Distance",       CurrentValue=true,  Flag="P_Dist",   Callback=function(v) CFG.P_Dist=v end})
    ET:CreateToggle({Name="Health Bar",     CurrentValue=true,  Flag="P_HP",     Callback=function(v) CFG.P_Health=v end})
    ET:CreateToggle({Name="Skeleton",       CurrentValue=true,  Flag="P_Skel",   Callback=function(v) CFG.P_Skeleton=v end})
    ET:CreateToggle({Name="Weapon in Dist", CurrentValue=true,  Flag="P_Weapon", Callback=function(v) CFG.P_Weapon=v end})
    ET:CreateToggle({Name="Tracer",         CurrentValue=false, Flag="P_Tracer", Callback=function(v) CFG.P_Tracer=v end})
    ET:CreateToggle({Name="Team Color Box", CurrentValue=false, Flag="P_TeamC",  Callback=function(v) CFG.P_TeamColor=v end})
    ET:CreateSlider({Name="Max Distance",   Range={100,2000},   Increment=50, CurrentValue=500, Flag="P_DistMax",
        Callback=function(v) CFG.P_RenderDist=v end})

    ET:CreateSection("Bots — Tier-colour / Boss pulse / Skeleton")
    ET:CreateToggle({Name="Bot ESP",         CurrentValue=true,  Flag="B_ESP",    Callback=function(v) CFG.BotESP=v end})
    ET:CreateToggle({Name="Corner Box",      CurrentValue=true,  Flag="B_CBox",   Callback=function(v) CFG.B_CornerBox=v end})
    ET:CreateToggle({Name="Fill",            CurrentValue=true,  Flag="B_Fill",   Callback=function(v) CFG.B_Fill=v end})
    ET:CreateToggle({Name="Name + Tier",     CurrentValue=true,  Flag="B_Name",   Callback=function(v) CFG.B_Name=v end})
    ET:CreateToggle({Name="Distance",        CurrentValue=true,  Flag="B_Dist",   Callback=function(v) CFG.B_Dist=v end})
    ET:CreateToggle({Name="Health Bar",      CurrentValue=true,  Flag="B_HP",     Callback=function(v) CFG.B_Health=v end})
    ET:CreateToggle({Name="Skeleton",        CurrentValue=true,  Flag="B_Skel",   Callback=function(v) CFG.B_Skeleton=v end})
    ET:CreateToggle({Name="Tracer",          CurrentValue=false, Flag="B_Tracer", Callback=function(v) CFG.B_Tracer=v end})
    ET:CreateSlider({Name="Max Distance",    Range={50,1500},    Increment=50, CurrentValue=350, Flag="B_DistMax",
        Callback=function(v) CFG.B_RenderDist=v end})

    ET:CreateSection("Loot v7 — Corner Card · Sep · Dot Pulse · Ring2 Anim")
    ET:CreateToggle({Name="Loot ESP",        CurrentValue=true,  Flag="L_ESP",    Callback=function(v) CFG.LootESP=v end})
    ET:CreateSlider({Name="Max Distance",    Range={50,1000},    Increment=25, CurrentValue=250, Flag="L_DistMax",
        Callback=function(v) CFG.L_RenderDist=v end})
    ET:CreateSlider({Name="Min Bright far (0=bright, 65=dim)", Range={0,65}, Increment=5, CurrentValue=15, Flag="L_MinBright",
        Callback=function(v) CFG.L_MinBright=v/100 end})

    ET:CreateSection("Ground Loot — RPG / SPSh / Valuables [v27]")
    ET:CreateToggle({Name="Ground Loot ESP", CurrentValue=true,  Flag="G_ESP",    Callback=function(v) CFG.GroundESP=v end})
    ET:CreateSlider({Name="Max Distance",    Range={30,300},     Increment=10, CurrentValue=120, Flag="G_DistMax",
        Callback=function(v) CFG.G_RenderDist=v end})

    ET:CreateSection("Mines / Traps")
    ET:CreateToggle({Name="Mine ESP",        CurrentValue=true,  Flag="M_ESP",    Callback=function(v) CFG.MineESP=v end})
    ET:CreateSlider({Name="Max Distance",    Range={50,500},     Increment=25, CurrentValue=200, Flag="M_DistMax",
        Callback=function(v) CFG.M_RenderDist=v end})

    -- ── RGB ──────────────────────────────────────────────────────────────
    RGB:CreateSection("Players — Rainbow")
    RGB:CreateSlider({Name="Speed", Range={0.1,5.0}, Increment=0.1, CurrentValue=0.6,
        Flag="P_RgbSpeed", Callback=function(v) CFG.P_RgbSpeed=v end})
    RGB:CreateToggle({Name="Box",      CurrentValue=false, Flag="P_RGB_Box",    Callback=function(v) CFG.P_RGB_Box=v    end})
    RGB:CreateToggle({Name="Fill",     CurrentValue=false, Flag="P_RGB_Fill",   Callback=function(v) CFG.P_RGB_Fill=v   end})
    RGB:CreateToggle({Name="Skeleton", CurrentValue=false, Flag="P_RGB_Skel",   Callback=function(v) CFG.P_RGB_Skel=v   end})
    RGB:CreateToggle({Name="Nickname", CurrentValue=false, Flag="P_RGB_Name",   Callback=function(v) CFG.P_RGB_Name=v   end})
    RGB:CreateToggle({Name="Distance", CurrentValue=false, Flag="P_RGB_Dist",   Callback=function(v) CFG.P_RGB_Dist=v   end})
    RGB:CreateToggle({Name="Tracer",   CurrentValue=false, Flag="P_RGB_Tracer", Callback=function(v) CFG.P_RGB_Tracer=v end})

    RGB:CreateSection("Players — Static Colour")
    RGB:CreateColorPicker({Name="Box",      Color=CFG.P_BoxColor,    Flag="C_P_Box",    Callback=function(c) CFG.P_BoxColor=c    end})
    RGB:CreateColorPicker({Name="Fill",     Color=CFG.P_FillColor,   Flag="C_P_Fill",   Callback=function(c) CFG.P_FillColor=c   end})
    RGB:CreateColorPicker({Name="Skeleton", Color=CFG.P_SkelColor,   Flag="C_P_Skel",   Callback=function(c) CFG.P_SkelColor=c   end})
    RGB:CreateColorPicker({Name="Nickname", Color=CFG.P_NameColor,   Flag="C_P_Name",   Callback=function(c) CFG.P_NameColor=c   end})
    RGB:CreateColorPicker({Name="Distance", Color=CFG.P_DistColor,   Flag="C_P_Dist",   Callback=function(c) CFG.P_DistColor=c   end})
    RGB:CreateColorPicker({Name="Tracer",   Color=CFG.P_TracerColor, Flag="C_P_Tracer", Callback=function(c) CFG.P_TracerColor=c end})

    RGB:CreateSection("Bots — Rainbow")
    RGB:CreateSlider({Name="Speed", Range={0.1,5.0}, Increment=0.1, CurrentValue=0.6,
        Flag="B_RgbSpeed", Callback=function(v) CFG.B_RgbSpeed=v end})
    RGB:CreateToggle({Name="Box",      CurrentValue=false, Flag="B_RGB_Box",    Callback=function(v) CFG.B_RGB_Box=v    end})
    RGB:CreateToggle({Name="Fill",     CurrentValue=false, Flag="B_RGB_Fill",   Callback=function(v) CFG.B_RGB_Fill=v   end})
    RGB:CreateToggle({Name="Nickname", CurrentValue=false, Flag="B_RGB_Name",   Callback=function(v) CFG.B_RGB_Name=v   end})
    RGB:CreateToggle({Name="Distance", CurrentValue=false, Flag="B_RGB_Dist",   Callback=function(v) CFG.B_RGB_Dist=v   end})
    RGB:CreateToggle({Name="Tracer",   CurrentValue=false, Flag="B_RGB_Tracer", Callback=function(v) CFG.B_RGB_Tracer=v end})

    RGB:CreateSection("Bots — Static Colour")
    RGB:CreateColorPicker({Name="Box",      Color=CFG.B_BoxColor,    Flag="C_B_Box",    Callback=function(c) CFG.B_BoxColor=c    end})
    RGB:CreateColorPicker({Name="Fill",     Color=CFG.B_FillColor,   Flag="C_B_Fill",   Callback=function(c) CFG.B_FillColor=c   end})
    RGB:CreateColorPicker({Name="Nickname", Color=CFG.B_NameColor,   Flag="C_B_Name",   Callback=function(c) CFG.B_NameColor=c   end})
    RGB:CreateColorPicker({Name="Distance", Color=CFG.B_DistColor,   Flag="C_B_Dist",   Callback=function(c) CFG.B_DistColor=c   end})
    RGB:CreateColorPicker({Name="Tracer",   Color=CFG.B_TracerColor, Flag="C_B_Tracer", Callback=function(c) CFG.B_TracerColor=c end})

    -- ── Visuals ──────────────────────────────────────────────────────────
    VT:CreateSection("World")
    VT:CreateToggle({Name="Fullbright", CurrentValue=false, Flag="FB", Callback=function(v)
        CFG.Fullbright=v
        pcall(function()
            if v then
                Lighting.Brightness=2; Lighting.Ambient=Color3.new(1,1,1)
                Lighting.OutdoorAmbient=Color3.new(1,1,1)
                Lighting.GlobalShadows=false; Lighting.ClockTime=14; Lighting.FogEnd=1e5
            else
                Lighting.Brightness=1; Lighting.Ambient=Color3.fromRGB(70,70,70)
                Lighting.OutdoorAmbient=Color3.fromRGB(128,128,128)
                Lighting.GlobalShadows=true
            end
        end)
    end})

    -- ── Safety ───────────────────────────────────────────────────────────
    ST:CreateSection("Safety")
    ST:CreateToggle({Name="Staff Protection", CurrentValue=true, Flag="Staff",
        Callback=function(v) CFG.StaffProtection=v end})

    Rayfield:Notify({
        Title="Project Delta v27",
        Content="Loot v7: Corner Card · Ground Loot · NPC DB+",
        Duration=5,
    })
end

table.insert(CONN, LP.OnTeleport:Connect(function()
    pcall(function() getgenv().PD_V27_DESTROY() end)
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- v27: что делает этот скрипт
-- Loot ESP v7: карточка с угловыми маркерами (8 линий), разделитель "--"
--   между именем и дистанцией, badge pill 15px GothamBold, dot-пульс
--   для tier>=4, ring2 толщина пульсирует 0.9..2.0, glowLine для tier>=2.
-- Ground Loot: отдельный сканер BasePart/Model по GROUND_PRIO.
--   RPG-7, SPSh-44, PG-7V, AS Val, Golden KGB Pistol → tier 5.
--   Оружие (AK, SVD, PKM…) → tier 4. Аптечки → tier 3.
-- NPC DB: добавлены Drone, Guard Dog, Prisoner, Distress Prisoner,
--   Enzo, Zara, The Storekeeper.
-- Derivation: все позиции ESP привязаны к HumanoidRootPart/BasePart.Position —
--   не требуют ручного пин-обновления при патчах.
-- ═══════════════════════════════════════════════════════════════════════════
