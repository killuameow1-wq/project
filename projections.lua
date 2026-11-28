-- ╔══════════════════════════════════════════════════════════════════╗
-- ║        OLLIE HUB v26.0 · Project Delta (Android)                ║
-- ║        Full Merge: ESP + Loot + Radar + Aimbot + Visuals        ║
-- ╚══════════════════════════════════════════════════════════════════╝

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players    = game:GetService("Players")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")
local RS         = game:GetService("ReplicatedStorage")
local LP         = Players.LocalPlayer

local D = Drawing
if not D then warn("[OLLIE] Drawing API недоступен"); return end

local FONT = Drawing.Fonts and (Drawing.Fonts.Plex or Drawing.Fonts.Monospace or Drawing.Fonts.UI) or 2
local CIRCLE_OK = pcall(function() local c = D.new("Circle"); c.Filled = true; c:Destroy() end)

-- ══════════════════════════════════════════════════════════
-- GLOBAL CONFIG
-- ══════════════════════════════════════════════════════════
local CFG = {
    -- ESP
    ESP_Enabled = false,
    ShowPlayers = true,
    ShowNPCs = true,
    ShowBox = true,
    ShowLine = true,
    ShowName = true,
    ShowDistance = true,
    ShowHealth = true,
    MaxDistance = 5000,
    BoxScaling = true,
    BaseBoxWidth = 40,
    BaseBoxHeight = 70,
    NameBackground = true,
    NameBgColor = Color3.fromRGB(0, 0, 0),
    NameBgTransparency = 0.5,
    NameBgPadding = 3,
    PlayerColor = Color3.fromRGB(0, 255, 127),
    PlayerRGB = false,
    PlayerRGBSpeed = 1,
    NPCColor = Color3.fromRGB(255, 165, 0),
    NPCRGB = false,
    NPCRGBSpeed = 1,

    -- Loot
    LootMaxDist = 300,
    MaxLootVisible = 40,
    LootFadeStart = 0.50,
    LootTextNear = 13,
    LootTextFar = 9,
    LootDotRadius = 5,
    MinValue = 0,
    ShowContainers = true,
    ShowCorpses = true,
    ShowDrops = true,
    ShowExits = true,
    ShowQuests = true,
    ShowMilitary = true,
    ShowMedical = true,
    ShowHidden = true,
    ShowOther = true,
    RemoveWhenOpened = true,
    ShowLootLines = false,
    ColCorpse = Color3.fromRGB(255, 70, 70),
    ColDrop = Color3.fromRGB(80, 220, 255),
    ColExit = Color3.fromRGB(60, 255, 120),
    ColQuest = Color3.fromRGB(190, 100, 255),

    -- Radar
    RadarOn = true,
    RadarSize = 160,
    RadarRange = 350,
    RadarPos = "TopRight",
    ColRadar = Color3.fromRGB(0, 220, 170),

    -- Aimbot
    AimOn = false,
    AimFOV = 120,
    AimSpeed = 0.14,
    AimSmoothing = 6,
    AimPlayers = true,
    AimNPCs = false,
    AimPart = "Head",
    AimPrediction = true,
    AimPredictMult = 0.08,
    AimLockDuration = 0.5,
    ShowFOVCircle = true,
    ColFOV = Color3.fromRGB(255, 255, 255),

    -- Hitmarker
    ShowHitmarker = true,
    HitmarkerSize = 10,
    HitmarkerTime = 0.25,
    ShowHitsound = true,
    HitsoundVol = 0.6,
    ColHitmarker = Color3.fromRGB(255, 60, 60),

    -- Visuals
    NoGrass = false,
    NightMode = false,
    Fullbright = false,
    NoFog = false,
}

-- ══════════════════════════════════════════════════════════
-- NPC DATABASE
-- ══════════════════════════════════════════════════════════
local FRIENDLY_NPC = {
    ["Anna"] = true, ["Robert"] = true, ["Designer"] = true, ["George"] = true,
    ["Tarmo"] = true, ["Seryozha"] = true, ["Sophia"] = true, ["Nurse"] = true,
    ["Blaze"] = true, ["Mihkel"] = true, ["Jake"] = true, ["Broker"] = true,
    ["Boss"] = true, ["UNO Peacekeeper"] = true, ["UNO Peacekeepers"] = true,
    ["Peacekeeper"] = true, ["Peacekeepers"] = true,
}
local HOSTILE_NPC = {
    ["Whisper"] = true, ["Dozer"] = true, ["Anton"] = true, ["Death"] = true,
    ["DEATH"] = true, ["MI-24V"] = true, ["Scav King"] = true, ["BTR-80"] = true,
    ["Griff"] = true, ["Highway Rat"] = true, ["Highway Bandit"] = true,
    ["Wasteland Rat"] = true, ["Wasteland Bandit"] = true, ["Sniper Bandit"] = true,
    ["Marksman Bandit"] = true, ["Anton Guard"] = true,
    ["Occupant Survey Team Member"] = true, ["Occupant Survey Team"] = true,
    ["Occupant Soldier"] = true, ["Occupant Sniper"] = true,
    ["UNO Soldier"] = true, ["Scav"] = true, ["Scavs"] = true,
}

-- ══════════════════════════════════════════════════════════
-- UTILS
-- ══════════════════════════════════════════════════════════
local function safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then warn("[OLLIE] " .. tostring(err)) end
    return ok
end

local Cam
local function refreshCam() Cam = Workspace.CurrentCamera end

local function w2s(world)
    if not Cam then return Vector2.new(), false end
    local sp = Cam:WorldToViewportPoint(world)
    if sp.Z <= 0 then return Vector2.new(sp.X, sp.Y), false end
    return Vector2.new(sp.X, sp.Y), true
end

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
    if #s > 20 and s:match("^%d+$") then s = fallback or "Unknown" end
    return s
end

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

-- ══════════════════════════════════════════════════════════
-- AI ZONES & NPC CHECK
-- ══════════════════════════════════════════════════════════
local AIZonesCache = {}
local function refreshAIZones()
    AIZonesCache = {}
    local az = Workspace:FindFirstChild("AiZones")
    if az then
        for _, zone in ipairs(az:GetChildren()) do
            if zone:IsA("Folder") or zone:IsA("Model") then
                AIZonesCache[zone] = true
                for _, sub in ipairs(zone:GetChildren()) do
                    if sub:IsA("Folder") or sub:IsA("Model") then
                        AIZonesCache[sub] = true
                    end
                end
            end
        end
    end
end

local function isNPC(character)
    if not character or not character:FindFirstChildOfClass("Humanoid") then return false end
    if Players:GetPlayerFromCharacter(character) then return false end
    local name = character.Name
    for f in pairs(FRIENDLY_NPC) do if name:find(f) then return false end end
    for h in pairs(HOSTILE_NPC) do if name:find(h) then return true end end
    if next(AIZonesCache) ~= nil then
        for zone in pairs(AIZonesCache) do
            if typeof(zone) == "Instance" and character:IsDescendantOf(zone) then return true end
        end
    end
    return true
end

-- ══════════════════════════════════════════════════════════
-- ESP SYSTEM
-- ══════════════════════════════════════════════════════════
local Drawings = {}
local playerHue, npcHue = 0, 0

local function createESPFor(character, isPlayer)
    if not character or not character:FindFirstChild("HumanoidRootPart") then return end
    if isPlayer and Players:GetPlayerFromCharacter(character) == LP then return end
    if Drawings[character] then return end

    local base = isPlayer and CFG.PlayerColor or CFG.NPCColor
    local box = D.new("Square"); box.Thickness=1; box.Filled=false; box.Color=base; box.Visible=false
    local line = D.new("Line"); line.Thickness=1; line.Color=base; line.Visible=false
    local nameBg = D.new("Square"); nameBg.Thickness=0; nameBg.Filled=true; nameBg.Color=CFG.NameBgColor; nameBg.Transparency=CFG.NameBgTransparency; nameBg.Visible=false
    local nameText = D.new("Text"); nameText.Size=14; nameText.Center=true; nameText.Outline=true; nameText.Color=base; nameText.Visible=false; nameText.Font=FONT
    local distText = D.new("Text"); distText.Size=12; distText.Center=true; distText.Outline=true; distText.Color=base; distText.Visible=false; distText.Font=FONT
    local healthBar = D.new("Square"); healthBar.Thickness=1; healthBar.Filled=true; healthBar.Color=Color3.fromRGB(0,255,0); healthBar.Visible=false

    Drawings[character] = {
        Box=box, Line=line, NameBg=nameBg, Name=nameText,
        Distance=distText, Health=healthBar, IsPlayer=isPlayer
    }
end

local function removeESPFor(character)
    local d = Drawings[character]
    if not d then return end
    for _,o in pairs(d) do
        if typeof(o)=="userdata" or typeof(o)=="table" then pcall(function() o:Remove() end) end
    end
    Drawings[character] = nil
end

local function clearAllESP()
    for c in pairs(Drawings) do removeESPFor(c) end
end

local function updateESP()
    if not CFG.ESP_Enabled then return end
    local myChar = LP.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end

    if CFG.PlayerRGB then playerHue = (playerHue + CFG.PlayerRGBSpeed * 0.01) % 1 end
    if CFG.NPCRGB then npcHue = (npcHue + CFG.NPCRGBSpeed * 0.01) % 1 end
    local pColor = CFG.PlayerRGB and Color3.fromHSV(playerHue,1,1) or CFG.PlayerColor
    local nColor = CFG.NPCRGB and Color3.fromHSV(npcHue,1,1) or CFG.NPCColor

    if not Cam then return end

    for char, data in pairs(Drawings) do
        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then
            data.Box.Visible=false; data.Line.Visible=false; data.NameBg.Visible=false
            data.Name.Visible=false; data.Distance.Visible=false; data.Health.Visible=false
            continue
        end
        local d = distM(root.Position)
        if d > CFG.MaxDistance then
            data.Box.Visible=false; data.Line.Visible=false; data.NameBg.Visible=false
            data.Name.Visible=false; data.Distance.Visible=false; data.Health.Visible=false
            continue
        end
        local sp, on = w2s(root.Position)
        if not on or not sp then
            data.Box.Visible=false; data.Line.Visible=false; data.NameBg.Visible=false
            data.Name.Visible=false; data.Distance.Visible=false; data.Health.Visible=false
            continue
        end

        local h = CFG.BaseBoxHeight
        local w = CFG.BaseBoxWidth
        if CFG.BoxScaling then
            -- Калибровка: уменьшен множитель и добавлены жесткие лимиты
            local scale = 1 / (sp.Z * math.tan(math.rad(Cam.FieldOfView * 0.5)) * 2) * 50
            h = math.clamp(math.floor(CFG.BaseBoxHeight * scale), 15, 150)
            w = math.clamp(math.floor(CFG.BaseBoxWidth * scale), 10, 90)
        end
        local topY = sp.Y - h * 0.5
        local cx = sp.X
        local color = data.IsPlayer and pColor or nColor

        -- Box
        data.Box.Visible = CFG.ShowBox
        if data.Box.Visible then
            data.Box.Size = Vector2.new(w, h)
            data.Box.Position = Vector2.new(cx - w / 2, topY)
            data.Box.Color = color
        end

        -- Line
        data.Line.Visible = CFG.ShowLine
        if data.Line.Visible then
            data.Line.From = Vector2.new(Cam.ViewportSize.X / 2, Cam.ViewportSize.Y)
            data.Line.To = Vector2.new(cx, topY + h)
            data.Line.Color = color
        end

        -- Name & Background (Центрирование)
        local plr = Players:GetPlayerFromCharacter(char)
        local displayName = plr and plr.DisplayName or (isNPC(char) and char.Name or "Unknown")
        
        data.Name.Text = displayName
        data.Name.Position = Vector2.new(cx, topY - 15)
        data.Name.Color = color
        
        local tb = data.Name.TextBounds
        local bgW = tb.X + CFG.NameBgPadding * 2
        local bgH = tb.Y + CFG.NameBgPadding * 2
        
        data.NameBg.Visible = CFG.ShowName and CFG.NameBackground
        if data.NameBg.Visible then
            data.NameBg.Size = Vector2.new(bgW, bgH)
            -- Позиция: cx - половина ширины, Y - половина высоты относительно точки
            data.NameBg.Position = Vector2.new(cx - (bgW / 2), (topY - 15) - (bgH / 2))
            data.NameBg.Color = CFG.NameBgColor
            data.NameBg.Transparency = CFG.NameBgTransparency
        end
        data.Name.Visible = CFG.ShowName

        -- Distance
        data.Distance.Visible = CFG.ShowDistance
        if data.Distance.Visible then
            data.Distance.Text = string.format("[%d studs]", math.floor(d))
            data.Distance.Position = Vector2.new(cx, topY + h + 4)
            data.Distance.Color = color
        end

        -- Health
        data.Health.Visible = CFG.ShowHealth
        if data.Health.Visible then
            local ratio = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or 0
            data.Health.Size = Vector2.new(3, h * ratio)
            data.Health.Position = Vector2.new(cx - w / 2 - 5, topY + h * (1 - ratio))
            data.Health.Color = getHealthColor(ratio)
        end
    end
end

local function refreshTargets()
    refreshAIZones()
    if CFG.ShowPlayers then
        for _,p in pairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then safe(createESPFor, p.Character, true) end
        end
    else
        for c,d in pairs(Drawings) do if d.IsPlayer then removeESPFor(c) end end
    end
    if CFG.ShowNPCs then
        for _,obj in pairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
                safe(createESPFor, obj, false)
            end
        end
    else
        for c,d in pairs(Drawings) do if not d.IsPlayer then removeESPFor(c) end end
    end
end

-- ══════════════════════════════════════════════════════════
-- LOOT SYSTEM
-- ══════════════════════════════════════════════════════════
local MILITARY_KEYS = {"Military","Weapon","Ammo","Gun","Rifle","Pistol","Army","Soldier","Tactical","Crate","ABPOPA","Grenade","Satchel","Toolbox","KGB","Modification","Bench","Station","Shipping","Safe","Filing","Cabinet","Locker","Arsenal","Armory","Box"}
local MEDICAL_KEYS = {"Med","Food","Water","Eat","Heal","Health","Pharmacy","Aid","Drink","Kitchen","Grocery","Fridge","Bag","Sports","Medkit","Drug","Consumable"}

local function containerCategory(name)
    if not name then return "other" end
    local lo = name:lower()
    if lo:find("hidden") or lo:find("cache") then return "hidden" end
    for _,k in ipairs(MEDICAL_KEYS) do if lo:find(k:lower()) then return "medical" end end
    for _,k in ipairs(MILITARY_KEYS) do if lo:find(k:lower()) then return "military" end end
    return "other"
end

local CAT_COLOR = { military = Color3.fromRGB(255,220,40), medical = Color3.fromRGB(60,220,80), hidden = Color3.fromRGB(255,50,50), other = Color3.fromRGB(160,160,160) }

local LootCache = {}
local LootDraw = {}
local WatchedContainers = {}
local AttrConns = {}
local PromptConns = {}
local lastWatchClean = 0
local WATCH_CLEAN_INT = 10
local OpenedContainers = setmetatable({}, {__mode="k"})
local PlayerOpened = setmetatable({}, {__mode="k"})

local function killLootDraw(obj)
    local d = LootDraw[obj]
    if not d then return end
    if d.circle then pcall(function() d.circle.obj:Destroy() end) end
    if d.lbl then pcall(function() d.lbl.obj:Destroy() end) end
    if d.line then pcall(function() d.line.obj:Destroy() end) end
    LootDraw[obj] = nil
end

local function killLootDrawDead()
    for obj in pairs(LootDraw) do
        if not LootCache[obj] then killLootDraw(obj) end
    end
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
            table.insert(PromptConns[c], prompt.PromptTriggered:Connect(function() PlayerOpened[c]=true; purgeContainer(c,true) end))
            table.insert(PromptConns[c], prompt.PromptButtonHoldBegan:Connect(function() PlayerOpened[c]=true; purgeContainer(c,true) end))
        end)
        connected = true
    end
    local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function()
            if not PromptConns[c] then PromptConns[c] = {} end
            table.insert(PromptConns[c], cd.MouseClick:Connect(function() PlayerOpened[c]=true; purgeContainer(c,true) end))
        end)
        connected = true
    end
    return connected
end

local function hookContainerAttrs(c)
    if WatchedContainers[c] then return end
    WatchedContainers[c] = true
    local hookedAt = tick()
    pcall(function() table.insert(AttrConns, c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function() if c:GetAttribute("CanSpawnLoot")==false then purgeContainer(c,true) end end)) end)
    pcall(function() table.insert(AttrConns, c:GetAttributeChangedSignal("IsOpened"):Connect(function() if c:GetAttribute("IsOpened")==true then purgeContainer(c,true) end end)) end)
    local inv = c:FindFirstChild("Inventory")
    if inv then
        local function onInvChanged() if tick() - hookedAt < 2 then return end; purgeContainer(c,true) end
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
    for c in pairs(WatchedContainers) do
        if not c or not c.Parent then
            WatchedContainers[c]=nil; OpenedContainers[c]=nil; PlayerOpened[c]=nil; LootCache[c]=nil; killLootDraw(c)
            if PromptConns[c] then for _,conn in ipairs(PromptConns[c]) do pcall(function() conn:Disconnect() end) end; PromptConns[c]=nil end
        end
    end
end

local CONTAINER_SCAN_ROOTS = {"Containers","Map","World","Level","Props","Loot","Objects","Interactables"}
local function isLootContainer(obj)
    if not obj:IsA("Model") and not obj:IsA("BasePart") then return false end
    if obj:GetAttribute("CanSpawnLoot") ~= nil then return true end
    local lo = obj.Name:lower()
    local KNOWN = {"military box","military crate","med bag","medical bag","satchel bag","kgb satchel","sports bag","shipping crate","abpopa box","abpopa crate","grenade crate","filing cabinet","cash register","fridge","safe","toolbox","modification station","modification bench","hidden cache"}
    for _,k in ipairs(KNOWN) do if lo:find(k,1,true) then return true end end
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
        if CFG.RemoveWhenOpened and (c:GetAttribute("CanSpawnLoot")==false or c:GetAttribute("IsOpened")==true) then
            OpenedContainers[c]=true; killLootDraw(c); continue
        end
        local pos = getPos(c); if not pos then continue end
        local d = distM(pos); if d > maxD then continue end
        local cname = cleanName(c:GetAttribute("DisplayName"), c.Name)
        local cat = containerCategory(cname)
        if cat=="military" and not CFG.ShowMilitary then continue end
        if cat=="medical" and not CFG.ShowMedical then continue end
        if cat=="hidden" and not CFG.ShowHidden then continue end
        if cat=="other" and not CFG.ShowOther then continue end
        newCache[c] = {pos=pos, col=CAT_COLOR[cat], ltype="container", cat=cat, dist=d, distStr=d.."st"}
    end
end

local function updateLootCache()
    local newCache = {}
    local maxD = CFG.LootMaxDist
    if CFG.ShowContainers then
        for _,rootName in ipairs(CONTAINER_SCAN_ROOTS) do scanContainerFolder(Workspace:FindFirstChild(rootName), newCache, maxD) end
    end
    local droots = Workspace:FindFirstChild("DroppedItems")
    if droots then
        for _,dr in ipairs(droots:GetChildren()) do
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
                if CFG.RemoveWhenOpened and dr:GetAttribute("CanSpawnLoot")==false then OpenedContainers[dr]=true; killLootDraw(dr); continue end
                newCache[dr] = {pos=pos, col=CFG.ColCorpse, ltype="corpse", dist=dm, distStr=dm.."st", label=name.." "..cnt.."шт"}
            else
                if not CFG.ShowDrops then continue end
                local v = 0
                local list = RS:FindFirstChild("ItemsList")
                if list then
                    local item = list:FindFirstChild(name)
                    if item and item:FindFirstChild("ItemProperties") then v = item.ItemProperties:GetAttribute("Price") or 0 end
                end
                if CFG.MinValue > 0 and v < CFG.MinValue then continue end
                newCache[dr] = {pos=pos, col=CFG.ColDrop, ltype="drop", dist=dm, distStr=dm.."st", label=name}
            end
        end
    end
    local no = Workspace:FindFirstChild("NoCollision")
    local ex = no and no:FindFirstChild("ExitLocations")
    if ex and CFG.ShowExits then
        for _,e in ipairs(ex:GetChildren()) do
            local pos = getPos(e); if not pos then continue end
            local dm = distM(pos); if dm > maxD then continue end
            newCache[e] = {pos=pos, col=CFG.ColExit, ltype="exit", dist=dm, distStr=dm.."st", label="EXIT"}
        end
    end
    local qroot = Workspace:FindFirstChild("QuestItems")
    if qroot and CFG.ShowQuests then
        for _,q in ipairs(qroot:GetChildren()) do
            if q:GetAttribute("Hidden") == true then continue end
            local pos = getPos(q); if not pos then continue end
            local dm = distM(pos); if dm > maxD then continue end
            local qname = cleanName(q:GetAttribute("DisplayName"), q.Name)
            newCache[q] = {pos=pos, col=CFG.ColQuest, ltype="quest", dist=dm, distStr=dm.."st", label=qname}
        end
    end
    LootCache = newCache
    cleanWatchedContainers()
end

local _sortBuf, _sortN = {}, 0
local function lootAlpha(dist, maxDist)
    local t = math.clamp(dist / math.max(maxDist, 1), 0, 1)
    local fs = math.clamp(CFG.LootFadeStart, 0, 0.99)
    local denom = math.max(1 - fs, 0.01)
    local fadeT = math.clamp((t - fs) / denom, 0, 1)
    local alpha = 1 - fadeT * fadeT
    local sz = math.floor(CFG.LootTextNear + (CFG.LootTextFar - CFG.LootTextNear) * t + 0.5)
    return alpha, sz
end

local function drawLootLayer()
    if not Cam then return end
    killLootDrawDead()
    _sortN = 0
    for obj, data in pairs(LootCache) do _sortN = _sortN + 1; _sortBuf[_sortN] = {obj=obj, data=data} end
    for i = _sortN + 1, #_sortBuf do _sortBuf[i] = nil end
    if _sortN > 1 then
        local sl = table.move(_sortBuf, 1, _sortN, 1, {})
        table.sort(sl, function(a,b) return (a.data.dist or 0) > (b.data.dist or 0) end)
        table.move(sl, 1, _sortN, 1, _sortBuf)
    end
    local maxV = CFG.MaxLootVisible
    local startIdx = _sortN > maxV and (_sortN - maxV + 1) or 1
    local maxD = CFG.LootMaxDist
    for idx = 1, _sortN do
        local entry = _sortBuf[idx]; if not entry then continue end
        local obj, data = entry.obj, entry.data
        if idx < startIdx then
            local dd = LootDraw[obj]; if dd then dd.circle.obj.Visible=false; dd.lbl.obj.Visible=false; if dd.line then dd.line.obj.Visible=false end end
            continue
        end
        local sp, on = w2s(data.pos + Vector3.new(0, 1.4, 0))
        if not on then
            local dd = LootDraw[obj]; if dd then dd.circle.obj.Visible=false; dd.lbl.obj.Visible=false; if dd.line then dd.line.obj.Visible=false end end
            continue
        end
        local dist = data.dist or 0
        local alpha, textSz = lootAlpha(dist, maxD)
        local col = data.col
        local isContainer = data.ltype == "container"
        
        if not LootDraw[obj] then
            local cobj = CIRCLE_OK and D.new("Circle") or D.new("Square")
            if CIRCLE_OK then cobj.NumSides=16 else cobj.Size=Vector2.new(CFG.LootDotRadius*2,CFG.LootDotRadius*2) end
            cobj.Filled=true; cobj.Color=col; cobj.Visible=true
            local lobj = D.new("Text"); lobj.Text=""; lobj.Center=true; lobj.Outline=true; lobj.OutlineColor=Color3.new(0,0,0); lobj.Font=FONT; lobj.Color=col; lobj.Visible=true
            LootDraw[obj] = {circle={obj=cobj, isSq=not CIRCLE_OK}, lbl={obj=lobj}, line=nil}
        end
        local dd = LootDraw[obj]
        local rad = isContainer and (CFG.LootDotRadius + 1) or CFG.LootDotRadius
        
        dd.circle.obj.Color = col; dd.circle.obj.Transparency = 1 - (alpha * 0.9); dd.circle.obj.Visible = true
        if CIRCLE_OK then dd.circle.obj.Position = sp; dd.circle.obj.Radius = rad
        else dd.circle.obj.Position = Vector2.new(sp.X - rad, sp.Y - rad) end
        
        local distLabel = data.distStr or (dist.."m")
        dd.lbl.obj.Text = distLabel; dd.lbl.obj.Color = col; dd.lbl.obj.Position = Vector2.new(sp.X, sp.Y + rad + 3); dd.lbl.obj.Size = textSz; dd.lbl.obj.Transparency = 1 - alpha; dd.lbl.obj.Visible = true
        
        if CFG.ShowLootLines and not isContainer then
            if not dd.line then
                local lobj = D.new("Line"); lobj.Thickness=1; lobj.Visible=true
                dd.line = {obj=lobj}
            end
            local vp = Cam.ViewportSize
            dd.line.obj.From = Vector2.new(vp.X * 0.5, vp.Y - 4); dd.line.obj.To = sp; dd.line.obj.Color = col; dd.line.obj.Transparency = math.clamp(0.25 + (1 - alpha) * 0.35, 0.25, 0.6); dd.line.obj.Visible = true
        elseif dd.line then dd.line.obj.Visible = false end
    end
end

-- ══════════════════════════════════════════════════════════
-- RADAR
-- ══════════════════════════════════════════════════════════
local RadObjs = {}; local Blips = {}; local BlipN = 0
local function getBlip()
    for i=1,BlipN do if not Blips[i].used then Blips[i].used=true; return Blips[i].obj end end
    local dot
    if CIRCLE_OK then dot=D.new("Circle"); dot.Filled=true; dot.NumSides=8
    else dot=D.new("Square"); dot.Filled=true end
    dot.Transparency=0.75; dot.Visible=false
    BlipN=BlipN+1; Blips[BlipN]={obj=dot,used=true}; return dot
end

local function resetBlips()
    for i=1,BlipN do Blips[i].obj.Visible=false; Blips[i].used=false end
end

local function ensureRadarObjs(center, r)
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
    RadObjs.north.Position=Vector2.new(center.X, center.Y-r+11)
end

local function destroyRadarObjs()
    for k,v in pairs(RadObjs) do if v and v.Destroy then pcall(function() v:Destroy() end) end; RadObjs[k]=nil end
end

local function drawRadar()
    if not CFG.RadarOn then destroyRadarObjs(); resetBlips(); return end
    if not Cam then return end
    local vp=Cam.ViewportSize; local r=CFG.RadarSize*0.5
    local cx,cy
    if CFG.RadarPos=="TopLeft" then cx,cy=r+14,r+14
    elseif CFG.RadarPos=="BottomRight" then cx,cy=vp.X-r-14,vp.Y-r-14
    else cx,cy=vp.X-r-14,r+14 end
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
    if CFG.ShowContainers then for _,data in pairs(LootCache) do if data.ltype=="container" then plot(data.pos,data.col,4,true) end end end
    if CFG.ShowExits then for _,data in pairs(LootCache) do if data.ltype=="exit" then plot(data.pos,CFG.ColExit,5,false) end end end
    -- ESP цели на радаре
    if CFG.ESP_Enabled then
        for char, data in pairs(Drawings) do
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then
                plot(root.Position, data.IsPlayer and Color3.fromRGB(255,60,60) or Color3.fromRGB(255,165,0), 3, true)
            end
        end
    end
end

-- ══════════════════════════════════════════════════════════
-- HITMARKER
-- ══════════════════════════════════════════════════════════
local HM_LINES={}; local HM_POOL={}
local function getHMLines()
    local n = #HM_POOL
    if n > 0 then local sl = HM_POOL[n]; HM_POOL[n] = nil; return sl end
    local lines={}
    for i=1,4 do local l=D.new("Line"); l.Color=CFG.ColHitmarker; l.Thickness=2; l.Visible=false; lines[i]=l end
    return lines
end

local function spawnHitmarker()
    if not Cam then return end
    local vp=Cam.ViewportSize; local cx=vp.X*0.5; local cy=vp.Y*0.5; local s=CFG.HitmarkerSize
    local lines=getHMLines(); local gap=3
    local offsets={{Vector2.new(cx,cy-gap),Vector2.new(cx,cy-s)},{Vector2.new(cx,cy+gap),Vector2.new(cx,cy+s)},{Vector2.new(cx-gap,cy),Vector2.new(cx-s,cy)},{Vector2.new(cx+gap,cy),Vector2.new(cx+s,cy)}}
    for i,l in ipairs(lines) do l.Color=CFG.ColHitmarker; l.From=offsets[i][1]; l.To=offsets[i][2]; l.Transparency=0; l.Visible=true end
    HM_LINES[#HM_LINES+1]={lines=lines,expireAt=tick()+CFG.HitmarkerTime}
end

local function updateHitmarkers()
    local now=tick(); local i=1
    while i<=#HM_LINES do
        local entry=HM_LINES[i]; local rem=entry.expireAt-now
        if rem<=0 then
            for _,l in ipairs(entry.lines) do l.Visible=false end
            HM_POOL[#HM_POOL+1]=entry.lines
            local last=#HM_LINES; HM_LINES[i]=HM_LINES[last]; HM_LINES[last]=nil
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
    pcall(function() local s=Instance.new("Sound"); s.SoundId="rbxassetid://264486467"; s.Volume=CFG.HitsoundVol; s.RollOffMaxDistance=0; s.Parent=LP.PlayerGui; HitSound=s end)
end
local function playHitsound()
    if not CFG.ShowHitsound then return end
    ensureHitsound()
    if HitSound then HitSound.Volume=CFG.HitsoundVol; pcall(function() HitSound:Play() end) end
end
local hitConn=nil
local function connectHitEvent()
    if hitConn then return end
    local remotes=RS:FindFirstChild("Events") or RS:FindFirstChild("Remotes") or RS
    for _,name in ipairs({"HitEvent","DamageEvent","Hit","OnHit","HitConfirm"}) do
        local ev=remotes:FindFirstChild(name)
        if ev and ev:IsA("RemoteEvent") then
            hitConn=ev.OnClientEvent:Connect(function() if CFG.ShowHitmarker then spawnHitmarker() end; playHitsound() end)
            return true
        end
    end
    return false
end

-- ══════════════════════════════════════════════════════════
-- VISUALS
-- ══════════════════════════════════════════════════════════
local origL={Brightness=Lighting.Brightness, FogEnd=Lighting.FogEnd, FogStart=Lighting.FogStart, ClockTime=Lighting.ClockTime, Ambient=Lighting.Ambient}
local function applyLighting()
    if CFG.Fullbright then Lighting.Brightness=3; Lighting.ClockTime=12; Lighting.Ambient=Color3.fromRGB(180,180,180)
    elseif CFG.NightMode then Lighting.Brightness=0; Lighting.ClockTime=0; Lighting.Ambient=Color3.fromRGB(15,15,30)
    else Lighting.Brightness=origL.Brightness; Lighting.ClockTime=origL.ClockTime; Lighting.Ambient=origL.Ambient end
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
-- AIMBOT
-- ══════════════════════════════════════════════════════════
local aimTarget=nil; local aimLockUntil=0; local fovObj=nil; local prevTargetHP=nil
local function updateFOV()
    if not (CFG.ShowFOVCircle and CFG.AimOn) then if fovObj then fovObj:Destroy(); fovObj=nil end; return end
    if not Cam then return end
    if not fovObj then fovObj=D.new("Circle"); fovObj.Filled=false; fovObj.NumSides=64; fovObj.Color=CFG.ColFOV; fovObj.Thickness=1; fovObj.Transparency=0.6; fovObj.Visible=true end
    local vp=Cam.ViewportSize
    fovObj.Position=Vector2.new(vp.X*.5,vp.Y*.5); fovObj.Radius=CFG.AimFOV
end

local function getAimPart(char) return char:FindFirstChild(CFG.AimPart) or char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart") end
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
        for char,_ in pairs(Drawings) do
            if not Drawings[char].IsPlayer then
                check(char, char:FindFirstChildOfClass("Humanoid"))
            end
        end
    end
    return best
end

local function smoothStep(t) t=math.clamp(t,0,1); return t*t*(3-2*t) end

local function updateAim()
    updateFOV()
    if not CFG.AimOn or not Cam then aimTarget=nil; prevTargetHP=nil; return end
    local now=tick()
    local pressed=UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    if pressed then
        if not aimTarget or not aimTarget.Parent then aimTarget=findTarget(); aimLockUntil=aimTarget and (now+CFG.AimLockDuration) or 0; prevTargetHP=nil end
        if aimTarget then
            local hum=aimTarget.Parent and aimTarget.Parent:FindFirstChildOfClass("Humanoid")
            if hum then
                local hp=hum.Health
                if prevTargetHP and hp<prevTargetHP then if CFG.ShowHitmarker then spawnHitmarker() end; playHitsound() end
                prevTargetHP=hp
            end
            local targetPos=getPredictedPos(aimTarget)
            local dir=(targetPos-Cam.CFrame.Position).Unit
            local rawSpeed=CFG.AimSpeed/math.max(CFG.AimSmoothing*0.1,0.01)
            local t_=smoothStep(rawSpeed)
            local nl=Cam.CFrame.LookVector:Lerp(dir,t_)
            Cam.CFrame=CFG.lookAt and CFrame.lookAt(Cam.CFrame.Position,Cam.CFrame.Position+nl) or CFrame.new(Cam.CFrame.Position,Cam.CFrame.Position+nl)
            aimLockUntil=now+CFG.AimLockDuration
        end
    else
        if now>aimLockUntil then aimTarget=nil; prevTargetHP=nil end
    end
end

-- ══════════════════════════════════════════════════════════
-- EVENT HOOKS & RENDER LOOP
-- ══════════════════════════════════════════════════════════
local function setupPlayer(plr)
    if plr==LP then return end
    plr.CharacterAdded:Connect(function(char) task.wait(0.5); safe(createESPFor,char,true) end)
    if plr.Character then safe(createESPFor, plr.Character, true) end
end
Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(plr) if plr.Character then removeESPFor(plr.Character) end end)
for _,p in pairs(Players:GetPlayers()) do setupPlayer(p) end

Workspace.DescendantAdded:Connect(function(obj)
    if CFG.ESP_Enabled and CFG.ShowNPCs then
        if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then safe(createESPFor,obj,false) end
    end
end)
Workspace.DescendantRemoving:Connect(function(obj)
    if obj:IsA("Model") and Drawings[obj] then removeESPFor(obj) end
end)

local lastLoot = 0; local LOOT_INT = 0.5; local conn = nil; local Running = false

local function renderFrame()
    refreshCam(); if not Cam then return end
    local now = tick()
    
    if CFG.ESP_Enabled then safe(updateESP) end
    
    if now - lastLoot >= LOOT_INT then
        lastLoot = now
        pcall(updateLootCache)
    end
    pcall(drawLootLayer)
    pcall(drawRadar)
    pcall(updateAim)
    pcall(updateHitmarkers)
end

function StartHub()
    if Running then return end; Running = true
    connectHitEvent(); ensureHitsound(); applyLighting(); applyNoGrass()
    if conn then conn:Disconnect() end
    conn = RunService.Heartbeat:Connect(renderFrame)
end

function StopHub()
    Running = false
    if conn then conn:Disconnect(); conn=nil end
    if hitConn then pcall(function() hitConn:Disconnect() end); hitConn=nil end
    for obj in pairs(LootDraw) do killLootDraw(obj) end; LootDraw = {}; LootCache = {}
    for _,c in ipairs(AttrConns) do pcall(function() c:Disconnect() end) end
    table.clear(AttrConns); table.clear(WatchedContainers); table.clear(WatchedCorpses)
    table.clear(OpenedContainers); table.clear(PlayerOpened)
    for _,conns in pairs(PromptConns) do for _,c in ipairs(conns) do pcall(function() c:Disconnect() end) end end
    PromptConns = {}
    for _,entry in ipairs(HM_LINES) do for _,l in ipairs(entry.lines) do l.Visible=false end end
    HM_LINES = {}; HM_POOL = {}
    destroyRadarObjs()
    for i=1,BlipN do pcall(function() Blips[i].obj:Destroy() end) end
    Blips = {}; BlipN = 0
    if fovObj then fovObj:Destroy(); fovObj=nil end
    if origGrassOn ~= nil then
        local terrain=Workspace:FindFirstChildOfClass("Terrain")
        if terrain then terrain.Decoration=origGrassOn end; origGrassOn=nil
    end
    clearAllESP()
    applyLighting()
end

-- ══════════════════════════════════════════════════════════
-- RAYFIELD GUI
-- ══════════════════════════════════════════════════════════
local RF
do
    local ok,lib=pcall(function() return loadstring(game:HttpGet("https://sirius.menu/rayfield"))() end)
    if ok and lib then RF=lib else warn("[OLLIE] Rayfield недоступен"); StartHub(); return end
end

local Win = RF:CreateWindow({
    Name="OLLIE HUB v26.0", LoadingTitle="OLLIE HUB",
    LoadingSubtitle="Full Merge Android/Delta", Theme="Default",
    ToggleUIKeybind="K", ConfigurationSaving={Enabled=false},
    Discord={Enabled=false}, KeySystem=false,
})

-- Tab: ESP
local T_ESP = Win:CreateTab("ESP", "eye")
T_ESP:CreateSection("General")
T_ESP:CreateToggle({Name="Enable ESP", CurrentValue=CFG.ESP_Enabled, Flag="ESP_Enabled", Callback=function(s) CFG.ESP_Enabled=s; if s then refreshTargets() else clearAllESP() end end})
T_ESP:CreateSection("Targets")
T_ESP:CreateToggle({Name="Players", CurrentValue=CFG.ShowPlayers, Flag="ShowPlayers", Callback=function(s) CFG.ShowPlayers=s; if CFG.ESP_Enabled then refreshTargets() end end})
T_ESP:CreateToggle({Name="Hostile NPCs Only", CurrentValue=CFG.ShowNPCs, Flag="ShowNPCs", Callback=function(s) CFG.ShowNPCs=s; if CFG.ESP_Enabled then refreshTargets() end end})
T_ESP:CreateSection("Visuals")
T_ESP:CreateToggle({Name="Box", CurrentValue=CFG.ShowBox, Flag="Show_Box", Callback=function(s) CFG.ShowBox=s end})
T_ESP:CreateToggle({Name="Line", CurrentValue=CFG.ShowLine, Flag="Show_Line", Callback=function(s) CFG.ShowLine=s end})
T_ESP:CreateToggle({Name="Name", CurrentValue=CFG.ShowName, Flag="Show_Name", Callback=function(s) CFG.ShowName=s end})
T_ESP:CreateToggle({Name="Distance", CurrentValue=CFG.ShowDistance, Flag="Show_Distance", Callback=function(s) CFG.ShowDistance=s end})
T_ESP:CreateToggle({Name="Health", CurrentValue=CFG.ShowHealth, Flag="Show_Health", Callback=function(s) CFG.ShowHealth=s end})
T_ESP:CreateSection("Box Scaling")
T_ESP:CreateToggle({Name="Dynamic Box Size", CurrentValue=CFG.BoxScaling, Flag="Box_Scaling", Callback=function(s) CFG.BoxScaling=s end})
T_ESP:CreateSlider({Name="Base Box Width", Range={20,100}, Increment=5, CurrentValue=CFG.BaseBoxWidth, Flag="Base_Box_W", Callback=function(v) CFG.BaseBoxWidth=v end})
T_ESP:CreateSlider({Name="Base Box Height", Range={30,150}, Increment=5, CurrentValue=CFG.BaseBoxHeight, Flag="Base_Box_H", Callback=function(v) CFG.BaseBoxHeight=v end})
T_ESP:CreateSection("Name Background")
T_ESP:CreateToggle({Name="Show Background", CurrentValue=CFG.NameBackground, Flag="Name_BG", Callback=function(s) CFG.NameBackground=s end})
T_ESP:CreateSlider({Name="Background Transparency", Range={0,1}, Increment=0.05, CurrentValue=CFG.NameBgTransparency, Flag="Name_BG_Transparency", Callback=function(v) CFG.NameBgTransparency=v end})
T_ESP:CreateSlider({Name="Background Padding", Range={0,10}, Increment=1, CurrentValue=CFG.NameBgPadding, Flag="Name_BG_Padding", Callback=function(v) CFG.NameBgPadding=v end})
T_ESP:CreateSection("Player Color")
T_ESP:CreateColorPicker({Name="Player Color", Color=CFG.PlayerColor, Flag="Player_Color", Callback=function(c) CFG.PlayerColor=c end})
T_ESP:CreateToggle({Name="Player RGB", CurrentValue=CFG.PlayerRGB, Flag="Player_RGB", Callback=function(s) CFG.PlayerRGB=s end})
T_ESP:CreateSlider({Name="Player RGB Speed", Range={0.1,5}, Increment=0.1, CurrentValue=CFG.PlayerRGBSpeed, Flag="Player_RGB_Speed", Callback=function(v) CFG.PlayerRGBSpeed=v end})
T_ESP:CreateSection("NPC Color")
T_ESP:CreateColorPicker({Name="NPC Color", Color=CFG.NPCColor, Flag="NPC_Color", Callback=function(c) CFG.NPCColor=c end})
T_ESP:CreateToggle({Name="NPC RGB", CurrentValue=CFG.NPCRGB, Flag="NPC_RGB", Callback=function(s) CFG.NPCRGB=s end})
T_ESP:CreateSlider({Name="NPC RGB Speed", Range={0.1,5}, Increment=0.1, CurrentValue=CFG.NPCRGBSpeed, Flag="NPC_RGB_Speed", Callback=function(v) CFG.NPCRGBSpeed=v end})
T_ESP:CreateSlider({Name="Max Distance", Range={100,10000}, Increment=100, Suffix="studs", CurrentValue=CFG.MaxDistance, Flag="Max_Distance", Callback=function(v) CFG.MaxDistance=v end})

-- Tab: Loot
local T_Loot = Win:CreateTab("Loot", "box")
T_Loot:CreateSection("Containers")
T_Loot:CreateToggle({Name="ESP Containers", CurrentValue=CFG.ShowContainers, Flag="ShowContainers", Callback=function(v) CFG.ShowContainers=v end})
T_Loot:CreateToggle({Name="Military", CurrentValue=CFG.ShowMilitary, Flag="ShowMilitary", Callback=function(v) CFG.ShowMilitary=v end})
T_Loot:CreateToggle({Name="Medical/Food", CurrentValue=CFG.ShowMedical, Flag="ShowMedical", Callback=function(v) CFG.ShowMedical=v end})
T_Loot:CreateToggle({Name="Hidden", CurrentValue=CFG.ShowHidden, Flag="ShowHidden", Callback=function(v) CFG.ShowHidden=v end})
T_Loot:CreateToggle({Name="Other", CurrentValue=CFG.ShowOther, Flag="ShowOther", Callback=function(v) CFG.ShowOther=v end})
T_Loot:CreateToggle({Name="Hide Opened", CurrentValue=CFG.RemoveWhenOpened, Flag="RemoveWhenOpened", Callback=function(v) CFG.RemoveWhenOpened=v end})
T_Loot:CreateSlider({Name="Dot Size", Range={3,14}, Increment=1, CurrentValue=CFG.LootDotRadius, Flag="LootDotRadius", Callback=function(v) CFG.LootDotRadius=v end})
T_Loot:CreateSlider({Name="Max Distance", Range={50,600}, Increment=25, Suffix="st", CurrentValue=CFG.LootMaxDist, Flag="LootMaxDist", Callback=function(v) CFG.LootMaxDist=v end})
T_Loot:CreateSlider({Name="Max Visible", Range={10,120}, Increment=5, CurrentValue=CFG.MaxLootVisible, Flag="MaxLootVisible", Callback=function(v) CFG.MaxLootVisible=v end})
T_Loot:CreateSection("Other Loot")
T_Loot:CreateToggle({Name="Corpses", CurrentValue=CFG.ShowCorpses, Flag="ShowCorpses", Callback=function(v) CFG.ShowCorpses=v end})
T_Loot:CreateToggle({Name="Drops", CurrentValue=CFG.ShowDrops, Flag="ShowDrops", Callback=function(v) CFG.ShowDrops=v end})
T_Loot:CreateToggle({Name="Exits", CurrentValue=CFG.ShowExits, Flag="ShowExits", Callback=function(v) CFG.ShowExits=v end})
T_Loot:CreateToggle({Name="Quests", CurrentValue=CFG.ShowQuests, Flag="ShowQuests", Callback=function(v) CFG.ShowQuests=v end})

-- Tab: Combat (Aimbot + Hitmarker)
local T_Combat = Win:CreateTab("Combat", "crosshair")
T_Combat:CreateSection("Aimbot (RMB)")
T_Combat:CreateToggle({Name="Enable Aimbot", CurrentValue=CFG.AimOn, Flag="AimOn", Callback=function(v) CFG.AimOn=v; if not v and fovObj then fovObj:Destroy(); fovObj=nil end end})
T_Combat:CreateToggle({Name="Show FOV Circle", CurrentValue=CFG.ShowFOVCircle, Flag="ShowFOVCircle", Callback=function(v) CFG.ShowFOVCircle=v; if not v and fovObj then fovObj:Destroy(); fovObj=nil end end})
T_Combat:CreateToggle({Name="Target Players", CurrentValue=CFG.AimPlayers, Flag="AimPlayers", Callback=function(v) CFG.AimPlayers=v end})
T_Combat:CreateToggle({Name="Target NPCs", CurrentValue=CFG.AimNPCs, Flag="AimNPCs", Callback=function(v) CFG.AimNPCs=v end})
T_Combat:CreateToggle({Name="Prediction", CurrentValue=CFG.AimPrediction, Flag="AimPrediction", Callback=function(v) CFG.AimPrediction=v end})
T_Combat:CreateSlider({Name="Speed", Range={1,10}, Increment=1, CurrentValue=math.max(1,math.floor(CFG.AimSpeed*20)), Flag="AimSpeed", Callback=function(v) CFG.AimSpeed=v/20 end})
T_Combat:CreateSlider({Name="Smoothing", Range={1,20}, Increment=1, CurrentValue=CFG.AimSmoothing, Flag="AimSmoothing", Callback=function(v) CFG.AimSmoothing=v end})
T_Combat:CreateSlider({Name="FOV", Range={30,350}, Increment=5, CurrentValue=CFG.AimFOV, Flag="AimFOV", Callback=function(v) CFG.AimFOV=v end})
T_Combat:CreateSlider({Name="Lock sec", Range={1,20}, Increment=1, CurrentValue=math.floor(CFG.AimLockDuration*10), Flag="AimLockDuration", Callback=function(v) CFG.AimLockDuration=v/10 end})
T_Combat:CreateDropdown({Name="Body Part", Options={"Head","UpperTorso","Torso","HumanoidRootPart"}, CurrentOption={CFG.AimPart}, Flag="AimPart", Callback=function(v) CFG.AimPart=v[1]; aimTarget=nil end})
T_Combat:CreateSection("Hitmarker")
T_Combat:CreateToggle({Name="Hitmarker", CurrentValue=CFG.ShowHitmarker, Flag="ShowHitmarker", Callback=function(v) CFG.ShowHitmarker=v end})
T_Combat:CreateToggle({Name="Hitsound", CurrentValue=CFG.ShowHitsound, Flag="ShowHitsound", Callback=function(v) CFG.ShowHitsound=v end})
T_Combat:CreateSlider({Name="Size", Range={5,30}, Increment=1, CurrentValue=CFG.HitmarkerSize, Flag="HitmarkerSize", Callback=function(v) CFG.HitmarkerSize=v end})
T_Combat:CreateSlider({Name="Time x0.1s", Range={1,20}, Increment=1, CurrentValue=math.floor(CFG.HitmarkerTime*10), Flag="HitmarkerTime", Callback=function(v) CFG.HitmarkerTime=v/10 end})
T_Combat:CreateSlider({Name="Volume", Range={0,10}, Increment=1, CurrentValue=math.floor(CFG.HitsoundVol*10), Flag="HitsoundVol", Callback=function(v) CFG.HitsoundVol=v/10 end})

-- Tab: Radar
local T_Radar = Win:CreateTab("Radar", "radar")
T_Radar:CreateToggle({Name="Radar", CurrentValue=CFG.RadarOn, Flag="RadarOn", Callback=function(v) CFG.RadarOn=v end})
T_Radar:CreateSlider({Name="Size", Range={100,280}, Increment=10, CurrentValue=CFG.RadarSize, Flag="RadarSize", Callback=function(v) CFG.RadarSize=v end})
T_Radar:CreateSlider({Name="Range", Range={100,700}, Increment=25, Suffix="st", CurrentValue=CFG.RadarRange, Flag="RadarRange", Callback=function(v) CFG.RadarRange=v end})
T_Radar:CreateDropdown({Name="Position", Options={"TopRight","TopLeft","BottomRight"}, CurrentOption={CFG.RadarPos}, Flag="RadarPos", Callback=function(v) CFG.RadarPos=v[1] end})

-- Tab: Visual
local T_Visual = Win:CreateTab("Visual", "sun")
T_Visual:CreateToggle({Name="Fullbright", CurrentValue=CFG.Fullbright, Flag="Fullbright", Callback=function(v) CFG.Fullbright=v; if v then CFG.NightMode=false end; applyLighting() end})
T_Visual:CreateToggle({Name="Night Mode", CurrentValue=CFG.NightMode, Flag="NightMode", Callback=function(v) CFG.NightMode=v; if v then CFG.Fullbright=false end; applyLighting() end})
T_Visual:CreateToggle({Name="No Fog", CurrentValue=CFG.NoFog, Flag="NoFog", Callback=function(v) CFG.NoFog=v; applyLighting() end})
T_Visual:CreateToggle({Name="No Grass", CurrentValue=CFG.NoGrass, Flag="NoGrass", Callback=function(v) CFG.NoGrass=v; applyNoGrass() end})

-- Tab: Main
local T_Main = Win:CreateTab("Main", "home")
T_Main:CreateSection("Control")
T_Main:CreateButton({Name="Start", Callback=function() StartHub() end})
T_Main:CreateButton({Name="Stop", Callback=function() StopHub() end})
T_Main:CreateButton({Name="Refresh Price Map", Callback=function() end})
T_Main:CreateSection("Info")
T_Main:CreateLabel("OLLIE HUB v26.0 — Full Merge")
T_Main:CreateLabel("ESP: Players & Hostile NPCs")
T_Main:CreateLabel("Loot: Containers, Drops, Exits")
T_Main:CreateLabel("Aimbot: RMB to lock")

StartHub()
