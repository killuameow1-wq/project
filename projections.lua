-- ╔══════════════════════════════════════════════════════════════════╗
-- ║        OLLIE HUB v26.0  ·  Project Delta (Android)              ║
-- ║        ESP: box, line, hp, distance, name, skeleton             ║
-- ║        Игроки — КРАСНЫЙ, NPC/Боты — ЗЕЛЁНЫЙ                    ║
-- ║  v26.0 ESP полностью переписан:                                 ║
-- ║   • GetBoundingBox + GetPivot вместо итерации BasePart          ║
-- ║   • Box из 4 линий Line — работает на Delta Android             ║
-- ║   • HP bar из 2 линий Line — нет Square багов                   ║
-- ║   • NPC скан: AiZones + широкий Workspace fallback              ║
-- ║   • Нет mutation NPCCache во время pairs-итерации               ║
-- ║   • NaN-guard для MaxHealth==0                                  ║
-- ║   • skelHide флаг — нет повторных вызовов каждый кадр           ║
-- ║  НЕ ТРОНУТО: лут, контейнеры, дропы, выходы, квесты,           ║
-- ║              hitmarker, radar, aimbot, lighting, GUI            ║
-- ╚══════════════════════════════════════════════════════════════════╝

local Players    = game:GetService("Players")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")
local RS         = game:GetService("ReplicatedStorage")
local LP         = Players.LocalPlayer

print("[OLLIE HUB v26.0] Android/Delta build loaded")

local D = Drawing
if not D then warn("[OLLIE] Drawing API недоступен"); return end

local FONT = Drawing.Fonts
    and (Drawing.Fonts.Plex or Drawing.Fonts.Monospace or Drawing.Fonts.UI)
    or 2

local CIRCLE_OK = pcall(function()
    local c = D.new("Circle"); c.Filled = true; c:Destroy()
end)

-- ══════════════════════════════════════════════════════════
-- Категории контейнеров (для лута) — НЕ ТРОНУТО
-- ══════════════════════════════════════════════════════════
local MILITARY_KEYS = {
    "Military","Weapon","Ammo","Gun","Rifle","Pistol","Army","Soldier","Tactical","Crate",
    "ABPOPA","Grenade","Satchel","Toolbox","KGB","Modification","Bench","Station",
    "Shipping","Safe","Filing","Cabinet","Locker","Arsenal","Armory","Box",
}
local MEDICAL_KEYS  = {
    "Med","Food","Water","Eat","Heal","Health","Pharmacy","Aid","Drink","Kitchen","Grocery",
    "Fridge","Bag","Sports","Medkit","Drug","Consumable",
}

local function containerCategory(name)
    if not name then return "other" end
    local lo = name:lower()
    if lo:find("hidden") or lo:find("cache") then return "hidden" end
    for _, k in ipairs(MEDICAL_KEYS) do
        if lo:find(k:lower()) then return "medical" end
    end
    for _, k in ipairs(MILITARY_KEYS) do
        if lo:find(k:lower()) then return "military" end
    end
    return "other"
end

local CAT_COLOR = {
    military = Color3.fromRGB(255, 220,  40),
    medical  = Color3.fromRGB( 60, 220,  80),
    hidden   = Color3.fromRGB(255,  50,  50),
    other    = Color3.fromRGB(160, 160, 160),
}

-- ══════════════════════════════════════════════════════════
-- Config
-- ══════════════════════════════════════════════════════════
local CFG = {
    MaxDistPlayer   = 800,
    MaxDistNPC      = 800,
    ShowPlayers     = true,
    ShowNPCs        = true,
    ShowBoxes       = true,
    ShowHP          = true,
    ShowName        = true,
    ShowDistance    = true,
    ShowLines       = true,
    ShowSkeleton    = false,

    ColPlayer       = Color3.fromRGB(255,  60,  60),
    ColNPC          = Color3.fromRGB( 60, 255,  60),
    ColDistText     = Color3.fromRGB(220, 220, 220),
    ColLine         = Color3.fromRGB(255,   0,   0),
    ColSkeleton     = Color3.fromRGB(255, 180,  60),

    BoxThick        = 2,
    HPBarW          = 4,
    TextSize        = 13,

    LootMaxDist     = 300,
    MaxLootVisible  = 40,
    LootFadeStart   = 0.50,
    LootTextNear    = 13,
    LootTextFar     = 9,
    LootDotRadius   = 5,
    MinValue        = 0,
    ShowContainers  = true,
    ShowCorpses     = true,
    ShowDrops       = true,
    ShowExits       = true,
    ShowQuests      = true,
    ShowMilitary    = true,
    ShowMedical     = true,
    ShowHidden      = true,
    ShowOther       = true,
    RemoveWhenOpened= true,
    ShowLootLines   = false,

    ColCorpse       = Color3.fromRGB(255,  70,  70),
    ColDrop         = Color3.fromRGB( 80, 220, 255),
    ColExit         = Color3.fromRGB( 60, 255, 120),
    ColQuest        = Color3.fromRGB(190, 100, 255),

    ShowHitmarker    = true,
    HitmarkerSize    = 10,
    HitmarkerTime    = 0.25,
    ShowHitsound     = true,
    HitsoundVol      = 0.6,
    ColHitmarker     = Color3.fromRGB(255,  60,  60),

    NoGrass          = false,
    NightMode        = false,
    Fullbright       = false,
    NoFog            = false,

    RadarOn          = true,
    RadarSize        = 160,
    RadarRange       = 350,
    RadarPos         = "TopRight",
    ColRadar         = Color3.fromRGB(  0, 220, 170),

    AimOn            = false,
    AimFOV           = 120,
    AimSpeed         = 0.14,
    AimSmoothing     = 6,
    AimPlayers       = true,
    AimNPCs          = false,
    AimPart          = "Head",
    AimPrediction    = true,
    AimPredictMult   = 0.08,
    AimLockDuration  = 0.5,
    ShowFOVCircle    = true,
    ColFOV           = Color3.fromRGB(255, 255, 255),
}

-- ── Price / Weapon maps ────────────────────────────────────
local PriceMap  = {}
local WeaponSet = {}

local function buildPriceMap()
    PriceMap = {}
    local list = RS:FindFirstChild("ItemsList")
    if not list then return end
    for _, item in ipairs(list:GetChildren()) do
        local props = item:FindFirstChild("ItemProperties")
        if props then
            local p = props:GetAttribute("Price")
            if p then PriceMap[item.Name] = p end
        end
    end
end

local function buildWeaponSet()
    WeaponSet = {}
    local rw = RS:FindFirstChild("RangedWeapons")
    if rw then
        for _, w in ipairs(rw:GetChildren()) do WeaponSet[w.Name] = true end
    end
end

local function price(n)
    if not n or n == "" then return 0 end
    return PriceMap[n] or 0
end

-- ── Camera ────────────────────────────────────────────────
local Cam
local function refreshCam() Cam = Workspace.CurrentCamera end

local function w2s(world)
    if not Cam then return Vector2.new(), false end
    local sp = Cam:WorldToViewportPoint(world)
    if sp.Z <= 0 then return Vector2.new(sp.X, sp.Y), false end
    return Vector2.new(sp.X, sp.Y), true
end

-- ── Helpers ───────────────────────────────────────────────
local function distStu(pos)
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return 99999 end
    return math.round((hrp.Position - pos).Magnitude)
end
local distM = distStu

local function getHRP()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getScreenBottom()
    if not Cam then return Vector2.new() end
    local vp = Cam.ViewportSize
    return Vector2.new(vp.X * 0.5, vp.Y - 4)
end

local function getPos(o)
    if not o or not o.Parent then return nil end
    if o:IsA("Model") then
        local ok, p = pcall(function() return o:GetPivot().Position end)
        if ok and p then return p end
        local b = o:FindFirstChildWhichIsA("BasePart", true)
        return b and b.Position
    elseif o:IsA("BasePart") then
        return o.Position
    end
end

local function safeStr(v) if v == nil then return "" end return tostring(v) end

local function cleanName(displayAttr, fallback)
    local s = displayAttr and tostring(displayAttr) or ""
    if s == "" or s == "?" or s:match("^%s*$") then s = fallback or "Unknown" end
    if #s > 20 and s:match("^%d+$") then s = fallback or "Unknown" end
    return s
end

local function smoothStep(t)
    t = math.clamp(t, 0, 1)
    return t * t * (3 - 2 * t)
end

-- ══════════════════════════════════════════════════════════
-- Drawing helpers (лут и прочее) — НЕ ТРОНУТО
-- ══════════════════════════════════════════════════════════
local function mkText(txt, col, pos, sz, trans)
    local d = D.new("Text")
    d.Text=safeStr(txt); d.Color=col; d.Size=sz or CFG.TextSize
    d.Center=true; d.Outline=true; d.OutlineColor=Color3.new(0,0,0)
    d.Position=pos; d.Font=FONT; d.Transparency=trans or 0; d.Visible=true
    return {obj=d}
end

local function mkSquare(col, filled, thick, trans)
    local s=D.new("Square"); s.Color=col; s.Filled=filled or false
    s.Visible=true; s.Thickness=thick or 1; s.Transparency=trans or 0
    return {obj=s}
end

local function mkLine(col, thick, trans)
    local l=D.new("Line"); l.Color=col; l.Thickness=thick or 1
    l.Transparency=trans or 0; l.Visible=true; return {obj=l}
end

local function mkCircle(col, radius, filled, trans)
    if not CIRCLE_OK then
        local s = D.new("Square"); s.Color=col; s.Filled=true
        s.Transparency=trans or 0.85; s.Visible=true
        return {obj=s, isSq=true}
    end
    local c = D.new("Circle")
    c.Color=col; c.Filled=filled ~= false; c.NumSides=16
    c.Radius=radius or 5; c.Transparency=trans or 0.85; c.Visible=true
    return {obj=c, isSq=false}
end

local function setCircle(e, pos, col, radius, trans)
    if not e or not e.obj then return end
    e.obj.Color=col; e.obj.Transparency=trans or 0.85; e.obj.Visible=true
    if e.isSq then
        local r = radius or 5
        e.obj.Position=Vector2.new(pos.X-r, pos.Y-r); e.obj.Size=Vector2.new(r*2,r*2)
    else
        e.obj.Position=pos; e.obj.Radius=radius or 5
    end
end

local function hide(e)  if e and e.obj then e.obj.Visible=false end end
local function kill(e)  if e and e.obj then pcall(function() e.obj:Destroy() end) end end

local function setT(e, txt, col, pos, sz, trans)
    if not e or not e.obj then return end
    e.obj.Text=safeStr(txt); e.obj.Color=col; e.obj.Position=pos
    if sz    then e.obj.Size=sz         end
    if trans then e.obj.Transparency=trans end
    e.obj.Visible=true
end

local function setBox(e, x, y, w, h, col, trans)
    if not e or not e.obj then return end
    e.obj.Position=Vector2.new(x,y); e.obj.Size=Vector2.new(w,h); e.obj.Color=col
    if trans then e.obj.Transparency=trans end; e.obj.Visible=true
end

local function setLine(e, fr, to, col, trans)
    if not e or not e.obj then return end
    e.obj.From=fr; e.obj.To=to; e.obj.Color=col
    if trans then e.obj.Transparency=trans end; e.obj.Visible=true
end

-- ══════════════════════════════════════════════════════════
-- v26.0: ESP ИГРОКИ + БОТЫ — полностью переписано
-- Метод: GetBoundingBox + GetPivot (как в реальных PD скриптах)
-- Box: 4 линии Drawing.Line — работает на Delta Android всегда
-- HP: 2 линии Drawing.Line (фон + заливка)
-- ══════════════════════════════════════════════════════════

-- ── Skeleton ──────────────────────────────────────────────
local SKEL_R15 = {
    {"Head","UpperTorso"},
    {"UpperTorso","LowerTorso"},
    {"LowerTorso","HumanoidRootPart"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"UpperTorso","LeftUpperArm"}, {"LeftUpperArm","LeftLowerArm"}, {"LeftLowerArm","LeftHand"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"LowerTorso","LeftUpperLeg"}, {"LeftUpperLeg","LeftLowerLeg"}, {"LeftLowerLeg","LeftFoot"},
}
local SKEL_R6 = {
    {"Head","Torso"},
    {"Torso","Right Arm"},{"Torso","Left Arm"},
    {"Torso","Right Leg"},{"Torso","Left Leg"},
}

local SkelLines = {}

local function skelClear(key)
    local d = SkelLines[key]; if not d then return end
    for _, l in ipairs(d.lines) do pcall(function() l:Destroy() end) end
    SkelLines[key] = nil
end

local function skelHide(key)
    local d = SkelLines[key]; if not d then return end
    if d.hidden then return end
    for _, l in ipairs(d.lines) do l.Visible = false end
    d.hidden = true
end

local function getSkelPairs(char)
    return char:FindFirstChild("UpperTorso") and SKEL_R15 or SKEL_R6
end

local function skelDraw(key, char, col)
    if not CFG.ShowSkeleton then skelHide(key); return end
    local pt = getSkelPairs(char)
    local n  = #pt
    if not SkelLines[key] then
        local lines = {}
        for i = 1, n do
            local l = D.new("Line")
            l.Color=col; l.Thickness=1; l.Transparency=0; l.Visible=false
            lines[i] = l
        end
        SkelLines[key] = {lines=lines, n=n, hidden=false}
    end
    local d = SkelLines[key]
    if d.n ~= n then
        for _, l in ipairs(d.lines) do pcall(function() l:Destroy() end) end
        local lines = {}
        for i = 1, n do
            local l = D.new("Line")
            l.Color=col; l.Thickness=1; l.Transparency=0; l.Visible=false
            lines[i] = l
        end
        d.lines=lines; d.n=n
    end
    d.hidden = false
    for i, pair in ipairs(pt) do
        local a = char:FindFirstChild(pair[1])
        local b = char:FindFirstChild(pair[2])
        local line = d.lines[i]
        if a and b then
            local sa, oka = w2s(a.Position)
            local sb, okb = w2s(b.Position)
            if oka and okb then
                line.From=sa; line.To=sb; line.Color=col; line.Visible=true
            else
                line.Visible=false
            end
        else
            line.Visible=false
        end
    end
end

-- ── ESP объекты (4 линии бокс + текст + HP + trace) ──────
local ESPData = {}

local function newESPEntry(col)
    local function L(c, th)
        local l = D.new("Line")
        l.Color=c or col; l.Thickness=th or 1
        l.Transparency=0; l.Visible=false
        return l
    end
    local function T(sz)
        local t = D.new("Text")
        t.Size=sz or CFG.TextSize; t.Center=true
        t.Outline=true; t.OutlineColor=Color3.new(0,0,0)
        t.Font=FONT; t.Transparency=0
        t.Color=col; t.Text=""; t.Visible=false
        return t
    end
    return {
        bTop   = L(col, CFG.BoxThick),   -- верхняя грань
        bBot   = L(col, CFG.BoxThick),   -- нижняя грань
        bLeft  = L(col, CFG.BoxThick),   -- левая грань
        bRight = L(col, CFG.BoxThick),   -- правая грань
        name   = T(CFG.TextSize),
        dist   = T(CFG.TextSize),
        hpBg   = L(Color3.fromRGB(30,30,30), CFG.HPBarW),
        hpFill = L(Color3.fromRGB(80,255,80), CFG.HPBarW),
        trace  = L(CFG.ColLine, 1),
    }
end

local function killESP(e)
    if not e then return end
    for _, k in ipairs({"bTop","bBot","bLeft","bRight","name","dist","hpBg","hpFill","trace"}) do
        if e[k] then pcall(function() e[k]:Destroy() end) end
    end
end

local function hideESP(e)
    if not e then return end
    for _, k in ipairs({"bTop","bBot","bLeft","bRight","name","dist","hpBg","hpFill","trace"}) do
        if e[k] then e[k].Visible=false end
    end
end

local function espClear(key)
    local e = ESPData[key]; if not e then return end
    killESP(e); ESPData[key]=nil; skelClear(key)
end

local function espHideKey(key)
    local e = ESPData[key]; if not e then return end
    hideESP(e); skelHide(key)
end

-- ── HP утилиты ───────────────────────────────────────────
local function safeRatio(hum)
    local mx = hum.MaxHealth
    if not mx or mx ~= mx or mx <= 0 then return 1 end
    local r = hum.Health / mx
    if r ~= r then return 1 end
    return math.clamp(r, 0, 1)
end

local function hpColor(ratio)
    if ratio > 0.5 then
        return Color3.fromRGB(math.round((1-ratio)*2*255), 255, 0)
    else
        return Color3.fromRGB(255, math.round(ratio*2*255), 0)
    end
end

-- ── Получить box через GetBoundingBox + GetPivot ─────────
-- Метод взят из реальных Project Delta ESP скриптов (Nafe03/project-delta)
-- Не зависит от Transparency, работает с любым ригом
local function getCharQuad(char)
    if not Cam then return nil end

    -- GetPivot — центр модели
    local ok1, pivot = pcall(function() return char:GetPivot() end)
    if not ok1 or not pivot then return nil end

    -- GetBoundingBox — реальный размер
    local ok2, bbcf, bbsize = pcall(function() return char:GetBoundingBox() end)
    if not ok2 or not bbsize then return nil end

    -- Проверяем HumanoidRootPart для offset
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end

    -- Offset R6: смещаем pivot вниз как в оригинальном ESP.lua
    local hum = char:FindFirstChildOfClass("Humanoid")
    local isR6 = hum and hum.RigType == Enum.HumanoidRigType.R6
    if isR6 then
        pivot = pivot * CFrame.new(0, -1.75, 0)
    end

    local halfX = math.clamp(bbsize.X, 1, 15) / 2
    local halfY = math.clamp(bbsize.Y, 1, 15) / 2

    -- 4 угловые точки в мировом пространстве
    local topRight    = (pivot * CFrame.new(-halfX,  halfY, 0)).Position
    local topLeft     = (pivot * CFrame.new( halfX,  halfY, 0)).Position
    local bottomLeft  = (pivot * CFrame.new( halfX, -halfY, 0)).Position
    local bottomRight = (pivot * CFrame.new(-halfX, -halfY, 0)).Position
    local boxTop      = (pivot * CFrame.new(0,  halfY + 0.3, 0)).Position
    local boxBottom   = (pivot * CFrame.new(0, -halfY, 0)).Position

    -- Проецируем на экран
    local sTR, okTR = w2s(topRight)
    local sTL, okTL = w2s(topLeft)
    local sBL, okBL = w2s(bottomLeft)
    local sBR, okBR = w2s(bottomRight)

    -- Хотя бы один угол на экране — рисуем
    if not (okTR or okTL or okBL or okBR) then return nil end

    local sTop,    _ = w2s(boxTop)
    local sBottom, _ = w2s(boxBottom)
    local sPivot,  _ = w2s(pivot.Position)

    return {
        TR=sTR, TL=sTL, BL=sBL, BR=sBR,
        top=sTop, bottom=sBottom, pivot=sPivot,
        cx = sPivot.X,
    }
end

-- ── Основной draw одного entity ──────────────────────────
local function espDraw(key, char, hum, dist, col, displayName)
    if not char or not char.Parent  then espClear(key); return end
    if not hum  or not hum.Parent   then espClear(key); return end
    if hum.Health <= 0              then espClear(key); return end

    local q = getCharQuad(char)
    if not q then espHideKey(key); return end

    if not ESPData[key] then
        ESPData[key] = newESPEntry(col)
    end
    local e = ESPData[key]

    local th = CFG.BoxThick

    -- ── Box (4 линии: top, bottom, left, right) ──────────
    if CFG.ShowBoxes then
        -- top: TL → TR
        e.bTop.From=q.TL; e.bTop.To=q.TR; e.bTop.Color=col; e.bTop.Thickness=th; e.bTop.Visible=true
        -- bottom: BL → BR
        e.bBot.From=q.BL; e.bBot.To=q.BR; e.bBot.Color=col; e.bBot.Thickness=th; e.bBot.Visible=true
        -- left: TL → BL
        e.bLeft.From=q.TL; e.bLeft.To=q.BL; e.bLeft.Color=col; e.bLeft.Thickness=th; e.bLeft.Visible=true
        -- right: TR → BR
        e.bRight.From=q.TR; e.bRight.To=q.BR; e.bRight.Color=col; e.bRight.Thickness=th; e.bRight.Visible=true
    else
        e.bTop.Visible=false; e.bBot.Visible=false
        e.bLeft.Visible=false; e.bRight.Visible=false
    end

    -- ── Имя ──────────────────────────────────────────────
    if CFG.ShowName then
        local lbl = (displayName or char.Name):sub(1,24)
        e.name.Text=lbl; e.name.Color=col; e.name.Size=CFG.TextSize
        e.name.Position=Vector2.new(q.cx, q.top.Y - CFG.TextSize - 2)
        e.name.Visible=true
    else
        e.name.Visible=false
    end

    -- ── Дистанция ─────────────────────────────────────────
    if CFG.ShowDistance then
        e.dist.Text=tostring(dist).."st"; e.dist.Color=CFG.ColDistText
        e.dist.Size=CFG.TextSize
        e.dist.Position=Vector2.new(q.cx, q.bottom.Y + 3)
        e.dist.Visible=true
    else
        e.dist.Visible=false
    end

    -- ── HP бар (вертикальный, слева от бокса) ────────────
    if CFG.ShowHP then
        local ratio = safeRatio(hum)
        local barW  = CFG.HPBarW
        -- X позиция: левый край бокса минус отступ
        local leftX = math.min(q.TL.X, q.BL.X) - barW - 2
        local topY  = q.top.Y
        local botY  = q.bottom.Y
        local height = botY - topY

        -- фон
        e.hpBg.From=Vector2.new(leftX, topY); e.hpBg.To=Vector2.new(leftX, botY)
        e.hpBg.Color=Color3.fromRGB(30,30,30); e.hpBg.Thickness=barW
        e.hpBg.Transparency=0.4; e.hpBg.Visible=true

        -- заливка HP
        if ratio > 0.01 then
            local fillTopY = botY - height * ratio
            e.hpFill.From=Vector2.new(leftX, fillTopY); e.hpFill.To=Vector2.new(leftX, botY)
            e.hpFill.Color=hpColor(ratio); e.hpFill.Thickness=barW
            e.hpFill.Transparency=0; e.hpFill.Visible=true
        else
            e.hpFill.Visible=false
        end
    else
        e.hpBg.Visible=false; e.hpFill.Visible=false
    end

    -- ── Trace line ────────────────────────────────────────
    if CFG.ShowLines then
        local sb = getScreenBottom()
        e.trace.From=sb; e.trace.To=Vector2.new(q.cx, q.bottom.Y)
        e.trace.Color=CFG.ColLine; e.trace.Thickness=1
        e.trace.Transparency=0; e.trace.Visible=true
    else
        e.trace.Visible=false
    end

    -- ── Скелет ───────────────────────────────────────────
    skelDraw(key, char, col)
end

-- ══════════════════════════════════════════════════════════
-- v26.0: NPC cache — широкий скан
-- ══════════════════════════════════════════════════════════
local NPCCache = {}

local NPC_ROOTS = {
    "Bots","NPCs","Entities","Enemies","Mobs",
    "Characters","AI","Bandits","Guards","World","Map","Level",
}

local function getNPCDisplayName(m)
    local dn = m:GetAttribute("DisplayName")
    if dn and type(dn)=="string" and dn~="" then return dn:sub(1,24) end
    local an = m:GetAttribute("Name")
    if an and type(an)=="string" and an~="" then return an:sub(1,24) end
    local base = m.Name:gsub("_%d+$","")
    return (base~="" and base or "Bot"):sub(1,24)
end

local function buildPlayerCharSet()
    local s = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then s[p.Character]=true end
    end
    return s
end

local function updateNPCCache()
    local playerChars = buildPlayerCharSet()
    local stillSeen   = {}

    local function tryAdd(m)
        if not m or not m:IsA("Model") then return end
        if m == LP.Character            then return end
        if playerChars[m]               then return end
        local hum = m:FindFirstChildOfClass("Humanoid")
        local hrp = m:FindFirstChild("HumanoidRootPart")
        if not hum or not hrp or hum.Health <= 0 then return end
        stillSeen[m] = true
        if NPCCache[m] then
            NPCCache[m].hrp=hrp; NPCCache[m].hum=hum
        else
            NPCCache[m] = {
                hrp=hrp, hum=hum,
                dist=distM(hrp.Position),
                displayName=getNPCDisplayName(m),
            }
        end
    end

    local function scanFolder(folder, depth)
        if not folder or depth > 4 then return end
        for _, child in ipairs(folder:GetChildren()) do
            tryAdd(child)
            if child:IsA("Folder") or child:IsA("Model") then
                scanFolder(child, depth+1)
            end
        end
    end

    -- AiZones — главный контейнер ботов в Project Delta
    local az = Workspace:FindFirstChild("AiZones")
    if az then
        for _, zone in ipairs(az:GetChildren()) do
            scanFolder(zone, 0)
        end
    end

    -- Дополнительные корни
    for _, rootName in ipairs(NPC_ROOTS) do
        local root = Workspace:FindFirstChild(rootName)
        if root then scanFolder(root, 0) end
    end

    -- Широкий fallback: Workspace первый уровень
    -- (ловит ботов прямо в Workspace)
    for _, m in ipairs(Workspace:GetChildren()) do
        tryAdd(m)
    end

    -- Удаляем despawned/мёртвых
    local gone = nil
    for m in pairs(NPCCache) do
        if not stillSeen[m] then
            if not gone then gone={} end
            gone[#gone+1]=m
        end
    end
    if gone then
        for _, m in ipairs(gone) do
            espClear(m); NPCCache[m]=nil
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- v26.0: espRender — без mutation NPCCache во время итерации
-- ══════════════════════════════════════════════════════════
local function espRender()
    if not Cam then return end
    local seen = {}

    -- ── Игроки ───────────────────────────────────────────
    if CFG.ShowPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p == LP then continue end
            if not p.Parent then espClear(p); continue end
            local char = p.Character
            local hum  = char and char:FindFirstChildOfClass("Humanoid")
            local hrp  = char and char:FindFirstChild("HumanoidRootPart")
            if char and hum and hrp and hum.Health > 0 then
                local d = distM(hrp.Position)
                if d <= CFG.MaxDistPlayer then
                    seen[p] = true
                    local name = p.DisplayName ~= "" and p.DisplayName or p.Name
                    espDraw(p, char, hum, d, CFG.ColPlayer, name)
                else
                    espHideKey(p)
                end
            else
                espClear(p)
            end
        end
    end

    -- ── NPC / Боты ───────────────────────────────────────
    if CFG.ShowNPCs then
        local toRemove = nil
        for m, data in pairs(NPCCache) do
            if not m.Parent or not data.hum or not data.hum.Parent
                or data.hum.Health <= 0 then
                if not toRemove then toRemove={} end
                toRemove[#toRemove+1]=m
            else
                local d = data.hrp and data.hrp.Parent
                    and distM(data.hrp.Position) or 99999
                data.dist = d
                if d <= CFG.MaxDistNPC then
                    seen[m] = true
                    espDraw(m, m, data.hum, d, CFG.ColNPC, data.displayName)
                else
                    espHideKey(m)
                end
            end
        end
        if toRemove then
            for _, m in ipairs(toRemove) do
                espClear(m); NPCCache[m]=nil
            end
        end
    end

    -- Уничтожаем Drawing для исчезнувших entity
    for key in pairs(ESPData) do
        if not seen[key] then espClear(key) end
    end
end

-- ══════════════════════════════════════════════════════════
-- Weapon lookup — НЕ ТРОНУТО
-- ══════════════════════════════════════════════════════════
local WCache={}; local W_TTL=1.2
local wCacheLastClean=0; local W_CLEAN_INT=30

local function cleanWCache()
    local now=tick()
    if now-wCacheLastClean<W_CLEAN_INT then return end
    wCacheLastClean=now
    local dead={}
    for name,entry in pairs(WCache) do
        if now-entry.t>W_TTL*10 then dead[#dead+1]=name end
    end
    for _,name in ipairs(dead) do WCache[name]=nil end
end

local function getWeapon(player)
    if not player or not player.Parent then return nil end
    local now=tick(); local c=WCache[player.Name]
    if c and now-c.t<W_TTL then return c.w end
    local w=nil
    local pf=RS:FindFirstChild("Players"); local pp=pf and pf:FindFirstChild(player.Name)
    if pp then
        local gv=pp:FindFirstChild("GameplayVariables")
        local hb=gv and gv:FindFirstChild("Hotbar")
        if hb then
            for _,v in pairs(hb:GetAttributes()) do
                if type(v)=="string" and v~="" then
                    if WeaponSet[v] then w=v; break end
                    if not w then w=v end
                end
            end
        end
    end
    WCache[player.Name]={w=w,t=now}; return w
end

-- ══════════════════════════════════════════════════════════
-- Loot cache + watch — НЕ ТРОНУТО
-- ══════════════════════════════════════════════════════════
local LootCache={}
local LootDraw={}
local WatchedContainers={}
local AttrConns={}
local PromptConns={}
local lastWatchClean=0
local WATCH_CLEAN_INT=10

local OpenedContainers = setmetatable({}, {__mode = "k"})
local PlayerOpened     = setmetatable({}, {__mode = "k"})

local function killLootDraw(obj)
    local d=LootDraw[obj]
    if not d then return end
    if d.circle then kill(d.circle) end
    if d.lbl    then kill(d.lbl)    end
    if d.line   then kill(d.line)   end
    LootDraw[obj]=nil
end

local function killLootDrawDead()
    local dead={}
    for obj in pairs(LootDraw) do
        if not LootCache[obj] then dead[#dead+1]=obj end
    end
    for _,obj in ipairs(dead) do killLootDraw(obj) end
end

local function purgeContainer(obj, markOpened)
    if not obj then return end
    if markOpened then OpenedContainers[obj] = true end
    PlayerOpened[obj] = nil
    LootCache[obj]    = nil
    killLootDraw(obj)
end

local function hookPrompt(c)
    if PromptConns[c] and #PromptConns[c] > 0 then return true end
    local connected = false
    local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        pcall(function()
            if not PromptConns[c] then PromptConns[c] = {} end
            local conn = prompt.PromptTriggered:Connect(function(_player)
                PlayerOpened[c] = true
                purgeContainer(c, true)
            end)
            table.insert(PromptConns[c], conn)
            connected = true
        end)
        pcall(function()
            local conn = prompt.PromptButtonHoldBegan:Connect(function(_player)
                PlayerOpened[c] = true
                purgeContainer(c, true)
            end)
            table.insert(PromptConns[c], conn)
        end)
    end
    local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function()
            if not PromptConns[c] then PromptConns[c] = {} end
            local conn = cd.MouseClick:Connect(function(_player)
                PlayerOpened[c] = true
                purgeContainer(c, true)
            end)
            table.insert(PromptConns[c], conn)
            connected = true
        end)
    end
    return connected
end

local function hookContainerAttrs(c)
    if WatchedContainers[c] then return end
    WatchedContainers[c] = true
    local hookedAt = tick()
    pcall(function()
        local conn = c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function()
            if c:GetAttribute("CanSpawnLoot") == false then purgeContainer(c, true) end
        end)
        table.insert(AttrConns, conn)
    end)
    pcall(function()
        local conn = c:GetAttributeChangedSignal("IsOpened"):Connect(function()
            if c:GetAttribute("IsOpened") == true then purgeContainer(c, true) end
        end)
        table.insert(AttrConns, conn)
    end)
    local inv = c:FindFirstChild("Inventory")
    if inv then
        local function onInvChanged()
            if tick() - hookedAt < 2 then return end
            purgeContainer(c, true)
        end
        table.insert(AttrConns, inv.ChildAdded:Connect(onInvChanged))
        table.insert(AttrConns, inv.ChildRemoved:Connect(onInvChanged))
    end
end

local function watchContainer(c) hookContainerAttrs(c); hookPrompt(c) end

local WatchedCorpses = {}
local function watchCorpseInv(corpse)
    if WatchedCorpses[corpse] then return end
    WatchedCorpses[corpse] = true
    local inv = corpse:FindFirstChild("Inventory")
    if not inv then return end
    table.insert(AttrConns, inv.ChildRemoved:Connect(function()
        if not CFG.RemoveWhenOpened then return end
        if #inv:GetChildren() == 0 then purgeContainer(corpse, true) end
    end))
end

local function cleanWatchedContainers()
    local now=tick()
    if now-lastWatchClean<WATCH_CLEAN_INT then return end
    lastWatchClean=now
    local dead={}
    for c in pairs(WatchedContainers) do
        if not c or not c.Parent then dead[#dead+1]=c end
    end
    for _,c in ipairs(dead) do
        WatchedContainers[c]=nil; OpenedContainers[c]=nil; PlayerOpened[c]=nil
        LootCache[c]=nil; killLootDraw(c)
        if PromptConns[c] then
            for _, conn in ipairs(PromptConns[c]) do pcall(function() conn:Disconnect() end) end
            PromptConns[c]=nil
        end
    end
end

local CONTAINER_SCAN_ROOTS = {"Containers","Map","World","Level","Props","Loot","Objects","Interactables"}

local function isLootContainer(obj)
    if not obj:IsA("Model") and not obj:IsA("BasePart") then return false end
    if obj:GetAttribute("CanSpawnLoot") ~= nil then return true end
    local lo = obj.Name:lower()
    local KNOWN = {
        "military box","military crate","med bag","medical bag","satchel bag","kgb satchel",
        "sports bag","shipping crate","abpopa box","abpopa crate","grenade crate",
        "filing cabinet","cash register","fridge","safe","toolbox",
        "modification station","modification bench","hidden cache",
    }
    for _,k in ipairs(KNOWN) do
        if lo:find(k,1,true) then return true end
    end
    if obj:FindFirstChild("Inventory") then return true end
    return false
end

local function scanContainerFolder(folder, newCache, maxD)
    if not folder then return end
    for _,c in ipairs(folder:GetChildren()) do
        if OpenedContainers[c] then continue end
        if not isLootContainer(c) then
            if c:IsA("Folder") or c:IsA("Model") then scanContainerFolder(c, newCache, maxD) end
            continue
        end
        pcall(watchContainer, c)
        if CFG.RemoveWhenOpened then
            if c:GetAttribute("CanSpawnLoot")==false or c:GetAttribute("IsOpened")==true then
                OpenedContainers[c]=true; killLootDraw(c); continue
            end
        end
        local pos=getPos(c); if not pos then continue end
        local d=distM(pos); if d>maxD then continue end
        local cname=cleanName(c:GetAttribute("DisplayName"), c.Name)
        local cat=containerCategory(cname)
        if cat=="military" and not CFG.ShowMilitary then continue end
        if cat=="medical"  and not CFG.ShowMedical  then continue end
        if cat=="hidden"   and not CFG.ShowHidden   then continue end
        if cat=="other"    and not CFG.ShowOther    then continue end
        newCache[c]={pos=pos, col=CAT_COLOR[cat], ltype="container", cat=cat, dist=d, distStr=d.."st"}
    end
end

local function updateLootCache()
    local newCache={}
    local maxD=CFG.LootMaxDist
    if CFG.ShowContainers then
        for _,rootName in ipairs(CONTAINER_SCAN_ROOTS) do
            scanContainerFolder(Workspace:FindFirstChild(rootName), newCache, maxD)
        end
    end
    local droots=Workspace:FindFirstChild("DroppedItems")
    if droots then
        for _,dr in ipairs(droots:GetChildren()) do
            if OpenedContainers[dr] then continue end
            local pos=getPos(dr); if not pos then continue end
            local dm=distM(pos); if dm>maxD then continue end
            local name=cleanName(dr:GetAttribute("DisplayName"),dr.Name)
            local isCorpse=dr:FindFirstChildOfClass("Humanoid")~=nil
            local inv=dr:FindFirstChild("Inventory")
            local cnt=inv and #inv:GetChildren() or 0
            if isCorpse then
                if not CFG.ShowCorpses then continue end
                pcall(watchContainer, dr); pcall(watchCorpseInv, dr)
                if CFG.RemoveWhenOpened and dr:GetAttribute("CanSpawnLoot")==false then
                    OpenedContainers[dr]=true; killLootDraw(dr); continue
                end
                newCache[dr]={pos=pos,col=CFG.ColCorpse,ltype="corpse",dist=dm,distStr=dm.."st",label=name.." "..cnt.."шт"}
            else
                if not CFG.ShowDrops then continue end
                local v=price(name)
                if CFG.MinValue>0 and v<CFG.MinValue then continue end
                newCache[dr]={pos=pos,col=CFG.ColDrop,ltype="drop",dist=dm,distStr=dm.."st",label=name}
            end
        end
    end
    local no=Workspace:FindFirstChild("NoCollision")
    local ex=no and no:FindFirstChild("ExitLocations")
    if ex and CFG.ShowExits then
        for _,e in ipairs(ex:GetChildren()) do
            local pos=getPos(e); if not pos then continue end
            local dm=distM(pos); if dm>maxD then continue end
            newCache[e]={pos=pos,col=CFG.ColExit,ltype="exit",dist=dm,distStr=dm.."st",label="EXIT"}
        end
    end
    local qroot=Workspace:FindFirstChild("QuestItems")
    if qroot and CFG.ShowQuests then
        for _,q in ipairs(qroot:GetChildren()) do
            if q:GetAttribute("Hidden")==true then continue end
            local pos=getPos(q); if not pos then continue end
            local dm=distM(pos); if dm>maxD then continue end
            local qname=cleanName(q:GetAttribute("DisplayName"),q.Name)
            newCache[q]={pos=pos,col=CFG.ColQuest,ltype="quest",dist=dm,distStr=dm.."st",label=qname}
        end
    end
    LootCache=newCache
    cleanWatchedContainers()
end

-- ══════════════════════════════════════════════════════════
-- Loot drawing — НЕ ТРОНУТО
-- ══════════════════════════════════════════════════════════
local _sortBuf={}
local _sortN=0

local function lootAlpha(dist, maxDist)
    local t=math.clamp(dist/math.max(maxDist,1),0,1)
    local fs=math.clamp(CFG.LootFadeStart,0,0.99)
    local denom=math.max(1-fs,0.01)
    local fadeT=math.clamp((t-fs)/denom,0,1)
    local alpha=1-fadeT*fadeT
    local sz=math.floor(CFG.LootTextNear+(CFG.LootTextFar-CFG.LootTextNear)*t+0.5)
    return alpha, sz
end

local function drawLootLayer()
    if not Cam then return end
    killLootDrawDead()
    _sortN=0
    for obj,data in pairs(LootCache) do
        _sortN=_sortN+1
        _sortBuf[_sortN]={obj=obj,data=data}
    end
    for i=_sortN+1,#_sortBuf do _sortBuf[i]=nil end
    if _sortN>1 then
        local sl=table.move(_sortBuf,1,_sortN,1,{})
        table.sort(sl,function(a,b) return (a.data.dist or 0)>(b.data.dist or 0) end)
        table.move(sl,1,_sortN,1,_sortBuf)
    end
    local maxV=CFG.MaxLootVisible
    local startIdx=_sortN>maxV and (_sortN-maxV+1) or 1
    local maxD=CFG.LootMaxDist
    for idx=1,_sortN do
        local entry=_sortBuf[idx]; if not entry then continue end
        local obj=entry.obj; local data=entry.data
        if idx<startIdx then
            local dd=LootDraw[obj]
            if dd then hide(dd.circle); hide(dd.lbl); if dd.line then hide(dd.line) end end
            continue
        end
        local sp,on=w2s(data.pos+Vector3.new(0,1.4,0))
        if not on then
            local dd=LootDraw[obj]
            if dd then hide(dd.circle); hide(dd.lbl); if dd.line then hide(dd.line) end end
            continue
        end
        local dist=data.dist or 0
        local alpha,textSz=lootAlpha(dist,maxD)
        local col=data.col
        local isContainer=data.ltype=="container"
        if not LootDraw[obj] then
            local circ=mkCircle(col, CFG.LootDotRadius, not isContainer, 1-alpha*0.15)
            LootDraw[obj]={ circle=circ, lbl=mkText("",col,sp,textSz,alpha), line=nil }
        end
        local dd=LootDraw[obj]
        local rad = isContainer and (CFG.LootDotRadius+1) or CFG.LootDotRadius
        setCircle(dd.circle, sp, col, rad, 1-(alpha*0.1))
        local distLabel = data.distStr or (dist.."m")
        setT(dd.lbl, distLabel, col, Vector2.new(sp.X, sp.Y+rad+3), textSz, alpha)
        if CFG.ShowLootLines and not isContainer then
            if not dd.line then dd.line=mkLine(col,1,0.4) end
            setLine(dd.line, getScreenBottom(), sp, col, math.clamp(0.25+(1-alpha)*0.35,0.25,0.6))
        elseif dd.line then
            hide(dd.line)
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- Hitmarker — НЕ ТРОНУТО
-- ══════════════════════════════════════════════════════════
local HM_LINES={}; local HM_POOL={}

local function getHMLines()
    local n = #HM_POOL
    if n > 0 then
        local sl = HM_POOL[n]; HM_POOL[n] = nil; return sl
    end
    local lines={}
    for i=1,4 do
        local l=D.new("Line"); l.Color=CFG.ColHitmarker; l.Thickness=2; l.Visible=false; lines[i]=l
    end
    return lines
end

local function spawnHitmarker()
    if not Cam then return end
    local vp=Cam.ViewportSize; local cx=vp.X*0.5; local cy=vp.Y*0.5; local s=CFG.HitmarkerSize
    local lines=getHMLines(); local gap=3
    local offsets={
        {Vector2.new(cx,cy-gap),Vector2.new(cx,cy-s)},
        {Vector2.new(cx,cy+gap),Vector2.new(cx,cy+s)},
        {Vector2.new(cx-gap,cy),Vector2.new(cx-s,cy)},
        {Vector2.new(cx+gap,cy),Vector2.new(cx+s,cy)},
    }
    for i,l in ipairs(lines) do
        l.Color=CFG.ColHitmarker; l.From=offsets[i][1]; l.To=offsets[i][2]
        l.Transparency=0; l.Visible=true
    end
    HM_LINES[#HM_LINES+1]={lines=lines,expireAt=tick()+CFG.HitmarkerTime}
end

local function updateHitmarkers()
    local now=tick(); local i=1
    while i<=#HM_LINES do
        local entry=HM_LINES[i]; local rem=entry.expireAt-now
        if rem<=0 then
            for _,l in ipairs(entry.lines) do l.Visible=false end
            HM_POOL[#HM_POOL+1]=entry.lines
            local last=#HM_LINES
            HM_LINES[i]=HM_LINES[last]; HM_LINES[last]=nil
        else
            local alpha=math.clamp(rem/CFG.HitmarkerTime,0,1)
            for _,l in ipairs(entry.lines) do l.Transparency=1-alpha end
            i=i+1
        end
    end
end

local HitSound=nil
local function ensureHitsound()
    if HitSound and HitSound.Parent then return end
    pcall(function()
        local s=Instance.new("Sound"); s.SoundId="rbxassetid://264486467"
        s.Volume=CFG.HitsoundVol; s.RollOffMaxDistance=0; s.Parent=LP.PlayerGui; HitSound=s
    end)
end
local function playHitsound()
    if not CFG.ShowHitsound then return end
    ensureHitsound()
    if HitSound then HitSound.Volume=CFG.HitsoundVol; pcall(function() HitSound:Play() end) end
end
local hitConn=nil
local function connectHitEvent()
    if hitConn then return end
    local function tryConnect()
        local remotes=RS:FindFirstChild("Events") or RS:FindFirstChild("Remotes") or RS
        for _,name in ipairs({"HitEvent","DamageEvent","Hit","OnHit","HitConfirm"}) do
            local ev=remotes:FindFirstChild(name)
            if ev and ev:IsA("RemoteEvent") then
                hitConn=ev.OnClientEvent:Connect(function()
                    if CFG.ShowHitmarker then spawnHitmarker() end; playHitsound()
                end)
                return true
            end
        end
        return false
    end
    if not tryConnect() then hitConn=RunService.Heartbeat:Connect(function() end) end
end

-- ══════════════════════════════════════════════════════════
-- Radar — НЕ ТРОНУТО
-- ══════════════════════════════════════════════════════════
local RadObjs={}; local Blips={}; local BlipN=0

local function getBlip()
    for i=1,BlipN do if not Blips[i].used then Blips[i].used=true; return Blips[i].obj end end
    local dot
    if CIRCLE_OK then dot=D.new("Circle"); dot.Filled=true; dot.NumSides=8
    else dot=D.new("Square"); dot.Filled=true end
    dot.Transparency=0.75; dot.Visible=false
    BlipN=BlipN+1; Blips[BlipN]={obj=dot,used=true}; return dot
end

local function resetBlips()
    for i=1,BlipN do
        Blips[i].obj.Visible=false
        Blips[i].used=false
    end
end

local function ensureRadarObjs(center,r)
    if not RadObjs.bg then
        RadObjs.bg=D.new("Circle"); RadObjs.bg.Filled=true; RadObjs.bg.NumSides=64
        RadObjs.bg.Color=Color3.new(0,0,0); RadObjs.bg.Transparency=0.35; RadObjs.bg.Visible=true
    end
    RadObjs.bg.Position=center; RadObjs.bg.Radius=r
    if not RadObjs.ring then
        RadObjs.ring=D.new("Circle"); RadObjs.ring.Filled=false; RadObjs.ring.NumSides=64
        RadObjs.ring.Thickness=1.5; RadObjs.ring.Transparency=0.3; RadObjs.ring.Visible=true
    end
    RadObjs.ring.Color=CFG.ColRadar; RadObjs.ring.Position=center; RadObjs.ring.Radius=r
    if not RadObjs.ring2 then
        RadObjs.ring2=D.new("Circle"); RadObjs.ring2.Filled=false; RadObjs.ring2.NumSides=64
        RadObjs.ring2.Thickness=1; RadObjs.ring2.Transparency=0.6; RadObjs.ring2.Visible=true
    end
    RadObjs.ring2.Color=CFG.ColRadar; RadObjs.ring2.Position=center; RadObjs.ring2.Radius=r*0.5
    if not RadObjs.cross1 then
        RadObjs.cross1=D.new("Line"); RadObjs.cross1.Thickness=1; RadObjs.cross1.Transparency=0.5; RadObjs.cross1.Visible=true
        RadObjs.cross2=D.new("Line"); RadObjs.cross2.Thickness=1; RadObjs.cross2.Transparency=0.5; RadObjs.cross2.Visible=true
    end
    local cs=5
    RadObjs.cross1.Color=CFG.ColRadar; RadObjs.cross1.From=center-Vector2.new(cs,0); RadObjs.cross1.To=center+Vector2.new(cs,0)
    RadObjs.cross2.Color=CFG.ColRadar; RadObjs.cross2.From=center-Vector2.new(0,cs); RadObjs.cross2.To=center+Vector2.new(0,cs)
    if not RadObjs.north then
        RadObjs.north=D.new("Text"); RadObjs.north.Text="N"; RadObjs.north.Color=CFG.ColRadar
        RadObjs.north.Size=11; RadObjs.north.Center=true; RadObjs.north.Outline=true
        RadObjs.north.Transparency=0; RadObjs.north.Visible=true; RadObjs.north.Font=FONT
    end
    RadObjs.north.Position=Vector2.new(center.X,center.Y-r+11)
end

local function destroyRadarObjs()
    for k,v in pairs(RadObjs) do
        if v and v.Destroy then pcall(function() v:Destroy() end) end; RadObjs[k]=nil
    end
end

local function drawRadar()
    if not CFG.RadarOn then destroyRadarObjs(); resetBlips(); return end
    if not Cam then return end
    local vp=Cam.ViewportSize; local r=CFG.RadarSize*0.5
    local cx,cy
    if     CFG.RadarPos=="TopLeft"     then cx,cy=r+14,r+14
    elseif CFG.RadarPos=="BottomRight" then cx,cy=vp.X-r-14,vp.Y-r-14
    else                                    cx,cy=vp.X-r-14,r+14 end
    local center=Vector2.new(cx,cy)
    ensureRadarObjs(center,r); resetBlips()
    local hrp=getHRP(); if not hrp then return end
    local origin=hrp.Position; local scale=r/CFG.RadarRange
    local function plot(wpos,col,dotR,fade)
        local delta=wpos-origin
        if delta.Magnitude>CFG.RadarRange then return end
        local dp=center+Vector2.new(delta.X*scale,-delta.Z*scale)
        local off=(dp-center).Magnitude; if off>r then return end
        local edgeFade=fade and (1-math.clamp(off/r,0.6,1))/0.4 or 1
        local dot=getBlip()
        dot.Color=col; dot.Transparency=math.clamp(0.6+(1-edgeFade)*0.3,0.6,0.9)
        dot.Position=dp
        if CIRCLE_OK then dot.Radius=(dotR or 3) else dot.Size=Vector2.new((dotR or 3)*2,(dotR or 3)*2) end
        dot.Visible=true
    end
    if CFG.ShowPlayers then
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=LP then
                local c2=p.Character; local rr=c2 and c2:FindFirstChild("HumanoidRootPart")
                if rr then plot(rr.Position,CFG.ColPlayer,4,true) end
            end
        end
    end
    if CFG.ShowNPCs then
        for _,data in pairs(NPCCache) do
            if data.hrp and data.hrp.Parent then
                plot(data.hrp.Position,CFG.ColNPC,3,true)
            end
        end
    end
    if CFG.ShowContainers then
        for _,data in pairs(LootCache) do
            if data.ltype=="container" then plot(data.pos,data.col,4,true) end
        end
    end
    if CFG.ShowExits then
        for _,data in pairs(LootCache) do
            if data.ltype=="exit" then plot(data.pos,CFG.ColExit,5,false) end
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- Lighting / No Grass — НЕ ТРОНУТО
-- ══════════════════════════════════════════════════════════
local origL={
    Brightness=Lighting.Brightness, FogEnd=Lighting.FogEnd,
    FogStart=Lighting.FogStart, ClockTime=Lighting.ClockTime, Ambient=Lighting.Ambient,
}
local function applyLighting()
    if CFG.Fullbright then
        Lighting.Brightness=3; Lighting.ClockTime=12; Lighting.Ambient=Color3.fromRGB(180,180,180)
    elseif CFG.NightMode then
        Lighting.Brightness=0; Lighting.ClockTime=0; Lighting.Ambient=Color3.fromRGB(15,15,30)
    else
        Lighting.Brightness=origL.Brightness; Lighting.ClockTime=origL.ClockTime; Lighting.Ambient=origL.Ambient
    end
    Lighting.FogEnd=CFG.NoFog and 1e6 or origL.FogEnd
    Lighting.FogStart=CFG.NoFog and 1e6 or origL.FogStart
end
local origGrassOn=nil
local function applyNoGrass()
    local terrain=Workspace:FindFirstChildOfClass("Terrain"); if not terrain then return end
    if origGrassOn==nil then origGrassOn=terrain.Decoration end
    terrain.Decoration=not CFG.NoGrass
end

-- ══════════════════════════════════════════════════════════
-- Inventory Viewer — НЕ ТРОНУТО
-- ══════════════════════════════════════════════════════════
local InvGui=nil
local function showInventory(player)
    if InvGui and InvGui.Parent then InvGui:Destroy(); InvGui=nil end
    if not player then return end
    local pf=RS:FindFirstChild("Players"); local pp=pf and pf:FindFirstChild(player.Name)
    local inv=pp and pp:FindFirstChild("Inventory")
    local sg=Instance.new("ScreenGui"); sg.Name="OllieInvViewer"
    sg.ResetOnSpawn=false; sg.IgnoreGuiInset=true
    sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; sg.Parent=LP.PlayerGui
    local frame=Instance.new("Frame"); frame.Size=UDim2.new(0,300,0,400)
    frame.Position=UDim2.new(0.5,-150,0.5,-200); frame.BackgroundColor3=Color3.fromRGB(20,20,25)
    frame.BorderSizePixel=0; frame.Parent=sg
    local title=Instance.new("TextLabel"); title.Size=UDim2.new(1,0,0,36)
    title.Text="  "..player.Name; title.TextColor3=Color3.fromRGB(100,220,255)
    title.BackgroundColor3=Color3.fromRGB(12,12,16); title.BorderSizePixel=0
    title.Font=Enum.Font.GothamBold; title.TextSize=15; title.Parent=frame
    local closeBtn=Instance.new("TextButton"); closeBtn.Size=UDim2.new(0,30,0,30)
    closeBtn.Position=UDim2.new(1,-33,0,3); closeBtn.Text="✕"
    closeBtn.TextColor3=Color3.fromRGB(255,80,80); closeBtn.BackgroundColor3=Color3.fromRGB(12,12,16)
    closeBtn.BorderSizePixel=0; closeBtn.Font=Enum.Font.GothamBold; closeBtn.TextSize=16
    closeBtn.Parent=frame
    closeBtn.MouseButton1Click:Connect(function() sg:Destroy(); InvGui=nil end)
    local scroll=Instance.new("ScrollingFrame"); scroll.Size=UDim2.new(1,-8,1,-44)
    scroll.Position=UDim2.new(0,4,0,40); scroll.BackgroundTransparency=1
    scroll.BorderSizePixel=0; scroll.ScrollBarThickness=4; scroll.Parent=frame
    local layout=Instance.new("UIListLayout"); layout.SortOrder=Enum.SortOrder.LayoutOrder
    layout.Padding=UDim.new(0,2); layout.Parent=scroll
    local items={}
    if inv then
        for _,item in ipairs(inv:GetChildren()) do
            items[#items+1]={name=item.Name,price=price(item.Name)}
        end
        table.sort(items,function(a,b) return a.price>b.price end)
    end
    if #items==0 then
        local empty=Instance.new("TextLabel"); empty.Size=UDim2.new(1,0,0,30)
        empty.Text="Инвентарь пуст"; empty.TextColor3=Color3.fromRGB(120,120,120)
        empty.BackgroundTransparency=1; empty.Font=Enum.Font.Gotham
        empty.TextSize=13; empty.Parent=scroll
    else
        for i,item in ipairs(items) do
            local row=Instance.new("Frame"); row.Size=UDim2.new(1,0,0,26)
            row.BackgroundColor3=i%2==0 and Color3.fromRGB(18,18,24) or Color3.fromRGB(24,24,32)
            row.BorderSizePixel=0; row.LayoutOrder=i; row.Parent=scroll
            local nm=Instance.new("TextLabel"); nm.Size=UDim2.new(0.65,0,1,0)
            nm.Text="  "..item.name; nm.TextColor3=Color3.fromRGB(220,215,200)
            nm.BackgroundTransparency=1; nm.Font=Enum.Font.Gotham; nm.TextSize=12
            nm.TextXAlignment=Enum.TextXAlignment.Left; nm.Parent=row
            local pr=Instance.new("TextLabel"); pr.Size=UDim2.new(0.35,-4,1,0)
            pr.Position=UDim2.new(0.65,0,0,0)
            pr.Text=item.price>0 and (tostring(item.price).." P") or "—"
            pr.TextColor3=item.price>0 and Color3.fromRGB(255,210,60) or Color3.fromRGB(100,100,100)
            pr.BackgroundTransparency=1; pr.Font=Enum.Font.GothamBold; pr.TextSize=12
            pr.TextXAlignment=Enum.TextXAlignment.Right; pr.Parent=row
        end
    end
    scroll.CanvasSize=UDim2.new(0,0,0,math.max(#items*28,10)); InvGui=sg
end

-- ══════════════════════════════════════════════════════════
-- Aimbot — НЕ ТРОНУТО
-- ══════════════════════════════════════════════════════════
local aimTarget=nil; local aimLockUntil=0; local fovObj=nil; local prevTargetHP=nil

local function updateFOV()
    if not (CFG.ShowFOVCircle and CFG.AimOn) then
        if fovObj then fovObj:Destroy(); fovObj=nil end; return
    end
    if not Cam then return end
    if not fovObj then
        fovObj=D.new("Circle"); fovObj.Filled=false; fovObj.NumSides=64
        fovObj.Color=CFG.ColFOV; fovObj.Thickness=1; fovObj.Transparency=0.6; fovObj.Visible=true
    end
    local vp=Cam.ViewportSize
    fovObj.Position=Vector2.new(vp.X*.5,vp.Y*.5); fovObj.Radius=CFG.AimFOV
end

local function getAimPart(char)
    return char:FindFirstChild(CFG.AimPart) or char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
end

local function getPartVelocity(part)
    local ok, vel = pcall(function() return part.AssemblyLinearVelocity end)
    if ok and vel then return vel end
    local ok2, vel2 = pcall(function() return part.Velocity end)
    if ok2 and vel2 then return vel2 end
    return Vector3.new()
end

local function getPredictedPos(part)
    if not CFG.AimPrediction then return part.Position end
    local vel = getPartVelocity(part)
    return part.Position + vel * CFG.AimPredictMult
end

local function findTarget()
    if not Cam then return nil end
    local vp=Cam.ViewportSize; local sc=Vector2.new(vp.X*.5,vp.Y*.5)
    local best,bd=nil,math.huge
    local function check(char,hum)
        if not hum or hum.Health<=0 then return end
        local part=getAimPart(char); if not part then return end
        local sp,on=w2s(getPredictedPos(part)); if not on then return end
        local d=(sp-sc).Magnitude
        if d<CFG.AimFOV and d<bd then best,bd=part,d end
    end
    if CFG.AimPlayers then
        for _,p in ipairs(Players:GetPlayers()) do
            if p==LP then continue end
            local char=p.Character
            if char then check(char,char:FindFirstChildOfClass("Humanoid")) end
        end
    end
    if CFG.AimNPCs then
        for m,data in pairs(NPCCache) do check(m,data.hum) end
    end
    return best
end

local function updateAim()
    updateFOV()
    if not CFG.AimOn or not Cam then aimTarget=nil; prevTargetHP=nil; return end
    local now=tick()
    local pressed=UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    if pressed then
        if not aimTarget or not aimTarget.Parent then
            aimTarget=findTarget(); aimLockUntil=aimTarget and (now+CFG.AimLockDuration) or 0; prevTargetHP=nil
        end
        if aimTarget then
            local hum=aimTarget.Parent and aimTarget.Parent:FindFirstChildOfClass("Humanoid")
            if hum then
                local hp=hum.Health
                if prevTargetHP and hp<prevTargetHP then
                    if CFG.ShowHitmarker then spawnHitmarker() end; playHitsound()
                end
                prevTargetHP=hp
            end
            local targetPos=getPredictedPos(aimTarget)
            local dir=(targetPos-Cam.CFrame.Position).Unit
            local rawSpeed=CFG.AimSpeed/math.max(CFG.AimSmoothing*0.1,0.01)
            local t_=smoothStep(rawSpeed)
            local nl=Cam.CFrame.LookVector:Lerp(dir,t_)
            Cam.CFrame=CFrame.lookAt(Cam.CFrame.Position,Cam.CFrame.Position+nl)
            aimLockUntil=now+CFG.AimLockDuration
        end
    else
        if now>aimLockUntil then aimTarget=nil; prevTargetHP=nil end
    end
end

-- ══════════════════════════════════════════════════════════
-- Render loop — Heartbeat (Delta Android)
-- ══════════════════════════════════════════════════════════
local lastLoot=0; local LOOT_INT=0.5; local conn=nil
local NPC_UPD_INT=0.8; local lastNPCUpd=0

local function renderFrame()
    refreshCam(); if not Cam then return end
    local now=tick()

    if now-lastNPCUpd >= NPC_UPD_INT then
        lastNPCUpd=now
        pcall(updateNPCCache)
    end

    local ok, err = pcall(espRender)
    if not ok then warn("[ESP ERR]", tostring(err)) end

    if now-lastLoot>=LOOT_INT then
        lastLoot=now
        pcall(updateLootCache); pcall(cleanWCache)
    end
    pcall(drawLootLayer); pcall(drawRadar); pcall(updateAim); pcall(updateHitmarkers)
end

-- ══════════════════════════════════════════════════════════
-- Start / Stop
-- ══════════════════════════════════════════════════════════
local Running=false
function StartHub()
    if Running then return end; Running=true
    buildPriceMap(); buildWeaponSet()
    connectHitEvent(); ensureHitsound(); applyLighting(); applyNoGrass()
    conn = RunService.Heartbeat:Connect(renderFrame)
end

function StopHub()
    Running=false
    if conn then conn:Disconnect(); conn=nil end
    if hitConn then pcall(function() hitConn:Disconnect() end); hitConn=nil end
    for k in pairs(ESPData) do espClear(k) end
    for key in pairs(SkelLines) do skelClear(key) end
    for obj in pairs(LootDraw) do killLootDraw(obj) end; LootDraw={}; LootCache={}
    for _,c in ipairs(AttrConns) do pcall(function() c:Disconnect() end) end
    table.clear(AttrConns); table.clear(WatchedContainers); table.clear(WatchedCorpses)
    table.clear(OpenedContainers); table.clear(PlayerOpened)
    for _, conns in pairs(PromptConns) do
        for _, conn in ipairs(conns) do pcall(function() conn:Disconnect() end) end
    end
    PromptConns={}
    for _,entry in ipairs(HM_LINES) do for _,l in ipairs(entry.lines) do l.Visible=false end end
    HM_LINES={}; HM_POOL={}
    destroyRadarObjs()
    for i=1,BlipN do pcall(function() Blips[i].obj:Destroy() end) end
    Blips={}; BlipN=0
    if fovObj then fovObj:Destroy(); fovObj=nil end
    if InvGui and InvGui.Parent then InvGui:Destroy(); InvGui=nil end
    if origGrassOn~=nil then
        local terrain=Workspace:FindFirstChildOfClass("Terrain")
        if terrain then terrain.Decoration=origGrassOn end; origGrassOn=nil
    end
    table.clear(NPCCache)
    applyLighting()
end

-- ══════════════════════════════════════════════════════════
-- GUI (Rayfield)
-- ══════════════════════════════════════════════════════════
local RF
do
    local ok,lib=pcall(function()
        return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
    end)
    if ok and lib then RF=lib
    else warn("[OLLIE] Rayfield недоступен"); StartHub(); return end
end

local Win=RF:CreateWindow({
    Name="OLLIE HUB  v26.0", LoadingTitle="OLLIE HUB",
    LoadingSubtitle="ESP+ v26.0  Android/Delta", Theme="Default",
    ToggleUIKeybind="K", ConfigurationSaving={Enabled=false},
    Discord={Enabled=false}, KeySystem=false,
})

-- ════ Tab: ESP ════
local T1=Win:CreateTab("ESP","eye")

T1:CreateSection("Игроки / NPC")
T1:CreateToggle({Name="Игроки (красный)", CurrentValue=CFG.ShowPlayers, Flag="ShowPlayers",
    Callback=function(v) CFG.ShowPlayers=v end})
T1:CreateToggle({Name="NPC (зелёный)",    CurrentValue=CFG.ShowNPCs,    Flag="ShowNPCs",
    Callback=function(v) CFG.ShowNPCs=v end})
T1:CreateToggle({Name="Боксы",            CurrentValue=CFG.ShowBoxes,   Flag="ShowBoxes",
    Callback=function(v) CFG.ShowBoxes=v end})
T1:CreateToggle({Name="Никнейм",          CurrentValue=CFG.ShowName,     Flag="ShowName",
    Callback=function(v) CFG.ShowName=v end})
T1:CreateToggle({Name="Дистанция",        CurrentValue=CFG.ShowDistance, Flag="ShowDistance",
    Callback=function(v) CFG.ShowDistance=v end})
T1:CreateToggle({Name="HP бар",           CurrentValue=CFG.ShowHP,       Flag="ShowHP",
    Callback=function(v) CFG.ShowHP=v end})
T1:CreateToggle({Name="Линии (красные)",  CurrentValue=CFG.ShowLines,    Flag="ShowLines",
    Callback=function(v) CFG.ShowLines=v end})
T1:CreateToggle({Name="Скелет ESP",       CurrentValue=CFG.ShowSkeleton, Flag="ShowSkeleton",
    Callback=function(v) CFG.ShowSkeleton=v
        if not v then
            for key in pairs(SkelLines) do skelClear(key) end
        end
    end})
T1:CreateSlider({Name="Дистанция (игроки)", Range={100,1200}, Increment=25, Suffix="st",
    CurrentValue=CFG.MaxDistPlayer, Flag="MaxDistPlayer", Callback=function(v) CFG.MaxDistPlayer=v end})
T1:CreateSlider({Name="Дистанция (NPC)",    Range={100,1200}, Increment=25, Suffix="st",
    CurrentValue=CFG.MaxDistNPC,    Flag="MaxDistNPC",    Callback=function(v) CFG.MaxDistNPC=v    end})
T1:CreateSlider({Name="Толщина бокса",  Range={1,5}, Increment=1, CurrentValue=CFG.BoxThick,
    Flag="BoxThick", Callback=function(v) CFG.BoxThick=v end})
T1:CreateSlider({Name="Ширина HP", Range={2,8}, Increment=1, CurrentValue=CFG.HPBarW,
    Flag="HPBarW", Callback=function(v) CFG.HPBarW=v end})
T1:CreateSlider({Name="Размер текста", Range={9,20}, Increment=1, CurrentValue=CFG.TextSize,
    Flag="TextSize", Callback=function(v) CFG.TextSize=v end})

T1:CreateSection("Контейнеры")
T1:CreateToggle({Name="ESP контейнеров",   CurrentValue=CFG.ShowContainers, Flag="ShowContainers",
    Callback=function(v) CFG.ShowContainers=v end})
T1:CreateToggle({Name="Военные",  CurrentValue=CFG.ShowMilitary, Flag="ShowMilitary",
    Callback=function(v) CFG.ShowMilitary=v end})
T1:CreateToggle({Name="Мед/Еда",  CurrentValue=CFG.ShowMedical,  Flag="ShowMedical",
    Callback=function(v) CFG.ShowMedical=v end})
T1:CreateToggle({Name="Скрытые",  CurrentValue=CFG.ShowHidden,   Flag="ShowHidden",
    Callback=function(v) CFG.ShowHidden=v end})
T1:CreateToggle({Name="Прочие",   CurrentValue=CFG.ShowOther,    Flag="ShowOther",
    Callback=function(v) CFG.ShowOther=v end})
T1:CreateToggle({Name="Скрывать открытые", CurrentValue=CFG.RemoveWhenOpened, Flag="RemoveWhenOpened",
    Callback=function(v) CFG.RemoveWhenOpened=v end})
T1:CreateSlider({Name="Размер кружка",  Range={3,14}, Increment=1, CurrentValue=CFG.LootDotRadius,
    Flag="LootDotRadius", Callback=function(v) CFG.LootDotRadius=v end})
T1:CreateSlider({Name="Дальность лута", Range={50,600}, Increment=25, Suffix="st",
    CurrentValue=CFG.LootMaxDist, Flag="LootMaxDist", Callback=function(v) CFG.LootMaxDist=v end})
T1:CreateSlider({Name="Макс. меток", Range={10,120}, Increment=5,
    CurrentValue=CFG.MaxLootVisible, Flag="MaxLootVisible", Callback=function(v) CFG.MaxLootVisible=v end})

T1:CreateSection("Прочий лут")
T1:CreateToggle({Name="Трупы", CurrentValue=CFG.ShowCorpses, Flag="ShowCorpses", Callback=function(v) CFG.ShowCorpses=v end})
T1:CreateToggle({Name="Дроп",  CurrentValue=CFG.ShowDrops,   Flag="ShowDrops",   Callback=function(v) CFG.ShowDrops=v   end})
T1:CreateToggle({Name="Выходы",CurrentValue=CFG.ShowExits,   Flag="ShowExits",   Callback=function(v) CFG.ShowExits=v   end})
T1:CreateToggle({Name="Квесты",CurrentValue=CFG.ShowQuests,  Flag="ShowQuests",  Callback=function(v) CFG.ShowQuests=v  end})

-- ════ Tab: Combat ════
local T6=Win:CreateTab("Combat","sword")
T6:CreateSection("Hitmarker")
T6:CreateToggle({Name="Хитмаркер", CurrentValue=CFG.ShowHitmarker, Flag="ShowHitmarker", Callback=function(v) CFG.ShowHitmarker=v end})
T6:CreateToggle({Name="Хитсаунд",  CurrentValue=CFG.ShowHitsound,  Flag="ShowHitsound",  Callback=function(v) CFG.ShowHitsound=v  end})
T6:CreateSlider({Name="Размер", Range={5,30}, Increment=1, CurrentValue=CFG.HitmarkerSize,
    Flag="HitmarkerSize", Callback=function(v) CFG.HitmarkerSize=v end})
T6:CreateSlider({Name="Время ×0.1с", Range={1,20}, Increment=1,
    CurrentValue=math.floor(CFG.HitmarkerTime*10), Flag="HitmarkerTime",
    Callback=function(v) CFG.HitmarkerTime=v/10 end})
T6:CreateSlider({Name="Громкость", Range={0,10}, Increment=1,
    CurrentValue=math.floor(CFG.HitsoundVol*10), Flag="HitsoundVol",
    Callback=function(v) CFG.HitsoundVol=v/10 end})

-- ════ Tab: Radar ════
local T2=Win:CreateTab("Radar","radar")
T2:CreateToggle({Name="Радар", CurrentValue=CFG.RadarOn, Flag="RadarOn", Callback=function(v) CFG.RadarOn=v end})
T2:CreateSlider({Name="Размер", Range={100,280}, Increment=10, CurrentValue=CFG.RadarSize,
    Flag="RadarSize", Callback=function(v) CFG.RadarSize=v end})
T2:CreateSlider({Name="Дальность", Range={100,700}, Increment=25, Suffix="st",
    CurrentValue=CFG.RadarRange, Flag="RadarRange", Callback=function(v) CFG.RadarRange=v end})
T2:CreateDropdown({Name="Позиция", Options={"TopRight","TopLeft","BottomRight"},
    CurrentOption={CFG.RadarPos}, Flag="RadarPos", Callback=function(v) CFG.RadarPos=v[1] end})

-- ════ Tab: Visual ════
local T3=Win:CreateTab("Visual","sun")
T3:CreateToggle({Name="Fullbright", CurrentValue=CFG.Fullbright, Flag="Fullbright",
    Callback=function(v) CFG.Fullbright=v; if v then CFG.NightMode=false end; applyLighting() end})
T3:CreateToggle({Name="Night Mode", CurrentValue=CFG.NightMode, Flag="NightMode",
    Callback=function(v) CFG.NightMode=v; if v then CFG.Fullbright=false end; applyLighting() end})
T3:CreateToggle({Name="No Fog",     CurrentValue=CFG.NoFog, Flag="NoFog", Callback=function(v) CFG.NoFog=v; applyLighting() end})
T3:CreateToggle({Name="No Grass",   CurrentValue=CFG.NoGrass, Flag="NoGrass", Callback=function(v) CFG.NoGrass=v; applyNoGrass() end})

-- ════ Tab: Aimbot ════
local T4=Win:CreateTab("Aimbot","crosshair")
T4:CreateToggle({Name="Aimbot (ПКМ)",   CurrentValue=CFG.AimOn, Flag="AimOn",
    Callback=function(v)
        CFG.AimOn=v
        if not v and fovObj then fovObj:Destroy(); fovObj=nil end
    end})
T4:CreateToggle({Name="FOV окружность", CurrentValue=CFG.ShowFOVCircle, Flag="ShowFOVCircle",
    Callback=function(v)
        CFG.ShowFOVCircle=v
        if not v and fovObj then fovObj:Destroy(); fovObj=nil end
    end})
T4:CreateToggle({Name="Игроки", CurrentValue=CFG.AimPlayers, Flag="AimPlayers", Callback=function(v) CFG.AimPlayers=v end})
T4:CreateToggle({Name="NPC",    CurrentValue=CFG.AimNPCs,    Flag="AimNPCs",    Callback=function(v) CFG.AimNPCs=v    end})
T4:CreateToggle({Name="Упреждение", CurrentValue=CFG.AimPrediction, Flag="AimPrediction", Callback=function(v) CFG.AimPrediction=v end})
T4:CreateSlider({Name="Скорость", Range={1,10}, Increment=1,
    CurrentValue=math.max(1,math.floor(CFG.AimSpeed*20)), Flag="AimSpeed",
    Callback=function(v) CFG.AimSpeed=v/20 end})
T4:CreateSlider({Name="Плавность", Range={1,20}, Increment=1, CurrentValue=CFG.AimSmoothing,
    Flag="AimSmoothing", Callback=function(v) CFG.AimSmoothing=v end})
T4:CreateSlider({Name="FOV", Range={30,350}, Increment=5, CurrentValue=CFG.AimFOV,
    Flag="AimFOV", Callback=function(v) CFG.AimFOV=v end})
T4:CreateSlider({Name="Lock сек", Range={1,20}, Increment=1,
    CurrentValue=math.floor(CFG.AimLockDuration*10), Flag="AimLockDuration",
    Callback=function(v) CFG.AimLockDuration=v/10 end})
T4:CreateDropdown({Name="Часть тела", Options={"Head","UpperTorso","Torso","HumanoidRootPart"},
    CurrentOption={CFG.AimPart}, Flag="AimPart",
    Callback=function(v) CFG.AimPart=v[1]; aimTarget=nil end})

-- ════ Tab: Main ════
local T5=Win:CreateTab("Main","home")
T5:CreateSection("Управление")
T5:CreateButton({Name="Start",           Callback=function() StartHub() end})
T5:CreateButton({Name="Stop",            Callback=function() StopHub() end})
T5:CreateButton({Name="Обновить данные", Callback=function() buildPriceMap(); buildWeaponSet() end})
T5:CreateButton({Name="Сбросить NPC кэш", Callback=function()
    table.clear(NPCCache)
end})

T5:CreateSection("Инвентарь игрока")
local invPlayerOptions={"— выбрать —"}
for _,p in ipairs(Players:GetPlayers()) do
    if p~=LP then invPlayerOptions[#invPlayerOptions+1]=p.Name end
end
local selectedInvPlayer=nil
T5:CreateDropdown({Name="Игрок", Options=invPlayerOptions, CurrentOption={"— выбрать —"},
    Flag="InvPlayer", Callback=function(v) selectedInvPlayer=Players:FindFirstChild(v[1]) end})
T5:CreateButton({Name="Показать инвентарь", Callback=function() showInventory(selectedInvPlayer) end})

T5:CreateSection("Инфо")
T5:CreateLabel("OLLIE HUB v26.0 — Android/Delta build")
T5:CreateLabel("Игроки — красный / NPC — зелёный")
T5:CreateLabel("ESP: GetBoundingBox+GetPivot, 4-line box")
T5:CreateLabel("NPC: AiZones + широкий Workspace скан")
T5:CreateLabel("Toggle UI: K    Aimbot: ПКМ")

StartHub()
