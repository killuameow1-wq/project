-- ══════════════════════════════════════════════════════════
-- Project Delta — OLLIE ESP (Players, NPCs, Loot)
-- Rayfield GUI · Fixed Box Scaling · Centered Name BG
-- ══════════════════════════════════════════════════════════

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
local Players    = game:GetService("Players")
local Workspace  = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local RS         = game:GetService("ReplicatedStorage")
local LP         = Players.LocalPlayer

local D = Drawing
if not D then warn("[ESP] Drawing API недоступен"); return end
local FONT = Drawing.Fonts and (Drawing.Fonts.Plex or Drawing.Fonts.Monospace or Drawing.Fonts.UI) or 2
local CIRCLE_OK = pcall(function() local c = D.new("Circle"); c.Filled = true; c:Destroy() end)

-- ══════════════════════════════════════════════════════════
-- CONFIG
-- ══════════════════════════════════════════════════════════
local CFG = {
    -- ESP General
    ESP_Enabled = false,
    ShowPlayers = true,
    ShowNPCs = true,
    ShowBox = true,
    ShowLine = true,
    ShowName = true,
    ShowDistance = true,
    ShowHealth = true,
    MaxDistance = 5000,
    
    -- Box Scaling
    BoxScaling = true,
    BaseBoxWidth = 40,
    BaseBoxHeight = 70,
    
    -- Name Background
    NameBackground = true,
    NameBgColor = Color3.fromRGB(0, 0, 0),
    NameBgTransparency = 0.5,
    NameBgPadding = 3,
    
    -- Colors
    PlayerColor = Color3.fromRGB(0, 255, 127),
    PlayerRGB = false,
    PlayerRGBSpeed = 1,
    NPCColor = Color3.fromRGB(255, 165, 0),
    NPCRGB = false,
    NPCRGBSpeed = 1,

    -- Loot ESP
    LootEnabled = true,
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
}

-- ══════════════════════════════════════════════════════════
-- NPC DATABASE
-- ══════════════════════════════════════════════════════════
local FRIENDLY_NPC = {
    ["Anna"]=true, ["Robert"]=true, ["Designer"]=true, ["George"]=true,
    ["Tarmo"]=true, ["Seryozha"]=true, ["Sophia"]=true, ["Nurse"]=true,
    ["Blaze"]=true, ["Mihkel"]=true, ["Jake"]=true, ["Broker"]=true,
    ["Boss"]=true, ["UNO Peacekeeper"]=true, ["UNO Peacekeepers"]=true,
    ["Peacekeeper"]=true, ["Peacekeepers"]=true,
}
local HOSTILE_NPC = {
    ["Whisper"]=true, ["Dozer"]=true, ["Anton"]=true, ["Death"]=true,
    ["DEATH"]=true, ["MI-24V"]=true, ["Scav King"]=true, ["BTR-80"]=true,
    ["Griff"]=true, ["Highway Rat"]=true, ["Highway Bandit"]=true,
    ["Wasteland Rat"]=true, ["Wasteland Bandit"]=true, ["Sniper Bandit"]=true,
    ["Marksman Bandit"]=true, ["Anton Guard"]=true,
    ["Occupant Survey Team Member"]=true, ["Occupant Survey Team"]=true,
    ["Occupant Soldier"]=true, ["Occupant Sniper"]=true,
    ["UNO Soldier"]=true, ["Scav"]=true, ["Scavs"]=true,
}

-- ══════════════════════════════════════════════════════════
-- UTILS
-- ══════════════════════════════════════════════════════════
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
        return Color3.new(1 - ((ratio - 0.5) * 2), 1, 0)
    else
        return Color3.new(1, ratio * 2, 0)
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

local function distM(pos)
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return 99999 end
    return math.round((hrp.Position - pos).Magnitude)
end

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
-- ESP SYSTEM (Players & NPCs)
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
        local d = (root.Position - myRoot.Position).Magnitude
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

        -- Name & Background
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
            if p ~= LP and p.Character then pcall(createESPFor, p.Character, true) end
        end
    else
        for c,d in pairs(Drawings) do if d.IsPlayer then removeESPFor(c) end end
    end
    if CFG.ShowNPCs then
        for _,obj in pairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
                pcall(createESPFor, obj, false)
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
    if not Cam or not CFG.LootEnabled then return end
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
-- RENDER LOOP & EVENT HOOKS
-- ══════════════════════════════════════════════════════════
local lastLoot = 0; local LOOT_INT = 0.5

local function renderFrame()
    refreshCam(); if not Cam then return end
    local now = tick()
    
    if CFG.ESP_Enabled then pcall(updateESP) end
    
    if now - lastLoot >= LOOT_INT then
        lastLoot = now
        pcall(updateLootCache)
    end
    pcall(drawLootLayer)
end

RunService.RenderStepped:Connect(renderFrame)

local function setupPlayer(plr)
    if plr==LP then return end
    plr.CharacterAdded:Connect(function(char) task.wait(0.5); pcall(createESPFor,char,true) end)
    if plr.Character then pcall(createESPFor, plr.Character, true) end
end
Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(plr) if plr.Character then removeESPFor(plr.Character) end end)
for _,p in pairs(Players:GetPlayers()) do setupPlayer(p) end

Workspace.DescendantAdded:Connect(function(obj)
    if CFG.ESP_Enabled and CFG.ShowNPCs then
        if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then pcall(createESPFor,obj,false) end
    end
end)
Workspace.DescendantRemoving:Connect(function(obj)
    if obj:IsA("Model") and Drawings[obj] then removeESPFor(obj) end
end)

-- ══════════════════════════════════════════════════════════
-- RAYFIELD GUI
-- ══════════════════════════════════════════════════════════
local Win = Rayfield:CreateWindow({
    Name = "Project Delta — OLLIE ESP",
    LoadingTitle = "olliE's bench",
    LoadingSubtitle = "Players · NPCs · Loot",
    ConfigurationSaving = { Enabled = true, FolderName = "DeltaESP", FileName = "config" },
    Discord = { Enabled = false },
    KeySystem = false
})

local ESPTab = Win:CreateTab("ESP", 4483362458)
local LootTab = Win:CreateTab("Loot", 4483362458)

-- ESP Tab
ESPTab:CreateSection("General")
ESPTab:CreateToggle({ Name = "Enable ESP", CurrentValue = false, Flag = "ESP_Enabled", Callback = function(state)
    CFG.ESP_Enabled = state
    if state then refreshTargets() else clearAllESP() end
end })

ESPTab:CreateSection("Targets")
ESPTab:CreateToggle({ Name = "Players", CurrentValue = true, Flag = "Show_Players", Callback = function(s)
    CFG.ShowPlayers = s
    if CFG.ESP_Enabled then refreshTargets() end
end })
ESPTab:CreateToggle({ Name = "Hostile NPCs Only", CurrentValue = true, Flag = "Show_NPCs", Callback = function(s)
    CFG.ShowNPCs = s
    if CFG.ESP_Enabled then refreshTargets() end
end })

ESPTab:CreateSection("Visuals")
ESPTab:CreateToggle({ Name = "Box", CurrentValue = true, Flag = "Show_Box", Callback = function(s) CFG.ShowBox = s end })
ESPTab:CreateToggle({ Name = "Line", CurrentValue = true, Flag = "Show_Line", Callback = function(s) CFG.ShowLine = s end })
ESPTab:CreateToggle({ Name = "Name", CurrentValue = true, Flag = "Show_Name", Callback = function(s) CFG.ShowName = s end })
ESPTab:CreateToggle({ Name = "Distance", CurrentValue = true, Flag = "Show_Distance", Callback = function(s) CFG.ShowDistance = s end })
ESPTab:CreateToggle({ Name = "Health", CurrentValue = true, Flag = "Show_Health", Callback = function(s) CFG.ShowHealth = s end })

ESPTab:CreateSection("Box Scaling")
ESPTab:CreateToggle({ Name = "Dynamic Box Size", CurrentValue = true, Flag = "Box_Scaling", Callback = function(s) CFG.BoxScaling = s end })
ESPTab:CreateSlider({ Name = "Base Box Width", Range = {20, 100}, Increment = 5, CurrentValue = 40, Flag = "Base_Box_W", Callback = function(v) CFG.BaseBoxWidth = v end })
ESPTab:CreateSlider({ Name = "Base Box Height", Range = {30, 150}, Increment = 5, CurrentValue = 70, Flag = "Base_Box_H", Callback = function(v) CFG.BaseBoxHeight = v end })

ESPTab:CreateSection("Name Background")
ESPTab:CreateToggle({ Name = "Show Background", CurrentValue = true, Flag = "Name_BG", Callback = function(s) CFG.NameBackground = s end })
ESPTab:CreateSlider({ Name = "Transparency", Range = {0, 1}, Increment = 0.05, CurrentValue = 0.5, Flag = "Name_BG_Transparency", Callback = function(v) CFG.NameBgTransparency = v end })
ESPTab:CreateSlider({ Name = "Padding", Range = {0, 10}, Increment = 1, CurrentValue = 3, Flag = "Name_BG_Padding", Callback = function(v) CFG.NameBgPadding = v end })

ESPTab:CreateSection("Player Color")
ESPTab:CreateColorPicker({ Name = "Player Color", Color = Color3.fromRGB(0, 255, 127), Flag = "Player_Color", Callback = function(c) CFG.PlayerColor = c end })
ESPTab:CreateToggle({ Name = "Player RGB", CurrentValue = false, Flag = "Player_RGB", Callback = function(s) CFG.PlayerRGB = s end })
ESPTab:CreateSlider({ Name = "Player RGB Speed", Range = {0.1, 5}, Increment = 0.1, CurrentValue = 1, Flag = "Player_RGB_Speed", Callback = function(v) CFG.PlayerRGBSpeed = v end })

ESPTab:CreateSection("NPC Color")
ESPTab:CreateColorPicker({ Name = "NPC Color", Color = Color3.fromRGB(255, 165, 0), Flag = "NPC_Color", Callback = function(c) CFG.NPCColor = c end })
ESPTab:CreateToggle({ Name = "NPC RGB", CurrentValue = false, Flag = "NPC_RGB", Callback = function(s) CFG.NPCRGB = s end })
ESPTab:CreateSlider({ Name = "NPC RGB Speed", Range = {0.1, 5}, Increment = 0.1, CurrentValue = 1, Flag = "NPC_RGB_Speed", Callback = function(v) CFG.NPCRGBSpeed = v end })

ESPTab:CreateSlider({ Name = "Max Distance", Range = {100, 10000}, Increment = 100, Suffix = "studs", CurrentValue = 5000, Flag = "Max_Distance", Callback = function(v) CFG.MaxDistance = v end })

-- Loot Tab
LootTab:CreateSection("General")
LootTab:CreateToggle({ Name = "Enable Loot ESP", CurrentValue = true, Flag = "Loot_Enabled", Callback = function(s) CFG.LootEnabled = s end })
LootTab:CreateSlider({ Name = "Loot Max Distance", Range = {50, 1000}, Increment = 10, Suffix = "studs", CurrentValue = 300, Flag = "Loot_MaxDist", Callback = function(v) CFG.LootMaxDist = v end })
LootTab:CreateSection("Filters")
LootTab:CreateToggle({ Name = "Containers", CurrentValue = true, Flag = "Show_Containers", Callback = function(s) CFG.ShowContainers = s end })
LootTab:CreateToggle({ Name = "Corpses", CurrentValue = true, Flag = "Show_Corpses", Callback = function(s) CFG.ShowCorpses = s end })
LootTab:CreateToggle({ Name = "Drops", CurrentValue = true, Flag = "Show_Drops", Callback = function(s) CFG.ShowDrops = s end })
LootTab:CreateToggle({ Name = "Exits", CurrentValue = true, Flag = "Show_Exits", Callback = function(s) CFG.ShowExits = s end })
LootTab:CreateToggle({ Name = "Quests", CurrentValue = true, Flag = "Show_Quests", Callback = function(s) CFG.ShowQuests = s end })
LootTab:CreateToggle({ Name = "Military", CurrentValue = true, Flag = "Show_Military", Callback = function(s) CFG.ShowMilitary = s end })
LootTab:CreateToggle({ Name = "Medical", CurrentValue = true, Flag = "Show_Medical", Callback = function(s) CFG.ShowMedical = s end })
LootTab:CreateToggle({ Name = "Hidden", CurrentValue = true, Flag = "Show_Hidden", Callback = function(s) CFG.ShowHidden = s end })
LootTab:CreateToggle({ Name = "Other", CurrentValue = true, Flag = "Show_Other", Callback = function(s) CFG.ShowOther = s end })
LootTab:CreateToggle({ Name = "Remove When Opened", CurrentValue = true, Flag = "Remove_When_Opened", Callback = function(s) CFG.RemoveWhenOpened = s end })
