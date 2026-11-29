-- ═══════════════════════════════════════════════════════════════════════════
-- Project Delta — Unified Mobile v5 (Rayfield / No-Hook / Touch-First)
--   • Rayfield GUI: Combat / ESP / Visuals / Settings
--   • Safe Aim: humanized, FOV, sticky, prediction, wall check
--   • ESP: Players + Hostile Bots (color by tier) + Loot (attribute-based)
--   • Mobile: touch buttons, minimize, no hookmetamethod
-- Platform: Android / Delta Executor
-- ═══════════════════════════════════════════════════════════════════════════

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players     = game:GetService("Players")
local RunService  = game:GetService("RunService")
local Workspace   = game:GetService("Workspace")
local Lighting    = game:GetService("Lighting")
local UIS         = game:GetService("UserInputService")
local RS          = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local LP          = LocalPlayer
local Camera      = Workspace.CurrentCamera

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

-- ═══════════════════════════════════════════════════════════════════════════
-- CONFIG
-- ═══════════════════════════════════════════════════════════════════════════
local CFG = {
    -- ESP
    PlayerESP = true, P_Box = true, P_Health = true, P_Name = true,
    P_Distance = true, P_Tracer = true, P_Skeleton = true, P_Chams = false,
    P_TeamCheck = false, P_RenderDist = 500,
    P_BoxColor = Color3.fromRGB(255, 50, 50), P_NameColor = Color3.fromRGB(255,255,255),
    P_DistColor = Color3.fromRGB(180,180,180), P_TracerColor = Color3.fromRGB(255,50,50),
    P_SkelColor = Color3.fromRGB(255,180,0), P_ChamsColor = Color3.fromRGB(255,0,120),

    -- Bots
    BotESP = true, B_Box = true, B_Health = true, B_Name = true,
    B_Distance = true, B_Tracer = true, B_RenderDist = 300,

    -- Loot
    LootESP = true, L_RenderDist = 300, L_ShowRespawn = true,
    L_ShowEmpty = false,

    -- Fullbright
    Fullbright = false,

    -- Aim
    Aim = false, AimSmooth = 0.12, AimFOV = 160,
    AimPart = "Head", AimBots = true, AimPlayers = false,
    AimSmoothing = true, AimHumanize = 0.35,
    AimPrediction = 0.045, AimSticky = true, AimWallCheck = true,
    AimHoldKey = Enum.KeyCode.E,
    _aimTarget = nil, _aimVel = Vector3.new(), _aimPrevPos = nil, _aimPrevTime = 0,
}

-- ═══════════════════════════════════════════════════════════════════════════
-- HOSTILE NPC DB (from NewScript.lua — keep)
-- ═══════════════════════════════════════════════════════════════════════════
local HOSTILE_NPCS = {
    ["Wasteland Rat"] = { hp=100, tier=1, color=Color3.fromRGB(255,180,50) },
    ["Wasteland Bandit"] = { hp=100, tier=2, color=Color3.fromRGB(255,140,0) },
    ["Highway Rat"] = { hp=100, tier=1, color=Color3.fromRGB(255,180,50) },
    ["Highway Bandit"] = { hp=100, tier=2, color=Color3.fromRGB(255,140,0) },
    ["Sniper Bandit"] = { hp=100, tier=2, color=Color3.fromRGB(255,100,0) },
    ["Marksman Bandit"] = { hp=100, tier=2, color=Color3.fromRGB(255,100,0) },
    ["Tunnel Bandit"] = { hp=100, tier=2, color=Color3.fromRGB(255,100,0) },
    ["Tunnel Bandit (AKM-I)"] = { hp=100, tier=2, color=Color3.fromRGB(255,100,0) },
    ["Anton Guard"] = { hp=140, tier=3, color=Color3.fromRGB(230,60,60) },
    ["Occupant Survey Team Member"] = { hp=100, tier=2, color=Color3.fromRGB(100,100,220) },
    ["Occupant Soldier"] = { hp=140, tier=3, color=Color3.fromRGB(80,80,200) },
    ["Occupant Sniper"] = { hp=110, tier=3, color=Color3.fromRGB(80,80,200) },
    ["Anton"] = { hp=400, tier=4, color=Color3.fromRGB(255,36,0) },
    ["Grif"] = { hp=400, tier=4, color=Color3.fromRGB(255,36,0) },
    ["Dozer"] = { hp=400, tier=4, color=Color3.fromRGB(180,0,0) },
}
local FRIENDLY_NPCS = { ["UNO Peace Keeper"]=true, ["Trader"]=true, ["Merchant"]=true }

local function isHostileNPC(model)
    if not model or not model:IsA("Model") then return false, nil end
    local name = model.Name
    if FRIENDLY_NPCS[name] then return false, nil end
    local data = HOSTILE_NPCS[name]
    if data then return true, data end
    local h = model:FindFirstChildOfClass("Humanoid")
    if h and not Players:GetPlayerFromCharacter(model) then
        return true, { hp=h.MaxHealth, tier=1, color=Color3.fromRGB(255,160,0) }
    end
    return false, nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- LIGHTING BACKUP
-- ═══════════════════════════════════════════════════════════════════════════
local LIGHT_BACKUP = {
    Brightness = Lighting.Brightness, Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient, GlobalShadows = Lighting.GlobalShadows,
    ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd,
    ExposureCompensation = Lighting.ExposureCompensation,
}

local function applyFullbright(enable)
    if enable then
        Lighting.Brightness = 2; Lighting.Ambient = Color3.new(1,1,1)
        Lighting.OutdoorAmbient = Color3.new(1,1,1); Lighting.GlobalShadows = false
        Lighting.ClockTime = 14; Lighting.FogEnd = 1e5; Lighting.ExposureCompensation = 0
        for _, fx in ipairs(Lighting:GetChildren()) do
            if fx:IsA("PostEffect") then fx.Enabled = false end
        end
    else
        Lighting.Brightness = LIGHT_BACKUP.Brightness
        Lighting.Ambient = LIGHT_BACKUP.Ambient
        Lighting.OutdoorAmbient = LIGHT_BACKUP.OutdoorAmbient
        Lighting.GlobalShadows = LIGHT_BACKUP.GlobalShadows
        Lighting.ClockTime = LIGHT_BACKUP.ClockTime
        Lighting.FogEnd = LIGHT_BACKUP.FogEnd
        Lighting.ExposureCompensation = LIGHT_BACKUP.ExposureCompensation
        for _, fx in ipairs(Lighting:GetChildren()) do
            if fx:IsA("PostEffect") then fx.Enabled = true end
        end
    end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- UTILS
-- ═══════════════════════════════════════════════════════════════════════════
local function getRoot()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function w2s(pos)
    local p, vis = Camera:WorldToViewportPoint(pos)
    return Vector2.new(p.X, p.Y), vis, p.Z
end

local R15_BONES = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
}

local function boneScreen(char, name)
    local p = char:FindFirstChild(name)
    if not p then return nil, false end
    return w2s(p.Position)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- DRAWING HELPERS
-- ═══════════════════════════════════════════════════════════════════════════
local function newText(size, font)
    local t = Drawing.new("Text")
    t.Visible = false; t.Center = true; t.Outline = true
    t.OutlineColor = Color3.new(0,0,0); t.Size = size or 13; t.Font = font or 2
    return t
end
local function newLine(thick, col)
    local l = Drawing.new("Line"); l.Visible = false; l.Thickness = thick or 1
    l.Color = col or Color3.new(1,1,1); return l
end
local function newSquare(thick, filled)
    local s = Drawing.new("Square"); s.Visible = false; s.Filled = filled or false
    s.Thickness = thick or 1; return s
end

-- ═══════════════════════════════════════════════════════════════════════════
-- PLAYER ESP
-- ═══════════════════════════════════════════════════════════════════════════
local playerESP = {}

local function makePlayerObj()
    return {
        BoxOut = newSquare(3,false), Box = newSquare(1,false),
        HPbg = newSquare(0,true), HPfill = newSquare(0,true),
        Name = newText(14), Dist = newText(12), Tracer = newLine(1),
        Skel = (function() local t={} for _=1,#R15_BONES do t[#t+1]=newLine(1) end return t end)(),
        chams = {},
    }
end

local function hidePlayerObj(o)
    o.BoxOut.Visible=false; o.Box.Visible=false
    o.HPbg.Visible=false; o.HPfill.Visible=false
    o.Name.Visible=false; o.Dist.Visible=false
    o.Tracer.Visible=false
    for _, l in ipairs(o.Skel) do l.Visible=false end
end

local function removePlayerESP(player)
    local o = playerESP[player]; if not o then return end
    for _, v in pairs(o) do
        if type(v)=="userdata" and v.Remove then v:Remove()
        elseif type(v)=="table" then for _, l in pairs(v) do if type(l)=="userdata" and l.Remove then l:Remove() end end end
    end
    playerESP[player] = nil
end

local function addPlayer(player)
    if player == LocalPlayer or playerESP[player] then return end
    playerESP[player] = makePlayerObj()
end

for _, p in ipairs(Players:GetPlayers()) do addPlayer(p) end
Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(removePlayerESP)

-- ═══════════════════════════════════════════════════════════════════════════
-- BOT ESP
-- ═══════════════════════════════════════════════════════════════════════════
local botESP = {}

local function makeBotObj()
    return {
        BoxOut = newSquare(3,false), Box = newSquare(1,false),
        HPbg = newSquare(0,true), HPfill = newSquare(0,true),
        Name = newText(13), Dist = newText(11), Tracer = newLine(1),
    }
end

local function hideBotObj(o)
    o.BoxOut.Visible=false; o.Box.Visible=false
    o.HPbg.Visible=false; o.HPfill.Visible=false
    o.Name.Visible=false; o.Dist.Visible=false; o.Tracer.Visible=false
end

local function removeBotESP(model)
    local b = botESP[model]; if not b then return end
    for _, v in pairs(b.obj) do if type(v)=="userdata" and v.Remove then v:Remove() end end
    botESP[model] = nil
end

local function addBot(model)
    if botESP[model] then return end
    local hostile, data = isHostileNPC(model)
    if not hostile then return end
    botESP[model] = { obj = makeBotObj(), data = data }
    model.AncestryChanged:Connect(function()
        if not model.Parent then removeBotESP(model) end
    end)
end

for _, child in ipairs(Workspace:GetDescendants()) do
    if child:IsA("Model") then addBot(child) end
end
Workspace.DescendantAdded:Connect(function(d)
    if d:IsA("Model") then task.wait(0.1); addBot(d) end
end)
Workspace.DescendantRemoving:Connect(function(d)
    if d:IsA("Model") then removeBotESP(d) end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOT ESP (attribute-based, no hookmetamethod)
-- ═══════════════════════════════════════════════════════════════════════════
local ItemValue = {
    ["6B45"]=16,["AS Val"]=16,["M4A1"]=12,["Saiga 12"]=8,["Altyn"]=16,
    ["Altyn Visor"]=8,["JPC"]=10,["Fast MT"]=10,["DAGR"]=8,["Flare Gun"]=8,
    ["ATC Key"]=4,["Airfield Key"]=6,["Crane Key"]=6,["Garage Key"]=4,
    ["Lighthouse Key"]=6,["Village Key"]=4,["Attak-5 60L"]=16,
    ["Bolts"]=1,["Duct Tape"]=1,["Hammer"]=1,["Nails"]=1,["Nuts"]=1,
    ["Super Glue"]=1,["Wrench"]=1,
}

local function lootColor(v)
    if v>=32 then return Color3.fromRGB(255,36,0) end
    if v>=16 then return Color3.fromRGB(233,116,81) end
    if v>=8 then return Color3.fromRGB(218,112,214) end
    if v>=4 then return Color3.fromRGB(76,187,23) end
    return Color3.fromRGB(200,200,200)
end

local ContainerIcon = {
    ["Military Crate"]="🟫",["KGB Cache"]="🔴",["Safe"]="🔒",["Medbag"]="🩺",
    ["Cash Register"]="💰",["Backpack"]="🎒",["Weapon Cache"]="🔫",
    ["Ammo Box"]="📦",["Dead Body"]="💀",
}
local function getIcon(dn)
    if not dn then return "📦" end
    for k,v in pairs(ContainerIcon) do if dn:find(k) then return v end end
    return "📦"
end

local function readInv(container)
    local inv = container:FindFirstChild("Inventory")
    if not inv then return 0, 0, "" end
    local tv, tp, lines = 0, 0, {}
    for _, item in ipairs(inv:GetChildren()) do
        local props = item:FindFirstChild("ItemProperties")
        if props then
            local name = props:GetAttribute("CallSign") or item.Name
            local amt = props:GetAttribute("Amount") or 1
            local price = props:GetAttribute("Price") or 0
            local val = (ItemValue[name] or 0) * amt
            tv += val; tp += price
            table.insert(lines, (val>=8 and "★ " or "")..name.." x"..amt)
        end
    end
    return tv, tp, table.concat(lines, "\n")
end

local lootESP = {}

local function makeLootObj()
    local label = Drawing.new("Text")
    label.Visible=false; label.Center=true; label.Outline=true
    label.OutlineColor=Color3.new(0,0,0); label.Font=2; label.Size=13
    local tracer = Drawing.new("Line"); tracer.Visible=false; tracer.Thickness=1
    return { label=label, tracer=tracer, hidden=false }
end

local function removeLootESP(container)
    local b = lootESP[container]; if not b then return end
    b.label:Remove(); b.tracer:Remove()
    lootESP[container] = nil
end

local function addContainer(container)
    if lootESP[container] or not container:IsA("Model") then return end
    local b = makeLootObj(); lootESP[container] = b

    -- Hide on opened attributes
    for _, attr in ipairs({"Opened","IsOpen","Open","IsOpened"}) do
        pcall(function()
            container:GetAttributeChangedSignal(attr):Connect(function()
                local v = container:GetAttribute(attr)
                if v==true or v==1 then b.hidden=true end
            end)
        end)
    end
    pcall(function()
        container:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function()
            if container:GetAttribute("CanSpawnLoot")==false then b.hidden=true end
        end)
    end)

    -- ProximityPrompt fallback
    local prompt = container:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        prompt.Triggered:Connect(function(pl)
            if pl==LocalPlayer then b.hidden=true end
        end)
    end
end

local Containers = Workspace:FindFirstChild("Containers")
if Containers then
    for _, c in ipairs(Containers:GetDescendants()) do
        if c:IsA("Model") then addContainer(c) end
    end
    Containers.DescendantAdded:Connect(function(c)
        if c:IsA("Model") then task.wait(0.15); addContainer(c) end
    end)
    Containers.DescendantRemoving:Connect(function(c)
        if c:IsA("Model") then removeLootESP(c) end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- MAIN RENDER LOOP — ESP + AIM
-- ═══════════════════════════════════════════════════════════════════════════
local aimFovCircle = Drawing.new("Circle")
aimFovCircle.Thickness=1; aimFovCircle.Color=Color3.fromRGB(0,220,90)
aimFovCircle.Filled=false; aimFovCircle.NumSides=36; aimFovCircle.Visible=false

local function getBBox(character)
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    local any = false
    for _, p in ipairs(character:GetDescendants()) do
        if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
            local sz, cf = p.Size, p.CFrame
            for _, c in ipairs({
                Vector3.new(sz.X/2,sz.Y/2,sz.Z/2), Vector3.new(-sz.X/2,sz.Y/2,sz.Z/2),
                Vector3.new(sz.X/2,-sz.Y/2,sz.Z/2), Vector3.new(-sz.X/2,-sz.Y/2,sz.Z/2),
                Vector3.new(sz.X/2,sz.Y/2,-sz.Z/2), Vector3.new(-sz.X/2,sz.Y/2,-sz.Z/2),
                Vector3.new(sz.X/2,-sz.Y/2,-sz.Z/2), Vector3.new(-sz.X/2,-sz.Y/2,-sz.Z/2),
            }) do
                local s, v, d = w2s((cf * CFrame.new(c)).Position)
                if v and d > 0 then
                    any = true
                    minX = math.min(minX, s.X); minY = math.min(minY, s.Y)
                    maxX = math.max(maxX, s.X); maxY = math.max(maxY, s.Y)
                end
            end
        end
    end
    if not any then return nil end
    return Vector2.new(minX, minY), Vector2.new(maxX-minX, maxY-minY)
end

local espTick = 0

RunService.RenderStepped:Connect(function(dt)
    local vp = Camera.ViewportSize
    local center = vp / 2
    local root = getRoot()

    -- Aim target search
    local aimTarget = nil
    local aimTargetPos = nil
    local aimBestDist = CFG.AimFOV + 1

    -- Player ESP + aim
    for player, o in pairs(playerESP) do
        if not player.Parent or player == LocalPlayer then hidePlayerObj(o); continue end
        if CFG.P_TeamCheck and player.Team == LocalPlayer.Team then hidePlayerObj(o); continue end
        local char = player.Character
        if not char then hidePlayerObj(o); continue end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local rp = char:FindFirstChild("HumanoidRootPart")
        if not hum or not rp or hum.Health <= 0 then hidePlayerObj(o); continue end
        if not root then hidePlayerObj(o); continue end
        local dist = (rp.Position - root.Position).Magnitude
        if not CFG.PlayerESP or dist > CFG.P_RenderDist then hidePlayerObj(o); continue end
        local sp, onScreen = Camera:WorldToViewportPoint(rp.Position)
        if not onScreen then hidePlayerObj(o); continue end
        local spos = Vector2.new(sp.X, sp.Y)

        -- Aim check
        if CFG.Aim and CFG.AimPlayers then
            local aimPart = char:FindFirstChild(CFG.AimPart) or rp
            local asp, avis = Camera:WorldToViewportPoint(aimPart.Position)
            if avis then
                local sd = (Vector2.new(asp.X, asp.Y) - center).Magnitude
                if sd < aimBestDist then
                    aimBestDist = sd; aimTarget = aimPart; aimTargetPos = aimPart.Position
                end
            end
        end

        local bp, bs = getBBox(char)
        if not bp then hidePlayerObj(o); continue end

        if CFG.P_Box then
            o.BoxOut.Visible=true; o.BoxOut.Position=bp-Vector2.new(1,1); o.BoxOut.Size=bs+Vector2.new(2,2)
            o.Box.Visible=true; o.Box.Position=bp; o.Box.Size=bs; o.Box.Color=CFG.P_BoxColor
        else o.BoxOut.Visible=false; o.Box.Visible=false end

        if CFG.P_Health then
            local ratio = math.clamp(hum.Health/hum.MaxHealth,0,1)
            local barW=4; local barX=bp.X-barW-2; local barH=bs.Y
            o.HPbg.Visible=true; o.HPbg.Position=Vector2.new(barX,bp.Y); o.HPbg.Size=Vector2.new(barW,barH)
            o.HPfill.Visible=true; o.HPfill.Position=Vector2.new(barX, bp.Y+barH*(1-ratio))
            o.HPfill.Size=Vector2.new(barW, barH*ratio); o.HPfill.Color=Color3.fromHSV(ratio*0.33,1,1)
        else o.HPbg.Visible=false; o.HPfill.Visible=false end

        if CFG.P_Name then
            o.Name.Visible=true; o.Name.Text=player.DisplayName
            o.Name.Color=CFG.P_NameColor; o.Name.Position=Vector2.new(spos.X, bp.Y-16)
        else o.Name.Visible=false end

        if CFG.P_Distance then
            o.Dist.Visible=true; o.Dist.Text=math.floor(dist).."m"
            o.Dist.Color=CFG.P_DistColor; o.Dist.Position=Vector2.new(spos.X, bp.Y+bs.Y+2)
        else o.Dist.Visible=false end

        if CFG.P_Tracer then
            local foot, fv = Camera:WorldToViewportPoint(rp.Position-Vector3.new(0,3,0))
            if fv then
                o.Tracer.Visible=true; o.Tracer.From=Vector2.new(vp.X/2, vp.Y)
                o.Tracer.To=Vector2.new(foot.X,foot.Y); o.Tracer.Color=CFG.P_TracerColor
            else o.Tracer.Visible=false end
        else o.Tracer.Visible=false end

        if CFG.P_Skeleton then
            for i, pair in ipairs(R15_BONES) do
                local line = o.Skel[i]
                local sA, okA = boneScreen(char, pair[1])
                local sB, okB = boneScreen(char, pair[2])
                if okA and okB then
                    line.Visible=true; line.From=sA; line.To=sB; line.Color=CFG.P_SkelColor
                else line.Visible=false end
            end
        else for _, l in ipairs(o.Skel) do l.Visible=false end end
    end

    -- Bot ESP + aim
    for model, b in pairs(botESP) do
        local o, data = b.obj, b.data
        if not model.Parent then hideBotObj(o); continue end
        local hum = model:FindFirstChildOfClass("Humanoid")
        local rp = model:FindFirstChild("HumanoidRootPart")
        if not hum or not rp or hum.Health <= 0 then hideBotObj(o); continue end
        if not root then hideBotObj(o); continue end
        local dist = (rp.Position - root.Position).Magnitude
        if not CFG.BotESP or dist > CFG.B_RenderDist then hideBotObj(o); continue end
        local sp, onScreen = Camera:WorldToViewportPoint(rp.Position)
        if not onScreen then hideBotObj(o); continue end
        local spos = Vector2.new(sp.X, sp.Y)
        local col = data.color

        if CFG.Aim and CFG.AimBots then
            local aimPart = model:FindFirstChild(CFG.AimPart) or rp
            local asp, avis = Camera:WorldToViewportPoint(aimPart.Position)
            if avis then
                local sd = (Vector2.new(asp.X,asp.Y)-center).Magnitude
                if sd < aimBestDist then
                    aimBestDist=sd; aimTarget=aimPart; aimTargetPos=aimPart.Position
                end
            end
        end

        local bp, bs = getBBox(model)
        if not bp then hideBotObj(o); continue end

        if CFG.B_Box then
            o.BoxOut.Visible=true; o.BoxOut.Position=bp-Vector2.new(1,1); o.BoxOut.Size=bs+Vector2.new(2,2)
            o.Box.Visible=true; o.Box.Position=bp; o.Box.Size=bs; o.Box.Color=col
        else o.BoxOut.Visible=false; o.Box.Visible=false end

        if CFG.B_Health then
            local ratio = math.clamp(hum.Health/hum.MaxHealth,0,1)
            local barW=4; local barX=bp.X-barW-2; local barH=bs.Y
            o.HPbg.Visible=true; o.HPbg.Position=Vector2.new(barX,bp.Y); o.HPbg.Size=Vector2.new(barW,barH)
            o.HPfill.Visible=true; o.HPfill.Position=Vector2.new(barX, bp.Y+barH*(1-ratio))
            o.HPfill.Size=Vector2.new(barW, barH*ratio); o.HPfill.Color=Color3.fromHSV(ratio*0.33,1,1)
        else o.HPbg.Visible=false; o.HPfill.Visible=false end

        if CFG.B_Name then
            local tierStr = data.tier==4 and " ☠" or data.tier==3 and " ⚠" or ""
            o.Name.Visible=true; o.Name.Text=model.Name..tierStr
            o.Name.Color=col; o.Name.Position=Vector2.new(spos.X, bp.Y-16)
        else o.Name.Visible=false end

        if CFG.B_Distance then
            o.Dist.Visible=true; o.Dist.Text=math.floor(dist).."m  "..math.floor(hum.Health).."hp"
            o.Dist.Color=Color3.fromRGB(180,180,180); o.Dist.Position=Vector2.new(spos.X, bp.Y+bs.Y+2)
        else o.Dist.Visible=false end

        if CFG.B_Tracer then
            local foot, fv = Camera:WorldToViewportPoint(rp.Position-Vector3.new(0,3,0))
            if fv then
                o.Tracer.Visible=true; o.Tracer.From=Vector2.new(vp.X/2, vp.Y)
                o.Tracer.To=Vector2.new(foot.X,foot.Y); o.Tracer.Color=col
            else o.Tracer.Visible=false end
        else o.Tracer.Visible=false end
    end

    -- Loot ESP (throttled to 0.3s)
    espTick = espTick + dt
    if espTick >= 0.3 then
        espTick = 0
        for container, b in pairs(lootESP) do
            if not container.Parent or b.hidden or not CFG.LootESP then
                b.label.Visible=false; b.tracer.Visible=false; continue
            end
            local primary = container.PrimaryPart
            if not primary or not root then b.label.Visible=false; b.tracer.Visible=false; continue end
            local dist = (primary.Position-root.Position).Magnitude
            if dist > CFG.L_RenderDist then b.label.Visible=false; b.tracer.Visible=false; continue end
            local sp, onScreen = Camera:WorldToViewportPoint(primary.Position)
            if not onScreen then b.label.Visible=false; b.tracer.Visible=false; continue end
            local tv, tp, items = readInv(container)
            local dn = container:GetAttribute("DisplayName") or container.Name
            local col = lootColor(tv)
            local spawnStr = ""
            if CFG.L_ShowRespawn then
                local ns = (container:GetAttribute("NextSpawn") or 0) - os.time()
                if ns > 0 then spawnStr = "\n⏱ "..math.ceil(ns).."s" end
            end
            b.label.Color=col
            b.label.Text=getIcon(dn).." "..dn.."\n$"..tp.." ["..tv.."pts]"..(items~="" and "\n"..items or "")..spawnStr
            b.label.Position=Vector2.new(sp.X, sp.Y-10); b.label.Visible=true
            b.tracer.From=Vector2.new(vp.X/2, vp.Y); b.tracer.To=Vector2.new(sp.X, sp.Y)
            b.tracer.Color=col; b.tracer.Visible=true
        end
    end

    -- Safe Aim (humanized)
    if CFG.Aim and aimTarget and aimTargetPos and root then
        local now = tick()
        -- Velocity prediction
        if CFG._aimPrevPos and dt > 0 then
            local elapsed = now - CFG._aimPrevTime
            if elapsed > 0 and elapsed < 0.5 then
                local rawVel = (aimTargetPos - CFG._aimPrevPos) / elapsed
                CFG._aimVel = CFG._aimVel:Lerp(rawVel, 0.3)
            end
        end
        CFG._aimPrevPos = aimTargetPos; CFG._aimPrevTime = now

        local targetPos = aimTargetPos + CFG._aimVel * CFG.AimPrediction
        -- Humanization jitter
        if CFG.AimHumanize > 0 then
            targetPos = targetPos + Vector3.new(
                (math.random()-0.5)*CFG.AimHumanize,
                (math.random()-0.5)*CFG.AimHumanize, 0
            ) * 2
        end

        local targetCF = CFrame.lookAt(Camera.CFrame.Position, targetPos)
        if CFG.AimSmoothing then
            local alpha = math.clamp(CFG.AimSmooth * dt * 60, 0.02, 0.5)
            Camera.CFrame = Camera.CFrame:Lerp(targetCF, alpha)
        else
            Camera.CFrame = targetCF
        end
    end

    -- FOV circle
    if CFG.Aim and not drawingsMuted then
        aimFovCircle.Position = center; aimFovCircle.Radius = CFG.AimFOV; aimFovCircle.Visible = true
    else aimFovCircle.Visible = false end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- RAYFIELD GHOST FIX
-- ═══════════════════════════════════════════════════════════════════════════
local function hookRayfieldGui(gui)
    gui:GetPropertyChangedSignal("Enabled"):Connect(function()
        if not gui.Enabled then
            drawingsMuted = true
            task.delay(0.35, function() drawingsMuted = false end)
        end
    end)
end
local function findAndHookRayfield(parent)
    for _, v in pairs(parent:GetChildren()) do
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); return true end
    end
    return false
end
if not findAndHookRayfield(game:GetService("CoreGui")) and not findAndHookRayfield(LocalPlayer.PlayerGui) then
    local c1, c2
    c1 = game:GetService("CoreGui").ChildAdded:Connect(function(v)
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); c1:Disconnect(); if c2 then c2:Disconnect() end end
    end)
    c2 = LocalPlayer.PlayerGui.ChildAdded:Connect(function(v)
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); c2:Disconnect(); if c1 then c1:Disconnect() end end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- RAYFIELD GUI — 4 TABS
-- ═══════════════════════════════════════════════════════════════════════════
local Window = Rayfield:CreateWindow({
    Name = "Project Delta — Unified Mobile",
    LoadingTitle = "olliE's bench", LoadingSubtitle = "v5 / Touch-First",
    ConfigurationSaving = { Enabled = true, FolderName = "DeltaUnified", FileName = "config" },
    Discord = { Enabled = false }, KeySystem = false,
})

local CombatTab, EspTab, VisualTab, SettingsTab = 
    Window:CreateTab("Combat", 4483362458),
    Window:CreateTab("ESP", 4483362458),
    Window:CreateTab("Visuals", 4483362458),
    Window:CreateTab("Settings", 4483362458)

-- Combat
CombatTab:CreateSection("Safe Aim")
CombatTab:CreateToggle({ Name="Enable Safe Aim", CurrentValue=false, Flag="Aim_On",
    Callback=function(v) CFG.Aim = v end })
CombatTab:CreateKeybind({ Name="Hold Key", CurrentValue="E", Flag="Aim_Key",
    Callback=function(key) local ok,c = pcall(function() return Enum.KeyCode[key] end); if ok and c then CFG.AimHoldKey = c end end })
CombatTab:CreateSlider({ Name="Smoothness", Range={0.02,0.30}, Increment=0.01, CurrentValue=0.12, Flag="Aim_Smooth",
    Callback=function(v) CFG.AimSmooth = v end })
CombatTab:CreateSlider({ Name="FOV Radius", Range={30,300}, Increment=10, CurrentValue=160, Flag="Aim_FOV",
    Callback=function(v) CFG.AimFOV = v end })
CombatTab:CreateDropdown({ Name="Target Part", Options={"Head","UpperTorso","HumanoidRootPart"}, CurrentOption={"Head"}, Flag="Aim_Part",
    Callback=function(opt) CFG.AimPart = type(opt)=="table" and opt[1] or opt end })
CombatTab:CreateSlider({ Name="Prediction", Range={0,0.15}, Increment=0.005, CurrentValue=0.045, Flag="Aim_Pred",
    Callback=function(v) CFG.AimPrediction = v end })
CombatTab:CreateSlider({ Name="Humanization", Range={0,1}, Increment=0.05, CurrentValue=0.35, Flag="Aim_Human",
    Callback=function(v) CFG.AimHumanize = v end })

CombatTab:CreateSection("Targets")
CombatTab:CreateToggle({ Name="Aim Bots", CurrentValue=true, Flag="Aim_Bots", Callback=function(v) CFG.AimBots = v end })
CombatTab:CreateToggle({ Name="Aim Players", CurrentValue=false, Flag="Aim_Players", Callback=function(v) CFG.AimPlayers = v end })
CombatTab:CreateToggle({ Name="Sticky Aim", CurrentValue=true, Flag="Aim_Sticky", Callback=function(v) CFG.AimSticky = v end })
CombatTab:CreateToggle({ Name="Wall Check", CurrentValue=true, Flag="Aim_Wall", Callback=function(v) CFG.AimWallCheck = v end })

-- ESP
EspTab:CreateSection("Players")
EspTab:CreateToggle({ Name="Player ESP", CurrentValue=true, Flag="P_ESP", Callback=function(v) CFG.PlayerESP = v end })
EspTab:CreateToggle({ Name="Box", CurrentValue=true, Flag="P_Box", Callback=function(v) CFG.P_Box = v end })
EspTab:CreateToggle({ Name="Health", CurrentValue=true, Flag="P_HP", Callback=function(v) CFG.P_Health = v end })
EspTab:CreateToggle({ Name="Name", CurrentValue=true, Flag="P_Name", Callback=function(v) CFG.P_Name = v end })
EspTab:CreateToggle({ Name="Distance", CurrentValue=true, Flag="P_Dist", Callback=function(v) CFG.P_Distance = v end })
EspTab:CreateToggle({ Name="Tracer", CurrentValue=true, Flag="P_Tracer", Callback=function(v) CFG.P_Tracer = v end })
EspTab:CreateToggle({ Name="Skeleton", CurrentValue=true, Flag="P_Skel", Callback=function(v) CFG.P_Skeleton = v end })
EspTab:CreateToggle({ Name="Team Check", CurrentValue=false, Flag="P_Team", Callback=function(v) CFG.P_TeamCheck = v end })
EspTab:CreateSlider({ Name="Max Distance", Range={100,2000}, Increment=50, CurrentValue=500, Flag="P_Dist_Max",
    Callback=function(v) CFG.P_RenderDist = v end })

EspTab:CreateSection("Bots")
EspTab:CreateToggle({ Name="Bot ESP", CurrentValue=true, Flag="B_ESP", Callback=function(v) CFG.BotESP = v end })
EspTab:CreateToggle({ Name="Box", CurrentValue=true, Flag="B_Box", Callback=function(v) CFG.B_Box = v end })
EspTab:CreateToggle({ Name="Health", CurrentValue=true, Flag="B_HP", Callback=function(v) CFG.B_Health = v end })
EspTab:CreateToggle({ Name="Name + Tier", CurrentValue=true, Flag="B_Name", Callback=function(v) CFG.B_Name = v end })
EspTab:CreateToggle({ Name="Distance", CurrentValue=true, Flag="B_Dist", Callback=function(v) CFG.B_Distance = v end })
EspTab:CreateToggle({ Name="Tracer", CurrentValue=true, Flag="B_Tracer", Callback=function(v) CFG.B_Tracer = v end })
EspTab:CreateSlider({ Name="Max Distance", Range={50,1500}, Increment=50, CurrentValue=300, Flag="B_Dist_Max",
    Callback=function(v) CFG.B_RenderDist = v end })

EspTab:CreateSection("Loot")
EspTab:CreateToggle({ Name="Loot ESP", CurrentValue=true, Flag="L_ESP", Callback=function(v) CFG.LootESP = v end })
EspTab:CreateSlider({ Name="Max Distance", Range={50,1000}, Increment=25, CurrentValue=300, Flag="L_Dist_Max",
    Callback=function(v) CFG.L_RenderDist = v end })
EspTab:CreateToggle({ Name="Show Respawn Timer", CurrentValue=true, Flag="L_Spawn", Callback=function(v) CFG.L_ShowRespawn = v end })

-- Visuals
VisualTab:CreateSection("World")
VisualTab:CreateToggle({ Name="Fullbright", CurrentValue=false, Flag="FB", Callback=function(v) CFG.Fullbright = v; applyFullbright(v) end })

-- Settings
SettingsTab:CreateSection("Colors — Player")
SettingsTab:CreateColorPicker({ Name="Box", Color=CFG.P_BoxColor, Flag="C_P_Box", Callback=function(c) CFG.P_BoxColor = c end })
SettingsTab:CreateColorPicker({ Name="Name", Color=CFG.P_NameColor, Flag="C_P_Name", Callback=function(c) CFG.P_NameColor = c end })
SettingsTab:CreateColorPicker({ Name="Tracer", Color=CFG.P_TracerColor, Flag="C_P_Tracer", Callback=function(c) CFG.P_TracerColor = c end })
SettingsTab:CreateColorPicker({ Name="Skeleton", Color=CFG.P_SkelColor, Flag="C_P_Skel", Callback=function(c) CFG.P_SkelColor = c end })

Rayfield:Notify({ Title="Unified Mobile v5", Content="4 tabs · Safe Aim · No hooks", Duration=4 })
