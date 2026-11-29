-- ═══════════════════════════════════════════════════════════════════════════
-- PROJECT DELTA — FULL MEGA SUITE (v2.5 FIXED 1:1)
-- Aim · Player ESP · Loot ESP · Crosshair · Fullbright · Weather
-- UAC-Aware: no movement, no attribute reads, smooth aim
-- olliE's bench
--
-- FIXES over the previous merged:
--   [AIM] easeInOut cubic + _easeT progress tracker restored
--   [AIM] dt-normalised alpha: 1-(1-base60)^(dt*60) restored
--   [AIM] Predictive lead (velocity EMA) restored
--   [AIM] AdaptiveSmooth distance multiplier restored
--   [AIM] MaxAnglePerFrame clamp restored
--   [AIM] Wall check: target character excluded from raycast
--   [AIM] ExtraTab (Adaptive/Lead/FirePause/MaxAngle) restored
--   [AIM] SafetyTab + Reset button restored
--   [ESP] drawingsMuted / Rayfield ghost fix restored
--   [ESP] OnTeleport clearAllESP + reconnect restored
--   [ESP] connectRender / renderConn pattern restored
--   [LOOT] safeCall with throttled warn (lastErrWarn) restored
--   [LOOT] pcall guards inside hookContainerAttrs restored
--   [LOOT] lastLoot/LOOT_INT timer restored (replaces tick()%0.45)
--   [VIS] ClockTime Increment 0.1 (was 0.5)
--   [VIS] Notify in crosshair presets restored
-- ═══════════════════════════════════════════════════════════════════════════

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Rayfield   = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local RS         = game:GetService("ReplicatedStorage")
local UIS        = game:GetService("UserInputService")
local LP         = Players.LocalPlayer
local D          = Drawing

if not D then warn("[LootESP] Drawing API unavailable"); return end

local FONT = 2
pcall(function()
    if Drawing.Fonts.Plex then FONT = Drawing.Fonts.Plex
    elseif Drawing.Fonts.Monospace then FONT = Drawing.Fonts.Monospace
    elseif Drawing.Fonts.UI then FONT = Drawing.Fonts.UI end
end)

local CIRCLE_OK = pcall(function() local c = D.new("Circle"); c.Filled = true; c:Destroy() end)

-- ═══════════════════════════════════════════════════════════════════════════
-- SHARED UTILS
-- ═══════════════════════════════════════════════════════════════════════════
local function safe(fn, ...) local ok, err = pcall(fn, ...); if not ok then warn("[Suite] " .. tostring(err)) end; return ok end

local function getHealthColor(ratio)
    ratio = math.clamp(ratio, 0, 1)
    if ratio > 0.5 then return Color3.new(1 - (ratio - 0.5) * 2, 1, 0) else return Color3.new(1, ratio * 2, 0) end
end

local function rnd(a, b) return a + math.random() * (b - a) end

local function gaussRnd(a, b)
    local s = 0; for _ = 1, 4 do s = s + math.random() end
    local t = (s - 2) / 2; local mid = (a + b) / 2; local half = (b - a) / 2
    return math.clamp(mid + t * half, a, b)
end

-- [FIX] easeInOut cubic — restored from AimV6
local function easeInOut(t)
    t = math.clamp(t, 0, 1)
    return t < 0.5 and (4*t*t*t) or (1 - (-2*t+2)^3 / 2)
end

local FRIENDLY_SET, HOSTILE_SET = {}, {}
do
    local friendly = {"anna","robert","george","tarmo","seryozha","sophia","mihkel","jake","blaze","broker","nurse","boss","designer","uno peacekeeper","uno peacekeepers","peacekeeper","peacekeepers","wastelander","trader","merchant","vendor","shopkeeper","bartender","medic npc","quest"}
    local hostile = {"whisper","dozer","anton","death","mi-24v","scav king","btr-80","griff","grif","highway rat","highway bandit","highway raider","highway marauder","highway sniper","highway guard","wasteland rat","wasteland bandit","wasteland raider","wasteland marauder","wasteland scav","sniper bandit","marksman bandit","sniper","marksman","anton guard","anton's guard","occupant survey team member","occupant survey team","occupant soldier","occupant sniper","occupant elite","occupant guard","occupant officer","uno soldier","uno sniper","uno guard","uno operative","scav","scav soldier","elite scav","alpha scav","scav raider","scav guard","scav boss","raider","bandit","marauder","enforcer","grunt","thug","outlaw","looter","pillager","aggressor"}
    for _, v in ipairs(friendly) do FRIENDLY_SET[v] = true end
    for _, v in ipairs(hostile)  do HOSTILE_SET[v]  = true end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- MODULE 1: SMOOTH AIM (AimV6 — full fidelity)
-- ═══════════════════════════════════════════════════════════════════════════
local AIM = {
    Enabled = false,
    SmoothBase = 0.16, SmoothJitter = 0.04, EaseInfluence = 0.70,
    AdaptiveSmooth = true, AdaptiveMin = 0.55,
    FOV = 90, MaxDistance = 280,
    TargetPart = "UpperTorso", MaxAcquisitionAngle = 60, MaxAnglePerFrame = 4.5,
    AimPlayers = true, AimBots = true,
    LeadEnabled = true, LeadFactor = 0.10,
    TeamCheck = true, WallCheck = true, WallCheckRate = 0.22,
    ScanRate = 0.08, W2SCacheLife = 0.12, W2SCacheGC = 2.00,
    ReactionDelayMin = 0.09, ReactionDelayMax = 0.18, MicroCorrectionChance = 0.25,
    FirePauseEnabled = true, FirePauseMin = 0.05, FirePauseMax = 0.10,
    HoldKey = Enum.KeyCode.E, ShowFOV = true,
    -- internal
    _target = nil, _currentSmooth = 0.16, _reactionUntil = 0,
    _microActive = false, _microUntil = 0,
    _lastWallPart = nil, _lastWallTime = 0, _wallOk = true,
    _lastScan = 0, _scanResult = nil, _w2sCache = {},
    _lastGC = 0, _easeT = 0, _firePauseUntil = 0,
    _diedConn = nil,
    _prevPos = nil, _prevPosTime = 0, _velocity = Vector3.new(),
}

local function angleBetween(cf, pos)
    local dir = (pos - cf.Position).Unit
    return math.deg(math.acos(math.clamp(dir:Dot(cf.LookVector), -1, 1)))
end

local function aimGetW2S(part)
    local now = tick()
    local c = AIM._w2sCache[part]
    if c and (now - c.t) < AIM.W2SCacheLife then return c.screen, c.on end
    local cam = Workspace.CurrentCamera
    if not cam then return Vector2.new(), false end
    local sp = cam:WorldToViewportPoint(part.Position)
    AIM._w2sCache[part] = { screen = Vector2.new(sp.X, sp.Y), on = sp.Z > 0, t = now }
    return Vector2.new(sp.X, sp.Y), sp.Z > 0
end

local function aimGCCache()
    local now = tick(); local life = AIM.W2SCacheLife * 4
    for part, c in pairs(AIM._w2sCache) do if (now - c.t) > life then AIM._w2sCache[part] = nil end end
end

local function aimClearTarget()
    AIM._target = nil; AIM._scanResult = nil; AIM._easeT = 0
    AIM._microActive = false; AIM._prevPos = nil; AIM._velocity = Vector3.new()
    if AIM._diedConn then AIM._diedConn:Disconnect(); AIM._diedConn = nil end
end

local function aimHookDied(part)
    if AIM._diedConn then AIM._diedConn:Disconnect() end
    local char = part.Parent; if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid"); if not hum then return end
    AIM._diedConn = hum.Died:Connect(aimClearTarget)
end

-- isHostileNPC defined later (after ESP section), forward-declared here
local isHostileNPC

local function aimScan()
    local cam = Workspace.CurrentCamera
    local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not cam or not myRoot then return nil end
    local center = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
    local best, bestDist = nil, AIM.FOV
    local candidates = {}

    if AIM.AimPlayers then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP and not (AIM.TeamCheck and plr.Team == LP.Team) then
                local char = plr.Character
                if char and char:FindFirstChildOfClass("Humanoid") then
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health > 0 then
                        local p = char:FindFirstChild(AIM.TargetPart)
                        if p then table.insert(candidates, p) end
                    end
                end
            end
        end
    end
    if AIM.AimBots and isHostileNPC then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") and isHostileNPC(obj) then
                local p = obj:FindFirstChild(AIM.TargetPart) or obj:FindFirstChild("Head")
                if p then table.insert(candidates, p) end
            end
        end
    end

    for _, part in ipairs(candidates) do
        if (part.Position - myRoot.Position).Magnitude <= AIM.MaxDistance then
            if angleBetween(cam.CFrame, part.Position) <= AIM.MaxAcquisitionAngle then
                local screen, on = aimGetW2S(part)
                if on then
                    local dist = (center - screen).Magnitude
                    if dist < bestDist then bestDist = dist; best = part end
                end
            end
        end
    end
    return best
end

local function aimVisible(part)
    if not AIM.WallCheck then return true end
    local now = tick()
    if part == AIM._lastWallPart and (now - AIM._lastWallTime) < AIM.WallCheckRate then return AIM._wallOk end
    local cam = Workspace.CurrentCamera; if not cam then return false end
    -- [FIX] exclude both player char AND target char from raycast
    local excl = { LP.Character }
    local tc = part.Parent
    if tc and tc:IsA("Model") then table.insert(excl, tc) end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = excl
    local hit = Workspace:Raycast(cam.CFrame.Position, part.Position - cam.CFrame.Position, params)
    local ok = (hit == nil)
    AIM._lastWallPart, AIM._lastWallTime, AIM._wallOk = part, now, ok
    return ok
end

UIS.InputBegan:Connect(function(input, gpe)
    if gpe or not AIM.FirePauseEnabled then return end
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        AIM._firePauseUntil = tick() + rnd(AIM.FirePauseMin, AIM.FirePauseMax)
    end
end)

local aimCircle = D.new("Circle")
aimCircle.Thickness, aimCircle.Filled, aimCircle.Color = 1, false, Color3.fromRGB(0, 220, 90)
aimCircle.NumSides, aimCircle.Visible = 36, false

RunService.RenderStepped:Connect(function(dt)
    local cam = Workspace.CurrentCamera; if not cam then return end
    if AIM.ShowFOV then
        aimCircle.Position = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
        aimCircle.Radius, aimCircle.Visible = AIM.FOV, true
    else
        aimCircle.Visible = false
    end

    local now = tick()

    -- GC W2S cache
    if (now - AIM._lastGC) > AIM.W2SCacheGC then aimGCCache(); AIM._lastGC = now end

    if not AIM.Enabled or not UIS:IsKeyDown(AIM.HoldKey) then
        aimClearTarget(); AIM._reactionUntil = 0; return
    end

    -- throttled scan
    if (now - AIM._lastScan) >= AIM.ScanRate then
        AIM._scanResult = aimScan(); AIM._lastScan = now
    end

    local target = AIM._scanResult
    if not target then aimClearTarget(); return end

    if target ~= AIM._target then
        aimClearTarget()
        AIM._target = target
        AIM._currentSmooth = AIM.SmoothBase + rnd(-AIM.SmoothJitter, AIM.SmoothJitter)
        AIM._reactionUntil = now + gaussRnd(AIM.ReactionDelayMin, AIM.ReactionDelayMax)
        aimHookDied(target)
    end

    if now < AIM._reactionUntil then return end
    if now < AIM._firePauseUntil then return end
    if not aimVisible(target) then AIM._easeT = 0; return end

    -- [FIX] velocity tracker (EMA α=0.3) — restored from AimV6
    local curPos = target.Position
    if AIM._prevPos and dt > 0 then
        local elapsed = now - AIM._prevPosTime
        if elapsed > 0 and elapsed < 0.5 then
            local rawVel = (curPos - AIM._prevPos) / elapsed
            AIM._velocity = AIM._velocity:Lerp(rawVel, 0.30)
        end
    end
    AIM._prevPos = curPos; AIM._prevPosTime = now

    -- [FIX] predictive lead — restored from AimV6
    local aimPos = curPos
    if AIM.LeadEnabled then
        aimPos = curPos + AIM._velocity * AIM.LeadFactor
    end

    -- micro-correction
    if not AIM._microActive and math.random() < AIM.MicroCorrectionChance then
        AIM._microActive = true; AIM._microUntil = now + rnd(0.06, 0.13)
    end

    -- [FIX] dt-normalised base60 — restored from AimV6
    local base60 = math.clamp(AIM._currentSmooth, 0.06, 0.22)

    -- [FIX] AdaptiveSmooth distance multiplier — restored from AimV6
    if AIM.AdaptiveSmooth then
        local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if myRoot then
            local dist3d = (curPos - myRoot.Position).Magnitude
            local t = math.clamp(dist3d / AIM.MaxDistance, 0, 1)
            local mult = 1 - t * (1 - AIM.AdaptiveMin)
            base60 = base60 * mult
        end
    end

    -- [FIX] dt-normalised alpha — restored from AimV6
    local alpha = 1 - (1 - base60) ^ (dt * 60)

    -- [FIX] easeInOut via _easeT progress tracker — restored from AimV6
    AIM._easeT = math.clamp(AIM._easeT + dt * 1.4, 0, 1)
    local easeFactor = easeInOut(AIM._easeT)
    local easedAlpha = alpha * (1 - AIM.EaseInfluence) + (alpha * easeFactor) * AIM.EaseInfluence

    -- gaussian jitter
    easedAlpha = easedAlpha + gaussRnd(-0.013, 0.013)
    easedAlpha = math.clamp(easedAlpha, 0.04, 0.24)

    if AIM._microActive then
        if now < AIM._microUntil then easedAlpha = easedAlpha * rnd(0.48, 0.78)
        else AIM._microActive = false end
    end

    -- [FIX] MaxAnglePerFrame clamp — restored from AimV6
    local currentAngle = angleBetween(cam.CFrame, aimPos)
    if currentAngle > AIM.MaxAnglePerFrame then
        local maxAlpha = AIM.MaxAnglePerFrame / currentAngle
        easedAlpha = math.min(easedAlpha, maxAlpha)
    end

    local goal = CFrame.new(cam.CFrame.Position, aimPos)
    cam.CFrame = cam.CFrame:Lerp(goal, easedAlpha)
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- MODULE 2: PLAYER ESP (espPlayerBotV1 — full fidelity)
-- ═══════════════════════════════════════════════════════════════════════════
local ESP = {
    Enabled = false, ShowPlayers = true, ShowNPCs = true, ShowBox = true, ShowLine = true,
    ShowName = true, ShowDistance = true, ShowHealth = true, ShowHeadDot = true,
    ShowSnapLine = true, ShowFOVCircle = true,
    FOVRadius = 120, MaxDistance = 5000, BoxScaling = true, BaseBoxWidth = 40, BaseBoxHeight = 70,
    WarnDistance = 50, WarnColor = Color3.fromRGB(255, 0, 0),
    NameBackground = true, NameBgColor = Color3.fromRGB(0, 0, 0), NameBgTransparency = 0.5, NameBgPadding = 3,
    PlayerColor = Color3.fromRGB(0, 255, 127), PlayerRGB = false, PlayerRGBSpeed = 1,
    NPCColor = Color3.fromRGB(255, 165, 0), NPCRGB = false, NPCRGBSpeed = 1,
}

local ESPDrawings = {}
local AIZonesCache = {}
local espPlayerHue, espNPCHue = 0, 0
local espZoneTimer, ESP_ZONE_REFRESH = 0, 10
local espPendingRefresh = false

-- [FIX] ghost fix state — restored from espPlayerBotV1
local RAYFIELD_ANIM_TIME = 0.35
local drawingsMuted = false

local espFovCircle = D.new("Circle")
espFovCircle.Thickness, espFovCircle.Filled = 1, false
espFovCircle.Color, espFovCircle.Radius, espFovCircle.Visible = Color3.fromRGB(255, 255, 255), ESP.FOVRadius, false

local espSnapLine = D.new("Line")
espSnapLine.Thickness, espSnapLine.Color, espSnapLine.Visible = 1, Color3.fromRGB(255, 50, 50), false

local function espNewDraw(class, props)
    local obj = D.new(class); for k, v in pairs(props) do obj[k] = v end; return obj
end

-- isHostileNPC — shared between ESP and AIM bot scan
isHostileNPC = function(character)
    if not character or not character:FindFirstChildOfClass("Humanoid") then return false end
    if Players:GetPlayerFromCharacter(character) then return false end
    local lname = character.Name:lower()
    if FRIENDLY_SET[lname] then return false end
    if HOSTILE_SET[lname]  then return true  end
    for k in pairs(FRIENDLY_SET) do if lname:find(k, 1, true) then return false end end
    for k in pairs(HOSTILE_SET)  do if lname:find(k, 1, true) then return true  end end
    for zone in pairs(AIZonesCache) do
        if typeof(zone) == "Instance" and zone:IsA("Model") and character:IsDescendantOf(zone) then return true end
    end
    return true
end

local function refreshAIZones()
    AIZonesCache = {}; local found = false
    for _, obj in ipairs(Workspace:GetChildren()) do
        local n = obj.Name:lower()
        if n:find("aizone") or n:find("ai_zone") or n:find("aizones") or n:find("npc") then
            AIZonesCache[obj] = true; found = true
        end
    end
    if not found then
        for _, obj in ipairs(Workspace:GetChildren()) do
            if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") and not Players:GetPlayerFromCharacter(obj) then
                AIZonesCache[obj] = true
            end
        end
    end
end

local function resolveDisplayName(character, isPlayer)
    if isPlayer then local plr = Players:GetPlayerFromCharacter(character); return plr and plr.DisplayName or character.Name end
    local bb = character:FindFirstChildOfClass("BillboardGui")
    if bb then
        for _, v in pairs(bb:GetDescendants()) do
            if v:IsA("TextLabel") and #v.Text > 0 and v.Text ~= " " then return v.Text end
        end
    end
    return character.Name
end

-- [FIX] muteDrawings — restored from espPlayerBotV1
local function muteDrawings(mute)
    drawingsMuted = mute
    if mute then
        for _, entry in pairs(ESPDrawings) do
            for i = 1, #entry.drawList do entry.drawList[i].Visible = false end
        end
        espFovCircle.Visible = false; espSnapLine.Visible = false
    end
end

local function createESPFor(character, isPlayer)
    if not character or not character:FindFirstChild("HumanoidRootPart") or ESPDrawings[character] then return end
    if isPlayer and Players:GetPlayerFromCharacter(character) == LP then return end
    local base = isPlayer and ESP.PlayerColor or ESP.NPCColor
    local Box      = espNewDraw("Square", {Thickness=1,Filled=false,Color=base,Visible=false})
    local Line     = espNewDraw("Line",   {Thickness=1,Color=base,Visible=false})
    local NameBg   = espNewDraw("Square", {Thickness=0,Filled=true,Color=ESP.NameBgColor,Transparency=ESP.NameBgTransparency,Visible=false})
    local NameText = espNewDraw("Text",   {Size=14,Center=true,Outline=true,Color=base,Visible=false})
    local DistText = espNewDraw("Text",   {Size=12,Center=true,Outline=true,Color=base,Visible=false})
    local HealthBg = espNewDraw("Square", {Thickness=1,Filled=true,Color=Color3.fromRGB(20,20,20),Visible=false})
    local HealthBar= espNewDraw("Square", {Thickness=0,Filled=true,Color=Color3.fromRGB(0,255,0),Visible=false})
    local HeadDot  = espNewDraw("Circle", {Thickness=1,Filled=true,Color=base,Radius=4,Visible=false})
    ESPDrawings[character] = {
        IsPlayer = isPlayer, LastTW = 0, LastTH = 0,
        DisplayName = resolveDisplayName(character, isPlayer),
        Box=Box, Line=Line, NameBg=NameBg, NameText=NameText,
        DistText=DistText, HealthBg=HealthBg, HealthBar=HealthBar, HeadDot=HeadDot,
        drawList = {Box, Line, NameBg, NameText, DistText, HealthBg, HealthBar, HeadDot},
    }
end

local function removeESPFor(character)
    local entry = ESPDrawings[character]; if not entry then return end
    for i = 1, #entry.drawList do pcall(function() entry.drawList[i]:Remove() end) end
    ESPDrawings[character] = nil
end

local function clearAllESP()
    local chars = {}; for char in pairs(ESPDrawings) do chars[#chars+1] = char end
    for _, char in ipairs(chars) do removeESPFor(char) end
    espFovCircle.Visible = false; espSnapLine.Visible = false
end

local function updateESP(dt)
    if not ESP.Enabled or drawingsMuted then return end  -- [FIX] drawingsMuted guard
    espZoneTimer = espZoneTimer + dt
    if espZoneTimer >= ESP_ZONE_REFRESH then espZoneTimer = 0; refreshAIZones() end
    local cam = Workspace.CurrentCamera
    local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not cam or not myRoot then return end
    local vpX, vpY = cam.ViewportSize.X, cam.ViewportSize.Y
    local vpCX, vpCY = vpX / 2, vpY / 2

    if ESP.PlayerRGB then espPlayerHue = (espPlayerHue + ESP.PlayerRGBSpeed * 0.01) % 1 end
    if ESP.NPCRGB   then espNPCHue    = (espNPCHue    + ESP.NPCRGBSpeed     * 0.01) % 1 end
    local playerColor = ESP.PlayerRGB and Color3.fromHSV(espPlayerHue, 1, 1) or ESP.PlayerColor
    local npcColor    = ESP.NPCRGB    and Color3.fromHSV(espNPCHue,    1, 1) or ESP.NPCColor
    local pad = ESP.NameBgPadding; local gap = 4

    espFovCircle.Visible = ESP.ShowFOVCircle and not drawingsMuted
    if ESP.ShowFOVCircle then espFovCircle.Position = Vector2.new(vpCX, vpCY); espFovCircle.Radius = ESP.FOVRadius end
    local snapDist, snapTo = math.huge, nil
    local myPos = myRoot.Position

    for character, entry in pairs(ESPDrawings) do
        local root = character:FindFirstChild("HumanoidRootPart")
        local hum  = character:FindFirstChildOfClass("Humanoid")
        local head = character:FindFirstChild("Head")
        local dl   = entry.drawList
        if not root or not hum or hum.Health <= 0 then for i=1,#dl do dl[i].Visible=false end; continue end
        local dist3d = (root.Position - myPos).Magnitude
        if dist3d > ESP.MaxDistance then for i=1,#dl do dl[i].Visible=false end; continue end

        local topWorld = (head and head.Position or root.Position) + Vector3.new(0, 0.6, 0)
        local botWorld = root.Position - Vector3.new(0, 2.9, 0)
        local topV3  = cam:WorldToViewportPoint(topWorld)
        local botV3  = cam:WorldToViewportPoint(botWorld)
        local headV3 = cam:WorldToViewportPoint(head and head.Position or topWorld)
        if topV3.Z <= 0 or botV3.Z <= 0 then for i=1,#dl do dl[i].Visible=false end; continue end

        local height  = math.abs(topV3.Y - botV3.Y); local width = height * 0.5
        local topY    = math.min(topV3.Y, botV3.Y);  local centerX = (topV3.X + botV3.X) / 2
        if not ESP.BoxScaling then height=ESP.BaseBoxHeight; width=ESP.BaseBoxWidth; topY=topV3.Y-height/2 end
        if height < 12 then local scale=12/math.max(height,0.001); height=height*scale; width=width*scale; topY=topV3.Y-height/2 end
        local curColor = (dist3d <= ESP.WarnDistance) and ESP.WarnColor or (entry.IsPlayer and playerColor or npcColor)

        entry.Box.Visible = ESP.ShowBox
        if ESP.ShowBox then entry.Box.Size=Vector2.new(width,height); entry.Box.Position=Vector2.new(centerX-width/2,topY); entry.Box.Color=curColor end
        entry.Line.Visible = ESP.ShowLine
        if ESP.ShowLine then entry.Line.From=Vector2.new(vpCX,vpY); entry.Line.To=Vector2.new(centerX,topY+height); entry.Line.Color=curColor end
        entry.HeadDot.Visible = ESP.ShowHeadDot
        if ESP.ShowHeadDot then entry.HeadDot.Position=Vector2.new(headV3.X,headV3.Y); entry.HeadDot.Color=curColor; entry.HeadDot.Radius=math.clamp(width*0.18,2,6) end

        local nt = entry.NameText; nt.Size=14; nt.Text=entry.DisplayName; nt.Color=curColor
        local tb = nt.TextBounds
        if tb and tb.X>0 and tb.Y>0 then entry.LastTW,entry.LastTH=tb.X,tb.Y
        elseif entry.LastTW==0 then entry.LastTW,entry.LastTH=#entry.DisplayName*8.4,14 end
        local bgW,bgH = entry.LastTW+pad*2, entry.LastTH+pad*2
        local plateTopY = topY - gap - bgH
        entry.NameBg.Visible = ESP.ShowName and ESP.NameBackground
        if entry.NameBg.Visible then entry.NameBg.Size=Vector2.new(bgW,bgH); entry.NameBg.Position=Vector2.new(centerX-bgW/2,plateTopY); entry.NameBg.Color=ESP.NameBgColor; entry.NameBg.Transparency=ESP.NameBgTransparency end
        nt.Visible = ESP.ShowName
        if ESP.ShowName then nt.Position=Vector2.new(centerX, plateTopY+bgH/2-entry.LastTH/2+entry.LastTH*0.1) end

        entry.DistText.Visible = ESP.ShowDistance
        if ESP.ShowDistance then entry.DistText.Text=string.format("[%d studs]",math.floor(dist3d)); entry.DistText.Position=Vector2.new(centerX,topY+height+gap); entry.DistText.Color=curColor end

        entry.HealthBg.Visible, entry.HealthBar.Visible = ESP.ShowHealth, ESP.ShowHealth
        if ESP.ShowHealth then
            local ratio = hum.MaxHealth>0 and hum.Health/hum.MaxHealth or 0
            local barX  = centerX-width/2-6
            entry.HealthBg.Size=Vector2.new(5,height+2); entry.HealthBg.Position=Vector2.new(barX-1,topY-1)
            entry.HealthBar.Size=Vector2.new(3,height*ratio); entry.HealthBar.Position=Vector2.new(barX,topY+height*(1-ratio))
            entry.HealthBar.Color=getHealthColor(ratio)
        end

        if ESP.ShowSnapLine then
            local sx,sy = centerX-vpCX, (topY+height/2)-vpCY
            if math.sqrt(sx*sx+sy*sy) < ESP.FOVRadius and dist3d < snapDist then
                snapDist=dist3d; snapTo=Vector2.new(centerX,topY+height/2)
            end
        end
    end
    espSnapLine.Visible = ESP.ShowSnapLine and snapTo ~= nil and not drawingsMuted
    if espSnapLine.Visible then espSnapLine.From=Vector2.new(vpCX,vpCY); espSnapLine.To=snapTo end
end

local function scanNPCs()
    for zone in pairs(AIZonesCache) do
        if typeof(zone) == "Instance" and zone:IsA("Model") then
            for _, desc in pairs(zone:GetDescendants()) do
                if desc:IsA("Model") and not ESPDrawings[desc] and desc:FindFirstChildOfClass("Humanoid") and isHostileNPC(desc) then
                    safe(createESPFor, desc, false)
                end
            end
        end
    end
    for _, obj in pairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and not ESPDrawings[obj] and obj:FindFirstChildOfClass("Humanoid") and isHostileNPC(obj) then
            safe(createESPFor, obj, false)
        end
    end
end

local function removeByFilter(filterFn)
    local toRemove = {}
    for char, entry in pairs(ESPDrawings) do if filterFn(entry) then toRemove[#toRemove+1] = char end end
    for _, char in ipairs(toRemove) do removeESPFor(char) end
end

local function refreshTargets()
    refreshAIZones()
    if ESP.ShowPlayers then
        for _, plr in pairs(Players:GetPlayers()) do
            if plr ~= LP and plr.Character then safe(createESPFor, plr.Character, true) end
        end
    else removeByFilter(function(e) return e.IsPlayer end) end
    if ESP.ShowNPCs then scanNPCs() else removeByFilter(function(e) return not e.IsPlayer end) end
end

local function setupPlayer(plr)
    if plr == LP then return end
    plr.CharacterAdded:Connect(function(char)
        task.wait(0.5); if ESP.Enabled and ESP.ShowPlayers then safe(createESPFor, char, true) end
    end)
    if plr.Character then safe(createESPFor, plr.Character, true) end
end

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(plr) if plr.Character then removeESPFor(plr.Character) end end)
for _, plr in pairs(Players:GetPlayers()) do setupPlayer(plr) end

Workspace.DescendantAdded:Connect(function(obj)
    if not ESP.Enabled or not ESP.ShowNPCs then return end
    if obj:IsA("Model") and not ESPDrawings[obj] and obj:FindFirstChildOfClass("Humanoid") and isHostileNPC(obj) then
        if not espPendingRefresh then
            espPendingRefresh = true
            task.delay(0.3, function() espPendingRefresh=false; if ESP.Enabled and ESP.ShowNPCs then safe(createESPFor,obj,false) end end)
        end
    end
end)

Workspace.DescendantRemoving:Connect(function(obj) if obj:IsA("Model") and ESPDrawings[obj] then removeESPFor(obj) end end)

-- [FIX] connectRender / renderConn pattern — restored from espPlayerBotV1
local renderConn = nil
local function connectRender()
    if renderConn then renderConn:Disconnect() end
    renderConn = RunService.RenderStepped:Connect(function(dt) safe(updateESP, dt) end)
end
connectRender()

-- [FIX] OnTeleport — restored from espPlayerBotV1
LP.OnTeleport:Connect(function()
    safe(clearAllESP)
    task.wait(3)
    connectRender()
    if ESP.Enabled then safe(refreshTargets) end
end)

-- [FIX] Rayfield ghost fix — restored from espPlayerBotV1
local function hookRayfieldGui(gui)
    gui:GetPropertyChangedSignal("Enabled"):Connect(function()
        if not gui.Enabled then
            muteDrawings(true)
            task.delay(RAYFIELD_ANIM_TIME, function() muteDrawings(false) end)
        end
    end)
end

local function findAndHookRayfield(parent)
    for _, v in pairs(parent:GetChildren()) do
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); return true end
    end
    return false
end

if not findAndHookRayfield(game:GetService("CoreGui")) and not findAndHookRayfield(LP.PlayerGui) then
    local conn1, conn2
    conn1 = game:GetService("CoreGui").ChildAdded:Connect(function(v)
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); conn1:Disconnect(); if conn2 then conn2:Disconnect() end end
    end)
    conn2 = LP.PlayerGui.ChildAdded:Connect(function(v)
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); conn2:Disconnect(); if conn1 then conn1:Disconnect() end end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- MODULE 3: LOOT ESP (LootEspV1 — full fidelity)
-- ═══════════════════════════════════════════════════════════════════════════
local LOOT = {
    LootEnabled=true, LootMaxDist=300, TextMaxDist=300, MaxLootVisible=60, LootFadeStart=0.70,
    LootTextNear=13, LootTextFar=9, LootDotRadius=5, MinValue=0,
    ShowContainers=true, ShowCorpses=true, ShowDrops=true, ShowExits=true, ShowQuests=true,
    ShowMilitary=true, ShowMedical=true, ShowHidden=true, RemoveWhenOpened=true,
    ShowLootLines=false, ShowArrows=true, ArrowOnlyImportant=true,
    ColMilitary=Color3.fromRGB(255,215,0), ColMedical=Color3.fromRGB(50,255,80),
    ColHidden=Color3.fromRGB(255,45,45),   ColExit=Color3.fromRGB(50,255,80),
    ColQuest=Color3.fromRGB(190,100,255),
}

local HIDDEN_EXACT, HIDDEN_KEYS, MILITARY_EXACT, MILITARY_KEYS, MEDICAL_EXACT, MEDICAL_KEYS = {},{},{},{},{},{}
do
    local function addExact(t, arr) for _, v in ipairs(arr) do t[v] = true end end
    addExact(HIDDEN_EXACT, {"hidden cache","hidden stash","stash","secret cache","buried cache","hidden box","safe","cash register","helix case","organ cooler","serum case","stim box","kgb satchel bag","kgb satchel","weapon harness","rucksack","keychain","gift box","small gift box","medium gift box","large gift box","large abpopa box","large abpopa crate","small abpopa box","small abpopa crate","abpopa box","abpopa crate","pc","computer","computer case","system unit","pc case","server","server rack","hacker computer","laptop","electronics","military supply drop","edf supply drop"})
    addExact(HIDDEN_KEYS, {"hidden","cache","stash","secret","buried","safe","register","helix","organ","serum","stim","kgb satchel","abpopa","gift box","weapon harness","rucksack","keychain","supply drop","military supply","laptop","hacker","server rack","server","pc case","system unit","electronics"})
    addExact(MILITARY_EXACT, {"military box","military crate","large military box","small military box","weapon box","weapon crate","ammo box","ammo crate","grenade crate","grenade box","satchel bag","kgb bag","sports bag","toolbox","tool box","modification station","modification bench","filing cabinet","locker","shipping crate","large shipping crate","small shipping crate","air drop","edf supply","edf supply drop","military supply","arsenal","armory","gun case","rifle case","pistol case","tactical bag","army bag","bench","station"})
    addExact(MILITARY_KEYS, {"military box","military crate","military supply","weapon box","weapon crate","ammo box","ammo crate","grenade crate","grenade box","satchel bag","sports bag","toolbox","tool box","modification station","modification bench","filing cabinet","locker","shipping crate","air drop","edf supply","arsenal","armory","gun case","rifle case","pistol case","tactical bag","army bag"})
    addExact(MEDICAL_EXACT, {"med bag","medical bag","medkit","first aid","first aid kit","crash bag","lunchbox","food crate","ration","provisions","medical supply","pharmacy","fridge","freezer"})
    addExact(MEDICAL_KEYS, {"med bag","medical bag","medkit","first aid","crash bag","lunchbox","food crate","ration","provision","medical supply","pharmacy","fridge","freezer","medical","food","water","heal","health","aid","drink","kitchen","grocery","drug","consumable"})
end

local KNOWN_EXACT = {}
for k in pairs(HIDDEN_EXACT)   do KNOWN_EXACT[k] = true end
for k in pairs(MILITARY_EXACT) do KNOWN_EXACT[k] = true end
for k in pairs(MEDICAL_EXACT)  do KNOWN_EXACT[k] = true end

local function containerCategory(name)
    if not name then return "military" end; local lo = name:lower()
    if HIDDEN_EXACT[lo]   then return "hidden"   end
    if MEDICAL_EXACT[lo]  then return "medical"  end
    if MILITARY_EXACT[lo] then return "military" end
    for _, k in ipairs(HIDDEN_KEYS)   do if lo:find(k,1,true) then return "hidden"   end end
    for _, k in ipairs(MEDICAL_KEYS)  do if lo:find(k,1,true) then return "medical"  end end
    for _, k in ipairs(MILITARY_KEYS) do if lo:find(k,1,true) then return "military" end end
    return "military"
end

local function catColor(cat)
    if cat=="hidden"  then return LOOT.ColHidden  end
    if cat=="medical" then return LOOT.ColMedical  end
    return LOOT.ColMilitary
end

local LootCam; local function refreshLootCam() LootCam = Workspace.CurrentCamera end

local function lootW2S(world)
    if not LootCam then return Vector2.new(), false end
    local sp = LootCam:WorldToViewportPoint(world)
    if sp.Z <= 0 then return Vector2.new(sp.X, sp.Y), false end  -- [FIX] matches LootEspV1 exactly
    return Vector2.new(sp.X, sp.Y), true
end

local function getPos(o)
    if not o or not o.Parent then return nil end
    if o:IsA("Model") then
        local ok, p = pcall(function() return o:GetPivot().Position end)
        if ok and p then return p end
        local b = o:FindFirstChildWhichIsA("BasePart", true); return b and b.Position
    elseif o:IsA("BasePart") then return o.Position end
end

local function cleanName(attr, fallback)
    local s = attr and tostring(attr) or ""
    if s=="" or s=="?" or s:match("^%s*$") then s = fallback or "Unknown" end
    if #s>24 and s:match("^%d+$") then s = fallback or "Unknown" end
    return s
end

local _lootHrpPos = nil
local function refreshLootHRP()
    local char = LP.Character; local hrp = char and char:FindFirstChild("HumanoidRootPart")
    _lootHrpPos = hrp and hrp.Position or nil
end
local function lootDist(pos) if not _lootHrpPos then return 99999 end; return math.round((_lootHrpPos - pos).Magnitude) end

-- [FIX] safeCall with throttled warn — restored from LootEspV1
local lastErrWarn = 0
local function safeCall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and tick() - lastErrWarn > 5 then
        lastErrWarn = tick(); warn("[LootESP] " .. tostring(err))
    end
end

local ItemsListCache = nil
local function getItemsList()
    if not ItemsListCache or not ItemsListCache.Parent then ItemsListCache = RS:FindFirstChild("ItemsList") end
    return ItemsListCache
end

local LootCache, LootDraw = {}, {}
local WatchedContainers, WatchedCorpses, AttrConns, PromptConns = {},{},{},{}
local OpenedContainers = setmetatable({}, {__mode="k"})
local PlayerOpened     = setmetatable({}, {__mode="k"})
local lastWatchClean, WATCH_CLEAN_INT = 0, 4

local function killDraw(obj)
    local d = LootDraw[obj]; if not d then return end
    for _, key in ipairs({"circle","ring","lbl","bg","line","arrow","arrowBg"}) do
        if d[key] then pcall(function() d[key].obj:Destroy() end) end
    end
    LootDraw[obj] = nil
end
local function killDrawDead() for obj in pairs(LootDraw) do if not LootCache[obj] then killDraw(obj) end end end
local function purgeContainer(obj, markOpened)
    if not obj then return end
    if markOpened then OpenedContainers[obj] = true end
    PlayerOpened[obj], LootCache[obj] = nil, nil; killDraw(obj)
end

local function hookPrompt(c)
    if PromptConns[c] and #PromptConns[c] > 0 then return end
    local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        pcall(function()  -- [FIX] pcall guard restored
            if not PromptConns[c] then PromptConns[c] = {} end
            table.insert(PromptConns[c], prompt.PromptTriggered:Connect(function() PlayerOpened[c]=true; purgeContainer(c,true) end))
            table.insert(PromptConns[c], prompt.PromptButtonHoldBegan:Connect(function() PlayerOpened[c]=true; purgeContainer(c,true) end))
        end)
    end
    local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function()  -- [FIX] pcall guard restored
            if not PromptConns[c] then PromptConns[c] = {} end
            table.insert(PromptConns[c], cd.MouseClick:Connect(function() PlayerOpened[c]=true; purgeContainer(c,true) end))
        end)
    end
end

local function hookContainerAttrs(c)
    if WatchedContainers[c] then return end
    WatchedContainers[c] = true
    if not AttrConns[c] then AttrConns[c] = {} end
    -- [FIX] individual pcall guards on each signal — restored from LootEspV1
    pcall(function()
        table.insert(AttrConns[c], c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function()
            if c:GetAttribute("CanSpawnLoot") == false then purgeContainer(c, true) end
        end))
    end)
    pcall(function()
        table.insert(AttrConns[c], c:GetAttributeChangedSignal("IsOpened"):Connect(function()
            if c:GetAttribute("IsOpened") == true then purgeContainer(c, true) end
        end))
    end)
    local inv = c:FindFirstChild("Inventory")
    if inv then
        local initializing = true; task.delay(2, function() initializing = false end)
        local function onInvChanged() if initializing then return end; purgeContainer(c, true) end
        pcall(function()
            table.insert(AttrConns[c], inv.ChildAdded:Connect(onInvChanged))
            table.insert(AttrConns[c], inv.ChildRemoved:Connect(onInvChanged))
        end)
    end
    pcall(function()
        table.insert(AttrConns[c], c.AncestryChanged:Connect(function()
            if not c.Parent then task.defer(function() purgeContainer(c, false) end) end
        end))
    end)
end

local function watchContainer(c) hookContainerAttrs(c); hookPrompt(c) end

local function watchCorpseInv(corpse)
    if WatchedCorpses[corpse] then return end; WatchedCorpses[corpse] = true
    local inv = corpse:FindFirstChild("Inventory"); if not inv then return end
    if not AttrConns[corpse] then AttrConns[corpse] = {} end
    pcall(function()
        table.insert(AttrConns[corpse], inv.ChildRemoved:Connect(function()
            if not LOOT.RemoveWhenOpened then return end
            if #inv:GetChildren() == 0 then purgeContainer(corpse, true) end
        end))
    end)
end

local function cleanWatchedContainers()
    local now = tick(); if now - lastWatchClean < WATCH_CLEAN_INT then return end; lastWatchClean = now
    for c in pairs(WatchedContainers) do
        if not c or not c.Parent then
            WatchedContainers[c],OpenedContainers[c],PlayerOpened[c],LootCache[c] = nil,nil,nil,nil
            killDraw(c)
            if PromptConns[c] then for _,cn in ipairs(PromptConns[c]) do pcall(function() cn:Disconnect() end) end; PromptConns[c]=nil end
            if AttrConns[c]   then for _,cn in ipairs(AttrConns[c])   do pcall(function() cn:Disconnect() end) end; AttrConns[c]=nil   end
        end
    end
    for corpse in pairs(WatchedCorpses) do
        if not corpse or not corpse.Parent then
            WatchedCorpses[corpse] = nil
            if AttrConns[corpse] then for _,cn in ipairs(AttrConns[corpse]) do pcall(function() cn:Disconnect() end) end; AttrConns[corpse]=nil end
        end
    end
end

local function isLootContainer(c)
    if not c:IsA("Model") and not c:IsA("BasePart") then return false end
    if c:GetAttribute("CanSpawnLoot") ~= nil then return true end
    if KNOWN_EXACT[c.Name:lower()] then return true end
    if c:FindFirstChild("Inventory") then return true end
    return false
end

local CONTAINER_SCAN_ROOTS = {"Containers","Map","World","Level","Props","Loot","Objects","Interactables","Buildings","Lootables","Items","Static"}

local function scanFolder(folder, cache, maxD, depth)
    if not folder or depth > 4 then return end
    for _, c in ipairs(folder:GetChildren()) do
        if OpenedContainers[c] then continue end
        if not isLootContainer(c) then
            if c:IsA("Folder") or c:IsA("Model") then scanFolder(c, cache, maxD, depth+1) end
            continue
        end
        safeCall(watchContainer, c)
        if LOOT.RemoveWhenOpened and (c:GetAttribute("CanSpawnLoot")==false or c:GetAttribute("IsOpened")==true) then
            OpenedContainers[c]=true; killDraw(c); continue
        end
        local pos = getPos(c); if not pos then continue end
        local d = lootDist(pos); if d > maxD then continue end
        local cat = containerCategory(cleanName(c:GetAttribute("DisplayName"), c.Name))
        if cat=="military" and not LOOT.ShowMilitary then continue end
        if cat=="medical"  and not LOOT.ShowMedical  then continue end
        if cat=="hidden"   and not LOOT.ShowHidden   then continue end
        cache[c] = {pos=pos, col=catColor(cat), cat=cat, dist=d, distStr=d.."m", ltype="container"}
    end
end

local function tryScanFallback(cache, maxD)
    for _ in pairs(cache) do return end
    for _, child in ipairs(Workspace:GetChildren()) do
        if child:IsA("Folder") or child:IsA("Model") then
            local lo = child.Name:lower()
            if lo=="camera" or lo=="terrain" or lo=="nocollision" then continue end
            scanFolder(child, cache, maxD, 1)
        end
    end
end

local function updateLootCache()
    refreshLootHRP(); local newCache, maxD = {}, LOOT.LootMaxDist
    if LOOT.ShowContainers then
        for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do
            scanFolder(Workspace:FindFirstChild(rootName), newCache, maxD, 1)
        end
        safeCall(tryScanFallback, newCache, maxD)
    end
    local droots = Workspace:FindFirstChild("DroppedItems")
    if droots then
        for _, dr in ipairs(droots:GetChildren()) do
            if OpenedContainers[dr] then continue end
            local pos = getPos(dr); if not pos then continue end
            local dm = lootDist(pos); if dm > maxD then continue end
            local name = cleanName(dr:GetAttribute("DisplayName"), dr.Name)
            local nlo  = name:lower()
            local isCorpse = dr:FindFirstChildOfClass("Humanoid")~=nil or nlo:find("corpse") or nlo:find("body") or nlo:find("bandit") or nlo:find("scav") or nlo:find("enemy") or nlo:find("npc")
            if isCorpse then
                if not LOOT.ShowCorpses then continue end
                safeCall(watchContainer, dr); safeCall(watchCorpseInv, dr)
                if LOOT.RemoveWhenOpened and dr:GetAttribute("CanSpawnLoot")==false then OpenedContainers[dr]=true; killDraw(dr); continue end
                local inv = dr:FindFirstChild("Inventory")
                newCache[dr] = {pos=pos, col=LOOT.ColHidden, cat="hidden", dist=dm, distStr=dm.."m", ltype="corpse", label=name.." ("..(inv and #inv:GetChildren() or 0)..")", arrow=true}
            else
                if not LOOT.ShowDrops then continue end
                local v=0; local list=getItemsList()
                if list then local item=list:FindFirstChild(name); if item and item:FindFirstChild("ItemProperties") then v=item.ItemProperties:GetAttribute("Price") or 0 end end
                if LOOT.MinValue>0 and v<LOOT.MinValue then continue end
                local cat=containerCategory(name)
                newCache[dr] = {pos=pos, col=catColor(cat), cat=cat, dist=dm, distStr=dm.."m", ltype="drop", label=name}
            end
        end
    end
    local no=Workspace:FindFirstChild("NoCollision"); local ex=no and no:FindFirstChild("ExitLocations")
    if ex and LOOT.ShowExits then
        for _, e in ipairs(ex:GetChildren()) do
            local pos=getPos(e); if not pos then continue end
            local dm=lootDist(pos); if dm>maxD then continue end
            local ename=cleanName(e:GetAttribute("DisplayName"), e.Name); if ename=="Unknown" then ename="EXIT" end
            newCache[e]={pos=pos,col=LOOT.ColExit,dist=dm,distStr=dm.."m",ltype="exit",label=ename,arrow=true}
        end
    end
    local qroot=Workspace:FindFirstChild("QuestItems")
    if qroot and LOOT.ShowQuests then
        for _, q in ipairs(qroot:GetChildren()) do
            if q:GetAttribute("Hidden")==true then continue end
            local pos=getPos(q); if not pos then continue end
            local dm=lootDist(pos); if dm>maxD then continue end
            newCache[q]={pos=pos,col=LOOT.ColQuest,dist=dm,distStr=dm.."m",ltype="quest",label=cleanName(q:GetAttribute("DisplayName"),q.Name),arrow=true}
        end
    end
    LootCache=newCache; cleanWatchedContainers()
end

local _sortBuf, _sortN = {}, 0

local function lootAlpha(dist, maxDist)
    local t=math.clamp(dist/math.max(maxDist,1),0,1)
    local fs=math.clamp(LOOT.LootFadeStart,0,0.99)
    local fadeT=math.clamp((t-fs)/math.max(1-fs,0.01),0,1)
    local alpha=math.max(0.15, 1-fadeT*fadeT)
    local sz=math.floor(LOOT.LootTextNear+(LOOT.LootTextFar-LOOT.LootTextNear)*t+0.5)
    return alpha, sz
end

local function edgeArrow(worldPos)
    if not LootCam then return nil end
    local vp=LootCam.ViewportSize; local cx,cy=vp.X*0.5,vp.Y*0.5; local margin=28
    local sp=LootCam:WorldToViewportPoint(worldPos); local dx,dy=sp.X-cx,sp.Y-cy
    local len=math.sqrt(dx*dx+dy*dy); if len<1 then return nil end
    dx,dy=dx/len,dy/len
    local maxX=vp.X*0.5-margin; local maxY=vp.Y*0.5-margin
    local scale=math.min(maxX/math.abs(dx+0.001), maxY/math.abs(dy+0.001))
    return Vector2.new(cx+dx*scale, cy+dy*scale), math.atan2(dy,dx)
end

local function ensureDraw(obj, col)
    if LootDraw[obj] then return end
    local cobj = CIRCLE_OK and D.new("Circle") or D.new("Square")
    if CIRCLE_OK then cobj.NumSides=20 else cobj.Size=Vector2.new(LOOT.LootDotRadius*2,LOOT.LootDotRadius*2) end
    cobj.Filled,cobj.Color,cobj.Visible=true,col,false
    local ring = CIRCLE_OK and D.new("Circle") or D.new("Square")
    if CIRCLE_OK then ring.NumSides,ring.Filled,ring.Thickness=20,false,1.5
    else ring.Size=Vector2.new(LOOT.LootDotRadius*2+3,LOOT.LootDotRadius*2+3) end
    ring.Color,ring.Visible=Color3.new(0,0,0),false
    local lobj=D.new("Text"); lobj.Text=""; lobj.Center,lobj.Outline=true,true
    lobj.OutlineColor,lobj.Font,lobj.Color,lobj.Visible=Color3.new(0,0,0),FONT,col,false
    local bg=D.new("Square"); bg.Filled,bg.Color,bg.Visible=true,Color3.new(0,0,0),false
    local lineObj=D.new("Line"); lineObj.Thickness,lineObj.Visible=1,false
    local arr=D.new("Triangle"); arr.Filled,arr.Color,arr.Visible=true,col,false
    local arrBg=D.new("Triangle"); arrBg.Filled,arrBg.Color,arrBg.Thickness,arrBg.Visible=false,Color3.new(0,0,0),1.5,false
    LootDraw[obj]={circle={obj=cobj},ring={obj=ring},lbl={obj=lobj},bg={obj=bg},line={obj=lineObj},arrow={obj=arr},arrowBg={obj=arrBg},lastTW=0,lastTH=0}
end

local function hideAll(dd)
    dd.circle.obj.Visible=false; dd.ring.obj.Visible=false; dd.lbl.obj.Visible=false
    dd.bg.obj.Visible=false; dd.line.obj.Visible=false; dd.arrow.obj.Visible=false; dd.arrowBg.obj.Visible=false
end

local ARROW_HALF, ARROW_LEN = 8, 14

local function drawArrow(dd, pos2d, angle, col, alpha)
    local ah,al=ARROW_HALF,ARROW_LEN
    local tipX=pos2d.X+math.cos(angle)*al; local tipY=pos2d.Y+math.sin(angle)*al
    local b1X=pos2d.X+math.cos(angle+math.pi*0.75)*ah; local b1Y=pos2d.Y+math.sin(angle+math.pi*0.75)*ah
    local b2X=pos2d.X+math.cos(angle-math.pi*0.75)*ah; local b2Y=pos2d.Y+math.sin(angle-math.pi*0.75)*ah
    dd.arrow.obj.PointA,dd.arrow.obj.PointB,dd.arrow.obj.PointC=Vector2.new(tipX,tipY),Vector2.new(b1X,b1Y),Vector2.new(b2X,b2Y)
    dd.arrow.obj.Color,dd.arrow.obj.Transparency,dd.arrow.obj.Visible=col,1-(alpha*0.85),true
    dd.arrowBg.obj.PointA,dd.arrowBg.obj.PointB,dd.arrowBg.obj.PointC=Vector2.new(tipX,tipY),Vector2.new(b1X,b1Y),Vector2.new(b2X,b2Y)
    dd.arrowBg.obj.Transparency,dd.arrowBg.obj.Visible=1-(alpha*0.5),true
end

local function drawLootLayer()
    if not LootCam or not LOOT.LootEnabled then return end
    killDrawDead()
    _sortN=0; for obj,data in pairs(LootCache) do _sortN=_sortN+1; _sortBuf[_sortN]={obj=obj,data=data} end
    for i=_sortN+1,#_sortBuf do _sortBuf[i]=nil end
    if _sortN>1 then table.sort(_sortBuf,function(a,b) return (a.data.dist or 0)>(b.data.dist or 0) end) end
    local startI=_sortN>LOOT.MaxLootVisible and (_sortN-LOOT.MaxLootVisible+1) or 1
    local vp=LootCam.ViewportSize
    for idx=1,_sortN do
        local entry=_sortBuf[idx]; if not entry then continue end
        local obj,data=entry.obj,entry.data
        ensureDraw(obj,data.col); local dd=LootDraw[obj]
        if idx<startI then hideAll(dd); continue end
        local dist=data.dist or 0; local col=data.col
        local alpha,textSz=lootAlpha(dist,LOOT.LootMaxDist)
        local rad=LOOT.LootDotRadius
        local cat=data.cat or ""; if cat=="hidden" or data.ltype=="corpse" then rad=rad+2 end
        local sp,onScreen=lootW2S(data.pos+Vector3.new(0,1.5,0))
        if not onScreen then
            local wantArrow=LOOT.ShowArrows and data.arrow
            if not wantArrow and LOOT.ShowArrows and not LOOT.ArrowOnlyImportant then wantArrow=true end
            if wantArrow then
                local ap,angle=edgeArrow(data.pos+Vector3.new(0,1.5,0))
                if ap then
                    hideAll(dd); drawArrow(dd,ap,angle,col,math.max(0.4,alpha))
                    dd.lbl.obj.Text,dd.lbl.obj.Color,dd.lbl.obj.Position,dd.lbl.obj.Size=data.distStr,col,Vector2.new(ap.X,ap.Y-14),textSz
                    dd.lbl.obj.Transparency,dd.lbl.obj.Visible=1-math.max(0.4,alpha),true; continue
                end
            end
            hideAll(dd); continue
        end
        dd.arrow.obj.Visible,dd.arrowBg.obj.Visible,dd.line.obj.Visible=false,false,false
        local cTrans=1-alpha
        dd.circle.obj.Color,dd.circle.obj.Transparency,dd.circle.obj.Visible=col,cTrans,true
        if CIRCLE_OK then dd.circle.obj.Position,dd.circle.obj.Radius,dd.ring.obj.Position,dd.ring.obj.Radius=sp,rad,sp,rad+1.5
        else dd.circle.obj.Size,dd.circle.obj.Position=Vector2.new(rad*2,rad*2),Vector2.new(sp.X-rad,sp.Y-rad); dd.ring.obj.Size,dd.ring.obj.Position=Vector2.new(rad*2+3,rad*2+3),Vector2.new(sp.X-rad-1.5,sp.Y-rad-1.5) end
        dd.ring.obj.Transparency,dd.ring.obj.Visible=math.min(1,cTrans+0.25),true
        if LOOT.ShowLootLines and data.ltype=="drop" then
            dd.line.obj.From,dd.line.obj.To,dd.line.obj.Color=Vector2.new(vp.X*0.5,vp.Y-4),sp,col
            dd.line.obj.Transparency,dd.line.obj.Visible=math.clamp(cTrans+0.15,0.1,0.75),true
        end
        if dist<=LOOT.TextMaxDist then
            local tb=dd.lbl.obj.TextBounds
            if tb and tb.X>0 and tb.Y>0 then dd.lastTW,dd.lastTH=tb.X,tb.Y
            elseif dd.lastTW==0 then dd.lastTW,dd.lastTH=#(data.distStr or "000m")*(textSz*0.58),textSz end
            local tw,th=dd.lastTW,dd.lastTH; local pad=2; local ty=sp.Y+rad+3+th*0.5
            dd.lbl.obj.Text,dd.lbl.obj.Color,dd.lbl.obj.Position=data.distStr or (dist.."m"),col,Vector2.new(sp.X,ty)
            dd.lbl.obj.Size,dd.lbl.obj.Transparency,dd.lbl.obj.Visible=textSz,cTrans,true
            dd.bg.obj.Size,dd.bg.obj.Position=Vector2.new(tw+pad*2,th+pad*2),Vector2.new(sp.X-(tw+pad*2)*0.5,ty-th*0.5-pad)
            dd.bg.obj.Transparency,dd.bg.obj.Visible=math.min(1,cTrans+0.4),true
        else dd.lbl.obj.Visible,dd.bg.obj.Visible=false,false end
    end
end

-- [FIX] proper lastLoot/LOOT_INT timer — restored from LootEspV1
local lastLoot = 0
local LOOT_INT = 0.45

RunService.RenderStepped:Connect(function()
    refreshLootCam()
    if not LootCam then return end
    local now = tick()
    if now - lastLoot >= LOOT_INT then lastLoot=now; safeCall(updateLootCache) end
    safeCall(drawLootLayer)
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- MODULE 4: VISUALS (BrightCrosshairV1 — full fidelity)
-- ═══════════════════════════════════════════════════════════════════════════
local Vis = {
    weatherOverride=false, fullbright=false,
    tClock=Lighting.ClockTime, tBright=Lighting.Brightness, tFog=Lighting.FogEnd,
    tAmb=Lighting.Ambient, tOut=Lighting.OutdoorAmbient, savedShadows=Lighting.GlobalShadows,
    crossEnabled=true, crossStyle="Dot", crossColor=Color3.fromRGB(0,255,0),
    crossOutline=true, crossOpacity=1.0, crossThick=2, crossLen=8, crossGap=4,
}

local lightAccum = 0
RunService.Heartbeat:Connect(function(dt)
    if not (Vis.weatherOverride or Vis.fullbright) then return end
    lightAccum = lightAccum + dt; if lightAccum < 0.1 then return end; lightAccum = 0
    if Vis.fullbright then
        Lighting.Brightness, Lighting.ClockTime = 3, 14
        Lighting.FogEnd, Lighting.FogStart = 1e6, 0
        Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.GlobalShadows = Color3.new(1,1,1), Color3.new(1,1,1), false
    elseif Vis.weatherOverride then
        Lighting.ClockTime, Lighting.Brightness, Lighting.FogEnd = Vis.tClock, Vis.tBright, Vis.tFog
        Lighting.Ambient, Lighting.OutdoorAmbient = Vis.tAmb, Vis.tOut
    end
end)

local sg = Instance.new("ScreenGui")
sg.Name, sg.IgnoreGuiInset, sg.ResetOnSpawn, sg.DisplayOrder, sg.Parent = "DeltaCrosshair", true, false, 999, LP:WaitForChild("PlayerGui")
local root = Instance.new("Frame")
root.Name, root.AnchorPoint, root.Position, root.Size, root.BackgroundTransparency, root.Parent = "Root", Vector2.new(0.5,0.5), UDim2.new(0.5,0,0.5,0), UDim2.new(0,200,0,200), 1, sg
local dot = Instance.new("Frame")
dot.Name, dot.AnchorPoint, dot.Position, dot.BorderSizePixel, dot.Parent = "Dot", Vector2.new(0.5,0.5), UDim2.new(0.5,0,0.5,0), 0, root
local dotOutline = Instance.new("UIStroke")
dotOutline.Color, dotOutline.Thickness, dotOutline.ApplyStrokeMode, dotOutline.Parent = Color3.new(0,0,0), 1.5, Enum.ApplyStrokeMode.Border, dot
local lines, lineStrokes = {}, {}
for i = 1, 4 do
    local f = Instance.new("Frame"); f.Name,f.AnchorPoint,f.BorderSizePixel,f.Parent="Line"..i,Vector2.new(0.5,0.5),0,root; lines[i]=f
    local s = Instance.new("UIStroke"); s.Color,s.Thickness,s.ApplyStrokeMode,s.Parent=Color3.new(0,0,0),1.5,Enum.ApplyStrokeMode.Border,f; lineStrokes[i]=s
end

local function applyCrosshair()
    sg.Enabled = Vis.crossEnabled; if not Vis.crossEnabled then return end
    local col,thick,len,gap = Vis.crossColor, math.max(1,Vis.crossThick), math.max(2,Vis.crossLen), math.max(0,Vis.crossGap)
    local trans, outline = 1-math.clamp(Vis.crossOpacity,0,1), Vis.crossOutline
    local showDot   = Vis.crossStyle=="Dot" or Vis.crossStyle=="CrossDot"
    local showCross = Vis.crossStyle=="Cross" or Vis.crossStyle=="CrossDot" or Vis.crossStyle=="T"
    local hideUp    = (Vis.crossStyle=="T")
    dot.Visible,dot.Size,dot.BackgroundColor3,dot.BackgroundTransparency,dotOutline.Enabled = showDot,UDim2.new(0,thick,0,thick),col,trans,outline and showDot
    lines[1].Visible,lines[1].Size,lines[1].Position,lines[1].BackgroundColor3,lines[1].BackgroundTransparency,lineStrokes[1].Enabled = showCross and not hideUp,UDim2.new(0,thick,0,len),UDim2.new(0.5,0,0.5,-(gap+len/2)),col,trans,outline and showCross and not hideUp
    lines[2].Visible,lines[2].Size,lines[2].Position,lines[2].BackgroundColor3,lines[2].BackgroundTransparency,lineStrokes[2].Enabled = showCross,UDim2.new(0,thick,0,len),UDim2.new(0.5,0,0.5,(gap+len/2)),col,trans,outline and showCross
    lines[3].Visible,lines[3].Size,lines[3].Position,lines[3].BackgroundColor3,lines[3].BackgroundTransparency,lineStrokes[3].Enabled = showCross,UDim2.new(0,len,0,thick),UDim2.new(0.5,-(gap+len/2),0.5,0),col,trans,outline and showCross
    lines[4].Visible,lines[4].Size,lines[4].Position,lines[4].BackgroundColor3,lines[4].BackgroundTransparency,lineStrokes[4].Enabled = showCross,UDim2.new(0,len,0,thick),UDim2.new(0.5,(gap+len/2),0.5,0),col,trans,outline and showCross
end
applyCrosshair()

-- ═══════════════════════════════════════════════════════════════════════════
-- GUI
-- ═══════════════════════════════════════════════════════════════════════════
local Window = Rayfield:CreateWindow({
    Name="Delta Suite v2.5", LoadingTitle="olliE's bench", LoadingSubtitle="Fixed 1:1",
    ConfigurationSaving={Enabled=false}, Discord={Enabled=false}, KeySystem=false,
})

-- ── TAB 1: AIM ──────────────────────────────────────────────────────────────
local AimTab   = Window:CreateTab("Aim",    4483362458)
local ExtraTab = Window:CreateTab("Extra",  4483362458)  -- [FIX] restored
local SafeTab  = Window:CreateTab("Safety", 4483362458)  -- [FIX] restored

AimTab:CreateSection("Core")
AimTab:CreateToggle({Name="Enable Smooth Aim",CurrentValue=false,Flag="Aim_En",Callback=function(v) AIM.Enabled=v end})
AimTab:CreateKeybind({Name="Hold Key",CurrentValue="E",Flag="Aim_Key",Callback=function(k) local ok,c=pcall(function() return Enum.KeyCode[k] end); if ok and c then AIM.HoldKey=c end end})

AimTab:CreateSection("Movement")
AimTab:CreateSlider({Name="Smooth Base",Range={0.10,0.22},Increment=0.01,CurrentValue=0.16,Flag="Aim_Sm",Callback=function(v) AIM.SmoothBase=v end})
AimTab:CreateSlider({Name="Jitter (±)",Range={0.00,0.06},Increment=0.005,CurrentValue=0.04,Flag="Aim_Jt",Callback=function(v) AIM.SmoothJitter=v end})
AimTab:CreateSlider({Name="Ease Influence",Range={0.0,1.0},Increment=0.05,CurrentValue=0.70,Flag="Aim_Ez",Callback=function(v) AIM.EaseInfluence=v end})

AimTab:CreateSection("Targeting")
AimTab:CreateSlider({Name="FOV Radius",Range={30,120},Increment=5,CurrentValue=90,Suffix="px",Flag="Aim_Fov",Callback=function(v) AIM.FOV=v end})
AimTab:CreateDropdown({Name="Target Part",Options={"UpperTorso","Head","HumanoidRootPart"},CurrentOption={"UpperTorso"},Flag="Aim_Part",Callback=function(o) AIM.TargetPart=type(o)=="table" and o[1] or o end})
AimTab:CreateSlider({Name="Max Distance",Range={50,500},Increment=10,CurrentValue=280,Suffix=" studs",Flag="Aim_Md",Callback=function(v) AIM.MaxDistance=v end})
AimTab:CreateSlider({Name="Max Acquisition Angle",Range={10,120},Increment=5,CurrentValue=60,Suffix="°",Flag="Aim_Ac",Callback=function(v) AIM.MaxAcquisitionAngle=v end})

AimTab:CreateSection("Human-like")
AimTab:CreateSlider({Name="Reaction Min (s)",Range={0.05,0.20},Increment=0.01,CurrentValue=0.09,Flag="Aim_RMin",Callback=function(v) AIM.ReactionDelayMin=v end})
AimTab:CreateSlider({Name="Reaction Max (s)",Range={0.08,0.30},Increment=0.01,CurrentValue=0.18,Flag="Aim_RMax",Callback=function(v) AIM.ReactionDelayMax=v end})
AimTab:CreateSlider({Name="Micro Correction %",Range={0,50},Increment=5,CurrentValue=25,Suffix="%",Flag="Aim_Mc",Callback=function(v) AIM.MicroCorrectionChance=v/100 end})

AimTab:CreateSection("Filters & Visuals")
AimTab:CreateToggle({Name="Team Check",CurrentValue=true,Flag="Aim_Tm",Callback=function(v) AIM.TeamCheck=v end})
AimTab:CreateToggle({Name="Wall Check",CurrentValue=true,Flag="Aim_Wl",Callback=function(v) AIM.WallCheck=v end})
AimTab:CreateSlider({Name="Wall Check Rate (s)",Range={0.15,0.40},Increment=0.01,CurrentValue=0.22,Flag="Aim_Wr",Callback=function(v) AIM.WallCheckRate=v end})
AimTab:CreateToggle({Name="Aim Players",CurrentValue=true,Flag="Aim_Plr",Callback=function(v) AIM.AimPlayers=v end})
AimTab:CreateToggle({Name="Aim Bots",CurrentValue=true,Flag="Aim_Bot",Callback=function(v) AIM.AimBots=v end})
AimTab:CreateToggle({Name="Show FOV",CurrentValue=true,Flag="Aim_Vis",Callback=function(v) AIM.ShowFOV=v end})

-- [FIX] ExtraTab restored from AimV6
ExtraTab:CreateSection("Adaptive Smooth")
ExtraTab:CreateToggle({Name="Adaptive Smooth",CurrentValue=true,Flag="Aim_Adaptive",Callback=function(v) AIM.AdaptiveSmooth=v end})
ExtraTab:CreateSlider({Name="Adaptive Min",Range={0.3,0.9},Increment=0.05,CurrentValue=0.55,Flag="Aim_AdaptMin",Callback=function(v) AIM.AdaptiveMin=v end})

ExtraTab:CreateSection("Lead (Prediction)")
ExtraTab:CreateToggle({Name="Lead Enabled",CurrentValue=true,Flag="Aim_Lead",Callback=function(v) AIM.LeadEnabled=v end})
ExtraTab:CreateSlider({Name="Lead Factor",Range={0.02,0.25},Increment=0.01,CurrentValue=0.10,Suffix=" s",Flag="Aim_LeadF",Callback=function(v) AIM.LeadFactor=v end})

ExtraTab:CreateSection("Fire Pause")
ExtraTab:CreateToggle({Name="Fire Pause",CurrentValue=true,Flag="Aim_FirePause",Callback=function(v) AIM.FirePauseEnabled=v end})
ExtraTab:CreateSlider({Name="Pause Min",Range={0.02,0.12},Increment=0.01,CurrentValue=0.05,Suffix=" s",Flag="Aim_FPMin",Callback=function(v) AIM.FirePauseMin=v end})
ExtraTab:CreateSlider({Name="Pause Max",Range={0.05,0.20},Increment=0.01,CurrentValue=0.10,Suffix=" s",Flag="Aim_FPMax",Callback=function(v) AIM.FirePauseMax=v end})

ExtraTab:CreateSection("Advanced")
ExtraTab:CreateSlider({Name="Max Angle/Frame",Range={1.5,10},Increment=0.5,CurrentValue=4.5,Suffix="°",Flag="Aim_MaxAngle",Callback=function(v) AIM.MaxAnglePerFrame=v end})
ExtraTab:CreateSlider({Name="Scan Rate",Range={0.04,0.20},Increment=0.02,CurrentValue=0.08,Suffix=" s",Flag="Aim_ScanRate",Callback=function(v) AIM.ScanRate=v end})

-- [FIX] SafetyTab restored from AimV6
SafeTab:CreateSection("UAC notes")
SafeTab:CreateLabel("WalkSpeed/JumpPower: не тронуты.")
SafeTab:CreateLabel("A1/A2/A3 Attributes: не читаются.")
SafeTab:CreateLabel("Camera delta: easing+gaussian jitter+reaction+micro.")
SafeTab:CreateLabel("FPS-независимость: dt-нормированный lerp.")
SafeTab:CreateLabel("Угол захвата: цели за спиной игнорируются.")
SafeTab:CreateLabel("Рывок при смене цели: ограничен MaxAnglePerFrame.")
SafeTab:CreateLabel("Fire pause: пауза после тапа (мобиль) разрывает корр.")
SafeTab:CreateLabel("Смерть цели: мгновенный сброс через Humanoid.Died.")
SafeTab:CreateSection("Safe Defaults")
SafeTab:CreateButton({Name="Reset to safe defaults",Callback=function()
    AIM.SmoothBase,AIM.SmoothJitter,AIM.EaseInfluence=0.16,0.04,0.70
    AIM.AdaptiveSmooth,AIM.AdaptiveMin=true,0.55
    AIM.FOV,AIM.MaxDistance,AIM.TargetPart="90","280","UpperTorso"
    AIM.FOV,AIM.MaxDistance=90,280
    AIM.MaxAcquisitionAngle,AIM.MaxAnglePerFrame=60,4.5
    AIM.LeadEnabled,AIM.LeadFactor=true,0.10
    AIM.ReactionDelayMin,AIM.ReactionDelayMax,AIM.MicroCorrectionChance=0.09,0.18,0.25
    AIM.FirePauseEnabled,AIM.FirePauseMin,AIM.FirePauseMax=true,0.05,0.10
    AIM.WallCheckRate,AIM.ScanRate=0.22,0.08
    AIM.TeamCheck,AIM.WallCheck=true,true
    aimClearTarget(); AIM._w2sCache={}
    Rayfield:Notify({Title="Safe defaults",Content="v6 profile restored",Duration=3})
end})

-- ── TAB 2: ESP ──────────────────────────────────────────────────────────────
local ESPTab = Window:CreateTab("ESP", 4483362458)
ESPTab:CreateToggle({Name="Enable ESP",CurrentValue=false,Flag="Esp_En",Callback=function(v) ESP.Enabled=v; if v then refreshTargets() else clearAllESP() end; espFovCircle.Visible=false; espSnapLine.Visible=false end})
ESPTab:CreateSection("Targets")
ESPTab:CreateToggle({Name="Players",CurrentValue=true,Flag="Esp_Plr",Callback=function(v) ESP.ShowPlayers=v; if ESP.Enabled then refreshTargets() end end})
ESPTab:CreateToggle({Name="Hostile NPCs Only",CurrentValue=true,Flag="Esp_Npc",Callback=function(v) ESP.ShowNPCs=v; if ESP.Enabled then refreshTargets() end end})
ESPTab:CreateSection("Visuals")
ESPTab:CreateToggle({Name="Box",CurrentValue=true,Flag="Esp_Bx",Callback=function(v) ESP.ShowBox=v end})
ESPTab:CreateToggle({Name="Line",CurrentValue=true,Flag="Esp_Ln",Callback=function(v) ESP.ShowLine=v end})
ESPTab:CreateToggle({Name="Name",CurrentValue=true,Flag="Esp_Nm",Callback=function(v) ESP.ShowName=v end})
ESPTab:CreateToggle({Name="Distance",CurrentValue=true,Flag="Esp_Ds",Callback=function(v) ESP.ShowDistance=v end})
ESPTab:CreateToggle({Name="Health",CurrentValue=true,Flag="Esp_Hp",Callback=function(v) ESP.ShowHealth=v end})
ESPTab:CreateToggle({Name="Head Dot",CurrentValue=true,Flag="Esp_Hd",Callback=function(v) ESP.ShowHeadDot=v end})
ESPTab:CreateToggle({Name="Snap Line",CurrentValue=true,Flag="Esp_Sn",Callback=function(v) ESP.ShowSnapLine=v end})
ESPTab:CreateToggle({Name="FOV Circle",CurrentValue=true,Flag="Esp_Fv",Callback=function(v) ESP.ShowFOVCircle=v; espFovCircle.Visible=v and ESP.Enabled and not drawingsMuted end})
ESPTab:CreateSection("Config Box Scaling")
ESPTab:CreateToggle({Name="Dynamic Box Size",CurrentValue=true,Flag="Esp_Db",Callback=function(v) ESP.BoxScaling=v end})
ESPTab:CreateSlider({Name="Base Box Width",Range={20,100},Increment=5,CurrentValue=40,Flag="Esp_Bw",Callback=function(v) ESP.BaseBoxWidth=v end})
ESPTab:CreateSlider({Name="Base Box Height",Range={30,150},Increment=5,CurrentValue=70,Flag="Esp_Bh",Callback=function(v) ESP.BaseBoxHeight=v end})
ESPTab:CreateSection("Config Name Background")
ESPTab:CreateToggle({Name="Show Background",CurrentValue=true,Flag="Esp_Bg",Callback=function(v) ESP.NameBackground=v end})
ESPTab:CreateSlider({Name="Background Transparency",Range={0,1},Increment=0.05,CurrentValue=0.5,Flag="Esp_BgT",Callback=function(v) ESP.NameBgTransparency=v end})
ESPTab:CreateSlider({Name="Background Padding",Range={0,10},Increment=1,CurrentValue=3,Flag="Esp_BgP",Callback=function(v) ESP.NameBgPadding=v end})
ESPTab:CreateSection("Config Range & FOV")
ESPTab:CreateSlider({Name="Max Distance",Range={100,10000},Increment=100,CurrentValue=5000,Suffix=" st",Flag="Esp_Md",Callback=function(v) ESP.MaxDistance=v end})
ESPTab:CreateSlider({Name="FOV Radius",Range={30,400},Increment=10,CurrentValue=120,Suffix=" px",Flag="Esp_FR",Callback=function(v) ESP.FOVRadius=v; espFovCircle.Radius=v end})
ESPTab:CreateSlider({Name="Warn Distance",Range={10,300},Increment=5,CurrentValue=50,Suffix=" st",Flag="Esp_Wd",Callback=function(v) ESP.WarnDistance=v end})
ESPTab:CreateSection("Colors Player")
ESPTab:CreateColorPicker({Name="Player Color",Color=ESP.PlayerColor,Flag="Esp_Pc",Callback=function(c) ESP.PlayerColor=c end})
ESPTab:CreateToggle({Name="Player RGB",CurrentValue=false,Flag="Esp_Prgb",Callback=function(v) ESP.PlayerRGB=v end})
ESPTab:CreateSlider({Name="Player RGB Speed",Range={0.1,5},Increment=0.1,CurrentValue=1,Flag="Esp_Prs",Callback=function(v) ESP.PlayerRGBSpeed=v end})
ESPTab:CreateSection("Colors NPC")
ESPTab:CreateColorPicker({Name="NPC Color",Color=ESP.NPCColor,Flag="Esp_Nc",Callback=function(c) ESP.NPCColor=c end})
ESPTab:CreateToggle({Name="NPC RGB",CurrentValue=false,Flag="Esp_Nrgb",Callback=function(v) ESP.NPCRGB=v end})
ESPTab:CreateSlider({Name="NPC RGB Speed",Range={0.1,5},Increment=0.1,CurrentValue=1,Flag="Esp_Nrs",Callback=function(v) ESP.NPCRGBSpeed=v end})
ESPTab:CreateSection("Colors Warn")
ESPTab:CreateColorPicker({Name="Close Enemy Color",Color=ESP.WarnColor,Flag="Esp_Wc",Callback=function(c) ESP.WarnColor=c end})

-- ── TAB 3: LOOT ESP ─────────────────────────────────────────────────────────
local LootTab = Window:CreateTab("Loot ESP", 4483362458)
LootTab:CreateToggle({Name="Enable Loot ESP",CurrentValue=true,Flag="Loot_En",Callback=function(v) LOOT.LootEnabled=v end})
LootTab:CreateSection("General")
LootTab:CreateSlider({Name="Max Distance",Range={50,1000},Increment=25,Suffix="m",CurrentValue=300,Flag="Loot_Md",Callback=function(v) LOOT.LootMaxDist=v end})
LootTab:CreateSlider({Name="Max Visible",Range={5,200},Increment=5,CurrentValue=60,Flag="Loot_Mv",Callback=function(v) LOOT.MaxLootVisible=v end})
LootTab:CreateSection("Price Filter (Drops)")
LootTab:CreateSlider({Name="Min Item Price",Range={0,10000},Increment=100,CurrentValue=0,Flag="Loot_Pr",Callback=function(v) LOOT.MinValue=v end})
LootTab:CreateSection("Types")
LootTab:CreateToggle({Name="Containers",CurrentValue=true,Flag="Loot_Cnt",Callback=function(v) LOOT.ShowContainers=v end})
LootTab:CreateToggle({Name="Corpses (Red)",CurrentValue=true,Flag="Loot_Crp",Callback=function(v) LOOT.ShowCorpses=v end})
LootTab:CreateToggle({Name="Drops",CurrentValue=true,Flag="Loot_Drp",Callback=function(v) LOOT.ShowDrops=v end})
LootTab:CreateToggle({Name="Exits (Green)",CurrentValue=true,Flag="Loot_Ext",Callback=function(v) LOOT.ShowExits=v end})
LootTab:CreateToggle({Name="Quests (Purple)",CurrentValue=true,Flag="Loot_Qst",Callback=function(v) LOOT.ShowQuests=v end})
LootTab:CreateSection("Container Categories")
LootTab:CreateToggle({Name="Military — Yellow",CurrentValue=true,Flag="Loot_Mil",Callback=function(v) LOOT.ShowMilitary=v end})
LootTab:CreateToggle({Name="Medical — Green",CurrentValue=true,Flag="Loot_Med",Callback=function(v) LOOT.ShowMedical=v end})
LootTab:CreateToggle({Name="Hidden/Rich — Red",CurrentValue=true,Flag="Loot_Hid",Callback=function(v) LOOT.ShowHidden=v end})
LootTab:CreateSection("Behavior")
LootTab:CreateToggle({Name="Remove When Opened",CurrentValue=true,Flag="Loot_Rm",Callback=function(v) LOOT.RemoveWhenOpened=v end})
LootTab:CreateToggle({Name="Draw Lines (Drops)",CurrentValue=false,Flag="Loot_Ln",Callback=function(v) LOOT.ShowLootLines=v end})
LootTab:CreateSection("Circle Size")
LootTab:CreateSlider({Name="Dot Radius",Range={2,16},Increment=1,CurrentValue=5,Flag="Loot_Dr",Callback=function(v) LOOT.LootDotRadius=v end})
LootTab:CreateSlider({Name="Text Near Size",Range={7,22},Increment=1,CurrentValue=13,Flag="Loot_Tn",Callback=function(v) LOOT.LootTextNear=v end})
LootTab:CreateSlider({Name="Text Far Size",Range={5,18},Increment=1,CurrentValue=9,Flag="Loot_Tf",Callback=function(v) LOOT.LootTextFar=v end})
LootTab:CreateSection("Distance & Fade")
LootTab:CreateSlider({Name="Text Max Dist",Range={20,1000},Increment=10,CurrentValue=300,Flag="Loot_Tmd",Callback=function(v) LOOT.TextMaxDist=v end})
LootTab:CreateSlider({Name="Fade Start %",Range={0,90},Increment=5,CurrentValue=70,Flag="Loot_Fs",Callback=function(v) LOOT.LootFadeStart=v/100 end})
LootTab:CreateSection("Off-Screen Arrows")
LootTab:CreateToggle({Name="Show Arrows (Exits/Quests/Hidden)",CurrentValue=true,Flag="Loot_Ar",Callback=function(v) LOOT.ShowArrows=v end})
LootTab:CreateToggle({Name="Arrows Only for Important",CurrentValue=true,Flag="Loot_Ari",Callback=function(v) LOOT.ArrowOnlyImportant=v end})
LootTab:CreateSection("Military (Yellow)")
LootTab:CreateColorPicker({Name="Military",Color=LOOT.ColMilitary,Flag="Loot_Cm",Callback=function(c) LOOT.ColMilitary=c end})
LootTab:CreateSection("Medical / Food (Green)")
LootTab:CreateColorPicker({Name="Medical",Color=LOOT.ColMedical,Flag="Loot_Cmed",Callback=function(c) LOOT.ColMedical=c end})
LootTab:CreateSection("Hidden / Corpses / Rich (Red)")
LootTab:CreateColorPicker({Name="Hidden",Color=LOOT.ColHidden,Flag="Loot_Ch",Callback=function(c) LOOT.ColHidden=c end})
LootTab:CreateSection("Exits")
LootTab:CreateColorPicker({Name="Exit",Color=LOOT.ColExit,Flag="Loot_Ce",Callback=function(c) LOOT.ColExit=c end})
LootTab:CreateSection("Quests")
LootTab:CreateColorPicker({Name="Quest",Color=LOOT.ColQuest,Flag="Loot_Cq",Callback=function(c) LOOT.ColQuest=c end})

-- ── TAB 4: VISUALS ──────────────────────────────────────────────────────────
local VisTab = Window:CreateTab("Visuals", 4483362458)
VisTab:CreateSection("Lighting Control")
VisTab:CreateToggle({Name="Удерживать погоду",CurrentValue=false,Flag="Vis_Wl",Callback=function(v) Vis.weatherOverride=v; if v then Vis.tClock,Vis.tBright,Vis.tFog,Vis.tAmb,Vis.tOut=Lighting.ClockTime,Lighting.Brightness,Lighting.FogEnd,Lighting.Ambient,Lighting.OutdoorAmbient end end})
VisTab:CreateToggle({Name="Fullbright (Max Visibility)",CurrentValue=false,Flag="Vis_Fb",Callback=function(v) Vis.fullbright=v; if v then Vis.savedShadows=Lighting.GlobalShadows; Vis.weatherOverride=false elseif not v then Lighting.GlobalShadows=Vis.savedShadows end end})
VisTab:CreateButton({Name="⟳  Сбросить погоду",Callback=function() Vis.weatherOverride=false; Vis.fullbright=false; Lighting.GlobalShadows=Vis.savedShadows; Rayfield:Notify({Title="Погода сброшена",Content="Сервер вернул управление",Duration=2}) end})
VisTab:CreateSection("Lighting Parameters")
-- [FIX] ClockTime Increment=0.1 restored from BrightCrosshairV1
VisTab:CreateSlider({Name="Час (ClockTime)",Range={0,24},Increment=0.1,Suffix=" ч",CurrentValue=Lighting.ClockTime,Flag="Vis_Clk",Callback=function(v) Vis.tClock=v; Vis.weatherOverride=true; Lighting.ClockTime=v end})
VisTab:CreateSlider({Name="Brightness",Range={0,5},Increment=0.1,CurrentValue=Lighting.Brightness,Flag="Vis_Bri",Callback=function(v) Vis.tBright=v; Vis.weatherOverride=true; Lighting.Brightness=v end})
VisTab:CreateSlider({Name="FogEnd",Range={0,100000},Increment=500,CurrentValue=Lighting.FogEnd,Flag="Vis_Fog",Callback=function(v) Vis.tFog=v; Vis.weatherOverride=true; Lighting.FogEnd=v end})
VisTab:CreateColorPicker({Name="Ambient",Color=Lighting.Ambient,Flag="Vis_Amb",Callback=function(c) Vis.tAmb=c; Vis.weatherOverride=true; Lighting.Ambient=c end})
VisTab:CreateColorPicker({Name="OutdoorAmbient",Color=Lighting.OutdoorAmbient,Flag="Vis_Out",Callback=function(c) Vis.tOut=c; Vis.weatherOverride=true; Lighting.OutdoorAmbient=c end})
VisTab:CreateSection("Time Presets")
VisTab:CreateButton({Name="🌅  Рассвет  (06:00)",Callback=function() Vis.tClock=6; Vis.weatherOverride=true; Lighting.ClockTime=6 end})
VisTab:CreateButton({Name="☀️  День    (14:00)",Callback=function() Vis.tClock=14; Vis.weatherOverride=true; Lighting.ClockTime=14 end})
VisTab:CreateButton({Name="🌆  Закат   (18:30)",Callback=function() Vis.tClock=18.5; Vis.weatherOverride=true; Lighting.ClockTime=18.5 end})
VisTab:CreateButton({Name="🌙  Ночь    (00:00)",Callback=function() Vis.tClock=0; Vis.weatherOverride=true; Lighting.ClockTime=0 end})
VisTab:CreateSection("Crosshair")
VisTab:CreateToggle({Name="Enable Crosshair",CurrentValue=true,Flag="Vis_CrEn",Callback=function(v) Vis.crossEnabled=v; applyCrosshair() end})
VisTab:CreateDropdown({Name="Style",Options={"Точка","Крест","Крест + Точка","T-образный"},CurrentOption={"Точка"},Flag="Vis_CrSt",Callback=function(o) local opt=type(o)=="table" and o[1] or o; local map={["Точка"]="Dot",["Крест"]="Cross",["Крест + Точка"]="CrossDot",["T-образный"]="T"}; Vis.crossStyle=map[opt] or "Dot"; applyCrosshair() end})
VisTab:CreateColorPicker({Name="Цвет прицела",Color=Vis.crossColor,Flag="Vis_CrCl",Callback=function(c) Vis.crossColor=c; applyCrosshair() end})
VisTab:CreateToggle({Name="Чёрная обводка (outline)",CurrentValue=true,Flag="Vis_CrOu",Callback=function(v) Vis.crossOutline=v; applyCrosshair() end})
VisTab:CreateSlider({Name="Thickness",Range={1,8},Increment=1,CurrentValue=2,Flag="Vis_CrTh",Callback=function(v) Vis.crossThick=v; applyCrosshair() end})
VisTab:CreateSlider({Name="Length",Range={2,30},Increment=1,CurrentValue=8,Flag="Vis_CrLn",Callback=function(v) Vis.crossLen=v; applyCrosshair() end})
VisTab:CreateSlider({Name="Gap",Range={0,20},Increment=1,CurrentValue=4,Flag="Vis_CrGp",Callback=function(v) Vis.crossGap=v; applyCrosshair() end})
VisTab:CreateSlider({Name="Непрозрачность (%)",Range={10,100},Increment=5,Suffix="%",CurrentValue=100,Flag="Vis_CrOp",Callback=function(v) Vis.crossOpacity=v/100; applyCrosshair() end})
VisTab:CreateSection("Crosshair Presets")
-- [FIX] Notify in presets restored from BrightCrosshairV1
VisTab:CreateButton({Name="Пресет — Точка (компактный)",Callback=function() Vis.crossStyle="Dot"; Vis.crossThick=3; Vis.crossGap=0; Vis.crossLen=8; Vis.crossOpacity=1; applyCrosshair(); Rayfield:Notify({Title="Прицел",Content="Пресет: Точка",Duration=1.5}) end})
VisTab:CreateButton({Name="Пресет — Крест (тактический)",Callback=function() Vis.crossStyle="CrossDot"; Vis.crossThick=1; Vis.crossGap=3; Vis.crossLen=10; Vis.crossOpacity=1; applyCrosshair(); Rayfield:Notify({Title="Прицел",Content="Пресет: Тактический крест",Duration=1.5}) end})
VisTab:CreateButton({Name="Пресет — T-образный",Callback=function() Vis.crossStyle="T"; Vis.crossThick=2; Vis.crossGap=2; Vis.crossLen=8; Vis.crossOpacity=1; applyCrosshair(); Rayfield:Notify({Title="Прицел",Content="Пресет: T-образный",Duration=1.5}) end})

Rayfield:Notify({Title="Mega Suite v2.5 Fixed",Content="All sources restored 1:1.",Duration=4})
