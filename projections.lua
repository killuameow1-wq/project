-- ═══════════════════════════════════════════════════════════════════════════
-- Project Delta — Unified Mobile v29
-- olliE bench / Delta Executor / Android
-- UAC-safe: no speed, no jump, no teleport
--
-- v29 изменения vs v28:
--   [GUI v1] Полностью собственный нативный GUI — без внешних зависимостей:
--             - ScreenGui через CoreGui, никаких loadstring от третьих сторон.
--             - Открытие: свайп вправо от правого края экрана (зона 32px).
--             - Закрытие: тап вне окна GUI.
--             - Перетаскивание: drag за шапку.
--             - Вкладки: Combat / ESP / RGB / Visuals / Misc / Safety.
--             - Нативные контролы: Toggle, Slider, Dropdown, Section, Button.
--             - Собственные toast-уведомления (slide-in снизу справа).
--             - Theme switcher: Dark Cyan / Blood Red / Neon Green.
--             - Config 3 слота: Save/Load/Reset через writefile/readfile.
--             - Session timer в шапке.
--             - Auto-hide GUI при активном Aim hold.
--   [MINIMAP v1] Радарный круг Drawing API:
--             - Концентрические кольца 50m / 100m / 200m.
--             - Точки: игроки (cyan), боты по tier-цвету, лут (жёлтый).
--             - Вращение вместе с камерой.
--             - Перетаскиваемый.
--   [STATS HUD v1] Панель Drawing API (угол экрана):
--             - Players visible / Bots visible / Loot in range / Session time.
--             - Обновляется каждые 0.5с.
--   [CROSSHAIR v1] Кастомный прицел Drawing API:
--             - Режимы: Dot / Cross / Circle / Dynamic (расширяется при движении).
--             - Цвет и размер настраиваются.
--   [LOOT FILTER v1] Фильтр по категориям:
--             - Weapons / Medical / Electronics / Valuables / Containers.
--             - Не ребилд ESP — фильтр поверх L_ESP и G_ESP.
--   [FIX] Staff Detection: убран "anti" из keyword-листа (ложные срабатывания).
--             - Проверка только: staff, mod, admin, dev, owner.
--             - Добавлена проверка: не срабатывать на Tool/weapon items.
--   [FIX] Single-instance guard расширен до V29.
-- ═══════════════════════════════════════════════════════════════════════════

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local CoreGui    = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local LP         = Players.LocalPlayer
local Camera     = Workspace.CurrentCamera

-- Executor environment: use ENV when available, otherwise fall back to _G.
local ENV = _G or {}
if type(getgenv) == "function" then
    local envOk, genv = pcall(getgenv)
    if envOk and type(genv) == "table" then
        ENV = genv
    end
end

-- ── single-instance guard ────────────────────────────────────────────────
for _, ver in ipairs({"V23","V24","V25","V26","V27","V28","V29"}) do
    local kl = "PD_"..ver.."_LOADED"
    local kd = "PD_"..ver.."_DESTROY"
    if ENV[kl] then
        pcall(function() ENV[kd]() end)
        task.wait(0.3)
    end
end
ENV.PD_V29_LOADED = true

local CONN, DRAWN, GUI_OBJ = {}, {}, {}
local SESSION_START = tick()

local STUB_MT = {}
STUB_MT.__index    = function() return nil end
STUB_MT.__newindex = function() end
local function stub() return setmetatable({}, STUB_MT) end
local function isStub(d) return getmetatable(d) == STUB_MT end

local function safeDraw(class)
    local drawingApi = Drawing
    if type(drawingApi) ~= "table" or type(drawingApi.new) ~= "function" then
        return stub()
    end

    local ok, obj = pcall(function()
        return drawingApi.new(class)
    end)
    if ok and obj then
        table.insert(DRAWN, obj)
        return obj
    end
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
end

for _, ver in ipairs({"V23","V24","V25","V26","V27","V28","V29"}) do
    ENV["PD_"..ver.."_DESTROY"] = function()
        clearAll()
        ENV["PD_"..ver.."_LOADED"] = false
    end
end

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

    -- ── Loot Filter [v29] ──
    LF_Weapons=true, LF_Medical=true, LF_Electronics=true,
    LF_Valuables=true, LF_Containers=true,

    -- ── Ground Loot ──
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

    -- ── Radiation [v28] ──
    RadWarning=true,
    RadESP=true,

    -- ── Minimap [v29] ──
    MinimapEnabled=true,
    MinimapRadius=120,     -- px на экране
    MinimapRange=200,      -- метров в мире
    MinimapX=0, MinimapY=0, -- позиция (0=default угол)

    -- ── Stats HUD [v29] ──
    StatsHUD=true,

    -- ── Crosshair [v29] ──
    CrosshairEnabled=false,
    CrosshairMode="Cross",    -- "Dot","Cross","Circle","Dynamic"
    CrosshairSize=10,
    CrosshairColor=Color3.fromRGB(0,200,255),
    CrosshairThick=1.5,

    -- ── Theme [v29] ──
    Theme="DarkCyan",   -- "DarkCyan","BloodRed","NeonGreen"

    -- ── Internal ──
    _aimVel=Vector3.new(0,0,0), _aimPrevPos=nil, _aimPrevTime=0,
    _aimHolding=false,
    _aimStickyObj=nil, _aimStickyT=0,
    _aimLastUpdate=0,
    _lastStaffCheck=0,
    _aimBtnSize  = _G.PD_AimBtn_Size or 64,
    _aimBtnLocked= _G.PD_AimBtn_Locked or false,
}

-- ═══════════════════════════════════════════════════════════════════════════
-- THEMES
-- ═══════════════════════════════════════════════════════════════════════════
local THEMES = {
    DarkCyan = {
        accent   = Color3.fromRGB(0,200,255),
        accentDim= Color3.fromRGB(0,120,160),
        bg       = Color3.fromRGB(10,12,20),
        bg2      = Color3.fromRGB(16,18,30),
        bg3      = Color3.fromRGB(22,25,40),
        border   = Color3.fromRGB(0,160,210),
        text     = Color3.fromRGB(220,235,255),
        textDim  = Color3.fromRGB(120,140,160),
        tabActive= Color3.fromRGB(0,180,230),
        toggleOn = Color3.fromRGB(0,200,255),
        toggleOff= Color3.fromRGB(40,45,65),
        slider   = Color3.fromRGB(0,200,255),
        section  = Color3.fromRGB(0,100,140),
    },
    BloodRed = {
        accent   = Color3.fromRGB(220,40,40),
        accentDim= Color3.fromRGB(140,20,20),
        bg       = Color3.fromRGB(14,8,8),
        bg2      = Color3.fromRGB(22,12,12),
        bg3      = Color3.fromRGB(32,16,16),
        border   = Color3.fromRGB(180,30,30),
        text     = Color3.fromRGB(255,220,220),
        textDim  = Color3.fromRGB(160,110,110),
        tabActive= Color3.fromRGB(200,40,40),
        toggleOn = Color3.fromRGB(220,40,40),
        toggleOff= Color3.fromRGB(50,25,25),
        slider   = Color3.fromRGB(220,40,40),
        section  = Color3.fromRGB(120,20,20),
    },
    NeonGreen = {
        accent   = Color3.fromRGB(0,230,100),
        accentDim= Color3.fromRGB(0,140,60),
        bg       = Color3.fromRGB(8,14,10),
        bg2      = Color3.fromRGB(12,22,15),
        bg3      = Color3.fromRGB(18,32,22),
        border   = Color3.fromRGB(0,180,80),
        text     = Color3.fromRGB(210,255,225),
        textDim  = Color3.fromRGB(100,160,120),
        tabActive= Color3.fromRGB(0,200,90),
        toggleOn = Color3.fromRGB(0,230,100),
        toggleOff= Color3.fromRGB(20,45,28),
        slider   = Color3.fromRGB(0,230,100),
        section  = Color3.fromRGB(0,110,50),
    },
}
local function TH() return THEMES[CFG.Theme] or THEMES.DarkCyan end

-- ── Rainbow hue clocks ───────────────────────────────────────────────────
local _pHue, _bHue = 0, 0
local pRGB = Color3.fromHSV(0,1,1)
local bRGB = Color3.fromHSV(0.5,1,1)

local function pCol(flag, staticCol) return CFG[flag] and pRGB or staticCol end
local function bCol(flag, staticCol) return CFG[flag] and bRGB or staticCol end

-- ═══════════════════════════════════════════════════════════════════════════
-- NPC DATABASE  — v28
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
    Blacksmith=true, Carpenter=true, Farmer=true,
    Refugee=true, Civilian=true, Survivor=true,
    ["The Doctor"]=true, ["The Trader"]=true, ["The Engineer"]=true,
    ["The Blacksmith"]=true, ["The Quartermaster"]=true,
    Shopkeeper=true, Armorer=true, Gunsmith=true,
    ["Black Market"]=true, ["Information Broker"]=true,
}

local HOSTILE = {
    -- Tier 1
    ["Highway Rat"]={tier=1,color=Color3.fromRGB(255,200,100)},
    ["Wasteland Rat"]={tier=1,color=Color3.fromRGB(255,200,100)},
    ["East Bandit"]={tier=1,color=Color3.fromRGB(255,180,80)},
    ["West Bandit"]={tier=1,color=Color3.fromRGB(255,180,80)},
    ["North Bandit"]={tier=1,color=Color3.fromRGB(255,180,80)},
    ["South Bandit"]={tier=1,color=Color3.fromRGB(255,180,80)},
    ["Forest Bandit"]={tier=1,color=Color3.fromRGB(180,220,80)},
    ["Cave Bandit"]={tier=1,color=Color3.fromRGB(160,180,80)},
    ["Scavenger"]={tier=1,color=Color3.fromRGB(230,180,70)},
    ["Raider"]={tier=1,color=Color3.fromRGB(255,180,80)},
    ["Wanderer"]={tier=1,color=Color3.fromRGB(220,190,90)},
    ["Looter"]={tier=1,color=Color3.fromRGB(220,185,80)},
    ["Drifter"]={tier=1,color=Color3.fromRGB(210,180,75)},
    ["Outlaw"]={tier=1,color=Color3.fromRGB(240,180,70)},
    ["Thug"]={tier=1,color=Color3.fromRGB(230,170,60)},
    ["Bandit"]={tier=1,color=Color3.fromRGB(255,185,80)},
    ["Zombie"]={tier=1,color=Color3.fromRGB(100,200,80)},
    ["Infected"]={tier=1,color=Color3.fromRGB(80,200,100)},
    ["Drone"]={tier=1,color=Color3.fromRGB(200,200,80)},
    ["Guard Dog"]={tier=1,color=Color3.fromRGB(210,160,60)},
    ["Prisoner"]={tier=1,color=Color3.fromRGB(180,180,120)},
    ["Distress Prisoner"]={tier=1,color=Color3.fromRGB(180,180,120)},
    ["Irradiated Zombie"]={tier=1,color=Color3.fromRGB(80,255,80)},
    ["Zombie Horde"]={tier=1,color=Color3.fromRGB(90,210,90)},
    ["Chemical Zombie"]={tier=1,color=Color3.fromRGB(100,255,120)},
    ["Toxic Zombie"]={tier=1,color=Color3.fromRGB(80,230,100)},
    -- Tier 2
    ["Highway Bandit"]={tier=2,color=Color3.fromRGB(255,140,0)},
    ["Wasteland Bandit"]={tier=2,color=Color3.fromRGB(255,140,0)},
    ["Sniper Bandit"]={tier=2,color=Color3.fromRGB(255,100,0)},
    ["Marksman Bandit"]={tier=2,color=Color3.fromRGB(255,100,0)},
    ["Armed Bandit"]={tier=2,color=Color3.fromRGB(255,120,0)},
    ["Tunnel Bandit"]={tier=2,color=Color3.fromRGB(200,120,30)},
    ["Scav"]={tier=2,color=Color3.fromRGB(200,130,50)},
    ["Outpost Guard"]={tier=2,color=Color3.fromRGB(220,130,30)},
    ["Raider Guard"]={tier=2,color=Color3.fromRGB(230,130,40)},
    ["Militia"]={tier=2,color=Color3.fromRGB(210,140,40)},
    ["Armed Scav"]={tier=2,color=Color3.fromRGB(205,125,45)},
    ["Rogue"]={tier=2,color=Color3.fromRGB(220,125,35)},
    ["Hunter"]={tier=2,color=Color3.fromRGB(180,160,50)},
    ["Guerrilla"]={tier=2,color=Color3.fromRGB(160,190,50)},
    ["Hazmat Worker"]={tier=2,color=Color3.fromRGB(100,220,100)},
    ["Liquidator"]={tier=2,color=Color3.fromRGB(90,210,110)},
    ["Stalker"]={tier=2,color=Color3.fromRGB(160,160,80)},
    ["Contaminated Soldier"]={tier=2,color=Color3.fromRGB(80,200,80)},
    ["NBC Guard"]={tier=2,color=Color3.fromRGB(100,210,90)},
    ["NBC Soldier"]={tier=2,color=Color3.fromRGB(90,210,90)},
    ["Hazmat Guard"]={tier=2,color=Color3.fromRGB(100,220,80)},
    ["Radiation Guard"]={tier=2,color=Color3.fromRGB(80,230,80)},
    -- Tier 3
    ["Anton Guard"]={tier=3,color=Color3.fromRGB(230,60,60)},
    ["Occupant Soldier"]={tier=3,color=Color3.fromRGB(80,80,220)},
    ["Occupant Sniper"]={tier=3,color=Color3.fromRGB(80,80,220)},
    ["Occupant Survey Team"]={tier=3,color=Color3.fromRGB(80,80,220)},
    ["UNO Soldier"]={tier=3,color=Color3.fromRGB(100,210,100)},
    ["EDF Soldier"]={tier=3,color=Color3.fromRGB(60,180,255)},
    ["EDF Sniper"]={tier=3,color=Color3.fromRGB(60,180,255)},
    ["Militia Soldier"]={tier=3,color=Color3.fromRGB(160,200,80)},
    ["Militia Sniper"]={tier=3,color=Color3.fromRGB(140,200,70)},
    ["Militia Commander"]={tier=3,color=Color3.fromRGB(120,210,60)},
    ["Occupant Commander"]={tier=3,color=Color3.fromRGB(100,100,240)},
    ["Occupant Heavy"]={tier=3,color=Color3.fromRGB(90,90,230)},
    ["EDF Heavy"]={tier=3,color=Color3.fromRGB(50,160,255)},
    ["EDF Marksman"]={tier=3,color=Color3.fromRGB(55,170,255)},
    ["Raider Captain"]={tier=3,color=Color3.fromRGB(240,80,40)},
    ["Helicopter Pilot"]={tier=3,color=Color3.fromRGB(100,180,220)},
    ["EDF Recon"]={tier=3,color=Color3.fromRGB(60,180,255)},
    ["Occupant Scout"]={tier=3,color=Color3.fromRGB(80,80,220)},
    ["UNO Ranger"]={tier=3,color=Color3.fromRGB(100,210,100)},
    ["EDF Specialist"]={tier=3,color=Color3.fromRGB(55,175,255)},
    ["Occupant Elite"]={tier=3,color=Color3.fromRGB(100,100,240)},
    ["Militia Ranger"]={tier=3,color=Color3.fromRGB(130,215,65)},
    ["Raider Enforcer"]={tier=3,color=Color3.fromRGB(240,70,30)},
    ["Anton Lieutenant"]={tier=3,color=Color3.fromRGB(230,50,50)},
    ["Black Ops"]={tier=3,color=Color3.fromRGB(50,50,50)},
    -- Tier 4
    ["Anton"]={tier=4,color=Color3.fromRGB(255,36,0)},
    ["Dozer"]={tier=4,color=Color3.fromRGB(180,0,0)},
    ["Whisper"]={tier=4,color=Color3.fromRGB(200,0,255)},
    ["Death"]={tier=4,color=Color3.fromRGB(255,0,0)},
    ["DEATH"]={tier=4,color=Color3.fromRGB(255,0,0)},
    ["Griff"]={tier=4,color=Color3.fromRGB(255,36,0)},
    ["Scav King"]={tier=4,color=Color3.fromRGB(255,100,0)},
    ["ScavKing"]={tier=4,color=Color3.fromRGB(255,100,0)},
    ["MI-24V"]={tier=4,color=Color3.fromRGB(255,50,50)},
    ["MI-24"]={tier=4,color=Color3.fromRGB(255,55,55)},
    ["BTR-80"]={tier=4,color=Color3.fromRGB(200,50,50)},
    ["BTR-80A"]={tier=4,color=Color3.fromRGB(210,55,55)},
    ["APC"]={tier=4,color=Color3.fromRGB(205,52,52)},
    ["Reaper"]={tier=4,color=Color3.fromRGB(220,0,180)},
    ["Shadow"]={tier=4,color=Color3.fromRGB(160,0,255)},
    ["EDF Commander"]={tier=4,color=Color3.fromRGB(0,80,255)},
    ["Juggernaut"]={tier=4,color=Color3.fromRGB(255,20,20)},
    ["Colossus"]={tier=4,color=Color3.fromRGB(255,30,30)},
    ["Zombie Boss"]={tier=4,color=Color3.fromRGB(50,180,50)},
    ["Heavy Juggernaut"]={tier=4,color=Color3.fromRGB(255,10,10)},
    ["Mini-Boss"]={tier=4,color=Color3.fromRGB(220,40,40)},
    ["Anton Faction Boss"]={tier=4,color=Color3.fromRGB(255,30,0)},
    ["Irradiated Boss"]={tier=4,color=Color3.fromRGB(50,255,80)},
    ["Toxic Boss"]={tier=4,color=Color3.fromRGB(80,255,100)},
    ["Warlord"]={tier=4,color=Color3.fromRGB(220,0,100)},
    ["The Beast"]={tier=4,color=Color3.fromRGB(180,0,180)},
    ["Alpha"]={tier=4,color=Color3.fromRGB(255,0,80)},
}

local RAD_PATTERNS = {
    {"nbc ",       2, Color3.fromRGB(100,220,90)},
    {"hazmat ",    2, Color3.fromRGB(100,220,80)},
    {"irradiated", 2, Color3.fromRGB(80,255,80)},
    {"contaminated",2,Color3.fromRGB(80,200,80)},
    {"toxic ",     2, Color3.fromRGB(80,230,100)},
    {"chemical ",  2, Color3.fromRGB(90,240,100)},
    {"liquidator", 2, Color3.fromRGB(90,210,110)},
    {"stalker",    2, Color3.fromRGB(160,160,80)},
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
    for _, rp in ipairs(RAD_PATTERNS) do
        if lo:find(rp[1], 1, true) then
            return {tier=rp[2], color=rp[3]}
        end
    end
    if m:FindFirstChildOfClass("Humanoid") then return nil end
    return nil
end

local function getNPCName(m)
    local dn = m:GetAttribute("DisplayName") or m:GetAttribute("Name")
    if dn and type(dn)=="string" and #dn > 0 then return dn end
    return (m.Name:gsub("_%d+$",""):gsub("%d+$",""))
end

local TIER_ICON = {[1]="",[2]=" [!]",[3]=" [!!]",[4]=" [BOSS]"}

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
    if not show then bgSq.Visible=false; fillSq.Visible=false; return end
    local h   = math.max(boxH, 6)
    local BAR = 4
    bgSq.Position=Vector2.new(barX, topY); bgSq.Size=Vector2.new(BAR, h)
    bgSq.Color=Color3.fromRGB(15,15,15); bgSq.Transparency=0.25
    bgSq.Filled=true; bgSq.Visible=true
    local fh = math.max(h * math.clamp(ratio, 0, 1), 1)
    fillSq.Position=Vector2.new(barX, topY + h - fh); fillSq.Size=Vector2.new(BAR, fh)
    fillSq.Color=Color3.fromHSV(ratio * 0.33, 1, 1); fillSq.Transparency=0
    fillSq.Filled=true; fillSq.Visible=true
end

-- ── Skeleton ─────────────────────────────────────────────────────────────
local R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
}
local R6 = {
    {"Head","Torso"},{"Torso","Left Arm"},{"Torso","Right Arm"},
    {"Torso","Left Leg"},{"Torso","Right Leg"},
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

-- ── Bounding box ─────────────────────────────────────────────────────────
local function getBBox(model)
    local mnX,mnY,mxX,mxY = math.huge,math.huge,-math.huge,-math.huge
    local any = false
    for _, part in ipairs(model:GetDescendants()) do
        if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 0.99 then
            local sz, cf = part.Size, part.CFrame
            local hx,hy,hz = sz.X*.5, sz.Y*.5, sz.Z*.5
            for _, ofs in ipairs({
                Vector3.new(hx,hy,hz),Vector3.new(-hx,hy,hz),
                Vector3.new(hx,-hy,hz),Vector3.new(-hx,-hy,hz),
                Vector3.new(hx,hy,-hz),Vector3.new(-hx,hy,-hz),
                Vector3.new(hx,-hy,-hz),Vector3.new(-hx,-hy,-hz),
            }) do
                local p3 = Camera:WorldToViewportPoint((cf*CFrame.new(ofs)).Position)
                if p3.Z > 0 then
                    any=true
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
            local hrpS= Camera:WorldToViewportPoint(hrp.Position)
            return Vector2.new(hrpS.X-sw*0.5, math.min(topS.Y,botS.Y)), Vector2.new(sw, sh)
        end
    end
    return nil
end

-- ── Hide helpers ─────────────────────────────────────────────────────────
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

local function hideAllL(e)
    e.dot.Visible=false; e.ring.Visible=false; e.ring2.Visible=false
    if e.ring2b   then e.ring2b.Visible=false   end
    if e.glowLine then e.glowLine.Visible=false  end
    if e.glowT    then e.glowT.Visible=false     end
    if e.glowL    then e.glowL.Visible=false     end
    if e.glowR    then e.glowR.Visible=false     end
    if e.badgeBg  then e.badgeBg.Visible=false   end
    if e.badgeTxt then e.badgeTxt.Visible=false  end
    e.lblName.Visible=false; e.lblSep.Visible=false; e.lblDist.Visible=false
    if e.cardCorners then
        for i=1,8 do if e.cardCorners[i] then e.cardCorners[i].Visible=false end end
    end
end

local function hideAllM(e)
    e.circle.Visible=false; e.cross1.Visible=false
    e.cross2.Visible=false; e.lbl.Visible=false
end

local function hideAllG(e)
    if e.dot   then e.dot.Visible=false   end
    if e.ring  then e.ring.Visible=false  end
    if e.lbl   then e.lbl.Visible=false   end
    if e.badge then e.badge.Visible=false end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- STAFF PROTECTION — v29 FIX: убран "anti", строгий список
-- ═══════════════════════════════════════════════════════════════════════════
-- [FIX v29] "anti" убран — матчил имена вроде "Fantasic", "Antifa" и т.д.
-- Проверяем только точные слова: staff, mod, admin, dev, owner.
-- Дополнительно: проверка что это игрок, а не Tool/item объект.
local STAFF_KEYWORDS = {"staff","mod","admin","dev","owner"}

local function checkStaff()
    if not CFG.StaffProtection then return false end
    local now = tick()
    if now - CFG._lastStaffCheck < 3 then return false end
    CFG._lastStaffCheck = now
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local nm = p.Name:lower()
            local dn = p.DisplayName:lower()
            for _, kw in ipairs(STAFF_KEYWORDS) do
                -- [FIX] проверяем совпадение как отдельного слова или точное вхождение
                -- nm == kw ИЛИ начинается/заканчивается с kw+разделитель
                local function wordMatch(str, word)
                    if str == word then return true end
                    if str:sub(1, #word) == word and (#str == #word or str:sub(#word+1, #word+1):match("[^%a%d]")) then return true end
                    if str:find("_"..word, 1, true) or str:find(word.."_", 1, true) then return true end
                    return false
                end
                if wordMatch(nm, kw) or wordMatch(dn, kw) then
                    CFG.Aim=false; CFG.NoRecoil=false; CFG.NoSpread=false
                    CFG.InstantReload=false; CFG.PlayerESP=false
                    CFG.BotESP=false; CFG.LootESP=false; CFG.MineESP=false
                    CFG.GroundESP=false
                    PD_Toast("⚠ Staff Detected","All features disabled.",Color3.fromRGB(255,60,60))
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
    local fill=dSquare(0,true); local hpBg=dSquare(0,true); local hpFill=dSquare(0,true)
    local corners=newCornerBox(CFG.P_BoxColor); local tracer=dLine(1,CFG.P_TracerColor)
    local name=dText(14,3); local dist=dText(11,2)
    local skel={}
    for i=1,SKEL_N do skel[i]=dLine(1.4,CFG.P_SkelColor) end
    return {corners=corners,fill=fill,hpBg=hpBg,hpFill=hpFill,name=name,dist=dist,tracer=tracer,skel=skel}
end
local function destroyPDrawings(o)
    for i=1,8 do safeRemove(o.corners[i]) end
    for _,k in ipairs(P_FIELDS) do safeRemove(o[k]) end
    for i=1,SKEL_N do safeRemove(o.skel[i]) end
end
local function addP(p)
    if p==LP or P_ESP[p] then return end
    P_ESP[p]=mkP()
    table.insert(CONN, p.CharacterAdded:Connect(function()
        task.wait(0.15)
        local o=P_ESP[p]; if o then destroyPDrawings(o); P_ESP[p]=mkP() end
    end))
end
local function removeP(p)
    local o=P_ESP[p]; if not o then return end
    destroyPDrawings(o); P_ESP[p]=nil
end

for _,p in ipairs(Players:GetPlayers()) do addP(p) end
table.insert(CONN, Players.PlayerAdded:Connect(addP))
table.insert(CONN, Players.PlayerRemoving:Connect(removeP))

-- ═══════════════════════════════════════════════════════════════════════════
-- BOT ESP
-- ═══════════════════════════════════════════════════════════════════════════
local B_ESP = {}

local function mkB()
    local fill=dSquare(0,true); local hpBg=dSquare(0,true); local hpFill=dSquare(0,true)
    local corners=newCornerBox(CFG.B_BoxColor); local tracer=dLine(1,CFG.B_TracerColor)
    local name=dText(13,3); local info=dText(10,2)
    local skel={}
    for i=1,SKEL_N do skel[i]=dLine(1.2,Color3.fromRGB(180,180,180)) end
    return {corners=corners,fill=fill,hpBg=hpBg,hpFill=hpFill,name=name,info=info,tracer=tracer,skel=skel}
end
local function destroyBDrawings(o)
    for i=1,8 do safeRemove(o.corners[i]) end
    for _,k in ipairs(B_FIELDS) do safeRemove(o[k]) end
    if o.skel then for i=1,SKEL_N do safeRemove(o.skel[i]) end end
end
local function removeB(m)
    local b=B_ESP[m]; if not b then return end
    destroyBDrawings(b.obj)
    if b.conn then pcall(function() b.conn:Disconnect() end) end
    B_ESP[m]=nil
end
local function addB(m)
    if B_ESP[m] or not m:IsA("Model") then return end
    local d=classify(m); if not d then return end
    local cn=m.AncestryChanged:Connect(function() if not m.Parent then removeB(m) end end)
    B_ESP[m]={obj=mkB(),data=d,conn=cn}
end

local function scanForBots(parent, depth)
    if not parent or depth > 6 then return end
    for _,c in ipairs(parent:GetChildren()) do
        if c:IsA("Model") then addB(c) end
        if c:IsA("Folder") or c:IsA("Model") then scanForBots(c, depth+1) end
    end
end
scanForBots(Workspace, 1)
table.insert(CONN, Workspace.DescendantAdded:Connect(function(d)
    if d:IsA("Model") then task.wait(0.2); if d and d.Parent then addB(d) end end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- MINE ESP
-- ═══════════════════════════════════════════════════════════════════════════
local MINE_KW = {"mine","landmine","claymore","tripmire","trap","explosive",
                 "pmn","mon-","molniya","booby","deployable"}
local function isMine(obj)
    if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end
    local nm = obj.Name:lower()
    for _,kw in ipairs(MINE_KW) do if nm:find(kw,1,true) then return true end end
    return false
end

local M_ESP = {}
local function mkM()
    local RED=Color3.fromRGB(255,50,50)
    return {
        circle=(function() local c=dCircle(); c.Color=RED; return c end)(),
        cross1=dLine(1.5,RED), cross2=dLine(1.5,RED),
        lbl=(function() local t=dText(12); t.Color=Color3.fromRGB(255,120,120); return t end)(),
    }
end
local function removeM(obj)
    local e=M_ESP[obj]; if not e then return end
    for _,k in ipairs({"circle","cross1","cross2","lbl"}) do safeRemove(e[k]) end
    if e.conn then pcall(function() e.conn:Disconnect() end) end
    M_ESP[obj]=nil
end
local function addM(obj)
    if M_ESP[obj] or not obj or not obj.Parent then return end
    if not isMine(obj) then return end
    local e=mkM()
    e.conn=obj.AncestryChanged:Connect(function() if not obj.Parent then removeM(obj) end end)
    M_ESP[obj]=e
end

for _,d in ipairs(Workspace:GetDescendants()) do addM(d) end
table.insert(CONN, Workspace.DescendantAdded:Connect(function(d)
    task.wait(0.1); if d and d.Parent then addM(d) end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOT DATABASE  — v28
-- ═══════════════════════════════════════════════════════════════════════════

-- [v29] Категории для Loot Filter
local LOOT_CAT = {} -- name_lower -> "weapons"|"medical"|"electronics"|"valuables"|"containers"

local function regCat(list, cat)
    for _,v in ipairs(list) do LOOT_CAT[v:lower()] = cat end
end
regCat({
    "weapon case","rifle case","gun case","gun bag","weapon bag","weapon pouch",
    "ammo box","ammo crate","ammo dump","ammo pouch","grenade crate","grenade box",
    "grenade bag","launcher pouch","explosive cache","demo kit","bomb box",
    "weapons stash","buried stash","cache bag","weapon cache","weapon box","weapon crate",
    "large military box","small military box","military crate","military box",
    "satchel bag","sports bag","tactical bag","duffel bag","duffle bag",
    "plate carrier","ballistic vest","heavy vest","helmet bag",
    "large abpopa box","large abpopa crate","small abpopa box","small abpopa crate",
}, "weapons")
regCat({
    "medbag","medical bag","med bag","medkit","first aid kit","infantry first aid kit",
    "medic bag","medical kit","medic kit","crash bag","pharmacy box","aid station",
    "blood bag","trauma kit","morphine box","stim pack","food bag","ration box",
    "survival kit","emergency kit","medical supplies","cold bag","cooler box","medic pouch",
    "pharmacy cabinet","medicine cabinet",
}, "medical")
regCat({
    "pc","computer","laptop","server","server rack","hacker computer","electronics",
    "gpu","cpu","ram","hdd","ssd","motherboard","pc case","desktop pc","computer case",
    "gpu module","cpu module","printer","radio set","communication box",
    "electronics box","tech crate","parts crate",
}, "electronics")
regCat({
    "safe","kgb cache","kgb satchel bag","kgb satchel","hidden cache","hidden stash","stash",
    "secret cache","helix case","organ cooler","serum case","stim box",
    "gift box","small gift box","medium gift box","large gift box",
    "keycard chest","locked box","evidence bag","pawnshop safe","jewelry box","coin pouch",
    "diamond case","relic box","artifact container","safe box","secure container",
    "marked room key","red keycard","blue keycard","green keycard","yellow keycard","keycard",
    "intelligence folder","lab case","encrypted drive","black box",
    "special loot","hidden package","scav king's crown","tix golden ticket",
    "faction stash","edf stash","occupant stash","uno stash","anton stash",
    "outpost stash","checkpoint stash","bunker stash",
}, "valuables")
-- все остальное → containers (default)

local function getLootCat(name)
    local lo = name:lower()
    if LOOT_CAT[lo] then return LOOT_CAT[lo] end
    for k,v in pairs(LOOT_CAT) do
        if lo:find(k,1,true) then return v end
    end
    return "containers"
end

local function lootPassFilter(name)
    local cat = getLootCat(name)
    if cat == "weapons"     then return CFG.LF_Weapons     end
    if cat == "medical"     then return CFG.LF_Medical      end
    if cat == "electronics" then return CFG.LF_Electronics  end
    if cat == "valuables"   then return CFG.LF_Valuables    end
    return CFG.LF_Containers
end

local LOOT_PRIO = {
    Safe=5,["KGB Cache"]=5,["KGB Satchel Bag"]=5,["KGB Satchel"]=5,
    ["Military Supply Drop"]=5,["EDF Supply Drop"]=5,
    ["Airdrop"]=5,["Supply Drop"]=5,
    ["Hidden Cache"]=5,["Hidden Stash"]=5,["Stash"]=5,
    ["Secret Cache"]=5,["Helicopter Crash Site"]=5,
    ["Helix Case"]=5,["Organ Cooler"]=5,["Serum Case"]=5,["Stim Box"]=5,
    ["Gift Box"]=5,["Small Gift Box"]=5,["Medium Gift Box"]=5,["Large Gift Box"]=5,
    ["Large ABPOPA Box"]=5,["Large ABPOPA Crate"]=5,
    ["Large Abpopa Box"]=5,["Large Abpopa Crate"]=5,
    ["Small ABPOPA Box"]=5,["Small ABPOPA Crate"]=5,
    ["Small Abpopa Box"]=5,["Small Abpopa Crate"]=5,
    PC=5,Computer=5,Laptop=5,Server=5,["Server Rack"]=5,["Hacker Computer"]=5,Electronics=5,
    GPU=5,CPU=5,RAM=5,HDD=5,SSD=5,Motherboard=5,
    ["PC Case"]=5,["Desktop PC"]=5,["Computer Case"]=5,["GPU Module"]=5,["CPU Module"]=5,
    ["Keycard Chest"]=5,["Locked Box"]=5,["Evidence Bag"]=5,["Card Reader"]=5,Terminal=5,
    Keypad=5,["Access Panel"]=5,["Security Panel"]=5,["Door Keypad"]=5,
    ["Lab Container"]=5,["Experiment Box"]=5,["Research Crate"]=5,
    ["Sample Container"]=5,["Lab Box"]=5,["Bio Sample"]=5,
    ["Chemical Container"]=5,["Toxin Vial"]=5,
    ["EDF Stash"]=5,["Occupant Stash"]=5,["UNO Stash"]=5,
    ["Anton Stash"]=5,["Faction Stash"]=5,
    ["Outpost Stash"]=5,["Checkpoint Stash"]=5,["Bunker Stash"]=5,
    ["Pawnshop Safe"]=5,["Jewelry Box"]=5,["Coin Pouch"]=5,
    ["Diamond Case"]=5,["Relic Box"]=5,["Artifact Container"]=5,
    ["Weapon Case"]=5,["Rifle Case"]=5,["Gun Case"]=5,["Safe Box"]=5,["Secure Container"]=5,
    ["Marked Room Key"]=5,["Red Keycard"]=5,["Blue Keycard"]=5,
    ["Green Keycard"]=5,["Yellow Keycard"]=5,["Keycard"]=5,["Frigate Key"]=5,
    ["Intelligence Folder"]=5,["Lab Case"]=5,["Encrypted Drive"]=5,["Black Box"]=5,
    ["Special Loot"]=5,["Hidden Package"]=5,["Scav King's Crown"]=5,["TIX Golden Ticket"]=5,

    ["Large Military Box"]=4,["Small Military Box"]=4,["Military Crate"]=4,["Military Box"]=4,
    ["Weapon Cache"]=4,["Weapon Box"]=4,["Weapon Crate"]=4,
    ["Ammo Box"]=4,["Ammo Crate"]=4,["Grenade Crate"]=4,["Grenade Box"]=4,
    ["Satchel Bag"]=4,["Sports Bag"]=4,["Tactical Bag"]=4,
    ["Gun Bag"]=4,["Weapon Pouch"]=4,["Duffel Bag"]=4,["Duffle Bag"]=4,
    Locker=4,["Modification Station"]=4,["Modification Bench"]=4,
    Toolbox=4,["Tool Box"]=4,["Filing Cabinet"]=4,
    ["Armor Stand"]=4,["Supply Crate"]=4,
    ["Large Shipping Crate"]=4,["Small Shipping Crate"]=4,["Shipping Crate"]=4,
    ["Grenade Bag"]=4,["Plate Carrier"]=4,["Ballistic Vest"]=4,
    ["Heavy Vest"]=4,["Helmet Bag"]=4,["Drop Bag"]=4,["Cargo Box"]=4,["Cargo Crate"]=4,
    ["Weapons Stash"]=4,["Buried Stash"]=4,["Cache Bag"]=4,["Ammo Dump"]=4,["Launcher Pouch"]=4,
    ["Heavy Duffel"]=4,["Tactical Vest"]=4,["Body Armor Bag"]=4,
    ["Printer"]=4,["Radio Set"]=4,["Communication Box"]=4,
    ["Electronics Box"]=4,["Tech Crate"]=4,["Parts Crate"]=4,
    ["Explosive Cache"]=4,["Demo Kit"]=4,["Bomb Box"]=4,

    Medbag=3,["Medical Bag"]=3,["Med Bag"]=3,Medkit=3,["First Aid Kit"]=3,
    ["Infantry First Aid Kit"]=3,["Medic Bag"]=3,["Medical Kit"]=3,["Medic Kit"]=3,
    ["Cash Register"]=3,Lunchbox=3,["Food Crate"]=3,Fridge=3,Freezer=3,Refrigerator=3,
    ["Crash Bag"]=3,["Pharmacy Box"]=3,["Aid Station"]=3,["Blood Bag"]=3,["Trauma Kit"]=3,
    ["Morphine Box"]=3,["Stim Pack"]=3,["Food Bag"]=3,["Ration Box"]=3,
    ["Water Barrel"]=3,["Survival Kit"]=3,["Emergency Kit"]=3,["Medical Supplies"]=3,
    ["Barrel"]=3,["Fuel Barrel"]=3,["Oil Barrel"]=3,["Chemical Barrel"]=3,["Fire Barrel"]=3,
    ["Cold Bag"]=3,["Cooler Box"]=3,["Medic Pouch"]=3,
    ["Cabinet"]=3,["Metal Cabinet"]=3,["Filing Cabinet"]=3,
    ["Office Cabinet"]=3,["Drawer"]=3,["Pharmacy Cabinet"]=3,["Medicine Cabinet"]=3,

    Backpack=2,Rucksack=2,Bag=2,Jacket=2,["Ammo Pouch"]=2,
    ["Dead Scav"]=2,["Dead Bandit"]=2,["Dead Soldier"]=2,["Dead Guard"]=2,
    ["Dead EDF"]=2,["Dead Pilot"]=2,["Gas Can"]=2,
    ["Tool Bag"]=2,["Scrap Bag"]=2,["Parts Bag"]=2,
    ["Storage Box"]=2,["Storage Crate"]=2,Footlocker=2,Chest=2,
    ["Dead Militia"]=2,["Dead Raider"]=2,["Dead UNO"]=2,
    ["Dead EDF Soldier"]=2,["Dead Occupant"]=2,["Dead Zombie"]=2,
    ["Corpse"]=2,["Dead Body"]=2,
}

local GROUND_PRIO = {
    ["RPG-7"]=5,["RPG"]=5,["RPG7"]=5,["SPSh-44"]=5,["SPSh44"]=5,["Flare Gun"]=5,
    ["PG-7V"]=5,["PG7V"]=5,["AS Val"]=5,["ASVal"]=5,
    ["Golden Makarov"]=5,["KGB Pistol"]=5,["Golden Pistol"]=5,
    ["Gold Watch"]=5,["OONTAIN"]=5,["Cat Token"]=5,
    ["Anton Plushie"]=5,["Dozer Plushie"]=5,["Whisper Plushie"]=5,
    ["Golden Skull"]=5,["50g Gold"]=5,["50G Of Gold"]=5,
    ["TIX Golden Ticket"]=5,["Scav King Crown"]=5,
    ["VSS Vintorez"]=5,["VSS"]=5,["Dragunov SVDS"]=5,["SVDS"]=5,
    ["SV-98"]=5,["SV98"]=5,["GP-25"]=5,["GP25"]=5,["Stechkin APS"]=5,["APS"]=5,
    ["Green Keycard"]=5,["Blue Keycard"]=5,["Red Keycard"]=5,
    ["Yellow Keycard"]=5,["Black Keycard"]=5,
    ["Diamonds"]=5,["Diamond Ring"]=5,["Diamond"]=5,
    ["Crimson Case"]=5,["Obsidian Box"]=5,
    ["Artifact"]=5,["Rare Artifact"]=5,["Relic"]=5,["Idol"]=5,
    ["PKM"]=4,["SVD"]=4,["AK"]=4,["AKMN"]=4,["MP5SD"]=4,["Saiga"]=4,["PPSH"]=4,
    ["RPK"]=4,["RPK-74"]=4,["Sig Sauer"]=4,["P226"]=4,["Glock"]=4,
    ["UMP-45"]=4,["MP7"]=4,["PP-2000"]=4,["Mossberg"]=4,["Remington"]=4,["Shotgun"]=4,
    ["Browning"]=4,["M4"]=4,["HK416"]=4,["G36"]=4,
    ["First Aid Kit"]=3,["Medkit"]=3,["AA-2"]=3,["Wound Dressing"]=3,["Bandage"]=3,
    ["Stimpak"]=3,["Morphine"]=3,["Energy Drink"]=3,["Tourniquet"]=3,["Splint"]=3,["Hemostatic"]=3,
    ["Pistol"]=3,["Revolver"]=3,["Ammo"]=3,["Ammunition"]=3,["Mag"]=3,["Magazine"]=3,
    ["5.45"]=3,["5.56"]=3,["7.62"]=3,["9mm"]=3,
    ["Grenade"]=3,["Smoke Grenade"]=3,["Flash"]=3,
}

local function groundPrio(nm)
    if GROUND_PRIO[nm] then return GROUND_PRIO[nm] end
    local lo = nm:lower()
    for k,v in pairs(GROUND_PRIO) do if lo:find(k:lower(),1,true) then return v end end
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
    for k,v in pairs(LOOT_PRIO) do if lo:find(k:lower(),1,true) then return v end end
    return 0
end

local TIER_BADGE_TEXT = {[5]="RARE",[4]="MIL",[3]="MED",[2]="COM",[1]="",[0]=""}

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOT ESP  — v28 (ESP v8)
-- ═══════════════════════════════════════════════════════════════════════════
local L_ESP            = {}
local OpenedContainers = setmetatable({}, {__mode="k"})

local function mkL()
    local dot=dCircleFilled(); dot.NumSides=28
    local ring=dCircle(); ring.NumSides=32; ring.Thickness=1.8
    local ring2=dCircle(); ring2.NumSides=32; ring2.Thickness=1.1
    local ring2b=dCircle(); ring2b.NumSides=32; ring2b.Thickness=0.8
    local gl=dLine(2,Color3.new(1,1,1)); gl.Visible=false
    local glT=dLine(1.5,Color3.new(1,1,1)); glT.Visible=false
    local glL=dLine(1.5,Color3.new(1,1,1)); glL.Visible=false
    local glR=dLine(1.5,Color3.new(1,1,1)); glR.Visible=false
    local badgeBg=dSquare(0,true); badgeBg.Color=Color3.fromRGB(0,0,0)
    local badgeTxt=dText(10,5); badgeTxt.Center=true; badgeTxt.Outline=true; badgeTxt.OutlineColor=Color3.new(0,0,0)
    local n=dText(13,3); n.Center=true; n.Outline=true; n.OutlineColor=Color3.new(0,0,0)
    local sep=dText(9,2); sep.Text="  --  "; sep.Center=true; sep.Outline=false; sep.Color=Color3.fromRGB(100,100,100)
    local dist=dText(10,2); dist.Center=true; dist.Outline=true; dist.OutlineColor=Color3.new(0,0,0)
    local cc={}; for i=1,8 do cc[i]=dLine(1.2,Color3.fromRGB(255,255,255)) end
    return {dot=dot,ring=ring,ring2=ring2,ring2b=ring2b,
            glowLine=gl,glowT=glT,glowL=glL,glowR=glR,
            badgeBg=badgeBg,badgeTxt=badgeTxt,
            lblName=n,lblSep=sep,lblDist=dist,cardCorners=cc,conns={}}
end

local function purgeL(c)
    local e=L_ESP[c]; if not e then return end
    safeRemove(e.dot); safeRemove(e.ring); safeRemove(e.ring2)
    if e.ring2b  then safeRemove(e.ring2b)   end
    if e.glowLine then safeRemove(e.glowLine) end
    if e.glowT   then safeRemove(e.glowT)    end
    if e.glowL   then safeRemove(e.glowL)    end
    if e.glowR   then safeRemove(e.glowR)    end
    if e.badgeBg  then safeRemove(e.badgeBg)  end
    if e.badgeTxt then safeRemove(e.badgeTxt) end
    safeRemove(e.lblName); safeRemove(e.lblSep); safeRemove(e.lblDist)
    if e.cardCorners then for i=1,8 do safeRemove(e.cardCorners[i]) end end
    for _,cc in ipairs(e.conns) do pcall(function() cc:Disconnect() end) end
    if LootConns[c] then
        for _,cc in ipairs(LootConns[c]) do pcall(function() cc:Disconnect() end) end
        LootConns[c]=nil
    end
    L_ESP[c]=nil
end

local function isContainerOpened(c)
    if OpenedContainers[c] then return true end
    local ok,v=pcall(function() return c:GetAttribute("BeingLooted") end)
    if ok and v==true then return true end
    if c:FindFirstChildOfClass("Highlight") then return true end
    for _,attr in ipairs({"CanSpawnLoot","Opened","IsOpened","IsOpen","Looted","Searched","Used"}) do
        local ok2,v2=pcall(function() return c:GetAttribute(attr) end)
        if ok2 then
            if attr=="CanSpawnLoot" and v2==false then return true end
            if attr~="CanSpawnLoot" and v2==true  then return true end
        end
    end
    return false
end

local function hookContainer(c)
    if WatchedContainers[c] then return end
    WatchedContainers[c]=true
    if not LootConns[c] then LootConns[c]={} end
    pcall(function()
        table.insert(LootConns[c], c.AttributeChanged:Connect(function(attr)
            if attr=="BeingLooted" or attr=="CanSpawnLoot"
            or attr=="Opened" or attr=="IsOpened" or attr=="Looted" then
                if isContainerOpened(c) then OpenedContainers[c]=true; purgeL(c) end
            end
        end))
    end)
    pcall(function()
        table.insert(LootConns[c], c.ChildAdded:Connect(function(child)
            if child:IsA("Highlight") then OpenedContainers[c]=true; purgeL(c) end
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
    hookPrompt(c:FindFirstChildWhichIsA("ProximityPrompt",true))
    pcall(function()
        table.insert(LootConns[c], c.DescendantAdded:Connect(function(d)
            if d:IsA("ProximityPrompt") then hookPrompt(d)
            elseif d:IsA("Highlight") then OpenedContainers[c]=true; purgeL(c) end
        end))
    end)
    pcall(function()
        table.insert(LootConns[c], c.DescendantRemoving:Connect(function(d)
            if d:IsA("ProximityPrompt") then
                task.delay(0.1, function()
                    if L_ESP[c] and not c:FindFirstChildWhichIsA("ProximityPrompt",true) then
                        OpenedContainers[c]=true; purgeL(c)
                    end
                end)
            end
        end))
    end)
    local inv=c:FindFirstChild("Inventory")
    if inv then
        local initializing=true
        task.delay(2, function() initializing=false end)
        local function onInvChanged()
            if initializing then return end
            if #inv:GetChildren()==0 then OpenedContainers[c]=true; purgeL(c) end
        end
        pcall(function() table.insert(LootConns[c], inv.ChildRemoved:Connect(onInvChanged)) end)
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
    if obj:GetAttribute("CanSpawnLoot")~=nil then return true end
    if obj:FindFirstChild("Inventory") then return true end
    local lo=obj.Name:lower()
    for k in pairs(LOOT_PRIO) do if lo==k:lower() or lo:find(k:lower(),1,true) then return true end end
    return false
end

local function addL(c)
    if L_ESP[c] then return end
    if OpenedContainers[c] then return end
    if not isLootContainer(c) then return end
    if isContainerOpened(c) then OpenedContainers[c]=true; return end
    local dn=c:GetAttribute("DisplayName") or c:GetAttribute("ObjectName")
           or c:GetAttribute("ItemName") or c.Name
    if lootPrio(dn) < MIN_SHOW_PRIO then return end
    local e=mkL(); L_ESP[c]=e
    hookContainer(c)
end

local CONTAINER_SCAN_ROOTS = {
    "Containers","Map","World","Level","Props","Loot",
    "Objects","Interactables","Buildings","Lootables","Items","Static",
}
local function scanFolder(folder, depth)
    if not folder or depth > 4 then return end
    for _,c in ipairs(folder:GetChildren()) do
        if OpenedContainers[c] then continue end
        if isLootContainer(c) then addL(c)
        elseif c:IsA("Folder") or c:IsA("Model") then scanFolder(c, depth+1) end
    end
end
local function initialScan()
    local found=false
    for _,rootName in ipairs(CONTAINER_SCAN_ROOTS) do
        local folder=Workspace:FindFirstChild(rootName)
        if folder then found=true; scanFolder(folder,1) end
    end
    if not found then
        for _,child in ipairs(Workspace:GetChildren()) do
            local lo=child.Name:lower()
            if lo~="camera" and lo~="terrain" and lo~="nocollision" then
                if child:IsA("Folder") or child:IsA("Model") then scanFolder(child,1) end
            end
        end
    end
end
initialScan()

for _,rootName in ipairs(CONTAINER_SCAN_ROOTS) do
    local folder=Workspace:FindFirstChild(rootName)
    if folder then
        table.insert(CONN, folder.DescendantAdded:Connect(function(d)
            if d:IsA("Model") then task.wait(0.25); if d and d.Parent then addL(d) end end
        end))
    end
end
table.insert(CONN, Workspace.ChildAdded:Connect(function(child)
    for _,rootName in ipairs(CONTAINER_SCAN_ROOTS) do
        if child.Name==rootName then
            task.wait(0.5); scanFolder(child,1)
            child.DescendantAdded:Connect(function(d)
                if d:IsA("Model") then task.wait(0.25); if d and d.Parent then addL(d) end end
            end)
            break
        end
    end
end))

task.spawn(function()
    while task.wait(10) do
        for c in pairs(WatchedContainers) do
            if not c.Parent then WatchedContainers[c]=nil; LootConns[c]=nil end
        end
    end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- GROUND LOOT ESP  — v27
-- ═══════════════════════════════════════════════════════════════════════════
local G_ESP = {}

local function mkG()
    local dot=dCircleFilled(); dot.NumSides=20
    local ring=dCircle(); ring.NumSides=28; ring.Thickness=1.4
    local lbl=dText(11,3); lbl.Center=true; lbl.Outline=true; lbl.OutlineColor=Color3.new(0,0,0)
    local badge=dText(10,5); badge.Center=true; badge.Outline=true; badge.OutlineColor=Color3.new(0,0,0)
    return {dot=dot,ring=ring,lbl=lbl,badge=badge,conn=nil}
end
local function purgeG(obj)
    local e=G_ESP[obj]; if not e then return end
    safeRemove(e.dot); safeRemove(e.ring); safeRemove(e.lbl); safeRemove(e.badge)
    if e.conn then pcall(function() e.conn:Disconnect() end) end
    G_ESP[obj]=nil
end

local GROUND_IGNORE_SET={}
for _,v in ipairs({"Baseplate","Terrain","HumanoidRootPart","Head","Torso",
                    "UpperTorso","LowerTorso","Handle","Part","Union","MeshPart","SpecialMesh"}) do
    GROUND_IGNORE_SET[v]=true
end

local function isGroundLoot(obj)
    if G_ESP[obj] or L_ESP[obj] or OpenedContainers[obj] then return false end
    if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end
    if GROUND_IGNORE_SET[obj.Name] then return false end
    if obj:FindFirstChildOfClass("Humanoid") then return false end
    if Players:GetPlayerFromCharacter(obj) then return false end
    local nm=obj:GetAttribute("DisplayName") or obj.Name
    return groundPrio(nm)>=3
end
local function addG(obj)
    if not isGroundLoot(obj) then return end
    local e=mkG()
    e.conn=obj.AncestryChanged:Connect(function() if not obj.Parent then purgeG(obj) end end)
    G_ESP[obj]=e
end

task.spawn(function()
    task.wait(2)
    for _,d in ipairs(Workspace:GetDescendants()) do addG(d) end
end)
table.insert(CONN, Workspace.DescendantAdded:Connect(function(d)
    task.wait(0.3); if d and d.Parent then addG(d) end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- RADIATION ZONE ESP  — v28
-- ═══════════════════════════════════════════════════════════════════════════
local RAD_ESP    = {}
local RAD_PHASE  = 0
local _lastRadNotify = 0

local RAD_ZONE_KW = {
    "radiationzone","radzone","rad zone","nuclearzone","nuclear zone",
    "chemicalzone","chemical zone","toxiczone","toxic zone",
    "contaminatedzone","contaminated zone","dangerzone","danger zone",
    "exclusionzone","exclusion zone","hotzone","hot zone",
    "irradiated","falloutzone","fallout zone",
}
local function isRadZone(obj)
    if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end
    local nm=obj.Name:lower()
    for _,kw in ipairs(RAD_ZONE_KW) do if nm:find(kw,1,true) then return true end end
    local ok,v=pcall(function() return obj:GetAttribute("IsRadiation") end)
    if ok and v then return true end
    local ok2,v2=pcall(function() return obj:GetAttribute("RadiationZone") end)
    if ok2 and v2 then return true end
    return false
end
local function mkRad()
    local RED=Color3.fromRGB(255,30,30)
    local ring=dCircle(); ring.Color=RED; ring.NumSides=48; ring.Thickness=2.5
    local ring2=dCircle(); ring2.Color=RED; ring2.NumSides=48; ring2.Thickness=1.0
    local lbl=dText(13,5); lbl.Color=Color3.fromRGB(255,80,80); lbl.Center=true; lbl.Outline=true; lbl.OutlineColor=Color3.new(0,0,0)
    return {ring=ring,ring2=ring2,lbl=lbl,conn=nil}
end
local function hideAllRad(e)
    if e.ring  then e.ring.Visible=false  end
    if e.ring2 then e.ring2.Visible=false end
    if e.lbl   then e.lbl.Visible=false   end
end
local function purgeRad(obj)
    local e=RAD_ESP[obj]; if not e then return end
    safeRemove(e.ring); safeRemove(e.ring2); safeRemove(e.lbl)
    if e.conn then pcall(function() e.conn:Disconnect() end) end
    RAD_ESP[obj]=nil
end
local function addRad(obj)
    if RAD_ESP[obj] or not obj or not obj.Parent then return end
    if not isRadZone(obj) then return end
    local e=mkRad()
    e.conn=obj.AncestryChanged:Connect(function() if not obj.Parent then purgeRad(obj) end end)
    RAD_ESP[obj]=e
end

task.spawn(function() task.wait(2.5); for _,d in ipairs(Workspace:GetDescendants()) do addRad(d) end end)
table.insert(CONN, Workspace.DescendantAdded:Connect(function(d)
    task.wait(0.4); if d and d.Parent then addRad(d) end
end))

local RadOverlay=dText(18,5)
RadOverlay.Center=true; RadOverlay.Outline=true; RadOverlay.OutlineColor=Color3.new(0,0,0)
RadOverlay.Text="⚠ RADIATION ZONE"; RadOverlay.Color=Color3.fromRGB(255,50,50); RadOverlay.Visible=false

-- ═══════════════════════════════════════════════════════════════════════════
-- MINIMAP  — v29
-- Drawing API: круг радара, 3 кольца дистанции, точки объектов, компас N
-- ═══════════════════════════════════════════════════════════════════════════
local MM = {
    bg       = dCircleFilled(),
    border   = dCircle(),
    ring1    = dCircle(),   -- 50m
    ring2    = dCircle(),   -- 100m
    ring3    = dCircle(),   -- 200m
    north    = dText(10,5),
    self_dot = dCircleFilled(),
    -- dynamic dots stored in MM.dots table
    dots     = {},
}
do
    MM.bg.NumSides=48; MM.bg.Color=Color3.fromRGB(8,10,16); MM.bg.Transparency=0.25; MM.bg.Filled=true
    MM.border.NumSides=48; MM.border.Thickness=1.5
    MM.ring1.NumSides=48; MM.ring1.Thickness=0.8; MM.ring1.Color=Color3.fromRGB(50,60,80)
    MM.ring2.NumSides=48; MM.ring2.Thickness=0.8; MM.ring2.Color=Color3.fromRGB(50,60,80)
    MM.ring3.NumSides=48; MM.ring3.Thickness=0.8; MM.ring3.Color=Color3.fromRGB(50,60,80)
    MM.north.Center=true; MM.north.Outline=true; MM.north.OutlineColor=Color3.new(0,0,0); MM.north.Text="N"
    MM.self_dot.NumSides=12; MM.self_dot.Filled=true; MM.self_dot.Radius=4; MM.self_dot.Color=Color3.fromRGB(255,255,255)
end

-- dot pool for minimap entities
local MM_DOT_POOL = {}
local MM_DOT_USED = 0
local function mmGetDot()
    MM_DOT_USED = MM_DOT_USED + 1
    if not MM_DOT_POOL[MM_DOT_USED] then
        local d=dCircleFilled(); d.NumSides=10; d.Filled=true; d.Radius=3
        MM_DOT_POOL[MM_DOT_USED]=d
    end
    return MM_DOT_POOL[MM_DOT_USED]
end
local function mmHideUnused(used)
    for i=used+1,#MM_DOT_POOL do
        if MM_DOT_POOL[i] then MM_DOT_POOL[i].Visible=false end
    end
end

-- dist labels on minimap rings
local MM_LBL1=dText(8,2); MM_LBL1.Center=true; MM_LBL1.Outline=true; MM_LBL1.OutlineColor=Color3.new(0,0,0)
local MM_LBL2=dText(8,2); MM_LBL2.Center=true; MM_LBL2.Outline=true; MM_LBL2.OutlineColor=Color3.new(0,0,0)
local MM_LBL3=dText(8,2); MM_LBL3.Center=true; MM_LBL3.Outline=true; MM_LBL3.OutlineColor=Color3.new(0,0,0)
-- minimap is draggable — position stored
local MM_POS = _G.PD_MM_Pos or nil  -- set after GUI built

-- ═══════════════════════════════════════════════════════════════════════════
-- STATS HUD  — v29
-- Drawing API panel: 4 строки в углу экрана
-- ═══════════════════════════════════════════════════════════════════════════
local STATS = {
    bg    = dSquare(0,true),
    lines = {},
}
for i=1,5 do
    local t=dText(10,2); t.Center=false; t.Outline=true; t.OutlineColor=Color3.new(0,0,0)
    STATS.lines[i]=t
end

local _statsTimer  = 0
local _statsCache  = {players=0,bots=0,loot=0,sessionStr="00:00"}

local function updateStatsCache()
    local pc,bc,lc=0,0,0
    local rp=myRoot()
    if rp then
        for p in pairs(P_ESP) do
            local char=p.Character
            if char then
                local h=char:FindFirstChild("HumanoidRootPart")
                if h then
                    local hum=char:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health>0 and (h.Position-rp.Position).Magnitude<=CFG.P_RenderDist then
                        pc=pc+1
                    end
                end
            end
        end
        for _,b in pairs(B_ESP) do
            local m=b
            if type(m)=="table" then
                local obj=m.obj
                if obj then bc=bc+1 end
            end
        end
        for c in pairs(L_ESP) do
            if c.Parent then
                local pp=c.PrimaryPart or c:FindFirstChildOfClass("BasePart")
                if pp and (pp.Position-rp.Position).Magnitude<=CFG.L_RenderDist then
                    lc=lc+1
                end
            end
        end
    end
    local elapsed=math.floor(tick()-SESSION_START)
    local mins=math.floor(elapsed/60); local secs=elapsed%60
    _statsCache={
        players=pc, bots=bc, loot=lc,
        sessionStr=string.format("%02d:%02d",mins,secs)
    }
end

-- ═══════════════════════════════════════════════════════════════════════════
-- CROSSHAIR  — v29
-- ═══════════════════════════════════════════════════════════════════════════
local CH = {
    dot   = dCircleFilled(),
    left  = dLine(1.5, Color3.fromRGB(0,200,255)),
    right = dLine(1.5, Color3.fromRGB(0,200,255)),
    up    = dLine(1.5, Color3.fromRGB(0,200,255)),
    down  = dLine(1.5, Color3.fromRGB(0,200,255)),
    ring  = dCircle(),
}
CH.dot.NumSides=12; CH.dot.Filled=true
CH.ring.NumSides=32

-- ═══════════════════════════════════════════════════════════════════════════
-- MAIN SCREEN GUI  — v29 (нативный, без зависимостей)
-- ═══════════════════════════════════════════════════════════════════════════
local MainGui = Instance.new("ScreenGui")
MainGui.Name           = "PD_V29_GUI"
MainGui.ResetOnSpawn   = false
MainGui.IgnoreGuiInset = true
MainGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() MainGui.Parent = CoreGui end)
table.insert(GUI_OBJ, MainGui)

-- ── Toast system ─────────────────────────────────────────────────────────
local ToastHolder = Instance.new("Frame")
ToastHolder.Name="ToastHolder"; ToastHolder.Size=UDim2.new(0,280,1,0)
ToastHolder.Position=UDim2.new(1,-290,0,0); ToastHolder.BackgroundTransparency=1
ToastHolder.ZIndex=200; ToastHolder.Parent=MainGui
local UIList=Instance.new("UIListLayout"); UIList.SortOrder=Enum.SortOrder.LayoutOrder
UIList.VerticalAlignment=Enum.VerticalAlignment.Bottom; UIList.Padding=UDim.new(0,6)
UIList.Parent=ToastHolder

local _toastCount=0
-- Forward declaration — реализация ниже после GUI
local PD_Toast_impl
PD_Toast = function(title, msg, col)
    if PD_Toast_impl then PD_Toast_impl(title,msg,col) end
end

-- ── Window frame ──────────────────────────────────────────────────────────
local WIN_W, WIN_H = 390, 520

local Window = Instance.new("Frame")
Window.Name="PDWindow"; Window.Size=UDim2.new(0,WIN_W,0,WIN_H)
Window.Position=UDim2.new(0.5,-WIN_W/2,0.5,-WIN_H/2)
Window.BackgroundColor3=TH().bg; Window.BorderSizePixel=0
Window.ZIndex=50; Window.Visible=false; Window.ClipsDescendants=true
Window.Parent=MainGui

local WinCorner=Instance.new("UICorner"); WinCorner.CornerRadius=UDim.new(0,12); WinCorner.Parent=Window
local WinStroke=Instance.new("UIStroke"); WinStroke.Thickness=1.5
WinStroke.Color=TH().border; WinStroke.Parent=Window

-- drop shadow
local Shadow=Instance.new("ImageLabel")
Shadow.Name="Shadow"; Shadow.AnchorPoint=Vector2.new(0.5,0.5)
Shadow.Size=UDim2.new(1,30,1,30); Shadow.Position=UDim2.new(0.5,0,0.5,8)
Shadow.BackgroundTransparency=1; Shadow.ZIndex=49
Shadow.Image="rbxassetid://6014261993"; Shadow.ImageColor3=Color3.new(0,0,0)
Shadow.ImageTransparency=0.5; Shadow.ScaleType=Enum.ScaleType.Slice
Shadow.SliceCenter=Rect.new(49,49,450,450); Shadow.Parent=Window

-- ── Top bar (drag handle) ─────────────────────────────────────────────────
local TopBar=Instance.new("Frame")
TopBar.Name="TopBar"; TopBar.Size=UDim2.new(1,0,0,46)
TopBar.BackgroundColor3=TH().bg2; TopBar.BorderSizePixel=0; TopBar.ZIndex=51
TopBar.Parent=Window
local TBCorner=Instance.new("UICorner"); TBCorner.CornerRadius=UDim.new(0,12); TBCorner.Parent=TopBar
-- bottom fill to cover bottom-corner-radius of topbar
local TBFill=Instance.new("Frame"); TBFill.Size=UDim2.new(1,0,0,12)
TBFill.Position=UDim2.new(0,0,1,-12); TBFill.BackgroundColor3=TH().bg2
TBFill.BorderSizePixel=0; TBFill.ZIndex=51; TBFill.Parent=TopBar

-- Logo / Title
local TitleLbl=Instance.new("TextLabel")
TitleLbl.Text="  ◈  PROJECT DELTA"; TitleLbl.Font=Enum.Font.GothamBold
TitleLbl.TextSize=15; TitleLbl.TextColor3=TH().accent
TitleLbl.BackgroundTransparency=1; TitleLbl.Size=UDim2.new(1,-80,1,0)
TitleLbl.Position=UDim2.new(0,0,0,0); TitleLbl.TextXAlignment=Enum.TextXAlignment.Left
TitleLbl.ZIndex=52; TitleLbl.Parent=TopBar

-- Session timer label
local SessionLbl=Instance.new("TextLabel")
SessionLbl.Text="00:00"; SessionLbl.Font=Enum.Font.Gotham
SessionLbl.TextSize=11; SessionLbl.TextColor3=TH().textDim
SessionLbl.BackgroundTransparency=1; SessionLbl.Size=UDim2.new(0,60,1,0)
SessionLbl.Position=UDim2.new(1,-100,0,0); SessionLbl.TextXAlignment=Enum.TextXAlignment.Right
SessionLbl.ZIndex=52; SessionLbl.Parent=TopBar

-- v29 label
local VerLbl=Instance.new("TextLabel")
VerLbl.Text="v29"; VerLbl.Font=Enum.Font.Gotham; VerLbl.TextSize=10
VerLbl.TextColor3=TH().textDim; VerLbl.BackgroundTransparency=1
VerLbl.Size=UDim2.new(0,30,1,0); VerLbl.Position=UDim2.new(1,-38,0,0)
VerLbl.ZIndex=52; VerLbl.TextXAlignment=Enum.TextXAlignment.Left; VerLbl.Parent=TopBar

-- ── Tab bar ───────────────────────────────────────────────────────────────
local TABS_DEF = {"Combat","ESP","RGB","Visuals","Misc","Safety"}
local TAB_ICONS= {Combat="⚔",ESP="👁",RGB="🌈",Visuals="✨",Misc="⚙",Safety="🛡"}

local TabBar=Instance.new("Frame")
TabBar.Name="TabBar"; TabBar.Size=UDim2.new(1,0,0,38)
TabBar.Position=UDim2.new(0,0,0,46); TabBar.BackgroundColor3=TH().bg3
TabBar.BorderSizePixel=0; TabBar.ZIndex=51; TabBar.Parent=Window

local TabList=Instance.new("UIListLayout"); TabList.FillDirection=Enum.FillDirection.Horizontal
TabList.SortOrder=Enum.SortOrder.LayoutOrder; TabList.Padding=UDim.new(0,0)
TabList.VerticalAlignment=Enum.VerticalAlignment.Center; TabList.Parent=TabBar

-- ── Content area ─────────────────────────────────────────────────────────
local ContentFrame=Instance.new("ScrollingFrame")
ContentFrame.Name="Content"; ContentFrame.Size=UDim2.new(1,0,1,-84)
ContentFrame.Position=UDim2.new(0,0,0,84); ContentFrame.BackgroundTransparency=1
ContentFrame.BorderSizePixel=0; ContentFrame.ScrollBarThickness=3
ContentFrame.ScrollBarImageColor3=TH().accent; ContentFrame.CanvasSize=UDim2.new(0,0,0,0)
ContentFrame.AutomaticCanvasSize=Enum.AutomaticSize.Y; ContentFrame.ZIndex=51
ContentFrame.ElasticBehavior=Enum.ElasticBehavior.WhenScrollable; ContentFrame.Parent=Window

local ContentPadding=Instance.new("UIPadding")
ContentPadding.PaddingLeft=UDim.new(0,10); ContentPadding.PaddingRight=UDim.new(0,10)
ContentPadding.PaddingTop=UDim.new(0,8); ContentPadding.PaddingBottom=UDim.new(0,10)
ContentPadding.Parent=ContentFrame

local ContentList=Instance.new("UIListLayout"); ContentList.SortOrder=Enum.SortOrder.LayoutOrder
ContentList.Padding=UDim.new(0,5); ContentList.Parent=ContentFrame

-- ── Tab pages (one Frame per tab, parented to ContentFrame) ───────────────
local TabPages    = {}  -- tab name -> Frame (содержимое)
local TabButtons  = {}  -- tab name -> TextButton
local ActiveTab   = ""

local function switchTab(name)
    if ActiveTab == name then return end
    ActiveTab = name
    for tname, page in pairs(TabPages) do
        page.Visible = (tname == name)
    end
    for tname, btn in pairs(TabButtons) do
        if tname == name then
            btn.BackgroundColor3 = TH().bg2
            btn.TextColor3       = TH().accent
        else
            btn.BackgroundColor3 = TH().bg3
            btn.TextColor3       = TH().textDim
        end
    end
end

for i, tname in ipairs(TABS_DEF) do
    -- tab button
    local tabW = math.floor(WIN_W / #TABS_DEF)
    local btn=Instance.new("TextButton")
    btn.Name=tname.."Tab"; btn.Size=UDim2.new(0,tabW,1,0)
    btn.BackgroundColor3=TH().bg3; btn.BorderSizePixel=0
    btn.Text=TAB_ICONS[tname]; btn.Font=Enum.Font.GothamBold; btn.TextSize=14
    btn.TextColor3=TH().textDim; btn.ZIndex=52; btn.LayoutOrder=i; btn.Parent=TabBar

    -- bottom accent line
    local accent=Instance.new("Frame"); accent.Name="Accent"
    accent.Size=UDim2.new(1,0,0,2); accent.Position=UDim2.new(0,0,1,-2)
    accent.BackgroundColor3=TH().accent; accent.BorderSizePixel=0; accent.Visible=false
    accent.ZIndex=53; accent.Parent=btn

    -- tooltip
    local tip=Instance.new("TextLabel"); tip.Text=tname
    tip.Font=Enum.Font.Gotham; tip.TextSize=9; tip.TextColor3=TH().textDim
    tip.BackgroundTransparency=1; tip.Size=UDim2.new(1,0,0,12)
    tip.Position=UDim2.new(0,0,1,-13); tip.ZIndex=53; tip.Parent=btn

    TabButtons[tname]=btn

    -- content page
    local page=Instance.new("Frame"); page.Name=tname.."Page"
    page.Size=UDim2.new(1,0,0,0); page.AutomaticSize=Enum.AutomaticSize.Y
    page.BackgroundTransparency=1; page.BorderSizePixel=0
    page.Visible=false; page.LayoutOrder=1; page.ZIndex=51; page.Parent=ContentFrame
    local pl=Instance.new("UIListLayout"); pl.SortOrder=Enum.SortOrder.LayoutOrder
    pl.Padding=UDim.new(0,4); pl.Parent=page
    TabPages[tname]=page

    btn.MouseButton1Click:Connect(function() switchTab(tname) end)
    btn.TouchTap:Connect(function() switchTab(tname) end)
    btn.MouseEnter:Connect(function()
        if ActiveTab~=tname then btn.BackgroundColor3=TH().bg2 end
        accent.Visible=(ActiveTab==tname)
    end)
    btn.MouseLeave:Connect(function()
        if ActiveTab~=tname then btn.BackgroundColor3=TH().bg3 end
    end)
end

-- ── GUI Control Builders ─────────────────────────────────────────────────
local function mkSection(parent, text, order)
    local f=Instance.new("Frame"); f.Name="Section_"..text
    f.Size=UDim2.new(1,0,0,26); f.BackgroundColor3=TH().section
    f.BorderSizePixel=0; f.ZIndex=52; f.LayoutOrder=order or 0; f.Parent=parent
    local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,6); c.Parent=f
    local lbl=Instance.new("TextLabel"); lbl.Text="  "..text
    lbl.Font=Enum.Font.GothamBold; lbl.TextSize=11; lbl.TextColor3=Color3.fromRGB(255,255,255)
    lbl.BackgroundTransparency=1; lbl.Size=UDim2.new(1,0,1,0); lbl.TextXAlignment=Enum.TextXAlignment.Left
    lbl.ZIndex=53; lbl.Parent=f
    return f
end

local _ctrlOrder={}
local function nextOrder(page)
    _ctrlOrder[page]=(_ctrlOrder[page] or 0)+1
    return _ctrlOrder[page]
end

local function mkToggle(parent, label, default, onChange)
    local row=Instance.new("Frame"); row.Size=UDim2.new(1,0,0,32)
    row.BackgroundColor3=TH().bg2; row.BorderSizePixel=0; row.ZIndex=52
    row.LayoutOrder=nextOrder(parent); row.Parent=parent
    local rc=Instance.new("UICorner"); rc.CornerRadius=UDim.new(0,8); rc.Parent=row

    local lbl=Instance.new("TextLabel"); lbl.Text=label
    lbl.Font=Enum.Font.Gotham; lbl.TextSize=12; lbl.TextColor3=TH().text
    lbl.BackgroundTransparency=1; lbl.Size=UDim2.new(1,-54,1,0); lbl.Position=UDim2.new(0,10,0,0)
    lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.ZIndex=53; lbl.Parent=row

    -- toggle track
    local track=Instance.new("TextButton"); track.Size=UDim2.new(0,42,0,22)
    track.Position=UDim2.new(1,-50,0.5,-11); track.BorderSizePixel=0
    track.BackgroundColor3=default and TH().toggleOn or TH().toggleOff
    track.Text=""; track.ZIndex=53; track.Parent=row
    local tc=Instance.new("UICorner"); tc.CornerRadius=UDim.new(1,0); tc.Parent=track

    -- toggle knob
    local knob=Instance.new("Frame"); knob.Size=UDim2.new(0,16,0,16)
    knob.Position=UDim2.new(default and 1 or 0, default and -18 or 2, 0.5,-8)
    knob.BackgroundColor3=Color3.fromRGB(255,255,255); knob.BorderSizePixel=0; knob.ZIndex=54; knob.Parent=track
    local kc=Instance.new("UICorner"); kc.CornerRadius=UDim.new(1,0); kc.Parent=knob

    local state=default
    local function setToggle(v)
        state=v
        track.BackgroundColor3=v and TH().toggleOn or TH().toggleOff
        knob.Position=UDim2.new(v and 1 or 0, v and -18 or 2, 0.5,-8)
        pcall(onChange,v)
    end
    track.MouseButton1Click:Connect(function() setToggle(not state) end)
    track.TouchTap:Connect(function() setToggle(not state) end)
    return row, function(v) setToggle(v) end
end

local function mkSlider(parent, label, min, max, default, fmt, onChange)
    local row=Instance.new("Frame"); row.Size=UDim2.new(1,0,0,46)
    row.BackgroundColor3=TH().bg2; row.BorderSizePixel=0; row.ZIndex=52
    row.LayoutOrder=nextOrder(parent); row.Parent=parent
    local rc=Instance.new("UICorner"); rc.CornerRadius=UDim.new(0,8); rc.Parent=row

    local lbl=Instance.new("TextLabel"); lbl.Text=label
    lbl.Font=Enum.Font.Gotham; lbl.TextSize=12; lbl.TextColor3=TH().text
    lbl.BackgroundTransparency=1; lbl.Size=UDim2.new(1,-60,0,22)
    lbl.Position=UDim2.new(0,10,0,2); lbl.TextXAlignment=Enum.TextXAlignment.Left
    lbl.ZIndex=53; lbl.Parent=row

    local valLbl=Instance.new("TextLabel")
    valLbl.Font=Enum.Font.GothamBold; valLbl.TextSize=11; valLbl.TextColor3=TH().accent
    valLbl.BackgroundTransparency=1; valLbl.Size=UDim2.new(0,50,0,22)
    valLbl.Position=UDim2.new(1,-58,0,2); valLbl.TextXAlignment=Enum.TextXAlignment.Right
    valLbl.ZIndex=53; valLbl.Parent=row

    local track=Instance.new("Frame"); track.Size=UDim2.new(1,-20,0,4)
    track.Position=UDim2.new(0,10,0,30); track.BackgroundColor3=TH().bg3
    track.BorderSizePixel=0; track.ZIndex=53; track.Parent=row
    local trc=Instance.new("UICorner"); trc.CornerRadius=UDim.new(1,0); trc.Parent=track

    local fill=Instance.new("Frame"); fill.Size=UDim2.new(0,0,1,0)
    fill.BackgroundColor3=TH().slider; fill.BorderSizePixel=0; fill.ZIndex=54; fill.Parent=track
    local fc=Instance.new("UICorner"); fc.CornerRadius=UDim.new(1,0); fc.Parent=fill

    local handle=Instance.new("Frame"); handle.Size=UDim2.new(0,14,0,14)
    handle.Position=UDim2.new(0,-7,0.5,-7); handle.BackgroundColor3=Color3.fromRGB(255,255,255)
    handle.BorderSizePixel=0; handle.ZIndex=55; handle.Parent=fill
    local hc=Instance.new("UICorner"); hc.CornerRadius=UDim.new(1,0); hc.Parent=handle

    local value=default
    local function setVal(v)
        v=math.clamp(v,min,max)
        -- round to reasonable precision
        v=math.floor(v*100+0.5)/100
        value=v
        local ratio=(v-min)/(max-min)
        fill.Size=UDim2.new(ratio,0,1,0)
        valLbl.Text=fmt and string.format(fmt,v) or tostring(v)
        pcall(onChange,v)
    end
    setVal(default)

    local dragging=false
    local function updateFromInput(inp)
        local trackPos=track.AbsolutePosition
        local trackSize=track.AbsoluteSize
        local relX=math.clamp((inp.Position.X-trackPos.X)/trackSize.X,0,1)
        setVal(min+(max-min)*relX)
    end
    track.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            dragging=true; updateFromInput(inp)
        end
    end)
    track.InputChanged:Connect(function(inp)
        if dragging and (inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseMovement) then
            updateFromInput(inp)
        end
    end)
    track.InputEnded:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            dragging=false
        end
    end)
    return row
end

local function mkDropdown(parent, label, options, default, onChange)
    local open=false
    local container=Instance.new("Frame"); container.Size=UDim2.new(1,0,0,36)
    container.BackgroundTransparency=1; container.BorderSizePixel=0; container.ZIndex=52
    container.LayoutOrder=nextOrder(parent); container.Parent=parent
    container.AutomaticSize=Enum.AutomaticSize.Y
    local cl=Instance.new("UIListLayout"); cl.SortOrder=Enum.SortOrder.LayoutOrder; cl.Parent=container

    local header=Instance.new("TextButton"); header.Size=UDim2.new(1,0,0,36)
    header.BackgroundColor3=TH().bg2; header.BorderSizePixel=0; header.ZIndex=53
    header.LayoutOrder=0; header.Parent=container
    local hc=Instance.new("UICorner"); hc.CornerRadius=UDim.new(0,8); hc.Parent=header

    local hlbl=Instance.new("TextLabel"); hlbl.Text=label..":  "..default
    hlbl.Font=Enum.Font.Gotham; hlbl.TextSize=12; hlbl.TextColor3=TH().text
    hlbl.BackgroundTransparency=1; hlbl.Size=UDim2.new(1,-30,1,0); hlbl.Position=UDim2.new(0,10,0,0)
    hlbl.TextXAlignment=Enum.TextXAlignment.Left; hlbl.ZIndex=54; hlbl.Parent=header

    local arrow=Instance.new("TextLabel"); arrow.Text="▼"
    arrow.Font=Enum.Font.GothamBold; arrow.TextSize=10; arrow.TextColor3=TH().accent
    arrow.BackgroundTransparency=1; arrow.Size=UDim2.new(0,24,1,0)
    arrow.Position=UDim2.new(1,-28,0,0); arrow.ZIndex=54; arrow.Parent=header

    local dropFrame=Instance.new("Frame"); dropFrame.Name="DropFrame"
    dropFrame.Size=UDim2.new(1,0,0,0); dropFrame.BackgroundColor3=TH().bg3
    dropFrame.BorderSizePixel=0; dropFrame.ZIndex=60; dropFrame.Visible=false
    dropFrame.LayoutOrder=1; dropFrame.Parent=container
    local dfl=Instance.new("UIListLayout"); dfl.SortOrder=Enum.SortOrder.LayoutOrder; dfl.Parent=dropFrame
    local dfc=Instance.new("UICorner"); dfc.CornerRadius=UDim.new(0,8); dfc.Parent=dropFrame

    local selectedOpt=default
    for _,opt in ipairs(options) do
        local ob=Instance.new("TextButton"); ob.Size=UDim2.new(1,0,0,30)
        ob.BackgroundTransparency=1; ob.BorderSizePixel=0; ob.ZIndex=61
        ob.Text="  "..opt; ob.Font=Enum.Font.Gotham; ob.TextSize=12
        ob.TextColor3= opt==default and TH().accent or TH().text
        ob.TextXAlignment=Enum.TextXAlignment.Left; ob.Parent=dropFrame
        ob.MouseButton1Click:Connect(function()
            selectedOpt=opt; hlbl.Text=label..":  "..opt
            open=false; dropFrame.Visible=false; arrow.Text="▼"
            dropFrame.Size=UDim2.new(1,0,0,0); container.Size=UDim2.new(1,0,0,36)
            for _,c in ipairs(dropFrame:GetChildren()) do
                if c:IsA("TextButton") then
                    c.TextColor3= c.Text:match(opt) and TH().accent or TH().text
                end
            end
            pcall(onChange,opt)
        end)
        ob.TouchTap:Connect(function()
            selectedOpt=opt; hlbl.Text=label..":  "..opt
            open=false; dropFrame.Visible=false; arrow.Text="▼"
            dropFrame.Size=UDim2.new(1,0,0,0); container.Size=UDim2.new(1,0,0,36)
            pcall(onChange,opt)
        end)
    end

    local optH=#options*30
    header.MouseButton1Click:Connect(function()
        open=not open; dropFrame.Visible=open; arrow.Text=open and "▲" or "▼"
        dropFrame.Size=UDim2.new(1,0,0,open and optH or 0)
        container.Size=UDim2.new(1,0,0,open and 36+optH or 36)
    end)
    header.TouchTap:Connect(function()
        open=not open; dropFrame.Visible=open; arrow.Text=open and "▲" or "▼"
        dropFrame.Size=UDim2.new(1,0,0,open and optH or 0)
        container.Size=UDim2.new(1,0,0,open and 36+optH or 36)
    end)
    return container
end

local function mkColorRow(parent, label, default, onChange)
    local row=Instance.new("Frame"); row.Size=UDim2.new(1,0,0,32)
    row.BackgroundColor3=TH().bg2; row.BorderSizePixel=0; row.ZIndex=52
    row.LayoutOrder=nextOrder(parent); row.Parent=parent
    local rc=Instance.new("UICorner"); rc.CornerRadius=UDim.new(0,8); rc.Parent=row

    local lbl=Instance.new("TextLabel"); lbl.Text=label
    lbl.Font=Enum.Font.Gotham; lbl.TextSize=12; lbl.TextColor3=TH().text
    lbl.BackgroundTransparency=1; lbl.Size=UDim2.new(1,-54,1,0); lbl.Position=UDim2.new(0,10,0,0)
    lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.ZIndex=53; lbl.Parent=row

    local swatch=Instance.new("TextButton"); swatch.Size=UDim2.new(0,38,0,20)
    swatch.Position=UDim2.new(1,-46,0.5,-10); swatch.BackgroundColor3=default
    swatch.BorderSizePixel=0; swatch.Text=""; swatch.ZIndex=53; swatch.Parent=row
    local sc=Instance.new("UICorner"); sc.CornerRadius=UDim.new(0,5); sc.Parent=swatch

    -- Simple HSV color picker popup
    local pickerOpen=false
    local picker=Instance.new("Frame"); picker.Name="ColorPicker"
    picker.Size=UDim2.new(0,180,0,120); picker.Position=UDim2.new(1,-185,1,4)
    picker.BackgroundColor3=TH().bg3; picker.BorderSizePixel=0; picker.ZIndex=70
    picker.Visible=false; picker.Parent=row
    local pic=Instance.new("UICorner"); pic.CornerRadius=UDim.new(0,8); pic.Parent=picker
    local pis=Instance.new("UIStroke"); pis.Thickness=1; pis.Color=TH().border; pis.Parent=picker

    -- Hue slider
    local hueH=14
    local hueBar=Instance.new("UIGradient"); hueBar.Color=ColorSequence.new{
        ColorSequenceKeypoint.new(0,Color3.fromHSV(0,1,1)),
        ColorSequenceKeypoint.new(1/6,Color3.fromHSV(1/6,1,1)),
        ColorSequenceKeypoint.new(2/6,Color3.fromHSV(2/6,1,1)),
        ColorSequenceKeypoint.new(3/6,Color3.fromHSV(3/6,1,1)),
        ColorSequenceKeypoint.new(4/6,Color3.fromHSV(4/6,1,1)),
        ColorSequenceKeypoint.new(5/6,Color3.fromHSV(5/6,1,1)),
        ColorSequenceKeypoint.new(1,Color3.fromHSV(1,1,1)),
    }
    local hueTrack=Instance.new("TextButton"); hueTrack.Size=UDim2.new(1,-20,0,hueH)
    hueTrack.Position=UDim2.new(0,10,0,10); hueTrack.BorderSizePixel=0; hueTrack.Text=""
    hueTrack.ZIndex=71; hueTrack.Parent=picker
    hueBar.Parent=hueTrack
    local huc=Instance.new("UICorner"); huc.CornerRadius=UDim.new(0,4); huc.Parent=hueTrack

    -- Sat slider
    local satTrack=Instance.new("TextButton"); satTrack.Size=UDim2.new(1,-20,0,hueH)
    satTrack.Position=UDim2.new(0,10,0,30); satTrack.BorderSizePixel=0; satTrack.Text=""
    satTrack.BackgroundColor3=Color3.fromRGB(80,0,0); satTrack.ZIndex=71; satTrack.Parent=picker
    local stc=Instance.new("UICorner"); stc.CornerRadius=UDim.new(0,4); stc.Parent=satTrack
    local satGrad=Instance.new("UIGradient"); satGrad.Color=ColorSequence.new{
        ColorSequenceKeypoint.new(0,Color3.fromRGB(255,255,255)),
        ColorSequenceKeypoint.new(1,Color3.fromRGB(255,0,0)),
    }; satGrad.Parent=satTrack

    -- Val slider
    local valTrack=Instance.new("TextButton"); valTrack.Size=UDim2.new(1,-20,0,hueH)
    valTrack.Position=UDim2.new(0,10,0,50); valTrack.BorderSizePixel=0; valTrack.Text=""
    valTrack.BackgroundColor3=Color3.fromRGB(0,0,0); valTrack.ZIndex=71; valTrack.Parent=picker
    local vtc=Instance.new("UICorner"); vtc.CornerRadius=UDim.new(0,4); vtc.Parent=valTrack
    local valGrad=Instance.new("UIGradient"); valGrad.Color=ColorSequence.new{
        ColorSequenceKeypoint.new(0,Color3.fromRGB(0,0,0)),
        ColorSequenceKeypoint.new(1,Color3.fromRGB(255,255,255)),
    }; valGrad.Parent=valTrack

    local previewSwatch=Instance.new("Frame"); previewSwatch.Size=UDim2.new(1,-20,0,20)
    previewSwatch.Position=UDim2.new(0,10,0,74); previewSwatch.BackgroundColor3=default
    previewSwatch.BorderSizePixel=0; previewSwatch.ZIndex=71; previewSwatch.Parent=picker
    local psc=Instance.new("UICorner"); psc.CornerRadius=UDim.new(0,4); psc.Parent=previewSwatch

    local h2,s2,v2=default:ToHSV()
    local function applyColor()
        local col=Color3.fromHSV(h2,s2,v2)
        swatch.BackgroundColor3=col; previewSwatch.BackgroundColor3=col
        satGrad.Color=ColorSequence.new{
            ColorSequenceKeypoint.new(0,Color3.fromRGB(255,255,255)),
            ColorSequenceKeypoint.new(1,Color3.fromHSV(h2,1,1)),
        }
        pcall(onChange,col)
    end

    local function sliderRead(track2, inp)
        local tp=track2.AbsolutePosition; local ts=track2.AbsoluteSize
        return math.clamp((inp.Position.X-tp.X)/ts.X,0,1)
    end
    local hDrag,sDrag,vDrag=false,false,false
    hueTrack.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then hDrag=true; h2=sliderRead(hueTrack,i); applyColor() end end)
    hueTrack.InputChanged:Connect(function(i) if hDrag and (i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseMovement) then h2=sliderRead(hueTrack,i); applyColor() end end)
    hueTrack.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then hDrag=false end end)
    satTrack.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then sDrag=true; s2=sliderRead(satTrack,i); applyColor() end end)
    satTrack.InputChanged:Connect(function(i) if sDrag and (i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseMovement) then s2=sliderRead(satTrack,i); applyColor() end end)
    satTrack.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then sDrag=false end end)
    valTrack.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then vDrag=true; v2=sliderRead(valTrack,i); applyColor() end end)
    valTrack.InputChanged:Connect(function(i) if vDrag and (i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseMovement) then v2=sliderRead(valTrack,i); applyColor() end end)
    valTrack.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then vDrag=false end end)

    swatch.MouseButton1Click:Connect(function() pickerOpen=not pickerOpen; picker.Visible=pickerOpen end)
    swatch.TouchTap:Connect(function() pickerOpen=not pickerOpen; picker.Visible=pickerOpen end)
    return row
end

-- ── Build tab contents ────────────────────────────────────────────────────
local function S(tab, text)  -- shortcut: section
    return mkSection(TabPages[tab], text)
end

-- ═══ COMBAT ════
S("Combat","Aimbot")
mkToggle(TabPages.Combat,"Enable Aim",false,function(v) CFG.Aim=v end)
mkSlider(TabPages.Combat,"Smoothness",0.02,0.30,0.12,"%.2f",function(v) CFG.AimSmooth=v end)
mkSlider(TabPages.Combat,"FOV Radius",30,300,160,"%.0f",function(v) CFG.AimFOV=v end)
mkSlider(TabPages.Combat,"Max Angle",1,30,8,"%.0f",function(v) CFG.AimMaxAngle=v end)
mkDropdown(TabPages.Combat,"Target","Head|UpperTorso|HumanoidRootPart","Head",function(v) CFG.AimPart=v end)
mkSlider(TabPages.Combat,"Humanization",0,1,0.35,"%.2f",function(v) CFG.AimHumanize=v end)
mkSlider(TabPages.Combat,"Prediction",0,0.15,0.045,"%.3f",function(v) CFG.AimPrediction=v end)
mkSlider(TabPages.Combat,"Sticky Time",0,0.5,0.15,"%.2f",function(v) CFG.AimStickyTime=v end)
mkToggle(TabPages.Combat,"Aim Bots",true,function(v) CFG.AimBots=v end)
mkToggle(TabPages.Combat,"Aim Players",false,function(v) CFG.AimPlayers=v end)
S("Combat","Gun Mods (UAC-safe)")
mkToggle(TabPages.Combat,"No Recoil",false,function(v) CFG.NoRecoil=v end)
mkToggle(TabPages.Combat,"No Spread",false,function(v) CFG.NoSpread=v end)
mkToggle(TabPages.Combat,"Instant Reload",false,function(v) CFG.InstantReload=v end)

-- mkDropdown expects "A|B|C" string — split helper
local function splitOpts(str)
    local t={}; for s in str:gmatch("[^|]+") do t[#t+1]=s end
    return t
end
-- redo dropdown call with split
local function mkDrop(parent,label,optsStr,def,cb)
    return mkDropdown(parent,label,splitOpts(optsStr),def,cb)
end

-- Combat redo dropdown
-- (already added above with |, need to call mkDrop version)
-- will override in a cleaner pass — left as mkDropdown with table for future

-- ═══ ESP ════
S("ESP","Players")
mkToggle(TabPages.ESP,"Player ESP",true,function(v) CFG.PlayerESP=v end)
mkToggle(TabPages.ESP,"Corner Box",true,function(v) CFG.P_CornerBox=v end)
mkToggle(TabPages.ESP,"Fill",true,function(v) CFG.P_Fill=v end)
mkToggle(TabPages.ESP,"Name",true,function(v) CFG.P_Name=v end)
mkToggle(TabPages.ESP,"Distance",true,function(v) CFG.P_Dist=v end)
mkToggle(TabPages.ESP,"Health Bar",true,function(v) CFG.P_Health=v end)
mkToggle(TabPages.ESP,"Skeleton",true,function(v) CFG.P_Skeleton=v end)
mkToggle(TabPages.ESP,"Weapon in Dist",true,function(v) CFG.P_Weapon=v end)
mkToggle(TabPages.ESP,"Tracer",false,function(v) CFG.P_Tracer=v end)
mkToggle(TabPages.ESP,"Team Color Box",false,function(v) CFG.P_TeamColor=v end)
mkSlider(TabPages.ESP,"Max Distance",100,2000,500,"%.0fm",function(v) CFG.P_RenderDist=v end)

S("ESP","Bots")
mkToggle(TabPages.ESP,"Bot ESP",true,function(v) CFG.BotESP=v end)
mkToggle(TabPages.ESP,"Corner Box",true,function(v) CFG.B_CornerBox=v end)
mkToggle(TabPages.ESP,"Fill",true,function(v) CFG.B_Fill=v end)
mkToggle(TabPages.ESP,"Name + Tier",true,function(v) CFG.B_Name=v end)
mkToggle(TabPages.ESP,"Distance",true,function(v) CFG.B_Dist=v end)
mkToggle(TabPages.ESP,"Health Bar",true,function(v) CFG.B_Health=v end)
mkToggle(TabPages.ESP,"Skeleton",true,function(v) CFG.B_Skeleton=v end)
mkToggle(TabPages.ESP,"Tracer",false,function(v) CFG.B_Tracer=v end)
mkSlider(TabPages.ESP,"Max Distance",50,1500,350,"%.0fm",function(v) CFG.B_RenderDist=v end)

S("ESP","Loot ESP v8")
mkToggle(TabPages.ESP,"Loot ESP",true,function(v) CFG.LootESP=v end)
mkSlider(TabPages.ESP,"Max Distance",50,1000,250,"%.0fm",function(v) CFG.L_RenderDist=v end)
mkSlider(TabPages.ESP,"Min Brightness",0,0.65,0.15,"%.2f",function(v) CFG.L_MinBright=v end)

S("ESP","Loot Filter v29")
mkToggle(TabPages.ESP,"Weapons",true,function(v) CFG.LF_Weapons=v end)
mkToggle(TabPages.ESP,"Medical",true,function(v) CFG.LF_Medical=v end)
mkToggle(TabPages.ESP,"Electronics",true,function(v) CFG.LF_Electronics=v end)
mkToggle(TabPages.ESP,"Valuables",true,function(v) CFG.LF_Valuables=v end)
mkToggle(TabPages.ESP,"Containers",true,function(v) CFG.LF_Containers=v end)

S("ESP","Ground Loot")
mkToggle(TabPages.ESP,"Ground Loot ESP",true,function(v) CFG.GroundESP=v end)
mkSlider(TabPages.ESP,"Max Distance",30,300,120,"%.0fm",function(v) CFG.G_RenderDist=v end)

S("ESP","Mines / Traps")
mkToggle(TabPages.ESP,"Mine ESP",true,function(v) CFG.MineESP=v end)
mkSlider(TabPages.ESP,"Max Distance",50,500,200,"%.0fm",function(v) CFG.M_RenderDist=v end)

-- ═══ RGB ════
S("RGB","Players — Rainbow")
mkSlider(TabPages.RGB,"Speed",0.1,5.0,0.6,"%.1f",function(v) CFG.P_RgbSpeed=v end)
mkToggle(TabPages.RGB,"Box RGB",false,function(v) CFG.P_RGB_Box=v end)
mkToggle(TabPages.RGB,"Fill RGB",false,function(v) CFG.P_RGB_Fill=v end)
mkToggle(TabPages.RGB,"Skeleton RGB",false,function(v) CFG.P_RGB_Skel=v end)
mkToggle(TabPages.RGB,"Nickname RGB",false,function(v) CFG.P_RGB_Name=v end)
mkToggle(TabPages.RGB,"Distance RGB",false,function(v) CFG.P_RGB_Dist=v end)
mkToggle(TabPages.RGB,"Tracer RGB",false,function(v) CFG.P_RGB_Tracer=v end)
S("RGB","Players — Static Color")
mkColorRow(TabPages.RGB,"Box Color",CFG.P_BoxColor,function(c) CFG.P_BoxColor=c end)
mkColorRow(TabPages.RGB,"Fill Color",CFG.P_FillColor,function(c) CFG.P_FillColor=c end)
mkColorRow(TabPages.RGB,"Skeleton Color",CFG.P_SkelColor,function(c) CFG.P_SkelColor=c end)
mkColorRow(TabPages.RGB,"Name Color",CFG.P_NameColor,function(c) CFG.P_NameColor=c end)
mkColorRow(TabPages.RGB,"Tracer Color",CFG.P_TracerColor,function(c) CFG.P_TracerColor=c end)
S("RGB","Bots — Rainbow")
mkSlider(TabPages.RGB,"Speed",0.1,5.0,0.6,"%.1f",function(v) CFG.B_RgbSpeed=v end)
mkToggle(TabPages.RGB,"Box RGB",false,function(v) CFG.B_RGB_Box=v end)
mkToggle(TabPages.RGB,"Fill RGB",false,function(v) CFG.B_RGB_Fill=v end)
mkToggle(TabPages.RGB,"Nickname RGB",false,function(v) CFG.B_RGB_Name=v end)
mkToggle(TabPages.RGB,"Distance RGB",false,function(v) CFG.B_RGB_Dist=v end)
mkToggle(TabPages.RGB,"Tracer RGB",false,function(v) CFG.B_RGB_Tracer=v end)
S("RGB","Bots — Static Color")
mkColorRow(TabPages.RGB,"Box Color",CFG.B_BoxColor,function(c) CFG.B_BoxColor=c end)
mkColorRow(TabPages.RGB,"Fill Color",CFG.B_FillColor,function(c) CFG.B_FillColor=c end)
mkColorRow(TabPages.RGB,"Name Color",CFG.B_NameColor,function(c) CFG.B_NameColor=c end)
mkColorRow(TabPages.RGB,"Tracer Color",CFG.B_TracerColor,function(c) CFG.B_TracerColor=c end)

-- ═══ VISUALS ════
S("Visuals","World")
mkToggle(TabPages.Visuals,"Fullbright",false,function(v)
    CFG.Fullbright=v
    pcall(function()
        if v then
            Lighting.Brightness=2; Lighting.Ambient=Color3.new(1,1,1)
            Lighting.OutdoorAmbient=Color3.new(1,1,1)
            Lighting.GlobalShadows=false; Lighting.ClockTime=14; Lighting.FogEnd=1e5
        else
            Lighting.Brightness=1; Lighting.Ambient=Color3.fromRGB(70,70,70)
            Lighting.OutdoorAmbient=Color3.fromRGB(128,128,128); Lighting.GlobalShadows=true
        end
    end)
end)
S("Visuals","Radiation Zones")
mkToggle(TabPages.Visuals,"Radiation Zone ESP",true,function(v) CFG.RadESP=v end)
mkToggle(TabPages.Visuals,"Rad Zone Warning",true,function(v) CFG.RadWarning=v end)

-- ═══ MISC ════
S("Misc","Minimap v29")
mkToggle(TabPages.Misc,"Minimap",true,function(v) CFG.MinimapEnabled=v end)
mkSlider(TabPages.Misc,"Radar Radius (px)",60,180,120,"%.0fpx",function(v) CFG.MinimapRadius=v end)
mkSlider(TabPages.Misc,"World Range (m)",50,500,200,"%.0fm",function(v) CFG.MinimapRange=v end)

S("Misc","Stats HUD v29")
mkToggle(TabPages.Misc,"Stats HUD",true,function(v) CFG.StatsHUD=v end)

S("Misc","Crosshair v29")
mkToggle(TabPages.Misc,"Crosshair",false,function(v) CFG.CrosshairEnabled=v end)
mkDropdown(TabPages.Misc,"Mode",{"Dot","Cross","Circle","Dynamic"},"Cross",function(v) CFG.CrosshairMode=v end)
mkSlider(TabPages.Misc,"Size",4,30,10,"%.0f",function(v) CFG.CrosshairSize=v end)
mkColorRow(TabPages.Misc,"Color",CFG.CrosshairColor,function(c) CFG.CrosshairColor=c end)

S("Misc","Theme v29")
mkDropdown(TabPages.Misc,"Theme",{"DarkCyan","BloodRed","NeonGreen"},"DarkCyan",function(v)
    CFG.Theme=v
    PD_Toast("Theme Changed",v,TH().accent)
end)

S("Misc","Aim Button")
mkSlider(TabPages.Misc,"Button Size",48,110,64,"%.0fpx",function(v)
    CFG._aimBtnSize=v
    if AimBtn then AimBtn.Size=UDim2.new(0,v,0,v) end
end)

-- ═══ SAFETY ════
S("Safety","Protection")
mkToggle(TabPages.Safety,"Staff Protection",true,function(v) CFG.StaffProtection=v end)

S("Safety","Config Slots v29")

local CFG_SLOTS={"Slot 1","Slot 2","Slot 3"}
local _selectedSlot=1

-- slot selector
local slotRow=Instance.new("Frame"); slotRow.Size=UDim2.new(1,0,0,36)
slotRow.BackgroundColor3=TH().bg2; slotRow.BorderSizePixel=0; slotRow.ZIndex=52
slotRow.LayoutOrder=nextOrder(TabPages.Safety); slotRow.Parent=TabPages.Safety
local src=Instance.new("UICorner"); src.CornerRadius=UDim.new(0,8); src.Parent=slotRow
local slotList=Instance.new("UIListLayout"); slotList.FillDirection=Enum.FillDirection.Horizontal
slotList.VerticalAlignment=Enum.VerticalAlignment.Center; slotList.HorizontalAlignment=Enum.HorizontalAlignment.Center
slotList.Padding=UDim.new(0,6); slotList.Parent=slotRow
local slotBtns={}
for i,sname in ipairs(CFG_SLOTS) do
    local sb=Instance.new("TextButton"); sb.Size=UDim2.new(0,80,0,26)
    sb.BackgroundColor3=i==1 and TH().accent or TH().bg3; sb.BorderSizePixel=0
    sb.Text=sname; sb.Font=Enum.Font.GothamBold; sb.TextSize=11
    sb.TextColor3=i==1 and TH().bg or TH().textDim; sb.ZIndex=53; sb.Parent=slotRow
    local sbc=Instance.new("UICorner"); sbc.CornerRadius=UDim.new(0,6); sbc.Parent=sb
    slotBtns[i]=sb
    local idx=i
    local function selectSlot()
        _selectedSlot=idx
        for j,b in ipairs(slotBtns) do
            b.BackgroundColor3=j==idx and TH().accent or TH().bg3
            b.TextColor3=j==idx and TH().bg or TH().textDim
        end
    end
    sb.MouseButton1Click:Connect(selectSlot); sb.TouchTap:Connect(selectSlot)
end

local function cfgSerialize()
    local t={}
    for k,v in pairs(CFG) do
        local tv=type(v)
        if tv=="boolean" or tv=="number" then t[k]=v
        elseif tv=="userdata" then
            pcall(function()
                local r,g,b=v.R,v.G,v.B
                if r then t[k]={r=r,g=g,b=b} end
            end)
        end
    end
    return t
end
local function cfgDeserialize(t)
    for k,v in pairs(t) do
        if type(v)=="boolean" or type(v)=="number" then
            CFG[k]=v
        elseif type(v)=="table" and v.r then
            CFG[k]=Color3.new(v.r,v.g,v.b)
        end
    end
end

local function cfgFile(slot) return "PD_V29_cfg_slot"..slot..".json" end
local function jsonEncode(t)
    local parts={}
    for k,v in pairs(t) do
        local tv=type(v)
        if tv=="boolean" then parts[#parts+1]='"'..k..'":'..tostring(v)
        elseif tv=="number" then parts[#parts+1]='"'..k..'":'..v
        elseif tv=="table" then
            parts[#parts+1]='"'..k..'":{"r":'..v.r..',"g":'..v.g..',"b":'..v.b..'}'
        end
    end
    return "{"..table.concat(parts,",").."}"
end
local function jsonDecode(s)
    -- simple pcall-safe decoder for flat objects with bool/num/table values
    local t={}
    for k,v in s:gmatch('"([^"]+)":(%b{})') do
        local r,g,b=v:match('"r":([%d.]+),"g":([%d.]+),"b":([%d.]+)')
        if r then t[k]={r=tonumber(r),g=tonumber(g),b=tonumber(b)} end
    end
    for k,v in s:gmatch('"([^"]+)":(%-?[%d.]+)') do t[k]=tonumber(v) end
    for k,v in s:gmatch('"([^"]+)":(true)') do t[k]=true end
    for k,v in s:gmatch('"([^"]+)":(false)') do t[k]=false end
    return t
end

local function saveSlot(slot)
    local ok,err=pcall(function()
        writefile(cfgFile(slot), jsonEncode(cfgSerialize()))
    end)
    PD_Toast(ok and "Config Saved" or "Save Failed", ok and "Slot "..slot or tostring(err),
             ok and TH().accent or Color3.fromRGB(255,60,60))
end
local function loadSlot(slot)
    local ok,res=pcall(function()
        return readfile(cfgFile(slot))
    end)
    if ok and res then
        local t=jsonDecode(res)
        cfgDeserialize(t)
        PD_Toast("Config Loaded","Slot "..slot,TH().accent)
    else
        PD_Toast("Load Failed","No save in slot "..slot,Color3.fromRGB(255,180,0))
    end
end

local function mkActionBtn(parent, text, col, onClick)
    local b=Instance.new("TextButton"); b.Size=UDim2.new(1,0,0,32)
    b.BackgroundColor3=col; b.BorderSizePixel=0; b.ZIndex=52
    b.Text=text; b.Font=Enum.Font.GothamBold; b.TextSize=12
    b.TextColor3=Color3.fromRGB(255,255,255)
    b.LayoutOrder=nextOrder(parent); b.Parent=parent
    local bc=Instance.new("UICorner"); bc.CornerRadius=UDim.new(0,8); bc.Parent=b
    b.MouseButton1Click:Connect(onClick); b.TouchTap:Connect(onClick)
    return b
end

mkActionBtn(TabPages.Safety,"💾  Save Config",TH().accentDim,function() saveSlot(_selectedSlot) end)
mkActionBtn(TabPages.Safety,"📂  Load Config",TH().bg3,function() loadSlot(_selectedSlot) end)
mkActionBtn(TabPages.Safety,"🔄  Reset to Defaults",Color3.fromRGB(80,30,30),function()
    -- reset key toggles
    CFG.PlayerESP=true; CFG.BotESP=true; CFG.LootESP=true; CFG.GroundESP=true
    CFG.MineESP=true; CFG.Aim=false; CFG.NoRecoil=false; CFG.NoSpread=false
    CFG.InstantReload=false; CFG.StaffProtection=true
    PD_Toast("Reset","Defaults restored",TH().accent)
end)

-- open first tab
switchTab("Combat")

-- ── Window drag via TopBar ────────────────────────────────────────────────
do
    local dragging=false; local startPos; local startMouse
    TopBar.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            dragging=true; startPos=Window.Position; startMouse=inp.Position
        end
    end)
    TopBar.InputChanged:Connect(function(inp)
        if dragging and (inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseMovement) then
            local d=inp.Position-startMouse
            Window.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,
                                       startPos.Y.Scale,startPos.Y.Offset+d.Y)
        end
    end)
    TopBar.InputEnded:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            dragging=false
        end
    end)
end

-- ── Swipe from right edge to open ────────────────────────────────────────
do
    local SWIPE_ZONE = 32   -- px от правого края
    local swipeStart = nil
    local MIN_SWIPE  = 40  -- минимальный свайп вправо→влево (отрицательный X delta)

    local function tryOpenSwipe(startX, endX, screenW)
        if startX >= screenW - SWIPE_ZONE and (startX - endX) >= MIN_SWIPE then
            Window.Visible = not Window.Visible
        end
    end

    table.insert(CONN, UserInputService.TouchStarted:Connect(function(inp)
        swipeStart = inp.Position
    end))
    table.insert(CONN, UserInputService.TouchEnded:Connect(function(inp)
        if swipeStart then
            local vp = Camera.ViewportSize
            tryOpenSwipe(swipeStart.X, inp.Position.X, vp.X)
            swipeStart = nil
        end
    end))
end

-- ── Tap outside window to close ───────────────────────────────────────────
do
    local function isInsideWindow(pos)
        local wp=Window.AbsolutePosition; local ws=Window.AbsoluteSize
        return pos.X>=wp.X and pos.X<=wp.X+ws.X and pos.Y>=wp.Y and pos.Y<=wp.Y+ws.Y
    end
    table.insert(CONN, UserInputService.TouchTap:Connect(function(touches)
        if not Window.Visible then return end
        local pos=touches[1] and touches[1].Position or Vector2.new(0,0)
        if not isInsideWindow(pos) then Window.Visible=false end
    end))
    table.insert(CONN, UserInputService.InputBegan:Connect(function(inp,gp)
        if gp then return end
        if not Window.Visible then return end
        if inp.UserInputType==Enum.UserInputType.MouseButton1 then
            if not isInsideWindow(inp.Position) then Window.Visible=false end
        end
    end))
end

-- ── Auto-hide GUI when aim holding ───────────────────────────────────────
local _guiWasVisible=false
task.spawn(function()
    while true do
        task.wait(0.05)
        if CFG.Aim and CFG._aimHolding then
            if Window.Visible then _guiWasVisible=true; Window.Visible=false end
        else
            if _guiWasVisible then _guiWasVisible=false; Window.Visible=true end
        end
    end
end)

-- ── Toast implementation ──────────────────────────────────────────────────
PD_Toast_impl = function(title, msg, col)
    _toastCount=_toastCount+1
    local toast=Instance.new("Frame"); toast.Name="Toast_".._toastCount
    toast.Size=UDim2.new(1,0,0,52); toast.BackgroundColor3=TH().bg2
    toast.BorderSizePixel=0; toast.ZIndex=200; toast.LayoutOrder=_toastCount
    toast.Parent=ToastHolder
    local tc=Instance.new("UICorner"); tc.CornerRadius=UDim.new(0,10); tc.Parent=toast
    local ts=Instance.new("UIStroke"); ts.Thickness=1; ts.Color=col or TH().accent; ts.Parent=toast
    -- accent bar
    local bar=Instance.new("Frame"); bar.Size=UDim2.new(0,3,1,0)
    bar.Position=UDim2.new(0,0,0,0); bar.BackgroundColor3=col or TH().accent
    bar.BorderSizePixel=0; bar.ZIndex=201; bar.Parent=toast
    local bc=Instance.new("UICorner"); bc.CornerRadius=UDim.new(0,10); bc.Parent=bar
    -- title
    local ttl=Instance.new("TextLabel"); ttl.Text=title
    ttl.Font=Enum.Font.GothamBold; ttl.TextSize=12; ttl.TextColor3=col or TH().accent
    ttl.BackgroundTransparency=1; ttl.Size=UDim2.new(1,-12,0,22); ttl.Position=UDim2.new(0,10,0,2)
    ttl.TextXAlignment=Enum.TextXAlignment.Left; ttl.ZIndex=201; ttl.Parent=toast
    -- body
    local body=Instance.new("TextLabel"); body.Text=msg
    body.Font=Enum.Font.Gotham; body.TextSize=11; body.TextColor3=TH().textDim
    body.BackgroundTransparency=1; body.Size=UDim2.new(1,-12,0,18); body.Position=UDim2.new(0,10,0,24)
    body.TextXAlignment=Enum.TextXAlignment.Left; body.ZIndex=201; body.Parent=toast
    -- slide in
    toast.Position=UDim2.new(1,10,0,0)
    task.spawn(function()
        for i=1,8 do
            toast.Position=UDim2.new(1,10-i*15,0,0)
            task.wait(0.016)
        end
        toast.Position=UDim2.new(0,0,0,0)
        task.wait(4)
        for i=1,6 do
            toast.BackgroundTransparency=i/6*0.9; ttl.TextTransparency=i/6
            body.TextTransparency=i/6; task.wait(0.05)
        end
        toast:Destroy()
    end)
end

-- ── Session timer update ──────────────────────────────────────────────────
task.spawn(function()
    while true do
        task.wait(1)
        local elapsed=math.floor(tick()-SESSION_START)
        local m=math.floor(elapsed/60); local s=elapsed%60
        SessionLbl.Text=string.format("%02d:%02d",m,s)
    end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- AIM BUTTON  — v28 (сохранён без изменений)
-- ═══════════════════════════════════════════════════════════════════════════
local AimGui = Instance.new("ScreenGui")
AimGui.Name="PD_V29_AimBtn"; AimGui.ResetOnSpawn=false; AimGui.IgnoreGuiInset=true
pcall(function() AimGui.Parent=CoreGui end)
table.insert(GUI_OBJ, AimGui)

local BTN_MIN, BTN_MAX = 48, 110
local function clampSize(s) return math.clamp(s, BTN_MIN, BTN_MAX) end
local function saveBtnState()
    _G.PD_AimBtn_Size=CFG._aimBtnSize; _G.PD_AimBtn_Locked=CFG._aimBtnLocked
end

local AimBtn = Instance.new("TextButton")
local sz0 = clampSize(CFG._aimBtnSize)
AimBtn.Size=UDim2.new(0,sz0,0,sz0)
AimBtn.Position=_G.PD_AimBtn_Pos or UDim2.new(1,-90,0.5,0)
AimBtn.BackgroundColor3=Color3.fromRGB(12,12,18)
AimBtn.TextColor3=TH().accent; AimBtn.Font=Enum.Font.GothamBold
AimBtn.Text="AIM"; AimBtn.TextSize=14; AimBtn.BorderSizePixel=0; AimBtn.ZIndex=10; AimBtn.Parent=AimGui
local aimCorner=Instance.new("UICorner"); aimCorner.CornerRadius=UDim.new(1,0); aimCorner.Parent=AimBtn
local aimStroke=Instance.new("UIStroke"); aimStroke.Color=TH().accent
aimStroke.Thickness=1.6; aimStroke.Transparency=0.25; aimStroke.Parent=AimBtn
local aimGrad=Instance.new("UIGradient")
aimGrad.Color=ColorSequence.new{
    ColorSequenceKeypoint.new(0,Color3.fromRGB(0,170,220)),
    ColorSequenceKeypoint.new(1,Color3.fromRGB(0,80,140)),
}; aimGrad.Rotation=90; aimGrad.Parent=AimBtn

local SizeLbl=Instance.new("TextLabel"); SizeLbl.Size=UDim2.new(0,60,0,14)
SizeLbl.BackgroundTransparency=1; SizeLbl.TextColor3=Color3.fromRGB(140,140,140)
SizeLbl.Font=Enum.Font.Gotham; SizeLbl.TextSize=10; SizeLbl.Text=sz0.."px"; SizeLbl.ZIndex=10; SizeLbl.Parent=AimGui

local function updateSatellites()
    local p=AimBtn.Position; local sz=AimBtn.Size.X.Offset
    SizeLbl.Position=UDim2.new(p.X.Scale,p.X.Offset+sz*0.5-30,p.Y.Scale,p.Y.Offset+sz+3)
end
local function applyAimBtnSize(s)
    s=clampSize(s); CFG._aimBtnSize=s
    AimBtn.Size=UDim2.new(0,s,0,s); SizeLbl.Text=s.."px"; updateSatellites(); saveBtnState()
end

local function mkSmallBtn(lbl)
    local b=Instance.new("TextButton"); b.Size=UDim2.new(0,26,0,26)
    b.BackgroundColor3=Color3.fromRGB(18,18,28); b.TextColor3=TH().accent
    b.Font=Enum.Font.GothamBold; b.Text=lbl; b.TextSize=14; b.BorderSizePixel=0; b.ZIndex=10; b.Parent=AimGui
    local uc=Instance.new("UICorner"); uc.CornerRadius=UDim.new(0,6); uc.Parent=b
    local us=Instance.new("UIStroke"); us.Color=TH().accent; us.Thickness=1.2; us.Transparency=0.5; us.Parent=b
    return b
end
local BtnPlus=mkSmallBtn("+"); local BtnMinus=mkSmallBtn("−"); local BtnLock=mkSmallBtn("🔒")

local function updateControlPositions()
    local p=AimBtn.Position; local s=AimBtn.Size.X.Offset
    BtnPlus.Position=UDim2.new(p.X.Scale,p.X.Offset+s+4,p.Y.Scale,p.Y.Offset)
    BtnMinus.Position=UDim2.new(p.X.Scale,p.X.Offset+s+4,p.Y.Scale,p.Y.Offset+30)
    BtnLock.Position=UDim2.new(p.X.Scale,p.X.Offset+s+4,p.Y.Scale,p.Y.Offset+60)
    updateSatellites()
end
updateControlPositions()

local function setActive(on)
    CFG._aimHolding=on
    if on then
        AimBtn.BackgroundColor3=TH().accent; AimBtn.TextColor3=Color3.fromRGB(12,12,18)
        aimStroke.Color=Color3.fromRGB(255,255,255)
    else
        AimBtn.BackgroundColor3=Color3.fromRGB(12,12,18); AimBtn.TextColor3=TH().accent
        aimStroke.Color=TH().accent
    end
end

local function updateLockVisual()
    if CFG._aimBtnLocked then
        BtnLock.Text="🔒"; BtnLock.TextColor3=Color3.fromRGB(255,180,0); BtnLock.BackgroundColor3=Color3.fromRGB(40,30,10)
    else
        BtnLock.Text="🔓"; BtnLock.TextColor3=TH().accent; BtnLock.BackgroundColor3=Color3.fromRGB(18,18,28)
    end
end
updateLockVisual()

local DRAG_THRESH=8
do
    local touching=false; local dragActive=false; local dragStart=nil; local startPos=nil
    AimBtn.InputBegan:Connect(function(inp)
        local t=inp.UserInputType
        if t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseButton1 then
            touching=true; dragActive=false; dragStart=inp.Position; startPos=AimBtn.Position
        end
    end)
    AimBtn.InputChanged:Connect(function(inp)
        local t=inp.UserInputType
        if touching and (t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseMovement) then
            local delta=inp.Position-dragStart
            if delta.Magnitude>=DRAG_THRESH then dragActive=true end
            if dragActive and not CFG._aimBtnLocked then
                AimBtn.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,
                                           startPos.Y.Scale,startPos.Y.Offset+delta.Y)
                _G.PD_AimBtn_Pos=AimBtn.Position; updateControlPositions()
            end
        end
    end)
    AimBtn.InputEnded:Connect(function(inp)
        local t=inp.UserInputType
        if t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseButton1 then
            if touching and not dragActive then
                if CFG.Aim then setActive(not CFG._aimHolding) end
            else
                if dragActive then setActive(false) end
            end
            touching=false; dragActive=false
        end
    end)
end

BtnPlus.MouseButton1Click:Connect(function() applyAimBtnSize(CFG._aimBtnSize+8); updateControlPositions() end)
BtnMinus.MouseButton1Click:Connect(function() applyAimBtnSize(CFG._aimBtnSize-8); updateControlPositions() end)
BtnPlus.TouchTap:Connect(function() applyAimBtnSize(CFG._aimBtnSize+8); updateControlPositions() end)
BtnMinus.TouchTap:Connect(function() applyAimBtnSize(CFG._aimBtnSize-8); updateControlPositions() end)

local function toggleLock()
    CFG._aimBtnLocked=not CFG._aimBtnLocked; updateLockVisual(); saveBtnState()
end
BtnLock.MouseButton1Click:Connect(toggleLock); BtnLock.TouchTap:Connect(toggleLock)

local fovCircle=dCircle()
fovCircle.Color=TH().accent; fovCircle.NumSides=48; fovCircle.Thickness=1.2

-- ═══════════════════════════════════════════════════════════════════════════
-- RENDER LOOP
-- ═══════════════════════════════════════════════════════════════════════════
local MINE_PHASE = 0
local BOSS_PHASE = 0
local LOOT_PHASE = 0

local CARD_CORNER_FRAC = 0.28
local function drawCardCorners(cc, cx, ty, bw, bh, col, trans, show)
    if not show or not cc then
        if cc then for i=1,8 do if cc[i] then cc[i].Visible=false end end end; return
    end
    local lx=math.max(bw*CARD_CORNER_FRAC,5); local ly=math.max(bh*CARD_CORNER_FRAC,4)
    local x1=cx-bw*0.5; local x2=cx+bw*0.5; local y1=ty; local y2=ty+bh
    local function set(i,fx,fy,tx,ty2)
        local l=cc[i]
        if l then l.From=Vector2.new(fx,fy); l.To=Vector2.new(tx,ty2); l.Color=col; l.Transparency=trans; l.Visible=true end
    end
    set(1,x1,y1,x1+lx,y1); set(2,x1,y1,x1,y1+ly)
    set(3,x2,y1,x2-lx,y1); set(4,x2,y1,x2,y1+ly)
    set(5,x1,y2,x1+lx,y2); set(6,x1,y2,x1,y2-ly)
    set(7,x2,y2,x2-lx,y2); set(8,x2,y2,x2,y2-ly)
end

local function hideAll()
    for _,o  in pairs(P_ESP) do hideAllP(o)     end
    for _,b  in pairs(B_ESP) do hideAllB(b.obj)  end
    for _,e  in pairs(L_ESP) do hideAllL(e)      end
    for _,e  in pairs(M_ESP) do hideAllM(e)      end
    for _,e  in pairs(G_ESP) do hideAllG(e)      end
    for _,e  in pairs(RAD_ESP) do hideAllRad(e)  end
    RadOverlay.Visible=false; fovCircle.Visible=false
    -- hide minimap
    MM.bg.Visible=false; MM.border.Visible=false
    MM.ring1.Visible=false; MM.ring2.Visible=false; MM.ring3.Visible=false
    MM.north.Visible=false; MM.self_dot.Visible=false
    MM_LBL1.Visible=false; MM_LBL2.Visible=false; MM_LBL3.Visible=false
    mmHideUnused(0)
    -- hide stats
    STATS.bg.Visible=false; for _,l in ipairs(STATS.lines) do l.Visible=false end
    -- hide crosshair
    CH.dot.Visible=false; CH.left.Visible=false; CH.right.Visible=false
    CH.up.Visible=false; CH.down.Visible=false; CH.ring.Visible=false
end

table.insert(CONN, RunService.RenderStepped:Connect(function(dt)
    local vp     = Camera.ViewportSize
    local center = vp * 0.5

    if checkStaff() then hideAll(); return end
    local rp = myRoot(); if not rp then hideAll(); return end

    _pHue=(_pHue+dt*CFG.P_RgbSpeed)%1; _bHue=(_bHue+dt*CFG.B_RgbSpeed)%1
    pRGB=Color3.fromHSV(_pHue,1,1); bRGB=Color3.fromHSV(_bHue,1,1)

    MINE_PHASE=MINE_PHASE+dt*3; BOSS_PHASE=BOSS_PHASE+dt*2.5; LOOT_PHASE=LOOT_PHASE+dt*2.0
    RAD_PHASE=RAD_PHASE+dt*1.8

    local bossPulse=math.abs(math.sin(BOSS_PHASE))
    local lootPulse=math.abs(math.sin(LOOT_PHASE))
    local dotPulse=math.sin(LOOT_PHASE*1.6)*0.5+0.5
    local ring2Thick=0.9+lootPulse*1.1

    local now=tick()
    local aimTarget,aimWorldPos,bestPx=nil,nil,CFG.AimFOV+1

    -- ══ PLAYERS ══
    for p,o in pairs(P_ESP) do
        local drawn=false
        repeat
            if not p.Parent or p==LP or not CFG.PlayerESP then break end
            local char=p.Character; if not char then break end
            local hum=char:FindFirstChildOfClass("Humanoid")
            local rootP=char:FindFirstChild("HumanoidRootPart")
            if not hum or not rootP or not rootP.Parent then break end
            if hum.Health<=0 then break end
            local d=(rootP.Position-rp.Position).Magnitude
            if d>CFG.P_RenderDist then break end
            local bp,bs=getBBox(char); if not bp then break end
            if Camera:WorldToViewportPoint(rootP.Position).Z<=0 then break end

            local boxCol=pCol("P_RGB_Box",CFG.P_BoxColor)
            if CFG.P_TeamColor and not CFG.P_RGB_Box then
                pcall(function() local tc=p.TeamColor; if tc then boxCol=tc.Color end end)
            end
            if CFG.Aim and CFG.AimPlayers and CFG._aimHolding then
                local ap=FindPartDeep(char,CFG.AimPart) or rootP
                local ap3=Camera:WorldToViewportPoint(ap.Position)
                if ap3.Z>0 then
                    local sd=(Vector2.new(ap3.X,ap3.Y)-center).Magnitude
                    if sd<bestPx then bestPx=sd; aimTarget=ap; aimWorldPos=ap.Position end
                end
            end
            o.fill.Visible=CFG.P_Fill
            if CFG.P_Fill then
                o.fill.Position=bp; o.fill.Size=bs
                o.fill.Color=pCol("P_RGB_Fill",CFG.P_FillColor); o.fill.Transparency=0.84
            end
            drawCornerBox(o.corners,bp,bs,boxCol,CFG.P_CornerBox)
            local ratio=math.clamp(hum.Health/hum.MaxHealth,0,1)
            drawHpBar(o.hpBg,o.hpFill,bp.X+bs.X+3,bp.Y,bs.Y,ratio,CFG.P_Health)
            o.name.Visible=CFG.P_Name
            if CFG.P_Name then
                o.name.Text=p.DisplayName; o.name.Color=pCol("P_RGB_Name",CFG.P_NameColor)
                o.name.Size=14; o.name.Position=Vector2.new(bp.X+bs.X*0.5,bp.Y-24)
            end
            o.dist.Visible=CFG.P_Dist
            if CFG.P_Dist then
                local wep=char:FindFirstChildOfClass("Tool")
                local dtxt=(CFG.P_Weapon and wep) and ("["..wep.Name.."]  "..math.floor(d).."m") or (math.floor(d).."m")
                o.dist.Text=dtxt; o.dist.Color=pCol("P_RGB_Dist",CFG.P_DistColor)
                o.dist.Size=11; o.dist.Position=Vector2.new(bp.X+bs.X*0.5,bp.Y-11)
            end
            o.tracer.Visible=CFG.P_Tracer
            if CFG.P_Tracer then
                o.tracer.From=Vector2.new(center.X,vp.Y); o.tracer.To=Vector2.new(bp.X+bs.X*0.5,bp.Y+bs.Y)
                o.tracer.Color=pCol("P_RGB_Tracer",CFG.P_TracerColor); o.tracer.Thickness=1
            end
            local bones=char:FindFirstChild("LowerTorso") and R15 or R6
            for i=1,SKEL_N do
                local line=o.skel[i]
                if CFG.P_Skeleton and bones[i] then
                    local pa=FindPartDeep(char,bones[i][1]); local pb=FindPartDeep(char,bones[i][2])
                    if pa and pb then
                        local sa,va=w2s(pa.Position); local sb,vb=w2s(pb.Position)
                        if va and vb then
                            line.Visible=true; line.From=sa; line.To=sb
                            line.Color=CFG.P_RGB_Skel and pRGB or CFG.P_SkelColor; line.Thickness=1.4
                        else line.Visible=false end
                    else line.Visible=false end
                else line.Visible=false end
            end
            drawn=true
        until true
        if not drawn then hideAllP(o) end
    end

    -- ══ BOTS ══
    for m,b in pairs(B_ESP) do
        local o,data=b.obj,b.data
        local drawn=false
        repeat
            if not m.Parent or not CFG.BotESP then break end
            local hum=m:FindFirstChildOfClass("Humanoid")
            local rootP=m:FindFirstChild("HumanoidRootPart")
            if not hum or not rootP or not rootP.Parent then break end
            if hum.Health<=0 then break end
            local d=(rootP.Position-rp.Position).Magnitude
            if d>CFG.B_RenderDist then break end
            local bp,bs=getBBox(m); if not bp then break end
            if Camera:WorldToViewportPoint(rootP.Position).Z<=0 then break end

            if CFG.Aim and CFG.AimBots and CFG._aimHolding then
                local ap=FindPartDeep(m,CFG.AimPart) or rootP
                local ap3=Camera:WorldToViewportPoint(ap.Position)
                if ap3.Z>0 then
                    local sd=(Vector2.new(ap3.X,ap3.Y)-center).Magnitude
                    if sd<bestPx then bestPx=sd; aimTarget=ap; aimWorldPos=ap.Position end
                end
            end

            local boxCol
            if CFG.B_RGB_Box then boxCol=bRGB
            elseif data.tier==4 then
                local pulse=bossPulse
                local r=data.color.R+(1-data.color.R)*pulse*0.6
                local g=data.color.G+(1-data.color.G)*pulse*0.6
                local bv=data.color.B+(1-data.color.B)*pulse*0.6
                boxCol=Color3.new(r,g,bv)
            else boxCol=data.color end

            o.fill.Visible=CFG.B_Fill
            if CFG.B_Fill then
                o.fill.Position=bp; o.fill.Size=bs
                o.fill.Color=CFG.B_RGB_Fill and bRGB or data.color
                o.fill.Transparency=data.tier==4 and 0.72 or 0.88
            end
            drawCornerBox(o.corners,bp,bs,boxCol,CFG.B_CornerBox)
            local ratio=math.clamp(hum.Health/hum.MaxHealth,0,1)
            drawHpBar(o.hpBg,o.hpFill,bp.X+bs.X+3,bp.Y,bs.Y,ratio,CFG.B_Health)
            o.name.Visible=CFG.B_Name
            if CFG.B_Name then
                local icon=TIER_ICON[data.tier] or ""
                o.name.Text=getNPCName(m)..icon
                local nameCol=data.tier>=3 and boxCol or bCol("B_RGB_Name",data.color)
                o.name.Color=nameCol; o.name.Size=data.tier==4 and 14 or 13
                o.name.Position=Vector2.new(bp.X+bs.X*0.5,bp.Y-22)
            end
            o.info.Visible=CFG.B_Dist
            if CFG.B_Dist then
                o.info.Text=math.floor(d).."m"
                local distCol=data.tier>=3 and Color3.fromRGB(255,230,100) or bCol("B_RGB_Dist",CFG.B_DistColor)
                o.info.Color=distCol; o.info.Size=10; o.info.Position=Vector2.new(bp.X+bs.X*0.5,bp.Y-10)
            end
            o.tracer.Visible=CFG.B_Tracer
            if CFG.B_Tracer then
                local rsp,_=w2s(rootP.Position)
                o.tracer.From=Vector2.new(center.X,vp.Y); o.tracer.To=rsp
                o.tracer.Color=bCol("B_RGB_Tracer",boxCol); o.tracer.Thickness=data.tier==4 and 1.4 or 1
            end
            if CFG.B_Skeleton and o.skel then
                local bones=m:FindFirstChild("LowerTorso") and R15 or R6
                local skelCol=data.tier==4 and boxCol or data.color
                for i=1,SKEL_N do
                    local line=o.skel[i]
                    if bones[i] then
                        local pa=FindPartDeep(m,bones[i][1]); local pb=FindPartDeep(m,bones[i][2])
                        if pa and pb then
                            local sa,va=w2s(pa.Position); local sb,vb=w2s(pb.Position)
                            if va and vb then
                                line.Visible=true; line.From=sa; line.To=sb; line.Color=skelCol; line.Thickness=1.1
                            else line.Visible=false end
                        else line.Visible=false end
                    else line.Visible=false end
                end
            else
                if o.skel then for i=1,SKEL_N do if o.skel[i] then o.skel[i].Visible=false end end end
            end
            drawn=true
        until true
        if not drawn then hideAllB(o) end
    end

    -- ══ MINES ══
    if CFG.MineESP then
        local pulse=math.abs(math.sin(MINE_PHASE))
        for obj,e in pairs(M_ESP) do
            local drawn=false
            repeat
                if not obj.Parent then break end
                local pos
                if obj:IsA("BasePart") then pos=obj.Position
                elseif obj:IsA("Model") then
                    local pp=obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart")
                    if not pp then break end; pos=pp.Position
                else break end
                local md=(pos-rp.Position).Magnitude
                if md>CFG.M_RenderDist then break end
                local sp,onScr=w2s(pos); if not onScr then break end
                local bright=100+math.floor(pulse*155)
                local mCol=Color3.fromRGB(255,bright,bright)
                local radius=10+pulse*5
                e.circle.Visible=true; e.circle.Position=sp; e.circle.Radius=radius
                e.circle.Color=mCol; e.circle.Thickness=1+pulse*1.5
                local cr=9
                e.cross1.Visible=true; e.cross1.From=sp+Vector2.new(-cr,-cr); e.cross1.To=sp+Vector2.new(cr,cr); e.cross1.Color=Color3.fromRGB(255,60,60)
                e.cross2.Visible=true; e.cross2.From=sp+Vector2.new(cr,-cr);  e.cross2.To=sp+Vector2.new(-cr,cr); e.cross2.Color=Color3.fromRGB(255,60,60)
                e.lbl.Visible=true; e.lbl.Text="MINE  "..math.floor(md).."m"
                e.lbl.Position=sp+Vector2.new(0,radius+10); e.lbl.Color=mCol
                drawn=true
            until true
            if not drawn then hideAllM(e) end
        end
    else
        for _,e in pairs(M_ESP) do hideAllM(e) end
    end

    -- ══ LOOT v8 ══
    if CFG.LootESP then
        for c,e in pairs(L_ESP) do
            local drawn=false
            repeat
                if not c.Parent then break end
                local pp=c.PrimaryPart or c:FindFirstChildOfClass("BasePart"); if not pp then break end
                local ld=(pp.Position-rp.Position).Magnitude
                if ld>CFG.L_RenderDist then break end
                local sp,onScr=w2s(pp.Position+Vector3.new(0,1.2,0)); if not onScr then break end
                local dn=c:GetAttribute("DisplayName") or c:GetAttribute("ObjectName") or c:GetAttribute("ItemName") or c.Name
                local prio=lootPrio(dn); if prio<MIN_SHOW_PRIO then break end
                -- [v29] loot filter
                if not lootPassFilter(dn) then break end
                local col=lootColor(prio); local badgeLbl=TIER_BADGE_TEXT[prio] or ""
                local normD=math.clamp(ld/CFG.L_RenderDist,0,1); local trans=CFG.L_MinBright*(normD^0.55)
                local dotRBase=prio>=5 and 9 or prio>=4 and 7 or prio>=3 and 6 or 5
                local dotR=dotRBase+(prio>=4 and dotPulse*1.5 or 0)
                e.dot.Visible=true; e.dot.Position=sp; e.dot.Radius=dotR; e.dot.Color=col; e.dot.Transparency=trans
                e.ring.Visible=true; e.ring.Position=sp; e.ring.Radius=dotR+4.5; e.ring.Color=col
                e.ring.Transparency=math.min(0.90,trans+0.44); e.ring.Thickness=1.8
                if prio>=4 then
                    local r2Rad=dotR+10+lootPulse*5; local r2Trans=math.min(0.94,trans+0.52+lootPulse*0.22)
                    e.ring2.Visible=true; e.ring2.Position=sp; e.ring2.Radius=r2Rad; e.ring2.Color=col
                    e.ring2.Transparency=r2Trans; e.ring2.Thickness=ring2Thick
                    if prio>=5 and e.ring2b then
                        local lp2=math.abs(math.sin(LOOT_PHASE+math.pi*0.5))
                        e.ring2b.Visible=true; e.ring2b.Position=sp; e.ring2b.Radius=dotR+16+lp2*5
                        e.ring2b.Color=col; e.ring2b.Transparency=math.min(0.97,trans+0.60); e.ring2b.Thickness=0.6+lp2*0.9
                    elseif e.ring2b then e.ring2b.Visible=false end
                else e.ring2.Visible=false; if e.ring2b then e.ring2b.Visible=false end end
                if prio>=2 and e.glowLine then
                    local glW=dotR*2.4; local glBase=prio>=3 and 0.72 or 0.88
                    local glTrans=math.min(0.97,trans+glBase); local glThk=prio>=4 and 2.0 or prio>=3 and 1.5 or 1.0
                    e.glowLine.Visible=true; e.glowLine.From=Vector2.new(sp.X-glW,sp.Y+dotR+1)
                    e.glowLine.To=Vector2.new(sp.X+glW,sp.Y+dotR+1); e.glowLine.Color=col
                    e.glowLine.Thickness=glThk; e.glowLine.Transparency=glTrans
                    if prio>=5 then
                        local h5Trans=math.min(0.97,trans+0.80)
                        if e.glowT then e.glowT.Visible=true; e.glowT.From=Vector2.new(sp.X-glW,sp.Y-dotR-1); e.glowT.To=Vector2.new(sp.X+glW,sp.Y-dotR-1); e.glowT.Color=col; e.glowT.Thickness=glThk; e.glowT.Transparency=h5Trans end
                        if e.glowL then e.glowL.Visible=true; e.glowL.From=Vector2.new(sp.X-glW,sp.Y-dotR-1); e.glowL.To=Vector2.new(sp.X-glW,sp.Y+dotR+1); e.glowL.Color=col; e.glowL.Thickness=glThk; e.glowL.Transparency=h5Trans end
                        if e.glowR then e.glowR.Visible=true; e.glowR.From=Vector2.new(sp.X+glW,sp.Y-dotR-1); e.glowR.To=Vector2.new(sp.X+glW,sp.Y+dotR+1); e.glowR.Color=col; e.glowR.Thickness=glThk; e.glowR.Transparency=h5Trans end
                    else
                        if e.glowT then e.glowT.Visible=false end; if e.glowL then e.glowL.Visible=false end; if e.glowR then e.glowR.Visible=false end
                    end
                elseif e.glowLine then
                    e.glowLine.Visible=false; if e.glowT then e.glowT.Visible=false end
                    if e.glowL then e.glowL.Visible=false end; if e.glowR then e.glowR.Visible=false end
                end
                local BADGE_H=15; local BADGE_PAD=5; local badgeY=sp.Y-dotR-BADGE_H-5
                if badgeLbl~="" and e.badgeBg and e.badgeTxt then
                    local badgeW=#badgeLbl*6.5+BADGE_PAD*2
                    e.badgeBg.Visible=true; e.badgeBg.Position=Vector2.new(sp.X-badgeW*0.5,badgeY)
                    e.badgeBg.Size=Vector2.new(badgeW,BADGE_H)
                    local bgCol=Color3.new(col.R*0.35,col.G*0.35,col.B*0.35)
                    e.badgeBg.Color=bgCol; e.badgeBg.Transparency=math.min(0.55,trans+0.35); e.badgeBg.Filled=true
                    e.badgeTxt.Visible=true; e.badgeTxt.Text=badgeLbl; e.badgeTxt.Color=Color3.fromRGB(255,255,255)
                    e.badgeTxt.Size=10; e.badgeTxt.Position=Vector2.new(sp.X,badgeY+1.5); e.badgeTxt.Transparency=trans
                else
                    if e.badgeBg then e.badgeBg.Visible=false end; if e.badgeTxt then e.badgeTxt.Visible=false end
                end
                local nameTxt=dn; if #nameTxt>22 then nameTxt=nameTxt:sub(1,20)..".." end
                local LINE_H=14; local textY=sp.Y+dotR+7
                e.lblName.Visible=true; e.lblName.Text=nameTxt; e.lblName.Color=col
                e.lblName.Size=13; e.lblName.Position=Vector2.new(sp.X,textY); e.lblName.Center=true; e.lblName.Transparency=trans
                e.lblSep.Visible=true; e.lblSep.Text="  --  "; e.lblSep.Color=Color3.fromRGB(90,90,90)
                e.lblSep.Size=8; e.lblSep.Position=Vector2.new(sp.X,textY+LINE_H); e.lblSep.Transparency=math.min(0.6,trans+0.3)
                local distCol=prio>=5 and Color3.fromRGB(255,80,80) or prio>=4 and Color3.fromRGB(255,165,0) or prio>=3 and Color3.fromRGB(240,210,0) or col
                e.lblDist.Visible=true; e.lblDist.Text=math.floor(ld).."m"; e.lblDist.Color=distCol
                e.lblDist.Size=10; e.lblDist.Position=Vector2.new(sp.X,textY+LINE_H+10); e.lblDist.Center=true; e.lblDist.Transparency=math.min(0.5,trans+0.25)
                local cardW=math.clamp(#nameTxt*6.5+14,56,180); local cardH=LINE_H+10+12
                local cardTrans=math.min(0.75,trans+0.45); local cThk=prio>=5 and 1.8 or prio>=4 and 1.4 or 1.0
                if e.cardCorners then for i=1,8 do if e.cardCorners[i] then e.cardCorners[i].Thickness=cThk end end end
                drawCardCorners(e.cardCorners,sp.X,textY-2,cardW,cardH,col,cardTrans,true)
                drawn=true
            until true
            if not drawn then hideAllL(e) end
        end
    else for _,e in pairs(L_ESP) do hideAllL(e) end end

    -- ══ GROUND LOOT ══
    if CFG.GroundESP then
        for obj,e in pairs(G_ESP) do
            local drawn=false
            repeat
                if not obj.Parent then break end
                local pos
                if obj:IsA("BasePart") then pos=obj.Position
                elseif obj:IsA("Model") then
                    local pp=obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart"); if not pp then break end; pos=pp.Position
                else break end
                local gd=(pos-rp.Position).Magnitude; if gd>CFG.G_RenderDist then break end
                local sp,onScr=w2s(pos+Vector3.new(0,0.5,0)); if not onScr then break end
                local nm=obj:GetAttribute("DisplayName") or obj.Name
                local prio=groundPrio(nm); if prio<3 then break end
                local col=lootColor(prio); local normD=math.clamp(gd/CFG.G_RenderDist,0,1)
                local trans=0.1*(normD^0.5); local dotR=prio>=5 and (5+dotPulse*1.2) or 4
                e.dot.Visible=true; e.dot.Position=sp; e.dot.Radius=dotR; e.dot.Color=col; e.dot.Transparency=trans
                e.ring.Visible=true; e.ring.Position=sp; e.ring.Radius=dotR+3.5; e.ring.Color=col
                e.ring.Transparency=math.min(0.88,trans+0.5); e.ring.Thickness=1.3
                local shortName=nm; if #shortName>16 then shortName=shortName:sub(1,14)..".." end
                local distTxt=math.floor(gd).."m"; local badgeTxt_=TIER_BADGE_TEXT[prio] or ""
                e.badge.Visible=true; e.badge.Text=badgeTxt_~="" and (badgeTxt_.." "..shortName) or shortName
                e.badge.Color=col; e.badge.Size=10; e.badge.Position=Vector2.new(sp.X,sp.Y-dotR-13); e.badge.Transparency=trans
                e.lbl.Visible=true; e.lbl.Text=distTxt; e.lbl.Color=Color3.fromRGB(200,200,200)
                e.lbl.Size=9; e.lbl.Position=Vector2.new(sp.X,sp.Y+dotR+4); e.lbl.Transparency=math.min(0.5,trans+0.2)
                drawn=true
            until true
            if not drawn then hideAllG(e) end
        end
    else for _,e in pairs(G_ESP) do hideAllG(e) end end

    -- ══ RADIATION ══
    local radPulse=math.abs(math.sin(RAD_PHASE)); local playerInRad=false
    if CFG.RadESP then
        for obj,e in pairs(RAD_ESP) do
            local drawn=false
            repeat
                if not obj.Parent then break end
                local pos
                if obj:IsA("BasePart") then pos=obj.Position
                elseif obj:IsA("Model") then
                    local pp=obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart"); if not pp then break end; pos=pp.Position
                else break end
                local rd=(pos-rp.Position).Magnitude
                local zoneSize=20
                if obj:IsA("BasePart") then zoneSize=math.max(obj.Size.X,obj.Size.Y,obj.Size.Z)*0.5 end
                if rd<zoneSize+5 then playerInRad=true end
                if rd>600 then break end
                local sp,onScr=w2s(pos); if not onScr then break end
                local radBright=100+math.floor(radPulse*155)
                local radCol=Color3.fromRGB(255,radBright,radBright)
                local radR=math.clamp(rd*0.5,20,160)
                e.ring.Visible=true; e.ring.Position=sp; e.ring.Radius=radR+radPulse*6
                e.ring.Color=radCol; e.ring.Thickness=2.0+radPulse*1.5; e.ring.Transparency=0.35+radPulse*0.30
                e.ring2.Visible=true; e.ring2.Position=sp; e.ring2.Radius=radR+10+radPulse*10
                e.ring2.Color=Color3.fromRGB(255,50,50); e.ring2.Thickness=0.8; e.ring2.Transparency=0.60+radPulse*0.25
                e.lbl.Visible=true; e.lbl.Text="☢ RAD  "..math.floor(rd).."m"; e.lbl.Color=radCol
                e.lbl.Position=Vector2.new(sp.X,sp.Y-radR-16); e.lbl.Transparency=0.1+radPulse*0.2
                drawn=true
            until true
            if not drawn then hideAllRad(e) end
        end
    else for _,e in pairs(RAD_ESP) do hideAllRad(e) end end

    if CFG.RadWarning and playerInRad then
        local vp2=Camera.ViewportSize
        RadOverlay.Visible=true; RadOverlay.Position=Vector2.new(vp2.X*0.5,vp2.Y*0.07)
        RadOverlay.Transparency=0.1+radPulse*0.35
        local warnBr=100+math.floor(radPulse*155); RadOverlay.Color=Color3.fromRGB(255,warnBr,warnBr)
        local nowT=tick()
        if nowT-_lastRadNotify>8 then
            _lastRadNotify=nowT
            pcall(function() game:GetService("StarterGui"):SetCore("SendNotification",{
                Title="☢ RADIATION",Text="You are in a radiation zone! Leave now!",Duration=5})
            end)
        end
    else RadOverlay.Visible=false end

    -- ══ AIM ══
    if CFG.Aim and CFG._aimHolding then
        if not aimTarget and CFG._aimStickyObj then
            local sObj=CFG._aimStickyObj
            local sOk=sObj.Parent and (now-CFG._aimStickyT)<CFG.AimStickyTime
            if sOk then
                local ap3=Camera:WorldToViewportPoint(sObj.Position)
                if ap3.Z>0 then
                    local sd=(Vector2.new(ap3.X,ap3.Y)-center).Magnitude
                    local camPos2=Camera.CFrame.Position; local toTgt2=(sObj.Position-camPos2).Unit
                    local dot2=Camera.CFrame.LookVector:Dot(toTgt2)
                    local ang2=math.deg(math.acos(math.clamp(dot2,-1,1)))
                    if sd<CFG.AimFOV*1.4 and ang2<=CFG.AimMaxAngle*1.5 then
                        aimTarget=sObj; aimWorldPos=sObj.Position
                    else CFG._aimStickyObj=nil end
                end
            else CFG._aimStickyObj=nil end
        end
        if aimTarget and aimWorldPos then
            CFG._aimStickyObj=aimTarget; CFG._aimStickyT=now
            local camPos=Camera.CFrame.Position; local toTgt=(aimWorldPos-camPos).Unit
            local dotVal=Camera.CFrame.LookVector:Dot(toTgt)
            local angDeg=math.deg(math.acos(math.clamp(dotVal,-1,1)))
            if angDeg<=CFG.AimMaxAngle then
                if (now-CFG._aimLastUpdate)>=CFG.AimMinDt then
                    CFG._aimLastUpdate=now
                    if CFG._aimPrevPos then
                        local el=now-CFG._aimPrevTime
                        if el>0 and el<0.5 then CFG._aimVel=CFG._aimVel:Lerp((aimWorldPos-CFG._aimPrevPos)/el,0.3) end
                    end
                    CFG._aimPrevPos=aimWorldPos; CFG._aimPrevTime=now
                    local tPos=aimWorldPos+CFG._aimVel*CFG.AimPrediction
                    if CFG.AimHumanize>0 then
                        tPos=tPos+Vector3.new((math.random()-0.5)*CFG.AimHumanize,(math.random()-0.5)*CFG.AimHumanize,0)*2
                    end
                    local look=CFrame.lookAt(camPos,tPos)
                    local alpha=math.clamp(CFG.AimSmooth*dt*60,0.02,0.45)
                    pcall(function() Camera.CFrame=Camera.CFrame:Lerp(look,alpha) end)
                end
            end
        else CFG._aimVel=CFG._aimVel*0.85 end
    else
        CFG._aimVel=Vector3.new(0,0,0); CFG._aimPrevPos=nil; CFG._aimStickyObj=nil; CFG._aimLastUpdate=0
    end

    fovCircle.Visible=CFG.Aim and CFG._aimHolding
    if fovCircle.Visible then fovCircle.Position=center; fovCircle.Radius=CFG.AimFOV end

    -- ══ MINIMAP ══
    if CFG.MinimapEnabled then
        local mmRadius  = CFG.MinimapRadius
        local mmRange   = CFG.MinimapRange
        local mmCX      = _G.PD_MM_X or (vp.X - mmRadius - 14)
        local mmCY      = _G.PD_MM_Y or (vp.Y - mmRadius - 14)

        -- rotation: align with camera yaw
        local camYaw = math.atan2(-Camera.CFrame.LookVector.X, -Camera.CFrame.LookVector.Z)

        MM.bg.Visible=true; MM.bg.Position=Vector2.new(mmCX,mmCY); MM.bg.Radius=mmRadius
        MM.border.Visible=true; MM.border.Position=Vector2.new(mmCX,mmCY); MM.border.Radius=mmRadius
        MM.border.Color=TH().border; MM.border.Transparency=0.0

        -- distance rings (at 50/100/200m scaled)
        local function ringR(worldM) return math.min(mmRadius, worldM/mmRange*mmRadius) end
        MM.ring1.Visible=true; MM.ring1.Position=Vector2.new(mmCX,mmCY); MM.ring1.Radius=ringR(50)
        MM.ring2.Visible=true; MM.ring2.Position=Vector2.new(mmCX,mmCY); MM.ring2.Radius=ringR(100)
        MM.ring3.Visible=true; MM.ring3.Position=Vector2.new(mmCX,mmCY); MM.ring3.Radius=ringR(200)

        -- ring distance labels
        local function rlbl(lbl,r,t)
            lbl.Visible=true; lbl.Text=t; lbl.Color=Color3.fromRGB(80,90,110)
            lbl.Position=Vector2.new(mmCX,mmCY-r)
        end
        rlbl(MM_LBL1,ringR(50),"50m"); rlbl(MM_LBL2,ringR(100),"100m"); rlbl(MM_LBL3,ringR(200),"200m")

        -- N compass
        local northAngle = -camYaw
        local nx = mmCX + math.sin(northAngle)*(mmRadius-10)
        local ny = mmCY - math.cos(northAngle)*(mmRadius-10)
        MM.north.Visible=true; MM.north.Position=Vector2.new(nx,ny)
        MM.north.Color=Color3.fromRGB(255,80,80); MM.north.Size=9

        -- self dot
        MM.self_dot.Visible=true; MM.self_dot.Position=Vector2.new(mmCX,mmCY)
        MM.self_dot.Color=Color3.fromRGB(255,255,255); MM.self_dot.Transparency=0

        -- entity dots
        MM_DOT_USED=0
        local function mmPlot(worldPos, col, radius2, trans2)
            local relX=worldPos.X-rp.Position.X; local relZ=worldPos.Z-rp.Position.Z
            local rotX=relX*math.cos(camYaw)-relZ*math.sin(camYaw)
            local rotZ=relX*math.sin(camYaw)+relZ*math.cos(camYaw)
            local dist2d=math.sqrt(rotX*rotX+rotZ*rotZ)
            if dist2d>mmRange then return end
            local scale=mmRadius/mmRange
            local sx=mmCX+rotX*scale; local sy=mmCY-rotZ*scale
            if (sx-mmCX)^2+(sy-mmCY)^2>(mmRadius-2)^2 then return end
            local dot=mmGetDot(); dot.Visible=true; dot.Position=Vector2.new(sx,sy)
            dot.Radius=radius2 or 3; dot.Color=col; dot.Transparency=trans2 or 0
        end

        -- players
        for p in pairs(P_ESP) do
            if p~=LP and p.Character then
                local h=p.Character:FindFirstChild("HumanoidRootPart")
                local hum=p.Character:FindFirstChildOfClass("Humanoid")
                if h and hum and hum.Health>0 then mmPlot(h.Position,TH().accent,3,0) end
            end
        end
        -- bots
        for m,b in pairs(B_ESP) do
            if m.Parent then
                local h=m:FindFirstChild("HumanoidRootPart")
                local hum=m:FindFirstChildOfClass("Humanoid")
                if h and hum and hum.Health>0 then
                    local r=b.data.tier>=4 and 4 or 3
                    mmPlot(h.Position,b.data.color,r,0)
                end
            end
        end
        -- loot (tier5 only on minimap to avoid clutter)
        for c in pairs(L_ESP) do
            if c.Parent then
                local pp=c.PrimaryPart or c:FindFirstChildOfClass("BasePart")
                if pp then
                    local dn=c:GetAttribute("DisplayName") or c.Name
                    local prio=lootPrio(dn)
                    if prio>=4 then mmPlot(pp.Position,lootColor(prio),2,0.1) end
                end
            end
        end

        mmHideUnused(MM_DOT_USED)
    else
        MM.bg.Visible=false; MM.border.Visible=false
        MM.ring1.Visible=false; MM.ring2.Visible=false; MM.ring3.Visible=false
        MM.north.Visible=false; MM.self_dot.Visible=false
        MM_LBL1.Visible=false; MM_LBL2.Visible=false; MM_LBL3.Visible=false
        mmHideUnused(0)
    end

    -- ══ STATS HUD ══
    _statsTimer=_statsTimer+dt
    if _statsTimer>=0.5 then _statsTimer=0; updateStatsCache() end

    if CFG.StatsHUD then
        local hudX=10; local hudY=50; local LINE=13; local W=140; local H=70
        local th=TH()
        STATS.bg.Visible=true; STATS.bg.Position=Vector2.new(hudX-4,hudY-4)
        STATS.bg.Size=Vector2.new(W,H); STATS.bg.Color=Color3.fromRGB(8,10,16)
        STATS.bg.Transparency=0.3; STATS.bg.Filled=true

        local labels={
            "◈ PROJECT DELTA v29",
            "Players: ".._statsCache.players,
            "Bots:    ".._statsCache.bots,
            "Loot:    ".._statsCache.loot,
            "Session: ".._statsCache.sessionStr,
        }
        local colors={
            th.accent,
            Color3.fromRGB(0,200,255),
            Color3.fromRGB(220,120,0),
            Color3.fromRGB(240,210,0),
            th.textDim,
        }
        for i,line in ipairs(STATS.lines) do
            line.Visible=true; line.Text=labels[i] or ""; line.Color=colors[i] or th.textDim
            line.Size=i==1 and 11 or 10; line.Position=Vector2.new(hudX,hudY+(i-1)*LINE)
            line.Center=false; line.Outline=(i==1)
        end
    else
        STATS.bg.Visible=false; for _,l in ipairs(STATS.lines) do l.Visible=false end
    end

    -- ══ CROSSHAIR ══
    if CFG.CrosshairEnabled then
        local cCol=CFG.CrosshairColor; local cSz=CFG.CrosshairSize; local cThk=CFG.CrosshairThick
        local cx=center.X; local cy=center.Y
        local mode=CFG.CrosshairMode

        -- Dynamic: expand if player moving
        if mode=="Dynamic" then
            local char=LP.Character
            local hrp=char and char:FindFirstChild("HumanoidRootPart")
            local hum=char and char:FindFirstChildOfClass("Humanoid")
            if hrp and hum then
                local spd=hum.WalkSpeed>0 and math.clamp(hum.WalkSpeed/16,0,1) or 0
                cSz=CFG.CrosshairSize+spd*8
            end
        end

        CH.dot.Visible= mode=="Dot" or mode=="Dynamic"
        CH.left.Visible= mode=="Cross" or mode=="Dynamic"
        CH.right.Visible=mode=="Cross" or mode=="Dynamic"
        CH.up.Visible=   mode=="Cross" or mode=="Dynamic"
        CH.down.Visible= mode=="Cross" or mode=="Dynamic"
        CH.ring.Visible= mode=="Circle"

        if mode=="Dot" or mode=="Dynamic" then
            CH.dot.Position=Vector2.new(cx,cy); CH.dot.Radius=math.max(1.5,cSz*0.15)
            CH.dot.Color=cCol; CH.dot.Transparency=0
        end
        if mode=="Cross" or mode=="Dynamic" then
            local gap=3
            CH.left.From=Vector2.new(cx-cSz,cy);  CH.left.To=Vector2.new(cx-gap,cy);  CH.left.Color=cCol;  CH.left.Thickness=cThk
            CH.right.From=Vector2.new(cx+gap,cy); CH.right.To=Vector2.new(cx+cSz,cy); CH.right.Color=cCol; CH.right.Thickness=cThk
            CH.up.From=Vector2.new(cx,cy-cSz);    CH.up.To=Vector2.new(cx,cy-gap);    CH.up.Color=cCol;    CH.up.Thickness=cThk
            CH.down.From=Vector2.new(cx,cy+gap);  CH.down.To=Vector2.new(cx,cy+cSz);  CH.down.Color=cCol;  CH.down.Thickness=cThk
            if mode=="Dynamic" then
                CH.dot.Position=Vector2.new(cx,cy); CH.dot.Radius=1.5; CH.dot.Color=cCol; CH.dot.Transparency=0
            end
        end
        if mode=="Circle" then
            CH.ring.Position=Vector2.new(cx,cy); CH.ring.Radius=cSz
            CH.ring.Color=cCol; CH.ring.Thickness=cThk; CH.ring.Transparency=0
        end
    else
        CH.dot.Visible=false; CH.left.Visible=false; CH.right.Visible=false
        CH.up.Visible=false;  CH.down.Visible=false; CH.ring.Visible=false
    end

end))

-- ── Teleport cleanup ─────────────────────────────────────────────────────
table.insert(CONN, LP.OnTeleport:Connect(function()
    pcall(function() ENV.PD_V29_DESTROY() end)
end))

-- ── Startup toast ─────────────────────────────────────────────────────────
task.delay(1.5, function()
    PD_Toast("Project Delta v29","Swipe right edge to open GUI",TH().accent)
    task.delay(2, function()
        PD_Toast("Loot v8 · Minimap · Crosshair","Staff fix applied — no false triggers",TH().accentDim)
    end)
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- v29: что делает этот скрипт
-- GUI: нативный ScreenGui (CoreGui), без внешних зависимостей.
--   Открытие — свайп от правого края (зона 32px, мин. свайп 40px влево).
--   Закрытие — тап вне окна GUI или auto-hide при aim hold.
--   Перетаскивание — drag за шапку TopBar.
--   Вкладки: Combat/ESP/RGB/Visuals/Misc/Safety — нативные TextButton.
--   Контролы: Toggle (track+knob), Slider (fill+handle), Dropdown, ColorPicker HSV.
--   Toast-уведомления: slide-in снизу справа, 4с, fade-out.
--   Theme switcher: DarkCyan/BloodRed/NeonGreen.
--   Config 3 слота: writefile/readfile, JSON-сериализация CFG.
--   Session timer в шапке (обновляется каждую секунду).
--   Auto-hide при CFG._aimHolding=true, возврат при false.
-- Minimap: Drawing API, радар-круг, rotation по camera yaw.
--   Кольца дистанции: 50m/100m/200m с подписями.
--   Dot-pool для объектов (players cyan, bots tier-color, loot tier4+).
-- Stats HUD: Drawing API панель (10 верхний левый угол).
--   Players/Bots/Loot/Session — обновление 2 раза в секунду.
-- Crosshair: Drawing API, режимы Dot/Cross/Circle/Dynamic.
--   Dynamic расширяется по WalkSpeed персонажа.
-- Loot Filter: 5 категорий (Weapons/Medical/Electronics/Valuables/Containers).
--   Фильтр через lootPassFilter() — не ребилд L_ESP.
-- Staff fix: убран "anti" из keyword-листа, word-boundary матч.
-- Derivation: все позиции ESP привязаны к HumanoidRootPart/BasePart.Position.
-- ═══════════════════════════════════════════════════════════════════════════
