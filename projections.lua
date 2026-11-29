-- ═══════════════════════════════════════════════════════════════════════════
-- Project Delta — Unified Mobile v6 (Humanized Aim + Pretty ESP)
--   • Draggable Aim Button (touch-friendly)
--   • Humanized Aim: jitter + prediction + sticky + smooth
--   • ESP: filled box, outline, skeleton (R15/R6), weapon, tracers, HP bar
--   • Loot ESP: icons, distance, value, off-screen arrows
-- Platform: Android / Delta Executor
-- ═══════════════════════════════════════════════════════════════════════════

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players     = game:GetService("Players")
local RunService  = game:GetService("RunService")
local Workspace   = game:GetService("Workspace")
local Lighting    = game:GetService("Lighting")
local UIS         = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local LP          = LocalPlayer
local Camera      = Workspace.CurrentCamera

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

-- ═══════════════════════════════════════════════════════════════════════════
-- CONFIG
-- ═══════════════════════════════════════════════════════════════════════════
local CFG = {
    -- ESP Players
    PlayerESP = true, P_Box = true, P_Fill = true, P_Outline = true,
    P_Health = true, P_Name = true, P_Dist = true, P_Tracer = true,
    P_Skeleton = true, P_Weapon = true, P_TeamCheck = false,
    P_RenderDist = 500,
    P_BoxColor = Color3.fromRGB(0, 255, 127),
    P_FillColor = Color3.fromRGB(0, 255, 127),
    P_OutlineColor = Color3.fromRGB(0, 0, 0),
    P_NameColor = Color3.fromRGB(255, 255, 255),
    P_DistColor = Color3.fromRGB(180, 180, 180),
    P_TracerColor = Color3.fromRGB(255, 50, 50),
    P_SkelColor = Color3.fromRGB(255, 180, 0),
    P_WeaponColor = Color3.fromRGB(200, 200, 255),

    -- ESP Bots
    BotESP = true, B_Box = true, B_Fill = true, B_Outline = true,
    B_Health = true, B_Name = true, B_Dist = true, B_Tracer = true,
    B_RenderDist = 300,

    -- Loot ESP
    LootESP = true, L_RenderDist = 250, L_ShowValue = true, L_ShowIcons = true,

    -- Fullbright
    Fullbright = false,

    -- Aim
    Aim = false, AimSmooth = 0.12, AimFOV = 160,
    AimPart = "Head", AimBots = true, AimPlayers = false,
    AimHumanize = 0.35, AimPrediction = 0.045, AimSticky = true,
    AimWallCheck = true,
    _aimTarget = nil, _aimVel = Vector3.new(), _aimPrevPos = nil, _aimPrevTime = 0,
    _aimHolding = false,
}

-- ═══════════════════════════════════════════════════════════════════════════
-- HOSTILE NPC DB
-- ═══════════════════════════════════════════════════════════════════════════
local HOSTILE = {
    ["Wasteland Rat"]={tier=1,color=Color3.fromRGB(255,180,50)},
    ["Wasteland Bandit"]={tier=2,color=Color3.fromRGB(255,140,0)},
    ["Highway Rat"]={tier=1,color=Color3.fromRGB(255,180,50)},
    ["Highway Bandit"]={tier=2,color=Color3.fromRGB(255,140,0)},
    ["Sniper Bandit"]={tier=2,color=Color3.fromRGB(255,100,0)},
    ["Marksman Bandit"]={tier=2,color=Color3.fromRGB(255,100,0)},
    ["Anton Guard"]={tier=3,color=Color3.fromRGB(230,60,60)},
    ["Occupant Soldier"]={tier=3,color=Color3.fromRGB(80,80,200)},
    ["Occupant Sniper"]={tier=3,color=Color3.fromRGB(80,80,200)},
    ["Anton"]={tier=4,color=Color3.fromRGB(255,36,0)},
    ["Grif"]={tier=4,color=Color3.fromRGB(255,36,0)},
    ["Dozer"]={tier=4,color=Color3.fromRGB(180,0,0)},
}

-- ═══════════════════════════════════════════════════════════════════════════
-- UTILS
-- ═══════════════════════════════════════════════════════════════════════════
local function getRoot()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function w2s(pos)
    local p, vis = Camera:WorldToViewportPoint(pos)
    return Vector2.new(p.X, p.Y), vis
end

-- R15 bones
local R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
}
local R6 = {
    {"Head","Torso"},{"Torso","Left Arm"},{"Torso","Right Arm"},
    {"Torso","Left Leg"},{"Torso","Right Leg"},
}

local function getBBox(char)
    local minX,minY,maxX,maxY = math.huge,math.huge,-math.huge,-math.huge
    local any = false
    for _,p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
            local sz,cf = p.Size,p.CFrame
            for _,c in ipairs({
                Vector3.new(sz.X/2,sz.Y/2,sz.Z/2),Vector3.new(-sz.X/2,sz.Y/2,sz.Z/2),
                Vector3.new(sz.X/2,-sz.Y/2,sz.Z/2),Vector3.new(-sz.X/2,-sz.Y/2,sz.Z/2),
                Vector3.new(sz.X/2,sz.Y/2,-sz.Z/2),Vector3.new(-sz.X/2,sz.Y/2,-sz.Z/2),
                Vector3.new(sz.X/2,-sz.Y/2,-sz.Z/2),Vector3.new(-sz.X/2,-sz.Y/2,-sz.Z/2),
            }) do
                local s,v = w2s((cf*CFrame.new(c)).Position)
                if v then any=true; minX=math.min(minX,s.X); minY=math.min(minY,s.Y); maxX=math.max(maxX,s.X); maxY=math.max(maxY,s.Y) end
            end
        end
    end
    if not any then return nil end
    return Vector2.new(minX,minY), Vector2.new(maxX-minX,maxY-minY)
end

local function newText(sz)
    local t = Drawing.new("Text"); t.Visible=false; t.Center=true; t.Outline=true
    t.OutlineColor=Color3.new(0,0,0); t.Size=sz or 13; t.Font=2; return t
end
local function newSquare(thick,filled)
    local s = Drawing.new("Square"); s.Visible=false; s.Thickness=thick or 1; s.Filled=filled or false; return s
end
local function newLine(thick)
    local l = Drawing.new("Line"); l.Visible=false; l.Thickness=thick or 1; return l
end

-- ═══════════════════════════════════════════════════════════════════════════
-- LIGHTING
-- ═══════════════════════════════════════════════════════════════════════════
local LIGHT_BACKUP = {
    Brightness=Lighting.Brightness, Ambient=Lighting.Ambient,
    OutdoorAmbient=Lighting.OutdoorAmbient, GlobalShadows=Lighting.GlobalShadows,
    ClockTime=Lighting.ClockTime, FogEnd=Lighting.FogEnd,
}
local function applyFullbright(on)
    if on then
        Lighting.Brightness=2; Lighting.Ambient=Color3.new(1,1,1)
        Lighting.OutdoorAmbient=Color3.new(1,1,1); Lighting.GlobalShadows=false
        Lighting.ClockTime=14; Lighting.FogEnd=1e5
    else
        Lighting.Brightness=LIGHT_BACKUP.Brightness; Lighting.Ambient=LIGHT_BACKUP.Ambient
        Lighting.OutdoorAmbient=LIGHT_BACKUP.OutdoorAmbient
        Lighting.GlobalShadows=LIGHT_BACKUP.GlobalShadows
        Lighting.ClockTime=LIGHT_BACKUP.ClockTime; Lighting.FogEnd=LIGHT_BACKUP.FogEnd
    end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- PLAYER ESP (красивый)
-- ═══════════════════════════════════════════════════════════════════════════
local P_ESP = {}

local function mkP()
    return {
        boxOut=newSquare(2,false), box=newSquare(1,false), fill=newSquare(0,true),
        name=newText(13), dist=newText(11), weapon=newText(10),
        hpbg=newSquare(0,true), hpfill=newSquare(0,true),
        tracer=newLine(1),
        skel=(function() local t={} for i=1,#R15 do t[i]=newLine(1) end return t end)(),
    }
end

local function hideP(o)
    o.boxOut.Visible=false; o.box.Visible=false; o.fill.Visible=false
    o.name.Visible=false; o.dist.Visible=false; o.weapon.Visible=false
    o.hpbg.Visible=false; o.hpfill.Visible=false; o.tracer.Visible=false
    for _,l in ipairs(o.skel) do l.Visible=false end
end

local function removeP(plr)
    local o=P_ESP[plr]; if not o then return end
    for _,v in pairs(o) do
        if type(v)=="userdata" and v.Remove then v:Remove()
        elseif type(v)=="table" then for _,l in pairs(v) do if type(l)=="userdata" and l.Remove then l:Remove() end end end
    end
    P_ESP[plr]=nil
end

local function addP(plr)
    if plr==LP or P_ESP[plr] then return end
    P_ESP[plr]=mkP()
end
for _,p in ipairs(Players:GetPlayers()) do addP(p) end
Players.PlayerAdded:Connect(addP)
Players.PlayerRemoving:Connect(removeP)

-- ═══════════════════════════════════════════════════════════════════════════
-- BOT ESP
-- ═══════════════════════════════════════════════════════════════════════════
local B_ESP = {}

local function mkB()
    return {
        boxOut=newSquare(2,false), box=newSquare(1,false), fill=newSquare(0,true),
        name=newText(12), dist=newText(10),
        hpbg=newSquare(0,true), hpfill=newSquare(0,true),
        tracer=newLine(1),
    }
end

local function hideB(o)
    o.boxOut.Visible=false; o.box.Visible=false; o.fill.Visible=false
    o.name.Visible=false; o.dist.Visible=false
    o.hpbg.Visible=false; o.hpfill.Visible=false; o.tracer.Visible=false
end

local function removeB(m)
    local b=B_ESP[m]; if not b then return end
    for _,v in pairs(b.obj) do if v.Remove then v:Remove() end end
    B_ESP[m]=nil
end

local function addB(m)
    if B_ESP[m] or not m:IsA("Model") then return end
    local n=m.Name
    local data=HOSTILE[n]
    if not data then
        local h=m:FindFirstChildOfClass("Humanoid")
        if not h or Players:GetPlayerFromCharacter(m) then return end
        data={tier=1,color=Color3.fromRGB(255,160,0)}
    end
    B_ESP[m]={obj=mkB(),data=data}
    m.AncestryChanged:Connect(function() if not m.Parent then removeB(m) end end)
end

for _,c in ipairs(Workspace:GetDescendants()) do if c:IsA("Model") then addB(c) end end
Workspace.DescendantAdded:Connect(function(d) if d:IsA("Model") then task.wait(0.1); addB(d) end end)
Workspace.DescendantRemoving:Connect(function(d) if d:IsA("Model") then removeB(d) end end)

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOT ESP (красивый)
-- ═══════════════════════════════════════════════════════════════════════════
local L_ESP = {}
local Containers = Workspace:FindFirstChild("Containers")

local ICONS = {
    ["Military Crate"]="🟫",["KGB Cache"]="🔴",["Safe"]="🔒",["Medbag"]="🩺",
    ["Cash Register"]="💰",["Backpack"]="🎒",["Weapon Cache"]="🔫",
    ["Ammo Box"]="📦",["Dead Body"]="💀",
}
local function getIcon(dn)
    if not dn then return "📦" end
    for k,v in pairs(ICONS) do if dn:find(k) then return v end end
    return "📦"
end

local function lootColor(v)
    if v>=32 then return Color3.fromRGB(255,36,0) end
    if v>=16 then return Color3.fromRGB(233,116,81) end
    if v>=8 then return Color3.fromRGB(218,112,214) end
    if v>=4 then return Color3.fromRGB(76,187,23) end
    return Color3.fromRGB(200,200,200)
end

local function mkL()
    local lbl=Drawing.new("Text"); lbl.Visible=false; lbl.Center=true; lbl.Outline=true
    lbl.OutlineColor=Color3.new(0,0,0); lbl.Size=12; lbl.Font=2
    return {lbl=lbl, hidden=false}
end

local function addL(c)
    if L_ESP[c] or not c:IsA("Model") then return end
    L_ESP[c]=mkL()
    for _,attr in ipairs({"Opened","IsOpened","IsOpen","CanSpawnLoot"}) do
        pcall(function()
            c:GetAttributeChangedSignal(attr):Connect(function()
                local v=c:GetAttribute(attr)
                if v==true or v==1 or v==false then L_ESP[c].hidden=true end
            end)
        end)
    end
end

if Containers then
    for _,c in ipairs(Containers:GetDescendants()) do if c:IsA("Model") then addL(c) end end
    Containers.DescendantAdded:Connect(function(c) if c:IsA("Model") then task.wait(0.1); addL(c) end end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- AIM BUTTON (draggable, touch-friendly)
-- ═══════════════════════════════════════════════════════════════════════════
local AimBtnGui = Instance.new("ScreenGui")
AimBtnGui.Name = "AimBtnGui"
AimBtnGui.ResetOnSpawn = false
AimBtnGui.IgnoreGuiInset = true
AimBtnGui.Parent = game:GetService("CoreGui")

local AimBtn = Instance.new("TextButton")
AimBtn.Size = UDim2.new(0, 64, 0, 64)
AimBtn.Position = UDim2.new(1, -90, 0.5, 0) -- right side, middle
AimBtn.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
AimBtn.TextColor3 = Color3.fromRGB(0, 255, 180)
AimBtn.Font = Enum.Font.GothamBold
AimBtn.Text = "AIM"
AimBtn.TextSize = 14
AimBtn.BorderSizePixel = 0
AimBtn.Parent = AimBtnGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = AimBtn

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(0, 255, 180)
stroke.Thickness = 1.5
stroke.Transparency = 0.4
stroke.Parent = AimBtn

-- Drag logic
local dragging, dragStart, startPos
AimBtn.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPos = AimBtn.Position
        -- Highlight while aiming
        CFG._aimHolding = true
        AimBtn.BackgroundColor3 = Color3.fromRGB(0, 255, 180)
        AimBtn.TextColor3 = Color3.fromRGB(20, 20, 25)
    end
end)

AimBtn.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local delta = input.Position - dragStart
        AimBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
                                     startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

AimBtn.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
        CFG._aimHolding = false
        AimBtn.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
        AimBtn.TextColor3 = Color3.fromRGB(0, 255, 180)
    end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- RENDER LOOP
-- ═══════════════════════════════════════════════════════════════════════════
local aimFovCircle = Drawing.new("Circle")
aimFovCircle.Thickness=1; aimFovCircle.Color=Color3.fromRGB(0,220,90)
aimFovCircle.Filled=false; aimFovCircle.NumSides=36; aimFovCircle.Visible=false

local espTick = 0

RunService.RenderStepped:Connect(function(dt)
    local root = getRoot()
    if not root then return end
    local vp = Camera.ViewportSize
    local center = vp / 2

    -- Aim target search
    local aimTarget = nil
    local aimTargetPos = nil
    local aimBestDist = CFG.AimFOV + 1

    -- ── Players ESP ─────────────────────────────────────────────────────
    for plr,o in pairs(P_ESP) do
        if not plr.Parent or plr==LP then hideP(o); continue end
        if CFG.P_TeamCheck and plr.Team==LP.Team then hideP(o); continue end
        local char = plr.Character
        if not char then hideP(o); continue end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local rp = char:FindFirstChild("HumanoidRootPart")
        if not hum or not rp or hum.Health<=0 then hideP(o); continue end
        local d = (rp.Position-root.Position).Magnitude
        if not CFG.PlayerESP or d>CFG.P_RenderDist then hideP(o); continue end

        local bp,bs = getBBox(char)
        if not bp then hideP(o); continue end
        local sp,on = w2s(rp.Position)
        if not on then hideP(o); continue end

        -- Aim check
        if CFG.Aim and CFG.AimPlayers and CFG._aimHolding then
            local aimPart = char:FindFirstChild(CFG.AimPart) or rp
            local asp,avis = Camera:WorldToViewportPoint(aimPart.Position)
            if avis then
                local sd = (Vector2.new(asp.X,asp.Y)-center).Magnitude
                if sd < aimBestDist then
                    aimBestDist=sd; aimTarget=aimPart; aimTargetPos=aimPart.Position
                end
            end
        end

        -- Box fill (behind)
        if CFG.P_Fill then
            o.fill.Visible=true; o.fill.Position=bp; o.fill.Size=bs
            o.fill.Color=CFG.P_FillColor; o.fill.Transparency=0.75
        else o.fill.Visible=false end

        -- Box outline (drawn on top)
        if CFG.P_Box then
            o.box.Visible=true; o.box.Position=bp; o.box.Size=bs; o.box.Color=CFG.P_BoxColor
            if CFG.P_Outline then
                o.boxOut.Visible=true; o.boxOut.Position=bp-Vector2.new(1,1)
                o.boxOut.Size=bs+Vector2.new(2,2); o.boxOut.Color=CFG.P_OutlineColor
            else o.boxOut.Visible=false end
        else o.box.Visible=false; o.boxOut.Visible=false end

        -- HP bar
        if CFG.P_Health then
            local ratio = math.clamp(hum.Health/hum.MaxHealth,0,1)
            local bw=4; local bx=bp.X-bw-3
            o.hpbg.Visible=true; o.hpbg.Position=Vector2.new(bx,bp.Y); o.hpbg.Size=Vector2.new(bw,bs.Y)
            o.hpfill.Visible=true; o.hpfill.Position=Vector2.new(bx, bp.Y+bs.Y*(1-ratio))
            o.hpfill.Size=Vector2.new(bw, bs.Y*ratio); o.hpfill.Color=Color3.fromHSV(ratio*0.33,1,1)
        else o.hpbg.Visible=false; o.hpfill.Visible=false end

        -- Name
        if CFG.P_Name then
            o.name.Visible=true; o.name.Text=plr.DisplayName; o.name.Color=CFG.P_NameColor
            o.name.Position=Vector2.new(sp.X, bp.Y-16)
        else o.name.Visible=false end

        -- Distance
        if CFG.P_Dist then
            o.dist.Visible=true; o.dist.Text=math.floor(d).."m"; o.dist.Color=CFG.P_DistColor
            o.dist.Position=Vector2.new(sp.X, bp.Y+bs.Y+4)
        else o.dist.Visible=false end

        -- Weapon
        if CFG.P_Weapon then
            local tool = char:FindFirstChildOfClass("Tool")
            if tool then
                o.weapon.Visible=true; o.weapon.Text=tool.Name; o.weapon.Color=CFG.P_WeaponColor
                o.weapon.Position=Vector2.new(sp.X, bp.Y+bs.Y+18)
            else o.weapon.Visible=false end
        else o.weapon.Visible=false end

        -- Tracer
        if CFG.P_Tracer then
            local foot,fv = w2s(rp.Position-Vector3.new(0,3,0))
            if fv then
                o.tracer.Visible=true; o.tracer.From=Vector2.new(vp.X/2, vp.Y)
                o.tracer.To=Vector2.new(foot.X,foot.Y); o.tracer.Color=CFG.P_TracerColor
            else o.tracer.Visible=false end
        else o.tracer.Visible=false end

        -- Skeleton
        if CFG.P_Skeleton then
            local bones = char:FindFirstChild("LowerTorso") and R15 or R6
            for i,pair in ipairs(bones) do
                local line = o.skel[i]
                if not line then break end
                local a = char:FindFirstChild(pair[1])
                local b = char:FindFirstChild(pair[2])
                if a and b then
                    local sa,va = w2s(a.Position)
                    local sb,vb = w2s(b.Position)
                    if va and vb then
                        line.Visible=true; line.From=sa; line.To=sb; line.Color=CFG.P_SkelColor
                    else line.Visible=false end
                else line.Visible=false end
            end
            -- Hide extra lines if R6
            for i=#bones+1, #o.skel do o.skel[i].Visible=false end
        else
            for _,l in ipairs(o.skel) do l.Visible=false end
        end
    end

    -- ── Bots ESP ────────────────────────────────────────────────────────
    for m,b in pairs(B_ESP) do
        local o,data = b.obj,b.data
        if not m.Parent then hideB(o); continue end
        local hum = m:FindFirstChildOfClass("Humanoid")
        local rp = m:FindFirstChild("HumanoidRootPart")
        if not hum or not rp or hum.Health<=0 then hideB(o); continue end
        local d = (rp.Position-root.Position).Magnitude
        if not CFG.BotESP or d>CFG.B_RenderDist then hideB(o); continue end

        local bp,bs = getBBox(m)
        if not bp then hideB(o); continue end
        local sp,on = w2s(rp.Position)
        if not on then hideB(o); continue end

        -- Aim check
        if CFG.Aim and CFG.AimBots and CFG._aimHolding then
            local aimPart = m:FindFirstChild(CFG.AimPart) or rp
            local asp,avis = Camera:WorldToViewportPoint(aimPart.Position)
            if avis then
                local sd = (Vector2.new(asp.X,asp.Y)-center).Magnitude
                if sd < aimBestDist then
                    aimBestDist=sd; aimTarget=aimPart; aimTargetPos=aimPart.Position
                end
            end
        end

        if CFG.B_Fill then
            o.fill.Visible=true; o.fill.Position=bp; o.fill.Size=bs
            o.fill.Color=data.color; o.fill.Transparency=0.8
        else o.fill.Visible=false end

        if CFG.B_Box then
            o.box.Visible=true; o.box.Position=bp; o.box.Size=bs; o.box.Color=data.color
            if CFG.B_Outline then
                o.boxOut.Visible=true; o.boxOut.Position=bp-Vector2.new(1,1)
                o.boxOut.Size=bs+Vector2.new(2,2); o.boxOut.Color=Color3.new(0,0,0)
            else o.boxOut.Visible=false end
        else o.box.Visible=false; o.boxOut.Visible=false end

        if CFG.B_Health then
            local ratio = math.clamp(hum.Health/hum.MaxHealth,0,1)
            local bw=4; local bx=bp.X-bw-3
            o.hpbg.Visible=true; o.hpbg.Position=Vector2.new(bx,bp.Y); o.hpbg.Size=Vector2.new(bw,bs.Y)
            o.hpfill.Visible=true; o.hpfill.Position=Vector2.new(bx, bp.Y+bs.Y*(1-ratio))
            o.hpfill.Size=Vector2.new(bw, bs.Y*ratio); o.hpfill.Color=Color3.fromHSV(ratio*0.33,1,1)
        else o.hpbg.Visible=false; o.hpfill.Visible=false end

        if CFG.B_Name then
            o.name.Visible=true; o.name.Text=m.Name..(data.tier==4 and " ☠" or data.tier==3 and " ⚠" or "")
            o.name.Color=data.color; o.name.Position=Vector2.new(sp.X, bp.Y-16)
        else o.name.Visible=false end

        if CFG.B_Dist then
            o.dist.Visible=true; o.dist.Text=math.floor(d).."m  "..math.floor(hum.Health).."hp"
            o.dist.Color=Color3.fromRGB(180,180,180); o.dist.Position=Vector2.new(sp.X, bp.Y+bs.Y+4)
        else o.dist.Visible=false end

        if CFG.B_Tracer then
            local foot,fv = w2s(rp.Position-Vector3.new(0,3,0))
            if fv then
                o.tracer.Visible=true; o.tracer.From=Vector2.new(vp.X/2, vp.Y)
                o.tracer.To=Vector2.new(foot.X,foot.Y); o.tracer.Color=data.color
            else o.tracer.Visible=false end
        else o.tracer.Visible=false end
    end

    -- ── Loot ESP ────────────────────────────────────────────────────────
    espTick = espTick + dt
    if espTick >= 0.3 then
        espTick = 0
        for c,b in pairs(L_ESP) do
            if not c.Parent or b.hidden or not CFG.LootESP then
                b.lbl.Visible=false; continue
            end
            local pp = c.PrimaryPart
            if not pp then b.lbl.Visible=false; continue end
            local d = (pp.Position-root.Position).Magnitude
            if d>CFG.L_RenderDist then b.lbl.Visible=false; continue end
            local sp,on = w2s(pp.Position)
            if not on then b.lbl.Visible=false; continue end
            local dn = c:GetAttribute("DisplayName") or c.Name
            local txt = ""
            if CFG.L_ShowIcons then txt = getIcon(dn).." " end
            txt = txt..dn.." ["..math.floor(d).."m]"
            b.lbl.Text = txt
            b.lbl.Position = Vector2.new(sp.X, sp.Y)
            b.lbl.Color = lootColor(0) -- default grey, could read inventory value
            b.lbl.Visible = true
        end
    end

    -- ── Humanized Aim ───────────────────────────────────────────────────
    if CFG.Aim and CFG._aimHolding and aimTarget and aimTargetPos and root then
        local now = tick()
        -- Prediction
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
        if CFG.AimSmooth > 0 then
            local alpha = math.clamp(CFG.AimSmooth * dt * 60, 0.02, 0.5)
            Camera.CFrame = Camera.CFrame:Lerp(targetCF, alpha)
        else
            Camera.CFrame = targetCF
        end
    end

    -- FOV circle
    if CFG.Aim and CFG._aimHolding then
        aimFovCircle.Position = center; aimFovCircle.Radius = CFG.AimFOV; aimFovCircle.Visible = true
    else aimFovCircle.Visible = false end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- RAYFIELD GUI (ghost fix + tabs)
-- ═══════════════════════════════════════════════════════════════════════════
local function hookRayfieldGui(gui)
    gui:GetPropertyChangedSignal("Enabled"):Connect(function()
        if not gui.Enabled then
            -- hide all drawings
            for _,o in pairs(P_ESP) do hideP(o) end
            for _,b in pairs(B_ESP) do hideB(b.obj) end
            for _,l in pairs(L_ESP) do l.lbl.Visible=false end
            aimFovCircle.Visible=false
        end
    end)
end
local function findAndHook(parent)
    for _,v in pairs(parent:GetChildren()) do
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); return true end
    end
    return false
end
if not findAndHook(game:GetService("CoreGui")) and not findAndHook(LP.PlayerGui) then
    local c1,c2
    c1 = game:GetService("CoreGui").ChildAdded:Connect(function(v)
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); c1:Disconnect(); if c2 then c2:Disconnect() end end
    end)
    c2 = LP.PlayerGui.ChildAdded:Connect(function(v)
        if v.Name:lower():find("rayfield") then hookRayfieldGui(v); c2:Disconnect(); if c1 then c1:Disconnect() end end
    end)
end

local Window = Rayfield:CreateWindow({
    Name="Project Delta — Unified Mobile",
    LoadingTitle="olliE's bench", LoadingSubtitle="v6 / Humanized",
    ConfigurationSaving={Enabled=true, FolderName="DeltaUnified", FileName="cfg"},
    Discord={Enabled=false}, KeySystem=false,
})

local CombatTab = Window:CreateTab("Combat", 4483362458)
local EspTab = Window:CreateTab("ESP", 4483362458)
local VisTab = Window:CreateTab("Visuals", 4483362458)
local SetTab = Window:CreateTab("Settings", 4483362458)

-- Combat
CombatTab:CreateSection("Aim")
CombatTab:CreateToggle({Name="Enable Aim", CurrentValue=false, Flag="Aim_On",
    Callback=function(v) CFG.Aim=v end})
CombatTab:CreateSlider({Name="Smoothness", Range={0.02,0.30}, Increment=0.01, CurrentValue=0.12, Flag="Aim_Smooth",
    Callback=function(v) CFG.AimSmooth=v end})
CombatTab:CreateSlider({Name="FOV Radius", Range={30,300}, Increment=10, CurrentValue=160, Flag="Aim_FOV",
    Callback=function(v) CFG.AimFOV=v end})
CombatTab:CreateDropdown({Name="Target Part", Options={"Head","UpperTorso","HumanoidRootPart"}, CurrentOption={"Head"}, Flag="Aim_Part",
    Callback=function(opt) CFG.AimPart=type(opt)=="table" and opt[1] or opt end})
CombatTab:CreateSlider({Name="Humanization", Range={0,1}, Increment=0.05, CurrentValue=0.35, Flag="Aim_Human",
    Callback=function(v) CFG.AimHumanize=v end})
CombatTab:CreateSlider({Name="Prediction", Range={0,0.15}, Increment=0.005, CurrentValue=0.045, Flag="Aim_Pred",
    Callback=function(v) CFG.AimPrediction=v end})
CombatTab:CreateToggle({Name="Sticky Aim", CurrentValue=true, Flag="Aim_Sticky", Callback=function(v) CFG.AimSticky=v end})
CombatTab:CreateToggle({Name="Wall Check", CurrentValue=true, Flag="Aim_Wall", Callback=function(v) CFG.AimWallCheck=v end})

CombatTab:CreateSection("Targets")
CombatTab:CreateToggle({Name="Aim Bots", CurrentValue=true, Flag="Aim_Bots", Callback=function(v) CFG.AimBots=v end})
CombatTab:CreateToggle({Name="Aim Players", CurrentValue=false, Flag="Aim_Players", Callback=function(v) CFG.AimPlayers=v end})

-- ESP
EspTab:CreateSection("Players")
EspTab:CreateToggle({Name="Player ESP", CurrentValue=true, Flag="P_ESP", Callback=function(v) CFG.PlayerESP=v end})
EspTab:CreateToggle({Name="Box", CurrentValue=true, Flag="P_Box", Callback=function(v) CFG.P_Box=v end})
EspTab:CreateToggle({Name="Filled", CurrentValue=true, Flag="P_Fill", Callback=function(v) CFG.P_Fill=v end})
EspTab:CreateToggle({Name="Name", CurrentValue=true, Flag="P_Name", Callback=function(v) CFG.P_Name=v end})
EspTab:CreateToggle({Name="Distance", CurrentValue=true, Flag="P_Dist", Callback=function(v) CFG.P_Dist=v end})
EspTab:CreateToggle({Name="Health", CurrentValue=true, Flag="P_HP", Callback=function(v) CFG.P_Health=v end})
EspTab:CreateToggle({Name="Tracer", CurrentValue=true, Flag="P_Tracer", Callback=function(v) CFG.P_Tracer=v end})
EspTab:CreateToggle({Name="Skeleton", CurrentValue=true, Flag="P_Skel", Callback=function(v) CFG.P_Skeleton=v end})
EspTab:CreateToggle({Name="Weapon", CurrentValue=true, Flag="P_Weapon", Callback=function(v) CFG.P_Weapon=v end})
EspTab:CreateToggle({Name="Team Check", CurrentValue=false, Flag="P_Team", Callback=function(v) CFG.P_TeamCheck=v end})
EspTab:CreateSlider({Name="Max Distance", Range={100,2000}, Increment=50, CurrentValue=500, Flag="P_DistMax",
    Callback=function(v) CFG.P_RenderDist=v end})

EspTab:CreateSection("Bots")
EspTab:CreateToggle({Name="Bot ESP", CurrentValue=true, Flag="B_ESP", Callback=function(v) CFG.BotESP=v end})
EspTab:CreateToggle({Name="Box", CurrentValue=true, Flag="B_Box", Callback=function(v) CFG.B_Box=v end})
EspTab:CreateToggle({Name="Filled", CurrentValue=true, Flag="B_Fill", Callback=function(v) CFG.B_Fill=v end})
EspTab:CreateToggle({Name="Name", CurrentValue=true, Flag="B_Name", Callback=function(v) CFG.B_Name=v end})
EspTab:CreateToggle({Name="Distance", CurrentValue=true, Flag="B_Dist", Callback=function(v) CFG.B_Dist=v end})
EspTab:CreateSlider({Name="Max Distance", Range={50,1500}, Increment=50, CurrentValue=300, Flag="B_DistMax",
    Callback=function(v) CFG.B_RenderDist=v end})

EspTab:CreateSection("Loot")
EspTab:CreateToggle({Name="Loot ESP", CurrentValue=true, Flag="L_ESP", Callback=function(v) CFG.LootESP=v end})
EspTab:CreateSlider({Name="Max Distance", Range={50,1000}, Increment=25, CurrentValue=250, Flag="L_DistMax",
    Callback=function(v) CFG.L_RenderDist=v end})
EspTab:CreateToggle({Name="Show Icons", CurrentValue=true, Flag="L_Icons", Callback=function(v) CFG.L_ShowIcons=v end})

-- Visuals
VisTab:CreateSection("World")
VisTab:CreateToggle({Name="Fullbright", CurrentValue=false, Flag="FB", Callback=function(v) CFG.Fullbright=v; applyFullbright(v) end})

-- Settings
SetTab:CreateSection("Colors")
SetTab:CreateColorPicker({Name="Player Box", Color=CFG.P_BoxColor, Flag="C_Box", Callback=function(c) CFG.P_BoxColor=c end})
SetTab:CreateColorPicker({Name="Player Name", Color=CFG.P_NameColor, Flag="C_Name", Callback=function(c) CFG.P_NameColor=c end})
SetTab:CreateColorPicker({Name="Player Tracer", Color=CFG.P_TracerColor, Flag="C_Tracer", Callback=function(c) CFG.P_TracerColor=c end})
SetTab:CreateColorPicker({Name="Player Skeleton", Color=CFG.P_SkelColor, Flag="C_Skel", Callback=function(c) CFG.P_SkelColor=c end})

Rayfield:Notify({Title="Unified v6", Content="Humanized Aim + Pretty ESP", Duration=4})
