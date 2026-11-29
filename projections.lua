-- ═══════════════════════════════════════════════════════════════════════════
-- PROJECT DELTA — SUITE v1.0  (olliE's bench · 2026-11-29)
-- Platform : Android / Delta Executor
-- Modules  : Aim · ESP (Players + Bots) · Loot ESP · Crosshair · Fullbright
-- ─────────────────────────────────────────────────────────────────────────
-- AIM v6 improvements:
--   · Targets players AND hostile NPCs (Humanoid, no-player check)
--   · Gaussian jitter · Adaptive smooth · Predictive lead
--   · MaxAnglePerFrame · MaxAcquisitionAngle · Fire pause (Touch/M1)
--   · Humanoid.Died instant drop · dt-normalised lerp · W2S GC
-- UAC POSTURE:
--   ✓ No WalkSpeed / JumpPower edits
--   ✓ No A1/A2/A3 attribute reads
--   ✓ No silent-aim / camera teleport
-- ═══════════════════════════════════════════════════════════════════════════

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

-- ── Services ────────────────────────────────────────────────────────────────
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local RS         = game:GetService("ReplicatedStorage")
local UIS        = game:GetService("UserInputService")
local LP         = Players.LocalPlayer

-- ── Rayfield (один экземпляр на весь сьют) ──────────────────────────────────
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

-- ── Drawing availability ─────────────────────────────────────────────────────
local D = Drawing
if not D then warn("[Suite] Drawing API unavailable"); return end
local CIRCLE_OK = pcall(function() local c = D.new("Circle"); c.Filled=true; c:Destroy() end)

local FONT = 2
pcall(function()
    if Drawing.Fonts.Plex      then FONT = Drawing.Fonts.Plex
    elseif Drawing.Fonts.UI    then FONT = Drawing.Fonts.UI end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- ██████████████████████  NPC TABLES (shared between AIM and ESP)  ████████
-- ═══════════════════════════════════════════════════════════════════════════

local FRIENDLY_SET = {}
local HOSTILE_SET  = {}
do
    local friendly = {
        "anna","robert","george","tarmo","seryozha","sophia",
        "mihkel","jake","blaze","broker","nurse","boss","designer",
        "uno peacekeeper","uno peacekeepers","peacekeeper","peacekeepers",
        "wastelander","trader","merchant","vendor","shopkeeper",
        "bartender","medic npc","quest",
    }
    local hostile = {
        "whisper","dozer","anton","death","mi-24v","scav king","btr-80",
        "griff","grif",
        "highway rat","highway bandit","highway raider","highway marauder",
        "highway sniper","highway guard",
        "wasteland rat","wasteland bandit","wasteland raider",
        "wasteland marauder","wasteland scav",
        "sniper bandit","marksman bandit","sniper","marksman",
        "anton guard","anton's guard",
        "occupant survey team member","occupant survey team",
        "occupant soldier","occupant sniper","occupant elite",
        "occupant guard","occupant officer",
        "uno soldier","uno sniper","uno guard","uno operative",
        "scav","scav soldier","elite scav","alpha scav",
        "scav raider","scav guard","scav boss",
        "raider","bandit","marauder","enforcer","grunt",
        "thug","outlaw","looter","pillager","aggressor",
    }
    for _, v in ipairs(friendly) do FRIENDLY_SET[v] = true end
    for _, v in ipairs(hostile)  do HOSTILE_SET[v]  = true end
end

-- Возвращает true если obj — враждебный NPC (не игрок)
local function isHostileNPC(character)
    if not character then return false end
    if not character:FindFirstChildOfClass("Humanoid") then return false end
    if Players:GetPlayerFromCharacter(character) then return false end
    local lname = character.Name:lower()
    if FRIENDLY_SET[lname] then return false end
    if HOSTILE_SET[lname]  then return true  end
    for k in pairs(FRIENDLY_SET) do
        if lname:find(k, 1, true) then return false end
    end
    for k in pairs(HOSTILE_SET) do
        if lname:find(k, 1, true) then return true  end
    end
    return true  -- неизвестный = враг
end

-- ═══════════════════════════════════════════════════════════════════════════
-- ████████████████████████████  AIM CONFIG  ██████████████████████████████
-- ═══════════════════════════════════════════════════════════════════════════

local AIM = {
    Enabled               = false,
    -- движение
    SmoothBase            = 0.16,
    SmoothJitter          = 0.04,
    EaseInfluence         = 0.70,
    -- адаптивный smooth
    AdaptiveSmooth        = true,
    AdaptiveMin           = 0.55,
    -- ограничения
    FOV                   = 90,
    MaxDistance           = 280,
    TargetPart            = "UpperTorso",
    MaxAcquisitionAngle   = 60,
    MaxAnglePerFrame      = 4.5,
    -- приоритет целей
    AimPlayers            = true,
    AimBots               = true,
    -- lead
    LeadEnabled           = true,
    LeadFactor            = 0.10,
    -- фильтры
    TeamCheck             = true,
    WallCheck             = true,
    WallCheckRate         = 0.22,
    -- throttle
    ScanRate              = 0.08,
    -- W2S кэш
    W2SCacheLife          = 0.12,
    W2SCacheGC            = 2.00,
    -- реакция
    ReactionDelayMin      = 0.09,
    ReactionDelayMax      = 0.18,
    MicroCorrectionChance = 0.25,
    -- fire pause (мобиль: Touch; ПК: MouseButton1)
    FirePauseEnabled      = true,
    FirePauseMin          = 0.05,
    FirePauseMax          = 0.10,
    -- клавиша
    HoldKey               = Enum.KeyCode.E,
    ShowFOV               = true,
    -- internal
    _target        = nil,
    _currentSmooth = 0.16,
    _reactionUntil = 0,
    _microActive   = false,
    _microUntil    = 0,
    _lastWallPart  = nil,
    _lastWallTime  = 0,
    _wallOk        = true,
    _lastScan      = 0,
    _scanResult    = nil,
    _w2sCache      = {},
    _lastGC        = 0,
    _easeT         = 0,
    _firePauseUntil= 0,
    _diedConn      = nil,
    _prevPos       = nil,
    _prevPosTime   = 0,
    _velocity      = Vector3.new(),
}

-- ── AIM math helpers ────────────────────────────────────────────────────────

local function rnd(a, b) return a + math.random() * (b - a) end

local function gaussRnd(a, b)
    local s = 0
    for _ = 1, 4 do s = s + math.random() end
    local t    = (s - 2) / 2
    local mid  = (a + b) / 2
    local half = (b - a) / 2
    return math.clamp(mid + t * half, a, b)
end

local function easeInOut(t)
    t = math.clamp(t, 0, 1)
    return t < 0.5 and (4*t*t*t) or (1 - (-2*t+2)^3 / 2)
end

local function angleBetween(cfA, posB)
    local dot = math.clamp(cfA.LookVector:Dot((posB - cfA.Position).Unit), -1, 1)
    return math.deg(math.acos(dot))
end

-- ── W2S cache ───────────────────────────────────────────────────────────────

local function aimGetW2S(part)
    local now = tick()
    local c   = AIM._w2sCache[part]
    if c and (now - c.t) < AIM.W2SCacheLife then return c.screen, c.on end
    local cam = Workspace.CurrentCamera
    if not cam then return Vector2.new(), false end
    local sp     = cam:WorldToViewportPoint(part.Position)
    local screen = Vector2.new(sp.X, sp.Y)
    local on     = sp.Z > 0
    AIM._w2sCache[part] = { screen=screen, on=on, t=now }
    return screen, on
end

local function aimGCCache()
    local now  = tick()
    local life = AIM.W2SCacheLife * 4
    for part, c in pairs(AIM._w2sCache) do
        if (now - c.t) > life then AIM._w2sCache[part] = nil end
    end
end

-- ── Aim target lifecycle ─────────────────────────────────────────────────────

local function aimClearTarget()
    AIM._target      = nil
    AIM._scanResult  = nil
    AIM._easeT       = 0
    AIM._microActive = false
    AIM._prevPos     = nil
    AIM._velocity    = Vector3.new()
    if AIM._diedConn then AIM._diedConn:Disconnect(); AIM._diedConn = nil end
end

local function aimHookDied(part)
    if AIM._diedConn then AIM._diedConn:Disconnect() end
    local char = part.Parent
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    AIM._diedConn = hum.Died:Connect(aimClearTarget)
end

-- ── Scan (players + bots unified) ───────────────────────────────────────────

local function aimScan()
    local cam = Workspace.CurrentCamera
    if not cam then return nil end
    local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil end

    local cx, cy   = cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2
    local center   = Vector2.new(cx, cy)
    local best, bestDist = nil, AIM.FOV

    -- ── Candidates: collect parts from players + hostile NPCs ──
    local candidates = {}

    if AIM.AimPlayers then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr == LP then continue end
            if AIM.TeamCheck and plr.Team == LP.Team then continue end
            local char = plr.Character
            if not char then continue end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then continue end
            local part = char:FindFirstChild(AIM.TargetPart)
            if part then candidates[#candidates+1] = part end
        end
    end

    if AIM.AimBots then
        -- Scan Workspace для NPC (AI zones + общий обход)
        local function tryChar(obj)
            if not obj:IsA("Model") then return end
            if Players:GetPlayerFromCharacter(obj) then return end
            if not isHostileNPC(obj) then return end
            local hum = obj:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then return end
            local part = obj:FindFirstChild(AIM.TargetPart)
                      or obj:FindFirstChild("UpperTorso")
                      or obj:FindFirstChild("HumanoidRootPart")
            if part then candidates[#candidates+1] = part end
        end
        for _, obj in ipairs(Workspace:GetDescendants()) do
            tryChar(obj)
        end
    end

    -- ── Pick closest in FOV ──
    for _, part in ipairs(candidates) do
        local partPos = part.Position
        if (partPos - myRoot.Position).Magnitude > AIM.MaxDistance then continue end
        if angleBetween(cam.CFrame, partPos) > AIM.MaxAcquisitionAngle then continue end
        local screen, on = aimGetW2S(part)
        if not on then continue end
        local dist = (center - screen).Magnitude
        if dist < bestDist then bestDist = dist; best = part end
    end
    return best
end

-- ── Wall check ───────────────────────────────────────────────────────────────

local function aimVisible(part)
    if not AIM.WallCheck then return true end
    local now = tick()
    if part == AIM._lastWallPart and (now - AIM._lastWallTime) < AIM.WallCheckRate then
        return AIM._wallOk
    end
    local cam = Workspace.CurrentCamera
    if not cam then return false end
    local excl = { LP.Character }
    local tc   = part.Parent
    if tc and tc:IsA("Model") then table.insert(excl, tc) end
    local params = RaycastParams.new()
    params.FilterType                 = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = excl
    local hit = Workspace:Raycast(cam.CFrame.Position, part.Position - cam.CFrame.Position, params)
    local ok  = (hit == nil)
    AIM._lastWallPart = part; AIM._lastWallTime = now; AIM._wallOk = ok
    return ok
end

-- ── Fire pause hook ──────────────────────────────────────────────────────────
UIS.InputBegan:Connect(function(input, gpe)
    if gpe or not AIM.FirePauseEnabled then return end
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        AIM._firePauseUntil = tick() + rnd(AIM.FirePauseMin, AIM.FirePauseMax)
    end
end)

-- ── FOV circle (aim) ─────────────────────────────────────────────────────────
local aimFovCircle     = D.new("Circle")
aimFovCircle.Thickness = 1
aimFovCircle.Color     = Color3.fromRGB(0, 220, 90)
aimFovCircle.Filled    = false
aimFovCircle.NumSides  = 36
aimFovCircle.Visible   = false

-- ═══════════════════════════════════════════════════════════════════════════
-- ████████████████████████████  ESP CONFIG  ██████████████████████████████
-- ═══════════════════════════════════════════════════════════════════════════

local ESP = {
    Enabled        = false,
    ShowPlayers    = true,
    ShowNPCs       = true,
    ShowBox        = true,
    ShowLine       = true,
    ShowName       = true,
    ShowDistance   = true,
    ShowHealth     = true,
    ShowHeadDot    = true,
    ShowSnapLine   = true,
    ShowFOVCircle  = true,
    FOVRadius      = 120,
    MaxDistance    = 5000,
    BoxScaling     = true,
    BaseBoxWidth   = 40,
    BaseBoxHeight  = 70,
    WarnDistance   = 50,
    WarnColor      = Color3.fromRGB(255, 0, 0),
    NameBackground = true,
    NameBgColor    = Color3.fromRGB(0, 0, 0),
    NameBgTrans    = 0.5,
    NameBgPadding  = 3,
    PlayerColor    = Color3.fromRGB(0, 255, 127),
    PlayerRGB      = false,
    PlayerRGBSpeed = 1,
    NPCColor       = Color3.fromRGB(255, 165, 0),
    NPCRGB         = false,
    NPCRGBSpeed    = 1,
}

-- ── ESP state ───────────────────────────────────────────────────────────────
local ESPDrawings     = {}
local AIZonesCache    = {}
local espPlayerHue    = 0
local espNPCHue       = 0
local espRenderConn   = nil
local espZoneTimer    = 0
local ESP_ZONE_REFRESH= 10
local espPendingRefresh = false

local RAYFIELD_ANIM   = 0.35
local espMuted        = false

local espFovCircle = D.new("Circle")
espFovCircle.Thickness = 1; espFovCircle.Filled = false
espFovCircle.Color  = Color3.fromRGB(255, 255, 255)
espFovCircle.Radius = ESP.FOVRadius; espFovCircle.Visible = false

local espSnapLine = D.new("Line")
espSnapLine.Thickness = 1
espSnapLine.Color     = Color3.fromRGB(255, 50, 50)
espSnapLine.Visible   = false

local function espNewDraw(class, props)
    local obj = D.new(class)
    for k, v in pairs(props) do obj[k] = v end
    return obj
end

local function getHealthColor(ratio)
    ratio = math.clamp(ratio, 0, 1)
    if ratio > 0.5 then return Color3.new(1-(ratio-0.5)*2, 1, 0)
    else return Color3.new(1, ratio*2, 0) end
end

local function espMuteAll(mute)
    espMuted = mute
    if mute then
        for _, entry in pairs(ESPDrawings) do
            for i = 1, #entry.drawList do entry.drawList[i].Visible = false end
        end
        espFovCircle.Visible = false; espSnapLine.Visible = false
    end
end

local function refreshAIZones()
    AIZonesCache = {}
    for _, obj in pairs(Workspace:GetChildren()) do
        local n = obj.Name:lower()
        if n:find("aizone") or n:find("ai_zone") or n:find("npc") then
            AIZonesCache[obj] = true
        end
    end
end

local function espResolveDisplayName(character, isPlayer)
    if isPlayer then
        local plr = Players:GetPlayerFromCharacter(character)
        return plr and plr.DisplayName or character.Name
    end
    local billboard = character:FindFirstChildOfClass("BillboardGui")
    if billboard then
        for _, v in pairs(billboard:GetDescendants()) do
            if v:IsA("TextLabel") and #v.Text > 0 and v.Text ~= " " then return v.Text end
        end
    end
    return character.Name
end

local function createESPFor(character, isPlayer)
    if not character then return end
    if not character:FindFirstChild("HumanoidRootPart") then return end
    if isPlayer and Players:GetPlayerFromCharacter(character) == LP then return end
    if ESPDrawings[character] then return end

    local base = isPlayer and ESP.PlayerColor or ESP.NPCColor
    local Box      = espNewDraw("Square",{Thickness=1,Filled=false,Color=base,Visible=false})
    local Line     = espNewDraw("Line",  {Thickness=1,            Color=base,Visible=false})
    local NameBg   = espNewDraw("Square",{Thickness=0,Filled=true,Color=ESP.NameBgColor,Transparency=ESP.NameBgTrans,Visible=false})
    local NameText = espNewDraw("Text",  {Size=14,Center=true,Outline=true,Color=base,Visible=false})
    local DistText = espNewDraw("Text",  {Size=12,Center=true,Outline=true,Color=base,Visible=false})
    local HealthBg = espNewDraw("Square",{Thickness=1,Filled=true,Color=Color3.fromRGB(20,20,20),Visible=false})
    local HealthBar= espNewDraw("Square",{Thickness=0,Filled=true,Color=Color3.fromRGB(0,255,0), Visible=false})
    local HeadDot  = espNewDraw("Circle",{Thickness=1,Filled=true,Color=base,Radius=4,Visible=false})

    ESPDrawings[character] = {
        IsPlayer    = isPlayer,
        LastTW      = 0, LastTH = 0,
        DisplayName = espResolveDisplayName(character, isPlayer),
        Box=Box, Line=Line, NameBg=NameBg, NameText=NameText,
        DistText=DistText, HealthBg=HealthBg, HealthBar=HealthBar, HeadDot=HeadDot,
        drawList = {Box,Line,NameBg,NameText,DistText,HealthBg,HealthBar,HeadDot},
    }
end

local function removeESPFor(character)
    local entry = ESPDrawings[character]
    if not entry then return end
    for i = 1, #entry.drawList do pcall(function() entry.drawList[i]:Remove() end) end
    ESPDrawings[character] = nil
end

local function clearAllESP()
    local chars = {}
    for char in pairs(ESPDrawings) do chars[#chars+1] = char end
    for _, char in ipairs(chars) do removeESPFor(char) end
    espFovCircle.Visible = false; espSnapLine.Visible = false
end

local function updateESP(dt)
    if not ESP.Enabled or espMuted then return end
    espZoneTimer = espZoneTimer + dt
    if espZoneTimer >= ESP_ZONE_REFRESH then espZoneTimer=0; refreshAIZones() end
    local myChar = LP.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end
    local camera = Workspace.CurrentCamera
    if not camera then return end
    local vpX = camera.ViewportSize.X; local vpY = camera.ViewportSize.Y
    local vpCX = vpX/2; local vpCY = vpY/2

    if ESP.PlayerRGB then espPlayerHue=(espPlayerHue+ESP.PlayerRGBSpeed*0.01)%1 end
    if ESP.NPCRGB    then espNPCHue  =(espNPCHue  +ESP.NPCRGBSpeed    *0.01)%1 end
    local playerColor = ESP.PlayerRGB and Color3.fromHSV(espPlayerHue,1,1) or ESP.PlayerColor
    local npcColor    = ESP.NPCRGB    and Color3.fromHSV(espNPCHue,   1,1) or ESP.NPCColor
    local pad = ESP.NameBgPadding; local gap = 4
    local myPos = myRoot.Position

    espFovCircle.Visible = ESP.ShowFOVCircle
    if ESP.ShowFOVCircle then
        espFovCircle.Position = Vector2.new(vpCX, vpCY)
        espFovCircle.Radius   = ESP.FOVRadius
    end

    local snapDist = math.huge; local snapTo = nil

    for character, entry in pairs(ESPDrawings) do
        local root = character:FindFirstChild("HumanoidRootPart")
        local hum  = character:FindFirstChildOfClass("Humanoid")
        local head = character:FindFirstChild("Head")
        local dl   = entry.drawList
        if not root or not hum or hum.Health <= 0 then
            for i=1,#dl do dl[i].Visible=false end; continue
        end
        local dist3d = (root.Position - myPos).Magnitude
        if dist3d > ESP.MaxDistance then
            for i=1,#dl do dl[i].Visible=false end; continue
        end
        local topWorld = (head and head.Position or root.Position) + Vector3.new(0,0.6,0)
        local botWorld = root.Position - Vector3.new(0,2.9,0)
        local topV3  = camera:WorldToViewportPoint(topWorld)
        local botV3  = camera:WorldToViewportPoint(botWorld)
        local headV3 = camera:WorldToViewportPoint(head and head.Position or topWorld)
        if topV3.Z<=0 or botV3.Z<=0 then
            for i=1,#dl do dl[i].Visible=false end; continue
        end
        local height  = math.abs(topV3.Y - botV3.Y)
        local width   = height * 0.5
        local topY    = math.min(topV3.Y, botV3.Y)
        local centerX = (topV3.X + botV3.X) / 2
        if not ESP.BoxScaling then
            height=ESP.BaseBoxHeight; width=ESP.BaseBoxWidth; topY=topV3.Y-height/2
        end
        if height < 12 then
            local sc=12/math.max(height,0.001); height=height*sc; width=width*sc; topY=topV3.Y-height/2
        end
        local curColor = (dist3d<=ESP.WarnDistance) and ESP.WarnColor
                         or (entry.IsPlayer and playerColor or npcColor)
        -- BOX
        entry.Box.Visible=ESP.ShowBox
        if ESP.ShowBox then
            entry.Box.Size=Vector2.new(width,height)
            entry.Box.Position=Vector2.new(centerX-width/2,topY)
            entry.Box.Color=curColor
        end
        -- LINE
        entry.Line.Visible=ESP.ShowLine
        if ESP.ShowLine then
            entry.Line.From=Vector2.new(vpCX,vpY)
            entry.Line.To=Vector2.new(centerX,topY+height)
            entry.Line.Color=curColor
        end
        -- HEAD DOT
        entry.HeadDot.Visible=ESP.ShowHeadDot
        if ESP.ShowHeadDot then
            entry.HeadDot.Position=Vector2.new(headV3.X,headV3.Y)
            entry.HeadDot.Color=curColor
            entry.HeadDot.Radius=math.clamp(width*0.18,2,6)
        end
        -- NAME
        local nt=entry.NameText; nt.Size=14; nt.Text=entry.DisplayName; nt.Color=curColor
        local tb=nt.TextBounds
        if tb and tb.X>0 and tb.Y>0 then entry.LastTW=tb.X; entry.LastTH=tb.Y
        elseif entry.LastTW==0 then entry.LastTW=#entry.DisplayName*8.4; entry.LastTH=14 end
        local bgW=entry.LastTW+pad*2; local bgH=entry.LastTH+pad*2
        local plateTopY=topY-gap-bgH
        entry.NameBg.Visible=ESP.ShowName and ESP.NameBackground
        if entry.NameBg.Visible then
            entry.NameBg.Size=Vector2.new(bgW,bgH)
            entry.NameBg.Position=Vector2.new(centerX-bgW/2,plateTopY)
            entry.NameBg.Color=ESP.NameBgColor; entry.NameBg.Transparency=ESP.NameBgTrans
        end
        nt.Visible=ESP.ShowName
        if ESP.ShowName then
            nt.Position=Vector2.new(centerX,plateTopY+bgH/2-entry.LastTH/2+entry.LastTH*0.1)
        end
        -- DISTANCE
        entry.DistText.Visible=ESP.ShowDistance
        if ESP.ShowDistance then
            entry.DistText.Text=string.format("[%d st]",math.floor(dist3d))
            entry.DistText.Position=Vector2.new(centerX,topY+height+gap)
            entry.DistText.Color=curColor
        end
        -- HEALTH
        entry.HealthBg.Visible=ESP.ShowHealth; entry.HealthBar.Visible=ESP.ShowHealth
        if ESP.ShowHealth then
            local ratio=hum.MaxHealth>0 and hum.Health/hum.MaxHealth or 0
            local barX=centerX-width/2-6
            entry.HealthBg.Size=Vector2.new(5,height+2)
            entry.HealthBg.Position=Vector2.new(barX-1,topY-1)
            entry.HealthBar.Size=Vector2.new(3,height*ratio)
            entry.HealthBar.Position=Vector2.new(barX,topY+height*(1-ratio))
            entry.HealthBar.Color=getHealthColor(ratio)
        end
        -- SNAP
        if ESP.ShowSnapLine then
            local sx=centerX-vpCX; local sy=(topY+height/2)-vpCY
            if math.sqrt(sx*sx+sy*sy)<ESP.FOVRadius and dist3d<snapDist then
                snapDist=dist3d; snapTo=Vector2.new(centerX,topY+height/2)
            end
        end
    end
    espSnapLine.Visible=ESP.ShowSnapLine and snapTo~=nil
    if espSnapLine.Visible then espSnapLine.From=Vector2.new(vpCX,vpCY); espSnapLine.To=snapTo end
end

local function espScanNPCs()
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and not ESPDrawings[obj] and isHostileNPC(obj) then
            pcall(createESPFor, obj, false)
        end
    end
end

local function espRemoveByFilter(filterFn)
    local toRemove={}
    for char,entry in pairs(ESPDrawings) do if filterFn(entry) then toRemove[#toRemove+1]=char end end
    for _,char in ipairs(toRemove) do removeESPFor(char) end
end

local function espRefreshTargets()
    refreshAIZones()
    if ESP.ShowPlayers then
        for _, plr in pairs(Players:GetPlayers()) do
            if plr~=LP and plr.Character then pcall(createESPFor,plr.Character,true) end
        end
    else espRemoveByFilter(function(e) return e.IsPlayer end) end
    if ESP.ShowNPCs then espScanNPCs()
    else espRemoveByFilter(function(e) return not e.IsPlayer end) end
end

local function espSetupPlayer(plr)
    if plr==LP then return end
    plr.CharacterAdded:Connect(function(char)
        task.wait(0.5)
        if ESP.Enabled and ESP.ShowPlayers then pcall(createESPFor,char,true) end
    end)
    if plr.Character then pcall(createESPFor,plr.Character,true) end
end

Players.PlayerAdded:Connect(espSetupPlayer)
Players.PlayerRemoving:Connect(function(plr)
    if plr.Character then removeESPFor(plr.Character) end
end)
for _, plr in pairs(Players:GetPlayers()) do espSetupPlayer(plr) end

Workspace.DescendantAdded:Connect(function(obj)
    if not ESP.Enabled or not ESP.ShowNPCs then return end
    if obj:IsA("Model") and not ESPDrawings[obj] and isHostileNPC(obj) then
        if not espPendingRefresh then
            espPendingRefresh=true
            task.delay(0.3,function()
                espPendingRefresh=false
                if ESP.Enabled and ESP.ShowNPCs then pcall(createESPFor,obj,false) end
            end)
        end
    end
end)
Workspace.DescendantRemoving:Connect(function(obj)
    if obj:IsA("Model") and ESPDrawings[obj] then removeESPFor(obj) end
end)

local function espConnectRender()
    if espRenderConn then espRenderConn:Disconnect() end
    espRenderConn = RunService.RenderStepped:Connect(function(dt)
        if ESP.Enabled then pcall(updateESP,dt) end
    end)
end
espConnectRender()

LP.OnTeleport:Connect(function()
    pcall(clearAllESP); task.wait(3); espConnectRender()
    if ESP.Enabled then pcall(espRefreshTargets) end
end)

-- Rayfield ghost fix
local function hookRayfieldGui(gui)
    gui:GetPropertyChangedSignal("Enabled"):Connect(function()
        if not gui.Enabled then
            espMuteAll(true)
            task.delay(RAYFIELD_ANIM, function() espMuteAll(false) end)
        end
    end)
end
local function findAndHookRF(parent)
    for _,v in pairs(parent:GetChildren()) do
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); return true end
    end
    return false
end
if not findAndHookRF(game:GetService("CoreGui")) and not findAndHookRF(LP.PlayerGui) then
    local c1,c2
    c1=game:GetService("CoreGui").ChildAdded:Connect(function(v)
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); c1:Disconnect(); if c2 then c2:Disconnect() end end
    end)
    c2=LP.PlayerGui.ChildAdded:Connect(function(v)
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); c2:Disconnect(); if c1 then c1:Disconnect() end end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- ████████████████████████  LOOT ESP CONFIG  █████████████████████████████
-- ═══════════════════════════════════════════════════════════════════════════

local CFG = {
    LootEnabled=true, LootMaxDist=300, TextMaxDist=300,
    MaxLootVisible=60, LootFadeStart=0.70,
    LootTextNear=13, LootTextFar=9, LootDotRadius=5, MinValue=0,
    ShowContainers=true, ShowCorpses=true, ShowDrops=true,
    ShowExits=true, ShowQuests=true,
    ShowMilitary=true, ShowMedical=true, ShowHidden=true,
    RemoveWhenOpened=true, ShowLootLines=false,
    ShowArrows=true, ArrowOnlyImportant=true,
    ColMilitary=Color3.fromRGB(255,215,0),
    ColMedical =Color3.fromRGB(50,255,80),
    ColHidden  =Color3.fromRGB(255,45,45),
    ColExit    =Color3.fromRGB(50,255,80),
    ColQuest   =Color3.fromRGB(190,100,255),
}

-- ── Loot categories ──────────────────────────────────────────────────────────
local HIDDEN_EXACT={
    ["hidden cache"]=true,["hidden stash"]=true,["stash"]=true,
    ["secret cache"]=true,["buried cache"]=true,["hidden box"]=true,
    ["safe"]=true,["cash register"]=true,
    ["helix case"]=true,["organ cooler"]=true,
    ["serum case"]=true,["stim box"]=true,
    ["kgb satchel bag"]=true,["kgb satchel"]=true,
    ["weapon harness"]=true,["rucksack"]=true,["keychain"]=true,
    ["gift box"]=true,["small gift box"]=true,
    ["medium gift box"]=true,["large gift box"]=true,
    ["large abpopa box"]=true,["large abpopa crate"]=true,
    ["small abpopa box"]=true,["small abpopa crate"]=true,
    ["abpopa box"]=true,["abpopa crate"]=true,
    ["pc"]=true,["computer"]=true,["computer case"]=true,
    ["system unit"]=true,["pc case"]=true,["server"]=true,
    ["server rack"]=true,["hacker computer"]=true,
    ["laptop"]=true,["electronics"]=true,
    ["military supply drop"]=true,["edf supply drop"]=true,
}
local HIDDEN_KEYS={
    "hidden","cache","stash","secret","buried",
    "safe","register","helix","organ","serum","stim",
    "kgb satchel","abpopa","gift box",
    "weapon harness","rucksack","keychain",
    "supply drop","military supply",
    "laptop","hacker","server rack","server",
    "pc case","system unit","electronics",
}
local MILITARY_EXACT={
    ["military box"]=true,["military crate"]=true,
    ["large military box"]=true,["small military box"]=true,
    ["weapon box"]=true,["weapon crate"]=true,
    ["ammo box"]=true,["ammo crate"]=true,
    ["grenade crate"]=true,["grenade box"]=true,
    ["satchel bag"]=true,["kgb bag"]=true,["sports bag"]=true,
    ["toolbox"]=true,["tool box"]=true,
    ["modification station"]=true,["modification bench"]=true,
    ["filing cabinet"]=true,["locker"]=true,
    ["shipping crate"]=true,["large shipping crate"]=true,["small shipping crate"]=true,
    ["air drop"]=true,["edf supply"]=true,["edf supply drop"]=true,
    ["military supply"]=true,["arsenal"]=true,["armory"]=true,
    ["gun case"]=true,["rifle case"]=true,["pistol case"]=true,
    ["tactical bag"]=true,["army bag"]=true,["bench"]=true,["station"]=true,
}
local MILITARY_KEYS={
    "military box","military crate","military supply",
    "weapon box","weapon crate","ammo box","ammo crate",
    "grenade crate","grenade box","satchel bag","sports bag",
    "toolbox","tool box","modification station","modification bench",
    "filing cabinet","locker","shipping crate","air drop","edf supply",
    "arsenal","armory","gun case","rifle case","pistol case",
    "tactical bag","army bag",
}
local MEDICAL_EXACT={
    ["med bag"]=true,["medical bag"]=true,["medkit"]=true,
    ["first aid"]=true,["first aid kit"]=true,
    ["crash bag"]=true,["lunchbox"]=true,
    ["food crate"]=true,["ration"]=true,["provisions"]=true,
    ["medical supply"]=true,["pharmacy"]=true,
    ["fridge"]=true,["freezer"]=true,
}
local MEDICAL_KEYS={
    "med bag","medical bag","medkit","first aid","crash bag",
    "lunchbox","food crate","ration","provision",
    "medical supply","pharmacy","fridge","freezer",
    "medical","food","water","heal","health","aid","drink",
    "kitchen","grocery","drug","consumable",
}

local function containerCategory(name)
    if not name then return "military" end
    local lo=name:lower()
    if HIDDEN_EXACT[lo]   then return "hidden"   end
    if MEDICAL_EXACT[lo]  then return "medical"  end
    if MILITARY_EXACT[lo] then return "military" end
    for _,k in ipairs(HIDDEN_KEYS)   do if lo:find(k,1,true) then return "hidden"   end end
    for _,k in ipairs(MEDICAL_KEYS)  do if lo:find(k,1,true) then return "medical"  end end
    for _,k in ipairs(MILITARY_KEYS) do if lo:find(k,1,true) then return "military" end end
    return "military"
end
local function catColor(cat)
    if cat=="hidden"  then return CFG.ColHidden  end
    if cat=="medical" then return CFG.ColMedical  end
    return CFG.ColMilitary
end

-- ── Loot state ───────────────────────────────────────────────────────────────
local LootCam; local function refreshLootCam() LootCam=Workspace.CurrentCamera end
local function w2s(world)
    if not LootCam then return Vector2.new(),false end
    local sp=LootCam:WorldToViewportPoint(world)
    if sp.Z<=0 then return Vector2.new(sp.X,sp.Y),false end
    return Vector2.new(sp.X,sp.Y),true
end
local function getPos(o)
    if not o or not o.Parent then return nil end
    if o:IsA("Model") then
        local ok,p=pcall(function() return o:GetPivot().Position end)
        if ok and p then return p end
        local b=o:FindFirstChildWhichIsA("BasePart",true); return b and b.Position
    elseif o:IsA("BasePart") then return o.Position end
end
local function cleanName(attr,fallback)
    local s=attr and tostring(attr) or ""
    if s=="" or s=="?" or s:match("^%s*$") then s=fallback or "Unknown" end
    if #s>24 and s:match("^%d+$") then s=fallback or "Unknown" end
    return s
end
local _hrpPos=nil
local function refreshHRP()
    local char=LP.Character; local hrp=char and char:FindFirstChild("HumanoidRootPart")
    _hrpPos=hrp and hrp.Position or nil
end
local function distFrom(pos) if not _hrpPos then return 99999 end return math.round((_hrpPos-pos).Magnitude) end
local lastErrWarn=0
local function safeCall(fn,...)
    local ok,err=pcall(fn,...)
    if not ok and tick()-lastErrWarn>5 then lastErrWarn=tick(); warn("[LootESP] "..tostring(err)) end
end
local ItemsListCache=nil
local function getItemsList()
    if not ItemsListCache or not ItemsListCache.Parent then ItemsListCache=RS:FindFirstChild("ItemsList") end
    return ItemsListCache
end
local LootCache={}; local LootDraw={}
local WatchedContainers={}; local WatchedCorpses={}
local AttrConns={}; local PromptConns={}
local OpenedContainers=setmetatable({},{__mode="k"})
local PlayerOpened=setmetatable({},{__mode="k"})
local lastWatchClean=0; local WATCH_CLEAN_INT=4

local function killDraw(obj)
    local d=LootDraw[obj]; if not d then return end
    for _,k in ipairs({"circle","ring","lbl","bg","line","arrow","arrowBg"}) do
        if d[k] then pcall(function() d[k].obj:Destroy() end) end
    end
    LootDraw[obj]=nil
end
local function killDrawDead() for obj in pairs(LootDraw) do if not LootCache[obj] then killDraw(obj) end end end
local function purgeContainer(obj,markOpened)
    if not obj then return end
    if markOpened then OpenedContainers[obj]=true end
    PlayerOpened[obj]=nil; LootCache[obj]=nil; killDraw(obj)
end

local function hookPrompt(c)
    if PromptConns[c] and #PromptConns[c]>0 then return end
    local function addConn(sig)
        if not PromptConns[c] then PromptConns[c]={} end
        table.insert(PromptConns[c],sig:Connect(function() PlayerOpened[c]=true; purgeContainer(c,true) end))
    end
    local prompt=c:FindFirstChildWhichIsA("ProximityPrompt",true)
    if prompt then pcall(addConn,prompt.PromptTriggered); pcall(addConn,prompt.PromptButtonHoldBegan) end
    local cd=c:FindFirstChildWhichIsA("ClickDetector",true)
    if cd then pcall(addConn,cd.MouseClick) end
end

local function hookContainerAttrs(c)
    if WatchedContainers[c] then return end
    WatchedContainers[c]=true
    if not AttrConns[c] then AttrConns[c]={} end
    pcall(function()
        table.insert(AttrConns[c],c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function()
            if c:GetAttribute("CanSpawnLoot")==false then purgeContainer(c,true) end
        end))
    end)
    pcall(function()
        table.insert(AttrConns[c],c:GetAttributeChangedSignal("IsOpened"):Connect(function()
            if c:GetAttribute("IsOpened")==true then purgeContainer(c,true) end
        end))
    end)
    local inv=c:FindFirstChild("Inventory")
    if inv then
        local init=true; task.delay(2,function() init=false end)
        local function onChange() if not init then purgeContainer(c,true) end end
        pcall(function()
            table.insert(AttrConns[c],inv.ChildAdded:Connect(onChange))
            table.insert(AttrConns[c],inv.ChildRemoved:Connect(onChange))
        end)
    end
    pcall(function()
        table.insert(AttrConns[c],c.AncestryChanged:Connect(function()
            if not c.Parent then task.defer(function() purgeContainer(c,false) end) end
        end))
    end)
end

local function watchContainer(c) hookContainerAttrs(c); hookPrompt(c) end
local function watchCorpseInv(corpse)
    if WatchedCorpses[corpse] then return end; WatchedCorpses[corpse]=true
    local inv=corpse:FindFirstChild("Inventory"); if not inv then return end
    if not AttrConns[corpse] then AttrConns[corpse]={} end
    pcall(function()
        table.insert(AttrConns[corpse],inv.ChildRemoved:Connect(function()
            if not CFG.RemoveWhenOpened then return end
            if #inv:GetChildren()==0 then purgeContainer(corpse,true) end
        end))
    end)
end

local function cleanWatched()
    local now=tick(); if now-lastWatchClean<WATCH_CLEAN_INT then return end; lastWatchClean=now
    local function cleanTable(t,extraFn)
        for c in pairs(t) do
            if not c or not c.Parent then
                t[c]=nil; OpenedContainers[c]=nil; PlayerOpened[c]=nil; LootCache[c]=nil; killDraw(c)
                if extraFn then extraFn(c) end
                for _,tbl in ipairs({PromptConns[c] or {}, AttrConns[c] or {}}) do
                    for _,cn in ipairs(tbl) do pcall(function() cn:Disconnect() end) end
                end
                PromptConns[c]=nil; AttrConns[c]=nil
            end
        end
    end
    cleanTable(WatchedContainers); cleanTable(WatchedCorpses)
end

local KNOWN_EXACT={
    ["large abpopa box"]=true,["large abpopa crate"]=true,
    ["small abpopa box"]=true,["small abpopa crate"]=true,["abpopa box"]=true,["abpopa crate"]=true,
    ["military box"]=true,["military crate"]=true,["large military box"]=true,["small military box"]=true,
    ["weapon box"]=true,["weapon crate"]=true,["ammo box"]=true,["ammo crate"]=true,
    ["grenade crate"]=true,["grenade box"]=true,
    ["satchel bag"]=true,["kgb satchel bag"]=true,["kgb satchel"]=true,["kgb bag"]=true,
    ["sports bag"]=true,["weapon harness"]=true,["rucksack"]=true,["tactical bag"]=true,["army bag"]=true,
    ["toolbox"]=true,["tool box"]=true,["modification station"]=true,["modification bench"]=true,
    ["filing cabinet"]=true,["locker"]=true,
    ["shipping crate"]=true,["large shipping crate"]=true,["small shipping crate"]=true,
    ["military supply drop"]=true,["edf supply drop"]=true,["edf supply"]=true,["air drop"]=true,["supply drop"]=true,
    ["med bag"]=true,["medical bag"]=true,["medkit"]=true,["first aid"]=true,["first aid kit"]=true,
    ["crash bag"]=true,["lunchbox"]=true,["food crate"]=true,["ration"]=true,["provisions"]=true,
    ["medical supply"]=true,["pharmacy"]=true,["fridge"]=true,["freezer"]=true,
    ["hidden cache"]=true,["hidden stash"]=true,["stash"]=true,["cash register"]=true,["safe"]=true,
    ["helix case"]=true,["organ cooler"]=true,["serum case"]=true,["stim box"]=true,
    ["gift box"]=true,["small gift box"]=true,["medium gift box"]=true,["large gift box"]=true,["keychain"]=true,
    ["pc"]=true,["computer"]=true,["computer case"]=true,["system unit"]=true,["pc case"]=true,
    ["server"]=true,["server rack"]=true,["hacker computer"]=true,["laptop"]=true,["electronics"]=true,
}
local function isLootContainer(obj)
    if not obj:IsA("Model") and not obj:IsA("BasePart") then return false end
    if obj:GetAttribute("CanSpawnLoot")~=nil then return true end
    if KNOWN_EXACT[obj.Name:lower()] then return true end
    if obj:FindFirstChild("Inventory") then return true end
    return false
end
local CONTAINER_SCAN_ROOTS={"Containers","Map","World","Level","Props","Loot","Objects","Interactables","Buildings","Lootables","Items","Static"}

local function scanFolder(folder,newCache,maxD,depth)
    if not folder or depth>4 then return end
    for _,c in ipairs(folder:GetChildren()) do
        if OpenedContainers[c] then continue end
        if not isLootContainer(c) then
            if c:IsA("Folder") or c:IsA("Model") then scanFolder(c,newCache,maxD,depth+1) end; continue
        end
        safeCall(watchContainer,c)
        if CFG.RemoveWhenOpened and
           (c:GetAttribute("CanSpawnLoot")==false or c:GetAttribute("IsOpened")==true) then
            OpenedContainers[c]=true; killDraw(c); continue
        end
        local pos=getPos(c); if not pos then continue end
        local d=distFrom(pos); if d>maxD then continue end
        local cname=cleanName(c:GetAttribute("DisplayName"),c.Name)
        local cat=containerCategory(cname)
        if cat=="military" and not CFG.ShowMilitary then continue end
        if cat=="medical"  and not CFG.ShowMedical  then continue end
        if cat=="hidden"   and not CFG.ShowHidden   then continue end
        newCache[c]={pos=pos,col=catColor(cat),ltype="container",cat=cat,dist=d,distStr=d.."m"}
    end
end

local function tryScanFallback(newCache,maxD)
    for _ in pairs(newCache) do return end
    for _,child in ipairs(Workspace:GetChildren()) do
        if child:IsA("Folder") or child:IsA("Model") then
            local lo=child.Name:lower()
            if lo=="camera" or lo=="terrain" or lo=="nocollision" then continue end
            scanFolder(child,newCache,maxD,1)
        end
    end
end

local function updateLootCache()
    refreshHRP(); local newCache={}; local maxD=CFG.LootMaxDist
    if CFG.ShowContainers then
        for _,rootName in ipairs(CONTAINER_SCAN_ROOTS) do
            scanFolder(Workspace:FindFirstChild(rootName),newCache,maxD,1)
        end
        safeCall(tryScanFallback,newCache,maxD)
    end
    local droots=Workspace:FindFirstChild("DroppedItems")
    if droots then
        for _,dr in ipairs(droots:GetChildren()) do
            if OpenedContainers[dr] then continue end
            local pos=getPos(dr); if not pos then continue end
            local dm=distFrom(pos); if dm>maxD then continue end
            local name=cleanName(dr:GetAttribute("DisplayName"),dr.Name)
            local nlo=name:lower()
            local isCorpse=dr:FindFirstChildOfClass("Humanoid")~=nil
                        or nlo:find("corpse") or nlo:find("body")
                        or nlo:find("bandit") or nlo:find("scav")
                        or nlo:find("enemy")  or nlo:find("npc")
            if isCorpse then
                if not CFG.ShowCorpses then continue end
                safeCall(watchContainer,dr); safeCall(watchCorpseInv,dr)
                if CFG.RemoveWhenOpened and dr:GetAttribute("CanSpawnLoot")==false then
                    OpenedContainers[dr]=true; killDraw(dr); continue
                end
                local inv=dr:FindFirstChild("Inventory"); local cnt=inv and #inv:GetChildren() or 0
                newCache[dr]={pos=pos,col=CFG.ColHidden,ltype="corpse",cat="hidden",dist=dm,distStr=dm.."m",
                              label=name.." ("..cnt..")",arrow=true}
            else
                if not CFG.ShowDrops then continue end
                local v=0; local list=getItemsList()
                if list then local item=list:FindFirstChild(name)
                    if item and item:FindFirstChild("ItemProperties") then
                        v=item.ItemProperties:GetAttribute("Price") or 0
                    end
                end
                if CFG.MinValue>0 and v<CFG.MinValue then continue end
                local cat=containerCategory(name)
                newCache[dr]={pos=pos,col=catColor(cat),ltype="drop",cat=cat,dist=dm,distStr=dm.."m",label=name}
            end
        end
    end
    local no=Workspace:FindFirstChild("NoCollision"); local ex=no and no:FindFirstChild("ExitLocations")
    if ex and CFG.ShowExits then
        for _,e in ipairs(ex:GetChildren()) do
            local pos=getPos(e); if not pos then continue end
            local dm=distFrom(pos); if dm>maxD then continue end
            local ename=cleanName(e:GetAttribute("DisplayName"),e.Name)
            if ename=="Unknown" or ename=="" then ename="EXIT" end
            newCache[e]={pos=pos,col=CFG.ColExit,ltype="exit",dist=dm,distStr=dm.."m",label=ename,arrow=true}
        end
    end
    local qroot=Workspace:FindFirstChild("QuestItems")
    if qroot and CFG.ShowQuests then
        for _,q in ipairs(qroot:GetChildren()) do
            if q:GetAttribute("Hidden")==true then continue end
            local pos=getPos(q); if not pos then continue end
            local dm=distFrom(pos); if dm>maxD then continue end
            local qname=cleanName(q:GetAttribute("DisplayName"),q.Name)
            newCache[q]={pos=pos,col=CFG.ColQuest,ltype="quest",dist=dm,distStr=dm.."m",label=qname,arrow=true}
        end
    end
    LootCache=newCache; cleanWatched()
end

-- ── Loot draw ────────────────────────────────────────────────────────────────
local function lootAlpha(dist,maxDist)
    local t=math.clamp(dist/math.max(maxDist,1),0,1); local fs=math.clamp(CFG.LootFadeStart,0,0.99)
    local fadeT=math.clamp((t-fs)/math.max(1-fs,0.01),0,1)
    local alpha=math.max(0.15,1-fadeT*fadeT)
    local sz=math.floor(CFG.LootTextNear+(CFG.LootTextFar-CFG.LootTextNear)*t+0.5)
    return alpha,sz
end
local function edgeArrow(worldPos)
    if not LootCam then return nil end
    local vp=LootCam.ViewportSize; local cx,cy=vp.X*0.5,vp.Y*0.5; local margin=28
    local sp=LootCam:WorldToViewportPoint(worldPos); local dx,dy=sp.X-cx,sp.Y-cy
    local len=math.sqrt(dx*dx+dy*dy); if len<1 then return nil end
    dx,dy=dx/len,dy/len
    local maxX=vp.X*0.5-margin; local maxY=vp.Y*0.5-margin
    local scale=math.min(maxX/math.abs(dx+0.001),maxY/math.abs(dy+0.001))
    return Vector2.new(cx+dx*scale,cy+dy*scale),math.atan2(dy,dx)
end
local function ensureLootDraw(obj,col)
    if LootDraw[obj] then return end
    local cobj=CIRCLE_OK and D.new("Circle") or D.new("Square")
    if CIRCLE_OK then cobj.NumSides=20 else cobj.Size=Vector2.new(CFG.LootDotRadius*2,CFG.LootDotRadius*2) end
    cobj.Filled=true; cobj.Color=col; cobj.Visible=false
    local ring=CIRCLE_OK and D.new("Circle") or D.new("Square")
    if CIRCLE_OK then ring.NumSides=20; ring.Filled=false; ring.Thickness=1.5
    else ring.Size=Vector2.new(CFG.LootDotRadius*2+3,CFG.LootDotRadius*2+3) end
    ring.Color=Color3.new(0,0,0); ring.Visible=false
    local lobj=D.new("Text"); lobj.Text=""; lobj.Center=true; lobj.Outline=true
    lobj.OutlineColor=Color3.new(0,0,0); lobj.Font=FONT; lobj.Color=col; lobj.Visible=false
    local bg=D.new("Square"); bg.Filled=true; bg.Color=Color3.new(0,0,0); bg.Visible=false
    local lineObj=D.new("Line"); lineObj.Thickness=1; lineObj.Visible=false
    local arr=D.new("Triangle"); arr.Filled=true; arr.Color=col; arr.Visible=false
    local arrBg=D.new("Triangle"); arrBg.Filled=false; arrBg.Color=Color3.new(0,0,0)
    arrBg.Thickness=1.5; arrBg.Visible=false
    LootDraw[obj]={circle={obj=cobj},ring={obj=ring},lbl={obj=lobj},bg={obj=bg},
                   line={obj=lineObj},arrow={obj=arr},arrowBg={obj=arrBg},lastTW=0,lastTH=0}
end
local function lootHideAll(dd)
    dd.circle.obj.Visible=false; dd.ring.obj.Visible=false; dd.lbl.obj.Visible=false
    dd.bg.obj.Visible=false; dd.line.obj.Visible=false; dd.arrow.obj.Visible=false; dd.arrowBg.obj.Visible=false
end
local AH,AL=8,14
local function drawArrow(dd,pos2d,angle,col,alpha)
    local tipX=pos2d.X+math.cos(angle)*AL; local tipY=pos2d.Y+math.sin(angle)*AL
    local b1X=pos2d.X+math.cos(angle+math.pi*0.75)*AH; local b1Y=pos2d.Y+math.sin(angle+math.pi*0.75)*AH
    local b2X=pos2d.X+math.cos(angle-math.pi*0.75)*AH; local b2Y=pos2d.Y+math.sin(angle-math.pi*0.75)*AH
    dd.arrow.obj.PointA=Vector2.new(tipX,tipY); dd.arrow.obj.PointB=Vector2.new(b1X,b1Y)
    dd.arrow.obj.PointC=Vector2.new(b2X,b2Y); dd.arrow.obj.Color=col
    dd.arrow.obj.Transparency=1-(alpha*0.85); dd.arrow.obj.Visible=true
    dd.arrowBg.obj.PointA=Vector2.new(tipX,tipY); dd.arrowBg.obj.PointB=Vector2.new(b1X,b1Y)
    dd.arrowBg.obj.PointC=Vector2.new(b2X,b2Y)
    dd.arrowBg.obj.Transparency=1-(alpha*0.5); dd.arrowBg.obj.Visible=true
end
local _sortBuf={}; local _sortN=0
local function drawLootLayer()
    if not LootCam or not CFG.LootEnabled then return end; killDrawDead()
    _sortN=0
    for obj,data in pairs(LootCache) do _sortN=_sortN+1; _sortBuf[_sortN]={obj=obj,data=data} end
    for i=_sortN+1,#_sortBuf do _sortBuf[i]=nil end
    if _sortN>1 then
        table.sort(_sortBuf,function(a,b)
            return (a and a.data and a.data.dist or 0)>(b and b.data and b.data.dist or 0)
        end)
    end
    local maxV=CFG.MaxLootVisible; local startI=_sortN>maxV and (_sortN-maxV+1) or 1
    local maxD=CFG.LootMaxDist; local textMax=CFG.TextMaxDist; local vp=LootCam.ViewportSize
    for idx=1,_sortN do
        local entry=_sortBuf[idx]; if not entry then continue end
        local obj,data=entry.obj,entry.data
        ensureLootDraw(obj,data.col); local dd=LootDraw[obj]
        if idx<startI then lootHideAll(dd); continue end
        local dist=data.dist or 0; local col=data.col
        local alpha,textSz=lootAlpha(dist,maxD); local rad=CFG.LootDotRadius
        local cat=data.cat or ""
        if cat=="hidden" or data.ltype=="corpse" then rad=rad+2 end
        local sp,onScreen=w2s(data.pos+Vector3.new(0,1.5,0))
        if not onScreen then
            local wantArrow=CFG.ShowArrows and data.arrow
            if not wantArrow and CFG.ShowArrows and not CFG.ArrowOnlyImportant then wantArrow=true end
            if wantArrow then
                local ap,angle=edgeArrow(data.pos+Vector3.new(0,1.5,0))
                if ap then
                    lootHideAll(dd); drawArrow(dd,ap,angle,col,math.max(0.4,alpha))
                    dd.lbl.obj.Text=data.distStr or (dist.."m"); dd.lbl.obj.Color=col
                    dd.lbl.obj.Position=Vector2.new(ap.X,ap.Y-14)
                    dd.lbl.obj.Size=textSz; dd.lbl.obj.Transparency=1-math.max(0.4,alpha)
                    dd.lbl.obj.Visible=true; continue
                end
            end
            lootHideAll(dd); continue
        end
        dd.arrow.obj.Visible=false; dd.arrowBg.obj.Visible=false; dd.line.obj.Visible=false
        local circleTrans=1-alpha
        dd.circle.obj.Color=col; dd.circle.obj.Transparency=circleTrans; dd.circle.obj.Visible=true
        if CIRCLE_OK then
            dd.circle.obj.Position=sp; dd.circle.obj.Radius=rad
            dd.ring.obj.Position=sp; dd.ring.obj.Radius=rad+1.5
        else
            local sz2=rad*2
            dd.circle.obj.Size=Vector2.new(sz2,sz2); dd.circle.obj.Position=Vector2.new(sp.X-rad,sp.Y-rad)
            dd.ring.obj.Size=Vector2.new(sz2+3,sz2+3); dd.ring.obj.Position=Vector2.new(sp.X-rad-1.5,sp.Y-rad-1.5)
        end
        dd.ring.obj.Transparency=math.min(1,circleTrans+0.25); dd.ring.obj.Visible=true
        if CFG.ShowLootLines and data.ltype=="drop" then
            dd.line.obj.From=Vector2.new(vp.X*0.5,vp.Y-4); dd.line.obj.To=sp
            dd.line.obj.Color=col; dd.line.obj.Transparency=math.clamp(circleTrans+0.15,0.1,0.75)
            dd.line.obj.Visible=true
        end
        if dist<=textMax then
            local tb=dd.lbl.obj.TextBounds
            if tb and tb.X>0 and tb.Y>0 then dd.lastTW=tb.X; dd.lastTH=tb.Y
            elseif dd.lastTW==0 then dd.lastTW=#(data.distStr or "000m")*(textSz*0.58); dd.lastTH=textSz end
            local tw,th=dd.lastTW,dd.lastTH; local pad=2; local ty=sp.Y+rad+3+th*0.5
            dd.lbl.obj.Text=data.distStr or (dist.."m"); dd.lbl.obj.Color=col
            dd.lbl.obj.Position=Vector2.new(sp.X,ty); dd.lbl.obj.Size=textSz
            dd.lbl.obj.Transparency=circleTrans; dd.lbl.obj.Visible=true
            dd.bg.obj.Size=Vector2.new(tw+pad*2,th+pad*2)
            dd.bg.obj.Position=Vector2.new(sp.X-(tw+pad*2)*0.5,ty-th*0.5-pad)
            dd.bg.obj.Transparency=math.min(1,circleTrans+0.4); dd.bg.obj.Visible=true
        else dd.lbl.obj.Visible=false; dd.bg.obj.Visible=false end
    end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- ████████████████████  CROSSHAIR + FULLBRIGHT  ██████████████████████████
-- ═══════════════════════════════════════════════════════════════════════════

local CROSS = {
    enabled     = true,
    style       = "Dot",
    color       = Color3.fromRGB(0, 255, 0),
    outline     = true,
    opacity     = 1.0,
    thick       = 2,
    len         = 8,
    gap         = 4,
}
local LIGHT = {
    weatherOverride  = false,
    fullbright       = false,
    savedShadows     = Lighting.GlobalShadows,
    targetClock      = Lighting.ClockTime,
    targetBrightness = Lighting.Brightness,
    targetFogEnd     = Lighting.FogEnd,
    targetAmbient    = Lighting.Ambient,
    targetOutdoor    = Lighting.OutdoorAmbient,
}

-- ── Crosshair ScreenGui ───────────────────────────────────────────────────────
local sg = Instance.new("ScreenGui")
sg.Name="DeltaCrosshair"; sg.IgnoreGuiInset=true; sg.ResetOnSpawn=false
sg.DisplayOrder=999; sg.Parent=LP:WaitForChild("PlayerGui")

local crossRoot=Instance.new("Frame"); crossRoot.Name="Root"
crossRoot.AnchorPoint=Vector2.new(0.5,0.5); crossRoot.Position=UDim2.new(0.5,0,0.5,0)
crossRoot.Size=UDim2.new(0,200,0,200); crossRoot.BackgroundTransparency=1; crossRoot.Parent=sg

local dot=Instance.new("Frame"); dot.Name="Dot"; dot.AnchorPoint=Vector2.new(0.5,0.5)
dot.Position=UDim2.new(0.5,0,0.5,0); dot.BorderSizePixel=0; dot.Parent=crossRoot
local dotStroke=Instance.new("UIStroke"); dotStroke.Color=Color3.new(0,0,0)
dotStroke.Thickness=1.5; dotStroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; dotStroke.Parent=dot

local lines={}; local lineStrokes={}
for i=1,4 do
    local f=Instance.new("Frame"); f.Name="L"..i; f.AnchorPoint=Vector2.new(0.5,0.5)
    f.BorderSizePixel=0; f.Parent=crossRoot; lines[i]=f
    local s=Instance.new("UIStroke"); s.Color=Color3.new(0,0,0)
    s.Thickness=1.5; s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; s.Parent=f; lineStrokes[i]=s
end

local function applyCrosshair()
    sg.Enabled=CROSS.enabled; if not CROSS.enabled then return end
    local col=CROSS.color; local thick=math.max(1,CROSS.thick); local len=math.max(2,CROSS.len)
    local gap=math.max(0,CROSS.gap); local trans=1-math.clamp(CROSS.opacity,0,1)
    local showDot =CROSS.style=="Dot" or CROSS.style=="CrossDot"
    local showCross=CROSS.style=="Cross" or CROSS.style=="CrossDot" or CROSS.style=="T"
    local hideUp  =CROSS.style=="T"
    dot.Visible=showDot; dot.Size=UDim2.new(0,thick,0,thick)
    dot.BackgroundColor3=col; dot.BackgroundTransparency=trans
    dotStroke.Enabled=CROSS.outline and showDot
    local function setLine(i,vis,w,h,px,py)
        lines[i].Visible=vis; lines[i].Size=UDim2.new(0,w,0,h)
        lines[i].Position=UDim2.new(0.5,px,0.5,py)
        lines[i].BackgroundColor3=col; lines[i].BackgroundTransparency=trans
        lineStrokes[i].Enabled=CROSS.outline and vis
    end
    setLine(1, showCross and not hideUp, thick, len,       0,  -(gap+len/2))
    setLine(2, showCross,                thick, len,       0,   (gap+len/2))
    setLine(3, showCross,                len,   thick, -(gap+len/2), 0)
    setLine(4, showCross,                len,   thick,  (gap+len/2), 0)
end
applyCrosshair()

-- ── Fullbright loop ───────────────────────────────────────────────────────────
local lightAccum=0
RunService.Heartbeat:Connect(function(dt)
    if not (LIGHT.weatherOverride or LIGHT.fullbright) then return end
    lightAccum=lightAccum+dt; if lightAccum<0.1 then return end; lightAccum=0
    if LIGHT.fullbright then
        Lighting.Brightness=3; Lighting.ClockTime=14; Lighting.FogEnd=1e6
        Lighting.FogStart=0; Lighting.Ambient=Color3.new(1,1,1)
        Lighting.OutdoorAmbient=Color3.new(1,1,1); Lighting.GlobalShadows=false
    elseif LIGHT.weatherOverride then
        Lighting.ClockTime=LIGHT.targetClock; Lighting.Brightness=LIGHT.targetBrightness
        Lighting.FogEnd=LIGHT.targetFogEnd; Lighting.Ambient=LIGHT.targetAmbient
        Lighting.OutdoorAmbient=LIGHT.targetOutdoor
    end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- ██████████████████████████  AIM RENDER LOOP  ████████████████████████████
-- ═══════════════════════════════════════════════════════════════════════════

RunService.RenderStepped:Connect(function(dt)
    local cam=Workspace.CurrentCamera; if not cam then return end
    if AIM.ShowFOV then
        aimFovCircle.Position=Vector2.new(cam.ViewportSize.X/2,cam.ViewportSize.Y/2)
        aimFovCircle.Radius=AIM.FOV; aimFovCircle.Visible=true
    else aimFovCircle.Visible=false end

    local now=tick()
    if (now-AIM._lastGC)>AIM.W2SCacheGC then aimGCCache(); AIM._lastGC=now end

    if not AIM.Enabled or not UIS:IsKeyDown(AIM.HoldKey) then
        aimClearTarget(); AIM._reactionUntil=0; return
    end
    if (now-AIM._lastScan)>=AIM.ScanRate then AIM._scanResult=aimScan(); AIM._lastScan=now end

    local target=AIM._scanResult
    if not target then aimClearTarget(); AIM._reactionUntil=0; return end

    if target~=AIM._target then
        aimClearTarget(); AIM._target=target
        AIM._currentSmooth=AIM.SmoothBase+rnd(-AIM.SmoothJitter,AIM.SmoothJitter)
        AIM._reactionUntil=now+rnd(AIM.ReactionDelayMin,AIM.ReactionDelayMax)
        aimHookDied(target)
    end

    if now<AIM._reactionUntil then return end
    if now<AIM._firePauseUntil then return end
    if not aimVisible(target) then AIM._easeT=0; return end

    if not AIM._microActive and math.random()<AIM.MicroCorrectionChance then
        AIM._microActive=true; AIM._microUntil=now+rnd(0.06,0.13)
    end

    -- velocity EMA
    local curPos=target.Position
    if AIM._prevPos and dt>0 then
        local el=now-AIM._prevPosTime
        if el>0 and el<0.5 then
            AIM._velocity=AIM._velocity:Lerp((curPos-AIM._prevPos)/el,0.30)
        end
    end
    AIM._prevPos=curPos; AIM._prevPosTime=now

    local aimPos=AIM.LeadEnabled and (curPos+AIM._velocity*AIM.LeadFactor) or curPos

    local base60=math.clamp(AIM._currentSmooth,0.06,0.22)
    if AIM.AdaptiveSmooth then
        local myRoot=LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if myRoot then
            local t=math.clamp((curPos-myRoot.Position).Magnitude/AIM.MaxDistance,0,1)
            base60=base60*(1-t*(1-AIM.AdaptiveMin))
        end
    end
    local alpha=1-(1-base60)^(dt*60)

    AIM._easeT=math.clamp(AIM._easeT+dt*1.4,0,1)
    local easeFactor=easeInOut(AIM._easeT)
    local easedAlpha=alpha*(1-AIM.EaseInfluence)+(alpha*easeFactor)*AIM.EaseInfluence
    easedAlpha=easedAlpha+gaussRnd(-0.013,0.013)
    easedAlpha=math.clamp(easedAlpha,0.04,0.24)

    if AIM._microActive then
        if now<AIM._microUntil then easedAlpha=easedAlpha*rnd(0.48,0.78)
        else AIM._microActive=false end
    end

    local goal=CFrame.new(cam.CFrame.Position,aimPos)
    local curAngle=angleBetween(cam.CFrame,aimPos)
    if curAngle>AIM.MaxAnglePerFrame then
        easedAlpha=math.min(easedAlpha,AIM.MaxAnglePerFrame/curAngle)
    end
    cam.CFrame=cam.CFrame:Lerp(goal,easedAlpha)
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- ████████████████████████  LOOT RENDER LOOP  █████████████████████████████
-- ═══════════════════════════════════════════════════════════════════════════

local lastLoot=0; local LOOT_INT=0.45
RunService.RenderStepped:Connect(function()
    refreshLootCam(); if not LootCam then return end
    local now=tick()
    if now-lastLoot>=LOOT_INT then lastLoot=now; safeCall(updateLootCache) end
    safeCall(drawLootLayer)
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- ████████████████████████████  RAYFIELD GUI  ████████████████████████████
-- Single window, tabs: Aim · Extra · ESP · Loot · Visuals · Safety
-- ConfigurationSaving = false (no files on disk)
-- ═══════════════════════════════════════════════════════════════════════════

local Window = Rayfield:CreateWindow({
    Name                = "Config",
    LoadingTitle        = "olliE's bench",
    LoadingSubtitle     = "Suite v1.0 — Aim · ESP · Loot · Crosshair",
    ConfigurationSaving = { Enabled = false },
    Discord             = { Enabled = false },
    KeySystem           = false,
})

-- ════════════════════ TAB: AIM CORE ══════════════════════════════════════════
local TabAim   = Window:CreateTab("Aim",    4483362458)
local TabExtra = Window:CreateTab("Extra",  4483362458)

TabAim:CreateSection("Core")
TabAim:CreateToggle({ Name="Enable Smooth Aim", CurrentValue=false, Flag="Aim_On",
    Callback=function(v) AIM.Enabled=v end })
TabAim:CreateKeybind({ Name="Hold Key", CurrentValue="E", Flag="Aim_Key",
    Callback=function(key)
        local ok,code=pcall(function() return Enum.KeyCode[key] end)
        if ok and code then AIM.HoldKey=code end
    end })
TabAim:CreateSection("Targets")
TabAim:CreateToggle({ Name="Aim Players", CurrentValue=true, Flag="Aim_Players",
    Callback=function(v) AIM.AimPlayers=v end })
TabAim:CreateToggle({ Name="Aim Bots (Hostile NPC)", CurrentValue=true, Flag="Aim_Bots",
    Callback=function(v) AIM.AimBots=v end })
TabAim:CreateSection("Movement")
TabAim:CreateSlider({ Name="Smooth Base", Range={0.10,0.22}, Increment=0.01, CurrentValue=0.16, Flag="Aim_Smooth",
    Callback=function(v) AIM.SmoothBase=v end })
TabAim:CreateSlider({ Name="Jitter (±)", Range={0.00,0.06}, Increment=0.005, CurrentValue=0.04, Flag="Aim_Jitter",
    Callback=function(v) AIM.SmoothJitter=v end })
TabAim:CreateSlider({ Name="Ease Influence", Range={0.0,1.0}, Increment=0.05, CurrentValue=0.70, Flag="Aim_Ease",
    Callback=function(v) AIM.EaseInfluence=v end })
TabAim:CreateSection("Targeting")
TabAim:CreateSlider({ Name="FOV Radius", Range={30,120}, Increment=5, CurrentValue=90, Suffix=" px", Flag="Aim_FOV",
    Callback=function(v) AIM.FOV=v end })
TabAim:CreateDropdown({ Name="Target Part", Options={"UpperTorso","Head","HumanoidRootPart"},
    CurrentOption={"UpperTorso"}, Flag="Aim_Part",
    Callback=function(opt) AIM.TargetPart=type(opt)=="table" and opt[1] or opt end })
TabAim:CreateSlider({ Name="Max Distance", Range={50,500}, Increment=10, CurrentValue=280, Suffix=" st", Flag="Aim_Dist",
    Callback=function(v) AIM.MaxDistance=v end })
TabAim:CreateSlider({ Name="Acq. Angle Limit", Range={30,120}, Increment=5, CurrentValue=60, Suffix="°", Flag="Aim_AcqAngle",
    Callback=function(v) AIM.MaxAcquisitionAngle=v end })
TabAim:CreateSection("Human-like")
TabAim:CreateSlider({ Name="Reaction Min", Range={0.05,0.20}, Increment=0.01, CurrentValue=0.09, Suffix=" s", Flag="Aim_RMin",
    Callback=function(v) AIM.ReactionDelayMin=v end })
TabAim:CreateSlider({ Name="Reaction Max", Range={0.08,0.30}, Increment=0.01, CurrentValue=0.18, Suffix=" s", Flag="Aim_RMax",
    Callback=function(v) AIM.ReactionDelayMax=v end })
TabAim:CreateSlider({ Name="Micro Corr. %", Range={0,50}, Increment=5, CurrentValue=25, Suffix="%", Flag="Aim_Micro",
    Callback=function(v) AIM.MicroCorrectionChance=v/100 end })
TabAim:CreateSlider({ Name="Max Angle/Frame", Range={1.5,10}, Increment=0.5, CurrentValue=4.5, Suffix="°", Flag="Aim_MaxAngle",
    Callback=function(v) AIM.MaxAnglePerFrame=v end })
TabAim:CreateSection("Filters")
TabAim:CreateToggle({ Name="Team Check", CurrentValue=true, Flag="Aim_Team",
    Callback=function(v) AIM.TeamCheck=v end })
TabAim:CreateToggle({ Name="Wall Check", CurrentValue=true, Flag="Aim_Wall",
    Callback=function(v) AIM.WallCheck=v end })
TabAim:CreateSlider({ Name="Wall Rate", Range={0.15,0.40}, Increment=0.01, CurrentValue=0.22, Suffix=" s", Flag="Aim_WallRate",
    Callback=function(v) AIM.WallCheckRate=v end })

-- ════════════════════ TAB: EXTRA (Aim advanced) ═══════════════════════════════
TabExtra:CreateSection("Adaptive Smooth")
TabExtra:CreateToggle({ Name="Adaptive Smooth", CurrentValue=true, Flag="Aim_Adaptive",
    Callback=function(v) AIM.AdaptiveSmooth=v end })
TabExtra:CreateSlider({ Name="Adaptive Min", Range={0.3,0.9}, Increment=0.05, CurrentValue=0.55, Flag="Aim_AdaptMin",
    Callback=function(v) AIM.AdaptiveMin=v end })
TabExtra:CreateSection("Lead (Prediction)")
TabExtra:CreateToggle({ Name="Lead Enabled", CurrentValue=true, Flag="Aim_Lead",
    Callback=function(v) AIM.LeadEnabled=v end })
TabExtra:CreateSlider({ Name="Lead Factor", Range={0.02,0.25}, Increment=0.01, CurrentValue=0.10, Suffix=" s", Flag="Aim_LeadF",
    Callback=function(v) AIM.LeadFactor=v end })
TabExtra:CreateSection("Fire Pause")
TabExtra:CreateToggle({ Name="Fire Pause", CurrentValue=true, Flag="Aim_FirePause",
    Callback=function(v) AIM.FirePauseEnabled=v end })
TabExtra:CreateSlider({ Name="Pause Min", Range={0.02,0.12}, Increment=0.01, CurrentValue=0.05, Suffix=" s", Flag="Aim_FPMin",
    Callback=function(v) AIM.FirePauseMin=v end })
TabExtra:CreateSlider({ Name="Pause Max", Range={0.05,0.20}, Increment=0.01, CurrentValue=0.10, Suffix=" s", Flag="Aim_FPMax",
    Callback=function(v) AIM.FirePauseMax=v end })
TabExtra:CreateSection("Performance")
TabExtra:CreateSlider({ Name="Scan Rate", Range={0.04,0.20}, Increment=0.02, CurrentValue=0.08, Suffix=" s", Flag="Aim_ScanRate",
    Callback=function(v) AIM.ScanRate=v end })
TabExtra:CreateToggle({ Name="Show FOV Circle", CurrentValue=true, Flag="Aim_FOVCircle",
    Callback=function(v) AIM.ShowFOV=v end })

-- ════════════════════ TAB: ESP ════════════════════════════════════════════════
local TabESP   = Window:CreateTab("ESP",    4483362458)
local TabESPC  = Window:CreateTab("Colors", 4483362458)

TabESP:CreateSection("General")
TabESP:CreateToggle({ Name="Enable ESP", CurrentValue=false, Flag="ESP_On",
    Callback=function(s) ESP.Enabled=s; if s then espRefreshTargets() else clearAllESP() end;
        espFovCircle.Visible=false; espSnapLine.Visible=false end })
TabESP:CreateSection("Targets")
TabESP:CreateToggle({ Name="Players", CurrentValue=true, Flag="ESP_Players",
    Callback=function(s) ESP.ShowPlayers=s; if ESP.Enabled then espRefreshTargets() end end })
TabESP:CreateToggle({ Name="Hostile NPCs", CurrentValue=true, Flag="ESP_NPCs",
    Callback=function(s) ESP.ShowNPCs=s; if ESP.Enabled then espRefreshTargets() end end })
TabESP:CreateSection("Visuals")
TabESP:CreateToggle({ Name="Box",        CurrentValue=true, Flag="ESP_Box",    Callback=function(s) ESP.ShowBox=s       end })
TabESP:CreateToggle({ Name="Line",       CurrentValue=true, Flag="ESP_Line",   Callback=function(s) ESP.ShowLine=s      end })
TabESP:CreateToggle({ Name="Name",       CurrentValue=true, Flag="ESP_Name",   Callback=function(s) ESP.ShowName=s      end })
TabESP:CreateToggle({ Name="Distance",   CurrentValue=true, Flag="ESP_Dist",   Callback=function(s) ESP.ShowDistance=s  end })
TabESP:CreateToggle({ Name="Health",     CurrentValue=true, Flag="ESP_Health", Callback=function(s) ESP.ShowHealth=s    end })
TabESP:CreateToggle({ Name="Head Dot",   CurrentValue=true, Flag="ESP_Head",   Callback=function(s) ESP.ShowHeadDot=s   end })
TabESP:CreateToggle({ Name="Snap Line",  CurrentValue=true, Flag="ESP_Snap",   Callback=function(s) ESP.ShowSnapLine=s  end })
TabESP:CreateToggle({ Name="FOV Circle", CurrentValue=true, Flag="ESP_FOV",
    Callback=function(s) ESP.ShowFOVCircle=s; espFovCircle.Visible=s and ESP.Enabled and not espMuted end })
TabESP:CreateSection("Range")
TabESP:CreateSlider({ Name="Max Distance", Range={100,10000}, Increment=100, CurrentValue=5000, Suffix="st", Flag="ESP_MaxDist",
    Callback=function(v) ESP.MaxDistance=v end })
TabESP:CreateSlider({ Name="FOV Radius",   Range={30,400},    Increment=10,  CurrentValue=120,  Suffix="px", Flag="ESP_FOVRad",
    Callback=function(v) ESP.FOVRadius=v; espFovCircle.Radius=v end })
TabESP:CreateSlider({ Name="Warn Dist",    Range={10,300},    Increment=5,   CurrentValue=50,   Suffix="st", Flag="ESP_Warn",
    Callback=function(v) ESP.WarnDistance=v end })

TabESPC:CreateSection("Players")
TabESPC:CreateColorPicker({ Name="Player Color", Color=ESP.PlayerColor, Flag="ESP_PlColor",
    Callback=function(c) ESP.PlayerColor=c end })
TabESPC:CreateToggle({ Name="Player RGB", CurrentValue=false, Flag="ESP_PlRGB",
    Callback=function(s) ESP.PlayerRGB=s end })
TabESPC:CreateSlider({ Name="Player RGB Speed", Range={0.1,5}, Increment=0.1, CurrentValue=1, Flag="ESP_PlRGBSpd",
    Callback=function(v) ESP.PlayerRGBSpeed=v end })
TabESPC:CreateSection("NPCs")
TabESPC:CreateColorPicker({ Name="NPC Color", Color=ESP.NPCColor, Flag="ESP_NPCColor",
    Callback=function(c) ESP.NPCColor=c end })
TabESPC:CreateToggle({ Name="NPC RGB", CurrentValue=false, Flag="ESP_NPCRGB",
    Callback=function(s) ESP.NPCRGB=s end })
TabESPC:CreateSlider({ Name="NPC RGB Speed", Range={0.1,5}, Increment=0.1, CurrentValue=1, Flag="ESP_NPCRGBSpd",
    Callback=function(v) ESP.NPCRGBSpeed=v end })
TabESPC:CreateSection("Warn")
TabESPC:CreateColorPicker({ Name="Close Enemy Color", Color=ESP.WarnColor, Flag="ESP_WarnColor",
    Callback=function(c) ESP.WarnColor=c end })

-- ════════════════════ TAB: LOOT ═══════════════════════════════════════════════
local TabLoot   = Window:CreateTab("Loot",    4483362458)
local TabLootF  = Window:CreateTab("LootFlt", 4483362458)

TabLoot:CreateSection("General")
TabLoot:CreateToggle({ Name="Enable Loot ESP", CurrentValue=true, Flag="Loot_On",
    Callback=function(s) CFG.LootEnabled=s end })
TabLoot:CreateSection("Range")
TabLoot:CreateSlider({ Name="Max Distance", Range={50,1000}, Increment=25, CurrentValue=300, Suffix="m", Flag="Loot_Dist",
    Callback=function(v) CFG.LootMaxDist=v end })
TabLoot:CreateSlider({ Name="Max Visible", Range={5,200}, Increment=5, CurrentValue=60, Flag="Loot_MaxV",
    Callback=function(v) CFG.MaxLootVisible=v end })
TabLoot:CreateSlider({ Name="Min Price (Drops)", Range={0,10000}, Increment=100, CurrentValue=0, Flag="Loot_MinVal",
    Callback=function(v) CFG.MinValue=v end })
TabLoot:CreateSection("Visuals")
TabLoot:CreateSlider({ Name="Dot Radius",    Range={2,16}, Increment=1, CurrentValue=5,  Flag="Loot_Rad",
    Callback=function(v) CFG.LootDotRadius=v  end })
TabLoot:CreateSlider({ Name="Text Near",     Range={7,22}, Increment=1, CurrentValue=13, Flag="Loot_TNear",
    Callback=function(v) CFG.LootTextNear=v   end })
TabLoot:CreateSlider({ Name="Text Far",      Range={5,18}, Increment=1, CurrentValue=9,  Flag="Loot_TFar",
    Callback=function(v) CFG.LootTextFar=v    end })
TabLoot:CreateToggle({ Name="Off-screen Arrows", CurrentValue=true, Flag="Loot_Arrows",
    Callback=function(s) CFG.ShowArrows=s end })

TabLootF:CreateSection("Types")
TabLootF:CreateToggle({ Name="Containers",  CurrentValue=true, Flag="LF_Cont",   Callback=function(s) CFG.ShowContainers=s end })
TabLootF:CreateToggle({ Name="Corpses",     CurrentValue=true, Flag="LF_Corps",  Callback=function(s) CFG.ShowCorpses=s    end })
TabLootF:CreateToggle({ Name="Drops",       CurrentValue=true, Flag="LF_Drops",  Callback=function(s) CFG.ShowDrops=s      end })
TabLootF:CreateToggle({ Name="Exits",       CurrentValue=true, Flag="LF_Exits",  Callback=function(s) CFG.ShowExits=s      end })
TabLootF:CreateToggle({ Name="Quests",      CurrentValue=true, Flag="LF_Quests", Callback=function(s) CFG.ShowQuests=s     end })
TabLootF:CreateSection("Categories")
TabLootF:CreateToggle({ Name="Military — Yellow",CurrentValue=true, Flag="LF_Mil", Callback=function(s) CFG.ShowMilitary=s end })
TabLootF:CreateToggle({ Name="Medical — Green",  CurrentValue=true, Flag="LF_Med", Callback=function(s) CFG.ShowMedical=s  end })
TabLootF:CreateToggle({ Name="Hidden — Red",     CurrentValue=true, Flag="LF_Hid", Callback=function(s) CFG.ShowHidden=s   end })
TabLootF:CreateToggle({ Name="Remove on Open",   CurrentValue=true, Flag="LF_RmO", Callback=function(s) CFG.RemoveWhenOpened=s end })

-- ════════════════════ TAB: VISUALS (Crosshair + Fullbright) ══════════════════
local TabVis = Window:CreateTab("Visual", 4483362458)

TabVis:CreateSection("Прицел")
TabVis:CreateToggle({ Name="Включить прицел", CurrentValue=true, Flag="V_Cross",
    Callback=function(v) CROSS.enabled=v; applyCrosshair() end })
TabVis:CreateDropdown({ Name="Стиль", Options={"Точка","Крест","Крест + Точка","T-образный"},
    CurrentOption={"Точка"}, Flag="V_CrossStyle",
    Callback=function(opt)
        local o=type(opt)=="table" and opt[1] or opt
        local map={["Точка"]="Dot",["Крест"]="Cross",["Крест + Точка"]="CrossDot",["T-образный"]="T"}
        CROSS.style=map[o] or "Dot"; applyCrosshair()
    end })
TabVis:CreateColorPicker({ Name="Цвет прицела", Color=CROSS.color, Flag="V_CrossCol",
    Callback=function(c) CROSS.color=c; applyCrosshair() end })
TabVis:CreateToggle({ Name="Обводка", CurrentValue=true, Flag="V_CrossOut",
    Callback=function(v) CROSS.outline=v; applyCrosshair() end })
TabVis:CreateSlider({ Name="Толщина", Range={1,8}, Increment=1, CurrentValue=2, Flag="V_CrossThick",
    Callback=function(v) CROSS.thick=v; applyCrosshair() end })
TabVis:CreateSlider({ Name="Длина луча", Range={2,30}, Increment=1, CurrentValue=8, Flag="V_CrossLen",
    Callback=function(v) CROSS.len=v; applyCrosshair() end })
TabVis:CreateSlider({ Name="Зазор", Range={0,20}, Increment=1, CurrentValue=4, Flag="V_CrossGap",
    Callback=function(v) CROSS.gap=v; applyCrosshair() end })
TabVis:CreateSlider({ Name="Непрозрачность %", Range={10,100}, Increment=5, CurrentValue=100, Suffix="%", Flag="V_CrossOp",
    Callback=function(v) CROSS.opacity=v/100; applyCrosshair() end })

TabVis:CreateSection("Быстрые пресеты")
TabVis:CreateButton({ Name="Dot (компактный)", Callback=function()
    CROSS.style="Dot"; CROSS.thick=3; CROSS.gap=0; CROSS.len=8; CROSS.opacity=1; applyCrosshair()
    Rayfield:Notify({Title="Прицел",Content="Пресет: Точка",Duration=1.5}) end })
TabVis:CreateButton({ Name="Крест (тактический)", Callback=function()
    CROSS.style="CrossDot"; CROSS.thick=1; CROSS.gap=3; CROSS.len=10; CROSS.opacity=1; applyCrosshair()
    Rayfield:Notify({Title="Прицел",Content="Пресет: Тактический крест",Duration=1.5}) end })

TabVis:CreateSection("Fullbright / Погода")
TabVis:CreateToggle({ Name="Fullbright", CurrentValue=false, Flag="V_FB",
    Callback=function(v)
        LIGHT.fullbright=v
        if v then LIGHT.savedShadows=Lighting.GlobalShadows; LIGHT.weatherOverride=false
        else Lighting.GlobalShadows=LIGHT.savedShadows end
    end })
TabVis:CreateToggle({ Name="Удерживать погоду", CurrentValue=false, Flag="V_Weather",
    Callback=function(v)
        LIGHT.weatherOverride=v
        if v then
            LIGHT.targetClock=Lighting.ClockTime; LIGHT.targetBrightness=Lighting.Brightness
            LIGHT.targetFogEnd=Lighting.FogEnd; LIGHT.targetAmbient=Lighting.Ambient
            LIGHT.targetOutdoor=Lighting.OutdoorAmbient
        end
    end })
TabVis:CreateSlider({ Name="Час", Range={0,24}, Increment=0.5, CurrentValue=14, Suffix=" ч", Flag="V_Clock",
    Callback=function(v) LIGHT.targetClock=v; LIGHT.weatherOverride=true; Lighting.ClockTime=v end })
TabVis:CreateSlider({ Name="Яркость", Range={0,5}, Increment=0.1, CurrentValue=2, Flag="V_Bright",
    Callback=function(v) LIGHT.targetBrightness=v; LIGHT.weatherOverride=true; Lighting.Brightness=v end })
TabVis:CreateSlider({ Name="Туман", Range={0,100000}, Increment=500, CurrentValue=100000, Suffix="m", Flag="V_Fog",
    Callback=function(v) LIGHT.targetFogEnd=v; LIGHT.weatherOverride=true; Lighting.FogEnd=v end })
TabVis:CreateButton({ Name="⟳ Сбросить погоду", Callback=function()
    LIGHT.weatherOverride=false; LIGHT.fullbright=false; Lighting.GlobalShadows=LIGHT.savedShadows
    Rayfield:Notify({Title="Погода",Content="Сервер вернул управление",Duration=2}) end })

-- ════════════════════ TAB: SAFETY ════════════════════════════════════════════
local TabSafe = Window:CreateTab("Safety", 4483362458)
TabSafe:CreateSection("UAC notes")
TabSafe:CreateLabel("WalkSpeed/JumpPower: не тронуты.")
TabSafe:CreateLabel("A1/A2/A3 Attributes: не читаются.")
TabSafe:CreateLabel("Camera delta: easing+gaussian+reaction+micro+angleclamp.")
TabSafe:CreateLabel("TargetPart=UpperTorso тише Head (сигнатура аима).")
TabSafe:CreateLabel("Fire pause: пауза после тапа (мобиль) разрывает корр.")
TabSafe:CreateLabel("Смерть цели: мгновенный сброс через Humanoid.Died.")
TabSafe:CreateLabel("Delta Executor Android: 'Could be detected' (WEAO).")
TabSafe:CreateSection("Сброс")
TabSafe:CreateButton({ Name="Reset Aim to safe defaults", Callback=function()
    AIM.SmoothBase=0.16; AIM.SmoothJitter=0.04; AIM.EaseInfluence=0.70
    AIM.AdaptiveSmooth=true; AIM.AdaptiveMin=0.55
    AIM.FOV=90; AIM.MaxDistance=280; AIM.TargetPart="UpperTorso"
    AIM.MaxAcquisitionAngle=60; AIM.MaxAnglePerFrame=4.5
    AIM.LeadEnabled=true; AIM.LeadFactor=0.10
    AIM.ReactionDelayMin=0.09; AIM.ReactionDelayMax=0.18
    AIM.MicroCorrectionChance=0.25; AIM.FirePauseEnabled=true
    AIM.FirePauseMin=0.05; AIM.FirePauseMax=0.10
    AIM.WallCheckRate=0.22; AIM.ScanRate=0.08
    AIM.TeamCheck=true; AIM.WallCheck=true
    AIM.AimPlayers=true; AIM.AimBots=true
    aimClearTarget(); AIM._w2sCache={}
    Rayfield:Notify({Title="Aim",Content="Safe defaults restored",Duration=3})
end })

Rayfield:Notify({
    Title   = "Suite v1.0",
    Content = "Aim · ESP · Loot · Crosshair · Fullbright — loaded.",
    Duration = 5,
})
