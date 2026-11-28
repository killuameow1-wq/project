-- ╔══════════════════════════════════════════════════════════════════╗
-- ║  OLLIE HUB v27.0  ·  Project Delta  ·  Android / Delta Executor ║
-- ║  ESP полностью переписан с нуля (v27)                           ║
-- ║  Метод: HRP + Head anchor — не зависит от Transparency/Mesh     ║
-- ║  Игроки: КРАСНЫЙ   |   NPC/Боты: ЗЕЛЁНЫЙ                       ║
-- ║  Box · HP · Nickname · Distance · Line                          ║
-- ║  Лут / Радар / Aimbot / Hitmarker — без изменений               ║
-- ╚══════════════════════════════════════════════════════════════════╝

local Players    = game:GetService("Players")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")
local RS         = game:GetService("ReplicatedStorage")
local LP         = Players.LocalPlayer

print("[OLLIE HUB v27.0] ESP-rewrite (HRP+Head anchor) loaded")

-- ── Drawing API guard ─────────────────────────────────────
local D = Drawing
if not D then warn("[OLLIE] Drawing API недоступен"); return end

local FONT = Drawing.Fonts
    and (Drawing.Fonts.Plex or Drawing.Fonts.Monospace or Drawing.Fonts.UI)
    or 2

local CIRCLE_OK = pcall(function()
    local c = D.new("Circle"); c.Filled = true; c:Destroy()
end)

-- ══════════════════════════════════════════════════════════
-- Категории контейнеров
-- ══════════════════════════════════════════════════════════
local MILITARY_KEYS = {
    "Military","Weapon","Ammo","Gun","Rifle","Pistol","Army","Soldier","Tactical","Crate",
    "ABPOPA","Grenade","Satchel","Toolbox","KGB","Modification","Bench","Station",
    "Shipping","Safe","Filing","Cabinet","Locker","Arsenal","Armory","Box",
}
local MEDICAL_KEYS = {
    "Med","Food","Water","Eat","Heal","Health","Pharmacy","Aid","Drink","Kitchen","Grocery",
    "Fridge","Bag","Sports","Medkit","Drug","Consumable",
}
local function containerCategory(name)
    if not name then return "other" end
    local lo = name:lower()
    if lo:find("hidden") or lo:find("cache") then return "hidden" end
    for _, k in ipairs(MEDICAL_KEYS) do if lo:find(k:lower()) then return "medical" end end
    for _, k in ipairs(MILITARY_KEYS) do if lo:find(k:lower()) then return "military" end end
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
    -- ESP персонажей
    ShowPlayers     = true,
    ShowNPCs        = true,
    MaxDistPlayer   = 800,
    MaxDistNPC      = 800,

    -- Компоненты ESP (отдельные тогглы)
    ESPBox          = true,
    ESPName         = true,
    ESPDistance     = true,
    ESPHP           = true,
    ESPLine         = true,

    -- Цвета
    ColPlayer       = Color3.fromRGB(255,  60,  60),
    ColNPC          = Color3.fromRGB( 60, 255,  60),
    ColDistText     = Color3.fromRGB(220, 220, 220),
    ColLine         = Color3.fromRGB(255,   0,   0),
    ColNPCLine      = Color3.fromRGB( 60, 255,  60),

    -- Параметры
    BoxThick        = 1,
    HPBarW          = 4,
    TextSize        = 13,

    -- Лут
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

    -- Hitmarker
    ShowHitmarker   = true,
    HitmarkerSize   = 10,
    HitmarkerTime   = 0.25,
    ShowHitsound    = true,
    HitsoundVol     = 0.6,
    ColHitmarker    = Color3.fromRGB(255,  60,  60),

    -- Visual
    NoGrass         = false,
    NightMode       = false,
    Fullbright      = false,
    NoFog           = false,

    -- Radar
    RadarOn         = true,
    RadarSize       = 160,
    RadarRange      = 350,
    RadarPos        = "TopRight",
    ColRadar        = Color3.fromRGB(0, 220, 170),

    -- Aimbot
    AimOn           = false,
    AimFOV          = 120,
    AimSpeed        = 0.14,
    AimSmoothing    = 6,
    AimPlayers      = true,
    AimNPCs         = false,
    AimPart         = "Head",
    AimPrediction   = true,
    AimPredictMult  = 0.08,
    AimLockDuration = 0.5,
    ShowFOVCircle   = true,
    ColFOV          = Color3.fromRGB(255, 255, 255),
}

-- ══════════════════════════════════════════════════════════
-- Price / Weapon
-- ══════════════════════════════════════════════════════════
local PriceMap  = {}
local WeaponSet = {}
local function buildPriceMap()
    PriceMap = {}
    local list = RS:FindFirstChild("ItemsList"); if not list then return end
    for _, item in ipairs(list:GetChildren()) do
        local props = item:FindFirstChild("ItemProperties")
        if props then local p = props:GetAttribute("Price"); if p then PriceMap[item.Name] = p end end
    end
end
local function buildWeaponSet()
    WeaponSet = {}
    local rw = RS:FindFirstChild("RangedWeapons")
    if rw then for _, w in ipairs(rw:GetChildren()) do WeaponSet[w.Name] = true end end
end
local function price(n) if not n or n == "" then return 0 end return PriceMap[n] or 0 end

-- ══════════════════════════════════════════════════════════
-- Camera + helpers
-- ══════════════════════════════════════════════════════════
local Cam
local function refreshCam() Cam = Workspace.CurrentCamera end

-- w2s: мировые координаты → экранные
-- Возвращает Vector2, bool(видна ли точка перед камерой)
local function w2s(world)
    if not Cam then return Vector2.new(0, 0), false end
    local ok, sp = pcall(function() return Cam:WorldToViewportPoint(world) end)
    if not ok then return Vector2.new(0, 0), false end
    return Vector2.new(sp.X, sp.Y), sp.Z > 0
end

local function distStu(pos)
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return 99999 end
    return math.round((hrp.Position - pos).Magnitude)
end
local distM = distStu

local function getHRP()
    local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart")
end
local function getScreenCenter()
    if not Cam then return Vector2.new(0, 0) end
    local vp = Cam.ViewportSize
    return Vector2.new(vp.X * 0.5, vp.Y - 4)
end
local function safeStr(v) return v ~= nil and tostring(v) or "" end

local function getPos(o)
    if not o or not o.Parent then return nil end
    if o:IsA("Model") then
        local ok, p = pcall(function() return o:GetPivot().Position end)
        if ok and p then return p end
        local b = o:FindFirstChildWhichIsA("BasePart", true)
        return b and b.Position
    elseif o:IsA("BasePart") then return o.Position end
end

local function cleanName(attr, fallback)
    local s = attr and tostring(attr) or ""
    if s == "" or s == "?" or s:match("^%s*$") then s = fallback or "?" end
    if #s > 20 and s:match("^%d+$") then s = fallback or "?" end
    return s
end

local function smoothStep(t)
    t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t)
end

-- ══════════════════════════════════════════════════════════
-- ████████████  НОВЫЙ ESP v27  ████████████
--
-- Метод расчёта бокса: HRP + Head anchors
-- ─────────────────────────────────────────
-- Не используем GetDescendants / Transparency фильтр.
-- Не зависим от rig-типа или кастомного меша.
--
-- 1. Берём позицию HumanoidRootPart (центр тела) и Head.
-- 2. Проецируем оба в экранные координаты.
-- 3. Верхняя граница = headSP.Y - headRadius (пиксели над головой)
-- 4. Нижняя граница = hrpSP.Y + legOffset (ноги ниже HRP)
-- 5. Ширина = (высота * 0.55) — классическая пропорция Roblox
-- 6. Cx = hrpSP.X (HRP проецируется точнее чем Head для X)
--
-- Это работает на любом кастомном rig Project Delta
-- потому что HRP и Head присутствуют у каждого гуманоида.
--
-- Компоненты Drawing на слот:
--   corners[4] Line  — четыре ребра бокса (угловой стиль)
--   nameT       Text  — никнейм
--   distT       Text  — дистанция
--   hpBg        Square — фон HP бара
--   hpFill      Square — заливка HP бара
--   tracerL     Line  — линия к ногам
-- ══════════════════════════════════════════════════════════

-- ── Drawing fabric ────────────────────────────────────────
local function mkLine(col, thick)
    local l = D.new("Line")
    l.Color = col or Color3.new(1,1,1)
    l.Thickness = thick or 1
    l.Transparency = 0
    l.Visible = false
    return l
end

local function mkText(col, sz)
    local t = D.new("Text")
    t.Color = col or Color3.new(1,1,1)
    t.Size  = sz or CFG.TextSize
    t.Center = true
    t.Outline = true
    t.OutlineColor = Color3.new(0,0,0)
    t.Font = FONT
    t.Transparency = 0
    t.Text = ""
    t.Visible = false
    return t
end

local function mkSquare(col, filled, thick)
    local s = D.new("Square")
    s.Color = col or Color3.new(1,1,1)
    s.Filled = filled or false
    s.Thickness = thick or 1
    s.Transparency = 0
    s.Visible = false
    return s
end

local function killObj(o) if o then pcall(function() o:Destroy() end) end end

-- ── Slot ──────────────────────────────────────────────────
-- Слот хранит все Drawing объекты для одной цели.
-- Четыре линии образуют угловой box (corner-box стиль).

local function allocSlot(col)
    local s = {
        -- Угловой бокс: 4 угла × 2 линии = 8 Line, но
        -- упрощаем до 4 Line (top,bot,left,right) → полный бокс.
        -- Угловой стиль: 8 Line (TL_H, TL_V, TR_H, TR_V, BL_H, BL_V, BR_H, BR_V)
        -- Для простоты и скорости — полный прямоугольник (4 Line).
        top   = mkLine(col, CFG.BoxThick),
        bot   = mkLine(col, CFG.BoxThick),
        left  = mkLine(col, CFG.BoxThick),
        right = mkLine(col, CFG.BoxThick),

        nameT  = mkText(col, CFG.TextSize),
        distT  = mkText(CFG.ColDistText, CFG.TextSize),
        hpBg   = mkSquare(Color3.new(0,0,0), true, 1),
        hpFill = mkSquare(Color3.fromRGB(0,255,0), true, 1),
        tracer = mkLine(col, 1),

        col = col,
    }
    return s
end

local function freeSlot(s)
    if not s then return end
    killObj(s.top); killObj(s.bot); killObj(s.left); killObj(s.right)
    killObj(s.nameT); killObj(s.distT)
    killObj(s.hpBg); killObj(s.hpFill)
    killObj(s.tracer)
end

local function hideSlot(s)
    if not s then return end
    s.top.Visible   = false; s.bot.Visible   = false
    s.left.Visible  = false; s.right.Visible = false
    s.nameT.Visible = false; s.distT.Visible = false
    s.hpBg.Visible  = false; s.hpFill.Visible= false
    s.tracer.Visible= false
end

-- HP цвет: зелёный → жёлтый → красный
local function hpColor(r)
    if r > 0.5 then
        return Color3.fromRGB(math.round((1-r)*2*255), 255, 0)
    else
        return Color3.fromRGB(255, math.round(r*2*255), 0)
    end
end

-- ── Главная функция отрисовки одного персонажа ───────────
--[[
  Параметры:
    slot        — таблица Drawing-объектов
    char        — Model персонажа
    hum         — Humanoid
    dist        — дистанция (studs)
    color       — Color3
    displayName — строка
    isNPC       — bool (меняет цвет линии)
  
  Алгоритм:
    1. Находим HRP и Head.
    2. Проецируем оба в экран.
    3. Если оба за камерой → hideSlot, return false.
    4. Вычисляем box: top = head.Y - margin, bot = hrp.Y + legExt,
       cx = hrp.X, half_w = (bot-top)*0.5*0.55
    5. Обновляем Drawing объекты.
    6. Возвращаем true.
]]
local function drawSlot(slot, char, hum, dist, color, displayName, isNPC)
    if not char or not char.Parent then return false end
    if not hum  or not hum.Parent  then return false end

    -- Project Delta кастомный HP: пробуем оба способа
    local hp    = hum.Health    or 0
    local maxHp = hum.MaxHealth or 100
    -- Если MaxHealth = 0 (кастомная система) — берём атрибут
    if maxHp <= 0 then
        maxHp = hum:GetAttribute("MaxHealth") or 100
        hp    = hum:GetAttribute("Health")    or hp
    end
    if hp <= 0 then return false end  -- мёртв

    local hrp  = char:FindFirstChild("HumanoidRootPart")
    local head = char:FindFirstChild("Head")
    if not hrp then return false end

    -- Используем head если есть, иначе hrp + 2.5 stud вверх (рост персонажа)
    local headPos = head and head.Position or (hrp.Position + Vector3.new(0, 2.5, 0))

    local hrpSP,  hrpOk  = w2s(hrp.Position)
    local headSP, headOk = w2s(headPos)

    -- Нужно чтобы хотя бы одна точка была перед камерой
    if not hrpOk and not headOk then return false end

    -- Если одна из точек за камерой — клипуем
    if not hrpOk  then hrpSP  = headSP + Vector2.new(0, 60) end
    if not headOk then headSP = hrpSP  - Vector2.new(0, 60) end

    -- Вычисляем границы бокса
    -- head — верхний anchor; hrp — нижний anchor с экстензией на ноги
    local MARGIN_TOP  = 8    -- пикселей выше головы
    local LEG_EXT     = 10   -- пикселей ниже HRP (стопы)
    local boxTop = headSP.Y - MARGIN_TOP
    local boxBot = hrpSP.Y  + LEG_EXT
    local boxH   = boxBot - boxTop
    if boxH < 6 then return false end   -- слишком маленький → не рисуем
    local boxW   = boxH * 0.5          -- пропорция ~1:2 (ширина:высота)
    local boxCx  = hrpSP.X
    local boxL   = boxCx - boxW * 0.5
    local boxR   = boxCx + boxW * 0.5

    -- ── Box ──────────────────────────────────────────────
    if CFG.ESPBox then
        local th = CFG.BoxThick
        -- top
        slot.top.From = Vector2.new(boxL, boxTop)
        slot.top.To   = Vector2.new(boxR, boxTop)
        slot.top.Color= color; slot.top.Thickness = th; slot.top.Visible = true
        -- bot
        slot.bot.From = Vector2.new(boxL, boxBot)
        slot.bot.To   = Vector2.new(boxR, boxBot)
        slot.bot.Color= color; slot.bot.Thickness = th; slot.bot.Visible = true
        -- left
        slot.left.From = Vector2.new(boxL, boxTop)
        slot.left.To   = Vector2.new(boxL, boxBot)
        slot.left.Color= color; slot.left.Thickness = th; slot.left.Visible = true
        -- right
        slot.right.From = Vector2.new(boxR, boxTop)
        slot.right.To   = Vector2.new(boxR, boxBot)
        slot.right.Color= color; slot.right.Thickness = th; slot.right.Visible = true
    else
        slot.top.Visible   = false; slot.bot.Visible   = false
        slot.left.Visible  = false; slot.right.Visible = false
    end

    -- ── Nickname ─────────────────────────────────────────
    if CFG.ESPName then
        slot.nameT.Text     = (displayName or "?"):sub(1, 24)
        slot.nameT.Color    = color
        slot.nameT.Size     = CFG.TextSize
        slot.nameT.Position = Vector2.new(boxCx, boxTop - 15)
        slot.nameT.Visible  = true
    else
        slot.nameT.Visible = false
    end

    -- ── Distance ─────────────────────────────────────────
    if CFG.ESPDistance then
        slot.distT.Text     = tostring(dist) .. "st"
        slot.distT.Color    = CFG.ColDistText
        slot.distT.Size     = CFG.TextSize
        slot.distT.Position = Vector2.new(boxCx, boxBot + 3)
        slot.distT.Visible  = true
    else
        slot.distT.Visible = false
    end

    -- ── HP Bar ────────────────────────────────────────────
    -- Вертикальная полоса слева от бокса.
    -- Растёт снизу вверх пропорционально HP/MaxHP.
    if CFG.ESPHP then
        local ratio  = math.clamp(hp / math.max(maxHp, 1), 0, 1)
        local barX   = boxL - CFG.HPBarW - 3
        local barH   = boxH

        slot.hpBg.Position     = Vector2.new(barX, boxTop)
        slot.hpBg.Size         = Vector2.new(CFG.HPBarW, barH)
        slot.hpBg.Color        = Color3.new(0, 0, 0)
        slot.hpBg.Transparency = 0.5
        slot.hpBg.Visible      = true

        if ratio > 0.01 then
            local fillH = barH * ratio
            local fillY = boxTop + barH - fillH
            slot.hpFill.Position     = Vector2.new(barX, fillY)
            slot.hpFill.Size         = Vector2.new(CFG.HPBarW, fillH)
            slot.hpFill.Color        = hpColor(ratio)
            slot.hpFill.Transparency = 0
            slot.hpFill.Visible      = true
        else
            slot.hpFill.Visible = false
        end
    else
        slot.hpBg.Visible = false; slot.hpFill.Visible = false
    end

    -- ── Line (Tracer) ────────────────────────────────────
    -- Линия от центра нижней кромки экрана к ногам (boxBot).
    if CFG.ESPLine then
        local sc = getScreenCenter()
        slot.tracer.From      = sc
        slot.tracer.To        = Vector2.new(boxCx, boxBot)
        slot.tracer.Color     = isNPC and CFG.ColNPCLine or CFG.ColLine
        slot.tracer.Thickness = 1
        slot.tracer.Visible   = true
    else
        slot.tracer.Visible = false
    end

    return true
end

-- ══════════════════════════════════════════════════════════
-- ESP State — хранит слоты по ключам
-- ══════════════════════════════════════════════════════════
local ESPSlots = {}   -- [key] = slot | nil

local function ensureSlot(key, color)
    if not ESPSlots[key] then
        ESPSlots[key] = allocSlot(color)
    end
    return ESPSlots[key]
end

local function removeSlot(key)
    local s = ESPSlots[key]; if not s then return end
    freeSlot(s); ESPSlots[key] = nil
end

-- ══════════════════════════════════════════════════════════
-- NPC cache
-- ══════════════════════════════════════════════════════════
local NPCCache = {}
local NPC_ROOTS = {
    "Bots","NPCs","Entities","Enemies","Mobs",
    "Characters","AI","Bandits","Guards",
}

local function buildPlayerCharSet()
    local set = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then set[p.Character] = true end
    end
    return set
end

local function getNPCDisplayName(m)
    local dn = m:GetAttribute("DisplayName")
    if dn and type(dn) == "string" and dn ~= "" then return dn end
    local an = m:GetAttribute("Name")
    if an and type(an) == "string" and an ~= "" then return an end
    local base = m.Name:gsub("_%d+$", "")
    return base ~= "" and base or "Bot"
end

local function updateNPCCache()
    table.clear(NPCCache)
    local playerChars = buildPlayerCharSet()

    local function tryAdd(m)
        if not m or not m:IsA("Model")     then return end
        if NPCCache[m]                      then return end
        if m == LP.Character               then return end
        if playerChars[m]                  then return end
        local hum = m:FindFirstChildOfClass("Humanoid")
        local hrp = m:FindFirstChild("HumanoidRootPart")
        if not (hum and hrp)               then return end
        -- Project Delta кастомный HP check
        local hp = hum.Health
        if hp <= 0 then
            hp = hum:GetAttribute("Health") or 0
        end
        if hp <= 0                         then return end
        NPCCache[m] = {
            hrp         = hrp,
            hum         = hum,
            dist        = distM(hrp.Position),
            displayName = getNPCDisplayName(m),
        }
    end

    -- AiZones — главный источник Project Delta
    local az = Workspace:FindFirstChild("AiZones")
    if az then
        for _, zone in ipairs(az:GetChildren()) do
            for _, m in ipairs(zone:GetChildren()) do tryAdd(m) end
            if zone:IsA("Folder") or zone:IsA("Model") then
                for _, sub in ipairs(zone:GetChildren()) do
                    for _, m in ipairs(sub:GetChildren()) do tryAdd(m) end
                end
            end
        end
    end

    -- Дополнительные папки
    for _, rootName in ipairs(NPC_ROOTS) do
        local root = Workspace:FindFirstChild(rootName)
        if root then
            for _, m in ipairs(root:GetChildren()) do tryAdd(m) end
            for _, child in ipairs(root:GetChildren()) do
                if child:IsA("Folder") or child:IsA("Model") then
                    for _, m in ipairs(child:GetChildren()) do tryAdd(m) end
                end
            end
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- ESP Render — вызывается каждый Heartbeat
-- ══════════════════════════════════════════════════════════
local function espRender()
    if not Cam then return end
    local seen = {}

    -- ── Игроки ───────────────────────────────────────────
    if CFG.ShowPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p == LP then continue end
            if not p.Parent then removeSlot(p); continue end

            local char = p.Character
            local hum  = char and char:FindFirstChildOfClass("Humanoid")
            local hrp  = char and char:FindFirstChild("HumanoidRootPart")

            if not (char and hum and hrp and char.Parent) then
                removeSlot(p); continue
            end

            local d = distM(hrp.Position)
            if d > CFG.MaxDistPlayer then removeSlot(p); continue end

            local pname = (p.DisplayName ~= "" and p.DisplayName) or p.Name
            local slot  = ensureSlot(p, CFG.ColPlayer)
            local ok    = drawSlot(slot, char, hum, d, CFG.ColPlayer, pname, false)
            if ok then
                seen[p] = true
            else
                hideSlot(slot)
            end
        end
    else
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then removeSlot(p) end
        end
    end

    -- ── NPC / Боты ───────────────────────────────────────
    if CFG.ShowNPCs then
        for m, data in pairs(NPCCache) do
            if data.hrp and data.hrp.Parent then
                data.dist = distM(data.hrp.Position)
            end

            local hp = (data.hum and data.hum.Health) or 0
            if hp <= 0 then hp = (data.hum and data.hum:GetAttribute("Health")) or 0 end

            if not m.Parent or not data.hum or not data.hum.Parent or hp <= 0 then
                removeSlot(m); NPCCache[m] = nil; continue
            end

            if data.dist > CFG.MaxDistNPC then removeSlot(m); continue end

            local slot = ensureSlot(m, CFG.ColNPC)
            local ok   = drawSlot(slot, m, data.hum, data.dist, CFG.ColNPC, data.displayName, true)
            if ok then
                seen[m] = true
            else
                hideSlot(slot)
            end
        end
    else
        for m in pairs(NPCCache) do removeSlot(m) end
    end

    -- Слоты для пропавших целей → удаляем
    for key in pairs(ESPSlots) do
        if not seen[key] then removeSlot(key) end
    end
end

-- ══════════════════════════════════════════════════════════
-- Weapon lookup
-- ══════════════════════════════════════════════════════════
local WCache = {}; local W_TTL = 1.2; local wCacheLastClean = 0
local function cleanWCache()
    local now = tick()
    if now - wCacheLastClean < 30 then return end
    wCacheLastClean = now
    for name, entry in pairs(WCache) do
        if now - entry.t > W_TTL * 10 then WCache[name] = nil end
    end
end
local function getWeapon(player)
    if not player or not player.Parent then return nil end
    local now = tick(); local c = WCache[player.Name]
    if c and now - c.t < W_TTL then return c.w end
    local w = nil
    local pf = RS:FindFirstChild("Players"); local pp = pf and pf:FindFirstChild(player.Name)
    if pp then
        local gv = pp:FindFirstChild("GameplayVariables")
        local hb = gv and gv:FindFirstChild("Hotbar")
        if hb then
            for _, v in pairs(hb:GetAttributes()) do
                if type(v) == "string" and v ~= "" then
                    if WeaponSet[v] then w = v; break end
                    if not w then w = v end
                end
            end
        end
    end
    WCache[player.Name] = { w = w, t = now }; return w
end

-- ══════════════════════════════════════════════════════════
-- Loot cache + draw — полностью из v25.5, не тронуто
-- ══════════════════════════════════════════════════════════
local LootCache  = {}
local LootDraw   = {}
local WatchedContainers = {}
local AttrConns  = {}
local PromptConns= {}
local lastWatchClean = 0

local OpenedContainers = setmetatable({}, {__mode = "k"})
local PlayerOpened     = setmetatable({}, {__mode = "k"})

local function mkCircle_L(col, radius, filled, trans)
    if not CIRCLE_OK then
        local s = D.new("Square"); s.Color = col; s.Filled = true
        s.Transparency = trans or 0.85; s.Visible = true
        return { obj = s, isSq = true }
    end
    local c = D.new("Circle"); c.Color = col; c.Filled = filled ~= false
    c.NumSides = 16; c.Radius = radius or 5; c.Transparency = trans or 0.85; c.Visible = true
    return { obj = c, isSq = false }
end
local function mkText_L(txt, col, pos, sz, trans)
    local d = D.new("Text"); d.Text = safeStr(txt); d.Color = col; d.Size = sz or CFG.TextSize
    d.Center = true; d.Outline = true; d.OutlineColor = Color3.new(0,0,0)
    d.Position = pos; d.Font = FONT; d.Transparency = trans or 0; d.Visible = true
    return { obj = d }
end
local function mkLine_L(col, thick, trans)
    local l = D.new("Line"); l.Color = col; l.Thickness = thick or 1
    l.Transparency = trans or 0; l.Visible = true; return { obj = l }
end
local function hide_e(e)  if e and e.obj then e.obj.Visible = false end end
local function kill_e(e)  if e and e.obj then pcall(function() e.obj:Destroy() end) end end
local function setCircle(e, pos, col, radius, trans)
    if not e or not e.obj then return end
    e.obj.Color = col; e.obj.Transparency = trans or 0.85; e.obj.Visible = true
    if e.isSq then
        local r = radius or 5; e.obj.Position = Vector2.new(pos.X-r, pos.Y-r); e.obj.Size = Vector2.new(r*2, r*2)
    else e.obj.Position = pos; e.obj.Radius = radius or 5 end
end
local function setT_L(e, txt, col, pos, sz, trans)
    if not e or not e.obj then return end
    e.obj.Text = safeStr(txt); e.obj.Color = col; e.obj.Position = pos
    if sz    then e.obj.Size = sz         end
    if trans then e.obj.Transparency = trans end
    e.obj.Visible = true
end
local function setLine_L(e, fr, to, col, trans)
    if not e or not e.obj then return end
    e.obj.From = fr; e.obj.To = to; e.obj.Color = col
    if trans then e.obj.Transparency = trans end; e.obj.Visible = true
end

local function killLootDraw(obj)
    local d = LootDraw[obj]; if not d then return end
    if d.circle then kill_e(d.circle) end
    if d.lbl    then kill_e(d.lbl)    end
    if d.line   then kill_e(d.line)   end
    LootDraw[obj] = nil
end
local function killLootDrawDead()
    local dead = {}
    for obj in pairs(LootDraw) do if not LootCache[obj] then dead[#dead+1] = obj end end
    for _, obj in ipairs(dead) do killLootDraw(obj) end
end
local function purgeContainer(obj, markOpened)
    if not obj then return end
    if markOpened then OpenedContainers[obj] = true end
    PlayerOpened[obj] = nil; LootCache[obj] = nil; killLootDraw(obj)
end
local function hookPrompt(c)
    if PromptConns[c] and #PromptConns[c] > 0 then return true end
    local connected = false
    local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        pcall(function()
            if not PromptConns[c] then PromptConns[c] = {} end
            local conn = prompt.PromptTriggered:Connect(function() PlayerOpened[c] = true; purgeContainer(c, true) end)
            table.insert(PromptConns[c], conn); connected = true
        end)
        pcall(function()
            local conn = prompt.PromptButtonHoldBegan:Connect(function() PlayerOpened[c] = true; purgeContainer(c, true) end)
            table.insert(PromptConns[c], conn)
        end)
    end
    local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function()
            if not PromptConns[c] then PromptConns[c] = {} end
            local conn = cd.MouseClick:Connect(function() PlayerOpened[c] = true; purgeContainer(c, true) end)
            table.insert(PromptConns[c], conn); connected = true
        end)
    end
    return connected
end
local WatchedCorpses = {}
local function hookContainerAttrs(c)
    if WatchedContainers[c] then return end; WatchedContainers[c] = true
    local hookedAt = tick()
    pcall(function()
        local conn = c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function()
            if c:GetAttribute("CanSpawnLoot") == false then purgeContainer(c, true) end
        end); table.insert(AttrConns, conn)
    end)
    pcall(function()
        local conn = c:GetAttributeChangedSignal("IsOpened"):Connect(function()
            if c:GetAttribute("IsOpened") == true then purgeContainer(c, true) end
        end); table.insert(AttrConns, conn)
    end)
    local inv = c:FindFirstChild("Inventory")
    if inv then
        local function onInvChanged() if tick() - hookedAt < 2 then return end; purgeContainer(c, true) end
        table.insert(AttrConns, inv.ChildAdded:Connect(onInvChanged))
        table.insert(AttrConns, inv.ChildRemoved:Connect(onInvChanged))
    end
end
local function watchContainer(c) hookContainerAttrs(c); hookPrompt(c) end
local function watchCorpseInv(corpse)
    if WatchedCorpses[corpse] then return end; WatchedCorpses[corpse] = true
    local inv = corpse:FindFirstChild("Inventory"); if not inv then return end
    table.insert(AttrConns, inv.ChildRemoved:Connect(function()
        if not CFG.RemoveWhenOpened then return end
        if #inv:GetChildren() == 0 then purgeContainer(corpse, true) end
    end))
end
local function cleanWatchedContainers()
    local now = tick()
    if now - lastWatchClean < 10 then return end; lastWatchClean = now
    local dead = {}
    for c in pairs(WatchedContainers) do if not c or not c.Parent then dead[#dead+1] = c end end
    for _, c in ipairs(dead) do
        WatchedContainers[c] = nil; OpenedContainers[c] = nil; PlayerOpened[c] = nil
        LootCache[c] = nil; killLootDraw(c)
        if PromptConns[c] then
            for _, conn_ in ipairs(PromptConns[c]) do pcall(function() conn_:Disconnect() end) end
            PromptConns[c] = nil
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
    for _, k in ipairs(KNOWN) do if lo:find(k, 1, true) then return true end end
    if obj:FindFirstChild("Inventory") then return true end
    return false
end
local function scanContainerFolder(folder, newCache, maxD)
    if not folder then return end
    for _, c in ipairs(folder:GetChildren()) do
        if OpenedContainers[c] then continue end
        if not isLootContainer(c) then
            if c:IsA("Folder") or c:IsA("Model") then scanContainerFolder(c, newCache, maxD) end
            continue
        end
        pcall(watchContainer, c)
        if CFG.RemoveWhenOpened then
            if c:GetAttribute("CanSpawnLoot") == false or c:GetAttribute("IsOpened") == true then
                OpenedContainers[c] = true; killLootDraw(c); continue
            end
        end
        local pos = getPos(c); if not pos then continue end
        local d = distM(pos); if d > maxD then continue end
        local cname = cleanName(c:GetAttribute("DisplayName"), c.Name)
        local cat   = containerCategory(cname)
        if cat == "military" and not CFG.ShowMilitary then continue end
        if cat == "medical"  and not CFG.ShowMedical  then continue end
        if cat == "hidden"   and not CFG.ShowHidden   then continue end
        if cat == "other"    and not CFG.ShowOther    then continue end
        newCache[c] = { pos=pos, col=CAT_COLOR[cat], ltype="container", cat=cat, dist=d, distStr=d.."st" }
    end
end
local function updateLootCache()
    local newCache = {}; local maxD = CFG.LootMaxDist
    if CFG.ShowContainers then
        for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do scanContainerFolder(Workspace:FindFirstChild(rootName), newCache, maxD) end
    end
    local droots = Workspace:FindFirstChild("DroppedItems")
    if droots then
        for _, dr in ipairs(droots:GetChildren()) do
            if OpenedContainers[dr] then continue end
            local pos = getPos(dr); if not pos then continue end
            local dm = distM(pos); if dm > maxD then continue end
            local name = cleanName(dr:GetAttribute("DisplayName"), dr.Name)
            local isCorpse = dr:FindFirstChildOfClass("Humanoid") ~= nil
            local inv = dr:FindFirstChild("Inventory"); local cnt = inv and #inv:GetChildren() or 0
            if isCorpse then
                if not CFG.ShowCorpses then continue end
                pcall(watchContainer, dr); pcall(watchCorpseInv, dr)
                if CFG.RemoveWhenOpened and dr:GetAttribute("CanSpawnLoot") == false then
                    OpenedContainers[dr] = true; killLootDraw(dr); continue
                end
                newCache[dr] = { pos=pos, col=CFG.ColCorpse, ltype="corpse", dist=dm, distStr=dm.."st", label=name.." "..cnt.."шт" }
            else
                if not CFG.ShowDrops then continue end
                local v = price(name)
                if CFG.MinValue > 0 and v < CFG.MinValue then continue end
                newCache[dr] = { pos=pos, col=CFG.ColDrop, ltype="drop", dist=dm, distStr=dm.."st", label=name }
            end
        end
    end
    local no = Workspace:FindFirstChild("NoCollision"); local ex = no and no:FindFirstChild("ExitLocations")
    if ex and CFG.ShowExits then
        for _, e in ipairs(ex:GetChildren()) do
            local pos = getPos(e); if not pos then continue end
            local dm = distM(pos); if dm > maxD then continue end
            newCache[e] = { pos=pos, col=CFG.ColExit, ltype="exit", dist=dm, distStr=dm.."st", label="EXIT" }
        end
    end
    local qroot = Workspace:FindFirstChild("QuestItems")
    if qroot and CFG.ShowQuests then
        for _, q in ipairs(qroot:GetChildren()) do
            if q:GetAttribute("Hidden") == true then continue end
            local pos = getPos(q); if not pos then continue end
            local dm = distM(pos); if dm > maxD then continue end
            local qname = cleanName(q:GetAttribute("DisplayName"), q.Name)
            newCache[q] = { pos=pos, col=CFG.ColQuest, ltype="quest", dist=dm, distStr=dm.."st", label=qname }
        end
    end
    LootCache = newCache; cleanWatchedContainers()
end

local _sortBuf = {}; local _sortN = 0
local function lootAlpha(dist, maxDist)
    local t = math.clamp(dist / math.max(maxDist,1), 0, 1)
    local fs = math.clamp(CFG.LootFadeStart, 0, 0.99); local denom = math.max(1-fs, 0.01)
    local fadeT = math.clamp((t-fs)/denom, 0, 1); local alpha = 1 - fadeT*fadeT
    local sz = math.floor(CFG.LootTextNear + (CFG.LootTextFar-CFG.LootTextNear)*t + 0.5)
    return alpha, sz
end
local function drawLootLayer()
    if not Cam then return end; killLootDrawDead()
    _sortN = 0
    for obj, data in pairs(LootCache) do _sortN = _sortN+1; _sortBuf[_sortN] = {obj=obj,data=data} end
    for i = _sortN+1, #_sortBuf do _sortBuf[i] = nil end
    if _sortN > 1 then
        local sl = table.move(_sortBuf, 1, _sortN, 1, {})
        table.sort(sl, function(a,b) return (a.data.dist or 0) > (b.data.dist or 0) end)
        table.move(sl, 1, _sortN, 1, _sortBuf)
    end
    local maxV = CFG.MaxLootVisible; local startIdx = _sortN > maxV and (_sortN-maxV+1) or 1
    local maxD = CFG.LootMaxDist
    for idx = 1, _sortN do
        local entry = _sortBuf[idx]; if not entry then continue end
        local obj = entry.obj; local data = entry.data
        if idx < startIdx then
            local dd = LootDraw[obj]
            if dd then hide_e(dd.circle); hide_e(dd.lbl); if dd.line then hide_e(dd.line) end end
            continue
        end
        local sp, on = w2s(data.pos + Vector3.new(0,1.4,0))
        if not on then
            local dd = LootDraw[obj]
            if dd then hide_e(dd.circle); hide_e(dd.lbl); if dd.line then hide_e(dd.line) end end
            continue
        end
        local dist = data.dist or 0; local alpha, textSz = lootAlpha(dist, maxD); local col = data.col
        local isContainer = data.ltype == "container"
        if not LootDraw[obj] then
            local circ = mkCircle_L(col, CFG.LootDotRadius, not isContainer, 1-alpha*0.15)
            LootDraw[obj] = { circle=circ, lbl=mkText_L("",col,sp,textSz,alpha), line=nil }
        end
        local dd = LootDraw[obj]; local rad = isContainer and (CFG.LootDotRadius+1) or CFG.LootDotRadius
        setCircle(dd.circle, sp, col, rad, 1-(alpha*0.1))
        setT_L(dd.lbl, data.distStr or (dist.."m"), col, Vector2.new(sp.X, sp.Y+rad+3), textSz, alpha)
        if CFG.ShowLootLines and not isContainer then
            if not dd.line then dd.line = mkLine_L(col, 1, 0.4) end
            setLine_L(dd.line, getScreenCenter(), sp, col, math.clamp(0.25+(1-alpha)*0.35, 0.25, 0.6))
        elseif dd.line then hide_e(dd.line) end
    end
end

-- ══════════════════════════════════════════════════════════
-- Hitmarker — O(1) swap-with-last
-- ══════════════════════════════════════════════════════════
local HM_LINES = {}; local HM_POOL = {}
local function getHMLines()
    local n = #HM_POOL; if n > 0 then local sl = HM_POOL[n]; HM_POOL[n] = nil; return sl end
    local lines = {}
    for i = 1, 4 do
        local l = D.new("Line"); l.Color = CFG.ColHitmarker; l.Thickness = 2; l.Visible = false; lines[i] = l
    end
    return lines
end
local function spawnHitmarker()
    if not Cam then return end
    local vp = Cam.ViewportSize; local cx = vp.X*0.5; local cy = vp.Y*0.5
    local s = CFG.HitmarkerSize; local gap = 3; local lines = getHMLines()
    local offsets = {
        {Vector2.new(cx,cy-gap), Vector2.new(cx,cy-s)},
        {Vector2.new(cx,cy+gap), Vector2.new(cx,cy+s)},
        {Vector2.new(cx-gap,cy), Vector2.new(cx-s,cy)},
        {Vector2.new(cx+gap,cy), Vector2.new(cx+s,cy)},
    }
    for i, l in ipairs(lines) do
        l.Color=CFG.ColHitmarker; l.From=offsets[i][1]; l.To=offsets[i][2]; l.Transparency=0; l.Visible=true
    end
    HM_LINES[#HM_LINES+1] = { lines=lines, expireAt=tick()+CFG.HitmarkerTime }
end
local function updateHitmarkers()
    local now = tick(); local i = 1
    while i <= #HM_LINES do
        local entry = HM_LINES[i]; local rem = entry.expireAt - now
        if rem <= 0 then
            for _, l in ipairs(entry.lines) do l.Visible = false end
            HM_POOL[#HM_POOL+1] = entry.lines
            local last = #HM_LINES; HM_LINES[i] = HM_LINES[last]; HM_LINES[last] = nil
        else
            local alpha = math.clamp(rem/CFG.HitmarkerTime, 0, 1)
            for _, l in ipairs(entry.lines) do l.Transparency = 1-alpha end
            i = i+1
        end
    end
end
local HitSound = nil
local function ensureHitsound()
    if HitSound and HitSound.Parent then return end
    pcall(function()
        local s = Instance.new("Sound"); s.SoundId = "rbxassetid://264486467"
        s.Volume = CFG.HitsoundVol; s.RollOffMaxDistance = 0; s.Parent = LP.PlayerGui; HitSound = s
    end)
end
local function playHitsound()
    if not CFG.ShowHitsound then return end; ensureHitsound()
    if HitSound then HitSound.Volume = CFG.HitsoundVol; pcall(function() HitSound:Play() end) end
end
local hitConn = nil
local function connectHitEvent()
    if hitConn then return end
    local function tryConnect()
        local remotes = RS:FindFirstChild("Events") or RS:FindFirstChild("Remotes") or RS
        for _, name in ipairs({"HitEvent","DamageEvent","Hit","OnHit","HitConfirm"}) do
            local ev = remotes:FindFirstChild(name)
            if ev and ev:IsA("RemoteEvent") then
                hitConn = ev.OnClientEvent:Connect(function()
                    if CFG.ShowHitmarker then spawnHitmarker() end; playHitsound()
                end)
                return true
            end
        end
        return false
    end
    if not tryConnect() then hitConn = RunService.Heartbeat:Connect(function() end) end
end

-- ══════════════════════════════════════════════════════════
-- Radar
-- ══════════════════════════════════════════════════════════
local RadObjs = {}; local Blips = {}; local BlipN = 0
local function getBlip()
    for i = 1, BlipN do if not Blips[i].used then Blips[i].used = true; return Blips[i].obj end end
    local dot
    if CIRCLE_OK then dot = D.new("Circle"); dot.Filled = true; dot.NumSides = 8
    else dot = D.new("Square"); dot.Filled = true end
    dot.Transparency = 0.75; dot.Visible = false
    BlipN = BlipN+1; Blips[BlipN] = {obj=dot, used=true}; return dot
end
local function resetBlips()
    for i = 1, BlipN do Blips[i].obj.Visible = false; Blips[i].used = false end
end
local function ensureRadarObjs(center, r)
    if not RadObjs.bg then
        RadObjs.bg = D.new("Circle"); RadObjs.bg.Filled = true; RadObjs.bg.NumSides = 64
        RadObjs.bg.Color = Color3.new(0,0,0); RadObjs.bg.Transparency = 0.35; RadObjs.bg.Visible = true
    end
    RadObjs.bg.Position = center; RadObjs.bg.Radius = r
    if not RadObjs.ring then
        RadObjs.ring = D.new("Circle"); RadObjs.ring.Filled = false; RadObjs.ring.NumSides = 64
        RadObjs.ring.Thickness = 1.5; RadObjs.ring.Transparency = 0.3; RadObjs.ring.Visible = true
    end
    RadObjs.ring.Color = CFG.ColRadar; RadObjs.ring.Position = center; RadObjs.ring.Radius = r
    if not RadObjs.ring2 then
        RadObjs.ring2 = D.new("Circle"); RadObjs.ring2.Filled = false; RadObjs.ring2.NumSides = 64
        RadObjs.ring2.Thickness = 1; RadObjs.ring2.Transparency = 0.6; RadObjs.ring2.Visible = true
    end
    RadObjs.ring2.Color = CFG.ColRadar; RadObjs.ring2.Position = center; RadObjs.ring2.Radius = r*0.5
    if not RadObjs.cross1 then
        RadObjs.cross1 = D.new("Line"); RadObjs.cross1.Thickness = 1; RadObjs.cross1.Transparency = 0.5; RadObjs.cross1.Visible = true
        RadObjs.cross2 = D.new("Line"); RadObjs.cross2.Thickness = 1; RadObjs.cross2.Transparency = 0.5; RadObjs.cross2.Visible = true
    end
    local cs = 5; RadObjs.cross1.Color = CFG.ColRadar
    RadObjs.cross1.From = center-Vector2.new(cs,0); RadObjs.cross1.To = center+Vector2.new(cs,0)
    RadObjs.cross2.Color = CFG.ColRadar
    RadObjs.cross2.From = center-Vector2.new(0,cs); RadObjs.cross2.To = center+Vector2.new(0,cs)
    if not RadObjs.north then
        RadObjs.north = D.new("Text"); RadObjs.north.Text = "N"; RadObjs.north.Color = CFG.ColRadar
        RadObjs.north.Size = 11; RadObjs.north.Center = true; RadObjs.north.Outline = true
        RadObjs.north.Transparency = 0; RadObjs.north.Visible = true; RadObjs.north.Font = FONT
    end
    RadObjs.north.Position = Vector2.new(center.X, center.Y-r+11)
end
local function destroyRadarObjs()
    for k, v in pairs(RadObjs) do
        if v and v.Destroy then pcall(function() v:Destroy() end) end; RadObjs[k] = nil
    end
end
local function drawRadar()
    if not CFG.RadarOn then destroyRadarObjs(); resetBlips(); return end
    if not Cam then return end
    local vp = Cam.ViewportSize; local r = CFG.RadarSize*0.5; local cx, cy
    if     CFG.RadarPos == "TopLeft"     then cx,cy = r+14, r+14
    elseif CFG.RadarPos == "BottomRight" then cx,cy = vp.X-r-14, vp.Y-r-14
    else                                      cx,cy = vp.X-r-14, r+14 end
    local center = Vector2.new(cx,cy)
    ensureRadarObjs(center, r); resetBlips()
    local hrp = getHRP(); if not hrp then return end
    local origin = hrp.Position; local scale = r/CFG.RadarRange
    local function plot(wpos, col, dotR, fade)
        local delta = wpos-origin; if delta.Magnitude > CFG.RadarRange then return end
        local dp = center+Vector2.new(delta.X*scale, -delta.Z*scale)
        local off = (dp-center).Magnitude; if off > r then return end
        local edgeFade = fade and (1-math.clamp(off/r, 0.6, 1))/0.4 or 1
        local dot = getBlip(); dot.Color = col; dot.Transparency = math.clamp(0.6+(1-edgeFade)*0.3, 0.6, 0.9)
        dot.Position = dp
        if CIRCLE_OK then dot.Radius = dotR or 3 else dot.Size = Vector2.new((dotR or 3)*2, (dotR or 3)*2) end
        dot.Visible = true
    end
    if CFG.ShowPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                local c2 = p.Character; local rr = c2 and c2:FindFirstChild("HumanoidRootPart")
                if rr then plot(rr.Position, CFG.ColPlayer, 4, true) end
            end
        end
    end
    if CFG.ShowNPCs then
        for _, data in pairs(NPCCache) do
            if data.hrp and data.hrp.Parent then plot(data.hrp.Position, CFG.ColNPC, 3, true) end
        end
    end
    if CFG.ShowContainers then
        for _, data in pairs(LootCache) do if data.ltype == "container" then plot(data.pos, data.col, 4, true) end end
    end
    if CFG.ShowExits then
        for _, data in pairs(LootCache) do if data.ltype == "exit" then plot(data.pos, CFG.ColExit, 5, false) end end
    end
end

-- ══════════════════════════════════════════════════════════
-- Lighting / Grass
-- ══════════════════════════════════════════════════════════
local origL = {
    Brightness = Lighting.Brightness, FogEnd = Lighting.FogEnd,
    FogStart = Lighting.FogStart, ClockTime = Lighting.ClockTime, Ambient = Lighting.Ambient,
}
local function applyLighting()
    if CFG.Fullbright then
        Lighting.Brightness = 3; Lighting.ClockTime = 12; Lighting.Ambient = Color3.fromRGB(180,180,180)
    elseif CFG.NightMode then
        Lighting.Brightness = 0; Lighting.ClockTime = 0; Lighting.Ambient = Color3.fromRGB(15,15,30)
    else
        Lighting.Brightness = origL.Brightness; Lighting.ClockTime = origL.ClockTime; Lighting.Ambient = origL.Ambient
    end
    Lighting.FogEnd   = CFG.NoFog and 1e6 or origL.FogEnd
    Lighting.FogStart = CFG.NoFog and 1e6 or origL.FogStart
end
local origGrassOn = nil
local function applyNoGrass()
    local terrain = Workspace:FindFirstChildOfClass("Terrain"); if not terrain then return end
    if origGrassOn == nil then origGrassOn = terrain.Decoration end
    terrain.Decoration = not CFG.NoGrass
end

-- ══════════════════════════════════════════════════════════
-- Inventory Viewer
-- ══════════════════════════════════════════════════════════
local InvGui = nil
local function showInventory(player)
    if InvGui and InvGui.Parent then InvGui:Destroy(); InvGui = nil end
    if not player then return end
    local pf = RS:FindFirstChild("Players"); local pp = pf and pf:FindFirstChild(player.Name)
    local sg = Instance.new("ScreenGui"); sg.Name = "OllieInvViewer"; sg.ResetOnSpawn = false
    sg.IgnoreGuiInset = true; sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; sg.Parent = LP.PlayerGui
    local frame = Instance.new("Frame"); frame.Size = UDim2.new(0,300,0,400)
    frame.Position = UDim2.new(0.5,-150,0.5,-200); frame.BackgroundColor3 = Color3.fromRGB(20,20,25)
    frame.BorderSizePixel = 0; frame.Parent = sg
    local title = Instance.new("TextLabel"); title.Size = UDim2.new(1,0,0,36)
    title.Text = "  "..player.Name; title.TextColor3 = Color3.fromRGB(100,220,255)
    title.BackgroundColor3 = Color3.fromRGB(12,12,16); title.BorderSizePixel = 0
    title.Font = Enum.Font.GothamBold; title.TextSize = 15; title.Parent = frame
    local closeBtn = Instance.new("TextButton"); closeBtn.Size = UDim2.new(0,30,0,30)
    closeBtn.Position = UDim2.new(1,-33,0,3); closeBtn.Text = "✕"
    closeBtn.TextColor3 = Color3.fromRGB(255,80,80); closeBtn.BackgroundColor3 = Color3.fromRGB(12,12,16)
    closeBtn.BorderSizePixel = 0; closeBtn.Font = Enum.Font.GothamBold; closeBtn.TextSize = 16; closeBtn.Parent = frame
    closeBtn.MouseButton1Click:Connect(function() sg:Destroy(); InvGui = nil end)
    local scroll = Instance.new("ScrollingFrame"); scroll.Size = UDim2.new(1,-8,1,-44)
    scroll.Position = UDim2.new(0,4,0,40); scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0; scroll.ScrollBarThickness = 4; scroll.Parent = frame
    local layout = Instance.new("UIListLayout"); layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0,2); layout.Parent = scroll
    local items = {}; local inv = pp and pp:FindFirstChild("Inventory")
    if inv then
        for _, item in ipairs(inv:GetChildren()) do items[#items+1] = {name=item.Name, price=price(item.Name)} end
        table.sort(items, function(a,b) return a.price > b.price end)
    end
    if #items == 0 then
        local empty = Instance.new("TextLabel"); empty.Size = UDim2.new(1,0,0,30)
        empty.Text = "Инвентарь пуст"; empty.TextColor3 = Color3.fromRGB(120,120,120)
        empty.BackgroundTransparency = 1; empty.Font = Enum.Font.Gotham; empty.TextSize = 13; empty.Parent = scroll
    else
        for i, item in ipairs(items) do
            local row = Instance.new("Frame"); row.Size = UDim2.new(1,0,0,26)
            row.BackgroundColor3 = i%2==0 and Color3.fromRGB(18,18,24) or Color3.fromRGB(24,24,32)
            row.BorderSizePixel = 0; row.LayoutOrder = i; row.Parent = scroll
            local nm = Instance.new("TextLabel"); nm.Size = UDim2.new(0.65,0,1,0)
            nm.Text = "  "..item.name; nm.TextColor3 = Color3.fromRGB(220,215,200)
            nm.BackgroundTransparency = 1; nm.Font = Enum.Font.Gotham; nm.TextSize = 12
            nm.TextXAlignment = Enum.TextXAlignment.Left; nm.Parent = row
            local pr = Instance.new("TextLabel"); pr.Size = UDim2.new(0.35,-4,1,0)
            pr.Position = UDim2.new(0.65,0,0,0)
            pr.Text = item.price > 0 and (tostring(item.price).." P") or "—"
            pr.TextColor3 = item.price > 0 and Color3.fromRGB(255,210,60) or Color3.fromRGB(100,100,100)
            pr.BackgroundTransparency = 1; pr.Font = Enum.Font.GothamBold; pr.TextSize = 12
            pr.TextXAlignment = Enum.TextXAlignment.Right; pr.Parent = row
        end
    end
    scroll.CanvasSize = UDim2.new(0,0,0,math.max(#items*28,10)); InvGui = sg
end

-- ══════════════════════════════════════════════════════════
-- Aimbot
-- ══════════════════════════════════════════════════════════
local aimTarget = nil; local aimLockUntil = 0; local fovObj = nil; local prevTargetHP = nil
local function updateFOV()
    if not (CFG.ShowFOVCircle and CFG.AimOn) then
        if fovObj then fovObj:Destroy(); fovObj = nil end; return
    end
    if not Cam then return end
    if not fovObj then
        fovObj = D.new("Circle"); fovObj.Filled = false; fovObj.NumSides = 64
        fovObj.Color = CFG.ColFOV; fovObj.Thickness = 1; fovObj.Transparency = 0.6; fovObj.Visible = true
    end
    local vp = Cam.ViewportSize
    fovObj.Position = Vector2.new(vp.X*0.5, vp.Y*0.5); fovObj.Radius = CFG.AimFOV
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
    return part.Position + getPartVelocity(part) * CFG.AimPredictMult
end
local function findTarget()
    if not Cam then return nil end
    local vp = Cam.ViewportSize; local sc = Vector2.new(vp.X*0.5, vp.Y*0.5)
    local best, bd = nil, math.huge
    local function check(char, hum)
        if not hum or hum.Health <= 0 then return end
        local part = getAimPart(char); if not part then return end
        local sp, on = w2s(getPredictedPos(part)); if not on then return end
        local d = (sp-sc).Magnitude
        if d < CFG.AimFOV and d < bd then best, bd = part, d end
    end
    if CFG.AimPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p == LP then continue end
            local char = p.Character
            if char then check(char, char:FindFirstChildOfClass("Humanoid")) end
        end
    end
    if CFG.AimNPCs then for m, data in pairs(NPCCache) do check(m, data.hum) end end
    return best
end
local function updateAim()
    updateFOV()
    if not CFG.AimOn or not Cam then aimTarget = nil; prevTargetHP = nil; return end
    local now = tick()
    local pressed = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    if pressed then
        if not aimTarget or not aimTarget.Parent then
            aimTarget = findTarget(); aimLockUntil = aimTarget and (now+CFG.AimLockDuration) or 0; prevTargetHP = nil
        end
        if aimTarget then
            local hum = aimTarget.Parent and aimTarget.Parent:FindFirstChildOfClass("Humanoid")
            if hum then
                local hp = hum.Health
                if prevTargetHP and hp < prevTargetHP then
                    if CFG.ShowHitmarker then spawnHitmarker() end; playHitsound()
                end
                prevTargetHP = hp
            end
            local dir = (getPredictedPos(aimTarget)-Cam.CFrame.Position).Unit
            local t_ = smoothStep(CFG.AimSpeed/math.max(CFG.AimSmoothing*0.1, 0.01))
            local nl = Cam.CFrame.LookVector:Lerp(dir, t_)
            Cam.CFrame = CFrame.lookAt(Cam.CFrame.Position, Cam.CFrame.Position+nl)
            aimLockUntil = now+CFG.AimLockDuration
        end
    else
        if now > aimLockUntil then aimTarget = nil; prevTargetHP = nil end
    end
end

-- ══════════════════════════════════════════════════════════
-- Render loop — Heartbeat (Delta Android)
-- ══════════════════════════════════════════════════════════
local lastLoot   = 0; local LOOT_INT    = 0.5
local lastNPCUpd = 0; local NPC_UPD_INT = 0.8
local conn       = nil

local function renderFrame()
    refreshCam(); if not Cam then return end
    local now = tick()
    if now - lastNPCUpd >= NPC_UPD_INT then lastNPCUpd = now; pcall(updateNPCCache) end
    pcall(espRender)
    if now - lastLoot >= LOOT_INT then lastLoot = now; pcall(updateLootCache); pcall(cleanWCache) end
    pcall(drawLootLayer); pcall(drawRadar); pcall(updateAim); pcall(updateHitmarkers)
end

-- ══════════════════════════════════════════════════════════
-- Start / Stop
-- ══════════════════════════════════════════════════════════
local Running = false
function StartHub()
    if Running then return end; Running = true
    buildPriceMap(); buildWeaponSet()
    connectHitEvent(); ensureHitsound(); applyLighting(); applyNoGrass()
    conn = RunService.Heartbeat:Connect(renderFrame)
end
function StopHub()
    Running = false
    if conn then conn:Disconnect(); conn = nil end
    if hitConn then pcall(function() hitConn:Disconnect() end); hitConn = nil end

    for key in pairs(ESPSlots) do removeSlot(key) end

    for obj in pairs(LootDraw) do killLootDraw(obj) end
    LootDraw = {}; LootCache = {}
    for _, c in ipairs(AttrConns) do pcall(function() c:Disconnect() end) end
    table.clear(AttrConns); table.clear(WatchedContainers); table.clear(WatchedCorpses)
    table.clear(OpenedContainers); table.clear(PlayerOpened)
    for _, conns in pairs(PromptConns) do
        for _, conn_ in ipairs(conns) do pcall(function() conn_:Disconnect() end) end
    end
    PromptConns = {}

    for _, entry in ipairs(HM_LINES) do for _, l in ipairs(entry.lines) do l.Visible = false end end
    HM_LINES = {}; HM_POOL = {}
    destroyRadarObjs()
    for i = 1, BlipN do pcall(function() Blips[i].obj:Destroy() end) end
    Blips = {}; BlipN = 0
    if fovObj then fovObj:Destroy(); fovObj = nil end
    if InvGui and InvGui.Parent then InvGui:Destroy(); InvGui = nil end
    if origGrassOn ~= nil then
        local terrain = Workspace:FindFirstChildOfClass("Terrain")
        if terrain then terrain.Decoration = origGrassOn end; origGrassOn = nil
    end
    table.clear(NPCCache); applyLighting()
end

-- ══════════════════════════════════════════════════════════
-- GUI (Rayfield)
-- ══════════════════════════════════════════════════════════
local RF
do
    local ok, lib = pcall(function()
        return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
    end)
    if ok and lib then RF = lib
    else warn("[OLLIE] Rayfield недоступен"); StartHub(); return end
end

local Win = RF:CreateWindow({
    Name               = "OLLIE HUB  v27.0",
    LoadingTitle       = "OLLIE HUB",
    LoadingSubtitle    = "ESP-Rewrite v27.0  Android/Delta",
    Theme              = "Default",
    ToggleUIKeybind    = "K",
    ConfigurationSaving= { Enabled = false },
    Discord            = { Enabled = false },
    KeySystem          = false,
})

-- ════ Tab: ESP ════
local T1 = Win:CreateTab("ESP", "eye")

T1:CreateSection("Игроки / NPC")
T1:CreateToggle({ Name="Игроки (красный)", CurrentValue=CFG.ShowPlayers, Flag="ShowPlayers",
    Callback=function(v)
        CFG.ShowPlayers = v
        if not v then
            for _, p in ipairs(Players:GetPlayers()) do if p ~= LP then removeSlot(p) end end
        end
    end })
T1:CreateToggle({ Name="NPC / Боты (зелёный)", CurrentValue=CFG.ShowNPCs, Flag="ShowNPCs",
    Callback=function(v)
        CFG.ShowNPCs = v
        if not v then for m in pairs(NPCCache) do removeSlot(m) end end
    end })

T1:CreateSection("Компоненты ESP")
T1:CreateToggle({ Name="Бокс",        CurrentValue=CFG.ESPBox,      Flag="ESPBox",
    Callback=function(v) CFG.ESPBox = v end })
T1:CreateToggle({ Name="Никнейм",     CurrentValue=CFG.ESPName,     Flag="ESPName",
    Callback=function(v) CFG.ESPName = v end })
T1:CreateToggle({ Name="Дистанция",   CurrentValue=CFG.ESPDistance, Flag="ESPDistance",
    Callback=function(v) CFG.ESPDistance = v end })
T1:CreateToggle({ Name="HP бар",      CurrentValue=CFG.ESPHP,       Flag="ESPHP",
    Callback=function(v) CFG.ESPHP = v end })
T1:CreateToggle({ Name="Линии (трейсеры)", CurrentValue=CFG.ESPLine, Flag="ESPLine",
    Callback=function(v) CFG.ESPLine = v end })

T1:CreateSection("Дистанция и стиль")
T1:CreateSlider({ Name="Дальность (Игроки)", Range={100,1200}, Increment=25, Suffix="st",
    CurrentValue=CFG.MaxDistPlayer, Flag="MaxDistPlayer",
    Callback=function(v) CFG.MaxDistPlayer = v end })
T1:CreateSlider({ Name="Дальность (NPC)", Range={100,1200}, Increment=25, Suffix="st",
    CurrentValue=CFG.MaxDistNPC, Flag="MaxDistNPC",
    Callback=function(v) CFG.MaxDistNPC = v end })
T1:CreateSlider({ Name="Толщина бокса", Range={1,4}, Increment=1,
    CurrentValue=CFG.BoxThick, Flag="BoxThick",
    Callback=function(v) CFG.BoxThick = v end })
T1:CreateSlider({ Name="Ширина HP бара", Range={2,8}, Increment=1,
    CurrentValue=CFG.HPBarW, Flag="HPBarW",
    Callback=function(v) CFG.HPBarW = v end })
T1:CreateSlider({ Name="Размер текста", Range={9,20}, Increment=1,
    CurrentValue=CFG.TextSize, Flag="TextSize",
    Callback=function(v) CFG.TextSize = v end })

T1:CreateSection("Контейнеры")
T1:CreateToggle({ Name="ESP контейнеров",   CurrentValue=CFG.ShowContainers, Flag="ShowContainers",
    Callback=function(v) CFG.ShowContainers = v end })
T1:CreateToggle({ Name="Военные",           CurrentValue=CFG.ShowMilitary,   Flag="ShowMilitary",
    Callback=function(v) CFG.ShowMilitary = v end })
T1:CreateToggle({ Name="Мед/Еда",           CurrentValue=CFG.ShowMedical,    Flag="ShowMedical",
    Callback=function(v) CFG.ShowMedical = v end })
T1:CreateToggle({ Name="Скрытые",           CurrentValue=CFG.ShowHidden,     Flag="ShowHidden",
    Callback=function(v) CFG.ShowHidden = v end })
T1:CreateToggle({ Name="Прочие",            CurrentValue=CFG.ShowOther,      Flag="ShowOther",
    Callback=function(v) CFG.ShowOther = v end })
T1:CreateToggle({ Name="Скрывать открытые", CurrentValue=CFG.RemoveWhenOpened, Flag="RemoveWhenOpened",
    Callback=function(v) CFG.RemoveWhenOpened = v end })
T1:CreateSlider({ Name="Размер кружка",  Range={3,14}, Increment=1,
    CurrentValue=CFG.LootDotRadius, Flag="LootDotRadius",
    Callback=function(v) CFG.LootDotRadius = v end })
T1:CreateSlider({ Name="Дальность лута", Range={50,600}, Increment=25, Suffix="st",
    CurrentValue=CFG.LootMaxDist, Flag="LootMaxDist",
    Callback=function(v) CFG.LootMaxDist = v end })
T1:CreateSlider({ Name="Макс. меток",    Range={10,120}, Increment=5,
    CurrentValue=CFG.MaxLootVisible, Flag="MaxLootVisible",
    Callback=function(v) CFG.MaxLootVisible = v end })

T1:CreateSection("Прочий лут")
T1:CreateToggle({ Name="Трупы",  CurrentValue=CFG.ShowCorpses, Flag="ShowCorpses", Callback=function(v) CFG.ShowCorpses = v end })
T1:CreateToggle({ Name="Дроп",   CurrentValue=CFG.ShowDrops,   Flag="ShowDrops",   Callback=function(v) CFG.ShowDrops   = v end })
T1:CreateToggle({ Name="Выходы", CurrentValue=CFG.ShowExits,   Flag="ShowExits",   Callback=function(v) CFG.ShowExits   = v end })
T1:CreateToggle({ Name="Квесты", CurrentValue=CFG.ShowQuests,  Flag="ShowQuests",  Callback=function(v) CFG.ShowQuests  = v end })

-- ════ Tab: Combat ════
local T6 = Win:CreateTab("Combat", "sword")
T6:CreateSection("Hitmarker")
T6:CreateToggle({ Name="Хитмаркер", CurrentValue=CFG.ShowHitmarker, Flag="ShowHitmarker",
    Callback=function(v) CFG.ShowHitmarker = v end })
T6:CreateToggle({ Name="Хитсаунд",  CurrentValue=CFG.ShowHitsound,  Flag="ShowHitsound",
    Callback=function(v) CFG.ShowHitsound = v end })
T6:CreateSlider({ Name="Размер",     Range={5,30}, Increment=1, CurrentValue=CFG.HitmarkerSize, Flag="HitmarkerSize",
    Callback=function(v) CFG.HitmarkerSize = v end })
T6:CreateSlider({ Name="Время ×0.1с", Range={1,20}, Increment=1, CurrentValue=math.floor(CFG.HitmarkerTime*10), Flag="HitmarkerTime",
    Callback=function(v) CFG.HitmarkerTime = v/10 end })
T6:CreateSlider({ Name="Громкость",  Range={0,10}, Increment=1, CurrentValue=math.floor(CFG.HitsoundVol*10), Flag="HitsoundVol",
    Callback=function(v) CFG.HitsoundVol = v/10 end })

-- ════ Tab: Radar ════
local T2 = Win:CreateTab("Radar", "radar")
T2:CreateToggle({ Name="Радар", CurrentValue=CFG.RadarOn, Flag="RadarOn",
    Callback=function(v) CFG.RadarOn = v end })
T2:CreateSlider({ Name="Размер",    Range={100,280}, Increment=10, CurrentValue=CFG.RadarSize, Flag="RadarSize",
    Callback=function(v) CFG.RadarSize = v end })
T2:CreateSlider({ Name="Дальность", Range={100,700}, Increment=25, Suffix="st", CurrentValue=CFG.RadarRange, Flag="RadarRange",
    Callback=function(v) CFG.RadarRange = v end })
T2:CreateDropdown({ Name="Позиция", Options={"TopRight","TopLeft","BottomRight"},
    CurrentOption={CFG.RadarPos}, Flag="RadarPos",
    Callback=function(v) CFG.RadarPos = v[1] end })

-- ════ Tab: Visual ════
local T3 = Win:CreateTab("Visual", "sun")
T3:CreateToggle({ Name="Fullbright", CurrentValue=CFG.Fullbright, Flag="Fullbright",
    Callback=function(v) CFG.Fullbright=v; if v then CFG.NightMode=false end; applyLighting() end })
T3:CreateToggle({ Name="Night Mode", CurrentValue=CFG.NightMode, Flag="NightMode",
    Callback=function(v) CFG.NightMode=v; if v then CFG.Fullbright=false end; applyLighting() end })
T3:CreateToggle({ Name="No Fog",   CurrentValue=CFG.NoFog,   Flag="NoFog",
    Callback=function(v) CFG.NoFog=v; applyLighting() end })
T3:CreateToggle({ Name="No Grass", CurrentValue=CFG.NoGrass, Flag="NoGrass",
    Callback=function(v) CFG.NoGrass=v; applyNoGrass() end })

-- ════ Tab: Aimbot ════
local T4 = Win:CreateTab("Aimbot", "crosshair")
T4:CreateToggle({ Name="Aimbot (ПКМ)", CurrentValue=CFG.AimOn, Flag="AimOn",
    Callback=function(v) CFG.AimOn=v; if not v and fovObj then fovObj:Destroy(); fovObj=nil end end })
T4:CreateToggle({ Name="FOV окружность", CurrentValue=CFG.ShowFOVCircle, Flag="ShowFOVCircle",
    Callback=function(v) CFG.ShowFOVCircle=v; if not v and fovObj then fovObj:Destroy(); fovObj=nil end end })
T4:CreateToggle({ Name="Игроки",     CurrentValue=CFG.AimPlayers,    Flag="AimPlayers",
    Callback=function(v) CFG.AimPlayers = v end })
T4:CreateToggle({ Name="NPC",        CurrentValue=CFG.AimNPCs,       Flag="AimNPCs",
    Callback=function(v) CFG.AimNPCs = v end })
T4:CreateToggle({ Name="Упреждение", CurrentValue=CFG.AimPrediction, Flag="AimPrediction",
    Callback=function(v) CFG.AimPrediction = v end })
T4:CreateSlider({ Name="Скорость", Range={1,10}, Increment=1,
    CurrentValue=math.max(1,math.floor(CFG.AimSpeed*20)), Flag="AimSpeed",
    Callback=function(v) CFG.AimSpeed = v/20 end })
T4:CreateSlider({ Name="Плавность", Range={1,20}, Increment=1, CurrentValue=CFG.AimSmoothing, Flag="AimSmoothing",
    Callback=function(v) CFG.AimSmoothing = v end })
T4:CreateSlider({ Name="FOV", Range={30,350}, Increment=5, CurrentValue=CFG.AimFOV, Flag="AimFOV",
    Callback=function(v) CFG.AimFOV = v end })
T4:CreateSlider({ Name="Lock сек", Range={1,20}, Increment=1,
    CurrentValue=math.floor(CFG.AimLockDuration*10), Flag="AimLockDuration",
    Callback=function(v) CFG.AimLockDuration = v/10 end })
T4:CreateDropdown({ Name="Часть тела", Options={"Head","UpperTorso","Torso","HumanoidRootPart"},
    CurrentOption={CFG.AimPart}, Flag="AimPart",
    Callback=function(v) CFG.AimPart = v[1]; aimTarget = nil end })

-- ════ Tab: Main ════
local T5 = Win:CreateTab("Main", "home")
T5:CreateSection("Управление")
T5:CreateButton({ Name="Start",           Callback=function() StartHub() end })
T5:CreateButton({ Name="Stop",            Callback=function() StopHub() end })
T5:CreateButton({ Name="Обновить данные", Callback=function() buildPriceMap(); buildWeaponSet() end })
T5:CreateButton({ Name="Сбросить NPC кэш", Callback=function() table.clear(NPCCache) end })

T5:CreateSection("Инвентарь игрока")
local invPlayerOptions = {"— выбрать —"}
for _, p in ipairs(Players:GetPlayers()) do if p ~= LP then invPlayerOptions[#invPlayerOptions+1] = p.Name end end
local selectedInvPlayer = nil
T5:CreateDropdown({ Name="Игрок", Options=invPlayerOptions, CurrentOption={"— выбрать —"}, Flag="InvPlayer",
    Callback=function(v) selectedInvPlayer = Players:FindFirstChild(v[1]) end })
T5:CreateButton({ Name="Показать инвентарь", Callback=function() showInventory(selectedInvPlayer) end })

T5:CreateSection("Инфо")
T5:CreateLabel("OLLIE HUB v27.0 — HRP+Head anchor ESP")
T5:CreateLabel("Игроки — красный / NPC/Боты — зелёный")
T5:CreateLabel("Box · HP · Nickname · Distance · Line")
T5:CreateLabel("NPC: AiZones + Bots + NPCs + Entities + ...")
T5:CreateLabel("Toggle UI: K    Aimbot: ПКМ")

StartHub()
