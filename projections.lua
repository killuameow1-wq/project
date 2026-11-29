-- ProjectDeltaV1 | Aim · ESP · Loot · Visual
-- Language: Lua 5.1 / Luau | Executor: UNC
-- Target: Project Delta (Roblox) | Build: 2026-11-29
-- olliE's bench

-- ================= BOOT =================
do
    local frac = (os.clock() % 1) * 0.4 + 0.3
    task.wait(3 + frac)
end

-- ================= СЕРВИСЫ =================
local RunService       = game:GetService("RunService")
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Lighting         = game:GetService("Lighting")
local Workspace        = game:GetService("Workspace")
local RS               = game:GetService("ReplicatedStorage")

local camera  = Workspace.CurrentCamera
local lp      = Players.LocalPlayer
local isMobile = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

-- ═══════════════════════════════════════════════════════════
-- AIM CONFIG / STATE
-- ═══════════════════════════════════════════════════════════
local AIM_CFG = {
    Enabled       = true,
    Smoothness    = 0.18,
    JitterMag     = 0.06,
    AimSkipChance = 0.08,
    WindupTime    = 0.18,
    Prediction    = true,
    PredFactor    = 0.08,
    WallCheck     = true,
    TeamCheck     = true,
    HitPart       = "Head",
    ShowFov       = true,
}

local aiming       = false
local lockedTarget = nil
local windupStart  = 0
local fovFrame     = nil
local fovGui       = nil
local aimBtn       = nil

-- ═══════════════════════════════════════════════════════════
-- ESP CONFIG / STATE
-- ═══════════════════════════════════════════════════════════
local ESP_CFG = {
    Enabled       = false,
    ShowPlayers   = true,
    ShowNPCs      = true,
    ShowBox       = true,
    ShowLine      = true,
    ShowName      = true,
    ShowDistance  = true,
    ShowHealth    = true,
    ShowHeadDot   = true,
    ShowSnapLine  = true,
    ShowFOVCircle = true,

    FOVRadius     = 100,
    MaxDistance   = 5000,
    BoxScaling    = true,
    BaseBoxWidth  = 35,
    BaseBoxHeight = 60,

    WarnDistance  = 50,
    WarnColor     = Color3.fromRGB(255, 0, 0),

    NameBackground     = true,
    NameBgColor        = Color3.fromRGB(0, 0, 0),
    NameBgTransparency = 0.5,
    NameBgPadding      = 3,

    PlayerColor    = Color3.fromRGB(0, 255, 127),
    PlayerRGB      = false,
    PlayerRGBSpeed = 1,

    NPCColor       = Color3.fromRGB(255, 165, 0),
    NPCRGB         = false,
    NPCRGBSpeed    = 1,
}

local ESP_Drawings       = {}
local ESP_AIZonesCache   = {}
local ESP_playerHue      = 0
local ESP_npcHue         = 0
local ESP_renderConn     = nil
local ESP_zoneTimer      = 0
local ESP_ZONE_REFRESH   = 10
local ESP_pendingRefresh = false
local ESP_drawingsMuted  = false
local ESP_RAYFIELD_ANIM_TIME = 0.35

-- ═══════════════════════════════════════════════════════════
-- LOOT CONFIG / STATE
-- ═══════════════════════════════════════════════════════════
local LOOT_CFG = {
    LootEnabled        = true,
    LootMaxDist        = 300,
    TextMaxDist        = 300,
    MaxLootVisible     = 60,
    LootFadeStart      = 0.70,
    LootTextNear       = 11,
    LootTextFar        = 8,
    LootDotRadius      = 4,
    MinValue           = 0,

    ShowContainers     = true,
    ShowCorpses        = true,
    ShowDrops          = true,
    ShowExits          = true,
    ShowQuests         = true,
    ShowMilitary       = true,
    ShowMedical        = true,
    ShowHidden         = true,
    RemoveWhenOpened   = true,
    ShowLootLines      = false,
    ShowArrows         = true,
    ArrowOnlyImportant = true,

    ColMilitary = Color3.fromRGB(255, 215, 0),
    ColMedical  = Color3.fromRGB(50,  255, 80),
    ColHidden   = Color3.fromRGB(255, 45,  45),
    ColExit     = Color3.fromRGB(50,  255, 80),
    ColQuest    = Color3.fromRGB(190, 100, 255),
}

-- ═══════════════════════════════════════════════════════════
-- VISUAL/CROSSHAIR STATE
-- ═══════════════════════════════════════════════════════════
local VIS_State = {
    weatherOverride  = false,
    targetClock      = Lighting.ClockTime,
    targetBrightness = Lighting.Brightness,
    targetFogEnd     = Lighting.FogEnd,
    targetAmbient    = Lighting.Ambient,
    targetOutdoor    = Lighting.OutdoorAmbient,
    fullbright       = false,
    savedShadows     = Lighting.GlobalShadows,

    crossEnabled     = true,
    crossStyle       = "Dot",
    crossColor       = Color3.fromRGB(0, 255, 0),
    crossOutline     = true,
    crossOpacity     = 1.0,
    crossThick       = 1,
    crossLen         = 6,
    crossGap         = 3,
}

-- ═══════════════════════════════════════════════════════════
-- AIM — HELPERS
-- ═══════════════════════════════════════════════════════════
local function isAlive(char)
    if not char then return false end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChild("Humanoid")
    return hrp and hum and hum.Health > 0
end

local function isSameTeam(player)
    if not AIM_CFG.TeamCheck then return false end
    if not lp.Team then return false end
    return player.Team == lp.Team
end

local function isVisible(origin, part)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local excluded = {camera}
    if isAlive(lp.Character) then
        excluded[#excluded + 1] = lp.Character
    end
    params.FilterDescendantsInstances = excluded
    local result = Workspace:Raycast(origin, part.Position - origin, params)
    return result and result.Instance and result.Instance:IsDescendantOf(part.Parent)
end

local function getAdaptiveFov()
    local minDim = math.min(camera.ViewportSize.X, camera.ViewportSize.Y)
    return math.clamp(minDim * 0.35, 120, 350)
end

local function screenCenterDist(part)
    local sp, on = camera:WorldToViewportPoint(part.Position)
    if not on then return nil end
    local center = camera.ViewportSize / 2
    return (Vector2.new(sp.X, sp.Y) - center).Magnitude
end

local function getClosestTarget()
    if not AIM_CFG.Enabled or not aiming then return nil end
    local fov = getAdaptiveFov()
    local best, bestDist = nil, fov
    local origin = camera.CFrame.Position
    for _, p in ipairs(Players:GetPlayers()) do
        if p == lp or not isAlive(p.Character) or isSameTeam(p) then continue end
        local part = p.Character:FindFirstChild(AIM_CFG.HitPart)
        if not part then continue end
        local dist = screenCenterDist(part)
        if dist and dist < bestDist then
            if AIM_CFG.WallCheck and not isVisible(origin, part) then continue end
            bestDist, best = dist, part
        end
    end
    return best
end

local function getTargetPosition(part)
    if not AIM_CFG.Prediction then return part.Position end
    local vel = part.AssemblyLinearVelocity or Vector3.zero
    if vel.Magnitude < 1 then return part.Position end
    return part.Position + vel * AIM_CFG.PredFactor
end

local function aimAt(target, dt)
    local targetPos = getTargetPosition(target)
    local currentCF = camera.CFrame
    local jitter = Vector3.new(
        (math.random() - 0.5) * 2 * AIM_CFG.JitterMag,
        (math.random() - 0.5) * 2 * AIM_CFG.JitterMag,
        (math.random() - 0.5) * 2 * AIM_CFG.JitterMag
    )
    targetPos = targetPos + jitter
    local now = os.clock()
    if not lockedTarget or lockedTarget ~= target then
        lockedTarget = target
        windupStart = now
    end
    local elapsed = now - windupStart
    local speedMul = math.clamp(elapsed / AIM_CFG.WindupTime, 0, 1)
    local effectiveSmooth = AIM_CFG.Smoothness * (0.3 + 0.7 * speedMul)
    local desiredCF = CFrame.new(currentCF.Position, targetPos)
    local alpha = 1 - math.exp(-effectiveSmooth * 60 * dt)
    camera.CFrame = currentCF:Lerp(desiredCF, alpha)
end

-- ================= AIM MAIN LOOP =================
RunService.RenderStepped:Connect(function(dt)
    if not AIM_CFG.Enabled then
        lockedTarget = nil
        return
    end
    if math.random() < AIM_CFG.AimSkipChance then return end
    local target = getClosestTarget()
    if target then
        aimAt(target, dt)
    else
        lockedTarget = nil
    end
end)

-- ================= AIM BUTTON (до GUI) =================
local function createAimButton()
    if aimBtn then return end
    local gui = Instance.new("ScreenGui")
    gui.Name = "AimButtonGui"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 999
    gui.Parent = lp:WaitForChild("PlayerGui")

    aimBtn = Instance.new("TextButton")
    aimBtn.Name = "AimBtn"
    aimBtn.Size = UDim2.new(0, 70, 0, 70)
    aimBtn.Position = UDim2.new(1, -100, 1, -200)
    aimBtn.BackgroundColor3 = Color3.fromRGB(120, 90, 230)
    aimBtn.BackgroundTransparency = 0.3
    aimBtn.Text = "AIM"
    aimBtn.TextColor3 = Color3.new(1, 1, 1)
    aimBtn.TextSize = 16
    aimBtn.Font = Enum.Font.GothamBold
    aimBtn.BorderSizePixel = 0
    aimBtn.AutoButtonColor = false
    aimBtn.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = aimBtn

    local dragging = false
    local dragStart, startPos

    aimBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            aiming = true
            dragStart = input.Position
            startPos = aimBtn.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    aiming = false
                end
            end)
        end
    end)

    aimBtn.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseMovement) then
            local delta = input.Position - dragStart
            aimBtn.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

createAimButton()

UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.E then aiming = true end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.E then aiming = false end
end)

-- ================= FOV CIRCLE =================
local function createFovGui()
    if fovGui then return end
    fovGui = Instance.new("ScreenGui")
    fovGui.Name = "MobileFov"
    fovGui.IgnoreGuiInset = true
    fovGui.ResetOnSpawn = false
    fovGui.DisplayOrder = 50
    fovGui.Parent = lp:WaitForChild("PlayerGui")

    fovFrame = Instance.new("Frame")
    fovFrame.Name = "FovCircle"
    fovFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    fovFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
    fovFrame.Size = UDim2.new(0, 0, 0, 0)
    fovFrame.BackgroundTransparency = 1
    fovFrame.BorderSizePixel = 0
    fovFrame.Visible = false
    local c2 = Instance.new("UICorner")
    c2.CornerRadius = UDim.new(1, 0)
    c2.Parent = fovFrame
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(120, 90, 230)
    stroke.Thickness = 1.5
    stroke.Transparency = 0.2
    stroke.Parent = fovFrame
    fovFrame.Parent = fovGui
end

RunService.Heartbeat:Connect(function()
    if not AIM_CFG.ShowFov then
        if fovFrame then fovFrame.Visible = false end
        return
    end
    if not fovFrame then createFovGui() end
    local fov = getAdaptiveFov()
    local d = fov * 2
    fovFrame.Size = UDim2.new(0, d, 0, d)
    fovFrame.Visible = true
end)

-- ═══════════════════════════════════════════════════════════
-- CROSSHAIR GUI
-- ═══════════════════════════════════════════════════════════
local sg = Instance.new("ScreenGui")
sg.Name           = "DeltaCrosshair"
sg.IgnoreGuiInset = true
sg.ResetOnSpawn   = false
sg.DisplayOrder   = 999
sg.Parent         = lp:WaitForChild("PlayerGui")

local crossRoot = Instance.new("Frame")
crossRoot.Name                   = "Root"
crossRoot.AnchorPoint            = Vector2.new(0.5, 0.5)
crossRoot.Position               = UDim2.new(0.5, 0, 0.5, 0)
crossRoot.Size                   = UDim2.new(0, 200, 0, 200)
crossRoot.BackgroundTransparency = 1
crossRoot.Parent                 = sg

local dot = Instance.new("Frame")
dot.Name            = "Dot"
dot.AnchorPoint     = Vector2.new(0.5, 0.5)
dot.Position        = UDim2.new(0.5, 0, 0.5, 0)
dot.BorderSizePixel = 0
dot.Parent          = crossRoot

local dotOutline = Instance.new("UIStroke")
dotOutline.Color           = Color3.new(0, 0, 0)
dotOutline.Thickness       = 1.5
dotOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
dotOutline.Parent          = dot

local crossLines   = {}
local crossStrokes = {}
for i = 1, 4 do
    local f = Instance.new("Frame")
    f.Name            = "Line" .. i
    f.AnchorPoint     = Vector2.new(0.5, 0.5)
    f.BorderSizePixel = 0
    f.Parent          = crossRoot
    crossLines[i]     = f
    local s = Instance.new("UIStroke")
    s.Color             = Color3.new(0, 0, 0)
    s.Thickness         = 1.5
    s.ApplyStrokeMode   = Enum.ApplyStrokeMode.Border
    s.Parent            = f
    crossStrokes[i]     = s
end

local function applyCrosshair()
    sg.Enabled = VIS_State.crossEnabled
    if not VIS_State.crossEnabled then return end
    local col     = VIS_State.crossColor
    local thick   = math.max(1, VIS_State.crossThick)
    local len     = math.max(2, VIS_State.crossLen)
    local gap     = math.max(0, VIS_State.crossGap)
    local trans   = 1 - math.clamp(VIS_State.crossOpacity, 0, 1)
    local outline = VIS_State.crossOutline
    local showDot   = VIS_State.crossStyle == "Dot"      or VIS_State.crossStyle == "CrossDot"
    local showCross = VIS_State.crossStyle == "Cross"    or VIS_State.crossStyle == "CrossDot"
                   or VIS_State.crossStyle == "T"
    local hideUp    = (VIS_State.crossStyle == "T")

    dot.Visible                  = showDot
    dot.Size                     = UDim2.new(0, thick, 0, thick)
    dot.BackgroundColor3         = col
    dot.BackgroundTransparency   = trans
    dotOutline.Enabled           = outline and showDot
    dotOutline.Color             = Color3.new(0, 0, 0)

    crossLines[1].Visible              = showCross and not hideUp
    crossLines[1].Size                 = UDim2.new(0, thick, 0, len)
    crossLines[1].Position             = UDim2.new(0.5, 0, 0.5, -(gap + len/2))
    crossLines[1].BackgroundColor3     = col
    crossLines[1].BackgroundTransparency = trans
    crossStrokes[1].Enabled            = outline and showCross and not hideUp

    crossLines[2].Visible              = showCross
    crossLines[2].Size                 = UDim2.new(0, thick, 0, len)
    crossLines[2].Position             = UDim2.new(0.5, 0, 0.5, (gap + len/2))
    crossLines[2].BackgroundColor3     = col
    crossLines[2].BackgroundTransparency = trans
    crossStrokes[2].Enabled            = outline and showCross

    crossLines[3].Visible              = showCross
    crossLines[3].Size                 = UDim2.new(0, len, 0, thick)
    crossLines[3].Position             = UDim2.new(0.5, -(gap + len/2), 0.5, 0)
    crossLines[3].BackgroundColor3     = col
    crossLines[3].BackgroundTransparency = trans
    crossStrokes[3].Enabled            = outline and showCross

    crossLines[4].Visible              = showCross
    crossLines[4].Size                 = UDim2.new(0, len, 0, thick)
    crossLines[4].Position             = UDim2.new(0.5, (gap + len/2), 0.5, 0)
    crossLines[4].BackgroundColor3     = col
    crossLines[4].BackgroundTransparency = trans
    crossStrokes[4].Enabled            = outline and showCross
end

applyCrosshair()

-- ═══════════════════════════════════════════════════════════
-- LIGHTING LOOP
-- ═══════════════════════════════════════════════════════════
local lightAccum = 0
local LIGHT_INT  = 0.1

RunService.Heartbeat:Connect(function(dt)
    if not (VIS_State.weatherOverride or VIS_State.fullbright) then return end
    lightAccum = lightAccum + dt
    if lightAccum < LIGHT_INT then return end
    lightAccum = 0
    if VIS_State.fullbright then
        Lighting.Brightness     = 3
        Lighting.ClockTime      = 14
        Lighting.FogEnd         = 1e6
        Lighting.FogStart       = 0
        Lighting.Ambient        = Color3.new(1, 1, 1)
        Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
        Lighting.GlobalShadows  = false
    elseif VIS_State.weatherOverride then
        Lighting.ClockTime      = VIS_State.targetClock
        Lighting.Brightness     = VIS_State.targetBrightness
        Lighting.FogEnd         = VIS_State.targetFogEnd
        Lighting.Ambient        = VIS_State.targetAmbient
        Lighting.OutdoorAmbient = VIS_State.targetOutdoor
    end
end)

-- ═══════════════════════════════════════════════════════════
-- ESP — NPC ТАБЛИЦЫ
-- ═══════════════════════════════════════════════════════════
local ESP_FRIENDLY_SET = {}
local ESP_HOSTILE_SET  = {}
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
    for _, v in ipairs(friendly) do ESP_FRIENDLY_SET[v] = true end
    for _, v in ipairs(hostile)  do ESP_HOSTILE_SET[v]  = true end
end

-- ═══════════════════════════════════════════════════════════
-- ESP — UTILS
-- ═══════════════════════════════════════════════════════════
local function espSafe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then warn("[ESP] " .. tostring(err)) end
    return ok
end

local function espNewDrawing(class, props)
    local obj = Drawing.new(class)
    for k, v in pairs(props) do obj[k] = v end
    return obj
end

local function getHealthColor(ratio)
    ratio = math.clamp(ratio, 0, 1)
    if ratio > 0.5 then
        return Color3.new(1 - (ratio - 0.5) * 2, 1, 0)
    else
        return Color3.new(1, ratio * 2, 0)
    end
end

-- ═══════════════════════════════════════════════════════════
-- ESP — NPC DETECTION
-- ═══════════════════════════════════════════════════════════
local function isNPC(character)
    if not character then return false end
    if not character:FindFirstChildOfClass("Humanoid") then return false end
    if Players:GetPlayerFromCharacter(character) then return false end
    local lname = character.Name:lower()
    if ESP_FRIENDLY_SET[lname] then return false end
    if ESP_HOSTILE_SET[lname]  then return true  end
    for k in pairs(ESP_FRIENDLY_SET) do
        if lname:find(k, 1, true) then return false end
    end
    for k in pairs(ESP_HOSTILE_SET) do
        if lname:find(k, 1, true) then return true end
    end
    for zone in pairs(ESP_AIZonesCache) do
        if typeof(zone) == "Instance" and zone:IsA("Model")
           and character:IsDescendantOf(zone) then
            return true
        end
    end
    return true
end

local function espResolveDisplayName(character, isPlayer)
    if isPlayer then
        local plr = Players:GetPlayerFromCharacter(character)
        return plr and plr.DisplayName or character.Name
    end
    local billboard = character:FindFirstChildOfClass("BillboardGui")
    if billboard then
        for _, v in pairs(billboard:GetDescendants()) do
            if v:IsA("TextLabel") and #v.Text > 0 and v.Text ~= " " then
                return v.Text
            end
        end
    end
    return character.Name
end

-- ═══════════════════════════════════════════════════════════
-- ESP — ZONE CACHE
-- ═══════════════════════════════════════════════════════════
local function espRefreshAIZones()
    ESP_AIZonesCache = {}
    local found = false
    for _, obj in pairs(Workspace:GetChildren()) do
        local n = obj.Name:lower()
        if n:find("aizone") or n:find("ai_zone") or n:find("aizones") or n:find("npc") then
            ESP_AIZonesCache[obj] = true
            found = true
        end
    end
    if not found then
        for _, obj in pairs(Workspace:GetChildren()) do
            if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid")
               and not Players:GetPlayerFromCharacter(obj) then
                ESP_AIZonesCache[obj] = true
            end
        end
    end
end

-- ═══════════════════════════════════════════════════════════
-- ESP — SINGLETON DRAWINGS
-- ═══════════════════════════════════════════════════════════
local espFovCircle = espNewDrawing("Circle", {
    Thickness = 1, Filled = false,
    Color     = Color3.fromRGB(255, 255, 255),
    Radius    = ESP_CFG.FOVRadius,
    Visible   = false,
})

local espSnapLine = espNewDrawing("Line", {
    Thickness = 1,
    Color     = Color3.fromRGB(255, 50, 50),
    Visible   = false,
})

-- ═══════════════════════════════════════════════════════════
-- ESP — MUTE
-- ═══════════════════════════════════════════════════════════
local function espMuteDrawings(mute)
    ESP_drawingsMuted = mute
    if mute then
        for _, entry in pairs(ESP_Drawings) do
            for i = 1, #entry.drawList do
                entry.drawList[i].Visible = false
            end
        end
        espFovCircle.Visible = false
        espSnapLine.Visible  = false
    end
end

-- ═══════════════════════════════════════════════════════════
-- ESP — DRAWING LIFECYCLE
-- ═══════════════════════════════════════════════════════════
local function espCreateFor(character, isPlayer)
    if not character then return end
    if not character:FindFirstChild("HumanoidRootPart") then return end
    if isPlayer and Players:GetPlayerFromCharacter(character) == lp then return end
    if ESP_Drawings[character] then return end

    local base = isPlayer and ESP_CFG.PlayerColor or ESP_CFG.NPCColor

    local Box       = espNewDrawing("Square", { Thickness=1, Filled=false, Color=base,                          Visible=false })
    local Line      = espNewDrawing("Line",   { Thickness=1,               Color=base,                          Visible=false })
    local NameBg    = espNewDrawing("Square", { Thickness=0, Filled=true,  Color=ESP_CFG.NameBgColor,
                                               Transparency=ESP_CFG.NameBgTransparency,                         Visible=false })
    local NameText  = espNewDrawing("Text",   { Size=14, Center=true, Outline=true, Color=base,                 Visible=false })
    local DistText  = espNewDrawing("Text",   { Size=12, Center=true, Outline=true, Color=base,                 Visible=false })
    local HealthBg  = espNewDrawing("Square", { Thickness=1, Filled=true, Color=Color3.fromRGB(20,20,20),       Visible=false })
    local HealthBar = espNewDrawing("Square", { Thickness=0, Filled=true, Color=Color3.fromRGB(0,255,0),        Visible=false })
    local HeadDot   = espNewDrawing("Circle", { Thickness=1, Filled=true, Color=base, Radius=4,                 Visible=false })

    ESP_Drawings[character] = {
        IsPlayer    = isPlayer,
        LastTW      = 0,
        LastTH      = 0,
        DisplayName = espResolveDisplayName(character, isPlayer),
        Box = Box, Line = Line, NameBg = NameBg, NameText = NameText,
        DistText = DistText, HealthBg = HealthBg, HealthBar = HealthBar,
        HeadDot = HeadDot,
        drawList = { Box, Line, NameBg, NameText, DistText, HealthBg, HealthBar, HeadDot },
    }
end

local function espRemoveFor(character)
    local entry = ESP_Drawings[character]
    if not entry then return end
    for i = 1, #entry.drawList do
        pcall(function() entry.drawList[i]:Remove() end)
    end
    ESP_Drawings[character] = nil
end

local function espClearAll()
    local chars = {}
    for char in pairs(ESP_Drawings) do chars[#chars+1] = char end
    for _, char in ipairs(chars) do espRemoveFor(char) end
    espFovCircle.Visible = false
    espSnapLine.Visible  = false
end

-- ═══════════════════════════════════════════════════════════
-- ESP — UPDATE LOOP
-- ═══════════════════════════════════════════════════════════
local function espUpdate(dt)
    if not ESP_CFG.Enabled or ESP_drawingsMuted then return end

    ESP_zoneTimer = ESP_zoneTimer + dt
    if ESP_zoneTimer >= ESP_ZONE_REFRESH then
        ESP_zoneTimer = 0
        espRefreshAIZones()
    end

    local myChar = lp.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end

    local cam = Workspace.CurrentCamera
    if not cam then return end

    local vpX  = cam.ViewportSize.X
    local vpY  = cam.ViewportSize.Y
    local vpCX = vpX / 2
    local vpCY = vpY / 2

    if ESP_CFG.PlayerRGB then ESP_playerHue = (ESP_playerHue + ESP_CFG.PlayerRGBSpeed * 0.01) % 1 end
    if ESP_CFG.NPCRGB     then ESP_npcHue   = (ESP_npcHue   + ESP_CFG.NPCRGBSpeed     * 0.01) % 1 end

    local playerColor = ESP_CFG.PlayerRGB and Color3.fromHSV(ESP_playerHue, 1, 1) or ESP_CFG.PlayerColor
    local npcColor    = ESP_CFG.NPCRGB    and Color3.fromHSV(ESP_npcHue,    1, 1) or ESP_CFG.NPCColor

    local pad = ESP_CFG.NameBgPadding
    local gap = 4

    espFovCircle.Visible = ESP_CFG.ShowFOVCircle
    if ESP_CFG.ShowFOVCircle then
        espFovCircle.Position = Vector2.new(vpCX, vpCY)
        espFovCircle.Radius   = ESP_CFG.FOVRadius
    end

    local snapDist = math.huge
    local snapTo   = nil
    local myPos    = myRoot.Position

    for character, entry in pairs(ESP_Drawings) do
        local root = character:FindFirstChild("HumanoidRootPart")
        local hum  = character:FindFirstChildOfClass("Humanoid")
        local head = character:FindFirstChild("Head")

        local dl = entry.drawList
        if not root or not hum or hum.Health <= 0 then
            for i = 1, #dl do dl[i].Visible = false end
            continue
        end

        local dist3d = (root.Position - myPos).Magnitude
        if dist3d > ESP_CFG.MaxDistance then
            for i = 1, #dl do dl[i].Visible = false end
            continue
        end

        local topWorld = (head and head.Position or root.Position) + Vector3.new(0, 0.6, 0)
        local botWorld = root.Position - Vector3.new(0, 2.9, 0)

        local topV3  = cam:WorldToViewportPoint(topWorld)
        local botV3  = cam:WorldToViewportPoint(botWorld)
        local headV3 = cam:WorldToViewportPoint(head and head.Position or topWorld)

        if topV3.Z <= 0 or botV3.Z <= 0 then
            for i = 1, #dl do dl[i].Visible = false end
            continue
        end

        local height  = math.abs(topV3.Y - botV3.Y)
        local width   = height * 0.5
        local topY    = math.min(topV3.Y, botV3.Y)
        local centerX = (topV3.X + botV3.X) / 2

        if not ESP_CFG.BoxScaling then
            height  = ESP_CFG.BaseBoxHeight
            width   = ESP_CFG.BaseBoxWidth
            topY    = topV3.Y - height / 2
        end

        if height < 12 then
            local scale = 12 / math.max(height, 0.001)
            height  = height * scale
            width   = width  * scale
            topY    = topV3.Y - height / 2
        end

        local curColor = (dist3d <= ESP_CFG.WarnDistance) and ESP_CFG.WarnColor
                         or (entry.IsPlayer and playerColor or npcColor)

        local box = entry.Box
        box.Visible = ESP_CFG.ShowBox
        if ESP_CFG.ShowBox then
            box.Size     = Vector2.new(width, height)
            box.Position = Vector2.new(centerX - width / 2, topY)
            box.Color    = curColor
        end

        local ln = entry.Line
        ln.Visible = ESP_CFG.ShowLine
        if ESP_CFG.ShowLine then
            ln.From  = Vector2.new(vpCX, vpY)
            ln.To    = Vector2.new(centerX, topY + height)
            ln.Color = curColor
        end

        local hdot = entry.HeadDot
        hdot.Visible = ESP_CFG.ShowHeadDot
        if ESP_CFG.ShowHeadDot then
            hdot.Position = Vector2.new(headV3.X, headV3.Y)
            hdot.Color    = curColor
            hdot.Radius   = math.clamp(width * 0.18, 2, 6)
        end

        local nt = entry.NameText
        nt.Size  = 14
        nt.Text  = entry.DisplayName
        nt.Color = curColor

        local tb = nt.TextBounds
        if tb and tb.X > 0 and tb.Y > 0 then
            entry.LastTW = tb.X
            entry.LastTH = tb.Y
        elseif entry.LastTW == 0 then
            entry.LastTW = #entry.DisplayName * 8.4
            entry.LastTH = 14
        end

        local bgW       = entry.LastTW + pad * 2
        local bgH       = entry.LastTH + pad * 2
        local plateTopY = topY - gap - bgH

        local nb = entry.NameBg
        nb.Visible = ESP_CFG.ShowName and ESP_CFG.NameBackground
        if nb.Visible then
            nb.Size         = Vector2.new(bgW, bgH)
            nb.Position     = Vector2.new(centerX - bgW / 2, plateTopY)
            nb.Color        = ESP_CFG.NameBgColor
            nb.Transparency = ESP_CFG.NameBgTransparency
        end

        nt.Visible = ESP_CFG.ShowName
        if ESP_CFG.ShowName then
            nt.Position = Vector2.new(
                centerX,
                plateTopY + bgH / 2 - entry.LastTH / 2 + entry.LastTH * 0.1
            )
        end

        local dt2 = entry.DistText
        dt2.Visible = ESP_CFG.ShowDistance
        if ESP_CFG.ShowDistance then
            dt2.Text     = string.format("[%d studs]", math.floor(dist3d))
            dt2.Position = Vector2.new(centerX, topY + height + gap)
            dt2.Color    = curColor
        end

        local hbg  = entry.HealthBg
        local hbar = entry.HealthBar
        hbg.Visible  = ESP_CFG.ShowHealth
        hbar.Visible = ESP_CFG.ShowHealth
        if ESP_CFG.ShowHealth then
            local ratio = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or 0
            local barX  = centerX - width / 2 - 6
            hbg.Size      = Vector2.new(5, height + 2)
            hbg.Position  = Vector2.new(barX - 1, topY - 1)
            hbar.Size     = Vector2.new(3, height * ratio)
            hbar.Position = Vector2.new(barX, topY + height * (1 - ratio))
            hbar.Color    = getHealthColor(ratio)
        end

        if ESP_CFG.ShowSnapLine then
            local sx = centerX - vpCX
            local sy = (topY + height / 2) - vpCY
            if math.sqrt(sx*sx + sy*sy) < ESP_CFG.FOVRadius and dist3d < snapDist then
                snapDist = dist3d
                snapTo   = Vector2.new(centerX, topY + height / 2)
            end
        end
    end

    espSnapLine.Visible = ESP_CFG.ShowSnapLine and snapTo ~= nil
    if espSnapLine.Visible then
        espSnapLine.From  = Vector2.new(vpCX, vpCY)
        espSnapLine.To    = snapTo
    end
end

-- ═══════════════════════════════════════════════════════════
-- ESP — TARGET MANAGEMENT
-- ═══════════════════════════════════════════════════════════
local function espScanNPCs()
    for zone in pairs(ESP_AIZonesCache) do
        if typeof(zone) == "Instance" and zone:IsA("Model") then
            for _, desc in pairs(zone:GetDescendants()) do
                if desc:IsA("Model") and not ESP_Drawings[desc]
                   and desc:FindFirstChildOfClass("Humanoid") and isNPC(desc) then
                    espSafe(espCreateFor, desc, false)
                end
            end
        end
    end
    for _, obj in pairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and not ESP_Drawings[obj]
           and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
            espSafe(espCreateFor, obj, false)
        end
    end
end

local function espRemoveByFilter(filterFn)
    local toRemove = {}
    for char, entry in pairs(ESP_Drawings) do
        if filterFn(entry) then toRemove[#toRemove+1] = char end
    end
    for _, char in ipairs(toRemove) do espRemoveFor(char) end
end

local function espRefreshTargets()
    espRefreshAIZones()
    if ESP_CFG.ShowPlayers then
        for _, plr in pairs(Players:GetPlayers()) do
            if plr ~= lp and plr.Character then
                espSafe(espCreateFor, plr.Character, true)
            end
        end
    else
        espRemoveByFilter(function(e) return e.IsPlayer end)
    end
    if ESP_CFG.ShowNPCs then
        espScanNPCs()
    else
        espRemoveByFilter(function(e) return not e.IsPlayer end)
    end
end

-- ═══════════════════════════════════════════════════════════
-- ESP — EVENT HOOKS
-- ═══════════════════════════════════════════════════════════
local function espSetupPlayer(plr)
    if plr == lp then return end
    plr.CharacterAdded:Connect(function(char)
        task.wait(0.5)
        if ESP_CFG.Enabled and ESP_CFG.ShowPlayers then espSafe(espCreateFor, char, true) end
    end)
    if plr.Character then espSafe(espCreateFor, plr.Character, true) end
end

Players.PlayerAdded:Connect(espSetupPlayer)
Players.PlayerRemoving:Connect(function(plr)
    if plr.Character then espRemoveFor(plr.Character) end
end)
for _, plr in pairs(Players:GetPlayers()) do espSetupPlayer(plr) end

Workspace.DescendantAdded:Connect(function(obj)
    if not ESP_CFG.Enabled or not ESP_CFG.ShowNPCs then return end
    if obj:IsA("Model") and not ESP_Drawings[obj]
       and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
        if not ESP_pendingRefresh then
            ESP_pendingRefresh = true
            task.delay(0.3, function()
                ESP_pendingRefresh = false
                if ESP_CFG.Enabled and ESP_CFG.ShowNPCs then espSafe(espCreateFor, obj, false) end
            end)
        end
    end
end)

Workspace.DescendantRemoving:Connect(function(obj)
    if obj:IsA("Model") and ESP_Drawings[obj] then espRemoveFor(obj) end
end)

-- ═══════════════════════════════════════════════════════════
-- ESP — RENDER LOOP
-- ═══════════════════════════════════════════════════════════
local function espConnectRender()
    if ESP_renderConn then ESP_renderConn:Disconnect() end
    ESP_renderConn = RunService.RenderStepped:Connect(function(dt)
        if ESP_CFG.Enabled then espSafe(espUpdate, dt) end
    end)
end

espConnectRender()

lp.OnTeleport:Connect(function()
    espSafe(espClearAll)
    task.wait(3)
    espConnectRender()
    if ESP_CFG.Enabled then espSafe(espRefreshTargets) end
end)

-- ═══════════════════════════════════════════════════════════
-- ESP — DS GUI HOOK (ghost fix, переименовано из Rayfield)
-- ═══════════════════════════════════════════════════════════
local function hookDSGui(gui)
    gui:GetPropertyChangedSignal("Enabled"):Connect(function()
        if not gui.Enabled then
            espMuteDrawings(true)
            task.delay(ESP_RAYFIELD_ANIM_TIME, function() espMuteDrawings(false) end)
        end
    end)
end

local function findAndHookDS(parent)
    for _, v in pairs(parent:GetChildren()) do
        if v.Name:lower():find("deltasuite") then
            hookDSGui(v)
            return true
        end
    end
    return false
end

if not findAndHookDS(game:GetService("CoreGui"))
   and not findAndHookDS(lp.PlayerGui) then
    local connCG, connPG
    connCG = game:GetService("CoreGui").ChildAdded:Connect(function(v)
        if v.Name:lower():find("deltasuite") then
            hookDSGui(v)
            connCG:Disconnect()
            if connPG then connPG:Disconnect() end
        end
    end)
    connPG = lp.PlayerGui.ChildAdded:Connect(function(v)
        if v.Name:lower():find("deltasuite") then
            hookDSGui(v)
            connPG:Disconnect()
            if connCG then connCG:Disconnect() end
        end
    end)
end

-- ═══════════════════════════════════════════════════════════
-- LOOT — КАТЕГОРИИ
-- ═══════════════════════════════════════════════════════════
local LOOT_HIDDEN_EXACT = {
    ["hidden cache"]=true, ["hidden stash"]=true, ["stash"]=true,
    ["secret cache"]=true, ["buried cache"]=true, ["hidden box"]=true,
    ["safe"]=true, ["cash register"]=true,
    ["helix case"]=true, ["organ cooler"]=true,
    ["serum case"]=true, ["stim box"]=true,
    ["kgb satchel bag"]=true, ["kgb satchel"]=true,
    ["weapon harness"]=true, ["rucksack"]=true,
    ["keychain"]=true,
    ["gift box"]=true, ["small gift box"]=true,
    ["medium gift box"]=true, ["large gift box"]=true,
    ["large abpopa box"]=true, ["large abpopa crate"]=true,
    ["small abpopa box"]=true, ["small abpopa crate"]=true,
    ["abpopa box"]=true, ["abpopa crate"]=true,
    ["pc"]=true, ["computer"]=true, ["computer case"]=true,
    ["system unit"]=true, ["pc case"]=true, ["server"]=true,
    ["server rack"]=true, ["hacker computer"]=true,
    ["laptop"]=true, ["electronics"]=true,
    ["military supply drop"]=true, ["edf supply drop"]=true,
}
local LOOT_HIDDEN_KEYS = {
    "hidden","cache","stash","secret","buried",
    "safe","register","helix","organ","serum","stim",
    "kgb satchel","abpopa","gift box",
    "weapon harness","rucksack","keychain",
    "supply drop","military supply",
    "laptop","hacker","server rack","server",
    "pc case","system unit","electronics",
}

local LOOT_MILITARY_EXACT = {
    ["military box"]=true, ["military crate"]=true,
    ["large military box"]=true, ["small military box"]=true,
    ["weapon box"]=true, ["weapon crate"]=true,
    ["ammo box"]=true, ["ammo crate"]=true,
    ["grenade crate"]=true, ["grenade box"]=true,
    ["satchel bag"]=true, ["kgb bag"]=true,
    ["sports bag"]=true,
    ["toolbox"]=true, ["tool box"]=true,
    ["modification station"]=true, ["modification bench"]=true,
    ["filing cabinet"]=true, ["locker"]=true,
    ["shipping crate"]=true,
    ["large shipping crate"]=true, ["small shipping crate"]=true,
    ["air drop"]=true, ["edf supply"]=true, ["edf supply drop"]=true,
    ["military supply"]=true, ["arsenal"]=true, ["armory"]=true,
    ["gun case"]=true, ["rifle case"]=true, ["pistol case"]=true,
    ["tactical bag"]=true, ["army bag"]=true,
    ["bench"]=true, ["station"]=true,
}
local LOOT_MILITARY_KEYS = {
    "military box","military crate","military supply",
    "weapon box","weapon crate","ammo box","ammo crate",
    "grenade crate","grenade box",
    "satchel bag","sports bag",
    "toolbox","tool box",
    "modification station","modification bench",
    "filing cabinet","locker",
    "shipping crate","air drop","edf supply",
    "arsenal","armory","gun case","rifle case","pistol case",
    "tactical bag","army bag",
}

local LOOT_MEDICAL_EXACT = {
    ["med bag"]=true, ["medical bag"]=true, ["medkit"]=true,
    ["first aid"]=true, ["first aid kit"]=true,
    ["crash bag"]=true, ["lunchbox"]=true,
    ["food crate"]=true, ["ration"]=true, ["provisions"]=true,
    ["medical supply"]=true, ["pharmacy"]=true,
    ["fridge"]=true, ["freezer"]=true,
}
local LOOT_MEDICAL_KEYS = {
    "med bag","medical bag","medkit","first aid","crash bag",
    "lunchbox","food crate","ration","provision",
    "medical supply","pharmacy","fridge","freezer",
    "medical","food","water","heal","health","aid","drink",
    "kitchen","grocery","drug","consumable",
}

local function lootContainerCategory(name)
    if not name then return "military" end
    local lo = name:lower()
    if LOOT_HIDDEN_EXACT[lo]   then return "hidden"   end
    if LOOT_MEDICAL_EXACT[lo]  then return "medical"  end
    if LOOT_MILITARY_EXACT[lo] then return "military" end
    for _, k in ipairs(LOOT_HIDDEN_KEYS)   do if lo:find(k, 1, true) then return "hidden"   end end
    for _, k in ipairs(LOOT_MEDICAL_KEYS)  do if lo:find(k, 1, true) then return "medical"  end end
    for _, k in ipairs(LOOT_MILITARY_KEYS) do if lo:find(k, 1, true) then return "military" end end
    return "military"
end

local function lootCatColor(cat)
    if cat == "hidden"  then return LOOT_CFG.ColHidden  end
    if cat == "medical" then return LOOT_CFG.ColMedical  end
    return LOOT_CFG.ColMilitary
end

-- ═══════════════════════════════════════════════════════════
-- LOOT — UTILS
-- ═══════════════════════════════════════════════════════════
local LootCam
local function lootRefreshCam() LootCam = Workspace.CurrentCamera end

local function lootW2S(world)
    if not LootCam then return Vector2.new(), false end
    local sp = LootCam:WorldToViewportPoint(world)
    if sp.Z <= 0 then return Vector2.new(sp.X, sp.Y), false end
    return Vector2.new(sp.X, sp.Y), true
end

local function lootGetPos(o)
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

local function lootCleanName(attr, fallback)
    local s = attr and tostring(attr) or ""
    if s == "" or s == "?" or s:match("^%s*$") then s = fallback or "Unknown" end
    if #s > 24 and s:match("^%d+$") then s = fallback or "Unknown" end
    return s
end

local _lootHrpPos = nil
local function lootRefreshHRP()
    local char = lp.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    _lootHrpPos = hrp and hrp.Position or nil
end

local function lootDistFrom(pos)
    if not _lootHrpPos then return 99999 end
    return math.round((_lootHrpPos - pos).Magnitude)
end

local lootLastErrWarn = 0
local function lootSafeCall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and tick() - lootLastErrWarn > 5 then
        lootLastErrWarn = tick()
        warn("[LootESP] " .. tostring(err))
    end
end

local LootItemsListCache = nil
local function lootGetItemsList()
    if not LootItemsListCache or not LootItemsListCache.Parent then
        LootItemsListCache = RS:FindFirstChild("ItemsList")
    end
    return LootItemsListCache
end

-- ═══════════════════════════════════════════════════════════
-- LOOT — STATE
-- ═══════════════════════════════════════════════════════════
local LootCache          = {}
local LootDraw           = {}
local LootWatchedContainers = {}
local LootWatchedCorpses    = {}
local LootAttrConns         = {}
local LootPromptConns       = {}
local LootOpenedContainers  = setmetatable({}, {__mode="k"})
local LootPlayerOpened      = setmetatable({}, {__mode="k"})
local lootLastWatchClean = 0
local LOOT_WATCH_CLEAN_INT = 4

local LOOT_FONT = 2
pcall(function()
    if Drawing.Fonts.Plex then LOOT_FONT = Drawing.Fonts.Plex
    elseif Drawing.Fonts.Monospace then LOOT_FONT = Drawing.Fonts.Monospace
    elseif Drawing.Fonts.UI then LOOT_FONT = Drawing.Fonts.UI end
end)
local LOOT_CIRCLE_OK = pcall(function()
    local c = Drawing.new("Circle"); c.Filled = true; c:Destroy()
end)

-- ═══════════════════════════════════════════════════════════
-- LOOT — DRAWING LIFECYCLE
-- ═══════════════════════════════════════════════════════════
local function lootKillDraw(obj)
    local d = LootDraw[obj]; if not d then return end
    if d.circle  then pcall(function() d.circle.obj:Destroy()  end) end
    if d.ring    then pcall(function() d.ring.obj:Destroy()    end) end
    if d.lbl     then pcall(function() d.lbl.obj:Destroy()     end) end
    if d.bg      then pcall(function() d.bg.obj:Destroy()      end) end
    if d.line    then pcall(function() d.line.obj:Destroy()    end) end
    if d.arrow   then pcall(function() d.arrow.obj:Destroy()   end) end
    if d.arrowBg then pcall(function() d.arrowBg.obj:Destroy() end) end
    LootDraw[obj] = nil
end

local function lootKillDrawDead()
    for obj in pairs(LootDraw) do
        if not LootCache[obj] then lootKillDraw(obj) end
    end
end

local function lootPurgeContainer(obj, markOpened)
    if not obj then return end
    if markOpened then LootOpenedContainers[obj] = true end
    LootPlayerOpened[obj] = nil
    LootCache[obj]        = nil
    lootKillDraw(obj)
end

-- ═══════════════════════════════════════════════════════════
-- LOOT — HOOKS
-- ═══════════════════════════════════════════════════════════
local function lootHookPrompt(c)
    if LootPromptConns[c] and #LootPromptConns[c] > 0 then return true end
    local connected = false
    local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        pcall(function()
            if not LootPromptConns[c] then LootPromptConns[c] = {} end
            table.insert(LootPromptConns[c], prompt.PromptTriggered:Connect(function()
                LootPlayerOpened[c] = true; lootPurgeContainer(c, true)
            end))
            table.insert(LootPromptConns[c], prompt.PromptButtonHoldBegan:Connect(function()
                LootPlayerOpened[c] = true; lootPurgeContainer(c, true)
            end))
        end)
        connected = true
    end
    local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function()
            if not LootPromptConns[c] then LootPromptConns[c] = {} end
            table.insert(LootPromptConns[c], cd.MouseClick:Connect(function()
                LootPlayerOpened[c] = true; lootPurgeContainer(c, true)
            end))
        end)
        connected = true
    end
    return connected
end

local function lootHookContainerAttrs(c)
    if LootWatchedContainers[c] then return end
    LootWatchedContainers[c] = true
    if not LootAttrConns[c] then LootAttrConns[c] = {} end
    pcall(function()
        table.insert(LootAttrConns[c], c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function()
            if c:GetAttribute("CanSpawnLoot") == false then lootPurgeContainer(c, true) end
        end))
    end)
    pcall(function()
        table.insert(LootAttrConns[c], c:GetAttributeChangedSignal("IsOpened"):Connect(function()
            if c:GetAttribute("IsOpened") == true then lootPurgeContainer(c, true) end
        end))
    end)
    local inv = c:FindFirstChild("Inventory")
    if inv then
        local initializing = true
        task.delay(2, function() initializing = false end)
        local function onInvChanged()
            if initializing then return end
            lootPurgeContainer(c, true)
        end
        pcall(function()
            table.insert(LootAttrConns[c], inv.ChildAdded:Connect(onInvChanged))
            table.insert(LootAttrConns[c], inv.ChildRemoved:Connect(onInvChanged))
        end)
    end
    pcall(function()
        table.insert(LootAttrConns[c], c.AncestryChanged:Connect(function()
            if not c.Parent then task.defer(function() lootPurgeContainer(c, false) end) end
        end))
    end)
end

local function lootWatchContainer(c) lootHookContainerAttrs(c); lootHookPrompt(c) end

local function lootWatchCorpseInv(corpse)
    if LootWatchedCorpses[corpse] then return end
    LootWatchedCorpses[corpse] = true
    local inv = corpse:FindFirstChild("Inventory")
    if not inv then return end
    if not LootAttrConns[corpse] then LootAttrConns[corpse] = {} end
    pcall(function()
        table.insert(LootAttrConns[corpse], inv.ChildRemoved:Connect(function()
            if not LOOT_CFG.RemoveWhenOpened then return end
            if #inv:GetChildren() == 0 then lootPurgeContainer(corpse, true) end
        end))
    end)
end

local function lootCleanWatched()
    local now = tick()
    if now - lootLastWatchClean < LOOT_WATCH_CLEAN_INT then return end
    lootLastWatchClean = now
    for c in pairs(LootWatchedContainers) do
        if not c or not c.Parent then
            LootWatchedContainers[c] = nil
            LootOpenedContainers[c]  = nil
            LootPlayerOpened[c]      = nil
            LootCache[c]             = nil
            lootKillDraw(c)
            if LootPromptConns[c] then
                for _, cn in ipairs(LootPromptConns[c]) do pcall(function() cn:Disconnect() end) end
                LootPromptConns[c] = nil
            end
            if LootAttrConns[c] then
                for _, cn in ipairs(LootAttrConns[c]) do pcall(function() cn:Disconnect() end) end
                LootAttrConns[c] = nil
            end
        end
    end
    for corpse in pairs(LootWatchedCorpses) do
        if not corpse or not corpse.Parent then
            LootWatchedCorpses[corpse] = nil
            if LootAttrConns[corpse] then
                for _, cn in ipairs(LootAttrConns[corpse]) do pcall(function() cn:Disconnect() end) end
                LootAttrConns[corpse] = nil
            end
        end
    end
end

-- ═══════════════════════════════════════════════════════════
-- LOOT — SCAN
-- ═══════════════════════════════════════════════════════════
local LOOT_KNOWN_EXACT = {
    ["large abpopa box"]=true,["large abpopa crate"]=true,
    ["small abpopa box"]=true,["small abpopa crate"]=true,
    ["abpopa box"]=true,["abpopa crate"]=true,
    ["military box"]=true,["military crate"]=true,
    ["large military box"]=true,["small military box"]=true,
    ["weapon box"]=true,["weapon crate"]=true,
    ["ammo box"]=true,["ammo crate"]=true,
    ["grenade crate"]=true,["grenade box"]=true,
    ["satchel bag"]=true,["kgb satchel bag"]=true,["kgb satchel"]=true,
    ["kgb bag"]=true,["sports bag"]=true,["weapon harness"]=true,
    ["rucksack"]=true,["tactical bag"]=true,["army bag"]=true,
    ["toolbox"]=true,["tool box"]=true,
    ["modification station"]=true,["modification bench"]=true,
    ["filing cabinet"]=true,["locker"]=true,
    ["shipping crate"]=true,
    ["large shipping crate"]=true,["small shipping crate"]=true,
    ["military supply drop"]=true,["edf supply drop"]=true,
    ["edf supply"]=true,["air drop"]=true,["supply drop"]=true,
    ["med bag"]=true,["medical bag"]=true,["medkit"]=true,
    ["first aid"]=true,["first aid kit"]=true,
    ["crash bag"]=true,["lunchbox"]=true,
    ["food crate"]=true,["ration"]=true,["provisions"]=true,
    ["medical supply"]=true,["pharmacy"]=true,
    ["fridge"]=true,["freezer"]=true,
    ["hidden cache"]=true,["hidden stash"]=true,["stash"]=true,
    ["cash register"]=true,["safe"]=true,
    ["helix case"]=true,["organ cooler"]=true,
    ["serum case"]=true,["stim box"]=true,
    ["gift box"]=true,["small gift box"]=true,
    ["medium gift box"]=true,["large gift box"]=true,
    ["keychain"]=true,
    ["pc"]=true,["computer"]=true,["computer case"]=true,
    ["system unit"]=true,["pc case"]=true,
    ["server"]=true,["server rack"]=true,
    ["hacker computer"]=true,["laptop"]=true,["electronics"]=true,
}

local function lootIsLootContainer(obj)
    if not obj:IsA("Model") and not obj:IsA("BasePart") then return false end
    if obj:GetAttribute("CanSpawnLoot") ~= nil then return true end
    local lo = obj.Name:lower()
    if LOOT_KNOWN_EXACT[lo] then return true end
    if obj:FindFirstChild("Inventory") then return true end
    return false
end

local LOOT_SCAN_ROOTS = {
    "Containers","Map","World","Level","Props","Loot",
    "Objects","Interactables","Buildings","Lootables","Items","Static",
}

local function lootScanFolder(folder, newCache, maxD, depth)
    if not folder or depth > 4 then return end
    for _, c in ipairs(folder:GetChildren()) do
        if LootOpenedContainers[c] then continue end
        if not lootIsLootContainer(c) then
            if c:IsA("Folder") or c:IsA("Model") then
                lootScanFolder(c, newCache, maxD, depth + 1)
            end
            continue
        end
        lootSafeCall(lootWatchContainer, c)
        if LOOT_CFG.RemoveWhenOpened and
           (c:GetAttribute("CanSpawnLoot") == false or c:GetAttribute("IsOpened") == true) then
            LootOpenedContainers[c] = true; lootKillDraw(c); continue
        end
        local pos = lootGetPos(c); if not pos then continue end
        local d   = lootDistFrom(pos); if d > maxD then continue end
        local cname = lootCleanName(c:GetAttribute("DisplayName"), c.Name)
        local cat   = lootContainerCategory(cname)
        if cat == "military" and not LOOT_CFG.ShowMilitary then continue end
        if cat == "medical"  and not LOOT_CFG.ShowMedical  then continue end
        if cat == "hidden"   and not LOOT_CFG.ShowHidden   then continue end
        newCache[c] = {pos=pos, col=lootCatColor(cat), ltype="container",
                       cat=cat, dist=d, distStr=d.."m"}
    end
end

local function lootTryScanFallback(newCache, maxD)
    for _ in pairs(newCache) do return end
    for _, child in ipairs(Workspace:GetChildren()) do
        if child:IsA("Folder") or child:IsA("Model") then
            local lo = child.Name:lower()
            if lo == "camera" or lo == "terrain" or lo == "nocollision" then continue end
            lootScanFolder(child, newCache, maxD, 1)
        end
    end
end

-- ═══════════════════════════════════════════════════════════
-- LOOT — UPDATE CACHE
-- ═══════════════════════════════════════════════════════════
local function lootUpdateCache()
    lootRefreshHRP()
    local newCache = {}
    local maxD = LOOT_CFG.LootMaxDist

    if LOOT_CFG.ShowContainers then
        for _, rootName in ipairs(LOOT_SCAN_ROOTS) do
            lootScanFolder(Workspace:FindFirstChild(rootName), newCache, maxD, 1)
        end
        lootSafeCall(lootTryScanFallback, newCache, maxD)
    end

    local droots = Workspace:FindFirstChild("DroppedItems")
    if droots then
        for _, dr in ipairs(droots:GetChildren()) do
            if LootOpenedContainers[dr] then continue end
            local pos = lootGetPos(dr); if not pos then continue end
            local dm  = lootDistFrom(pos); if dm > maxD then continue end
            local name = lootCleanName(dr:GetAttribute("DisplayName"), dr.Name)
            local nlo  = name:lower()
            local isCorpse = dr:FindFirstChildOfClass("Humanoid") ~= nil
                          or nlo:find("corpse") or nlo:find("body")
                          or nlo:find("bandit") or nlo:find("scav")
                          or nlo:find("enemy")  or nlo:find("npc")
            if isCorpse then
                if not LOOT_CFG.ShowCorpses then continue end
                lootSafeCall(lootWatchContainer, dr)
                lootSafeCall(lootWatchCorpseInv, dr)
                if LOOT_CFG.RemoveWhenOpened and dr:GetAttribute("CanSpawnLoot") == false then
                    LootOpenedContainers[dr] = true; lootKillDraw(dr); continue
                end
                local inv = dr:FindFirstChild("Inventory")
                local cnt = inv and #inv:GetChildren() or 0
                newCache[dr] = {pos=pos, col=LOOT_CFG.ColHidden, ltype="corpse",
                                cat="hidden", dist=dm, distStr=dm.."m",
                                label=name.." ("..cnt..")", arrow=true}
            else
                if not LOOT_CFG.ShowDrops then continue end
                local v    = 0
                local list = lootGetItemsList()
                if list then
                    local item = list:FindFirstChild(name)
                    if item and item:FindFirstChild("ItemProperties") then
                        v = item.ItemProperties:GetAttribute("Price") or 0
                    end
                end
                if LOOT_CFG.MinValue > 0 and v < LOOT_CFG.MinValue then continue end
                local cat = lootContainerCategory(name)
                newCache[dr] = {pos=pos, col=lootCatColor(cat), ltype="drop",
                                cat=cat, dist=dm, distStr=dm.."m", label=name}
            end
        end
    end

    local no = Workspace:FindFirstChild("NoCollision")
    local ex = no and no:FindFirstChild("ExitLocations")
    if ex and LOOT_CFG.ShowExits then
        for _, e in ipairs(ex:GetChildren()) do
            local pos = lootGetPos(e); if not pos then continue end
            local dm  = lootDistFrom(pos); if dm > maxD then continue end
            local ename = lootCleanName(e:GetAttribute("DisplayName"), e.Name)
            if ename == "Unknown" or ename == "" then ename = "EXIT" end
            newCache[e] = {pos=pos, col=LOOT_CFG.ColExit, ltype="exit",
                           dist=dm, distStr=dm.."m", label=ename, arrow=true}
        end
    end

    local qroot = Workspace:FindFirstChild("QuestItems")
    if qroot and LOOT_CFG.ShowQuests then
        for _, q in ipairs(qroot:GetChildren()) do
            if q:GetAttribute("Hidden") == true then continue end
            local pos = lootGetPos(q); if not pos then continue end
            local dm  = lootDistFrom(pos); if dm > maxD then continue end
            local qname = lootCleanName(q:GetAttribute("DisplayName"), q.Name)
            newCache[q] = {pos=pos, col=LOOT_CFG.ColQuest, ltype="quest",
                           dist=dm, distStr=dm.."m", label=qname, arrow=true}
        end
    end

    LootCache = newCache
    lootCleanWatched()
end

-- ═══════════════════════════════════════════════════════════
-- LOOT — DRAW
-- ═══════════════════════════════════════════════════════════
local _lootSortBuf = {}
local _lootSortN   = 0

local function lootAlpha(dist, maxDist)
    local t  = math.clamp(dist / math.max(maxDist, 1), 0, 1)
    local fs = math.clamp(LOOT_CFG.LootFadeStart, 0, 0.99)
    local fadeT = math.clamp((t - fs) / math.max(1 - fs, 0.01), 0, 1)
    local alpha = math.max(0.15, 1 - fadeT * fadeT)
    local sz    = math.floor(LOOT_CFG.LootTextNear + (LOOT_CFG.LootTextFar - LOOT_CFG.LootTextNear) * t + 0.5)
    return alpha, sz
end

local function lootEdgeArrow(worldPos)
    if not LootCam then return nil end
    local vp     = LootCam.ViewportSize
    local cx, cy = vp.X * 0.5, vp.Y * 0.5
    local margin = 28
    local sp     = LootCam:WorldToViewportPoint(worldPos)
    local dx, dy = sp.X - cx, sp.Y - cy
    local len    = math.sqrt(dx*dx + dy*dy)
    if len < 1 then return nil end
    dx, dy = dx/len, dy/len
    local maxX = vp.X * 0.5 - margin
    local maxY = vp.Y * 0.5 - margin
    local scale = math.min(maxX / math.abs(dx + 0.001), maxY / math.abs(dy + 0.001))
    return Vector2.new(cx + dx * scale, cy + dy * scale), math.atan2(dy, dx)
end

local function lootEnsureDraw(obj, col)
    if LootDraw[obj] then return end
    local cobj = LOOT_CIRCLE_OK and Drawing.new("Circle") or Drawing.new("Square")
    if LOOT_CIRCLE_OK then cobj.NumSides = 20
    else cobj.Size = Vector2.new(LOOT_CFG.LootDotRadius*2, LOOT_CFG.LootDotRadius*2) end
    cobj.Filled = true; cobj.Color = col; cobj.Visible = false

    local ring = LOOT_CIRCLE_OK and Drawing.new("Circle") or Drawing.new("Square")
    if LOOT_CIRCLE_OK then ring.NumSides = 20; ring.Filled = false; ring.Thickness = 1.5
    else ring.Size = Vector2.new(LOOT_CFG.LootDotRadius*2+3, LOOT_CFG.LootDotRadius*2+3) end
    ring.Color = Color3.new(0,0,0); ring.Visible = false

    local lobj = Drawing.new("Text")
    lobj.Text = ""; lobj.Center = true; lobj.Outline = true
    lobj.OutlineColor = Color3.new(0,0,0); lobj.Font = LOOT_FONT
    lobj.Color = col; lobj.Visible = false

    local bg = Drawing.new("Square")
    bg.Filled = true; bg.Color = Color3.new(0,0,0); bg.Visible = false

    local lineObj = Drawing.new("Line")
    lineObj.Thickness = 1; lineObj.Visible = false

    local arr = Drawing.new("Triangle")
    arr.Filled = true; arr.Color = col; arr.Visible = false

    local arrBg = Drawing.new("Triangle")
    arrBg.Filled = false; arrBg.Color = Color3.new(0,0,0)
    arrBg.Thickness = 1.5; arrBg.Visible = false

    LootDraw[obj] = {
        circle  = {obj=cobj},
        ring    = {obj=ring},
        lbl     = {obj=lobj},
        bg      = {obj=bg},
        line    = {obj=lineObj},
        arrow   = {obj=arr},
        arrowBg = {obj=arrBg},
        lastTW  = 0, lastTH = 0,
    }
end

local function lootHideAll(dd)
    dd.circle.obj.Visible  = false
    dd.ring.obj.Visible    = false
    dd.lbl.obj.Visible     = false
    dd.bg.obj.Visible      = false
    dd.line.obj.Visible    = false
    dd.arrow.obj.Visible   = false
    dd.arrowBg.obj.Visible = false
end

local LOOT_ARROW_HALF = 8
local LOOT_ARROW_LEN  = 14

local function lootDrawArrow(dd, pos2d, angle, col, alpha)
    local ah  = LOOT_ARROW_HALF
    local al  = LOOT_ARROW_LEN
    local tipX  = pos2d.X + math.cos(angle) * al
    local tipY  = pos2d.Y + math.sin(angle) * al
    local b1X   = pos2d.X + math.cos(angle + math.pi*0.75) * ah
    local b1Y   = pos2d.Y + math.sin(angle + math.pi*0.75) * ah
    local b2X   = pos2d.X + math.cos(angle - math.pi*0.75) * ah
    local b2Y   = pos2d.Y + math.sin(angle - math.pi*0.75) * ah

    dd.arrow.obj.PointA    = Vector2.new(tipX, tipY)
    dd.arrow.obj.PointB    = Vector2.new(b1X,  b1Y)
    dd.arrow.obj.PointC    = Vector2.new(b2X,  b2Y)
    dd.arrow.obj.Color     = col
    dd.arrow.obj.Transparency = 1 - (alpha * 0.85)
    dd.arrow.obj.Visible   = true

    dd.arrowBg.obj.PointA  = Vector2.new(tipX, tipY)
    dd.arrowBg.obj.PointB  = Vector2.new(b1X,  b1Y)
    dd.arrowBg.obj.PointC  = Vector2.new(b2X,  b2Y)
    dd.arrowBg.obj.Transparency = 1 - (alpha * 0.5)
    dd.arrowBg.obj.Visible = true
end

local function lootDrawLayer()
    if not LootCam or not LOOT_CFG.LootEnabled then return end
    lootKillDrawDead()

    _lootSortN = 0
    for obj, data in pairs(LootCache) do
        _lootSortN = _lootSortN + 1
        _lootSortBuf[_lootSortN] = {obj=obj, data=data}
    end
    for i = _lootSortN + 1, #_lootSortBuf do _lootSortBuf[i] = nil end

    if _lootSortN > 1 then
        table.sort(_lootSortBuf, function(a, b)
            return (a and a.data and a.data.dist or 0) > (b and b.data and b.data.dist or 0)
        end)
    end

    local maxV    = LOOT_CFG.MaxLootVisible
    local startI  = _lootSortN > maxV and (_lootSortN - maxV + 1) or 1
    local maxD    = LOOT_CFG.LootMaxDist
    local textMax = LOOT_CFG.TextMaxDist
    local vp      = LootCam.ViewportSize

    for idx = 1, _lootSortN do
        local entry = _lootSortBuf[idx]; if not entry then continue end
        local obj, data = entry.obj, entry.data
        lootEnsureDraw(obj, data.col)
        local dd = LootDraw[obj]

        if idx < startI then lootHideAll(dd); continue end

        local dist  = data.dist or 0
        local col   = data.col
        local alpha, textSz = lootAlpha(dist, maxD)
        local rad   = LOOT_CFG.LootDotRadius

        local cat = data.cat or ""
        if cat == "hidden" or data.ltype == "corpse" then rad = rad + 2 end

        local sp, onScreen = lootW2S(data.pos + Vector3.new(0, 1.5, 0))

        if not onScreen then
            local wantArrow = LOOT_CFG.ShowArrows and data.arrow
            if not wantArrow and LOOT_CFG.ShowArrows and not LOOT_CFG.ArrowOnlyImportant then
                wantArrow = true
            end
            if wantArrow then
                local ap, angle = lootEdgeArrow(data.pos + Vector3.new(0,1.5,0))
                if ap then
                    lootHideAll(dd)
                    lootDrawArrow(dd, ap, angle, col, math.max(0.4, alpha))
                    dd.lbl.obj.Text         = data.distStr or (dist.."m")
                    dd.lbl.obj.Color        = col
                    dd.lbl.obj.Position     = Vector2.new(ap.X, ap.Y - 14)
                    dd.lbl.obj.Size         = textSz
                    dd.lbl.obj.Transparency = 1 - math.max(0.4, alpha)
                    dd.lbl.obj.Visible      = true
                    continue
                end
            end
            lootHideAll(dd); continue
        end

        dd.arrow.obj.Visible   = false
        dd.arrowBg.obj.Visible = false
        dd.line.obj.Visible    = false

        local circleTrans = 1 - alpha
        dd.circle.obj.Color        = col
        dd.circle.obj.Transparency = circleTrans
        dd.circle.obj.Visible      = true
        if LOOT_CIRCLE_OK then
            dd.circle.obj.Position = sp
            dd.circle.obj.Radius   = rad
            dd.ring.obj.Position   = sp
            dd.ring.obj.Radius     = rad + 1.5
        else
            local sz2 = rad * 2
            dd.circle.obj.Size     = Vector2.new(sz2, sz2)
            dd.circle.obj.Position = Vector2.new(sp.X - rad, sp.Y - rad)
            dd.ring.obj.Size       = Vector2.new(sz2+3, sz2+3)
            dd.ring.obj.Position   = Vector2.new(sp.X - rad - 1.5, sp.Y - rad - 1.5)
        end
        dd.ring.obj.Transparency = math.min(1, circleTrans + 0.25)
        dd.ring.obj.Visible      = true

        if LOOT_CFG.ShowLootLines and data.ltype == "drop" then
            dd.line.obj.From        = Vector2.new(vp.X * 0.5, vp.Y - 4)
            dd.line.obj.To          = sp
            dd.line.obj.Color       = col
            dd.line.obj.Transparency = math.clamp(circleTrans + 0.15, 0.1, 0.75)
            dd.line.obj.Visible     = true
        end

        if dist <= textMax then
            local tb = dd.lbl.obj.TextBounds
            if tb and tb.X > 0 and tb.Y > 0 then
                dd.lastTW = tb.X; dd.lastTH = tb.Y
            elseif dd.lastTW == 0 then
                dd.lastTW = #(data.distStr or "000m") * (textSz * 0.58)
                dd.lastTH = textSz
            end
            local tw, th = dd.lastTW, dd.lastTH
            local pad    = 2
            local ty     = sp.Y + rad + 3 + th * 0.5

            dd.lbl.obj.Text         = data.distStr or (dist.."m")
            dd.lbl.obj.Color        = col
            dd.lbl.obj.Position     = Vector2.new(sp.X, ty)
            dd.lbl.obj.Size         = textSz
            dd.lbl.obj.Transparency = circleTrans
            dd.lbl.obj.Visible      = true

            dd.bg.obj.Size          = Vector2.new(tw + pad*2, th + pad*2)
            dd.bg.obj.Position      = Vector2.new(sp.X - (tw + pad*2)*0.5, ty - th*0.5 - pad)
            dd.bg.obj.Transparency  = math.min(1, circleTrans + 0.4)
            dd.bg.obj.Visible       = true
        else
            dd.lbl.obj.Visible = false
            dd.bg.obj.Visible  = false
        end
    end
end

-- ═══════════════════════════════════════════════════════════
-- LOOT — RENDER LOOP
-- ═══════════════════════════════════════════════════════════
local lootLastUpdate = 0
local LOOT_INT       = 0.45

RunService.RenderStepped:Connect(function()
    lootRefreshCam()
    if not LootCam then return end
    local now = tick()
    if now - lootLastUpdate >= LOOT_INT then
        lootLastUpdate = now
        lootSafeCall(lootUpdateCache)
    end
    lootSafeCall(lootDrawLayer)
end)

-- ═══════════════════════════════════════════════════════════
-- DELTA SUITE LOADER
-- ═══════════════════════════════════════════════════════════
local DS = loadstring(game:HttpGet("https://raw.githubusercontent.com/jakrjone123/DeltaSuite-ProjectDelta/main/DeltaSuite.luau"))()

local Window = DS:CreateWindow({
    Name              = "ProjectDeltaV1",
    LoadingTitle      = "Project Delta Suite",
    LoadingSubtitle   = "olliE's bench",
    ConfigurationSaving = { Enabled = false },
    KeySystem         = false,
})

-- ═══════════════════════════════════════════════════════════
-- TAB: 🎯 ПРИЦЕЛ
-- ═══════════════════════════════════════════════════════════
local TabAim = Window:CreateTab("🎯 Прицел")

TabAim:CreateSection("Основное")
TabAim:CreateToggle({
    Name = "Включить прицел", CurrentValue = AIM_CFG.Enabled,
    Callback = function(v) AIM_CFG.Enabled = v end,
})
TabAim:CreateSlider({
    Name = "Плавность", Range = {1, 100}, Increment = 1,
    CurrentValue = 18,
    Callback = function(v) AIM_CFG.Smoothness = v / 100 end,
})
TabAim:CreateSlider({
    Name = "Разгон (мс)", Range = {50, 500}, Increment = 10,
    CurrentValue = math.floor(AIM_CFG.WindupTime * 1000),
    Callback = function(v) AIM_CFG.WindupTime = v / 1000 end,
})
TabAim:CreateSlider({
    Name = "Пропуск кадров (%)", Range = {0, 30}, Increment = 1,
    CurrentValue = math.floor(AIM_CFG.AimSkipChance * 100),
    Callback = function(v) AIM_CFG.AimSkipChance = v / 100 end,
})
TabAim:CreateDropdown({
    Name = "Цель", Options = {"Head", "HumanoidRootPart", "UpperTorso"},
    CurrentOption = {AIM_CFG.HitPart},
    Callback = function(v) AIM_CFG.HitPart = type(v) == "table" and v[1] or v end,
})
TabAim:CreateSection("Гуманизатор")
TabAim:CreateSlider({
    Name = "Дрожание", Range = {0, 40}, Increment = 1,
    CurrentValue = math.floor(AIM_CFG.JitterMag * 100),
    Callback = function(v) AIM_CFG.JitterMag = v / 100 end,
})
TabAim:CreateToggle({
    Name = "Предсказание", CurrentValue = AIM_CFG.Prediction,
    Callback = function(v) AIM_CFG.Prediction = v end,
})
TabAim:CreateSlider({
    Name = "Фактор предсказания", Range = {1, 20}, Increment = 1,
    CurrentValue = math.floor(AIM_CFG.PredFactor * 100),
    Callback = function(v) AIM_CFG.PredFactor = v / 100 end,
})
TabAim:CreateToggle({
    Name = "Проверка стен", CurrentValue = AIM_CFG.WallCheck,
    Callback = function(v) AIM_CFG.WallCheck = v end,
})
TabAim:CreateToggle({
    Name = "Проверка команды", CurrentValue = AIM_CFG.TeamCheck,
    Callback = function(v) AIM_CFG.TeamCheck = v end,
})
TabAim:CreateSection("Визуал")
TabAim:CreateToggle({
    Name = "Показать FOV-круг", CurrentValue = AIM_CFG.ShowFov,
    Callback = function(v) AIM_CFG.ShowFov = v end,
})

-- ═══════════════════════════════════════════════════════════
-- TAB: 👁 ESP
-- ═══════════════════════════════════════════════════════════
local TabESP = Window:CreateTab("👁 ESP")

TabESP:CreateSection("Основное")
TabESP:CreateToggle({
    Name = "Включить ESP", CurrentValue = ESP_CFG.Enabled,
    Callback = function(s)
        ESP_CFG.Enabled = s
        if s then espRefreshTargets() else espClearAll() end
        espFovCircle.Visible = false; espSnapLine.Visible = false
    end,
})
TabESP:CreateSection("Цели")
TabESP:CreateToggle({ Name = "Игроки", CurrentValue = true,
    Callback = function(s) ESP_CFG.ShowPlayers = s; if ESP_CFG.Enabled then espRefreshTargets() end end })
TabESP:CreateToggle({ Name = "Враждебные NPC", CurrentValue = true,
    Callback = function(s) ESP_CFG.ShowNPCs = s; if ESP_CFG.Enabled then espRefreshTargets() end end })
TabESP:CreateSection("Визуал")
TabESP:CreateToggle({ Name = "Рамка",      CurrentValue = true, Callback = function(s) ESP_CFG.ShowBox      = s end })
TabESP:CreateToggle({ Name = "Линия",      CurrentValue = true, Callback = function(s) ESP_CFG.ShowLine     = s end })
TabESP:CreateToggle({ Name = "Имя",        CurrentValue = true, Callback = function(s) ESP_CFG.ShowName     = s end })
TabESP:CreateToggle({ Name = "Дистанция",  CurrentValue = true, Callback = function(s) ESP_CFG.ShowDistance = s end })
TabESP:CreateToggle({ Name = "Здоровье",   CurrentValue = true, Callback = function(s) ESP_CFG.ShowHealth   = s end })
TabESP:CreateToggle({ Name = "Точка головы",CurrentValue = true, Callback = function(s) ESP_CFG.ShowHeadDot = s end })
TabESP:CreateToggle({ Name = "Линия захвата",CurrentValue= true, Callback = function(s) ESP_CFG.ShowSnapLine= s end })
TabESP:CreateToggle({ Name = "Круг FOV",   CurrentValue = true,
    Callback = function(s)
        ESP_CFG.ShowFOVCircle = s
        espFovCircle.Visible  = s and ESP_CFG.Enabled and not ESP_drawingsMuted
    end })
TabESP:CreateSection("Дальность")
TabESP:CreateSlider({ Name = "Макс. дистанция", Range = {100,10000}, Increment = 100,
    CurrentValue = 5000, Callback = function(v) ESP_CFG.MaxDistance = v end })
TabESP:CreateSlider({ Name = "Радиус FOV", Range = {30,400}, Increment = 10,
    CurrentValue = 100, Callback = function(v) ESP_CFG.FOVRadius = v; espFovCircle.Radius = v end })
TabESP:CreateSlider({ Name = "Дистанция предупреждения", Range = {10,300}, Increment = 5,
    CurrentValue = 50, Callback = function(v) ESP_CFG.WarnDistance = v end })
TabESP:CreateSection("Цвета игроков")
TabESP:CreateColorPicker({ Name = "Цвет игроков", Color = ESP_CFG.PlayerColor,
    Callback = function(c) ESP_CFG.PlayerColor = c end })
TabESP:CreateToggle({ Name = "RGB игроки", CurrentValue = false,
    Callback = function(s) ESP_CFG.PlayerRGB = s end })
TabESP:CreateSlider({ Name = "Скорость RGB игроков", Range = {1,50}, Increment = 1,
    CurrentValue = 10, Callback = function(v) ESP_CFG.PlayerRGBSpeed = v / 10 end })
TabESP:CreateSection("Цвета NPC")
TabESP:CreateColorPicker({ Name = "Цвет NPC", Color = ESP_CFG.NPCColor,
    Callback = function(c) ESP_CFG.NPCColor = c end })
TabESP:CreateToggle({ Name = "RGB NPC", CurrentValue = false,
    Callback = function(s) ESP_CFG.NPCRGB = s end })
TabESP:CreateSlider({ Name = "Скорость RGB NPC", Range = {1,50}, Increment = 1,
    CurrentValue = 10, Callback = function(v) ESP_CFG.NPCRGBSpeed = v / 10 end })
TabESP:CreateColorPicker({ Name = "Цвет предупреждения (близко)", Color = ESP_CFG.WarnColor,
    Callback = function(c) ESP_CFG.WarnColor = c end })

-- ═══════════════════════════════════════════════════════════
-- TAB: 📦 ЛУТ
-- ═══════════════════════════════════════════════════════════
local TabLoot = Window:CreateTab("📦 Лут")

TabLoot:CreateSection("Основное")
TabLoot:CreateToggle({ Name = "Включить Loot ESP", CurrentValue = true,
    Callback = function(s) LOOT_CFG.LootEnabled = s end })
TabLoot:CreateSection("Дальность")
TabLoot:CreateSlider({ Name = "Макс. дистанция", Range = {50,1000}, Increment = 25,
    CurrentValue = 300, Callback = function(v) LOOT_CFG.LootMaxDist = v end })
TabLoot:CreateSlider({ Name = "Макс. видимых", Range = {5,200}, Increment = 5,
    CurrentValue = 60, Callback = function(v) LOOT_CFG.MaxLootVisible = v end })
TabLoot:CreateSection("Фильтр цены")
TabLoot:CreateSlider({ Name = "Мин. цена", Range = {0,10000}, Increment = 100,
    CurrentValue = 0, Callback = function(v) LOOT_CFG.MinValue = v end })
TabLoot:CreateSection("Типы")
TabLoot:CreateToggle({ Name = "Контейнеры",        CurrentValue = true, Callback = function(s) LOOT_CFG.ShowContainers = s end })
TabLoot:CreateToggle({ Name = "Трупы (красный)",   CurrentValue = true, Callback = function(s) LOOT_CFG.ShowCorpses    = s end })
TabLoot:CreateToggle({ Name = "Дропы",             CurrentValue = true, Callback = function(s) LOOT_CFG.ShowDrops      = s end })
TabLoot:CreateToggle({ Name = "Выходы (зелёный)",  CurrentValue = true, Callback = function(s) LOOT_CFG.ShowExits      = s end })
TabLoot:CreateToggle({ Name = "Квесты (фиолет.)",  CurrentValue = true, Callback = function(s) LOOT_CFG.ShowQuests     = s end })
TabLoot:CreateSection("Категории контейнеров")
TabLoot:CreateToggle({ Name = "Военные — жёлтый",  CurrentValue = true, Callback = function(s) LOOT_CFG.ShowMilitary = s end })
TabLoot:CreateToggle({ Name = "Медицина — зелёный",CurrentValue = true, Callback = function(s) LOOT_CFG.ShowMedical  = s end })
TabLoot:CreateToggle({ Name = "Ценные — красный",  CurrentValue = true, Callback = function(s) LOOT_CFG.ShowHidden   = s end })
TabLoot:CreateSection("Поведение")
TabLoot:CreateToggle({ Name = "Скрыть открытые",   CurrentValue = true,  Callback = function(s) LOOT_CFG.RemoveWhenOpened = s end })
TabLoot:CreateToggle({ Name = "Линии к дропам",    CurrentValue = false, Callback = function(s) LOOT_CFG.ShowLootLines    = s end })
TabLoot:CreateSection("Стрелки")
TabLoot:CreateToggle({ Name = "Стрелки (выходы/квесты/ценные)", CurrentValue = true,
    Callback = function(s) LOOT_CFG.ShowArrows = s end })
TabLoot:CreateToggle({ Name = "Стрелки только для важных", CurrentValue = true,
    Callback = function(s) LOOT_CFG.ArrowOnlyImportant = s end })
TabLoot:CreateSection("Размеры")
TabLoot:CreateSlider({ Name = "Радиус точки", Range = {2,16}, Increment = 1,
    CurrentValue = 4, Callback = function(v) LOOT_CFG.LootDotRadius = v end })
TabLoot:CreateSlider({ Name = "Текст вблизи", Range = {7,22}, Increment = 1,
    CurrentValue = 11, Callback = function(v) LOOT_CFG.LootTextNear = v end })
TabLoot:CreateSlider({ Name = "Текст вдали",  Range = {5,18}, Increment = 1,
    CurrentValue = 8,  Callback = function(v) LOOT_CFG.LootTextFar = v end })
TabLoot:CreateSlider({ Name = "Дистанция текста", Range = {20,1000}, Increment = 10,
    CurrentValue = 300, Callback = function(v) LOOT_CFG.TextMaxDist = v end })
TabLoot:CreateSlider({ Name = "Порог затухания %", Range = {0,90}, Increment = 5,
    CurrentValue = 70, Callback = function(v) LOOT_CFG.LootFadeStart = v / 100 end })
TabLoot:CreateSection("Цвета")
TabLoot:CreateColorPicker({ Name = "Военные", Color = LOOT_CFG.ColMilitary,
    Callback = function(c) LOOT_CFG.ColMilitary = c end })
TabLoot:CreateColorPicker({ Name = "Медицина", Color = LOOT_CFG.ColMedical,
    Callback = function(c) LOOT_CFG.ColMedical = c end })
TabLoot:CreateColorPicker({ Name = "Ценные / трупы", Color = LOOT_CFG.ColHidden,
    Callback = function(c) LOOT_CFG.ColHidden = c end })
TabLoot:CreateColorPicker({ Name = "Выходы", Color = LOOT_CFG.ColExit,
    Callback = function(c) LOOT_CFG.ColExit = c end })
TabLoot:CreateColorPicker({ Name = "Квесты", Color = LOOT_CFG.ColQuest,
    Callback = function(c) LOOT_CFG.ColQuest = c end })

-- ═══════════════════════════════════════════════════════════
-- TAB: 🌤 ВИЗУАЛ (время/погода/прицел)
-- ═══════════════════════════════════════════════════════════
local TabVis = Window:CreateTab("🌤 Визуал")

TabVis:CreateSection("Время")
TabVis:CreateSlider({
    Name = "Час (ClockTime)", Range = {0, 24}, Increment = 1,
    CurrentValue = math.floor(Lighting.ClockTime),
    Callback = function(v)
        VIS_State.targetClock = v
        if not VIS_State.fullbright then VIS_State.weatherOverride = true end
        Lighting.ClockTime = v
    end,
})
TabVis:CreateButton({ Name = "🌅 Рассвет (06:00)", Callback = function()
    VIS_State.targetClock = 6; VIS_State.weatherOverride = true; Lighting.ClockTime = 6
end })
TabVis:CreateButton({ Name = "☀️ День (14:00)", Callback = function()
    VIS_State.targetClock = 14; VIS_State.weatherOverride = true; Lighting.ClockTime = 14
end })
TabVis:CreateButton({ Name = "🌆 Закат (18:30)", Callback = function()
    VIS_State.targetClock = 18.5; VIS_State.weatherOverride = true; Lighting.ClockTime = 18.5
end })
TabVis:CreateButton({ Name = "🌙 Ночь (00:00)", Callback = function()
    VIS_State.targetClock = 0; VIS_State.weatherOverride = true; Lighting.ClockTime = 0
end })
TabVis:CreateSection("Погода")
TabVis:CreateToggle({ Name = "Удерживать погоду", CurrentValue = false,
    Callback = function(v)
        VIS_State.weatherOverride = v
        if v then
            VIS_State.targetClock      = Lighting.ClockTime
            VIS_State.targetBrightness = Lighting.Brightness
            VIS_State.targetFogEnd     = Lighting.FogEnd
            VIS_State.targetAmbient    = Lighting.Ambient
            VIS_State.targetOutdoor    = Lighting.OutdoorAmbient
        end
    end,
})
TabVis:CreateToggle({ Name = "Fullbright", CurrentValue = false,
    Callback = function(v)
        VIS_State.fullbright = v
        if v then
            VIS_State.savedShadows    = Lighting.GlobalShadows
            VIS_State.weatherOverride = false
        else
            Lighting.GlobalShadows = VIS_State.savedShadows
        end
    end,
})
TabVis:CreateSlider({ Name = "Яркость", Range = {0, 50}, Increment = 1,
    CurrentValue = math.floor(Lighting.Brightness * 10),
    Callback = function(v)
        VIS_State.targetBrightness = v / 10
        VIS_State.weatherOverride  = true
        Lighting.Brightness        = v / 10
    end,
})
TabVis:CreateSlider({ Name = "Дальность тумана (FogEnd×1000)", Range = {0, 100}, Increment = 1,
    CurrentValue = math.floor(Lighting.FogEnd / 1000),
    Callback = function(v)
        VIS_State.targetFogEnd  = v * 1000
        VIS_State.weatherOverride = true
        Lighting.FogEnd         = v * 1000
    end,
})
TabVis:CreateColorPicker({ Name = "Ambient", Color = Lighting.Ambient,
    Callback = function(c) VIS_State.targetAmbient = c; VIS_State.weatherOverride = true; Lighting.Ambient = c end })
TabVis:CreateColorPicker({ Name = "OutdoorAmbient", Color = Lighting.OutdoorAmbient,
    Callback = function(c) VIS_State.targetOutdoor = c; VIS_State.weatherOverride = true; Lighting.OutdoorAmbient = c end })
TabVis:CreateButton({ Name = "⟳ Сбросить погоду", Callback = function()
    VIS_State.weatherOverride  = false
    VIS_State.fullbright       = false
    Lighting.GlobalShadows     = VIS_State.savedShadows
end })
TabVis:CreateSection("Прицел")
TabVis:CreateToggle({ Name = "Включить прицел", CurrentValue = true,
    Callback = function(v) VIS_State.crossEnabled = v; applyCrosshair() end })
TabVis:CreateDropdown({
    Name = "Стиль", Options = {"Точка","Крест","Крест + Точка","T-образный"},
    CurrentOption = {"Точка"},
    Callback = function(option)
        local opt = type(option) == "table" and option[1] or option
        local map = { ["Точка"]="Dot",["Крест"]="Cross",["Крест + Точка"]="CrossDot",["T-образный"]="T" }
        VIS_State.crossStyle = map[opt] or "Dot"
        applyCrosshair()
    end,
})
TabVis:CreateColorPicker({ Name = "Цвет прицела", Color = VIS_State.crossColor,
    Callback = function(c) VIS_State.crossColor = c; applyCrosshair() end })
TabVis:CreateToggle({ Name = "Чёрная обводка", CurrentValue = true,
    Callback = function(v) VIS_State.crossOutline = v; applyCrosshair() end })
TabVis:CreateSlider({ Name = "Толщина / размер точки", Range = {1,8}, Increment = 1,
    CurrentValue = 1, Callback = function(v) VIS_State.crossThick = v; applyCrosshair() end })
TabVis:CreateSlider({ Name = "Длина луча", Range = {2,30}, Increment = 1,
    CurrentValue = 6, Callback = function(v) VIS_State.crossLen = v; applyCrosshair() end })
TabVis:CreateSlider({ Name = "Зазор от центра", Range = {0,20}, Increment = 1,
    CurrentValue = 3, Callback = function(v) VIS_State.crossGap = v; applyCrosshair() end })
TabVis:CreateSlider({ Name = "Непрозрачность (%)", Range = {10,100}, Increment = 5,
    CurrentValue = 100, Callback = function(v) VIS_State.crossOpacity = v / 100; applyCrosshair() end })
TabVis:CreateSection("Быстрые пресеты")
TabVis:CreateButton({ Name = "Пресет — Точка", Callback = function()
    VIS_State.crossStyle = "Dot"; VIS_State.crossThick = 3
    VIS_State.crossGap = 0; VIS_State.crossLen = 6; VIS_State.crossOpacity = 1
    applyCrosshair()
end })
TabVis:CreateButton({ Name = "Пресет — Тактический крест", Callback = function()
    VIS_State.crossStyle = "CrossDot"; VIS_State.crossThick = 1
    VIS_State.crossGap = 3; VIS_State.crossLen = 8; VIS_State.crossOpacity = 1
    applyCrosshair()
end })
TabVis:CreateButton({ Name = "Пресет — T-образный", Callback = function()
    VIS_State.crossStyle = "T"; VIS_State.crossThick = 2
    VIS_State.crossGap = 2; VIS_State.crossLen = 6; VIS_State.crossOpacity = 1
    applyCrosshair()
end })

-- ═══════════════════════════════════════════════════════════
-- TAB: ⚙ НАСТРОЙКИ (ESP расширенные)
-- ═══════════════════════════════════════════════════════════
local TabSettings = Window:CreateTab("⚙ Настройки")

TabSettings:CreateSection("Масштаб рамки")
TabSettings:CreateToggle({ Name = "Динамический размер рамки", CurrentValue = true,
    Callback = function(s) ESP_CFG.BoxScaling = s end })
TabSettings:CreateSlider({ Name = "Базовая ширина рамки", Range = {20,100}, Increment = 5,
    CurrentValue = 35, Callback = function(v) ESP_CFG.BaseBoxWidth = v end })
TabSettings:CreateSlider({ Name = "Базовая высота рамки", Range = {30,150}, Increment = 5,
    CurrentValue = 60, Callback = function(v) ESP_CFG.BaseBoxHeight = v end })
TabSettings:CreateSection("Фон имени")
TabSettings:CreateToggle({ Name = "Показать фон имени", CurrentValue = true,
    Callback = function(s) ESP_CFG.NameBackground = s end })
TabSettings:CreateSlider({ Name = "Прозрачность фона", Range = {0,100}, Increment = 5,
    CurrentValue = 50, Callback = function(v) ESP_CFG.NameBgTransparency = v / 100 end })
TabSettings:CreateSlider({ Name = "Отступ фона", Range = {0,10}, Increment = 1,
    CurrentValue = 3, Callback = function(v) ESP_CFG.NameBgPadding = v end })

DS:Notify({
    Title   = "ProjectDeltaV1 загружен",
    Content = "Aim · ESP · Loot · Visual — готово",
    Duration = 4,
})
