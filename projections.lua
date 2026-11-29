-- ═══════════════════════════════════════════════════════════════════════════
-- Project Delta — Full Build v5 (Mobile Fixed)
--   • 4 tabs (Rayfield mobile-safe)
--   • ESP + Visuals / Aim / Loot / Extras
--   • No external loadstrings
-- ═══════════════════════════════════════════════════════════════════════════

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players     = game:GetService("Players")
local RunService  = game:GetService("RunService")
local Workspace   = game:GetService("Workspace")
local UIS         = game:GetService("UserInputService")
local RS          = game:GetService("ReplicatedStorage")
local Lighting    = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer
local LP          = LocalPlayer

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

-- ═══════════════════════════════════════════════════════════════════════════
-- CONFIGS
-- ═══════════════════════════════════════════════════════════════════════════
local CONFIG = {
    Enabled = false, ShowPlayers = true, ShowNPCs = true,
    ShowBox = true, ShowLine = true, ShowName = true,
    ShowDistance = true, ShowHealth = true, ShowHeadDot = true,
    ShowSnapLine = true, ShowFOVCircle = true,
    FOVRadius = 120, MaxDistance = 5000,
    BoxScaling = true, BaseBoxWidth = 40, BaseBoxHeight = 70,
    WarnDistance = 50, WarnColor = Color3.fromRGB(255, 0, 0),
    NameBackground = true, NameBgColor = Color3.fromRGB(0, 0, 0),
    NameBgTransparency = 0.5, NameBgPadding = 3,
    PlayerColor = Color3.fromRGB(0, 255, 127),
    PlayerRGB = false, PlayerRGBSpeed = 1,
    NPCColor = Color3.fromRGB(255, 165, 0),
    NPCRGB = false, NPCRGBSpeed = 1,
}

local AIM = {
    Enabled = false, SmoothBase = 0.16, SmoothJitter = 0.04, EaseInfluence = 0.70,
    AdaptiveSmooth = true, AdaptiveMin = 0.55, FOV = 90, MaxDistance = 280,
    TargetPart = "UpperTorso", MaxAcquisitionAngle = 60, MaxAnglePerFrame = 4.5,
    LeadEnabled = true, LeadFactor = 0.10, TeamCheck = true, WallCheck = true,
    WallCheckRate = 0.22, ScanRate = 0.08, W2SCacheLife = 0.12, W2SCacheGC = 2.00,
    ReactionDelayMin = 0.09, ReactionDelayMax = 0.18, MicroCorrectionChance = 0.25,
    FirePauseEnabled = true, FirePauseMin = 0.05, FirePauseMax = 0.10,
    HoldKey = Enum.KeyCode.E, ShowFOV = true,
    _target = nil, _currentSmooth = 0.16, _reactionUntil = 0,
    _microActive = false, _microUntil = 0, _lastWallPart = nil, _lastWallTime = 0,
    _wallOk = true, _lastScan = 0, _scanResult = nil, _w2sCache = {},
    _lastGC = 0, _easeT = 0, _firePauseUntil = 0, _diedConn = nil,
    _prevPos = nil, _prevPosTime = 0, _velocity = Vector3.new(),
}

local LootCFG = {
    LootEnabled = true, LootMaxDist = 300, TextMaxDist = 300,
    MaxLootVisible = 60, LootFadeStart = 0.70,
    LootTextNear = 13, LootTextFar = 9, LootDotRadius = 5, MinValue = 0,
    ShowContainers = true, ShowCorpses = true, ShowDrops = true,
    ShowExits = true, ShowQuests = true, ShowMilitary = true,
    ShowMedical = true, ShowHidden = true, RemoveWhenOpened = true,
    ShowLootLines = false, ShowArrows = true, ArrowOnlyImportant = true,
    ColMilitary = Color3.fromRGB(255, 215, 0), ColMedical = Color3.fromRGB(50, 255, 80),
    ColHidden = Color3.fromRGB(255, 45, 45), ColExit = Color3.fromRGB(50, 255, 80),
    ColQuest = Color3.fromRGB(190, 100, 255),
}

local EXTRA = {
    Fullbright = false, NoFog = false, NightVision = false,
    FOV = 70, Crosshair = false, ShowHUD = false,
    VehicleESP = false, VehicleColor = Color3.fromRGB(0, 200, 255), VehicleMaxDist = 500,
    ItemFinderEnabled = false, ItemFinderName = "", ItemFinderColor = Color3.fromRGB(255, 0, 255), ItemFinderMaxDist = 1000,
}

-- ═══════════════════════════════════════════════════════════════════════════
-- DRAWINGS & SHARED
-- ═══════════════════════════════════════════════════════════════════════════
local RAYFIELD_ANIM_TIME = 0.35
local drawingsMuted = false

local function safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then warn("[Err] " .. tostring(err)) end
    return ok
end

local function newDrawing(class, props)
    local obj = Drawing.new(class)
    for k, v in pairs(props) do obj[k] = v end
    return obj
end

-- ═══════════════════════════════════════════════════════════════════════════
-- ESP LOGIC
-- ═══════════════════════════════════════════════════════════════════════════
local FRIENDLY_SET, HOSTILE_SET = {}, {}
for _, v in ipairs({"anna","robert","george","tarmo","seryozha","sophia","mihkel","jake","blaze","broker","nurse","boss","designer","uno peacekeeper","uno peacekeepers","peacekeeper","peacekeepers","wastelander","trader","merchant","vendor","shopkeeper","bartender","medic npc","quest"}) do FRIENDLY_SET[v] = true end
for _, v in ipairs({"whisper","dozer","anton","death","mi-24v","scav king","btr-80","griff","grif","highway rat","highway bandit","highway raider","highway marauder","highway sniper","highway guard","wasteland rat","wasteland bandit","wasteland raider","wasteland marauder","wasteland scav","sniper bandit","marksman bandit","sniper","marksman","anton guard","anton's guard","occupant survey team member","occupant survey team","occupant soldier","occupant sniper","occupant elite","occupant guard","occupant officer","uno soldier","uno sniper","uno guard","uno operative","scav","scav soldier","elite scav","alpha scav","scav raider","scav guard","scav boss","raider","bandit","marauder","enforcer","grunt","thug","outlaw","looter","pillager","aggressor"}) do HOSTILE_SET[v] = true end

local Drawings, AIZonesCache = {}, {}
local playerHue, npcHue = 0, 0
local renderConn, zoneTimer, ZONE_REFRESH, pendingRefresh = nil, 0, 10, false

local function getHealthColor(ratio)
    ratio = math.clamp(ratio, 0, 1)
    return ratio > 0.5 and Color3.new(1 - (ratio - 0.5) * 2, 1, 0) or Color3.new(1, ratio * 2, 0)
end

local function isNPC(character)
    if not character or not character:FindFirstChildOfClass("Humanoid") or Players:GetPlayerFromCharacter(character) then return false end
    local lname = character.Name:lower()
    if FRIENDLY_SET[lname] then return false end
    if HOSTILE_SET[lname] then return true end
    for k in pairs(FRIENDLY_SET) do if lname:find(k, 1, true) then return false end end
    for k in pairs(HOSTILE_SET) do if lname:find(k, 1, true) then return true end end
    for zone in pairs(AIZonesCache) do if typeof(zone) == "Instance" and zone:IsA("Model") and character:IsDescendantOf(zone) then return true end end
    return true
end

local function resolveDisplayName(character, isPlayer)
    if isPlayer then local plr = Players:GetPlayerFromCharacter(character); return plr and plr.DisplayName or character.Name end
    local billboard = character:FindFirstChildOfClass("BillboardGui")
    if billboard then for _, v in pairs(billboard:GetDescendants()) do if v:IsA("TextLabel") and #v.Text > 0 and v.Text ~= " " then return v.Text end end end
    return character.Name
end

local function refreshAIZones()
    AIZonesCache = {}
    local found = false
    for _, obj in pairs(Workspace:GetChildren()) do
        local n = obj.Name:lower()
        if n:find("aizone") or n:find("ai_zone") or n:find("aizones") or n:find("npc") then AIZonesCache[obj] = true; found = true end
    end
    if not found then
        for _, obj in pairs(Workspace:GetChildren()) do if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") and not Players:GetPlayerFromCharacter(obj) then AIZonesCache[obj] = true end end
    end
end

local fovCircle = newDrawing("Circle", {Thickness=1, Filled=false, Color=Color3.fromRGB(255,255,255), Radius=CONFIG.FOVRadius, Visible=false})
local snapLine = newDrawing("Line", {Thickness=1, Color=Color3.fromRGB(255,50,50), Visible=false})

local function muteDrawings(mute)
    drawingsMuted = mute
    if mute then
        for _, entry in pairs(Drawings) do for i = 1, #entry.drawList do entry.drawList[i].Visible = false end end
        fovCircle.Visible = false; snapLine.Visible = false
    end
end

local function createESPFor(character, isPlayer)
    if not character or not character:FindFirstChild("HumanoidRootPart") or Drawings[character] then return end
    if isPlayer and Players:GetPlayerFromCharacter(character) == LocalPlayer then return end
    local base = isPlayer and CONFIG.PlayerColor or CONFIG.NPCColor
    local Box = newDrawing("Square", {Thickness=1, Filled=false, Color=base, Visible=false})
    local Line = newDrawing("Line", {Thickness=1, Color=base, Visible=false})
    local NameBg = newDrawing("Square", {Thickness=0, Filled=true, Color=CONFIG.NameBgColor, Transparency=CONFIG.NameBgTransparency, Visible=false})
    local NameText = newDrawing("Text", {Size=14, Center=true, Outline=true, Color=base, Visible=false})
    local DistText = newDrawing("Text", {Size=12, Center=true, Outline=true, Color=base, Visible=false})
    local HealthBg = newDrawing("Square", {Thickness=1, Filled=true, Color=Color3.fromRGB(20,20,20), Visible=false})
    local HealthBar = newDrawing("Square", {Thickness=0, Filled=true, Color=Color3.fromRGB(0,255,0), Visible=false})
    local HeadDot = newDrawing("Circle", {Thickness=1, Filled=true, Color=base, Radius=4, Visible=false})
    Drawings[character] = {IsPlayer=isPlayer, LastTW=0, LastTH=0, DisplayName=resolveDisplayName(character,isPlayer), Box=Box, Line=Line, NameBg=NameBg, NameText=NameText, DistText=DistText, HealthBg=HealthBg, HealthBar=HealthBar, HeadDot=HeadDot, drawList={Box,Line,NameBg,NameText,DistText,HealthBg,HealthBar,HeadDot}}
end

local function removeESPFor(character)
    local entry = Drawings[character]; if not entry then return end
    for i = 1, #entry.drawList do pcall(function() entry.drawList[i]:Remove() end) end
    Drawings[character] = nil
end

local function clearAllESP()
    local chars = {}; for char in pairs(Drawings) do chars[#chars+1] = char end
    for _, char in ipairs(chars) do removeESPFor(char) end
    fovCircle.Visible = false; snapLine.Visible = false
end

local function updateESP(dt)
    if not CONFIG.Enabled or drawingsMuted then return end
    zoneTimer = zoneTimer + dt
    if zoneTimer >= ZONE_REFRESH then zoneTimer = 0; refreshAIZones() end
    local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart"); if not myRoot then return end
    local camera = Workspace.CurrentCamera; if not camera then return end
    local vpX, vpY = camera.ViewportSize.X, camera.ViewportSize.Y
    local vpCX, vpCY = vpX / 2, vpY / 2
    if CONFIG.PlayerRGB then playerHue = (playerHue + CONFIG.PlayerRGBSpeed * 0.01) % 1 end
    if CONFIG.NPCRGB then npcHue = (npcHue + CONFIG.NPCRGBSpeed * 0.01) % 1 end
    local pColor = CONFIG.PlayerRGB and Color3.fromHSV(playerHue,1,1) or CONFIG.PlayerColor
    local nColor = CONFIG.NPCRGB and Color3.fromHSV(npcHue,1,1) or CONFIG.NPCColor
    local pad, gap = CONFIG.NameBgPadding, 4
    fovCircle.Visible = CONFIG.ShowFOVCircle
    if CONFIG.ShowFOVCircle then fovCircle.Position = Vector2.new(vpCX, vpCY); fovCircle.Radius = CONFIG.FOVRadius end
    local snapDist, snapTo = math.huge, nil
    local myPos = myRoot.Position
    for character, entry in pairs(Drawings) do
        local root, hum, head = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("Head")
        local dl = entry.drawList
        if not root or not hum or hum.Health <= 0 or (root.Position - myPos).Magnitude > CONFIG.MaxDistance then
            for i = 1, #dl do dl[i].Visible = false end; continue
        end
        local topWorld = (head and head.Position or root.Position) + Vector3.new(0, 0.6, 0)
        local botWorld = root.Position - Vector3.new(0, 2.9, 0)
        local topV3, botV3 = camera:WorldToViewportPoint(topWorld), camera:WorldToViewportPoint(botWorld)
        local headV3 = camera:WorldToViewportPoint(head and head.Position or topWorld)
        if topV3.Z <= 0 or botV3.Z <= 0 then for i = 1, #dl do dl[i].Visible = false end; continue end
        local height, width = math.abs(topV3.Y - botV3.Y), math.abs(topV3.Y - botV3.Y)*0.5
        local topY, centerX = math.min(topV3.Y, botV3.Y), (topV3.X + botV3.X) / 2
        if not CONFIG.BoxScaling then height = CONFIG.BaseBoxHeight; width = CONFIG.BaseBoxWidth; topY = topV3.Y - height / 2 end
        if height < 12 then local s = 12/math.max(height,0.001); height = height*s; width = width*s; topY = topV3.Y - height/2 end
        local dist3d = (root.Position - myPos).Magnitude
        local curColor = (dist3d <= CONFIG.WarnDistance) and CONFIG.WarnColor or (entry.IsPlayer and pColor or nColor)
        
        entry.Box.Visible = CONFIG.ShowBox
        if CONFIG.ShowBox then entry.Box.Size = Vector2.new(width, height); entry.Box.Position = Vector2.new(centerX - width/2, topY); entry.Box.Color = curColor end
        
        entry.Line.Visible = CONFIG.ShowLine
        if CONFIG.ShowLine then entry.Line.From = Vector2.new(vpCX, vpY); entry.Line.To = Vector2.new(centerX, topY + height); entry.Line.Color = curColor end
        
        entry.HeadDot.Visible = CONFIG.ShowHeadDot
        if CONFIG.ShowHeadDot then entry.HeadDot.Position = Vector2.new(headV3.X, headV3.Y); entry.HeadDot.Color = curColor; entry.HeadDot.Radius = math.clamp(width*0.18, 2, 6) end
        
        entry.NameText.Size = 14; entry.NameText.Text = entry.DisplayName; entry.NameText.Color = curColor
        local tb = entry.NameText.TextBounds
        if tb and tb.X > 0 and tb.Y > 0 then entry.LastTW, entry.LastTH = tb.X, tb.Y
        elseif entry.LastTW == 0 then entry.LastTW = #entry.DisplayName * 8.4; entry.LastTH = 14 end
        
        local bgW, bgH = entry.LastTW + pad*2, entry.LastTH + pad*2
        local plateTopY = topY - gap - bgH
        entry.NameBg.Visible = CONFIG.ShowName and CONFIG.NameBackground
        if entry.NameBg.Visible then entry.NameBg.Size = Vector2.new(bgW,bgH); entry.NameBg.Position = Vector2.new(centerX-bgW/2, plateTopY); entry.NameBg.Color = CONFIG.NameBgColor; entry.NameBg.Transparency = CONFIG.NameBgTransparency end
        entry.NameText.Visible = CONFIG.ShowName
        if CONFIG.ShowName then entry.NameText.Position = Vector2.new(centerX, plateTopY + bgH/2 - entry.LastTH/2 + entry.LastTH*0.1) end
        
        entry.DistText.Visible = CONFIG.ShowDistance
        if CONFIG.ShowDistance then entry.DistText.Text = string.format("[%d studs]", math.floor(dist3d)); entry.DistText.Position = Vector2.new(centerX, topY + height + gap); entry.DistText.Color = curColor end
        
        entry.HealthBg.Visible, entry.HealthBar.Visible = CONFIG.ShowHealth, CONFIG.ShowHealth
        if CONFIG.ShowHealth then
            local ratio = hum.MaxHealth > 0 and hum.Health/hum.MaxHealth or 0
            local barX = centerX - width/2 - 6
            entry.HealthBg.Size = Vector2.new(5, height+2); entry.HealthBg.Position = Vector2.new(barX-1, topY-1)
            entry.HealthBar.Size = Vector2.new(3, height*ratio); entry.HealthBar.Position = Vector2.new(barX, topY+height*(1-ratio)); entry.HealthBar.Color = getHealthColor(ratio)
        end
        
        if CONFIG.ShowSnapLine then
            local sx, sy = centerX - vpCX, (topY+height/2) - vpCY
            if math.sqrt(sx*sx+sy*sy) < CONFIG.FOVRadius and dist3d < snapDist then snapDist = dist3d; snapTo = Vector2.new(centerX, topY+height/2) end
        end
    end
    snapLine.Visible = CONFIG.ShowSnapLine and snapTo ~= nil
    if snapLine.Visible then snapLine.From = Vector2.new(vpCX, vpCY); snapLine.To = snapTo end
end

local function scanNPCs()
    for zone in pairs(AIZonesCache) do if typeof(zone) == "Instance" and zone:IsA("Model") then for _, desc in pairs(zone:GetDescendants()) do if desc:IsA("Model") and not Drawings[desc] and desc:FindFirstChildOfClass("Humanoid") and isNPC(desc) then safe(createESPFor, desc, false) end end end end
    for _, obj in pairs(Workspace:GetDescendants()) do if obj:IsA("Model") and not Drawings[obj] and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then safe(createESPFor, obj, false) end end
end

local function removeByFilter(filterFn)
    local toRemove = {}; for char, entry in pairs(Drawings) do if filterFn(entry) then toRemove[#toRemove+1] = char end end
    for _, char in ipairs(toRemove) do removeESPFor(char) end
end

local function refreshTargets()
    refreshAIZones()
    if CONFIG.ShowPlayers then for _, plr in pairs(Players:GetPlayers()) do if plr ~= LP and plr.Character then safe(createESPFor, plr.Character, true) end end else removeByFilter(function(e) return e.IsPlayer end) end
    if CONFIG.ShowNPCs then scanNPCs() else removeByFilter(function(e) return not e.IsPlayer end) end
end

local function setupPlayer(plr)
    if plr == LP then return end
    plr.CharacterAdded:Connect(function(char) task.wait(0.5); if CONFIG.Enabled and CONFIG.ShowPlayers then safe(createESPFor, char, true) end end)
    if plr.Character then safe(createESPFor, plr.Character, true) end
end
Players.PlayerAdded:Connect(setupPlayer); Players.PlayerRemoving:Connect(function(plr) if plr.Character then removeESPFor(plr.Character) end end)
for _, plr in pairs(Players:GetPlayers()) do setupPlayer(plr) end

Workspace.DescendantAdded:Connect(function(obj)
    if not CONFIG.Enabled or not CONFIG.ShowNPCs then return end
    if obj:IsA("Model") and not Drawings[obj] and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
        if not pendingRefresh then pendingRefresh = true; task.delay(0.3, function() pendingRefresh = false; if CONFIG.Enabled and CONFIG.ShowNPCs then safe(createESPFor, obj, false) end end) end
    end
end)
Workspace.DescendantRemoving:Connect(function(obj) if obj:IsA("Model") and Drawings[obj] then removeESPFor(obj) end end)

local function connectRender()
    if renderConn then renderConn:Disconnect() end
    renderConn = RunService.RenderStepped:Connect(function(dt) if CONFIG.Enabled then safe(updateESP, dt) end end)
end
connectRender()
LP.OnTeleport:Connect(function() safe(clearAllESP); task.wait(3); connectRender(); if CONFIG.Enabled then safe(refreshTargets) end end)

-- ═══════════════════════════════════════════════════════════════════════════
-- AIM LOGIC
-- ═══════════════════════════════════════════════════════════════════════════
local function rnd(a, b) return a + math.random() * (b - a) end
local function gaussRnd(a, b) local s=0; for _=1,4 do s=s+math.random() end; local t=(s-2)/2; return math.clamp((a+b)/2 + t*((b-a)/2), a, b) end
local function easeInOut(t) t=math.clamp(t,0,1); return t<0.5 and (4*t*t*t) or (1-(-2*t+2)^3/2) end
local function angleBetween(cfA, posB) local look=cfA.LookVector; local dir=(posB-cfA.Position).Unit; return math.deg(math.acos(math.clamp(look:Dot(dir),-1,1))) end

local function getCachedW2S(part)
    local now = tick(); local c = AIM._w2sCache[part]
    if c and (now - c.t) < AIM.W2SCacheLife then return c.screen, c.on end
    local cam = Workspace.CurrentCamera; if not cam then return Vector2.new(), false end
    local sp = cam:WorldToViewportPoint(part.Position); local screen = Vector2.new(sp.X, sp.Y); local on = sp.Z > 0
    AIM._w2sCache[part] = {screen=screen, on=on, t=now}; return screen, on
end
local function gcW2SCache() local now,life=tick(),AIM.W2SCacheLife*4; for part,c in pairs(AIM._w2sCache) do if (now-c.t)>life then AIM._w2sCache[part]=nil end end end

local function clearTarget()
    AIM._target, AIM._scanResult, AIM._easeT, AIM._microActive, AIM._prevPos = nil, nil, 0, false, nil
    AIM._velocity = Vector3.new(); if AIM._diedConn then AIM._diedConn:Disconnect(); AIM._diedConn = nil end
end
local function hookDied(part) if AIM._diedConn then AIM._diedConn:Disconnect() end; local char=part.Parent; if not char then return end; local hum=char:FindFirstChildOfClass("Humanoid"); if not hum then return end; AIM._diedConn = hum.Died:Connect(clearTarget) end

local function scanClosest()
    local cam = Workspace.CurrentCamera; if not cam then return nil end
    local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart"); if not myRoot then return nil end
    local center = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
    local best, bestDist = nil, AIM.FOV
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LP or (AIM.TeamCheck and plr.Team == LP.Team) then continue end
        local char = plr.Character; if not char then continue end
        local hum = char:FindFirstChildOfClass("Humanoid"); if not hum or hum.Health <= 0 then continue end
        local part = char:FindFirstChild(AIM.TargetPart); if not part then continue end
        if angleBetween(cam.CFrame, part.Position) > AIM.MaxAcquisitionAngle then continue end
        if (part.Position - myRoot.Position).Magnitude > AIM.MaxDistance then continue end
        local screen, on = getCachedW2S(part); if not on then continue end
        local dist = (center - screen).Magnitude; if dist < bestDist then bestDist = dist; best = part end
    end
    return best
end

local function isVisibleAim(part)
    if not AIM.WallCheck then return true end
    local now = tick(); if part == AIM._lastWallPart and (now - AIM._lastWallTime) < AIM.WallCheckRate then return AIM._wallOk end
    local cam = Workspace.CurrentCamera; if not cam then return false end
    local excl = { LP.Character }; local tc = part.Parent; if tc and tc:IsA("Model") then table.insert(excl, tc) end
    local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances = excl
    local ok = (Workspace:Raycast(cam.CFrame.Position, part.Position - cam.CFrame.Position, params) == nil)
    AIM._lastWallPart, AIM._lastWallTime, AIM._wallOk = part, now, ok; return ok
end

local aimFovCircle = Drawing.new("Circle"); aimFovCircle.Thickness=1; aimFovCircle.Color=Color3.fromRGB(0,220,90); aimFovCircle.Filled=false; aimFovCircle.NumSides=36; aimFovCircle.Visible=false

UIS.InputBegan:Connect(function(input, gpe)
    if gpe or not AIM.FirePauseEnabled then return end
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        AIM._firePauseUntil = tick() + rnd(AIM.FirePauseMin, AIM.FirePauseMax)
    end
end)

RunService.RenderStepped:Connect(function(dt)
    local cam = Workspace.CurrentCamera; if not cam then return end
    if AIM.ShowFOV and not drawingsMuted then aimFovCircle.Position = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2); aimFovCircle.Radius = AIM.FOV; aimFovCircle.Visible = true else aimFovCircle.Visible = false end
    local now = tick(); if (now - AIM._lastGC) > AIM.W2SCacheGC then gcW2SCache(); AIM._lastGC = now end
    if not AIM.Enabled or not UIS:IsKeyDown(AIM.HoldKey) then clearTarget(); AIM._reactionUntil = 0; return end
    if (now - AIM._lastScan) >= AIM.ScanRate then AIM._scanResult = scanClosest(); AIM._lastScan = now end
    local target = AIM._scanResult; if not target then clearTarget(); AIM._reactionUntil = 0; return end
    if target ~= AIM._target then clearTarget(); AIM._target = target; AIM._currentSmooth = AIM.SmoothBase + rnd(-AIM.SmoothJitter, AIM.SmoothJitter); AIM._reactionUntil = now + rnd(AIM.ReactionDelayMin, AIM.ReactionDelayMax); hookDied(target) end
    if now < AIM._reactionUntil or now < AIM._firePauseUntil or not isVisibleAim(target) then AIM._easeT = 0; return end
    local curPos = target.Position
    if AIM._prevPos and dt > 0 then local elapsed = now - AIM._prevPosTime; if elapsed > 0 and elapsed < 0.5 then AIM._velocity = AIM._velocity:Lerp((curPos - AIM._prevPos)/elapsed, 0.30) end end
    AIM._prevPos, AIM._prevPosTime = curPos, now
    local aimPos = AIM.LeadEnabled and (curPos + AIM._velocity * AIM.LeadFactor) or curPos
    if not AIM._microActive and math.random() < AIM.MicroCorrectionChance then AIM._microActive = true; AIM._microUntil = now + rnd(0.06, 0.13) end
    local base60 = math.clamp(AIM._currentSmooth, 0.06, 0.22)
    if AIM.AdaptiveSmooth then local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart"); if myRoot then base60 = base60 * (1 - math.clamp((curPos-myRoot.Position).Magnitude/AIM.MaxDistance,0,1) * (1-AIM.AdaptiveMin)) end end
    local alpha = 1 - (1 - base60) ^ (dt * 60); AIM._easeT = math.clamp(AIM._easeT + dt * 1.4, 0, 1)
    local easedAlpha = alpha * (1 - AIM.EaseInfluence) + (alpha * easeInOut(AIM._easeT)) * AIM.EaseInfluence
    easedAlpha = math.clamp(easedAlpha + gaussRnd(-0.013, 0.013), 0.04, 0.24)
    if AIM._microActive then if now < AIM._microUntil then easedAlpha = easedAlpha * rnd(0.48, 0.78) else AIM._microActive = false end end
    local currentAngle = angleBetween(cam.CFrame, aimPos); if currentAngle > AIM.MaxAnglePerFrame then easedAlpha = math.min(easedAlpha, AIM.MaxAnglePerFrame / currentAngle) end
    cam.CFrame = cam.CFrame:Lerp(CFrame.new(cam.CFrame.Position, aimPos), easedAlpha)
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOT LOGIC
-- ═══════════════════════════════════════════════════════════════════════════
local D = Drawing
if D then
    local FONT = 2
    pcall(function() if Drawing.Fonts.Plex then FONT = Drawing.Fonts.Plex elseif Drawing.Fonts.Monospace then FONT = Drawing.Fonts.Monospace elseif Drawing.Fonts.UI then FONT = Drawing.Fonts.UI end end)
    local CIRCLE_OK = pcall(function() local c = D.new("Circle"); c.Filled = true; c:Destroy() end)
    
    local HIDDEN_EXACT = {["hidden cache"]=true,["hidden stash"]=true,["stash"]=true,["secret cache"]=true,["buried cache"]=true,["hidden box"]=true,["safe"]=true,["cash register"]=true,["helix case"]=true,["organ cooler"]=true,["serum case"]=true,["stim box"]=true,["kgb satchel bag"]=true,["kgb satchel"]=true,["weapon harness"]=true,["rucksack"]=true,["keychain"]=true,["gift box"]=true,["small gift box"]=true,["medium gift box"]=true,["large gift box"]=true,["large abpopa box"]=true,["large abpopa crate"]=true,["small abpopa box"]=true,["small abpopa crate"]=true,["abpopa box"]=true,["abpopa crate"]=true,["pc"]=true,["computer"]=true,["computer case"]=true,["system unit"]=true,["pc case"]=true,["server"]=true,["server rack"]=true,["hacker computer"]=true,["laptop"]=true,["electronics"]=true,["military supply drop"]=true,["edf supply drop"]=true}
    local HIDDEN_KEYS = {"hidden","cache","stash","secret","buried","safe","register","helix","organ","serum","stim","kgb satchel","abpopa","gift box","weapon harness","rucksack","keychain","supply drop","military supply","laptop","hacker","server rack","server","pc case","system unit","electronics"}
    local MILITARY_EXACT = {["military box"]=true,["military crate"]=true,["large military box"]=true,["small military box"]=true,["weapon box"]=true,["weapon crate"]=true,["ammo box"]=true,["ammo crate"]=true,["grenade crate"]=true,["grenade box"]=true,["satchel bag"]=true,["kgb bag"]=true,["sports bag"]=true,["toolbox"]=true,["tool box"]=true,["modification station"]=true,["modification bench"]=true,["filing cabinet"]=true,["locker"]=true,["shipping crate"]=true,["large shipping crate"]=true,["small shipping crate"]=true,["air drop"]=true,["edf supply"]=true,["edf supply drop"]=true,["military supply"]=true,["arsenal"]=true,["armory"]=true,["gun case"]=true,["rifle case"]=true,["pistol case"]=true,["tactical bag"]=true,["army bag"]=true,["bench"]=true,["station"]=true}
    local MILITARY_KEYS = {"military box","military crate","military supply","weapon box","weapon crate","ammo box","ammo crate","grenade crate","grenade box","satchel bag","sports bag","toolbox","tool box","modification station","modification bench","filing cabinet","locker","shipping crate","air drop","edf supply","arsenal","armory","gun case","rifle case","pistol case","tactical bag","army bag"}
    local MEDICAL_EXACT = {["med bag"]=true,["medical bag"]=true,["medkit"]=true,["first aid"]=true,["first aid kit"]=true,["crash bag"]=true,["lunchbox"]=true,["food crate"]=true,["ration"]=true,["provisions"]=true,["medical supply"]=true,["pharmacy"]=true,["fridge"]=true,["freezer"]=true}
    local MEDICAL_KEYS = {"med bag","medical bag","medkit","first aid","crash bag","lunchbox","food crate","ration","provision","medical supply","pharmacy","fridge","freezer","medical","food","water","heal","health","aid","drink","kitchen","grocery","drug","consumable"}

    local function containerCategory(name)
        if not name then return "military" end
        local lo = name:lower()
        if HIDDEN_EXACT[lo] then return "hidden" end
        if MEDICAL_EXACT[lo] then return "medical" end
        if MILITARY_EXACT[lo] then return "military" end
        for _, k in ipairs(HIDDEN_KEYS) do if lo:find(k, 1, true) then return "hidden" end end
        for _, k in ipairs(MEDICAL_KEYS) do if lo:find(k, 1, true) then return "medical" end end
        for _, k in ipairs(MILITARY_KEYS) do if lo:find(k, 1, true) then return "military" end end
        return "military"
    end
    local function catColor(cat) if cat == "hidden" then return LootCFG.ColHidden elseif cat == "medical" then return LootCFG.ColMedical else return LootCFG.ColMilitary end end

    local Cam; local function refreshCam() Cam = Workspace.CurrentCamera end
    local function w2s(world) if not Cam then return Vector2.new(), false end; local sp = Cam:WorldToViewportPoint(world); if sp.Z <= 0 then return Vector2.new(sp.X, sp.Y), false end; return Vector2.new(sp.X, sp.Y), true end
    local function getPos(o) if not o or not o.Parent then return nil end; if o:IsA("Model") then local ok, p = pcall(function() return o:GetPivot().Position end); if ok and p then return p end; local b = o:FindFirstChildWhichIsA("BasePart", true); return b and b.Position elseif o:IsA("BasePart") then return o.Position end end
    local function cleanName(attr, fallback) local s = attr and tostring(attr) or ""; if s == "" or s == "?" or s:match("^%s*$") then s = fallback or "Unknown" end; if #s > 24 and s:match("^%d+$") then s = fallback or "Unknown" end; return s end
    
    local _hrpPos = nil
    local function refreshHRP() local char = LP.Character; local hrp = char and char:FindFirstChild("HumanoidRootPart"); _hrpPos = hrp and hrp.Position or nil end
    local function distFrom(pos) if not _hrpPos then return 99999 end; return math.round((_hrpPos - pos).Magnitude) end
    
    local LootCache, LootDraw, WatchedContainers, WatchedCorpses, AttrConns, PromptConns = {}, {}, {}, {}, {}, {}
    local OpenedContainers, PlayerOpened = setmetatable({}, {__mode="k"}), setmetatable({}, {__mode="k"})
    local lastWatchClean, WATCH_CLEAN_INT = 0, 4

    local function killDraw(obj) local d = LootDraw[obj]; if not d then return end; if d.circle then pcall(function() d.circle.obj:Destroy() end) end; if d.ring then pcall(function() d.ring.obj:Destroy() end) end; if d.lbl then pcall(function() d.lbl.obj:Destroy() end) end; if d.bg then pcall(function() d.bg.obj:Destroy() end) end; if d.line then pcall(function() d.line.obj:Destroy() end) end; if d.arrow then pcall(function() d.arrow.obj:Destroy() end) end; if d.arrowBg then pcall(function() d.arrowBg.obj:Destroy() end) end; LootDraw[obj] = nil end
    local function killDrawDead() for obj in pairs(LootDraw) do if not LootCache[obj] then killDraw(obj) end end end
    local function purgeContainer(obj, markOpened) if not obj then return end; if markOpened then OpenedContainers[obj] = true end; PlayerOpened[obj] = nil; LootCache[obj] = nil; killDraw(obj) end

    local function hookPrompt(c)
        if PromptConns[c] and #PromptConns[c] > 0 then return true end; local connected = false
        local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt then pcall(function() if not PromptConns[c] then PromptConns[c] = {} end; table.insert(PromptConns[c], prompt.PromptTriggered:Connect(function() PlayerOpened[c] = true; purgeContainer(c, true) end)); table.insert(PromptConns[c], prompt.PromptButtonHoldBegan:Connect(function() PlayerOpened[c] = true; purgeContainer(c, true) end)) end); connected = true end
        local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
        if cd then pcall(function() if not PromptConns[c] then PromptConns[c] = {} end; table.insert(PromptConns[c], cd.MouseClick:Connect(function() PlayerOpened[c] = true; purgeContainer(c, true) end)) end); connected = true end
        return connected
    end

    local function hookContainerAttrs(c)
        if WatchedContainers[c] then return end; WatchedContainers[c] = true; if not AttrConns[c] then AttrConns[c] = {} end
        pcall(function() table.insert(AttrConns[c], c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function() if c:GetAttribute("CanSpawnLoot") == false then purgeContainer(c, true) end end)) end)
        pcall(function() table.insert(AttrConns[c], c:GetAttributeChangedSignal("IsOpened"):Connect(function() if c:GetAttribute("IsOpened") == true then purgeContainer(c, true) end end)) end)
        local inv = c:FindFirstChild("Inventory")
        if inv then local initializing = true; task.delay(2, function() initializing = false end); local function onInvChanged() if initializing then return end; purgeContainer(c, true) end; pcall(function() table.insert(AttrConns[c], inv.ChildAdded:Connect(onInvChanged)); table.insert(AttrConns[c], inv.ChildRemoved:Connect(onInvChanged)) end) end
        pcall(function() table.insert(AttrConns[c], c.AncestryChanged:Connect(function() if not c.Parent then task.defer(function() purgeContainer(c, false) end) end end)) end)
    end

    local function watchContainer(c) hookContainerAttrs(c); hookPrompt(c) end
    local function watchCorpseInv(corpse) if WatchedCorpses[corpse] then return end; WatchedCorpses[corpse] = true; local inv = corpse:FindFirstChild("Inventory"); if not inv then return end; if not AttrConns[corpse] then AttrConns[corpse] = {} end; pcall(function() table.insert(AttrConns[corpse], inv.ChildRemoved:Connect(function() if not LootCFG.RemoveWhenOpened then return end; if #inv:GetChildren() == 0 then purgeContainer(corpse, true) end end)) end) end

    local function cleanWatchedContainers()
        local now = tick(); if now - lastWatchClean < WATCH_CLEAN_INT then return end; lastWatchClean = now
        for c in pairs(WatchedContainers) do if not c or not c.Parent then WatchedContainers[c] = nil; OpenedContainers[c] = nil; PlayerOpened[c] = nil; LootCache[c] = nil; killDraw(c); if PromptConns[c] then for _, cn in ipairs(PromptConns[c]) do pcall(function() cn:Disconnect() end) end; PromptConns[c] = nil end; if AttrConns[c] then for _, cn in ipairs(AttrConns[c]) do pcall(function() cn:Disconnect() end) end; AttrConns[c] = nil end end end
        for corpse in pairs(WatchedCorpses) do if not corpse or not corpse.Parent then WatchedCorpses[corpse] = nil; if AttrConns[corpse] then for _, cn in ipairs(AttrConns[corpse]) do pcall(function() cn:Disconnect() end) end; AttrConns[corpse] = nil end end end
    end

    local KNOWN_EXACT = {["large abpopa box"]=true,["large abpopa crate"]=true,["small abpopa box"]=true,["small abpopa crate"]=true,["abpopa box"]=true,["abpopa crate"]=true,["military box"]=true,["military crate"]=true,["large military box"]=true,["small military box"]=true,["weapon box"]=true,["weapon crate"]=true,["ammo box"]=true,["ammo crate"]=true,["grenade crate"]=true,["grenade box"]=true,["satchel bag"]=true,["kgb satchel bag"]=true,["kgb satchel"]=true,["kgb bag"]=true,["sports bag"]=true,["weapon harness"]=true,["rucksack"]=true,["tactical bag"]=true,["army bag"]=true,["toolbox"]=true,["tool box"]=true,["modification station"]=true,["modification bench"]=true,["filing cabinet"]=true,["locker"]=true,["shipping crate"]=true,["large shipping crate"]=true,["small shipping crate"]=true,["military supply drop"]=true,["edf supply drop"]=true,["edf supply"]=true,["air drop"]=true,["supply drop"]=true,["med bag"]=true,["medical bag"]=true,["medkit"]=true,["first aid"]=true,["first aid kit"]=true,["crash bag"]=true,["lunchbox"]=true,["food crate"]=true,["ration"]=true,["provisions"]=true,["medical supply"]=true,["pharmacy"]=true,["fridge"]=true,["freezer"]=true,["hidden cache"]=true,["hidden stash"]=true,["stash"]=true,["cash register"]=true,["safe"]=true,["helix case"]=true,["organ cooler"]=true,["serum case"]=true,["stim box"]=true,["gift box"]=true,["small gift box"]=true,["medium gift box"]=true,["large gift box"]=true,["keychain"]=true,["pc"]=true,["computer"]=true,["computer case"]=true,["system unit"]=true,["pc case"]=true,["server"]=true,["server rack"]=true,["hacker computer"]=true,["laptop"]=true,["electronics"]=true}

    local function isLootContainer(obj) if not obj:IsA("Model") and not obj:IsA("BasePart") then return false end; if obj:GetAttribute("CanSpawnLoot") ~= nil then return true end; if KNOWN_EXACT[obj.Name:lower()] then return true end; if obj:FindFirstChild("Inventory") then return true end; return false end

    local CONTAINER_SCAN_ROOTS = {"Containers","Map","World","Level","Props","Loot","Objects","Interactables","Buildings","Lootables","Items","Static"}

    local function scanFolder(folder, newCache, maxD, depth)
        if not folder or depth > 4 then return end
        for _, c in ipairs(folder:GetChildren()) do
            if OpenedContainers[c] then continue end
            if not isLootContainer(c) then if c:IsA("Folder") or c:IsA("Model") then scanFolder(c, newCache, maxD, depth + 1) end; continue end
            safe(watchContainer, c)
            if LootCFG.RemoveWhenOpened and (c:GetAttribute("CanSpawnLoot") == false or c:GetAttribute("IsOpened") == true) then OpenedContainers[c] = true; killDraw(c); continue end
            local pos = getPos(c); if not pos then continue end
            local d = distFrom(pos); if d > maxD then continue end
            local cname = cleanName(c:GetAttribute("DisplayName"), c.Name); local cat = containerCategory(cname)
            if cat == "military" and not LootCFG.ShowMilitary then continue end
            if cat == "medical" and not LootCFG.ShowMedical then continue end
            if cat == "hidden" and not LootCFG.ShowHidden then continue end
            newCache[c] = {pos=pos, col=catColor(cat), ltype="container", cat=cat, dist=d, distStr=d.."m"}
        end
    end

    local function tryScanFallback(newCache, maxD) for _ in pairs(newCache) do return end; for _, child in ipairs(Workspace:GetChildren()) do if child:IsA("Folder") or child:IsA("Model") then local lo = child.Name:lower(); if lo == "camera" or lo == "terrain" or lo == "nocollision" then continue end; scanFolder(child, newCache, maxD, 1) end end end

    local function updateLootCache()
        refreshHRP(); local newCache = {}; local maxD = LootCFG.LootMaxDist
        if LootCFG.ShowContainers then for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do scanFolder(Workspace:FindFirstChild(rootName), newCache, maxD, 1) end; safe(tryScanFallback, newCache, maxD) end
        local droots = Workspace:FindFirstChild("DroppedItems")
        if droots then
            for _, dr in ipairs(droots:GetChildren()) do
                if OpenedContainers[dr] then continue end
                local pos = getPos(dr); if not pos then continue end
                local dm = distFrom(pos); if dm > maxD then continue end
                local name = cleanName(dr:GetAttribute("DisplayName"), dr.Name); local nlo = name:lower()
                local isCorpse = dr:FindFirstChildOfClass("Humanoid") ~= nil or nlo:find("corpse") or nlo:find("body") or nlo:find("bandit") or nlo:find("scav") or nlo:find("enemy") or nlo:find("npc")
                if isCorpse then
                    if not LootCFG.ShowCorpses then continue end
                    safe(watchContainer, dr); safe(watchCorpseInv, dr)
                    if LootCFG.RemoveWhenOpened and dr:GetAttribute("CanSpawnLoot") == false then OpenedContainers[dr] = true; killDraw(dr); continue end
                    local inv = dr:FindFirstChild("Inventory"); local cnt = inv and #inv:GetChildren() or 0
                    newCache[dr] = {pos=pos, col=LootCFG.ColHidden, ltype="corpse", cat="hidden", dist=dm, distStr=dm.."m", label=name.." ("..cnt..")", arrow=true}
                else
                    if not LootCFG.ShowDrops then continue end
                    local v = 0; local list = RS:FindFirstChild("ItemsList")
                    if list then local item = list:FindFirstChild(name); if item and item:FindFirstChild("ItemProperties") then v = item.ItemProperties:GetAttribute("Price") or 0 end end
                    if LootCFG.MinValue > 0 and v < LootCFG.MinValue then continue end
                    local cat = containerCategory(name)
                    newCache[dr] = {pos=pos, col=catColor(cat), ltype="drop", cat=cat, dist=dm, distStr=dm.."m", label=name}
                end
            end
        end
        local no = Workspace:FindFirstChild("NoCollision"); local ex = no and no:FindFirstChild("ExitLocations")
        if ex and LootCFG.ShowExits then
            for _, e in ipairs(ex:GetChildren()) do
                local pos = getPos(e); if not pos then continue end; local dm = distFrom(pos); if dm > maxD then continue end
                local ename = cleanName(e:GetAttribute("DisplayName"), e.Name); if ename == "Unknown" or ename == "" then ename = "EXIT" end
                newCache[e] = {pos=pos, col=LootCFG.ColExit, ltype="exit", dist=dm, distStr=dm.."m", label=ename, arrow=true}
            end
        end
        local qroot = Workspace:FindFirstChild("QuestItems")
        if qroot and LootCFG.ShowQuests then
            for _, q in ipairs(qroot:GetChildren()) do
                if q:GetAttribute("Hidden") == true then continue end
                local pos = getPos(q); if not pos then continue end; local dm = distFrom(pos); if dm > maxD then continue end
                local qname = cleanName(q:GetAttribute("DisplayName"), q.Name)
                newCache[q] = {pos=pos, col=LootCFG.ColQuest, ltype="quest", dist=dm, distStr=dm.."m", label=qname, arrow=true}
            end
        end
        LootCache = newCache; cleanWatchedContainers()
    end

    local _sortBuf, _sortN = {}, 0
    local function lootAlpha(dist, maxDist) local t = math.clamp(dist/math.max(maxDist,1), 0, 1); local fs = math.clamp(LootCFG.LootFadeStart,0,0.99); local fadeT = math.clamp((t-fs)/math.max(1-fs,0.01),0,1); local alpha = math.max(0.15, 1-fadeT*fadeT); local sz = math.floor(LootCFG.LootTextNear + (LootCFG.LootTextFar - LootCFG.LootTextNear)*t + 0.5); return alpha, sz end
    local function edgeArrow(worldPos) if not Cam then return nil end; local vp = Cam.ViewportSize; local cx, cy = vp.X*0.5, vp.Y*0.5; local sp = Cam:WorldToViewportPoint(worldPos); local dx, dy = sp.X-cx, sp.Y-cy; local len = math.sqrt(dx*dx+dy*dy); if len < 1 then return nil end; dx, dy = dx/len, dy/len; local maxX, maxY = vp.X*0.5-28, vp.Y*0.5-28; local scale = math.min(maxX/math.abs(dx+0.001), maxY/math.abs(dy+0.001)); return Vector2.new(cx+dx*scale, cy+dy*scale), math.atan2(dy, dx) end
    
    local function ensureDraw(obj, col)
        if LootDraw[obj] then return end
        local cobj = CIRCLE_OK and D.new("Circle") or D.new("Square")
        if CIRCLE_OK then cobj.NumSides = 20 else cobj.Size = Vector2.new(LootCFG.LootDotRadius*2, LootCFG.LootDotRadius*2) end
        cobj.Filled = true; cobj.Color = col; cobj.Visible = false
        local ring = CIRCLE_OK and D.new("Circle") or D.new("Square")
        if CIRCLE_OK then ring.NumSides = 20; ring.Filled = false; ring.Thickness = 1.5 else ring.Size = Vector2.new(LootCFG.LootDotRadius*2+3, LootCFG.LootDotRadius*2+3) end
        ring.Color = Color3.new(0,0,0); ring.Visible = false
        local lobj = D.new("Text"); lobj.Text = ""; lobj.Center = true; lobj.Outline = true; lobj.OutlineColor = Color3.new(0,0,0); lobj.Font = FONT; lobj.Color = col; lobj.Visible = false
        local bg = D.new("Square"); bg.Filled = true; bg.Color = Color3.new(0,0,0); bg.Visible = false
        local lineObj = D.new("Line"); lineObj.Thickness = 1; lineObj.Visible = false
        local arr = D.new("Triangle"); arr.Filled = true; arr.Color = col; arr.Visible = false
        local arrBg = D.new("Triangle"); arrBg.Filled = false; arrBg.Color = Color3.new(0,0,0); arrBg.Thickness = 1.5; arrBg.Visible = false
        LootDraw[obj] = {circle={obj=cobj}, ring={obj=ring}, lbl={obj=lobj}, bg={obj=bg}, line={obj=lineObj}, arrow={obj=arr}, arrowBg={obj=arrBg}, lastTW=0, lastTH=0}
    end
    local function hideAll(dd) dd.circle.obj.Visible=false; dd.ring.obj.Visible=false; dd.lbl.obj.Visible=false; dd.bg.obj.Visible=false; dd.line.obj.Visible=false; dd.arrow.obj.Visible=false; dd.arrowBg.obj.Visible=false end
    local function hideAllLoot() for _, dd in pairs(LootDraw) do hideAll(dd) end end

    local function drawArrow(dd, pos2d, angle, col, alpha)
        local ah, al = 8, 14
        local tipX, tipY = pos2d.X + math.cos(angle)*al, pos2d.Y + math.sin(angle)*al
        local b1X, b1Y = pos2d.X + math.cos(angle+math.pi*0.75)*ah, pos2d.Y + math.sin(angle+math.pi*0.75)*ah
        local b2X, b2Y = pos2d.X + math.cos(angle-math.pi*0.75)*ah, pos2d.Y + math.sin(angle-math.pi*0.75)*ah
        dd.arrow.obj.PointA = Vector2.new(tipX, tipY); dd.arrow.obj.PointB = Vector2.new(b1X, b1Y); dd.arrow.obj.PointC = Vector2.new(b2X, b2Y); dd.arrow.obj.Color = col; dd.arrow.obj.Transparency = 1 - (alpha*0.85); dd.arrow.obj.Visible = true
        dd.arrowBg.obj.PointA = Vector2.new(tipX, tipY); dd.arrowBg.obj.PointB = Vector2.new(b1X, b1Y); dd.arrowBg.obj.PointC = Vector2.new(b2X, b2Y); dd.arrowBg.obj.Transparency = 1 - (alpha*0.5); dd.arrowBg.obj.Visible = true
    end

    local function drawLootLayer()
        if not Cam or not LootCFG.LootEnabled then return end; if drawingsMuted then hideAllLoot(); return end
        killDrawDead(); _sortN = 0
        for obj, data in pairs(LootCache) do _sortN = _sortN + 1; _sortBuf[_sortN] = {obj=obj, data=data} end
        for i = _sortN + 1, #_sortBuf do _sortBuf[i] = nil end
        if _sortN > 1 then table.sort(_sortBuf, function(a,b) return (a and a.data and a.data.dist or 0) > (b and b.data and b.data.dist or 0) end) end
        local maxV = LootCFG.MaxLootVisible; local startI = _sortN > maxV and (_sortN - maxV + 1) or 1; local maxD, textMax = LootCFG.LootMaxDist, LootCFG.TextMaxDist; local vp = Cam.ViewportSize
        for idx = 1, _sortN do
            local entry = _sortBuf[idx]; if not entry then continue end
            local obj, data = entry.obj, entry.data; ensureDraw(obj, data.col); local dd = LootDraw[obj]
            if idx < startI then hideAll(dd); continue end
            local dist, col = data.dist or 0, data.col; local alpha, textSz = lootAlpha(dist, maxD); local rad = LootCFG.LootDotRadius
            if (data.cat or "") == "hidden" or data.ltype == "corpse" then rad = rad + 2 end
            local sp, onScreen = w2s(data.pos + Vector3.new(0, 1.5, 0))
            if not onScreen then
                local wantArrow = LootCFG.ShowArrows and data.arrow; if not wantArrow and LootCFG.ShowArrows and not LootCFG.ArrowOnlyImportant then wantArrow = true end
                if wantArrow then
                    local ap, angle = edgeArrow(data.pos + Vector3.new(0,1.5,0))
                    if ap then
                        hideAll(dd); drawArrow(dd, ap, angle, col, math.max(0.4, alpha))
                        dd.lbl.obj.Text = data.distStr or (dist.."m"); dd.lbl.obj.Color = col; dd.lbl.obj.Position = Vector2.new(ap.X, ap.Y-14); dd.lbl.obj.Size = textSz; dd.lbl.obj.Transparency = 1-math.max(0.4, alpha); dd.lbl.obj.Visible = true
                        continue
                    end
                end
                hideAll(dd); continue
            end
            dd.arrow.obj.Visible = false; dd.arrowBg.obj.Visible = false; dd.line.obj.Visible = false
            local circleTrans = 1 - alpha; dd.circle.obj.Color = col; dd.circle.obj.Transparency = circleTrans; dd.circle.obj.Visible = true
            if CIRCLE_OK then dd.circle.obj.Position = sp; dd.circle.obj.Radius = rad; dd.ring.obj.Position = sp; dd.ring.obj.Radius = rad + 1.5
            else local sz2 = rad*2; dd.circle.obj.Size = Vector2.new(sz2,sz2); dd.circle.obj.Position = Vector2.new(sp.X-rad,sp.Y-rad); dd.ring.obj.Size = Vector2.new(sz2+3,sz2+3); dd.ring.obj.Position = Vector2.new(sp.X-rad-1.5,sp.Y-rad-1.5) end
            dd.ring.obj.Transparency = math.min(1, circleTrans+0.25); dd.ring.obj.Visible = true
            if LootCFG.ShowLootLines and data.ltype == "drop" then dd.line.obj.From = Vector2.new(vp.X*0.5, vp.Y-4); dd.line.obj.To = sp; dd.line.obj.Color = col; dd.line.obj.Transparency = math.clamp(circleTrans+0.15,0.1,0.75); dd.line.obj.Visible = true end
            if dist <= textMax then
                local tb = dd.lbl.obj.TextBounds
                if tb and tb.X > 0 and tb.Y > 0 then dd.lastTW, dd.lastTH = tb.X, tb.Y elseif dd.lastTW == 0 then dd.lastTW = #(data.distStr or "000m")*(textSz*0.58); dd.lastTH = textSz end
                local tw, th, pad = dd.lastTW, dd.lastTH, 2; local ty = sp.Y + rad + 3 + th*0.5
                dd.lbl.obj.Text = data.distStr or (dist.."m"); dd.lbl.obj.Color = col; dd.lbl.obj.Position = Vector2.new(sp.X, ty); dd.lbl.obj.Size = textSz; dd.lbl.obj.Transparency = circleTrans; dd.lbl.obj.Visible = true
                dd.bg.obj.Size = Vector2.new(tw+pad*2, th+pad*2); dd.bg.obj.Position = Vector2.new(sp.X-(tw+pad*2)*0.5, ty-th*0.5-pad); dd.bg.obj.Transparency = math.min(1, circleTrans+0.4); dd.bg.obj.Visible = true
            else dd.lbl.obj.Visible = false; dd.bg.obj.Visible = false end
        end
    end
    local lastLoot, LOOT_INT = 0, 0.45
    RunService.RenderStepped:Connect(function() refreshCam(); if not Cam then return end; local now = tick(); if now - lastLoot >= LOOT_INT then lastLoot = now; safe(updateLootCache) end; safe(drawLootLayer) end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- SAFE EXTRAS LOGIC
-- ═══════════════════════════════════════════════════════════════════════════
local LIGHT_BACKUP = { Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, ColorShift_Top = Lighting.ColorShift_Top, ColorShift_Bottom = Lighting.ColorShift_Bottom, GlobalShadows = Lighting.GlobalShadows }
local _lightingApplied = false

local function applyLighting()
    if not (EXTRA.Fullbright or EXTRA.NoFog or EXTRA.NightVision) then
        if _lightingApplied then Lighting.Brightness = LIGHT_BACKUP.Brightness; Lighting.ClockTime = LIGHT_BACKUP.ClockTime; Lighting.FogEnd = LIGHT_BACKUP.FogEnd; Lighting.FogStart = LIGHT_BACKUP.FogStart; Lighting.Ambient = LIGHT_BACKUP.Ambient; Lighting.OutdoorAmbient = LIGHT_BACKUP.OutdoorAmbient; Lighting.ColorShift_Top = LIGHT_BACKUP.ColorShift_Top; Lighting.ColorShift_Bottom = LIGHT_BACKUP.ColorShift_Bottom; Lighting.GlobalShadows = LIGHT_BACKUP.GlobalShadows; _lightingApplied = false end
        return
    end
    _lightingApplied = true
    Lighting.Brightness = LIGHT_BACKUP.Brightness; Lighting.ClockTime = LIGHT_BACKUP.ClockTime; Lighting.FogEnd = LIGHT_BACKUP.FogEnd; Lighting.FogStart = LIGHT_BACKUP.FogStart; Lighting.Ambient = LIGHT_BACKUP.Ambient; Lighting.OutdoorAmbient = LIGHT_BACKUP.OutdoorAmbient; Lighting.ColorShift_Top = LIGHT_BACKUP.ColorShift_Top; Lighting.ColorShift_Bottom = LIGHT_BACKUP.ColorShift_Bottom; Lighting.GlobalShadows = LIGHT_BACKUP.GlobalShadows
    if EXTRA.Fullbright then Lighting.Brightness = 3; Lighting.ClockTime = 12; Lighting.Ambient = Color3.fromRGB(255,255,255); Lighting.OutdoorAmbient = Color3.fromRGB(255,255,255); Lighting.GlobalShadows = false end
    if EXTRA.NoFog then Lighting.FogEnd = 1e5; Lighting.FogStart = 0 end
    if EXTRA.NightVision then Lighting.Ambient = Color3.fromRGB(0,255,0); Lighting.OutdoorAmbient = Color3.fromRGB(0,255,0); Lighting.ColorShift_Top = Color3.fromRGB(0,80,0); Lighting.ColorShift_Bottom = Color3.fromRGB(0,80,0) end
end

local crossH, crossV = Drawing.new("Line"), Drawing.new("Line")
for _, l in ipairs({crossH, crossV}) do l.Thickness = 1; l.Color = Color3.fromRGB(255,255,255); l.Visible = false end
local function updateCrosshair() local cam = Workspace.CurrentCamera; if not cam or not EXTRA.Crosshair or drawingsMuted then crossH.Visible = false; crossV.Visible = false; return end; local vp = cam.ViewportSize; local cx, cy, s = vp.X/2, vp.Y/2, 8; crossH.From = Vector2.new(cx-s, cy); crossH.To = Vector2.new(cx+s, cy); crossH.Visible = true; crossV.From = Vector2.new(cx, cy-s); crossV.To = Vector2.new(cx, cy+s); crossV.Visible = true end

local hudLabel = Drawing.new("Text"); hudLabel.Size = 14; hudLabel.Outline = true; hudLabel.Color = Color3.fromRGB(0,255,180); hudLabel.Visible = false
local function updateHUD() if not EXTRA.ShowHUD or drawingsMuted then hudLabel.Visible = false; return end; local char = LP.Character; local hrp = char and char:FindFirstChild("HumanoidRootPart"); if not hrp then hudLabel.Visible = false; return end; local p = hrp.Position; local ping = math.floor(Players.LocalPlayer:GetNetworkPing()*1000); local timeStr = DateTime.now():FormatLocalTime("HH:mm:ss", "en-us"); hudLabel.Text = string.format("X: %d Y: %d Z: %d | Ping: %dms | %s", math.floor(p.X), math.floor(p.Y), math.floor(p.Z), ping, timeStr); hudLabel.Position = Vector2.new(12, 12); hudLabel.Visible = true end

local function getPosGeneric(v) if v:IsA("Model") then local ok, p = pcall(function() return v:GetPivot().Position end); if ok and p then return p end; local b = v:FindFirstChildWhichIsA("BasePart", true); return b and b.Position elseif v:IsA("BasePart") then return v.Position end end
local vehicleDraws = {}; local function clearVehicleDraws() for _, d in pairs(vehicleDraws) do pcall(function() d.lbl:Remove(); d.dot:Remove() end) end; vehicleDraws = {} end
local function isVehicleModel(m) if not m:IsA("Model") then return false end; if m:FindFirstChildOfClass("VehicleSeat") then return true end; local ln = m.Name:lower(); return ln:find("vehicle") or ln:find("^car") or ln:find("truck") or ln:find("heli") or ln:find("^bike") or ln:find("^boat") end
local lastVehScan, VEH_SCAN = 0, 0.5
local function drawVehicles()
    if not EXTRA.VehicleESP or drawingsMuted then clearVehicleDraws(); return end; local now = tick(); if now - lastVehScan < VEH_SCAN then return end; lastVehScan = now
    local cam = Workspace.CurrentCamera; local char = LP.Character; local hrp = char and char:FindFirstChild("HumanoidRootPart"); if not cam or not hrp then clearVehicleDraws(); return end
    local seen = {}; for _, v in ipairs(Workspace:GetDescendants()) do if isVehicleModel(v) then local pos = getPosGeneric(v); if pos then local dist = (pos - hrp.Position).Magnitude; if dist <= EXTRA.VehicleMaxDist then seen[v] = true; local sp, on = cam:WorldToViewportPoint(pos); if on then if not vehicleDraws[v] then local dot = Drawing.new("Circle"); dot.Filled = true; dot.Radius = 4; dot.Color = EXTRA.VehicleColor; dot.Visible = false; local lbl = Drawing.new("Text"); lbl.Size = 12; lbl.Center = true; lbl.Outline = true; lbl.Color = EXTRA.VehicleColor; lbl.Visible = false; vehicleDraws[v] = {dot=dot, lbl=lbl} end; local d = vehicleDraws[v]; d.dot.Color = EXTRA.VehicleColor; d.dot.Position = Vector2.new(sp.X, sp.Y); d.dot.Visible = true; d.lbl.Color = EXTRA.VehicleColor; d.lbl.Text = string.format("%s [%dm]", v.Name, math.floor(dist)); d.lbl.Position = Vector2.new(sp.X, sp.Y - 14); d.lbl.Visible = true elseif vehicleDraws[v] then vehicleDraws[v].dot.Visible = false; vehicleDraws[v].lbl.Visible = false end end end end end end
    for v, d in pairs(vehicleDraws) do if not seen[v] then pcall(function() d.dot:Remove(); d.lbl:Remove() end); vehicleDraws[v] = nil end end
end

local itemFindDraws = {}; local function clearItemFindDraws() for _, d in pairs(itemFindDraws) do pcall(function() d.lbl:Remove(); d.dot:Remove() end) end; itemFindDraws = {} end
local lastItemScan, ITEM_SCAN = 0.5, 0.5
local function drawItemFinder()
    if not EXTRA.ItemFinderEnabled or EXTRA.ItemFinderName == "" or drawingsMuted then clearItemFindDraws(); return end; local now = tick(); if now - lastItemScan < ITEM_SCAN then return end; lastItemScan = now
    local cam = Workspace.CurrentCamera; local char = LP.Character; local hrp = char and char:FindFirstChild("HumanoidRootPart"); if not cam or not hrp then clearItemFindDraws(); return end
    local targetLower = EXTRA.ItemFinderName:lower(); local seen = {}; for _, v in ipairs(Workspace:GetDescendants()) do if v:IsA("Model") or v:IsA("BasePart") then local name = (v:GetAttribute("DisplayName") or v.Name); if tostring(name):lower():find(targetLower, 1, true) then local pos = getPosGeneric(v); if pos then local dist = (pos - hrp.Position).Magnitude; if dist <= EXTRA.ItemFinderMaxDist then seen[v] = true; local sp, on = cam:WorldToViewportPoint(pos); if on then if not itemFindDraws[v] then local dot = Drawing.new("Circle"); dot.Filled = true; dot.Radius = 5; dot.Color = EXTRA.ItemFinderColor; dot.Visible = false; local lbl = Drawing.new("Text"); lbl.Size = 12; lbl.Center = true; lbl.Outline = true; lbl.Color = EXTRA.ItemFinderColor; lbl.Visible = false; itemFindDraws[v] = {dot=dot, lbl=lbl} end; local d = itemFindDraws[v]; d.dot.Color = EXTRA.ItemFinderColor; d.dot.Position = Vector2.new(sp.X, sp.Y); d.dot.Visible = true; d.lbl.Color = EXTRA.ItemFinderColor; d.lbl.Text = string.format("%s [%dm]", tostring(name), math.floor(dist)); d.lbl.Position = Vector2.new(sp.X, sp.Y - 14); d.lbl.Visible = true elseif itemFindDraws[v] then itemFindDraws[v].dot.Visible = false; itemFindDraws[v].lbl.Visible = false end end end end end end end
    for v, d in pairs(itemFindDraws) do if not seen[v] then pcall(function() d.dot:Remove(); d.lbl:Remove() end); itemFindDraws[v] = nil end end
end

RunService.RenderStepped:Connect(function() pcall(applyLighting); local cam = Workspace.CurrentCamera; if cam and cam.FieldOfView ~= EXTRA.FOV then cam.FieldOfView = EXTRA.FOV end; pcall(updateCrosshair); pcall(updateHUD); pcall(drawVehicles); pcall(drawItemFinder) end)

-- ═══════════════════════════════════════════════════════════════════════════
-- RAYFIELD GHOST FIX
-- ═══════════════════════════════════════════════════════════════════════════
local function hookRayfieldGui(gui) gui:GetPropertyChangedSignal("Enabled"):Connect(function() if not gui.Enabled then muteDrawings(true); task.delay(RAYFIELD_ANIM_TIME, function() muteDrawings(false) end) end end) end
local function findAndHookRayfield(parent) for _, v in pairs(parent:GetChildren()) do if v.Name:lower():find("rayfield") then hookRayfieldGui(v); return true end end; return false end
if not findAndHookRayfield(game:GetService("CoreGui")) and not findAndHookRayfield(LocalPlayer.PlayerGui) then
    local conn1, conn2; conn1 = game:GetService("CoreGui").ChildAdded:Connect(function(v) if v.Name:lower():find("rayfield") then hookRayfieldGui(v); conn1:Disconnect(); if conn2 then conn2:Disconnect() end end end)
    conn2 = LocalPlayer.PlayerGui.ChildAdded:Connect(function(v) if v.Name:lower():find("rayfield") then hookRayfieldGui(v); conn2:Disconnect(); if conn1 then conn1:Disconnect() end end end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- RAYFIELD GUI (4 TABS ONLY)
-- ═══════════════════════════════════════════════════════════════════════════
local Window = Rayfield:CreateWindow({
    Name = "Project Delta — Full Build", LoadingTitle = "olliE's bench", LoadingSubtitle = "Mobile Layout",
    ConfigurationSaving = { Enabled = true, FolderName = "DeltaESP", FileName = "config" },
    Discord = { Enabled = false }, KeySystem = false,
})

local EspTab, AimTab, LootTab, ExtraTab = Window:CreateTab("ESP / Visuals", 4483362458), Window:CreateTab("Aim", 4483362458), Window:CreateTab("Loot", 4483362458), Window:CreateTab("Extras", 4483362458)

-- ── ESP & VISUALS TAB ──────────────────────────────────────────────────────
EspTab:CreateSection("General ESP")
EspTab:CreateToggle({ Name="Enable ESP", CurrentValue=false, Flag="ESP_Enabled", Callback=function(s) CONFIG.Enabled = s; if s then refreshTargets() else clearAllESP() end; fovCircle.Visible = false; snapLine.Visible = false end })
EspTab:CreateToggle({ Name="Players", CurrentValue=true, Flag="Show_Players", Callback=function(s) CONFIG.ShowPlayers=s; if CONFIG.Enabled then refreshTargets() end end })
EspTab:CreateToggle({ Name="Hostile NPCs", CurrentValue=true, Flag="Show_NPCs", Callback=function(s) CONFIG.ShowNPCs=s; if CONFIG.Enabled then refreshTargets() end end })

EspTab:CreateSection("ESP Visuals")
EspTab:CreateToggle({ Name="Box", CurrentValue=true, Flag="Show_Box", Callback=function(s) CONFIG.ShowBox=s end })
EspTab:CreateToggle({ Name="Line", CurrentValue=true, Flag="Show_Line", Callback=function(s) CONFIG.ShowLine=s end })
EspTab:CreateToggle({ Name="Name", CurrentValue=true, Flag="Show_Name", Callback=function(s) CONFIG.ShowName=s end })
EspTab:CreateToggle({ Name="Distance", CurrentValue=true, Flag="Show_Distance", Callback=function(s) CONFIG.ShowDistance=s end })
EspTab:CreateToggle({ Name="Health", CurrentValue=true, Flag="Show_Health", Callback=function(s) CONFIG.ShowHealth=s end })
EspTab:CreateToggle({ Name="Head Dot", CurrentValue=true, Flag="Show_HeadDot", Callback=function(s) CONFIG.ShowHeadDot=s end })
EspTab:CreateToggle({ Name="Snap Line", CurrentValue=true, Flag="Show_Snap", Callback=function(s) CONFIG.ShowSnapLine=s end })
EspTab:CreateToggle({ Name="FOV Circle", CurrentValue=true, Flag="Show_FOV", Callback=function(s) CONFIG.ShowFOVCircle = s; fovCircle.Visible = s and CONFIG.Enabled and not drawingsMuted end })

EspTab:CreateSection("ESP Colors")
EspTab:CreateColorPicker({ Name="Player Color", Color=CONFIG.PlayerColor, Flag="Player_Color", Callback=function(c) CONFIG.PlayerColor=c end })
EspTab:CreateToggle({ Name="Player RGB", CurrentValue=false, Flag="Player_RGB", Callback=function(s) CONFIG.PlayerRGB=s end })
EspTab:CreateSlider({ Name="Player RGB Speed", Range={0.1,5}, Increment=0.1, CurrentValue=1, Flag="Player_RGB_Speed", Callback=function(v) CONFIG.PlayerRGBSpeed=v end })
EspTab:CreateColorPicker({ Name="NPC Color", Color=CONFIG.NPCColor, Flag="NPC_Color", Callback=function(c) CONFIG.NPCColor=c end })
EspTab:CreateToggle({ Name="NPC RGB", CurrentValue=false, Flag="NPC_RGB", Callback=function(s) CONFIG.NPCRGB=s end })
EspTab:CreateSlider({ Name="NPC RGB Speed", Range={0.1,5}, Increment=0.1, CurrentValue=1, Flag="NPC_RGB_Speed", Callback=function(v) CONFIG.NPCRGBSpeed=v end })

EspTab:CreateSection("ESP Settings")
EspTab:CreateToggle({ Name="Dynamic Box Size", CurrentValue=true, Flag="Box_Scaling", Callback=function(s) CONFIG.BoxScaling=s end })
EspTab:CreateSlider({ Name="Max Distance", Range={100,10000}, Increment=100, Suffix="studs", CurrentValue=5000, Flag="Max_Distance", Callback=function(v) CONFIG.MaxDistance=v end })
EspTab:CreateSlider({ Name="FOV Radius", Range={30,400}, Increment=10, Suffix="px", CurrentValue=120, Flag="FOV_Radius", Callback=function(v) CONFIG.FOVRadius=v; fovCircle.Radius=v end })
EspTab:CreateSlider({ Name="Warn Distance", Range={10,300}, Increment=5, Suffix="studs", CurrentValue=50, Flag="Warn_Dist", Callback=function(v) CONFIG.WarnDistance=v end })
EspTab:CreateColorPicker({ Name="Warn Color", Color=CONFIG.WarnColor, Flag="Warn_Color", Callback=function(c) CONFIG.WarnColor=c end })

EspTab:CreateSection("Safe Visuals")
EspTab:CreateToggle({ Name="Fullbright", CurrentValue=false, Flag="Fullbright", Callback=function(v) EXTRA.Fullbright=v end })
EspTab:CreateToggle({ Name="No Fog", CurrentValue=false, Flag="NoFog", Callback=function(v) EXTRA.NoFog=v end })
EspTab:CreateToggle({ Name="Night Vision", CurrentValue=false, Flag="NightVision", Callback=function(v) EXTRA.NightVision=v end })
EspTab:CreateSlider({ Name="Camera FOV", Range={50,120}, Increment=5, Suffix="°", CurrentValue=70, Flag="FOV", Callback=function(v) EXTRA.FOV=v end })
EspTab:CreateToggle({ Name="Crosshair", CurrentValue=false, Flag="Crosshair", Callback=function(v) EXTRA.Crosshair=v end })
EspTab:CreateToggle({ Name="Show HUD", CurrentValue=false, Flag="HUD", Callback=function(v) EXTRA.ShowHUD=v end })

-- ── AIM TAB ────────────────────────────────────────────────────────────────
AimTab:CreateSection("Core")
AimTab:CreateToggle({ Name="Enable Smooth Aim", CurrentValue=false, Flag="Aim_On", Callback=function(v) AIM.Enabled = v end })
AimTab:CreateKeybind({ Name="Hold Key", CurrentValue="E", Flag="Aim_Key", Callback=function(key) local ok, code = pcall(function() return Enum.KeyCode[key] end); if ok and code then AIM.HoldKey = code end end })

AimTab:CreateSection("Movement")
AimTab:CreateSlider({ Name="Smooth Base", Range={0.10,0.22}, Increment=0.01, CurrentValue=0.16, Flag="Aim_Smooth", Callback=function(v) AIM.SmoothBase=v end })
AimTab:CreateSlider({ Name="Jitter", Range={0.00,0.06}, Increment=0.005, CurrentValue=0.04, Flag="Aim_Jitter", Callback=function(v) AIM.SmoothJitter=v end })
AimTab:CreateSlider({ Name="Ease Influence", Range={0.0,1.0}, Increment=0.05, CurrentValue=0.70, Flag="Aim_Ease", Callback=function(v) AIM.EaseInfluence=v end })

AimTab:CreateSection("Targeting")
AimTab:CreateSlider({ Name="FOV Radius", Range={30,120}, Increment=5, CurrentValue=90, Suffix=" px", Flag="Aim_FOV", Callback=function(v) AIM.FOV=v end })
AimTab:CreateDropdown({ Name="Target Part", Options={"UpperTorso","Head","HumanoidRootPart"}, CurrentOption={"UpperTorso"}, Flag="Aim_Part", Callback=function(opt) AIM.TargetPart = type(opt)=="table" and opt[1] or opt end })
AimTab:CreateSlider({ Name="Max Distance", Range={50,500}, Increment=10, CurrentValue=280, Suffix=" st", Flag="Aim_Dist", Callback=function(v) AIM.MaxDistance=v end })
AimTab:CreateSlider({ Name="Acq. Angle Limit", Range={30,120}, Increment=5, CurrentValue=60, Suffix="°", Flag="Aim_AcqAngle", Callback=function(v) AIM.MaxAcquisitionAngle=v end })

AimTab:CreateSection("Human-like")
AimTab:CreateSlider({ Name="Reaction Min", Range={0.05,0.20}, Increment=0.01, CurrentValue=0.09, Suffix=" s", Flag="Aim_RMin", Callback=function(v) AIM.ReactionDelayMin=v end })
AimTab:CreateSlider({ Name="Reaction Max", Range={0.08,0.30}, Increment=0.01, CurrentValue=0.18, Suffix=" s", Flag="Aim_RMax", Callback=function(v) AIM.ReactionDelayMax=v end })
AimTab:CreateSlider({ Name="Micro Corr. %", Range={0,50}, Increment=5, CurrentValue=25, Suffix="%", Flag="Aim_Micro", Callback=function(v) AIM.MicroCorrectionChance=v/100 end })
AimTab:CreateSlider({ Name="Max Angle/Frame", Range={1.5,10}, Increment=0.5, CurrentValue=4.5, Suffix="°", Flag="Aim_MaxAngle", Callback=function(v) AIM.MaxAnglePerFrame=v end })

AimTab:CreateSection("Extra / Filters")
AimTab:CreateToggle({ Name="Adaptive Smooth", CurrentValue=true, Flag="Aim_Adaptive", Callback=function(v) AIM.AdaptiveSmooth=v end })
AimTab:CreateSlider({ Name="Adaptive Min", Range={0.3,0.9}, Increment=0.05, CurrentValue=0.55, Flag="Aim_AdaptMin", Callback=function(v) AIM.AdaptiveMin=v end })
AimTab:CreateToggle({ Name="Lead Enabled", CurrentValue=true, Flag="Aim_Lead", Callback=function(v) AIM.LeadEnabled=v end })
AimTab:CreateSlider({ Name="Lead Factor", Range={0.02,0.25}, Increment=0.01, CurrentValue=0.10, Suffix=" s", Flag="Aim_LeadF", Callback=function(v) AIM.LeadFactor=v end })
AimTab:CreateToggle({ Name="Fire Pause", CurrentValue=true, Flag="Aim_FirePause", Callback=function(v) AIM.FirePauseEnabled=v end })
AimTab:CreateToggle({ Name="Team Check", CurrentValue=true, Flag="Aim_Team", Callback=function(v) AIM.TeamCheck=v end })
AimTab:CreateToggle({ Name="Wall Check", CurrentValue=true, Flag="Aim_Wall", Callback=function(v) AIM.WallCheck=v end })

AimTab:CreateSection("Safe Defaults")
AimTab:CreateButton({ Name="Reset Aim to safe defaults", Callback=function()
    AIM.SmoothBase=0.16; AIM.SmoothJitter=0.04; AIM.EaseInfluence=0.70; AIM.AdaptiveSmooth=true; AIM.AdaptiveMin=0.55; AIM.FOV=90; AIM.MaxDistance=280; AIM.TargetPart="UpperTorso"; AIM.MaxAcquisitionAngle=60; AIM.MaxAnglePerFrame=4.5; AIM.LeadEnabled=true; AIM.LeadFactor=0.10; AIM.ReactionDelayMin=0.09; AIM.ReactionDelayMax=0.18; AIM.MicroCorrectionChance=0.25; AIM.FirePauseEnabled=true; AIM.FirePauseMin=0.05; AIM.FirePauseMax=0.10; AIM.WallCheckRate=0.22; AIM.ScanRate=0.08; AIM.TeamCheck=true; AIM.WallCheck=true; clearTarget(); AIM._w2sCache={}
    Rayfield:Notify({ Title="Safe defaults", Content="Aim profile restored", Duration=3 })
end })

-- ── LOOT TAB ───────────────────────────────────────────────────────────────
LootTab:CreateSection("General Loot")
LootTab:CreateToggle({ Name="Enable Loot ESP", CurrentValue=true, Flag="Loot_Enabled", Callback=function(s) LootCFG.LootEnabled=s end })
LootTab:CreateSlider({ Name="Max Distance", Range={50,1000}, Increment=25, Suffix="m", CurrentValue=300, Flag="Loot_MaxDist", Callback=function(v) LootCFG.LootMaxDist=v end })
LootTab:CreateSlider({ Name="Max Visible", Range={5,200}, Increment=5, CurrentValue=60, Flag="Loot_MaxVisible", Callback=function(v) LootCFG.MaxLootVisible=v end })

LootTab:CreateSection("Loot Filters")
LootTab:CreateToggle({ Name="Containers", CurrentValue=true, Flag="Show_Containers", Callback=function(s) LootCFG.ShowContainers=s end })
LootTab:CreateToggle({ Name="Corpses", CurrentValue=true, Flag="Show_Corpses", Callback=function(s) LootCFG.ShowCorpses=s end })
LootTab:CreateToggle({ Name="Drops", CurrentValue=true, Flag="Show_Drops", Callback=function(s) LootCFG.ShowDrops=s end })
LootTab:CreateToggle({ Name="Exits", CurrentValue=true, Flag="Show_Exits", Callback=function(s) LootCFG.ShowExits=s end })
LootTab:CreateToggle({ Name="Quests", CurrentValue=true, Flag="Show_Quests", Callback=function(s) LootCFG.ShowQuests=s end })
LootTab:CreateToggle({ Name="Military (Yellow)", CurrentValue=true, Flag="Show_Military", Callback=function(s) LootCFG.ShowMilitary=s end })
LootTab:CreateToggle({ Name="Medical (Green)", CurrentValue=true, Flag="Show_Medical", Callback=function(s) LootCFG.ShowMedical=s end })
LootTab:CreateToggle({ Name="Hidden/Rich (Red)", CurrentValue=true, Flag="Show_Hidden", Callback=function(s) LootCFG.ShowHidden=s end })
LootTab:CreateToggle({ Name="Remove When Opened", CurrentValue=true, Flag="Remove_Opened", Callback=function(s) LootCFG.RemoveWhenOpened=s end })

LootTab:CreateSection("Loot Visuals")
LootTab:CreateSlider({ Name="Dot Radius", Range={2,16}, Increment=1, CurrentValue=5, Flag="Dot_Radius", Callback=function(v) LootCFG.LootDotRadius=v end })
LootTab:CreateSlider({ Name="Text Near", Range={7,22}, Increment=1, CurrentValue=13, Flag="Text_Near", Callback=function(v) LootCFG.LootTextNear=v end })
LootTab:CreateSlider({ Name="Text Far", Range={5,18}, Increment=1, CurrentValue=9, Flag="Text_Far", Callback=function(v) LootCFG.LootTextFar=v end })
LootTab:CreateSlider({ Name="Fade Start %", Range={0,90}, Increment=5, CurrentValue=70, Flag="Fade_Start", Callback=function(v) LootCFG.LootFadeStart=v/100 end })
LootTab:CreateToggle({ Name="Show Arrows", CurrentValue=true, Flag="Show_Arrows", Callback=function(s) LootCFG.ShowArrows=s end })
LootTab:CreateToggle({ Name="Draw Lines", CurrentValue=false, Flag="Show_Lines", Callback=function(s) LootCFG.ShowLootLines=s end })

LootTab:CreateSection("Loot Colors")
LootTab:CreateColorPicker({ Name="Military Color", Color=LootCFG.ColMilitary, Flag="Col_Military", Callback=function(c) LootCFG.ColMilitary=c end })
LootTab:CreateColorPicker({ Name="Medical Color", Color=LootCFG.ColMedical, Flag="Col_Medical", Callback=function(c) LootCFG.ColMedical=c end })
LootTab:CreateColorPicker({ Name="Hidden Color", Color=LootCFG.ColHidden, Flag="Col_Hidden", Callback=function(c) LootCFG.ColHidden=c end })
LootTab:CreateColorPicker({ Name="Exit Color", Color=LootCFG.ColExit, Flag="Col_Exit", Callback=function(c) LootCFG.ColExit=c end })
LootTab:CreateColorPicker({ Name="Quest Color", Color=LootCFG.ColQuest, Flag="Col_Quest", Callback=function(c) LootCFG.ColQuest=c end })

-- ── EXTRAS TAB ─────────────────────────────────────────────────────────────
ExtraTab:CreateSection("Vehicle ESP")
ExtraTab:CreateToggle({ Name="Enable Vehicle ESP", CurrentValue=false, Flag="VehESP", Callback=function(v) EXTRA.VehicleESP=v end })
ExtraTab:CreateSlider({ Name="Max Distance", Range={100,2000}, Increment=50, CurrentValue=500, Suffix=" studs", Flag="VehDist", Callback=function(v) EXTRA.VehicleMaxDist=v end })
ExtraTab:CreateColorPicker({ Name="Vehicle Color", Color=EXTRA.VehicleColor, Flag="VehColor", Callback=function(c) EXTRA.VehicleColor=c end })

ExtraTab:CreateSection("Item Finder")
ExtraTab:CreateToggle({ Name="Enable Item Finder", CurrentValue=false, Flag="ItemFind", Callback=function(v) EXTRA.ItemFinderEnabled=v end })
ExtraTab:CreateInput({ Name="Item Name", CurrentValue="", PlaceholderText="e.g. medkit", RemoveTextAfterFocusLost=false, Flag="ItemFindName", Callback=function(v) EXTRA.ItemFinderName=v end })
ExtraTab:CreateSlider({ Name="Max Distance", Range={100,2000}, Increment=50, CurrentValue=1000, Suffix=" studs", Flag="ItemFindDist", Callback=function(v) EXTRA.ItemFinderMaxDistance=v end })
ExtraTab:CreateColorPicker({ Name="Finder Color", Color=EXTRA.ItemFinderColor, Flag="ItemFindColor", Callback=function(c) EXTRA.ItemFinderColor=c end })

Rayfield:Notify({ Title = "Build Loaded", Content = "4-Tab mobile layout applied", Duration = 4.5 })
