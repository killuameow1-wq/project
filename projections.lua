-- ═══════════════════════════════════════════════════════════
-- Project Delta | Unified Bench Build
-- Time · Weather · Crosshair · Player ESP · Loot ESP
-- Rayfield UI · client-side only · AC-safe
-- olliE's bench — merged from BrightCrosshairV1, espPlayerBotV1, LootEspV1
-- ═══════════════════════════════════════════════════════════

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

-- ═══════════════════════════════════════════════════════════
-- SHARED UTILS
-- ═══════════════════════════════════════════════════════════
local function safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then warn("[Bench] " .. tostring(err)) end
    return ok
end

local FONT = 2
pcall(function()
    if Drawing.Fonts.Plex then FONT = Drawing.Fonts.Plex
    elseif Drawing.Fonts.Monospace then FONT = Drawing.Fonts.Monospace
    elseif Drawing.Fonts.UI then FONT = Drawing.Fonts.UI end
end)

local CIRCLE_OK = pcall(function()
    local c = D.new("Circle"); c.Filled = true; c:Destroy()
end)

-- ═══════════════════════════════════════════════════════════
-- MODULE 1: CROSSHAIR / TIME / WEATHER
-- ═══════════════════════════════════════════════════════════
local State = {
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
    crossThick       = 2,
    crossLen         = 8,
    crossGap         = 4,
}

local lightAccum = 0
local LIGHT_INT  = 0.1

RunService.Heartbeat:Connect(function(dt)
    if not (State.weatherOverride or State.fullbright) then return end
    lightAccum += dt
    if lightAccum < LIGHT_INT then return end
    lightAccum = 0

    if State.fullbright then
        Lighting.Brightness     = 3
        Lighting.ClockTime      = 14
        Lighting.FogEnd         = 1e6
        Lighting.FogStart       = 0
        Lighting.Ambient        = Color3.new(1, 1, 1)
        Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
        Lighting.GlobalShadows  = false
    elseif State.weatherOverride then
        Lighting.ClockTime      = State.targetClock
        Lighting.Brightness     = State.targetBrightness
        Lighting.FogEnd         = State.targetFogEnd
        Lighting.Ambient        = State.targetAmbient
        Lighting.OutdoorAmbient = State.targetOutdoor
    end
end)

-- Crosshair GUI
local sg = Instance.new("ScreenGui")
sg.Name             = "DeltaCrosshair"
sg.IgnoreGuiInset   = true
sg.ResetOnSpawn     = false
sg.DisplayOrder     = 999
sg.Parent           = LP:WaitForChild("PlayerGui")

local root = Instance.new("Frame")
root.Name                   = "Root"
root.AnchorPoint            = Vector2.new(0.5, 0.5)
root.Position               = UDim2.new(0.5, 0, 0.5, 0)
root.Size                   = UDim2.new(0, 200, 0, 200)
root.BackgroundTransparency = 1
root.Parent                 = sg

local dot = Instance.new("Frame")
dot.Name            = "Dot"
dot.AnchorPoint     = Vector2.new(0.5, 0.5)
dot.Position        = UDim2.new(0.5, 0, 0.5, 0)
dot.BorderSizePixel = 0
dot.Parent          = root

local dotOutline = Instance.new("UIStroke")
dotOutline.Color          = Color3.new(0, 0, 0)
dotOutline.Thickness      = 1.5
dotOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
dotOutline.Parent         = dot

local lines = {}
local lineStrokes = {}
for i = 1, 4 do
    local f = Instance.new("Frame")
    f.Name            = "Line" .. i
    f.AnchorPoint     = Vector2.new(0.5, 0.5)
    f.BorderSizePixel = 0
    f.Parent          = root
    lines[i] = f

    local s = Instance.new("UIStroke")
    s.Color           = Color3.new(0, 0, 0)
    s.Thickness       = 1.5
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent          = f
    lineStrokes[i] = s
end

local function applyCrosshair()
    sg.Enabled = State.crossEnabled
    if not State.crossEnabled then return end

    local col     = State.crossColor
    local thick   = math.max(1, State.crossThick)
    local len     = math.max(2, State.crossLen)
    local gap     = math.max(0, State.crossGap)
    local trans   = 1 - math.clamp(State.crossOpacity, 0, 1)
    local outline = State.crossOutline

    local showDot   = State.crossStyle == "Dot" or State.crossStyle == "CrossDot"
    local showCross = State.crossStyle == "Cross" or State.crossStyle == "CrossDot" or State.crossStyle == "T"
    local hideUp    = (State.crossStyle == "T")

    dot.Visible                = showDot
    dot.Size                   = UDim2.new(0, thick, 0, thick)
    dot.BackgroundColor3       = col
    dot.BackgroundTransparency = trans
    dotOutline.Enabled         = outline and showDot
    dotOutline.Color           = Color3.new(0, 0, 0)

    lines[1].Visible                = showCross and not hideUp
    lines[1].Size                   = UDim2.new(0, thick, 0, len)
    lines[1].Position               = UDim2.new(0.5, 0, 0.5, -(gap + len/2))
    lines[1].BackgroundColor3       = col
    lines[1].BackgroundTransparency = trans
    lineStrokes[1].Enabled          = outline and showCross and not hideUp

    lines[2].Visible                = showCross
    lines[2].Size                   = UDim2.new(0, thick, 0, len)
    lines[2].Position               = UDim2.new(0.5, 0, 0.5, (gap + len/2))
    lines[2].BackgroundColor3       = col
    lines[2].BackgroundTransparency = trans
    lineStrokes[2].Enabled          = outline and showCross

    lines[3].Visible                = showCross
    lines[3].Size                   = UDim2.new(0, len, 0, thick)
    lines[3].Position               = UDim2.new(0.5, -(gap + len/2), 0.5, 0)
    lines[3].BackgroundColor3       = col
    lines[3].BackgroundTransparency = trans
    lineStrokes[3].Enabled          = outline and showCross

    lines[4].Visible                = showCross
    lines[4].Size                   = UDim2.new(0, len, 0, thick)
    lines[4].Position               = UDim2.new(0.5, (gap + len/2), 0.5, 0)
    lines[4].BackgroundColor3       = col
    lines[4].BackgroundTransparency = trans
    lineStrokes[4].Enabled          = outline and showCross
end

applyCrosshair()

-- ═══════════════════════════════════════════════════════════
-- MODULE 2: PLAYER ESP
-- ═══════════════════════════════════════════════════════════
local ESP_CONFIG = {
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

    FOVRadius     = 120,
    MaxDistance   = 5000,
    BoxScaling    = true,
    BaseBoxWidth  = 40,
    BaseBoxHeight = 70,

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

local Drawings       = {}
local AIZonesCache   = {}
local playerHue      = 0
local npcHue         = 0
local renderConn     = nil
local zoneTimer      = 0
local ZONE_REFRESH   = 10
local pendingRefresh = false

local function newDrawing(class, props)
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

local function isNPC(character)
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
        if lname:find(k, 1, true) then return true end
    end

    for zone in pairs(AIZonesCache) do
        if typeof(zone) == "Instance" and zone:IsA("Model")
           and character:IsDescendantOf(zone) then
            return true
        end
    end
    return true
end

local function resolveDisplayName(character, isPlayer)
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

local function refreshAIZones()
    AIZonesCache = {}
    local found = false
    for _, obj in pairs(Workspace:GetChildren()) do
        local n = obj.Name:lower()
        if n:find("aizone") or n:find("ai_zone") or n:find("aizones") or n:find("npc") then
            AIZonesCache[obj] = true
            found = true
        end
    end
    if not found then
        for _, obj in pairs(Workspace:GetChildren()) do
            if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid")
               and not Players:GetPlayerFromCharacter(obj) then
                AIZonesCache[obj] = true
            end
        end
    end
end

local fovCircle = newDrawing("Circle", {
    Thickness = 1, Filled = false,
    Color     = Color3.fromRGB(255, 255, 255),
    Radius    = ESP_CONFIG.FOVRadius,
    Visible   = false,
})

local snapLine = newDrawing("Line", {
    Thickness = 1,
    Color     = Color3.fromRGB(255, 50, 50),
    Visible   = false,
})

local function createESPFor(character, isPlayer)
    if not character then return end
    if not character:FindFirstChild("HumanoidRootPart") then return end
    if isPlayer and Players:GetPlayerFromCharacter(character) == LP then return end
    if Drawings[character] then return end

    local base = isPlayer and ESP_CONFIG.PlayerColor or ESP_CONFIG.NPCColor

    local Box       = newDrawing("Square", { Thickness=1, Filled=false, Color=base, Visible=false })
    local Line      = newDrawing("Line",   { Thickness=1, Color=base, Visible=false })
    local NameBg    = newDrawing("Square", { Thickness=0, Filled=true, Color=ESP_CONFIG.NameBgColor, Transparency=ESP_CONFIG.NameBgTransparency, Visible=false })
    local NameText  = newDrawing("Text",   { Size=14, Center=true, Outline=true, Color=base, Visible=false })
    local DistText  = newDrawing("Text",   { Size=12, Center=true, Outline=true, Color=base, Visible=false })
    local HealthBg  = newDrawing("Square", { Thickness=1, Filled=true, Color=Color3.fromRGB(20,20,20), Visible=false })
    local HealthBar = newDrawing("Square", { Thickness=0, Filled=true, Color=Color3.fromRGB(0,255,0), Visible=false })
    local HeadDot   = newDrawing("Circle", { Thickness=1, Filled=true, Color=base, Radius=4, Visible=false })

    Drawings[character] = {
        IsPlayer    = isPlayer,
        LastTW      = 0,
        LastTH      = 0,
        DisplayName = resolveDisplayName(character, isPlayer),
        Box = Box, Line = Line, NameBg = NameBg, NameText = NameText,
        DistText = DistText, HealthBg = HealthBg, HealthBar = HealthBar,
        HeadDot = HeadDot,
        drawList = { Box, Line, NameBg, NameText, DistText, HealthBg, HealthBar, HeadDot },
    }
end

local function removeESPFor(character)
    local entry = Drawings[character]
    if not entry then return end
    for i = 1, #entry.drawList do
        pcall(function() entry.drawList[i]:Remove() end)
    end
    Drawings[character] = nil
end

local function clearAllESP()
    local chars = {}
    for char in pairs(Drawings) do chars[#chars+1] = char end
    for _, char in ipairs(chars) do removeESPFor(char) end
    fovCircle.Visible = false
    snapLine.Visible  = false
end

local function updateESP(dt)
    if not ESP_CONFIG.Enabled then return end

    zoneTimer = zoneTimer + dt
    if zoneTimer >= ZONE_REFRESH then
        zoneTimer = 0
        refreshAIZones()
    end

    local myChar = LP.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end

    local camera = Workspace.CurrentCamera
    if not camera then return end

    local vpX  = camera.ViewportSize.X
    local vpY  = camera.ViewportSize.Y
    local vpCX = vpX / 2
    local vpCY = vpY / 2

    if ESP_CONFIG.PlayerRGB then playerHue = (playerHue + ESP_CONFIG.PlayerRGBSpeed * 0.01) % 1 end
    if ESP_CONFIG.NPCRGB     then npcHue   = (npcHue   + ESP_CONFIG.NPCRGBSpeed     * 0.01) % 1 end

    local playerColor = ESP_CONFIG.PlayerRGB and Color3.fromHSV(playerHue, 1, 1) or ESP_CONFIG.PlayerColor
    local npcColor    = ESP_CONFIG.NPCRGB    and Color3.fromHSV(npcHue,    1, 1) or ESP_CONFIG.NPCColor

    local pad = ESP_CONFIG.NameBgPadding
    local gap = 4

    fovCircle.Visible = ESP_CONFIG.ShowFOVCircle
    if ESP_CONFIG.ShowFOVCircle then
        fovCircle.Position = Vector2.new(vpCX, vpCY)
        fovCircle.Radius   = ESP_CONFIG.FOVRadius
    end

    local snapDist = math.huge
    local snapTo   = nil
    local myPos    = myRoot.Position

    for character, entry in pairs(Drawings) do
        local root = character:FindFirstChild("HumanoidRootPart")
        local hum  = character:FindFirstChildOfClass("Humanoid")
        local head = character:FindFirstChild("Head")

        local dl = entry.drawList
        if not root or not hum or hum.Health <= 0 then
            for i = 1, #dl do dl[i].Visible = false end
            continue
        end

        local dist3d = (root.Position - myPos).Magnitude
        if dist3d > ESP_CONFIG.MaxDistance then
            for i = 1, #dl do dl[i].Visible = false end
            continue
        end

        local topWorld = (head and head.Position or root.Position) + Vector3.new(0, 0.6, 0)
        local botWorld = root.Position - Vector3.new(0, 2.9, 0)

        local topV3  = camera:WorldToViewportPoint(topWorld)
        local botV3  = camera:WorldToViewportPoint(botWorld)
        local headV3 = camera:WorldToViewportPoint(head and head.Position or topWorld)

        if topV3.Z <= 0 or botV3.Z <= 0 then
            for i = 1, #dl do dl[i].Visible = false end
            continue
        end

        local height  = math.abs(topV3.Y - botV3.Y)
        local width   = height * 0.5
        local topY    = math.min(topV3.Y, botV3.Y)
        local centerX = (topV3.X + botV3.X) / 2

        if not ESP_CONFIG.BoxScaling then
            height  = ESP_CONFIG.BaseBoxHeight
            width   = ESP_CONFIG.BaseBoxWidth
            topY    = topV3.Y - height / 2
        end

        if height < 12 then
            local scale = 12 / math.max(height, 0.001)
            height  = height * scale
            width   = width  * scale
            topY    = topV3.Y - height / 2
        end

        local curColor = (dist3d <= ESP_CONFIG.WarnDistance) and ESP_CONFIG.WarnColor
                         or (entry.IsPlayer and playerColor or npcColor)

        local box = entry.Box
        box.Visible = ESP_CONFIG.ShowBox
        if ESP_CONFIG.ShowBox then
            box.Size     = Vector2.new(width, height)
            box.Position = Vector2.new(centerX - width / 2, topY)
            box.Color    = curColor
        end

        local line = entry.Line
        line.Visible = ESP_CONFIG.ShowLine
        if ESP_CONFIG.ShowLine then
            line.From  = Vector2.new(vpCX, vpY)
            line.To    = Vector2.new(centerX, topY + height)
            line.Color = curColor
        end

        local dot = entry.HeadDot
        dot.Visible = ESP_CONFIG.ShowHeadDot
        if ESP_CONFIG.ShowHeadDot then
            dot.Position = Vector2.new(headV3.X, headV3.Y)
            dot.Color    = curColor
            dot.Radius   = math.clamp(width * 0.18, 2, 6)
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
        nb.Visible = ESP_CONFIG.ShowName and ESP_CONFIG.NameBackground
        if nb.Visible then
            nb.Size         = Vector2.new(bgW, bgH)
            nb.Position     = Vector2.new(centerX - bgW / 2, plateTopY)
            nb.Color        = ESP_CONFIG.NameBgColor
            nb.Transparency = ESP_CONFIG.NameBgTransparency
        end

        nt.Visible = ESP_CONFIG.ShowName
        if ESP_CONFIG.ShowName then
            nt.Position = Vector2.new(
                centerX,
                plateTopY + bgH / 2 - entry.LastTH / 2 + entry.LastTH * 0.1
            )
        end

        local dt2 = entry.DistText
        dt2.Visible = ESP_CONFIG.ShowDistance
        if ESP_CONFIG.ShowDistance then
            dt2.Text     = string.format("[%d studs]", math.floor(dist3d))
            dt2.Position = Vector2.new(centerX, topY + height + gap)
            dt2.Color    = curColor
        end

        local hbg = entry.HealthBg
        local hbar = entry.HealthBar
        hbg.Visible  = ESP_CONFIG.ShowHealth
        hbar.Visible = ESP_CONFIG.ShowHealth
        if ESP_CONFIG.ShowHealth then
            local ratio = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or 0
            local barX  = centerX - width / 2 - 6
            hbg.Size      = Vector2.new(5, height + 2)
            hbg.Position  = Vector2.new(barX - 1, topY - 1)
            hbar.Size     = Vector2.new(3, height * ratio)
            hbar.Position = Vector2.new(barX, topY + height * (1 - ratio))
            hbar.Color    = getHealthColor(ratio)
        end

        if ESP_CONFIG.ShowSnapLine then
            local sx = centerX - vpCX
            local sy = (topY + height / 2) - vpCY
            if math.sqrt(sx*sx + sy*sy) < ESP_CONFIG.FOVRadius and dist3d < snapDist then
                snapDist = dist3d
                snapTo   = Vector2.new(centerX, topY + height / 2)
            end
        end
    end

    snapLine.Visible = ESP_CONFIG.ShowSnapLine and snapTo ~= nil
    if snapLine.Visible then
        snapLine.From = Vector2.new(vpCX, vpCY)
        snapLine.To   = snapTo
    end
end

local function scanNPCs()
    for zone in pairs(AIZonesCache) do
        if typeof(zone) == "Instance" and zone:IsA("Model") then
            for _, desc in pairs(zone:GetDescendants()) do
                if desc:IsA("Model") and not Drawings[desc]
                   and desc:FindFirstChildOfClass("Humanoid") and isNPC(desc) then
                    safe(createESPFor, desc, false)
                end
            end
        end
    end
    for _, obj in pairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and not Drawings[obj]
           and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
            safe(createESPFor, obj, false)
        end
    end
end

local function removeByFilter(filterFn)
    local toRemove = {}
    for char, entry in pairs(Drawings) do
        if filterFn(entry) then toRemove[#toRemove+1] = char end
    end
    for _, char in ipairs(toRemove) do removeESPFor(char) end
end

local function refreshTargets()
    refreshAIZones()

    if ESP_CONFIG.ShowPlayers then
        for _, plr in pairs(Players:GetPlayers()) do
            if plr ~= LP and plr.Character then
                safe(createESPFor, plr.Character, true)
            end
        end
    else
        removeByFilter(function(e) return e.IsPlayer end)
    end

    if ESP_CONFIG.ShowNPCs then
        scanNPCs()
    else
        removeByFilter(function(e) return not e.IsPlayer end)
    end
end

local function setupPlayer(plr)
    if plr == LP then return end
    plr.CharacterAdded:Connect(function(char)
        task.wait(0.5)
        if ESP_CONFIG.Enabled and ESP_CONFIG.ShowPlayers then safe(createESPFor, char, true) end
    end)
    if plr.Character then safe(createESPFor, plr.Character, true) end
end

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(plr)
    if plr.Character then removeESPFor(plr.Character) end
end)
for _, plr in pairs(Players:GetPlayers()) do setupPlayer(plr) end

Workspace.DescendantAdded:Connect(function(obj)
    if not ESP_CONFIG.Enabled or not ESP_CONFIG.ShowNPCs then return end
    if obj:IsA("Model") and not Drawings[obj]
       and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
        if not pendingRefresh then
            pendingRefresh = true
            task.delay(0.3, function()
                pendingRefresh = false
                if ESP_CONFIG.Enabled and ESP_CONFIG.ShowNPCs then safe(createESPFor, obj, false) end
            end)
        end
    end
end)

Workspace.DescendantRemoving:Connect(function(obj)
    if obj:IsA("Model") and Drawings[obj] then removeESPFor(obj) end
end)

local function connectRender()
    if renderConn then renderConn:Disconnect() end
    renderConn = RunService.RenderStepped:Connect(function(dt)
        if ESP_CONFIG.Enabled then safe(updateESP, dt) end
    end)
end

connectRender()

LP.OnTeleport:Connect(function()
    safe(clearAllESP)
    task.wait(3)
    connectRender()
    if ESP_CONFIG.Enabled then safe(refreshTargets) end
end)

-- ═══════════════════════════════════════════════════════════
-- MODULE 3: LOOT ESP
-- ═══════════════════════════════════════════════════════════
if not D then
    warn("[LootESP] Drawing API unavailable — Loot ESP disabled")
end

local LOOT_CFG = {
    LootEnabled        = D and true or false,
    LootMaxDist        = 300,
    TextMaxDist        = 300,
    MaxLootVisible     = 60,
    LootFadeStart      = 0.70,
    LootTextNear       = 13,
    LootTextFar        = 9,
    LootDotRadius      = 5,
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

local HIDDEN_EXACT = {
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
local HIDDEN_KEYS = {
    "hidden","cache","stash","secret","buried",
    "safe","register","helix","organ","serum","stim",
    "kgb satchel","abpopa","gift box",
    "weapon harness","rucksack","keychain",
    "supply drop","military supply",
    "laptop","hacker","server rack","server",
    "pc case","system unit","electronics",
}

local MILITARY_EXACT = {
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
    ["air drop"]=true, ["edf supply"]=true,
    ["edf supply drop"]=true,
    ["military supply"]=true, ["arsenal"]=true, ["armory"]=true,
    ["gun case"]=true, ["rifle case"]=true, ["pistol case"]=true,
    ["tactical bag"]=true, ["army bag"]=true,
    ["bench"]=true, ["station"]=true,
}
local MILITARY_KEYS = {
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

local MEDICAL_EXACT = {
    ["med bag"]=true, ["medical bag"]=true, ["medkit"]=true,
    ["first aid"]=true, ["first aid kit"]=true,
    ["crash bag"]=true, ["lunchbox"]=true,
    ["food crate"]=true, ["ration"]=true, ["provisions"]=true,
    ["medical supply"]=true, ["pharmacy"]=true,
    ["fridge"]=true, ["freezer"]=true,
}
local MEDICAL_KEYS = {
    "med bag","medical bag","medkit","first aid","crash bag",
    "lunchbox","food crate","ration","provision",
    "medical supply","pharmacy","fridge","freezer",
    "medical","food","water","heal","health","aid","drink",
    "kitchen","grocery","drug","consumable",
}

local function containerCategory(name)
    if not name then return "military" end
    local lo = name:lower()

    if HIDDEN_EXACT[lo]   then return "hidden"   end
    if MEDICAL_EXACT[lo]  then return "medical"  end
    if MILITARY_EXACT[lo] then return "military" end

    for _, k in ipairs(HIDDEN_KEYS)   do if lo:find(k, 1, true) then return "hidden"   end end
    for _, k in ipairs(MEDICAL_KEYS)  do if lo:find(k, 1, true) then return "medical"  end end
    for _, k in ipairs(MILITARY_KEYS) do if lo:find(k, 1, true) then return "military" end end
    return "military"
end

local function catColor(cat)
    if cat == "hidden"  then return LOOT_CFG.ColHidden  end
    if cat == "medical" then return LOOT_CFG.ColMedical  end
    return LOOT_CFG.ColMilitary
end

local LootCam
local function refreshLootCam() LootCam = Workspace.CurrentCamera end

local function lootW2S(world)
    if not LootCam then return Vector2.new(), false end
    local sp = LootCam:WorldToViewportPoint(world)
    if sp.Z <= 0 then return Vector2.new(sp.X, sp.Y), false end
    return Vector2.new(sp.X, sp.Y), true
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

local function cleanName(attr, fallback)
    local s = attr and tostring(attr) or ""
    if s == "" or s == "?" or s:match("^%s*$") then s = fallback or "Unknown" end
    if #s > 24 and s:match("^%d+$") then s = fallback or "Unknown" end
    return s
end

local _lootHrpPos = nil
local function refreshLootHRP()
    local char = LP.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    _lootHrpPos = hrp and hrp.Position or nil
end

local function distFromLoot(pos)
    if not _lootHrpPos then return 99999 end
    return math.round((_lootHrpPos - pos).Magnitude)
end

local lastErrWarn = 0
local function lootSafeCall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and tick() - lastErrWarn > 5 then
        lastErrWarn = tick()
        warn("[LootESP] " .. tostring(err))
    end
end

local ItemsListCache = nil
local function getItemsList()
    if not ItemsListCache or not ItemsListCache.Parent then
        ItemsListCache = RS:FindFirstChild("ItemsList")
    end
    return ItemsListCache
end

local LootCache          = {}
local LootDraw           = {}
local WatchedContainers  = {}
local WatchedCorpses     = {}
local AttrConns          = {}
local PromptConns        = {}
local OpenedContainers   = setmetatable({}, {__mode="k"})
local PlayerOpened       = setmetatable({}, {__mode="k"})
local lastWatchClean     = 0
local WATCH_CLEAN_INT    = 4

local function killDraw(obj)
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

local function killDrawDead()
    for obj in pairs(LootDraw) do
        if not LootCache[obj] then killDraw(obj) end
    end
end

local function purgeContainer(obj, markOpened)
    if not obj then return end
    if markOpened then OpenedContainers[obj] = true end
    PlayerOpened[obj] = nil
    LootCache[obj]    = nil
    killDraw(obj)
end

local function hookPrompt(c)
    if PromptConns[c] and #PromptConns[c] > 0 then return true end
    local connected = false
    local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        pcall(function()
            if not PromptConns[c] then PromptConns[c] = {} end
            table.insert(PromptConns[c], prompt.PromptTriggered:Connect(function()
                PlayerOpened[c] = true; purgeContainer(c, true)
            end))
            table.insert(PromptConns[c], prompt.PromptButtonHoldBegan:Connect(function()
                PlayerOpened[c] = true; purgeContainer(c, true)
            end))
        end)
        connected = true
    end
    local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function()
            if not PromptConns[c] then PromptConns[c] = {} end
            table.insert(PromptConns[c], cd.MouseClick:Connect(function()
                PlayerOpened[c] = true; purgeContainer(c, true)
            end))
        end)
        connected = true
    end
    return connected
end

local function hookContainerAttrs(c)
    if WatchedContainers[c] then return end
    WatchedContainers[c] = true
    if not AttrConns[c] then AttrConns[c] = {} end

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
        local initializing = true
        task.delay(2, function() initializing = false end)
        local function onInvChanged()
            if initializing then return end
            purgeContainer(c, true)
        end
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
    if WatchedCorpses[corpse] then return end
    WatchedCorpses[corpse] = true
    local inv = corpse:FindFirstChild("Inventory")
    if not inv then return end
    if not AttrConns[corpse] then AttrConns[corpse] = {} end
    pcall(function()
        table.insert(AttrConns[corpse], inv.ChildRemoved:Connect(function()
            if not LOOT_CFG.RemoveWhenOpened then return end
            if #inv:GetChildren() == 0 then purgeContainer(corpse, true) end
        end))
    end)
end

local function cleanWatchedContainers()
    local now = tick()
    if now - lastWatchClean < WATCH_CLEAN_INT then return end
    lastWatchClean = now
    for c in pairs(WatchedContainers) do
        if not c or not c.Parent then
            WatchedContainers[c] = nil
            OpenedContainers[c]  = nil
            PlayerOpened[c]      = nil
            LootCache[c]         = nil
            killDraw(c)
            if PromptConns[c] then
                for _, cn in ipairs(PromptConns[c]) do pcall(function() cn:Disconnect() end) end
                PromptConns[c] = nil
            end
            if AttrConns[c] then
                for _, cn in ipairs(AttrConns[c]) do pcall(function() cn:Disconnect() end) end
                AttrConns[c] = nil
            end
        end
    end
    for corpse in pairs(WatchedCorpses) do
        if not corpse or not corpse.Parent then
            WatchedCorpses[corpse] = nil
            if AttrConns[corpse] then
                for _, cn in ipairs(AttrConns[corpse]) do pcall(function() cn:Disconnect() end) end
                AttrConns[corpse] = nil
            end
        end
    end
end

local KNOWN_EXACT = {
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
    ["edf supply"]=true,["air drop"]=true,
    ["supply drop"]=true,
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

local function isLootContainer(obj)
    if not obj:IsA("Model") and not obj:IsA("BasePart") then return false end
    if obj:GetAttribute("CanSpawnLoot") ~= nil then return true end
    local lo = obj.Name:lower()
    if KNOWN_EXACT[lo] then return true end
    if obj:FindFirstChild("Inventory") then return true end
    return false
end

local CONTAINER_SCAN_ROOTS = {
    "Containers","Map","World","Level","Props","Loot",
    "Objects","Interactables","Buildings","Lootables","Items","Static",
}

local function scanFolder(folder, newCache, maxD, depth)
    if not folder or depth > 4 then return end
    for _, c in ipairs(folder:GetChildren()) do
        if OpenedContainers[c] then continue end
        if not isLootContainer(c) then
            if c:IsA("Folder") or c:IsA("Model") then
                scanFolder(c, newCache, maxD, depth + 1)
            end
            continue
        end
        lootSafeCall(watchContainer, c)
        if LOOT_CFG.RemoveWhenOpened and
           (c:GetAttribute("CanSpawnLoot") == false or c:GetAttribute("IsOpened") == true) then
            OpenedContainers[c] = true; killDraw(c); continue
        end
        local pos = getPos(c); if not pos then continue end
        local d   = distFromLoot(pos); if d > maxD then continue end
        local cname = cleanName(c:GetAttribute("DisplayName"), c.Name)
        local cat   = containerCategory(cname)
        if cat == "military" and not LOOT_CFG.ShowMilitary then continue end
        if cat == "medical"  and not LOOT_CFG.ShowMedical  then continue end
        if cat == "hidden"   and not LOOT_CFG.ShowHidden   then continue end
        newCache[c] = {pos=pos, col=catColor(cat), ltype="container",
                       cat=cat, dist=d, distStr=d.."m"}
    end
end

local function tryScanFallback(newCache, maxD)
    for _ in pairs(newCache) do return end
    for _, child in ipairs(Workspace:GetChildren()) do
        if child:IsA("Folder") or child:IsA("Model") then
            local lo = child.Name:lower()
            if lo == "camera" or lo == "terrain" or lo == "nocollision" then continue end
            scanFolder(child, newCache, maxD, 1)
        end
    end
end

local function updateLootCache()
    refreshLootHRP()
    local newCache = {}
    local maxD = LOOT_CFG.LootMaxDist

    if LOOT_CFG.ShowContainers then
        for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do
            scanFolder(Workspace:FindFirstChild(rootName), newCache, maxD, 1)
        end
        lootSafeCall(tryScanFallback, newCache, maxD)
    end

    local droots = Workspace:FindFirstChild("DroppedItems")
    if droots then
        for _, dr in ipairs(droots:GetChildren()) do
            if OpenedContainers[dr] then continue end
            local pos = getPos(dr); if not pos then continue end
            local dm  = distFromLoot(pos); if dm > maxD then continue end
            local name = cleanName(dr:GetAttribute("DisplayName"), dr.Name)
            local nlo  = name:lower()
            local isCorpse = dr:FindFirstChildOfClass("Humanoid") ~= nil
                          or nlo:find("corpse") or nlo:find("body")
                          or nlo:find("bandit") or nlo:find("scav")
                          or nlo:find("enemy")  or nlo:find("npc")
            if isCorpse then
                if not LOOT_CFG.ShowCorpses then continue end
                lootSafeCall(watchContainer, dr)
                lootSafeCall(watchCorpseInv, dr)
                if LOOT_CFG.RemoveWhenOpened and dr:GetAttribute("CanSpawnLoot") == false then
                    OpenedContainers[dr] = true; killDraw(dr); continue
                end
                local inv = dr:FindFirstChild("Inventory")
                local cnt = inv and #inv:GetChildren() or 0
                newCache[dr] = {pos=pos, col=LOOT_CFG.ColHidden, ltype="corpse",
                                cat="hidden", dist=dm, distStr=dm.."m",
                                label=name.." ("..cnt..")", arrow=true}
            else
                if not LOOT_CFG.ShowDrops then continue end
                local v    = 0
                local list = getItemsList()
                if list then
                    local item = list:FindFirstChild(name)
                    if item and item:FindFirstChild("ItemProperties") then
                        v = item.ItemProperties:GetAttribute("Price") or 0
                    end
                end
                if LOOT_CFG.MinValue > 0 and v < LOOT_CFG.MinValue then continue end
                local cat = containerCategory(name)
                newCache[dr] = {pos=pos, col=catColor(cat), ltype="drop",
                                cat=cat, dist=dm, distStr=dm.."m", label=name}
            end
        end
    end

    local no = Workspace:FindFirstChild("NoCollision")
    local ex = no and no:FindFirstChild("ExitLocations")
    if ex and LOOT_CFG.ShowExits then
        for _, e in ipairs(ex:GetChildren()) do
            local pos = getPos(e); if not pos then continue end
            local dm  = distFromLoot(pos); if dm > maxD then continue end
            local ename = cleanName(e:GetAttribute("DisplayName"), e.Name)
            if ename == "Unknown" or ename == "" then ename = "EXIT" end
            newCache[e] = {pos=pos, col=LOOT_CFG.ColExit, ltype="exit",
                           dist=dm, distStr=dm.."m", label=ename, arrow=true}
        end
    end

    local qroot = Workspace:FindFirstChild("QuestItems")
    if qroot and LOOT_CFG.ShowQuests then
        for _, q in ipairs(qroot:GetChildren()) do
            if q:GetAttribute("Hidden") == true then continue end
            local pos = getPos(q); if not pos then continue end
            local dm  = distFromLoot(pos); if dm > maxD then continue end
            local qname = cleanName(q:GetAttribute("DisplayName"), q.Name)
            newCache[q] = {pos=pos, col=LOOT_CFG.ColQuest, ltype="quest",
                           dist=dm, distStr=dm.."m", label=qname, arrow=true}
        end
    end

    LootCache = newCache
    cleanWatchedContainers()
end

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

local function edgeArrow(worldPos)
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

local function ensureDraw(obj, col)
    if LootDraw[obj] then return end
    if not D then return end

    local cobj = CIRCLE_OK and D.new("Circle") or D.new("Square")
    if CIRCLE_OK then cobj.NumSides = 20
    else cobj.Size = Vector2.new(LOOT_CFG.LootDotRadius*2, LOOT_CFG.LootDotRadius*2) end
    cobj.Filled = true; cobj.Color = col; cobj.Visible = false

    local ring = CIRCLE_OK and D.new("Circle") or D.new("Square")
    if CIRCLE_OK then ring.NumSides = 20; ring.Filled = false; ring.Thickness = 1.5
    else ring.Size = Vector2.new(LOOT_CFG.LootDotRadius*2+3, LOOT_CFG.LootDotRadius*2+3) end
    ring.Color = Color3.new(0,0,0); ring.Visible = false

    local lobj = D.new("Text")
    lobj.Text = ""; lobj.Center = true; lobj.Outline = true
    lobj.OutlineColor = Color3.new(0,0,0); lobj.Font = FONT
    lobj.Color = col; lobj.Visible = false

    local bg = D.new("Square")
    bg.Filled = true; bg.Color = Color3.new(0,0,0); bg.Visible = false

    local lineObj = D.new("Line")
    lineObj.Thickness = 1; lineObj.Visible = false

    local arr = D.new("Triangle")
    arr.Filled = true; arr.Color = col; arr.Visible = false

    local arrBg = D.new("Triangle")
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

local function hideAll(dd)
    dd.circle.obj.Visible  = false
    dd.ring.obj.Visible    = false
    dd.lbl.obj.Visible     = false
    dd.bg.obj.Visible      = false
    dd.line.obj.Visible    = false
    dd.arrow.obj.Visible   = false
    dd.arrowBg.obj.Visible = false
end

local ARROW_HALF = 8
local ARROW_LEN  = 14

local function drawArrow(dd, pos2d, angle, col, alpha)
    local ah  = ARROW_HALF
    local al  = ARROW_LEN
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

local function drawLootLayer()
    if not LootCam or not LOOT_CFG.LootEnabled or not D then return end
    killDrawDead()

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
        ensureDraw(obj, data.col)
        local dd = LootDraw[obj]
        if not dd then continue end

        if idx < startI then hideAll(dd); continue end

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
                local ap, angle = edgeArrow(data.pos + Vector3.new(0,1.5,0))
                if ap then
                    hideAll(dd)
                    drawArrow(dd, ap, angle, col, math.max(0.4, alpha))
                    dd.lbl.obj.Text         = data.distStr or (dist.."m")
                    dd.lbl.obj.Color        = col
                    dd.lbl.obj.Position     = Vector2.new(ap.X, ap.Y - 14)
                    dd.lbl.obj.Size         = textSz
                    dd.lbl.obj.Transparency = 1 - math.max(0.4, alpha)
                    dd.lbl.obj.Visible      = true
                    continue
                end
            end
            hideAll(dd); continue
        end

        dd.arrow.obj.Visible   = false
        dd.arrowBg.obj.Visible = false
        dd.line.obj.Visible    = false

        local circleTrans = 1 - alpha
        dd.circle.obj.Color        = col
        dd.circle.obj.Transparency = circleTrans
        dd.circle.obj.Visible      = true
        if CIRCLE_OK then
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
-- UNIFIED RAYFIELD GUI
-- ═══════════════════════════════════════════════════════════
local Window = Rayfield:CreateWindow({
    Name              = "Project Delta — Bench Tools",
    LoadingTitle      = "olliE's bench",
    LoadingSubtitle   = "Time · Weather · Crosshair · ESP · Loot",
    ConfigurationSaving = {
        Enabled    = true,
        FolderName = "DeltaBench",
        FileName   = "unified_config",
    },
    Discord   = { Enabled = false },
    KeySystem = false,
})

-- ── TAB: ВРЕМЯ ───────────────────────────────────────────
local TimeTab = Window:CreateTab("Время", nil)
TimeTab:CreateSection("Управление временем")
TimeTab:CreateSlider({
    Name        = "Час (ClockTime)",
    Range       = {0, 24},
    Increment   = 0.1,
    Suffix      = " ч",
    CurrentValue = Lighting.ClockTime,
    Flag        = "clockSlider",
    Callback    = function(v)
        State.targetClock   = v
        if not State.fullbright then State.weatherOverride = true end
        Lighting.ClockTime = v
    end,
})
TimeTab:CreateSection("Быстрый выбор")
TimeTab:CreateButton({ Name = "🌅  Рассвет  (06:00)", Callback = function()
    State.targetClock = 6; State.weatherOverride = true; Lighting.ClockTime = 6
end })
TimeTab:CreateButton({ Name = "☀️  День    (14:00)", Callback = function()
    State.targetClock = 14; State.weatherOverride = true; Lighting.ClockTime = 14
end })
TimeTab:CreateButton({ Name = "🌆  Закат   (18:30)", Callback = function()
    State.targetClock = 18.5; State.weatherOverride = true; Lighting.ClockTime = 18.5
end })
TimeTab:CreateButton({ Name = "🌙  Ночь    (00:00)", Callback = function()
    State.targetClock = 0; State.weatherOverride = true; Lighting.ClockTime = 0
end })

-- ── TAB: ПОГОДА ──────────────────────────────────────────
local WeatherTab = Window:CreateTab("Погода", nil)
WeatherTab:CreateSection("Контроль окружения")
WeatherTab:CreateToggle({
    Name = "Удерживать погоду", CurrentValue = false, Flag = "weatherLock",
    Callback = function(v)
        State.weatherOverride = v
        if v then
            State.targetClock      = Lighting.ClockTime
            State.targetBrightness = Lighting.Brightness
            State.targetFogEnd     = Lighting.FogEnd
            State.targetAmbient    = Lighting.Ambient
            State.targetOutdoor    = Lighting.OutdoorAmbient
        end
    end,
})
WeatherTab:CreateToggle({
    Name = "Fullbright (максимальная видимость)", CurrentValue = false, Flag = "fullbrightToggle",
    Callback = function(v)
        State.fullbright = v
        if v then
            State.savedShadows    = Lighting.GlobalShadows
            State.weatherOverride = false
        else
            Lighting.GlobalShadows = State.savedShadows
        end
    end,
})
WeatherTab:CreateSection("Параметры")
WeatherTab:CreateSlider({ Name = "Яркость (Brightness)", Range = {0,5}, Increment = 0.1, CurrentValue = Lighting.Brightness, Flag = "brightnessSlider",
    Callback = function(v) State.targetBrightness = v; State.weatherOverride = true; Lighting.Brightness = v end })
WeatherTab:CreateSlider({ Name = "Дальность тумана (FogEnd)", Range = {0,100000}, Increment = 500, CurrentValue = Lighting.FogEnd, Flag = "fogSlider",
    Callback = function(v) State.targetFogEnd = v; State.weatherOverride = true; Lighting.FogEnd = v end })
WeatherTab:CreateColorPicker({ Name = "Ambient", Color = Lighting.Ambient, Flag = "ambientPicker",
    Callback = function(c) State.targetAmbient = c; State.weatherOverride = true; Lighting.Ambient = c end })
WeatherTab:CreateColorPicker({ Name = "OutdoorAmbient", Color = Lighting.OutdoorAmbient, Flag = "outdoorPicker",
    Callback = function(c) State.targetOutdoor = c; State.weatherOverride = true; Lighting.OutdoorAmbient = c end })
WeatherTab:CreateSection("Сброс")
WeatherTab:CreateButton({ Name = "⟳  Сбросить — вернуть серверные значения", Callback = function()
    State.weatherOverride = false; State.fullbright = false
    Lighting.GlobalShadows = State.savedShadows
    Rayfield:Notify({ Title = "Погода сброшена", Content = "Сервер вернул управление", Duration = 2 })
end })

-- ── TAB: ПРИЦЕЛ ──────────────────────────────────────────
local CrossTab = Window:CreateTab("Прицел", nil)
CrossTab:CreateSection("Основное")
CrossTab:CreateToggle({ Name = "Включить прицел", CurrentValue = true, Flag = "crossEnabled",
    Callback = function(v) State.crossEnabled = v; applyCrosshair() end })
CrossTab:CreateDropdown({ Name = "Стиль", Options = {"Точка","Крест","Крест + Точка","T-образный"}, CurrentOption = {"Точка"}, Flag = "crossStyle",
    Callback = function(option)
        local opt = type(option) == "table" and option[1] or option
        local map = { ["Точка"]="Dot", ["Крест"]="Cross", ["Крест + Точка"]="CrossDot", ["T-образный"]="T" }
        State.crossStyle = map[opt] or "Dot"; applyCrosshair()
    end })
CrossTab:CreateColorPicker({ Name = "Цвет прицела", Color = State.crossColor, Flag = "crossColor",
    Callback = function(c) State.crossColor = c; applyCrosshair() end })
CrossTab:CreateToggle({ Name = "Чёрная обводка (outline)", CurrentValue = true, Flag = "crossOutline",
    Callback = function(v) State.crossOutline = v; applyCrosshair() end })
CrossTab:CreateSection("Размеры")
CrossTab:CreateSlider({ Name = "Толщина линий / Размер точки", Range = {1,8}, Increment = 1, CurrentValue = 2, Flag = "crossThick",
    Callback = function(v) State.crossThick = v; applyCrosshair() end })
CrossTab:CreateSlider({ Name = "Длина луча", Range = {2,30}, Increment = 1, CurrentValue = 8, Flag = "crossLen",
    Callback = function(v) State.crossLen = v; applyCrosshair() end })
CrossTab:CreateSlider({ Name = "Зазор от центра", Range = {0,20}, Increment = 1, CurrentValue = 4, Flag = "crossGap",
    Callback = function(v) State.crossGap = v; applyCrosshair() end })
CrossTab:CreateSection("Прозрачность")
CrossTab:CreateSlider({ Name = "Непрозрачность (%)", Range = {10,100}, Increment = 5, Suffix = "%", CurrentValue = 100, Flag = "crossOpacity",
    Callback = function(v) State.crossOpacity = v / 100; applyCrosshair() end })
CrossTab:CreateSection("Быстрые пресеты")
CrossTab:CreateButton({ Name = "Пресет — Точка (компактный)", Callback = function()
    State.crossStyle="Dot"; State.crossThick=3; State.crossGap=0; State.crossLen=8; State.crossOpacity=1
    applyCrosshair(); Rayfield:Notify({Title="Прицел", Content="Пресет: Точка", Duration=1.5})
end })
CrossTab:CreateButton({ Name = "Пресет — Крест (тактический)", Callback = function()
    State.crossStyle="CrossDot"; State.crossThick=1; State.crossGap=3; State.crossLen=10; State.crossOpacity=1
    applyCrosshair(); Rayfield:Notify({Title="Прицел", Content="Пресет: Тактический крест", Duration=1.5})
end })
CrossTab:CreateButton({ Name = "Пресет — T-образный", Callback = function()
    State.crossStyle="T"; State.crossThick=2; State.crossGap=2; State.crossLen=8; State.crossOpacity=1
    applyCrosshair(); Rayfield:Notify({Title="Прицел", Content="Пресет: T-образный", Duration=1.5})
end })

-- ── TAB: ESP ─────────────────────────────────────────────
local ESPTab      = Window:CreateTab("ESP",      4483362458)
local ColorTab    = Window:CreateTab("ESP Colors", 4483362458)
local ESPConfigTab= Window:CreateTab("ESP Config", 4483362458)

ESPTab:CreateSection("General")
ESPTab:CreateToggle({ Name="Enable ESP", CurrentValue=false, Flag="ESP_Enabled",
    Callback=function(s)
        ESP_CONFIG.Enabled = s
        if s then refreshTargets() else clearAllESP() end
        fovCircle.Visible = false; snapLine.Visible = false
    end })
ESPTab:CreateSection("Targets")
ESPTab:CreateToggle({ Name="Players", CurrentValue=true, Flag="Show_Players",
    Callback=function(s) ESP_CONFIG.ShowPlayers=s; if ESP_CONFIG.Enabled then refreshTargets() end end })
ESPTab:CreateToggle({ Name="Hostile NPCs Only", CurrentValue=true, Flag="Show_NPCs",
    Callback=function(s) ESP_CONFIG.ShowNPCs=s; if ESP_CONFIG.Enabled then refreshTargets() end end })
ESPTab:CreateSection("Visuals")
ESPTab:CreateToggle({ Name="Box",        CurrentValue=true, Flag="Show_Box",      Callback=function(s) ESP_CONFIG.ShowBox=s      end })
ESPTab:CreateToggle({ Name="Line",       CurrentValue=true, Flag="Show_Line",     Callback=function(s) ESP_CONFIG.ShowLine=s     end })
ESPTab:CreateToggle({ Name="Name",       CurrentValue=true, Flag="Show_Name",     Callback=function(s) ESP_CONFIG.ShowName=s     end })
ESPTab:CreateToggle({ Name="Distance",   CurrentValue=true, Flag="Show_Distance", Callback=function(s) ESP_CONFIG.ShowDistance=s end })
ESPTab:CreateToggle({ Name="Health",     CurrentValue=true, Flag="Show_Health",   Callback=function(s) ESP_CONFIG.ShowHealth=s   end })
ESPTab:CreateToggle({ Name="Head Dot",   CurrentValue=true, Flag="Show_HeadDot",  Callback=function(s) ESP_CONFIG.ShowHeadDot=s  end })
ESPTab:CreateToggle({ Name="Snap Line",  CurrentValue=true, Flag="Show_Snap",     Callback=function(s) ESP_CONFIG.ShowSnapLine=s end })
ESPTab:CreateToggle({ Name="FOV Circle", CurrentValue=true, Flag="Show_FOV",
    Callback=function(s)
        ESP_CONFIG.ShowFOVCircle = s
        fovCircle.Visible = s and ESP_CONFIG.Enabled
    end })

ESPConfigTab:CreateSection("Box Scaling")
ESPConfigTab:CreateToggle({ Name="Dynamic Box Size", CurrentValue=true, Flag="Box_Scaling",
    Callback=function(s) ESP_CONFIG.BoxScaling=s end })
ESPConfigTab:CreateSlider({ Name="Base Box Width",  Range={20,100}, Increment=5, CurrentValue=40, Flag="Base_Box_W",
    Callback=function(v) ESP_CONFIG.BaseBoxWidth=v  end })
ESPConfigTab:CreateSlider({ Name="Base Box Height", Range={30,150}, Increment=5, CurrentValue=70, Flag="Base_Box_H",
    Callback=function(v) ESP_CONFIG.BaseBoxHeight=v end })
ESPConfigTab:CreateSection("Name Background")
ESPConfigTab:CreateToggle({ Name="Show Background", CurrentValue=true, Flag="Name_BG",
    Callback=function(s) ESP_CONFIG.NameBackground=s end })
ESPConfigTab:CreateSlider({ Name="Background Transparency", Range={0,1}, Increment=0.05, CurrentValue=0.5, Flag="Name_BG_T",
    Callback=function(v) ESP_CONFIG.NameBgTransparency=v end })
ESPConfigTab:CreateSlider({ Name="Background Padding", Range={0,10}, Increment=1, CurrentValue=3, Flag="Name_BG_P",
    Callback=function(v) ESP_CONFIG.NameBgPadding=v end })
ESPConfigTab:CreateSection("Range & FOV")
ESPConfigTab:CreateSlider({ Name="Max Distance", Range={100,10000}, Increment=100, Suffix="studs", CurrentValue=5000, Flag="Max_Distance",
    Callback=function(v) ESP_CONFIG.MaxDistance=v end })
ESPConfigTab:CreateSlider({ Name="FOV Radius", Range={30,400}, Increment=10, Suffix="px", CurrentValue=120, Flag="FOV_Radius",
    Callback=function(v) ESP_CONFIG.FOVRadius=v; fovCircle.Radius=v end })
ESPConfigTab:CreateSlider({ Name="Warn Distance", Range={10,300}, Increment=5, Suffix="studs", CurrentValue=50, Flag="Warn_Dist",
    Callback=function(v) ESP_CONFIG.WarnDistance=v end })

ColorTab:CreateSection("Player ESP")
ColorTab:CreateColorPicker({ Name="Player Color", Color=ESP_CONFIG.PlayerColor, Flag="Player_Color",
    Callback=function(c) ESP_CONFIG.PlayerColor=c end })
ColorTab:CreateToggle({ Name="Player RGB", CurrentValue=false, Flag="Player_RGB",
    Callback=function(s) ESP_CONFIG.PlayerRGB=s end })
ColorTab:CreateSlider({ Name="Player RGB Speed", Range={0.1,5}, Increment=0.1, CurrentValue=1, Flag="Player_RGB_Speed",
    Callback=function(v) ESP_CONFIG.PlayerRGBSpeed=v end })
ColorTab:CreateSection("NPC ESP")
ColorTab:CreateColorPicker({ Name="NPC Color", Color=ESP_CONFIG.NPCColor, Flag="NPC_Color",
    Callback=function(c) ESP_CONFIG.NPCColor=c end })
ColorTab:CreateToggle({ Name="NPC RGB", CurrentValue=false, Flag="NPC_RGB",
    Callback=function(s) ESP_CONFIG.NPCRGB=s end })
ColorTab:CreateSlider({ Name="NPC RGB Speed", Range={0.1,5}, Increment=0.1, CurrentValue=1, Flag="NPC_RGB_Speed",
    Callback=function(v) ESP_CONFIG.NPCRGBSpeed=v end })
ColorTab:CreateSection("Warn Color")
ColorTab:CreateColorPicker({ Name="Close Enemy Color", Color=ESP_CONFIG.WarnColor, Flag="Warn_Color",
    Callback=function(c) ESP_CONFIG.WarnColor=c end })

-- ── TAB: LOOT ESP ────────────────────────────────────────
local TabLoot   = Window:CreateTab("Loot",    4483362458)
local TabFilter = Window:CreateTab("Loot Filters", 4483362458)
local TabVisual = Window:CreateTab("Loot Visuals", 4483362458)
local TabColors = Window:CreateTab("Loot Colors",  4483362458)

TabLoot:CreateSection("General")
TabLoot:CreateToggle({ Name="Enable Loot ESP", CurrentValue=LOOT_CFG.LootEnabled, Flag="Loot_Enabled",
    Callback=function(s) LOOT_CFG.LootEnabled=s end })
TabLoot:CreateSection("Scan Range")
TabLoot:CreateSlider({ Name="Max Distance", Range={50,1000}, Increment=25, Suffix="m", CurrentValue=300, Flag="Loot_MaxDist",
    Callback=function(v) LOOT_CFG.LootMaxDist=v end })
TabLoot:CreateSlider({ Name="Max Visible", Range={5,200}, Increment=5, CurrentValue=60, Flag="Loot_MaxVisible",
    Callback=function(v) LOOT_CFG.MaxLootVisible=v end })
TabLoot:CreateSection("Price Filter (Drops)")
TabLoot:CreateSlider({ Name="Min Item Price", Range={0,10000}, Increment=100, CurrentValue=0, Flag="Loot_MinValue",
    Callback=function(v) LOOT_CFG.MinValue=v end })

TabFilter:CreateSection("Types")
TabFilter:CreateToggle({ Name="Containers", CurrentValue=true, Flag="Show_Containers", Callback=function(s) LOOT_CFG.ShowContainers=s end })
TabFilter:CreateToggle({ Name="Corpses (Red)", CurrentValue=true, Flag="Show_Corpses", Callback=function(s) LOOT_CFG.ShowCorpses=s end })
TabFilter:CreateToggle({ Name="Drops", CurrentValue=true, Flag="Show_Drops", Callback=function(s) LOOT_CFG.ShowDrops=s end })
TabFilter:CreateToggle({ Name="Exits (Green)", CurrentValue=true, Flag="Show_Exits", Callback=function(s) LOOT_CFG.ShowExits=s end })
TabFilter:CreateToggle({ Name="Quests (Purple)", CurrentValue=true, Flag="Show_Quests", Callback=function(s) LOOT_CFG.ShowQuests=s end })
TabFilter:CreateSection("Container Categories")
TabFilter:CreateToggle({ Name="Military — Yellow", CurrentValue=true, Flag="Show_Military", Callback=function(s) LOOT_CFG.ShowMilitary=s end })
TabFilter:CreateToggle({ Name="Medical — Green", CurrentValue=true, Flag="Show_Medical", Callback=function(s) LOOT_CFG.ShowMedical=s end })
TabFilter:CreateToggle({ Name="Hidden/Rich — Red", CurrentValue=true, Flag="Show_Hidden", Callback=function(s) LOOT_CFG.ShowHidden=s end })
TabFilter:CreateSection("Behavior")
TabFilter:CreateToggle({ Name="Remove When Opened", CurrentValue=true, Flag="Remove_Opened", Callback=function(s) LOOT_CFG.RemoveWhenOpened=s end })
TabFilter:CreateToggle({ Name="Draw Lines (Drops)", CurrentValue=false, Flag="Show_Lines", Callback=function(s) LOOT_CFG.ShowLootLines=s end })

TabVisual:CreateSection("Circle Size")
TabVisual:CreateSlider({ Name="Dot Radius", Range={2,16}, Increment=1, CurrentValue=5, Flag="Dot_Radius", Callback=function(v) LOOT_CFG.LootDotRadius=v end })
TabVisual:CreateSlider({ Name="Text Near Size", Range={7,22}, Increment=1, CurrentValue=13, Flag="Text_Near", Callback=function(v) LOOT_CFG.LootTextNear=v end })
TabVisual:CreateSlider({ Name="Text Far Size", Range={5,18}, Increment=1, CurrentValue=9, Flag="Text_Far", Callback=function(v) LOOT_CFG.LootTextFar=v end })
TabVisual:CreateSection("Distance & Fade")
TabVisual:CreateSlider({ Name="Text Max Dist", Range={20,1000}, Increment=10, CurrentValue=300, Flag="Text_MaxDist", Callback=function(v) LOOT_CFG.TextMaxDist=v end })
TabVisual:CreateSlider({ Name="Fade Start %", Range={0,90}, Increment=5, CurrentValue=70, Flag="Fade_Start", Callback=function(v) LOOT_CFG.LootFadeStart=v/100 end })
TabVisual:CreateSection("Off-Screen Arrows")
TabVisual:CreateToggle({ Name="Show Arrows (Exits/Quests/Hidden)", CurrentValue=true, Flag="Show_Arrows",
    Callback=function(s) LOOT_CFG.ShowArrows=s end })
TabVisual:CreateToggle({ Name="Arrows Only for Important", CurrentValue=true, Flag="Arrow_Important",
    Callback=function(s) LOOT_CFG.ArrowOnlyImportant=s end })

TabColors:CreateSection("Military (Yellow)")
TabColors:CreateColorPicker({ Name="Military", Color=LOOT_CFG.ColMilitary, Flag="Col_Military",
    Callback=function(c) LOOT_CFG.ColMilitary=c end })
TabColors:CreateSection("Medical / Food (Green)")
TabColors:CreateColorPicker({ Name="Medical", Color=LOOT_CFG.ColMedical, Flag="Col_Medical",
    Callback=function(c) LOOT_CFG.ColMedical=c end })
TabColors:CreateSection("Hidden / Corpses / Rich (Red)")
TabColors:CreateColorPicker({ Name="Hidden", Color=LOOT_CFG.ColHidden, Flag="Col_Hidden",
    Callback=function(c) LOOT_CFG.ColHidden=c end })
TabColors:CreateSection("Exits")
TabColors:CreateColorPicker({ Name="Exit", Color=LOOT_CFG.ColExit, Flag="Col_Exit",
    Callback=function(c) LOOT_CFG.ColExit=c end })
TabColors:CreateSection("Quests")
TabColors:CreateColorPicker({ Name="Quest", Color=LOOT_CFG.ColQuest, Flag="Col_Quest",
    Callback=function(c) LOOT_CFG.ColQuest=c end })

-- ═══════════════════════════════════════════════════════════
-- LOOT RENDER LOOP
-- ═══════════════════════════════════════════════════════════
local lastLoot = 0
local LOOT_INT = 0.45

RunService.RenderStepped:Connect(function()
    if not D then return end
    refreshLootCam()
    if not LootCam then return end
    local now = tick()
    if now - lastLoot >= LOOT_INT then
        lastLoot = now
        lootSafeCall(updateLootCache)
    end
    lootSafeCall(drawLootLayer)
end)

-- ═══════════════════════════════════════════════════════════
-- NOTIFY
-- ═══════════════════════════════════════════════════════════
Rayfield:Notify({
    Title   = "Unified Bench Build",
    Content = "Time · Weather · Crosshair · ESP · Loot — loaded.",
    Duration = 4.5,
})
