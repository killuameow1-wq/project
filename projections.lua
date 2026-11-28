-- ╔══════════════════════════════════════════════════════════════════╗
-- ║        OLLIE HUB v26  ·  Project Delta                          ║
-- ║        ESP: espv1 (приоритет) — box, line, hp, dist,           ║
-- ║             name+bg, skeleton, RGB, box scaling                  ║
-- ║        FRIENDLY/HOSTILE NPC-фильтр из espv1                     ║
-- ║        Aimbot, Radar, Loot, Hitmarker, Lighting из v25.7        ║
-- ╚══════════════════════════════════════════════════════════════════╝

local Players    = game:GetService("Players")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")
local RS         = game:GetService("ReplicatedStorage")
local LP         = Players.LocalPlayer

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

print("[OLLIE HUB v26] Project Delta build loaded")

local D = Drawing
if not D then warn("[OLLIE] Drawing API недоступен"); return end

local FONT = Drawing.Fonts
    and (Drawing.Fonts.Plex or Drawing.Fonts.Monospace or Drawing.Fonts.UI)
    or 2

local CIRCLE_OK = pcall(function()
    local c = D.new("Circle"); c.Filled = true; c:Destroy()
end)

-- ══════════════════════════════════════════════════════════
-- ══ CONFIG (espv1 приоритет) ══════════════════════════════
-- ══════════════════════════════════════════════════════════
local CFG = {
    -- ESP (espv1)
    ESPEnabled      = false,
    ShowPlayers     = true,
    ShowNPCs        = true,
    ShowBoxes       = true,
    ShowHP          = true,
    ShowName        = true,
    ShowDistance    = true,
    ShowLines       = true,
    ShowSkeleton    = false,
    MaxDistPlayer   = 5000,
    MaxDistNPC      = 5000,

    BoxScaling      = true,
    BaseBoxWidth    = 40,
    BaseBoxHeight   = 70,

    NameBackground      = true,
    NameBgColor         = Color3.fromRGB(0, 0, 0),
    NameBgTransparency  = 0.5,
    NameBgPadding       = 3,

    ColPlayer       = Color3.fromRGB(0, 255, 127),
    PlayerRGB       = false,
    PlayerRGBSpeed  = 1,

    ColNPC          = Color3.fromRGB(255, 165, 0),
    NPCRGB          = false,
    NPCRGBSpeed     = 1,

    ColDistText     = Color3.fromRGB(220, 220, 220),
    ColLine         = Color3.fromRGB(255, 0, 0),
    ColSkeleton     = Color3.fromRGB(255, 180, 60),

    BoxThick        = 1,
    HPBarW          = 3,
    TextSize        = 14,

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

    ColCorpse       = Color3.fromRGB(255, 70, 70),
    ColDrop         = Color3.fromRGB(80, 220, 255),
    ColExit         = Color3.fromRGB(60, 255, 120),
    ColQuest        = Color3.fromRGB(190, 100, 255),

    -- Hitmarker
    ShowHitmarker   = true,
    HitmarkerSize   = 10,
    HitmarkerTime   = 0.25,
    ShowHitsound    = true,
    HitsoundVol     = 0.6,
    ColHitmarker    = Color3.fromRGB(255, 60, 60),

    -- Lighting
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
-- ══ FRIENDLY / HOSTILE NPC FILTER (espv1) ════════════════
-- ══════════════════════════════════════════════════════════
local FRIENDLY_NPC = {
    ["Anna"] = true, ["Robert"] = true, ["Designer"] = true,
    ["George"] = true, ["Tarmo"] = true, ["Seryozha"] = true,
    ["Sophia"] = true, ["Nurse"] = true, ["Blaze"] = true,
    ["Mihkel"] = true, ["Jake"] = true, ["Broker"] = true,
    ["Boss"] = true, ["UNO Peacekeeper"] = true,
    ["UNO Peacekeepers"] = true, ["Peacekeeper"] = true,
    ["Peacekeepers"] = true,
}

local HOSTILE_NPC = {
    ["Whisper"] = true, ["Dozer"] = true, ["Anton"] = true,
    ["Death"] = true, ["DEATH"] = true, ["MI-24V"] = true,
    ["Scav King"] = true, ["BTR-80"] = true, ["Griff"] = true,
    ["Highway Rat"] = true, ["Highway Bandit"] = true,
    ["Wasteland Rat"] = true, ["Wasteland Bandit"] = true,
    ["Sniper Bandit"] = true, ["Marksman Bandit"] = true,
    ["Anton Guard"] = true, ["Occupant Survey Team Member"] = true,
    ["Occupant Survey Team"] = true, ["Occupant Soldier"] = true,
    ["Occupant Sniper"] = true, ["UNO Soldier"] = true,
    ["Scav"] = true, ["Scavs"] = true,
}

local AIZonesCache = {}

local function refreshAIZones()
    AIZonesCache = {}
    for _, obj in pairs(Workspace:GetChildren()) do
        local n = obj.Name:lower()
        if n:find("aizone") or n:find("ai_zone") or n:find("aizones") or n:find("npc") then
            AIZonesCache[obj] = true
        end
    end
    if next(AIZonesCache) == nil then
        for _, obj in pairs(Workspace:GetChildren()) do
            if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
                if not Players:GetPlayerFromCharacter(obj) then
                    AIZonesCache[obj] = true
                end
            end
        end
    end
end

local function isNPC(character)
    if not character or not character:FindFirstChildOfClass("Humanoid") then return false end
    if Players:GetPlayerFromCharacter(character) then return false end
    local name = character.Name
    for friendlyName in pairs(FRIENDLY_NPC) do
        if name:find(friendlyName) then return false end
    end
    for hostileName in pairs(HOSTILE_NPC) do
        if name:find(hostileName) then return true end
    end
    if next(AIZonesCache) ~= nil then
        for zone in pairs(AIZonesCache) do
            if typeof(zone) == "Instance" and zone:IsA("Model")
                and character:IsDescendantOf(zone) then
                return true
            end
        end
    end
    return true
end

-- ══════════════════════════════════════════════════════════
-- ══ Container categories (v25.7) ══════════════════════════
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
    for _, k in ipairs(MEDICAL_KEYS) do
        if lo:find(k:lower()) then return "medical" end
    end
    for _, k in ipairs(MILITARY_KEYS) do
        if lo:find(k:lower()) then return "military" end
    end
    return "other"
end

local CAT_COLOR = {
    military = Color3.fromRGB(255, 220, 40),
    medical  = Color3.fromRGB(60, 220, 80),
    hidden   = Color3.fromRGB(255, 50, 50),
    other    = Color3.fromRGB(160, 160, 160),
}

-- ══════════════════════════════════════════════════════════
-- ══ Price / Weapon maps ════════════════════════════════════
-- ══════════════════════════════════════════════════════════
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

-- ══════════════════════════════════════════════════════════
-- ══ Camera / helpers ═══════════════════════════════════════
-- ══════════════════════════════════════════════════════════
local Cam
local function refreshCam() Cam = Workspace.CurrentCamera end

local function w2s(world)
    if not Cam then return Vector2.new(), false end
    local sp = Cam:WorldToViewportPoint(world)
    if sp.Z <= 0 then return Vector2.new(sp.X, sp.Y), false end
    return Vector2.new(sp.X, sp.Y), true
end

local function distSq(pos)
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return 99999 * 99999 end
    local d = hrp.Position - pos
    return d.X*d.X + d.Y*d.Y + d.Z*d.Z
end

local function distM(pos)
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return 99999 end
    return math.round((hrp.Position - pos).Magnitude)
end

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

local function dropVal(v)
    if type(v) == "table" then return v[1] end
    return tostring(v)
end

-- ══════════════════════════════════════════════════════════
-- ══ Drawing helpers ════════════════════════════════════════
-- ══════════════════════════════════════════════════════════
local function mkText(txt, col, pos, sz, trans)
    local d = D.new("Text")
    d.Text=safeStr(txt); d.Color=col; d.Size=sz or CFG.TextSize
    d.Center=true; d.Outline=true; d.OutlineColor=Color3.new(0,0,0)
    d.Position=pos; d.Font=FONT; d.Transparency=trans or 0; d.Visible=true
    return {obj=d}
end

local function mkSquare(col, filled, thick, trans)
    local s = D.new("Square"); s.Color=col; s.Filled=filled or false
    s.Visible=true; s.Thickness=thick or 1; s.Transparency=trans or 0
    return {obj=s}
end

local function mkLine(col, thick, trans)
    local ok, l = pcall(function()
        local ln = D.new("Line"); ln.Color=col; ln.Thickness=thick or 1
        ln.Transparency=trans or 0; ln.Visible=true; return ln
    end)
    if ok and l then return {obj=l} end
    return {obj=nil}
end

local function mkCircle(col, radius, filled, trans)
    if not CIRCLE_OK then
        local s = D.new("Square"); s.Color=col; s.Filled=true
        s.Transparency=trans or 0.85; s.Visible=true
        return {obj=s, isSq=true}
    end
    local ok, c = pcall(function()
        local ci = D.new("Circle")
        ci.Color=col; ci.Filled=filled ~= false; ci.NumSides=16
        ci.Radius=radius or 5; ci.Transparency=trans or 0.85; ci.Visible=true
        return ci
    end)
    if ok and c then return {obj=c, isSq=false} end
    local s = D.new("Square"); s.Color=col; s.Filled=true
    s.Transparency=trans or 0.85; s.Visible=true
    return {obj=s, isSq=true}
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
-- ══ BPCache (v25.7) ════════════════════════════════════════
-- ══════════════════════════════════════════════════════════
local BPCache = {}

local function clearBPCache(char)
    local entry = BPCache[char]
    if not entry then return end
    for _, c in ipairs(entry.conns) do pcall(function() c:Disconnect() end) end
    BPCache[char] = nil
end

local function getBPList(char)
    local entry = BPCache[char]
    if entry then return entry.parts end
    local parts = {}
    for _, bp in ipairs(char:GetDescendants()) do
        if bp:IsA("BasePart") and bp.Transparency < 0.95 then
            parts[#parts+1] = bp
        end
    end
    local conns = {}
    local function invalidate() clearBPCache(char) end
    pcall(function() conns[1] = char.ChildAdded:Connect(invalidate) end)
    pcall(function() conns[2] = char.ChildRemoved:Connect(invalidate) end)
    BPCache[char] = {parts=parts, conns=conns}
    return parts
end

-- ══════════════════════════════════════════════════════════
-- ══ espv1 box: WorldToViewportPoint + BoxScaling ══════════
-- ══════════════════════════════════════════════════════════
local function espBoxV1(char, root)
    -- Используем espv1-подход: scale по FOV и дистанции
    if not Cam then return nil end
    local screenPos = Cam:WorldToViewportPoint(root.Position)
    local onScreen = screenPos.Z > 0
    if not onScreen then return nil end

    local vp = Cam.ViewportSize
    local px, py = screenPos.X, screenPos.Y
    if px < -200 or px > vp.X + 200 or py < -200 or py > vp.Y + 200 then
        return nil
    end

    local h, w
    if CFG.BoxScaling then
        local scale = 1 / (screenPos.Z * math.tan(math.rad(Cam.FieldOfView * 0.5)) * 2) * 100
        h = math.clamp(math.floor(CFG.BaseBoxHeight * scale), 20, 400)
        w = math.clamp(math.floor(CFG.BaseBoxWidth * scale), 10, 250)
    else
        h = CFG.BaseBoxHeight
        w = CFG.BaseBoxWidth
    end

    local topY   = py - h * 0.5
    local leftX  = px - w * 0.5
    return { x=leftX, y=topY, w=w, h=h, cx=px, top=topY, bot=topY+h }
end

-- ══════════════════════════════════════════════════════════
-- ══ Skeleton (v25.7) ═══════════════════════════════════════
-- ══════════════════════════════════════════════════════════
local SKEL_R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},{"LowerTorso","HumanoidRootPart"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
}
local SKEL_R6 = {
    {"Head","Torso"},{"Torso","Right Arm"},{"Torso","Left Arm"},
    {"Torso","Right Leg"},{"Torso","Left Leg"},
}

local SkelLines = {}

local function skelClear(key)
    local d = SkelLines[key]
    if not d then return end
    for _, l in ipairs(d.lines) do kill(l) end
    SkelLines[key] = nil
end

local function skelHide(key)
    local d = SkelLines[key]
    if not d then return end
    for _, l in ipairs(d.lines) do hide(l) end
end

local function detectRigType(char)
    if char:FindFirstChild("UpperTorso") then return "R15" end
    return "R6"
end

local function getSkelTable(rigType)
    if rigType == "R15" then return SKEL_R15 end
    return SKEL_R6
end

local function skelDraw(key, char, col)
    if not CFG.ShowSkeleton then
        skelHide(key); return
    end
    local d = SkelLines[key]
    if not d then
        local rigType = detectRigType(char)
        local pairs_tbl = getSkelTable(rigType)
        local n = #pairs_tbl
        local lines = {}
        for _ = 1, n do lines[#lines+1] = mkLine(col, 1, 0) end
        SkelLines[key] = {lines=lines, n=n, rigType=rigType}
        d = SkelLines[key]
    end
    local pairs_tbl = getSkelTable(d.rigType)
    local n = #pairs_tbl
    if d.n ~= n then
        for _, l in ipairs(d.lines) do kill(l) end
        local rigType = detectRigType(char)
        pairs_tbl = getSkelTable(rigType)
        n = #pairs_tbl
        local lines = {}
        for _ = 1, n do lines[#lines+1] = mkLine(col, 1, 0) end
        d.lines = lines; d.n = n; d.rigType = rigType
    end
    for idx, pair in ipairs(pairs_tbl) do
        local partA = char:FindFirstChild(pair[1])
        local partB = char:FindFirstChild(pair[2])
        local line  = d.lines[idx]
        if partA and partB then
            local spA, okA = w2s(partA.Position)
            local spB, okB = w2s(partB.Position)
            if okA and okB then
                setLine(line, spA, spB, col, 0)
            else
                hide(line)
            end
        else
            hide(line)
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- ══ ESP draw (espv1 logic) ═════════════════════════════════
-- ══════════════════════════════════════════════════════════
local ESPData   = {}
local ESPGen    = {}
local currentGen = 0
local _deadESP  = {}
local NPCCache  = {}

-- RGB state
local playerHue = 0
local npcHue    = 0

local function getHealthColor(ratio)
    ratio = math.clamp(ratio, 0, 1)
    if ratio > 0.5 then
        local t = (ratio - 0.5) * 2
        return Color3.new(1 - t, 1, 0)
    else
        local t = ratio * 2
        return Color3.new(1, t, 0)
    end
end

local function espClear(key)
    local d = ESPData[key]; if not d then return end
    kill(d.box); kill(d.name); kill(d.nameBg); kill(d.dist)
    kill(d.hpBg); kill(d.hpFill); kill(d.line)
    ESPData[key] = nil; ESPGen[key] = nil
    skelClear(key)
    pcall(clearBPCache, key)
end

local function espHide(key)
    local d = ESPData[key]; if not d then return end
    hide(d.box); hide(d.name); hide(d.nameBg); hide(d.dist)
    hide(d.hpBg); hide(d.hpFill); hide(d.line)
    skelHide(key)
end

local function espDraw(key, char, hum, root, dist, color, displayName)
    if not char or not char.Parent or not hum or hum.Health <= 0 then
        espClear(key); return
    end

    -- espv1-style box
    local box = espBoxV1(char, root)
    if not box then espHide(key); return end

    ESPGen[key] = currentGen

    if not ESPData[key] then
        ESPData[key] = {
            box    = mkSquare(color, false, CFG.BoxThick, 0),
            name   = mkText("", color, Vector2.new(), CFG.TextSize, 0),
            nameBg = mkSquare(CFG.NameBgColor, true, 0, CFG.NameBgTransparency),
            dist   = mkText("", CFG.ColDistText, Vector2.new(), CFG.TextSize - 2, 0),
            hpBg   = mkSquare(Color3.new(0,0,0), true, 1, 0.5),
            hpFill = mkSquare(Color3.fromRGB(255,255,0), true, 1, 0),
            line   = mkLine(CFG.ColLine, CFG.BoxThick, 0),
        }
    end
    local d = ESPData[key]
    local name = displayName or tostring(char.Name or "?")
    name = name:sub(1, 24)

    -- Box
    if CFG.ShowBoxes then
        setBox(d.box, box.x, box.y, box.w, box.h, color, 0)
    else hide(d.box) end

    -- Name + background (espv1)
    if CFG.ShowName then
        d.name.obj.Text = name
        d.name.obj.Color = color
        d.name.obj.Position = Vector2.new(box.cx, box.y - 16)
        d.name.obj.Visible = true

        if CFG.NameBackground then
            local tb = d.name.obj.TextBounds
            local bgW = tb.X + CFG.NameBgPadding * 2
            local bgH = tb.Y + CFG.NameBgPadding * 2
            d.nameBg.obj.Size = Vector2.new(bgW, bgH)
            d.nameBg.obj.Position = Vector2.new(
                box.cx - bgW * 0.5,
                (box.y - 16) - bgH * 0.5
            )
            d.nameBg.obj.Color = CFG.NameBgColor
            d.nameBg.obj.Transparency = CFG.NameBgTransparency
            d.nameBg.obj.Visible = true
        else
            hide(d.nameBg)
        end
    else
        hide(d.name); hide(d.nameBg)
    end

    -- Distance
    if CFG.ShowDistance then
        setT(d.dist, string.format("[%d studs]", dist), CFG.ColDistText,
            Vector2.new(box.cx, box.bot + 4), CFG.TextSize - 2, 0)
    else hide(d.dist) end

    -- HP bar (espv1 style: left side, vertical)
    if CFG.ShowHP and hum then
        local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
        local hpX = box.x - CFG.HPBarW - 3
        setBox(d.hpBg, hpX, box.y, CFG.HPBarW, box.h, Color3.new(0,0,0), 0.5)
        if ratio > 0.01 then
            local fh = box.h * ratio
            local fy = box.y + box.h - fh
            setBox(d.hpFill, hpX, fy, CFG.HPBarW, fh, getHealthColor(ratio), 0)
        else hide(d.hpFill) end
    else
        hide(d.hpBg); hide(d.hpFill)
    end

    -- Line
    if CFG.ShowLines then
        local sb = getScreenBottom()
        setLine(d.line, sb, Vector2.new(box.cx, box.bot), color, 0)
    else hide(d.line) end

    -- Skeleton
    skelDraw(key, char, color)
end

local function espRender()
    if not CFG.ESPEnabled then return end
    if not Cam then return end
    currentGen = currentGen + 1
    local cg = currentGen

    -- Update RGB hues
    if CFG.PlayerRGB then
        playerHue = (playerHue + CFG.PlayerRGBSpeed * 0.01) % 1
    end
    if CFG.NPCRGB then
        npcHue = (npcHue + CFG.NPCRGBSpeed * 0.01) % 1
    end
    local playerColor = CFG.PlayerRGB and Color3.fromHSV(playerHue, 1, 1) or CFG.ColPlayer
    local npcColor    = CFG.NPCRGB    and Color3.fromHSV(npcHue, 1, 1)    or CFG.ColNPC

    if CFG.ShowPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p == LP then continue end
            if not p.Parent then espClear(p); continue end
            local char = p.Character
            local hum  = char and char:FindFirstChildOfClass("Humanoid")
            local hrp  = char and char:FindFirstChild("HumanoidRootPart")
            if hum and hrp and hum.Health > 0 and char.Parent then
                local d = distM(hrp.Position)
                if d <= CFG.MaxDistPlayer then
                    local pname = p.DisplayName ~= "" and p.DisplayName or p.Name
                    espDraw(p, char, hum, hrp, d, playerColor, pname)
                else espClear(p) end
            else espClear(p) end
        end
    end

    if CFG.ShowNPCs then
        for m, data in pairs(NPCCache) do
            if data.hrp and data.hrp.Parent then
                data.dist = distM(data.hrp.Position)
            end
            if not m.Parent or not data.hum or not data.hum.Parent
                or data.hum.Health <= 0 then
                espClear(m); NPCCache[m] = nil
            elseif data.dist <= CFG.MaxDistNPC then
                espDraw(m, m, data.hum, data.hrp, data.dist, npcColor, data.displayName)
            else espClear(m) end
        end
    end

    -- Sweep dead
    local deadN = 0
    for key, gen in pairs(ESPGen) do
        if gen ~= cg then deadN = deadN + 1; _deadESP[deadN] = key end
    end
    for i = 1, deadN do espClear(_deadESP[i]); _deadESP[i] = nil end
end

-- ══════════════════════════════════════════════════════════
-- ══ NPC cache ══════════════════════════════════════════════
-- ══════════════════════════════════════════════════════════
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
    if dn and type(dn)=="string" and dn~="" then return dn end
    local an = m:GetAttribute("Name")
    if an and type(an)=="string" and an~="" then return an end
    local base = m.Name:gsub("_%d+$","")
    return base ~= "" and base or "Bot"
end

local function updateNPCCache()
    table.clear(NPCCache)
    local playerChars = buildPlayerCharSet()
    local maxDSq = CFG.MaxDistNPC * CFG.MaxDistNPC

    local function tryAdd(m)
        if not m or not m:IsA("Model") then return end
        if NPCCache[m] then return end
        if m == LP.Character then return end
        if playerChars[m] then return end
        -- espv1 filter
        if not isNPC(m) then return end
        local hum = m:FindFirstChildOfClass("Humanoid")
        local hrp = m:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then
            local dsq = distSq(hrp.Position)
            if dsq > maxDSq then return end
            NPCCache[m] = {
                hrp = hrp, hum = hum,
                dist = math.round(math.sqrt(dsq)),
                displayName = getNPCDisplayName(m),
            }
        end
    end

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
    -- Also scan Workspace directly (espv1 fallback)
    for _, obj in pairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and not NPCCache[obj] then
            tryAdd(obj)
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- ══ Loot cache (v25.7, НЕ ТРОНУТО) ══════════════════════
-- ══════════════════════════════════════════════════════════
local LootCache = {}
local LootDraw  = {}
local WatchedContainers = {}
local AttrConns  = {}
local PromptConns = {}
local lastWatchClean = 0
local WATCH_CLEAN_INT = 10

local OpenedContainers = setmetatable({}, {__mode = "k"})
local PlayerOpened     = setmetatable({}, {__mode = "k"})

local function killLootDraw(obj)
    local d = LootDraw[obj]
    if not d then return end
    if d.circle then kill(d.circle) end
    if d.lbl    then kill(d.lbl)    end
    if d.line   then kill(d.line)   end
    LootDraw[obj] = nil
end

local function killLootDrawDead()
    local dead = {}
    for obj in pairs(LootDraw) do
        if not LootCache[obj] then dead[#dead+1] = obj end
    end
    for _, obj in ipairs(dead) do killLootDraw(obj) end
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
            local conn = prompt.PromptTriggered:Connect(function()
                PlayerOpened[c] = true; purgeContainer(c, true)
            end)
            table.insert(PromptConns[c], conn); connected = true
        end)
        pcall(function()
            local conn = prompt.PromptButtonHoldBegan:Connect(function()
                PlayerOpened[c] = true; purgeContainer(c, true)
            end)
            table.insert(PromptConns[c], conn)
        end)
    end
    local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function()
            if not PromptConns[c] then PromptConns[c] = {} end
            local conn = cd.MouseClick:Connect(function()
                PlayerOpened[c] = true; purgeContainer(c, true)
            end)
            table.insert(PromptConns[c], conn); connected = true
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
    local now = tick()
    if now - lastWatchClean < WATCH_CLEAN_INT then return end
    lastWatchClean = now
    local dead = {}
    for c in pairs(WatchedContainers) do
        if not c or not c.Parent then dead[#dead+1] = c end
    end
    for _, c in ipairs(dead) do
        WatchedContainers[c]=nil; OpenedContainers[c]=nil; PlayerOpened[c]=nil
        LootCache[c]=nil; killLootDraw(c)
        if PromptConns[c] then
            for _, conn in ipairs(PromptConns[c]) do pcall(function() conn:Disconnect() end) end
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
    for _, k in ipairs(KNOWN) do
        if lo:find(k, 1, true) then return true end
    end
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
            if c:GetAttribute("CanSpawnLoot")==false or c:GetAttribute("IsOpened")==true then
                OpenedContainers[c]=true; killLootDraw(c); continue
            end
        end
        local pos = getPos(c); if not pos then continue end
        local d = distM(pos); if d > maxD then continue end
        local cname = cleanName(c:GetAttribute("DisplayName"), c.Name)
        local cat = containerCategory(cname)
        if cat=="military" and not CFG.ShowMilitary then continue end
        if cat=="medical"  and not CFG.ShowMedical  then continue end
        if cat=="hidden"   and not CFG.ShowHidden   then continue end
        if cat=="other"    and not CFG.ShowOther    then continue end
        newCache[c] = {pos=pos, col=CAT_COLOR[cat], ltype="container", cat=cat, dist=d, distStr=d.."st"}
    end
end

local function updateLootCache()
    local newCache = {}
    local maxD = CFG.LootMaxDist
    if CFG.ShowContainers then
        for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do
            scanContainerFolder(Workspace:FindFirstChild(rootName), newCache, maxD)
        end
    end
    local droots = Workspace:FindFirstChild("DroppedItems")
    if droots then
        for _, dr in ipairs(droots:GetChildren()) do
            if OpenedContainers[dr] then continue end
            local pos = getPos(dr); if not pos then continue end
            local dm = distM(pos); if dm > maxD then continue end
            local name = cleanName(dr:GetAttribute("DisplayName"), dr.Name)
            local isCorpse = dr:FindFirstChildOfClass("Humanoid") ~= nil
            local inv = dr:FindFirstChild("Inventory")
            local cnt = inv and #inv:GetChildren() or 0
            if isCorpse then
                if not CFG.ShowCorpses then continue end
                pcall(watchContainer, dr); pcall(watchCorpseInv, dr)
                if CFG.RemoveWhenOpened and dr:GetAttribute("CanSpawnLoot")==false then
                    OpenedContainers[dr]=true; killLootDraw(dr); continue
                end
                newCache[dr] = {pos=pos, col=CFG.ColCorpse, ltype="corpse", dist=dm, distStr=dm.."st", label=name.." "..cnt.."шт"}
            else
                if not CFG.ShowDrops then continue end
                local v = price(name)
                if CFG.MinValue > 0 and v < CFG.MinValue then continue end
                newCache[dr] = {pos=pos, col=CFG.ColDrop, ltype="drop", dist=dm, distStr=dm.."st", label=name}
            end
        end
    end
    local no = Workspace:FindFirstChild("NoCollision")
    local ex = no and no:FindFirstChild("ExitLocations")
    if ex and CFG.ShowExits then
        for _, e in ipairs(ex:GetChildren()) do
            local pos = getPos(e); if not pos then continue end
            local dm = distM(pos); if dm > maxD then continue end
            newCache[e] = {pos=pos, col=CFG.ColExit, ltype="exit", dist=dm, distStr=dm.."st", label="EXIT"}
        end
    end
    local qroot = Workspace:FindFirstChild("QuestItems")
    if qroot and CFG.ShowQuests then
        for _, q in ipairs(qroot:GetChildren()) do
            if q:GetAttribute("Hidden")==true then continue end
            local pos = getPos(q); if not pos then continue end
            local dm = distM(pos); if dm > maxD then continue end
            local qname = cleanName(q:GetAttribute("DisplayName"), q.Name)
            newCache[q] = {pos=pos, col=CFG.ColQuest, ltype="quest", dist=dm, distStr=dm.."st", label=qname}
        end
    end
    LootCache = newCache
    cleanWatchedContainers()
end

-- ══════════════════════════════════════════════════════════
-- ══ Loot drawing (v25.7) ══════════════════════════════════
-- ══════════════════════════════════════════════════════════
local _sortBuf = {}
local _sortN   = 0

local function lootAlpha(dist, maxDist)
    local t = math.clamp(dist / math.max(maxDist, 1), 0, 1)
    local fs = math.clamp(CFG.LootFadeStart, 0, 0.99)
    local denom = math.max(1 - fs, 0.01)
    local fadeT = math.clamp((t - fs) / denom, 0, 1)
    local alpha = 1 - fadeT * fadeT
    local sz = math.round(CFG.LootTextNear + (CFG.LootTextFar - CFG.LootTextNear) * t)
    return alpha, sz
end

local function drawLootLayer()
    if not Cam then return end
    killLootDrawDead()
    _sortN = 0
    for obj, data in pairs(LootCache) do
        _sortN = _sortN + 1
        _sortBuf[_sortN] = {obj=obj, data=data}
    end
    for i = _sortN+1, #_sortBuf do _sortBuf[i] = nil end
    if _sortN > 1 then
        local sl = table.move(_sortBuf, 1, _sortN, 1, {})
        table.sort(sl, function(a, b) return (a.data.dist or 0) > (b.data.dist or 0) end)
        table.move(sl, 1, _sortN, 1, _sortBuf)
    end
    local maxV = CFG.MaxLootVisible
    local startIdx = _sortN > maxV and (_sortN - maxV + 1) or 1
    local maxD = CFG.LootMaxDist
    for idx = 1, _sortN do
        local entry = _sortBuf[idx]; if not entry then continue end
        local obj = entry.obj; local data = entry.data
        if idx < startIdx then
            local dd = LootDraw[obj]
            if dd then hide(dd.circle); hide(dd.lbl); if dd.line then hide(dd.line) end end
            continue
        end
        local sp, on = w2s(data.pos + Vector3.new(0, 1.4, 0))
        if not on then
            local dd = LootDraw[obj]
            if dd then hide(dd.circle); hide(dd.lbl); if dd.line then hide(dd.line) end end
            continue
        end
        local dist = data.dist or 0
        local alpha, textSz = lootAlpha(dist, maxD)
        local col = data.col
        local isContainer = data.ltype == "container"
        if not LootDraw[obj] then
            local circ = mkCircle(col, CFG.LootDotRadius, not isContainer, 1 - alpha * 0.15)
            LootDraw[obj] = {circle=circ, lbl=mkText("", col, sp, textSz, alpha), line=nil}
        end
        local dd = LootDraw[obj]
        local rad = isContainer and (CFG.LootDotRadius + 1) or CFG.LootDotRadius
        setCircle(dd.circle, sp, col, rad, 1 - (alpha * 0.1))
        local distLabel = data.distStr or (dist.."m")
        setT(dd.lbl, distLabel, col, Vector2.new(sp.X, sp.Y + rad + 3), textSz, alpha)
        if CFG.ShowLootLines and not isContainer then
            if not dd.line then dd.line = mkLine(col, 1, 0.4) end
            setLine(dd.line, getScreenBottom(), sp, col, math.clamp(0.25 + (1-alpha)*0.35, 0.25, 0.6))
        elseif dd.line then
            hide(dd.line)
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- ══ Hitmarker (v25.7) ══════════════════════════════════════
-- ══════════════════════════════════════════════════════════
local HM_LINES = {}; local HM_POOL = {}

local function makeHMLine()
    local ok, l = pcall(function()
        local ln = D.new("Line")
        ln.Color = CFG.ColHitmarker; ln.Thickness = 2; ln.Visible = false
        return ln
    end)
    return ok and l or nil
end

local function getHMLines()
    local n = #HM_POOL
    if n > 0 then local sl = HM_POOL[n]; HM_POOL[n] = nil; return sl end
    local lines = {}
    for i = 1, 4 do
        local l = makeHMLine()
        if l then lines[i] = l end
    end
    return lines
end

local function spawnHitmarker()
    if not Cam then return end
    local vp = Cam.ViewportSize
    local cx = vp.X * 0.5; local cy = vp.Y * 0.5; local s = CFG.HitmarkerSize
    local lines = getHMLines(); local gap = 3
    local offsets = {
        {Vector2.new(cx, cy-gap), Vector2.new(cx, cy-s)},
        {Vector2.new(cx, cy+gap), Vector2.new(cx, cy+s)},
        {Vector2.new(cx-gap, cy), Vector2.new(cx-s, cy)},
        {Vector2.new(cx+gap, cy), Vector2.new(cx+s, cy)},
    }
    for i, l in ipairs(lines) do
        if not l then continue end
        l.Color = CFG.ColHitmarker; l.From = offsets[i][1]; l.To = offsets[i][2]
        l.Transparency = 0; l.Visible = true
    end
    HM_LINES[#HM_LINES+1] = {lines=lines, expireAt=tick()+CFG.HitmarkerTime}
end

local function updateHitmarkers()
    local now = tick(); local i = 1
    while i <= #HM_LINES do
        local entry = HM_LINES[i]; local rem = entry.expireAt - now
        if rem <= 0 then
            for _, l in ipairs(entry.lines) do if l then l.Visible = false end end
            HM_POOL[#HM_POOL+1] = entry.lines
            local last = #HM_LINES
            HM_LINES[i] = HM_LINES[last]; HM_LINES[last] = nil
        else
            local alpha = math.clamp(rem / CFG.HitmarkerTime, 0, 1)
            for _, l in ipairs(entry.lines) do if l then l.Transparency = 1 - alpha end end
            i = i + 1
        end
    end
end

local HitSound = nil
local function ensureHitsound()
    if HitSound and HitSound.Parent then return end
    pcall(function()
        local s = Instance.new("Sound")
        s.SoundId = "rbxassetid://264486467"
        s.Volume = CFG.HitsoundVol; s.RollOffMaxDistance = 0
        s.Parent = LP.PlayerGui; HitSound = s
    end)
end

local function playHitsound()
    if not CFG.ShowHitsound then return end
    ensureHitsound()
    if HitSound then HitSound.Volume = CFG.HitsoundVol; pcall(function() HitSound:Play() end) end
end

local hitConn = nil
local function connectHitEvent()
    if hitConn then return end
    local remotes = RS:FindFirstChild("Events") or RS:FindFirstChild("Remotes") or RS
    for _, name in ipairs({"HitEvent","DamageEvent","Hit","OnHit","HitConfirm"}) do
        local ev = remotes:FindFirstChild(name)
        if ev and ev:IsA("RemoteEvent") then
            hitConn = ev.OnClientEvent:Connect(function()
                if CFG.ShowHitmarker then spawnHitmarker() end
                playHitsound()
            end)
            return
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- ══ Radar (v25.7) ══════════════════════════════════════════
-- ══════════════════════════════════════════════════════════
local RadObjs = {}; local Blips = {}; local BlipN = 0

local function getBlip()
    for i = 1, BlipN do
        if not Blips[i].used then Blips[i].used = true; return Blips[i].obj end
    end
    local dot
    if CIRCLE_OK then dot = D.new("Circle"); dot.Filled = true; dot.NumSides = 8
    else dot = D.new("Square"); dot.Filled = true end
    dot.Transparency = 0.75; dot.Visible = false
    BlipN = BlipN + 1; Blips[BlipN] = {obj=dot, used=true}; return dot
end

local function resetBlips()
    for i = 1, BlipN do
        Blips[i].obj.Visible = false
        Blips[i].used = false
    end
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
    RadObjs.ring2.Color = CFG.ColRadar; RadObjs.ring2.Position = center; RadObjs.ring2.Radius = r * 0.5
    if not RadObjs.cross1 then
        RadObjs.cross1 = D.new("Line"); RadObjs.cross1.Thickness = 1; RadObjs.cross1.Transparency = 0.5; RadObjs.cross1.Visible = true
        RadObjs.cross2 = D.new("Line"); RadObjs.cross2.Thickness = 1; RadObjs.cross2.Transparency = 0.5; RadObjs.cross2.Visible = true
    end
    local cs = 5
    RadObjs.cross1.Color = CFG.ColRadar
    RadObjs.cross1.From = center - Vector2.new(cs, 0); RadObjs.cross1.To = center + Vector2.new(cs, 0)
    RadObjs.cross2.Color = CFG.ColRadar
    RadObjs.cross2.From = center - Vector2.new(0, cs); RadObjs.cross2.To = center + Vector2.new(0, cs)
    if not RadObjs.north then
        RadObjs.north = D.new("Text"); RadObjs.north.Text = "N"; RadObjs.north.Color = CFG.ColRadar
        RadObjs.north.Size = 11; RadObjs.north.Center = true; RadObjs.north.Outline = true
        RadObjs.north.Transparency = 0; RadObjs.north.Visible = true; RadObjs.north.Font = FONT
    end
    RadObjs.north.Position = Vector2.new(center.X, center.Y - r + 11)
end

local function destroyRadarObjs()
    for k, v in pairs(RadObjs) do
        if v and v.Destroy then pcall(function() v:Destroy() end) end
        RadObjs[k] = nil
    end
end

local function drawRadar()
    if not CFG.RadarOn then destroyRadarObjs(); resetBlips(); return end
    if not Cam then return end
    local vp = Cam.ViewportSize; local r = CFG.RadarSize * 0.5
    local cx, cy
    if     CFG.RadarPos == "TopLeft"     then cx, cy = r+14, r+14
    elseif CFG.RadarPos == "BottomRight" then cx, cy = vp.X-r-14, vp.Y-r-14
    else                                      cx, cy = vp.X-r-14, r+14 end
    local center = Vector2.new(cx, cy)
    ensureRadarObjs(center, r); resetBlips()
    local hrp = getHRP(); if not hrp then return end
    local origin = hrp.Position; local scale = r / CFG.RadarRange
    local rangeSq = CFG.RadarRange * CFG.RadarRange

    local function plot(wpos, col, dotR, fade)
        local delta = wpos - origin
        local dsq = delta.X*delta.X + delta.Z*delta.Z
        if dsq > rangeSq then return end
        local dp = center + Vector2.new(delta.X * scale, -delta.Z * scale)
        local offV = dp - center
        local off = math.sqrt(offV.X*offV.X + offV.Y*offV.Y)
        if off > r then return end
        local edgeFade = fade and (1 - math.clamp(off/r, 0.6, 1)) / 0.4 or 1
        local dot = getBlip()
        dot.Color = col; dot.Transparency = math.clamp(0.6 + (1-edgeFade)*0.3, 0.6, 0.9)
        dot.Position = dp
        if CIRCLE_OK then dot.Radius = dotR or 3
        else dot.Size = Vector2.new((dotR or 3)*2, (dotR or 3)*2) end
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
            if data.hrp and data.hrp.Parent then
                plot(data.hrp.Position, CFG.ColNPC, 3, true)
            end
        end
    end
    if CFG.ShowContainers then
        for _, data in pairs(LootCache) do
            if data.ltype == "container" then plot(data.pos, data.col, 4, true) end
        end
    end
    if CFG.ShowExits then
        for _, data in pairs(LootCache) do
            if data.ltype == "exit" then plot(data.pos, CFG.ColExit, 5, false) end
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- ══ Lighting (v25.7) ═══════════════════════════════════════
-- ══════════════════════════════════════════════════════════
local origL = {
    Brightness = Lighting.Brightness, FogEnd = Lighting.FogEnd,
    FogStart   = Lighting.FogStart,   ClockTime = Lighting.ClockTime,
    Ambient    = Lighting.Ambient,
}

local function applyLighting()
    if CFG.Fullbright then
        Lighting.Brightness = 3; Lighting.ClockTime = 12
        Lighting.Ambient = Color3.fromRGB(180,180,180)
    elseif CFG.NightMode then
        Lighting.Brightness = 0; Lighting.ClockTime = 0
        Lighting.Ambient = Color3.fromRGB(15,15,30)
    else
        Lighting.Brightness = origL.Brightness; Lighting.ClockTime = origL.ClockTime
        Lighting.Ambient    = origL.Ambient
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
-- ══ Inventory Viewer (v25.7) ═══════════════════════════════
-- ══════════════════════════════════════════════════════════
local InvGui = nil
local function showInventory(player)
    if InvGui and InvGui.Parent then InvGui:Destroy(); InvGui = nil end
    if not player then return end
    local pf = RS:FindFirstChild("Players"); local pp = pf and pf:FindFirstChild(player.Name)
    local inv = pp and pp:FindFirstChild("Inventory")
    local sg = Instance.new("ScreenGui"); sg.Name = "OllieInvViewer"
    sg.ResetOnSpawn = false; sg.IgnoreGuiInset = true
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; sg.Parent = LP.PlayerGui
    local frame = Instance.new("Frame"); frame.Size = UDim2.new(0,320,0,440)
    frame.Position = UDim2.new(0.5,-160,0.5,-220)
    frame.BackgroundColor3 = Color3.fromRGB(14,14,20)
    frame.BorderSizePixel = 0; frame.Parent = sg
    local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0,8); corner.Parent = frame
    local stroke = Instance.new("UIStroke"); stroke.Color = Color3.fromRGB(60,60,80)
    stroke.Thickness = 1.5; stroke.Parent = frame
    local title = Instance.new("TextLabel"); title.Size = UDim2.new(1,0,0,40)
    title.Text = "  " .. player.Name
    title.TextColor3 = Color3.fromRGB(100,220,255)
    title.BackgroundColor3 = Color3.fromRGB(10,10,16)
    title.BorderSizePixel = 0; title.Font = Enum.Font.GothamBold
    title.TextSize = 15; title.TextXAlignment = Enum.TextXAlignment.Left; title.Parent = frame
    local titleCorner = Instance.new("UICorner"); titleCorner.CornerRadius = UDim.new(0,8); titleCorner.Parent = title
    local closeBtn = Instance.new("TextButton"); closeBtn.Size = UDim2.new(0,30,0,30)
    closeBtn.Position = UDim2.new(1,-35,0,5); closeBtn.Text = "✕"
    closeBtn.TextColor3 = Color3.fromRGB(255,80,80)
    closeBtn.BackgroundColor3 = Color3.fromRGB(30,10,10)
    closeBtn.BorderSizePixel = 0; closeBtn.Font = Enum.Font.GothamBold; closeBtn.TextSize = 16
    closeBtn.Parent = frame
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0,6)
    closeBtn.MouseButton1Click:Connect(function() sg:Destroy(); InvGui = nil end)
    local scroll = Instance.new("ScrollingFrame"); scroll.Size = UDim2.new(1,-12,1,-50)
    scroll.Position = UDim2.new(0,6,0,44); scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0; scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = Color3.fromRGB(80,80,120); scroll.Parent = frame
    local layout = Instance.new("UIListLayout"); layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0,3); layout.Parent = scroll
    local items = {}
    if inv then
        for _, item in ipairs(inv:GetChildren()) do
            items[#items+1] = {name=item.Name, price=price(item.Name)}
        end
        table.sort(items, function(a,b) return a.price > b.price end)
    end
    if #items == 0 then
        local empty = Instance.new("TextLabel"); empty.Size = UDim2.new(1,0,0,30)
        empty.Text = "Инвентарь пуст"; empty.TextColor3 = Color3.fromRGB(100,100,120)
        empty.BackgroundTransparency = 1; empty.Font = Enum.Font.Gotham
        empty.TextSize = 13; empty.Parent = scroll
    else
        for i, item in ipairs(items) do
            local row = Instance.new("Frame"); row.Size = UDim2.new(1,0,0,28)
            row.BackgroundColor3 = i%2==0
                and Color3.fromRGB(16,16,24)
                or  Color3.fromRGB(22,22,32)
            row.BorderSizePixel = 0; row.LayoutOrder = i; row.Parent = scroll
            Instance.new("UICorner", row).CornerRadius = UDim.new(0,4)
            local nm = Instance.new("TextLabel"); nm.Size = UDim2.new(0.65,0,1,0)
            nm.Text = "  " .. item.name; nm.TextColor3 = Color3.fromRGB(210,205,195)
            nm.BackgroundTransparency = 1; nm.Font = Enum.Font.Gotham; nm.TextSize = 12
            nm.TextXAlignment = Enum.TextXAlignment.Left; nm.Parent = row
            local pr = Instance.new("TextLabel"); pr.Size = UDim2.new(0.35,-6,1,0)
            pr.Position = UDim2.new(0.65,0,0,0)
            pr.Text = item.price > 0 and (tostring(item.price).." ₽") or "—"
            pr.TextColor3 = item.price > 0
                and Color3.fromRGB(255,210,60)
                or  Color3.fromRGB(90,90,100)
            pr.BackgroundTransparency = 1; pr.Font = Enum.Font.GothamBold; pr.TextSize = 12
            pr.TextXAlignment = Enum.TextXAlignment.Right; pr.Parent = row
        end
    end
    scroll.CanvasSize = UDim2.new(0,0,0,math.max(#items*31, 10))
    InvGui = sg
end

-- ══════════════════════════════════════════════════════════
-- ══ Aimbot (v25.7) ═════════════════════════════════════════
-- ══════════════════════════════════════════════════════════
local aimTarget    = nil
local aimLockUntil = 0
local fovObj       = nil
local prevTargetHP = nil
local aimScriptableActive = false

local function setAimScriptable(on)
    if not Cam then return end
    if on == aimScriptableActive then return end
    aimScriptableActive = on
    pcall(function()
        Cam.CameraType = on and Enum.CameraType.Scriptable or Enum.CameraType.Custom
    end)
end

local function updateFOV()
    if not (CFG.ShowFOVCircle and CFG.AimOn) then
        if fovObj then fovObj:Destroy(); fovObj = nil end; return
    end
    if not Cam then return end
    if not fovObj then
        fovObj = D.new("Circle"); fovObj.Filled = false; fovObj.NumSides = 64
        fovObj.Color = CFG.ColFOV; fovObj.Thickness = 1; fovObj.Transparency = 0.6
        fovObj.Visible = true
    end
    local vp = Cam.ViewportSize
    fovObj.Position = Vector2.new(vp.X * 0.5, vp.Y * 0.5); fovObj.Radius = CFG.AimFOV
end

local function getAimPart(char)
    return char:FindFirstChild(CFG.AimPart)
        or char:FindFirstChild("Head")
        or char:FindFirstChild("HumanoidRootPart")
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
    local vp = Cam.ViewportSize; local sc = Vector2.new(vp.X*.5, vp.Y*.5)
    local best, bd = nil, math.huge
    local function check(char, hum)
        if not hum or hum.Health <= 0 then return end
        local part = getAimPart(char); if not part then return end
        local sp, on = w2s(getPredictedPos(part)); if not on then return end
        local d = (sp - sc).Magnitude
        if d < CFG.AimFOV and d < bd then best, bd = part, d end
    end
    if CFG.AimPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p == LP then continue end
            local char = p.Character
            if char then check(char, char:FindFirstChildOfClass("Humanoid")) end
        end
    end
    if CFG.AimNPCs then
        for m, data in pairs(NPCCache) do check(m, data.hum) end
    end
    return best
end

local function updateAim()
    updateFOV()
    if not CFG.AimOn or not Cam then
        aimTarget = nil; prevTargetHP = nil
        setAimScriptable(false); return
    end
    local now = tick()
    local pressed = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    if pressed then
        setAimScriptable(true)
        if not aimTarget or not aimTarget.Parent then
            aimTarget = findTarget()
            aimLockUntil = aimTarget and (now + CFG.AimLockDuration) or 0
            prevTargetHP = nil
        end
        if aimTarget then
            local hum = aimTarget.Parent and aimTarget.Parent:FindFirstChildOfClass("Humanoid")
            if hum then
                local hp = hum.Health
                if prevTargetHP and hp < prevTargetHP then
                    if CFG.ShowHitmarker then spawnHitmarker() end
                    playHitsound()
                end
                prevTargetHP = hp
            end
            local targetPos = getPredictedPos(aimTarget)
            local dir = (targetPos - Cam.CFrame.Position).Unit
            local rawSpeed = CFG.AimSpeed / math.max(CFG.AimSmoothing * 0.1, 0.01)
            local t_ = smoothStep(rawSpeed)
            local nl = Cam.CFrame.LookVector:Lerp(dir, t_)
            pcall(function()
                Cam.CFrame = CFrame.lookAt(Cam.CFrame.Position, Cam.CFrame.Position + nl)
            end)
            aimLockUntil = now + CFG.AimLockDuration
        end
    else
        setAimScriptable(false)
        if now > aimLockUntil then aimTarget = nil; prevTargetHP = nil end
    end
end

-- ══════════════════════════════════════════════════════════
-- ══ Render loop ════════════════════════════════════════════
-- ══════════════════════════════════════════════════════════
local lastLoot   = 0; local LOOT_INT    = 0.5
local lastNPCUpd = 0; local NPC_UPD_INT = 0.8
local lastESP    = 0; local ESP_INT     = 1/30
local conn = nil

local function renderFrame()
    refreshCam(); if not Cam then return end
    local now = tick()

    pcall(updateAim)
    pcall(updateHitmarkers)

    if now - lastESP >= ESP_INT then
        lastESP = now

        if now - lastNPCUpd >= NPC_UPD_INT then
            lastNPCUpd = now
            pcall(refreshAIZones)
            pcall(updateNPCCache)
        end

        local ok, err = pcall(espRender)
        if not ok then warn("[ESP ERR]", tostring(err)) end

        if now - lastLoot >= LOOT_INT then
            lastLoot = now
            pcall(updateLootCache)
        end

        pcall(drawLootLayer)
        pcall(drawRadar)
    end
end

-- ══════════════════════════════════════════════════════════
-- ══ Start / Stop ═══════════════════════════════════════════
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

    for k in pairs(ESPData) do espClear(k) end
    for key in pairs(SkelLines) do skelClear(key) end

    local bpKeys = {}
    for char in pairs(BPCache) do bpKeys[#bpKeys+1] = char end
    for _, char in ipairs(bpKeys) do clearBPCache(char) end

    for obj in pairs(LootDraw) do killLootDraw(obj) end
    LootDraw = {}; LootCache = {}

    for _, c in ipairs(AttrConns) do pcall(function() c:Disconnect() end) end
    table.clear(AttrConns); table.clear(WatchedContainers); table.clear(WatchedCorpses)
    table.clear(OpenedContainers); table.clear(PlayerOpened)

    for _, conns in pairs(PromptConns) do
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    end
    PromptConns = {}

    for _, entry in ipairs(HM_LINES) do
        for _, l in ipairs(entry.lines) do if l then l.Visible = false end end
    end
    HM_LINES = {}; HM_POOL = {}

    destroyRadarObjs()
    for i = 1, BlipN do pcall(function() Blips[i].obj:Destroy() end) end
    Blips = {}; BlipN = 0

    if fovObj then fovObj:Destroy(); fovObj = nil end
    setAimScriptable(false)

    if InvGui and InvGui.Parent then InvGui:Destroy(); InvGui = nil end

    if origGrassOn ~= nil then
        local terrain = Workspace:FindFirstChildOfClass("Terrain")
        if terrain then terrain.Decoration = origGrassOn end
        origGrassOn = nil
    end

    table.clear(NPCCache)
    applyLighting()
    CFG.ESPEnabled = false
end

-- ══════════════════════════════════════════════════════════
-- ══ GUI — Rayfield (обновлённый) ═══════════════════════════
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
    Name            = "OLLIE HUB  v26",
    LoadingTitle    = "OLLIE HUB",
    LoadingSubtitle = "Project Delta  ·  v26  ·  olliE's bench",
    Theme           = "Default",
    ToggleUIKeybind = "K",
    ConfigurationSaving = {
        Enabled    = true,
        FolderName = "OllieHub",
        FileName   = "config_v26",
    },
    Discord  = {Enabled = false},
    KeySystem = false,
})

-- ════ Tab: ESP ════════════════════════════════════════════
local T1 = Win:CreateTab("ESP", "eye")

T1:CreateSection("Основное")
T1:CreateToggle({
    Name         = "Включить ESP",
    CurrentValue = false,
    Flag         = "ESPEnabled",
    Callback     = function(v)
        CFG.ESPEnabled = v
        if v then
            if not Running then StartHub() end
        else
            -- Только очищаем рисовалки, хаб не стопаем
            for k in pairs(ESPData) do espClear(k) end
        end
    end
})

T1:CreateSection("Игроки / NPC")
T1:CreateToggle({Name="Игроки",          CurrentValue=CFG.ShowPlayers,  Flag="ShowPlayers",
    Callback=function(v) CFG.ShowPlayers=v end})
T1:CreateToggle({Name="Враждебные NPC",  CurrentValue=CFG.ShowNPCs,     Flag="ShowNPCs",
    Callback=function(v) CFG.ShowNPCs=v end})
T1:CreateToggle({Name="Боксы",           CurrentValue=CFG.ShowBoxes,    Flag="ShowBoxes",
    Callback=function(v) CFG.ShowBoxes=v end})
T1:CreateToggle({Name="Никнейм",         CurrentValue=CFG.ShowName,     Flag="ShowName",
    Callback=function(v) CFG.ShowName=v end})
T1:CreateToggle({Name="Фон никнейма",    CurrentValue=CFG.NameBackground, Flag="NameBG",
    Callback=function(v) CFG.NameBackground=v end})
T1:CreateToggle({Name="Дистанция",       CurrentValue=CFG.ShowDistance, Flag="ShowDistance",
    Callback=function(v) CFG.ShowDistance=v end})
T1:CreateToggle({Name="HP бар",          CurrentValue=CFG.ShowHP,       Flag="ShowHP",
    Callback=function(v) CFG.ShowHP=v end})
T1:CreateToggle({Name="Линии",           CurrentValue=CFG.ShowLines,    Flag="ShowLines",
    Callback=function(v) CFG.ShowLines=v end})
T1:CreateToggle({Name="Скелет",          CurrentValue=CFG.ShowSkeleton, Flag="ShowSkeleton",
    Callback=function(v)
        CFG.ShowSkeleton = v
        if not v then for key in pairs(SkelLines) do skelClear(key) end end
    end})

T1:CreateSection("Дистанция / Масштаб")
T1:CreateToggle({Name="Динамический бокс (espv1)", CurrentValue=CFG.BoxScaling, Flag="BoxScaling",
    Callback=function(v) CFG.BoxScaling=v end})
T1:CreateSlider({Name="Базовая ширина бокса",  Range={20,100}, Increment=5,
    CurrentValue=CFG.BaseBoxWidth,  Flag="BaseBoxWidth",
    Callback=function(v) CFG.BaseBoxWidth=v end})
T1:CreateSlider({Name="Базовая высота бокса",  Range={30,150}, Increment=5,
    CurrentValue=CFG.BaseBoxHeight, Flag="BaseBoxHeight",
    Callback=function(v) CFG.BaseBoxHeight=v end})
T1:CreateSlider({Name="Дальность игроков", Range={100,8000}, Increment=100, Suffix=" st",
    CurrentValue=CFG.MaxDistPlayer, Flag="MaxDistPlayer",
    Callback=function(v) CFG.MaxDistPlayer=v end})
T1:CreateSlider({Name="Дальность NPC",     Range={100,8000}, Increment=100, Suffix=" st",
    CurrentValue=CFG.MaxDistNPC,    Flag="MaxDistNPC",
    Callback=function(v) CFG.MaxDistNPC=v end})
T1:CreateSlider({Name="Толщина бокса",     Range={1,5},   Increment=1,
    CurrentValue=CFG.BoxThick,      Flag="BoxThick",
    Callback=function(v) CFG.BoxThick=v end})
T1:CreateSlider({Name="Ширина HP",         Range={2,10},  Increment=1,
    CurrentValue=CFG.HPBarW,        Flag="HPBarW",
    Callback=function(v) CFG.HPBarW=v end})
T1:CreateSlider({Name="Размер текста",     Range={9,20},  Increment=1,
    CurrentValue=CFG.TextSize,      Flag="TextSize",
    Callback=function(v) CFG.TextSize=v end})
T1:CreateSlider({Name="Прозр. фона имени", Range={0,10},  Increment=1,
    CurrentValue=math.floor(CFG.NameBgTransparency*10), Flag="NameBgTrans",
    Callback=function(v) CFG.NameBgTransparency=v/10 end})
T1:CreateSlider({Name="Отступ фона имени", Range={0,10},  Increment=1,
    CurrentValue=CFG.NameBgPadding, Flag="NameBgPadding",
    Callback=function(v) CFG.NameBgPadding=v end})

T1:CreateSection("Цвета ESP")
T1:CreateColorPicker({Name="Цвет игроков", Color=CFG.ColPlayer, Flag="ColPlayer",
    Callback=function(c) CFG.ColPlayer=c end})
T1:CreateToggle({Name="RGB игроки",   CurrentValue=CFG.PlayerRGB, Flag="PlayerRGB",
    Callback=function(v) CFG.PlayerRGB=v end})
T1:CreateSlider({Name="RGB скорость (игроки)", Range={1,50}, Increment=1,
    CurrentValue=math.floor(CFG.PlayerRGBSpeed*10), Flag="PlayerRGBSpeed",
    Callback=function(v) CFG.PlayerRGBSpeed=v/10 end})
T1:CreateColorPicker({Name="Цвет NPC", Color=CFG.ColNPC, Flag="ColNPC",
    Callback=function(c) CFG.ColNPC=c end})
T1:CreateToggle({Name="RGB NPC",      CurrentValue=CFG.NPCRGB, Flag="NPCRGB",
    Callback=function(v) CFG.NPCRGB=v end})
T1:CreateSlider({Name="RGB скорость (NPC)", Range={1,50}, Increment=1,
    CurrentValue=math.floor(CFG.NPCRGBSpeed*10), Flag="NPCRGBSpeed",
    Callback=function(v) CFG.NPCRGBSpeed=v/10 end})

T1:CreateSection("Контейнеры / Лут")
T1:CreateToggle({Name="ESP контейнеров",   CurrentValue=CFG.ShowContainers, Flag="ShowContainers",
    Callback=function(v) CFG.ShowContainers=v end})
T1:CreateToggle({Name="Военные",    CurrentValue=CFG.ShowMilitary, Flag="ShowMilitary",
    Callback=function(v) CFG.ShowMilitary=v end})
T1:CreateToggle({Name="Мед / Еда",  CurrentValue=CFG.ShowMedical,  Flag="ShowMedical",
    Callback=function(v) CFG.ShowMedical=v end})
T1:CreateToggle({Name="Скрытые",    CurrentValue=CFG.ShowHidden,   Flag="ShowHidden",
    Callback=function(v) CFG.ShowHidden=v end})
T1:CreateToggle({Name="Прочие",     CurrentValue=CFG.ShowOther,    Flag="ShowOther",
    Callback=function(v) CFG.ShowOther=v end})
T1:CreateToggle({Name="Скрывать открытые", CurrentValue=CFG.RemoveWhenOpened, Flag="RemoveWhenOpened",
    Callback=function(v) CFG.RemoveWhenOpened=v end})
T1:CreateSlider({Name="Размер кружка",   Range={3,16},  Increment=1,
    CurrentValue=CFG.LootDotRadius, Flag="LootDotRadius",
    Callback=function(v) CFG.LootDotRadius=v end})
T1:CreateSlider({Name="Дальность лута",  Range={50,600}, Increment=25, Suffix=" st",
    CurrentValue=CFG.LootMaxDist,   Flag="LootMaxDist",
    Callback=function(v) CFG.LootMaxDist=v end})
T1:CreateSlider({Name="Макс. меток",     Range={10,120}, Increment=5,
    CurrentValue=CFG.MaxLootVisible,Flag="MaxLootVisible",
    Callback=function(v) CFG.MaxLootVisible=v end})

T1:CreateSection("Прочий лут")
T1:CreateToggle({Name="Трупы",   CurrentValue=CFG.ShowCorpses, Flag="ShowCorpses", Callback=function(v) CFG.ShowCorpses=v end})
T1:CreateToggle({Name="Дропы",   CurrentValue=CFG.ShowDrops,   Flag="ShowDrops",   Callback=function(v) CFG.ShowDrops=v   end})
T1:CreateToggle({Name="Выходы",  CurrentValue=CFG.ShowExits,   Flag="ShowExits",   Callback=function(v) CFG.ShowExits=v   end})
T1:CreateToggle({Name="Квесты",  CurrentValue=CFG.ShowQuests,  Flag="ShowQuests",  Callback=function(v) CFG.ShowQuests=v  end})

-- ════ Tab: Combat ════════════════════════════════════════
local T6 = Win:CreateTab("Combat", "sword")

T6:CreateSection("Hitmarker")
T6:CreateToggle({Name="Хитмаркер", CurrentValue=CFG.ShowHitmarker, Flag="ShowHitmarker",
    Callback=function(v) CFG.ShowHitmarker=v end})
T6:CreateToggle({Name="Хитсаунд",  CurrentValue=CFG.ShowHitsound,  Flag="ShowHitsound",
    Callback=function(v) CFG.ShowHitsound=v end})
T6:CreateSlider({Name="Размер",         Range={5,30},  Increment=1, CurrentValue=CFG.HitmarkerSize,
    Flag="HitmarkerSize", Callback=function(v) CFG.HitmarkerSize=v end})
T6:CreateSlider({Name="Время (×0.1 с)", Range={1,20},  Increment=1,
    CurrentValue=math.floor(CFG.HitmarkerTime*10), Flag="HitmarkerTime",
    Callback=function(v) CFG.HitmarkerTime=v/10 end})
T6:CreateSlider({Name="Громкость",      Range={0,10},  Increment=1,
    CurrentValue=math.floor(CFG.HitsoundVol*10), Flag="HitsoundVol",
    Callback=function(v) CFG.HitsoundVol=v/10 end})
T6:CreateColorPicker({Name="Цвет хитмаркера", Color=CFG.ColHitmarker, Flag="ColHitmarker",
    Callback=function(c) CFG.ColHitmarker=c end})

-- ════ Tab: Radar ══════════════════════════════════════════
local T2 = Win:CreateTab("Radar", "radar")

T2:CreateToggle({Name="Радар", CurrentValue=CFG.RadarOn, Flag="RadarOn",
    Callback=function(v) CFG.RadarOn=v; if not v then destroyRadarObjs(); resetBlips() end end})
T2:CreateSlider({Name="Размер",    Range={100,300}, Increment=10, CurrentValue=CFG.RadarSize,
    Flag="RadarSize",  Callback=function(v) CFG.RadarSize=v end})
T2:CreateSlider({Name="Дальность", Range={100,800}, Increment=25, Suffix=" st",
    CurrentValue=CFG.RadarRange, Flag="RadarRange",
    Callback=function(v) CFG.RadarRange=v end})
T2:CreateDropdown({Name="Позиция", Options={"TopRight","TopLeft","BottomRight"},
    CurrentOption={CFG.RadarPos}, Flag="RadarPos",
    Callback=function(v) CFG.RadarPos=dropVal(v) end})
T2:CreateColorPicker({Name="Цвет радара", Color=CFG.ColRadar, Flag="ColRadar",
    Callback=function(c) CFG.ColRadar=c end})

-- ════ Tab: Visual ═════════════════════════════════════════
local T3 = Win:CreateTab("Visual", "sun")

T3:CreateSection("Освещение")
T3:CreateToggle({Name="Fullbright", CurrentValue=CFG.Fullbright, Flag="Fullbright",
    Callback=function(v) CFG.Fullbright=v; if v then CFG.NightMode=false end; applyLighting() end})
T3:CreateToggle({Name="Night Mode", CurrentValue=CFG.NightMode,  Flag="NightMode",
    Callback=function(v) CFG.NightMode=v;  if v then CFG.Fullbright=false end; applyLighting() end})
T3:CreateToggle({Name="No Fog",     CurrentValue=CFG.NoFog,     Flag="NoFog",
    Callback=function(v) CFG.NoFog=v; applyLighting() end})
T3:CreateToggle({Name="No Grass",   CurrentValue=CFG.NoGrass,   Flag="NoGrass",
    Callback=function(v) CFG.NoGrass=v; applyNoGrass() end})

-- ════ Tab: Aimbot ═════════════════════════════════════════
local T4 = Win:CreateTab("Aimbot", "crosshair")

T4:CreateToggle({Name="Aimbot (ПКМ)", CurrentValue=CFG.AimOn, Flag="AimOn",
    Callback=function(v)
        CFG.AimOn = v
        if not v then
            if fovObj then fovObj:Destroy(); fovObj = nil end
            setAimScriptable(false)
        else updateFOV() end
    end})
T4:CreateToggle({Name="FOV окружность", CurrentValue=CFG.ShowFOVCircle, Flag="ShowFOVCircle",
    Callback=function(v)
        CFG.ShowFOVCircle = v
        if not v and fovObj then fovObj:Destroy(); fovObj = nil end
        updateFOV()
    end})
T4:CreateToggle({Name="Игроки",     CurrentValue=CFG.AimPlayers,    Flag="AimPlayers",
    Callback=function(v) CFG.AimPlayers=v end})
T4:CreateToggle({Name="NPC",        CurrentValue=CFG.AimNPCs,       Flag="AimNPCs",
    Callback=function(v) CFG.AimNPCs=v end})
T4:CreateToggle({Name="Упреждение", CurrentValue=CFG.AimPrediction, Flag="AimPrediction",
    Callback=function(v) CFG.AimPrediction=v end})
T4:CreateSlider({Name="Скорость",  Range={1,20}, Increment=1,
    CurrentValue=math.max(1, math.floor(CFG.AimSpeed*20)), Flag="AimSpeed",
    Callback=function(v) CFG.AimSpeed=v/20 end})
T4:CreateSlider({Name="Плавность", Range={1,20}, Increment=1, CurrentValue=CFG.AimSmoothing,
    Flag="AimSmoothing", Callback=function(v) CFG.AimSmoothing=v end})
T4:CreateSlider({Name="FOV",       Range={30,400}, Increment=5, CurrentValue=CFG.AimFOV,
    Flag="AimFOV", Callback=function(v) CFG.AimFOV=v; updateFOV() end})
T4:CreateSlider({Name="Lock (×0.1 с)", Range={1,30}, Increment=1,
    CurrentValue=math.floor(CFG.AimLockDuration*10), Flag="AimLockDuration",
    Callback=function(v) CFG.AimLockDuration=v/10 end})
T4:CreateDropdown({Name="Часть тела",
    Options={"Head","UpperTorso","Torso","HumanoidRootPart"},
    CurrentOption={CFG.AimPart}, Flag="AimPart",
    Callback=function(v) CFG.AimPart=dropVal(v); aimTarget=nil end})
T4:CreateColorPicker({Name="Цвет FOV", Color=CFG.ColFOV, Flag="ColFOV",
    Callback=function(c) CFG.ColFOV=c; if fovObj then fovObj.Color=c end end})

-- ════ Tab: Main ═══════════════════════════════════════════
local T5 = Win:CreateTab("Main", "home")

T5:CreateSection("Управление")
T5:CreateButton({Name="▶  Запустить", Callback=function() StartHub() end})
T5:CreateButton({Name="■  Остановить", Callback=function()
    StopHub()
    RF:Notify({Title="Остановлено", Content="ESP и хаб выключены.", Duration=3})
end})
T5:CreateButton({Name="⟳  Обновить данные",    Callback=function() buildPriceMap(); buildWeaponSet() end})
T5:CreateButton({Name="⟳  Сбросить NPC кэш",   Callback=function() table.clear(NPCCache) end})
T5:CreateButton({Name="⟳  Сбросить BP кэш",    Callback=function()
    local keys = {}
    for char in pairs(BPCache) do keys[#keys+1] = char end
    for _, char in ipairs(keys) do clearBPCache(char) end
end})
T5:CreateButton({Name="⟳  Пересканировать AI-зоны", Callback=function() refreshAIZones() end})

T5:CreateSection("Инвентарь игрока")

local selectedInvPlayer = nil
local invDropdown = nil

local function buildInvOptions()
    local opts = {"— выбрать —"}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then opts[#opts+1] = p.Name end
    end
    return opts
end

invDropdown = T5:CreateDropdown({
    Name = "Игрок",
    Options = buildInvOptions(),
    CurrentOption = {"— выбрать —"},
    Flag = "InvPlayer",
    Callback = function(v)
        local name = dropVal(v)
        selectedInvPlayer = name ~= "— выбрать —" and Players:FindFirstChild(name) or nil
    end
})

T5:CreateButton({Name="⟳  Обновить список", Callback=function()
    if invDropdown and invDropdown.Refresh then
        pcall(function() invDropdown:Refresh(buildInvOptions(), {"— выбрать —"}) end)
    end
    selectedInvPlayer = nil
end})

T5:CreateButton({Name="🎒  Показать инвентарь", Callback=function()
    showInventory(selectedInvPlayer)
end})

T5:CreateSection("Информация")
T5:CreateLabel("OLLIE HUB v26  —  Project Delta")
T5:CreateLabel("ESP: espv1 (приоритет)  |  Хаб: v25.7")
T5:CreateLabel("Игроки — зелёный  |  NPC враги — оранжевый")
T5:CreateLabel("FRIENDLY-фильтр: Anna/Robert/Tarmo/Boss/...")
T5:CreateLabel("HOSTILE: Whisper/Dozer/Scav/Bandit/Anton...")
T5:CreateLabel("RGB, name BG, box scaling — из espv1")
T5:CreateLabel("Скелет авто R6/R15  |  Toggle UI: K")
T5:CreateLabel("Aimbot: удержи ПКМ  |  Лут не тронут ✓")

-- ══════════════════════════════════════════════════════════
-- Start
-- ══════════════════════════════════════════════════════════
StartHub()

RF:Notify({
    Title   = "OLLIE HUB v26",
    Content = "Project Delta — ESP espv1 + Hub v25.7",
    Duration = 5,
})
