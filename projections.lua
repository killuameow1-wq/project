-- Project Delta — OLLIE ESP + projections.lua (Pure Merge)
-- ESP: Custom (Dynamic Box, RGB, Name BG, Hostile Filter) — UNTOUCHED
-- Added: Loot ESP, Radar, Aimbot, Hitmarker, Visuals — FROM GITHUB

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

-- ========== CONFIG ==========
local CONFIG = {
    -- ESP (Наш кастом)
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

    -- Loot (из projections.lua)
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

    -- Radar (из projections.lua)
    RadarOn = true,
    RadarSize = 160,
    RadarRange = 350,
    RadarPos = "TopRight",
    ColRadar = Color3.fromRGB(0, 220, 170),

    -- Aimbot (из projections.lua)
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

    -- Hitmarker (из projections.lua)
    ShowHitmarker = true,
    HitmarkerSize = 10,
    HitmarkerTime = 0.25,
    ShowHitsound = true,
    HitsoundVol = 0.6,
    ColHitmarker = Color3.fromRGB(255, 60, 60),

    -- Visuals (из projections.lua)
    NoGrass = false,
    NightMode = false,
    Fullbright = false,
    NoFog = false,
}

-- ========== NPC DATABASE (ESP) ==========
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

-- ========== UTILS ==========
local function safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then warn("[OLLIE] "..tostring(err)) end
    return ok
end

local D = Drawing
if not D then warn("[OLLIE] Drawing API недоступен"); return end

local FONT = Drawing.Fonts and (Drawing.Fonts.Plex or Drawing.Fonts.Monospace or Drawing.Fonts.UI) or 2
local CIRCLE_OK = pcall(function() local c = D.new("Circle"); c.Filled = true; c:Destroy() end)

local function newDrawing(class, props)
    local obj = D.new(class)
    for k,v in pairs(props) do obj[k]=v end
    return obj
end

local function w2s(pos)
    local cam = Workspace.CurrentCamera
    if not cam then return nil, false end
    local s, on = cam:WorldToViewportPoint(pos)
    return s, on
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
    if s=="" or s=="?" or s:match("^%s*$") then s = fallback or "?" end
    if #s>20 and s:match("^%d+$") then s = fallback or "?" end
    return s
end

local function distM(a, b)
    return (a - b).Magnitude
end

-- ========== AI ZONES ==========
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
            if typeof(zone)=="Instance" and character:IsDescendantOf(zone) then return true end
        end
    end
    return true
end

-- ========== ESP DRAWINGS (НАШ КАСТОМ) ==========
local Drawings = {}
local playerHue, npcHue = 0, 0

local function createESPFor(character, isPlayer)
    if not character or not character:FindFirstChild("HumanoidRootPart") then return end
    if isPlayer and Players:GetPlayerFromCharacter(character) == LP then return end
    if Drawings[character] then return end

    local base = isPlayer and CONFIG.PlayerColor or CONFIG.NPCColor
    local box = newDrawing("Square", {Thickness=1, Filled=false, Color=base, Visible=false})
    local line = newDrawing("Line", {Thickness=1, Color=base, Visible=false})
    local nameBg = newDrawing("Square", {Thickness=0, Filled=true, Color=CONFIG.NameBgColor, Transparency=CONFIG.NameBgTransparency, Visible=false})
    local nameText = newDrawing("Text", {Size=14, Center=true, Outline=true, Color=base, Visible=false, Font=FONT})
    local distText = newDrawing("Text", {Size=12, Center=true, Outline=true, Color=base, Visible=false, Font=FONT})
    local healthBar = newDrawing("Square", {Thickness=1, Filled=true, Color=Color3.fromRGB(0,255,0), Visible=false})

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
    if not CONFIG.ESP_Enabled then return end
    local myChar = LP.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end

    if CONFIG.PlayerRGB then playerHue = (playerHue + CONFIG.PlayerRGBSpeed * 0.01) % 1 end
    if CONFIG.NPCRGB then npcHue = (npcHue + CONFIG.NPCRGBSpeed * 0.01) % 1 end
    local pColor = CONFIG.PlayerRGB and Color3.fromHSV(playerHue,1,1) or CONFIG.PlayerColor
    local nColor = CONFIG.NPCRGB and Color3.fromHSV(npcHue,1,1) or CONFIG.NPCColor
    local cam = Workspace.CurrentCamera
    if not cam then return end

    for char, data in pairs(Drawings) do
        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then
            data.Box.Visible=false; data.Line.Visible=false; data.NameBg.Visible=false
            data.Name.Visible=false; data.Distance.Visible=false; data.Health.Visible=false
            continue
        end
        local d = distM(root.Position, myRoot.Position)
        if d > CONFIG.MaxDistance then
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

        local h = CONFIG.BaseBoxHeight
        local w = CONFIG.BaseBoxWidth
        if CONFIG.BoxScaling then
            local scale = 1 / (sp.Z * math.tan(math.rad(cam.FieldOfView*0.5)) * 2) * 100
            h = math.clamp(math.floor(CONFIG.BaseBoxHeight*scale), 20, 400)
            w = math.clamp(math.floor(CONFIG.BaseBoxWidth*scale), 10, 250)
        end
        local topY = sp.Y - h*0.5
        local cx = sp.X
        local color = data.IsPlayer and pColor or nColor

        data.Box.Visible = CONFIG.ShowBox
        if data.Box.Visible then
            data.Box.Size = Vector2.new(w,h)
            data.Box.Position = Vector2.new(cx - w/2, topY)
            data.Box.Color = color
        end

        data.Line.Visible = CONFIG.ShowLine
        if data.Line.Visible then
            data.Line.From = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y)
            data.Line.To = Vector2.new(cx, topY+h)
            data.Line.Color = color
        end

        local plr = Players:GetPlayerFromCharacter(char)
        local name = plr and plr.DisplayName or (isNPC(char) and char.Name or "Unknown")
        data.Name.Text = name
        data.Name.Position = Vector2.new(cx, topY - 16)
        data.Name.Color = color

        local tb = data.Name.TextBounds
        local bgW = tb.X + CONFIG.NameBgPadding*2
        local bgH = tb.Y + CONFIG.NameBgPadding*2
        data.NameBg.Visible = CONFIG.ShowName and CONFIG.NameBackground
        if data.NameBg.Visible then
            data.NameBg.Size = Vector2.new(bgW,bgH)
            data.NameBg.Position = Vector2.new(cx - bgW/2, (topY-16) - bgH/2)
            data.NameBg.Color = CONFIG.NameBgColor
            data.NameBg.Transparency = CONFIG.NameBgTransparency
        end
        data.Name.Visible = CONFIG.ShowName

        data.Distance.Visible = CONFIG.ShowDistance
        if data.Distance.Visible then
            data.Distance.Text = string.format("[%d studs]", math.floor(d))
            data.Distance.Position = Vector2.new(cx, topY+h+4)
            data.Distance.Color = color
        end

        data.Health.Visible = CONFIG.ShowHealth
        if data.Health.Visible then
            local ratio = hum.MaxHealth>0 and hum.Health/hum.MaxHealth or 0
            data.Health.Size = Vector2.new(3, h*ratio)
            data.Health.Position = Vector2.new(cx - w/2 - 5, topY + h*(1-ratio))
            data.Health.Color = getHealthColor(ratio)
        end
    end
end

local function refreshTargets()
    refreshAIZones()
    if CONFIG.ShowPlayers then
        for _,p in pairs(Players:GetPlayers()) do
            if p~=LP and p.Character then safe(createESPFor, p.Character, true) end
        end
    else
        for c,d in pairs(Drawings) do if d.IsPlayer then removeESPFor(c) end end
    end
    if CONFIG.ShowNPCs then
        for _,obj in pairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
                safe(createESPFor, obj, false)
            end
        end
    else
        for c,d in pairs(Drawings) do if not d.IsPlayer then removeESPFor(c) end end
    end
end

local function setupPlayer(plr)
    if plr==LP then return end
    plr.CharacterAdded:Connect(function(char) task.wait(0.5); safe(createESPFor,char,true) end)
    if plr.Character then safe(createESPFor, plr.Character, true) end
end
Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(plr) if plr.Character then removeESPFor(plr.Character) end end)
for _,p in pairs(Players:GetPlayers()) do setupPlayer(p) end

Workspace.DescendantAdded:Connect(function(obj)
    if CONFIG.ESP_Enabled and CONFIG.ShowNPCs then
        if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") and isNPC(obj) then
            safe(createESPFor,obj,false)
        end
    end
end)
Workspace.DescendantRemoving:Connect(function(obj)
    if obj:IsA("Model") and Drawings[obj] then removeESPFor(obj) end
end)

-- ========== LOOT SYSTEM (from projections.lua) ==========
local PriceMap, WeaponSet = {}, {}
local function buildPriceMap()
    PriceMap = {}
    local list = RS:FindFirstChild("ItemsList")
    if not list then return end
    for _,item in ipairs(list:GetChildren()) do
        local props = item:FindFirstChild("ItemProperties")
        if props then
            local p = props:GetAttribute("Price")
            if p then PriceMap[item.Name]=p end
        end
    end
end
local function buildWeaponSet()
    WeaponSet = {}
    local rw = RS:FindFirstChild("RangedWeapons")
    if rw then for _,w in ipairs(rw:GetChildren()) do WeaponSet[w.Name]=true end end
end
buildPriceMap(); buildWeaponSet()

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
local CAT_COLOR = {
    military = Color3.fromRGB(255,220,40),
    medical = Color3.fromRGB(60,220,80),
    hidden = Color3.fromRGB(255,50,50),
    other = Color3.fromRGB(160,160,160),
}

local LootCache, LootDraw = {}, {}
local WatchedContainers, AttrConns = {}, {}
local OpenedContainers = setmetatable({},{__mode="k"})
local PlayerOpened = setmetatable({},{__mode="k"})
local PromptConns = setmetatable({},{__mode="k"})
local WatchedCorpses = setmetatable({},{__mode="k"})
local lastWatchClean = 0

local function mkCircle_L(col, radius, filled, trans)
    if not CIRCLE_OK then
        local s = D.new("Square"); s.Color=col; s.Filled=true; s.Transparency=trans or 0.85; s.Visible=true
        return {obj=s, isSq=true}
    end
    local c = D.new("Circle"); c.Color=col; c.Filled=filled~=false; c.NumSides=16; c.Radius=radius or 5; c.Transparency=trans or 0.85; c.Visible=true
    return {obj=c, isSq=false}
end
local function mkText_L(txt,col,pos,sz,trans)
    local d = D.new("Text"); d.Text=cleanName(txt); d.Color=col; d.Size=sz or CONFIG.LootTextNear
    d.Center=true; d.Outline=true; d.OutlineColor=Color3.new(0,0,0); d.Position=pos; d.Font=FONT; d.Transparency=trans or 0; d.Visible=true
    return {obj=d}
end
local function mkLine_L(col, thick, trans)
    local l = D.new("Line"); l.Color=col; l.Thickness=thick or 1; l.Transparency=trans or 0; l.Visible=true; return {obj=l}
end
local function hide_e(e) if e and e.obj then e.obj.Visible=false end end
local function kill_e(e) if e and e.obj then pcall(function() e.obj:Destroy() end) end end
local function setCircle(e, pos, col, radius, trans)
    if not e or not e.obj then return end
    e.obj.Color=col; e.obj.Transparency=trans or 0.85; e.obj.Visible=true
    if e.isSq then
        local r=radius or 5; e.obj.Position=Vector2.new(pos.X-r, pos.Y-r); e.obj.Size=Vector2.new(r*2,r*2)
    else e.obj.Position=pos; e.obj.Radius=radius or 5 end
end
local function setT_L(e,txt,col,pos,sz,trans)
    if not e or not e.obj then return end
    e.obj.Text=cleanName(txt); e.obj.Color=col; e.obj.Position=pos
    if sz then e.obj.Size=sz end
    if trans then e.obj.Transparency=trans end
    e.obj.Visible=true
end
local function setLine_L(e,fr,to,col,trans)
    if not e or not e.obj then return end
    e.obj.From=fr; e.obj.To=to; e.obj.Color=col
    if trans then e.obj.Transparency=trans end
    e.obj.Visible=true
end
local function killLootDraw(obj)
    local d = LootDraw[obj]; if not d then return end
    if d.circle then kill_e(d.circle) end
    if d.lbl then kill_e(d.lbl) end
    if d.line then kill_e(d.line) end
    LootDraw[obj]=nil
end
local function killLootDrawDead()
    local dead = {}
    for obj in pairs(LootDraw) do if not LootCache[obj] then dead[#dead+1]=obj end end
    for _,obj in ipairs(dead) do killLootDraw(obj) end
end
local function purgeContainer(obj, markOpened)
    if not obj then return end
    if markOpened then OpenedContainers[obj]=true end
    PlayerOpened[obj]=nil; LootCache[obj]=nil; killLootDraw(obj)
end
local function hookPrompt(c)
    if PromptConns[c] and #PromptConns[c]>0 then return true end
    local connected = false
    local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        pcall(function()
            if not PromptConns[c] then PromptConns[c]={} end
            local conn = prompt.PromptButtonHoldBegan:Connect(function()
                PlayerOpened[c]=true; purgeContainer(c,true)
            end)
            table.insert(PromptConns[c], conn)
        end)
        connected = true
    end
    local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function()
            if not PromptConns[c] then PromptConns[c]={} end
            local conn = cd.MouseClick:Connect(function()
                PlayerOpened[c]=true; purgeContainer(c,true)
            end)
            table.insert(PromptConns[c], conn)
        end)
        connected = true
    end
    return connected
end
local function hookContainerAttrs(c)
    if WatchedContainers[c] then return end
    WatchedContainers[c]=true
    local hookedAt = tick()
    pcall(function()
        local conn = c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function()
            if c:GetAttribute("CanSpawnLoot")==false then purgeContainer(c,true) end
        end)
        table.insert(AttrConns, conn)
    end)
    pcall(function()
        local conn = c:GetAttributeChangedSignal("IsOpened"):Connect(function()
            if c:GetAttribute("IsOpened")==true then purgeContainer(c,true) end
        end)
        table.insert(AttrConns, conn)
    end)
    local inv = c:FindFirstChild("Inventory")
    if inv then
        local function onInvChanged()
            if tick()-hookedAt < 2 then return end
            purgeContainer(c,true)
        end
        table.insert(AttrConns, inv.ChildAdded:Connect(onInvChanged))
        table.insert(AttrConns, inv.ChildRemoved:Connect(onInvChanged))
    end
end
local function watchContainer(c) hookContainerAttrs(c); hookPrompt(c) end
local function watchCorpseInv(corpse)
    if WatchedCorpses[corpse] then return end
    WatchedCorpses[corpse]=true
    local inv = corpse:FindFirstChild("Inventory")
    if not inv then return end
    table.insert(AttrConns, inv.ChildRemoved:Connect(function()
        if not CONFIG.RemoveWhenOpened then return end
        if #inv:GetChildren()==0 then purgeContainer(corpse,true) end
    end))
end
local function cleanWatchedContainers()
    local now = tick()
    if now-lastWatchClean < 10 then return end
    lastWatchClean = now
    local dead = {}
    for c in pairs(WatchedContainers) do
        if not c or not c.Parent then dead[#dead+1]=c end
    end
    for _,c in ipairs(dead) do
        WatchedContainers[c]=nil; OpenedContainers[c]=nil; PlayerOpened[c]=nil; LootCache[c]=nil; killLootDraw(c)
        if PromptConns[c] then
            for _,conn in ipairs(PromptConns[c]) do pcall(function() conn:Disconnect() end) end
            PromptConns[c]=nil
        end
    end
end
local CONTAINER_SCAN_ROOTS = {"Containers","Map","World","Level","Props","Loot","Objects","Interactables"}
local function isLootContainer(obj)
    if not obj:IsA("Model") and not obj:IsA("BasePart") then return false end
    if obj:GetAttribute("CanSpawnLoot")~=nil then return true end
    local lo = obj.Name:lower()
    local KNOWN = {
        "military box","military crate","med bag","medical bag","satchel bag","kgb satchel",
        "sports bag","shipping crate","abpopa box","abpopa crate","grenade crate",
        "filing cabinet","cash register","fridge","safe","toolbox",
        "modification station","modification bench","hidden cache",
    }
    for _,k in ipairs(KNOWN) do if lo:find(k,1,true) then return true end end
    if obj:FindFirstChild("Inventory") then return true end
    return false
end
local function scanContainerFolder(folder, newCache, maxD)
    if not folder then return end
    for _,c in ipairs(folder:GetChildren()) do
        if OpenedContainers[c] then continue end
        if not isLootContainer(c) then
            if c:IsA("Folder") or c:IsA("Model") then scanContainerFolder(c,newCache,maxD) end
            continue
        end
        pcall(watchContainer, c)
        if CONFIG.RemoveWhenOpened then
            if c:GetAttribute("CanSpawnLoot")==false or c:GetAttribute("IsOpened")==true then
                OpenedContainers[c]=true; killLootDraw(c); continue
            end
        end
        local pos = getPos(c); if not pos then continue end
        local d = distM(pos, LP.Character and LP.Character:GetPivot().Position or pos)
        if d > maxD then continue end
        local cname = cleanName(c:GetAttribute("DisplayName"), c.Name)
        local cat = containerCategory(cname)
        if cat=="military" and not CONFIG.ShowMilitary then continue end
        if cat=="medical" and not CONFIG.ShowMedical then continue end
        if cat=="hidden" and not CONFIG.ShowHidden then continue end
        if cat=="other" and not CONFIG.ShowOther then continue end
        newCache[c] = {pos=pos, col=CAT_COLOR[cat], ltype="container", cat=cat, dist=d, distStr=d.."st"}
    end
end
local function updateLootCache()
    local newCache = {}
    local maxD = CONFIG.LootMaxDist
    if CONFIG.ShowContainers then
        for _,rootName in ipairs(CONTAINER_SCAN_ROOTS) do
            scanContainerFolder(Workspace:FindFirstChild(rootName), newCache, maxD)
        end
    end
    if CONFIG.ShowCorpses then
        for _,obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") and obj.Name:lower():find("corpse") then
                local pos = getPos(obj); if not pos then continue end
                local d = distM(pos, LP.Character and LP.Character:GetPivot().Position or pos)
                if d <= maxD then
                    watchCorpseInv(obj)
                    newCache[obj] = {pos=pos, col=CONFIG.ColCorpse, ltype="corpse", dist=d, distStr=d.."st"}
                end
            end
        end
    end
    if CONFIG.ShowDrops then
        for _,obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") and (obj.Name:lower():find("drop") or obj.Name:lower():find("loot")) then
                local pos = getPos(obj); if not pos then continue end
                local d = distM(pos, LP.Character and LP.Character:GetPivot().Position or pos)
                if d <= maxD then
                    newCache[obj] = {pos=pos, col=CONFIG.ColDrop, ltype="drop", dist=d, distStr=d.."st"}
                end
            end
        end
    end
    if CONFIG.ShowExits then
        for _,obj in ipairs(Workspace:GetDescendants()) do
            if obj.Name:lower():find("exit") or obj.Name:lower():find("extraction") then
                local pos = getPos(obj); if not pos then continue end
                local d = distM(pos, LP.Character and LP.Character:GetPivot().Position or pos)
                if d <= maxD then
                    newCache[obj] = {pos=pos, col=CONFIG.ColExit, ltype="exit", dist=d, distStr=d.."st"}
                end
            end
        end
    end
    LootCache = newCache
    killLootDrawDead()
end

local function drawLoot()
    if not CONFIG.LootEnabled then
        for obj in pairs(LootDraw) do killLootDraw(obj) end
        return
    end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local myPos = LP.Character and LP.Character:GetPivot().Position
    if not myPos then return end

    local count = 0
    for obj, data in pairs(LootCache) do
        if count >= CONFIG.MaxLootVisible then break end
        count = count + 1

        local sp, on = w2s(data.pos)
        if not on or not sp then
            local d = LootDraw[obj]; if d then hide_e(d.circle); hide_e(d.lbl); if d.line then hide_e(d.line) end end
            continue
        end

        local d = LootDraw[obj]
        if not d then
            d = {
                circle = mkCircle_L(data.col, CONFIG.LootDotRadius, true, 0.5),
                lbl = mkText_L("", data.col, Vector2.new(0,0), CONFIG.LootTextNear, 0),
                line = CONFIG.ShowLootLines and mkLine_L(data.col, 1, 0.5) or nil,
            }
            LootDraw[obj] = d
        end

        local dist = data.dist
        local fade = math.clamp(1 - (dist / CONFIG.LootMaxDist), 0, 1)
        local textSz = CONFIG.LootTextFar + (CONFIG.LootTextNear - CONFIG.LootTextFar) * fade
        local label = data.ltype=="container" and (data.cat:sub(1,1):upper()..data.cat:sub(2).." "..data.distStr) or (data.ltype:sub(1,1):upper()..data.ltype:sub(2).." "..data.distStr)
        if data.ltype=="exit" then label = "EXIT "..data.distStr end
        if data.ltype=="quest" then label = "QUEST "..data.distStr end

        setCircle(d.circle, sp, data.col, CONFIG.LootDotRadius, 0.5)
        setT_L(d.lbl, label, data.col, Vector2.new(sp.X, sp.Y - 12), textSz, 0)
        if d.line then
            local screenCenter = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y)
            setLine_L(d.line, screenCenter, sp, data.col, 0.5)
        end
    end
end

-- ========== RADAR (from projections.lua) ==========
local RadarFrame = Drawing.new("Square")
RadarFrame.Visible = false
RadarFrame.Filled = true
RadarFrame.Color = Color3.new(0,0,0)
RadarFrame.Transparency = 0.5
local RadarBorder = Drawing.new("Square")
RadarBorder.Visible = false
RadarBorder.Filled = false
RadarBorder.Thickness = 2
RadarBorder.Color = CONFIG.ColRadar
local RadarDots = {}

local function updateRadar()
    if not CONFIG.RadarOn then
        RadarFrame.Visible=false; RadarBorder.Visible=false
        for _,dot in pairs(RadarDots) do dot.Visible=false end
        return
    end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local vp = cam.ViewportSize
    local size = CONFIG.RadarSize
    local px, py
    if CONFIG.RadarPos=="TopRight" then px, py = vp.X-size-10, 10
    elseif CONFIG.RadarPos=="TopLeft" then px, py = 10, 10
    elseif CONFIG.RadarPos=="BottomRight" then px, py = vp.X-size-10, vp.Y-size-10
    else px, py = 10, vp.Y-size-10 end

    RadarFrame.Size=Vector2.new(size,size); RadarFrame.Position=Vector2.new(px,py); RadarFrame.Visible=true
    RadarBorder.Size=Vector2.new(size,size); RadarBorder.Position=Vector2.new(px,py); RadarBorder.Visible=true

    local center = Vector2.new(px+size/2, py+size/2)
    local myChar = LP.Character
    local myPos = myChar and myChar:GetPivot().Position
    if not myPos then return end

    local allTargets = {}
    for _,p in pairs(Players:GetPlayers()) do
        if p~=LP and p.Character then
            local root = p.Character:FindFirstChild("HumanoidRootPart")
            if root then table.insert(allTargets, {pos=root.Position, isPlayer=true}) end
        end
    end
    for obj,data in pairs(LootCache) do
        if data.ltype=="container" or data.ltype=="corpse" then
            table.insert(allTargets, {pos=data.pos, isPlayer=false})
        end
    end

    for i,dot in pairs(RadarDots) do dot.Visible=false end
    local idx = 1
    for _,t in ipairs(allTargets) do
        local rel = t.pos - myPos
        local dist = rel.Magnitude
        if dist <= CONFIG.RadarRange then
            local angle = math.atan2(rel.Z, rel.X)
            local rx = center.X + math.cos(angle) * (dist/CONFIG.RadarRange) * (size/2-5)
            local ry = center.Y + math.sin(angle) * (dist/CONFIG.RadarRange) * (size/2-5)
            local dot = RadarDots[idx]
            if not dot then
                dot = Drawing.new("Circle"); dot.Filled=true; dot.NumSides=8; dot.Radius=3
                RadarDots[idx]=dot
            end
            dot.Position=Vector2.new(rx,ry)
            dot.Color = t.isPlayer and Color3.fromRGB(255,60,60) or CONFIG.ColRadar
            dot.Visible=true
            idx = idx + 1
        end
    end
end

-- ========== AIMBOT (from projections.lua) ==========
local FOVCircle = Drawing.new("Circle")
FOVCircle.Visible=false
FOVCircle.Filled=false
FOVCircle.Thickness=1
FOVCircle.Color=CONFIG.ColFOV
local aimTarget = nil
local aimLockTime = 0

local function getClosestTarget()
    local cam = Workspace.CurrentCamera
    if not cam then return nil end
    local center = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
    local best, bestDist = nil, CONFIG.AimFOV
    for _,p in pairs(Players:GetPlayers()) do
        if p~=LP and p.Character and CONFIG.AimPlayers then
            local part = p.Character:FindFirstChild(CONFIG.AimPart)
            if part then
                local sp, on = w2s(part.Position)
                if on then
                    local d = (Vector2.new(sp.X,sp.Y)-center).Magnitude
                    if d < bestDist then bestDist=d; best=part end
                end
            end
        end
    end
    if CONFIG.AimNPCs then
        for char in pairs(Drawings) do
            if not Drawings[char].IsPlayer and char:FindFirstChild(CONFIG.AimPart) then
                local part = char:FindFirstChild(CONFIG.AimPart)
                local sp, on = w2s(part.Position)
                if on then
                    local d = (Vector2.new(sp.X,sp.Y)-center).Magnitude
                    if d < bestDist then bestDist=d; best=part end
                end
            end
        end
    end
    return best
end

local function updateAimbot()
    if not CONFIG.AimOn then
        FOVCircle.Visible=false
        aimTarget=nil
        return
    end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    FOVCircle.Position=Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
    FOVCircle.Radius=CONFIG.AimFOV/2
    FOVCircle.Visible=CONFIG.ShowFOVCircle

    if UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
        if not aimTarget or tick()-aimLockTime > CONFIG.AimLockDuration then
            aimTarget = getClosestTarget()
            aimLockTime = tick()
        end
        if aimTarget and aimTarget.Parent then
            local targetPos = aimTarget.Position
            if CONFIG.AimPrediction then
                local vel = aimTarget.Velocity
                targetPos = targetPos + vel * CONFIG.AimPredictMult
            end
            local currentCF = cam.CFrame
            local targetCF = CFrame.lookAt(currentCF.Position, targetPos)
            cam.CFrame = currentCF:Lerp(targetCF, math.clamp(CONFIG.AimSpeed / CONFIG.AimSmoothing, 0, 1))
        end
    else
        aimTarget=nil
    end
end

-- ========== HITMARKER (from projections.lua) ==========
local hitmarker = Drawing.new("Line")
hitmarker.Visible=false
local hitmarker2 = Drawing.new("Line")
hitmarker2.Visible=false
local hitmarkerTime = 0
local function showHitmarker()
    if not CONFIG.ShowHitmarker then return end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local c = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
    hitmarker.From=c-Vector2.new(CONFIG.HitmarkerSize,CONFIG.HitmarkerSize)
    hitmarker.To=c+Vector2.new(CONFIG.HitmarkerSize,CONFIG.HitmarkerSize)
    hitmarker2.From=c-Vector2.new(CONFIG.HitmarkerSize,-CONFIG.HitmarkerSize)
    hitmarker2.To=c+Vector2.new(CONFIG.HitmarkerSize,-CONFIG.HitmarkerSize)
    hitmarker.Color=CONFIG.ColHitmarker; hitmarker2.Color=CONFIG.ColHitmarker
    hitmarker.Visible=true; hitmarker2.Visible=true
    hitmarkerTime=tick()
end

-- ========== VISUALS (from projections.lua) ==========
local function applyVisuals()
    if CONFIG.NoGrass then
        pcall(function()
            for _,v in ipairs(Workspace:GetDescendants()) do
                if v:IsA("BasePart") and v.Material==Enum.Material.Grass then v.Transparency=1 end
            end
        end)
    end
    if CONFIG.Fullbright then
        Lighting.Ambient=Color3.fromRGB(200,200,200)
        Lighting.OutdoorAmbient=Color3.fromRGB(200,200,200)
    end
    if CONFIG.NightMode then
        Lighting.Ambient=Color3.fromRGB(0,0,0)
        Lighting.OutdoorAmbient=Color3.fromRGB(0,0,0)
    end
    if CONFIG.NoFog then
        Lighting.FogEnd=1e9
        Lighting.FogStart=1e9
    end
end

-- ========== RAYFIELD GUI ==========
local Window = Rayfield:CreateWindow({
    Name = "Project Delta — OLLIE ESP + Loot",
    LoadingTitle = "olliE's bench",
    LoadingSubtitle = "Pure Merge",
    ConfigurationSaving = {Enabled=true, FolderName="DeltaESP", FileName="config"},
    Discord = {Enabled=false},
    KeySystem = false
})

local ESPTab = Window:CreateTab("ESP", 4483362458)
local LootTab = Window:CreateTab("Loot", 4483362458)
local CombatTab = Window:CreateTab("Combat", 4483362458)
local SettingsTab = Window:CreateTab("Settings", 4483362458)

-- ESP Tab (Наш кастом)
ESPTab:CreateSection("General")
ESPTab:CreateToggle({Name="Enable ESP", CurrentValue=false, Flag="ESP_Enabled", Callback=function(s) CONFIG.ESP_Enabled=s; if s then refreshTargets() else clearAllESP() end end})
ESPTab:CreateSection("Targets")
ESPTab:CreateToggle({Name="Players", CurrentValue=true, Flag="Show_Players", Callback=function(s) CONFIG.ShowPlayers=s; if CONFIG.ESP_Enabled then refreshTargets() end end})
ESPTab:CreateToggle({Name="Hostile NPCs Only", CurrentValue=true, Flag="Show_NPCs", Callback=function(s) CONFIG.ShowNPCs=s; if CONFIG.ESP_Enabled then refreshTargets() end end})
ESPTab:CreateSection("Visuals")
ESPTab:CreateToggle({Name="Box", CurrentValue=true, Flag="Show_Box", Callback=function(s) CONFIG.ShowBox=s end})
ESPTab:CreateToggle({Name="Line", CurrentValue=true, Flag="Show_Line", Callback=function(s) CONFIG.ShowLine=s end})
ESPTab:CreateToggle({Name="Name", CurrentValue=true, Flag="Show_Name", Callback=function(s) CONFIG.ShowName=s end})
ESPTab:CreateToggle({Name="Distance", CurrentValue=true, Flag="Show_Distance", Callback=function(s) CONFIG.ShowDistance=s end})
ESPTab:CreateToggle({Name="Health", CurrentValue=true, Flag="Show_Health", Callback=function(s) CONFIG.ShowHealth=s end})
ESPTab:CreateSection("Box Scaling")
ESPTab:CreateToggle({Name="Dynamic Box Size", CurrentValue=true, Flag="Box_Scaling", Callback=function(s) CONFIG.BoxScaling=s end})
ESPTab:CreateSlider({Name="Base Box Width", Range={20,100}, Increment=5, CurrentValue=40, Flag="Base_Box_W", Callback=function(v) CONFIG.BaseBoxWidth=v end})
ESPTab:CreateSlider({Name="Base Box Height", Range={30,150}, Increment=5, CurrentValue=70, Flag="Base_Box_H", Callback=function(v) CONFIG.BaseBoxHeight=v end})
ESPTab:CreateSection("Name Background")
ESPTab:CreateToggle({Name="Show Background", CurrentValue=true, Flag="Name_BG", Callback=function(s) CONFIG.NameBackground=s end})
ESPTab:CreateSlider({Name="Background Transparency", Range={0,1}, Increment=0.05, CurrentValue=0.5, Flag="Name_BG_Transparency", Callback=function(v) CONFIG.NameBgTransparency=v end})
ESPTab:CreateSlider({Name="Background Padding", Range={0,10}, Increment=1, CurrentValue=3, Flag="Name_BG_Padding", Callback=function(v) CONFIG.NameBgPadding=v end})
ESPTab:CreateSection("Player Color")
ESPTab:CreateColorPicker({Name="Player Color", Color=CONFIG.PlayerColor, Flag="Player_Color", Callback=function(c) CONFIG.PlayerColor=c end})
ESPTab:CreateToggle({Name="Player RGB", CurrentValue=false, Flag="Player_RGB", Callback=function(s) CONFIG.PlayerRGB=s end})
ESPTab:CreateSlider({Name="Player RGB Speed", Range={0.1,5}, Increment=0.1, CurrentValue=1, Flag="Player_RGB_Speed", Callback=function(v) CONFIG.PlayerRGBSpeed=v end})
ESPTab:CreateSection("NPC Color")
ESPTab:CreateColorPicker({Name="NPC Color", Color=CONFIG.NPCColor, Flag="NPC_Color", Callback=function(c) CONFIG.NPCColor=c end})
ESPTab:CreateToggle({Name="NPC RGB", CurrentValue=false, Flag="NPC_RGB", Callback=function(s) CONFIG.NPCRGB=s end})
ESPTab:CreateSlider({Name="NPC RGB Speed", Range={0.1,5}, Increment=0.1, CurrentValue=1, Flag="NPC_RGB_Speed", Callback=function(v) CONFIG.NPCRGBSpeed=v end})
ESPTab:CreateSlider({Name="Max Distance", Range={100,10000}, Increment=100, Suffix="studs", CurrentValue=5000, Flag="Max_Distance", Callback=function(v) CONFIG.MaxDistance=v end})

-- Loot Tab (Из projections.lua)
LootTab:CreateSection("General")
LootTab:CreateToggle({Name="Enable Loot ESP", CurrentValue=true, Flag="Loot_Enabled", Callback=function(s) CONFIG.LootEnabled=s end})
LootTab:CreateSlider({Name="Loot Max Distance", Range={50,1000}, Increment=10, Suffix="studs", CurrentValue=300, Flag="Loot_MaxDist", Callback=function(v) CONFIG.LootMaxDist=v end})
LootTab:CreateSection("Filters")
LootTab:CreateToggle({Name="Containers", CurrentValue=true, Flag="Show_Containers", Callback=function(s) CONFIG.ShowContainers=s end})
LootTab:CreateToggle({Name="Corpses", CurrentValue=true, Flag="Show_Corpses", Callback=function(s) CONFIG.ShowCorpses=s end})
LootTab:CreateToggle({Name="Drops", CurrentValue=true, Flag="Show_Drops", Callback=function(s) CONFIG.ShowDrops=s end})
LootTab:CreateToggle({Name="Exits", CurrentValue=true, Flag="Show_Exits", Callback=function(s) CONFIG.ShowExits=s end})
LootTab:CreateToggle({Name="Quests", CurrentValue=true, Flag="Show_Quests", Callback=function(s) CONFIG.ShowQuests=s end})
LootTab:CreateToggle({Name="Military", CurrentValue=true, Flag="Show_Military", Callback=function(s) CONFIG.ShowMilitary=s end})
LootTab:CreateToggle({Name="Medical", CurrentValue=true, Flag="Show_Medical", Callback=function(s) CONFIG.ShowMedical=s end})
LootTab:CreateToggle({Name="Hidden", CurrentValue=true, Flag="Show_Hidden", Callback=function(s) CONFIG.ShowHidden=s end})
LootTab:CreateToggle({Name="Other", CurrentValue=true, Flag="Show_Other", Callback=function(s) CONFIG.ShowOther=s end})
LootTab:CreateToggle({Name="Remove When Opened", CurrentValue=true, Flag="Remove_When_Opened", Callback=function(s) CONFIG.RemoveWhenOpened=s end})
LootTab:CreateToggle({Name="Show Loot Lines", CurrentValue=false, Flag="Show_Loot_Lines", Callback=function(s) CONFIG.ShowLootLines=s end})

-- Combat Tab (Из projections.lua)
CombatTab:CreateSection("Aimbot")
CombatTab:CreateToggle({Name="Enable Aimbot", CurrentValue=false, Flag="Aim_On", Callback=function(s) CONFIG.AimOn=s end})
CombatTab:CreateSlider({Name="FOV", Range={30,360}, Increment=10, CurrentValue=120, Flag="Aim_FOV", Callback=function(v) CONFIG.AimFOV=v end})
CombatTab:CreateSlider({Name="Smoothing", Range={1,20}, Increment=1, CurrentValue=6, Flag="Aim_Smoothing", Callback=function(v) CONFIG.AimSmoothing=v end})
CombatTab:CreateToggle({Name="Target Players", CurrentValue=true, Flag="Aim_Players", Callback=function(s) CONFIG.AimPlayers=s end})
CombatTab:CreateToggle({Name="Target NPCs", CurrentValue=false, Flag="Aim_NPCs", Callback=function(s) CONFIG.AimNPCs=s end})
CombatTab:CreateToggle({Name="Prediction", CurrentValue=true, Flag="Aim_Prediction", Callback=function(s) CONFIG.AimPrediction=s end})
CombatTab:CreateToggle({Name="Show FOV Circle", CurrentValue=true, Flag="Show_FOV", Callback=function(s) CONFIG.ShowFOVCircle=s end})
CombatTab:CreateSection("Hitmarker")
CombatTab:CreateToggle({Name="Show Hitmarker", CurrentValue=true, Flag="Show_Hitmarker", Callback=function(s) CONFIG.ShowHitmarker=s end})
CombatTab:CreateToggle({Name="Show Hitsound", CurrentValue=true, Flag="Show_Hitsound", Callback=function(s) CONFIG.ShowHitsound=s end})
CombatTab:CreateSection("Radar")
CombatTab:CreateToggle({Name="Enable Radar", CurrentValue=true, Flag="Radar_On", Callback=function(s) CONFIG.RadarOn=s end})
CombatTab:CreateSlider({Name="Radar Size", Range={80,300}, Increment=10, CurrentValue=160, Flag="Radar_Size", Callback=function(v) CONFIG.RadarSize=v end})
CombatTab:CreateSlider({Name="Radar Range", Range={100,1000}, Increment=50, CurrentValue=350, Flag="Radar_Range", Callback=function(v) CONFIG.RadarRange=v end})

-- Settings Tab (Из projections.lua)
SettingsTab:CreateSection("Visuals")
SettingsTab:CreateToggle({Name="No Grass", CurrentValue=false, Flag="No_Grass", Callback=function(s) CONFIG.NoGrass=s; applyVisuals() end})
SettingsTab:CreateToggle({Name="Fullbright", CurrentValue=false, Flag="Fullbright", Callback=function(s) CONFIG.Fullbright=s; applyVisuals() end})
SettingsTab:CreateToggle({Name="Night Mode", CurrentValue=false, Flag="Night_Mode", Callback=function(s) CONFIG.NightMode=s; applyVisuals() end})
SettingsTab:CreateToggle({Name="No Fog", CurrentValue=false, Flag="No_Fog", Callback=function(s) CONFIG.NoFog=s; applyVisuals() end})

-- ========== MAIN LOOP ==========
local renderConn
renderConn = RunService.RenderStepped:Connect(function(dt)
    if CONFIG.ESP_Enabled then safe(updateESP) end
    if CONFIG.LootEnabled then safe(drawLoot) end
    if CONFIG.RadarOn then safe(updateRadar) end
    if CONFIG.AimOn then safe(updateAimbot) end
    if tick()-hitmarkerTime > CONFIG.HitmarkerTime and hitmarker.Visible then
        hitmarker.Visible=false; hitmarker2.Visible=false
    end
end)

task.spawn(function()
    while task.wait(2) do
        if CONFIG.LootEnabled then safe(updateLootCache) end
        safe(cleanWatchedContainers)
    end
end)

LP.OnTeleport:Connect(function()
    safe(function()
        clearAllESP()
        for obj in pairs(LootDraw) do killLootDraw(obj) end
        if renderConn then renderConn:Disconnect() end
    end)
end)

Rayfield:Notify({
    Title = "ESP + Loot Loaded",
    Content = "Pure merge ready.",
    Duration = 4.5
})
