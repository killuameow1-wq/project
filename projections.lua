-- Project Delta — Unified Mobile v12
-- olliE bench / Delta Executor / Android
-- UAC-safe: no speed, no jump, no teleport
-- v12: corner-box ESP, rich nickname/dist labels, tier-colored bot info,
--      aim safety (angle gate + sticky timeout + dot-product visibility),
--      mine pulse ESP, rich loot backdrop, executor-safe (no bare `continue`)

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local CoreGui    = game:GetService("CoreGui")
local LP         = Players.LocalPlayer
local Camera     = Workspace.CurrentCamera

-- ── single-instance guard ────────────────────────────────────────────────
if getgenv().PD_V12_LOADED then
    pcall(function() getgenv().PD_V12_DESTROY() end)
    task.wait(0.3)
end
getgenv().PD_V12_LOADED = true

local CONN, DRAWN, GUI_OBJ = {}, {}, {}

local function safeDraw(class)
    local ok, obj = pcall(Drawing.new, class)
    if ok then table.insert(DRAWN, obj); return obj end
    return nil
end

local function clearAll()
    for _, o in ipairs(DRAWN)   do pcall(function() o:Remove()    end) end
    for _, c in ipairs(CONN)    do pcall(function() c:Disconnect() end) end
    for _, g in ipairs(GUI_OBJ) do pcall(function() g:Destroy()   end) end
    DRAWN, CONN, GUI_OBJ = {}, {}, {}
    if _G.PD_Rayfield and _G.PD_Rayfield.Destroy then
        pcall(function() _G.PD_Rayfield:Destroy() end)
    end
end
getgenv().PD_V12_DESTROY = function()
    clearAll(); getgenv().PD_V12_LOADED = false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- CONFIG
-- ═══════════════════════════════════════════════════════════════════════════
local CFG = {
    -- Player ESP
    PlayerESP=true,
    P_CornerBox=true, P_Fill=true, P_Outline=true,
    P_Health=true, P_Name=true, P_Dist=true,
    P_Tracer=false, P_Skeleton=true, P_Weapon=true,
    P_RenderDist=500,

    -- Bot ESP
    BotESP=true,
    B_CornerBox=true, B_Fill=true, B_Outline=true,
    B_Health=true, B_Name=true, B_Dist=true,
    B_Tracer=false,
    B_RenderDist=300,

    -- Loot ESP
    LootESP=true, L_RenderDist=250, L_ShowIcons=true,

    -- Mine ESP
    MineESP=true, M_RenderDist=200,

    -- Aim
    Aim=false,
    AimSmooth=0.12, AimFOV=160, AimPart="Head",
    AimBots=true, AimPlayers=false,
    AimHumanize=0.35, AimPrediction=0.045,
    AimMaxAngle=8,       -- max degrees before aim is blocked
    AimStickyTime=0.15,  -- seconds to hold lock after target leaves FOV

    -- Gun mods
    NoRecoil=false, NoSpread=false, InstantReload=false,

    -- Visuals
    Fullbright=false,

    -- Safety
    StaffProtection=true,

    -- Internal aim state
    _aimVel       = Vector3.new(0,0,0),
    _aimPrevPos   = nil,
    _aimPrevTime  = 0,
    _aimHolding   = false,
    _aimStickyObj = nil,
    _aimStickyT   = 0,
    _lastStaffCheck = 0,

    -- Colors
    P_BoxColor    = Color3.fromRGB(0, 200, 255),
    P_FillColor   = Color3.fromRGB(0, 200, 255),
    P_SkelColor   = Color3.fromRGB(255, 180, 0),
    P_NameColor   = Color3.fromRGB(255, 255, 255),
    P_DistColor   = Color3.fromRGB(160, 160, 160),
    P_TracerColor = Color3.fromRGB(255, 60,  60),
}

-- ═══════════════════════════════════════════════════════════════════════════
-- NPC DATABASE
-- ═══════════════════════════════════════════════════════════════════════════
local HOSTILE = {
    ["Highway Rat"]          = {tier=1, color=Color3.fromRGB(255,200,100)},
    ["Wasteland Rat"]        = {tier=1, color=Color3.fromRGB(255,200,100)},
    ["East Bandit"]          = {tier=1, color=Color3.fromRGB(255,180,80)},
    ["West Bandit"]          = {tier=1, color=Color3.fromRGB(255,180,80)},
    ["Highway Bandit"]       = {tier=2, color=Color3.fromRGB(255,140,0)},
    ["Wasteland Bandit"]     = {tier=2, color=Color3.fromRGB(255,140,0)},
    ["Sniper Bandit"]        = {tier=2, color=Color3.fromRGB(255,100,0)},
    ["Marksman Bandit"]      = {tier=2, color=Color3.fromRGB(255,100,0)},
    ["Anton Guard"]          = {tier=3, color=Color3.fromRGB(230,60,60)},
    ["Occupant Soldier"]     = {tier=3, color=Color3.fromRGB(80,80,200)},
    ["Occupant Sniper"]      = {tier=3, color=Color3.fromRGB(80,80,200)},
    ["Occupant Survey Team"] = {tier=3, color=Color3.fromRGB(80,80,200)},
    ["UNO Soldier"]          = {tier=3, color=Color3.fromRGB(100,200,100)},
    ["Anton"]                = {tier=4, color=Color3.fromRGB(255,36,0)},
    ["Dozer"]                = {tier=4, color=Color3.fromRGB(180,0,0)},
    ["Whisper"]              = {tier=4, color=Color3.fromRGB(200,0,255)},
    ["Death"]                = {tier=4, color=Color3.fromRGB(255,0,0)},
    ["Griff"]                = {tier=4, color=Color3.fromRGB(255,36,0)},
    ["Scav King"]            = {tier=4, color=Color3.fromRGB(255,100,0)},
    ["MI-24V"]               = {tier=4, color=Color3.fromRGB(255,50,50)},
    ["BTR-80"]               = {tier=4, color=Color3.fromRGB(200,50,50)},
}
local PEACEFUL = {
    Tarmo=true,Nurse=true,Mihkel=true,George=true,
    Seryozha=true,Jake=true,Broker=true,Designer=true,
    Guide=true,Anna=true,
}
local function classify(m)
    if Players:GetPlayerFromCharacter(m) then return nil end
    if PEACEFUL[m.Name] then return nil end
    local d = HOSTILE[m.Name]
    if d then return d end
    if m:FindFirstChildOfClass("Humanoid") then
        return {tier=0, color=Color3.fromRGB(180,180,180)}
    end
    return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- DRAWING HELPERS
-- ═══════════════════════════════════════════════════════════════════════════
local function w2s(pos)
    local p, vis = Camera:WorldToViewportPoint(pos)
    return Vector2.new(p.X, p.Y), vis and p.Z > 0
end

local function rootPart()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

-- Corner-box: 8 lines (4 corners, each drawn as an L)
-- Returns table of 8 Drawing.Line objects
local CORNER_LEN = 0.25  -- fraction of side used for corner arm

local function newCornerBox()
    local lines = {}
    for i = 1, 8 do
        local l = safeDraw("Line")
        if l then
            l.Thickness  = 1.5
            l.Color      = Color3.fromRGB(0, 200, 255)
            l.Visible    = false
        end
        lines[i] = l
    end
    return lines
end

-- Draw an L-shaped corner at screen position (x,y) with arm lengths (lx,ly)
-- sign_x, sign_y = ±1 to point inward
local function setCorner(lines, base, x, y, lx, ly, sx, sy)
    -- horizontal arm
    local h = lines[base]
    if h then
        h.From = Vector2.new(x, y)
        h.To   = Vector2.new(x + lx * sx, y)
    end
    -- vertical arm
    local v = lines[base+1]
    if v then
        v.From = Vector2.new(x, y)
        v.To   = Vector2.new(x, y + ly * sy)
    end
end

local function drawCornerBox(lines, bp, bs, col, visible)
    if not lines then return end
    local lx = math.max(bs.X * CORNER_LEN, 5)
    local ly = math.max(bs.Y * CORNER_LEN, 5)
    local x1, y1 = bp.X,          bp.Y
    local x2, y2 = bp.X + bs.X,   bp.Y + bs.Y

    for _, l in ipairs(lines) do
        if l then l.Color = col end
    end

    -- top-left
    setCorner(lines, 1, x1, y1,  lx, ly,  1,  1)
    -- top-right
    setCorner(lines, 3, x2, y1,  lx, ly, -1,  1)
    -- bottom-left
    setCorner(lines, 5, x1, y2,  lx, ly,  1, -1)
    -- bottom-right
    setCorner(lines, 7, x2, y2,  lx, ly, -1, -1)

    for _, l in ipairs(lines) do
        if l then l.Visible = visible end
    end
end

local function newSquare(t, f)
    local s = safeDraw("Square"); if not s then return nil end
    s.Thickness = t or 1; s.Filled = f or false; s.Visible = false; return s
end

local function newText(sz, font)
    local t = safeDraw("Text"); if not t then return nil end
    t.Size         = sz or 13
    t.Center       = true
    t.Outline      = true
    t.OutlineColor = Color3.new(0, 0, 0)
    t.Font         = font or 2   -- 2 = UI, cleaner than default
    t.Visible      = false
    return t
end

local function newLine(thick)
    local l = safeDraw("Line"); if not l then return nil end
    l.Thickness = thick or 1; l.Visible = false; return l
end

local function newCircle()
    local c = safeDraw("Circle"); if not c then return nil end
    c.Thickness = 1.5; c.Filled = false
    c.NumSides  = 24;  c.Visible = false; return c
end

-- ═══════════════════════════════════════════════════════════════════════════
-- SKELETON TABLES
-- ═══════════════════════════════════════════════════════════════════════════
local R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"UpperTorso","LeftUpperArm"}, {"LeftUpperArm","LeftLowerArm"},  {"LeftLowerArm","LeftHand"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
    {"LowerTorso","LeftUpperLeg"}, {"LeftUpperLeg","LeftLowerLeg"},  {"LeftLowerLeg","LeftFoot"},
}
local R6 = {
    {"Head","Torso"},
    {"Torso","Left Arm"},{"Torso","Right Arm"},
    {"Torso","Left Leg"},{"Torso","Right Leg"},
}

-- ═══════════════════════════════════════════════════════════════════════════
-- BOUNDING BOX
-- ═══════════════════════════════════════════════════════════════════════════
local function getBBox(model)
    local minX,minY,maxX,maxY = math.huge,math.huge,-math.huge,-math.huge
    local any = false
    for _, p in ipairs(model:GetChildren()) do
        if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
            local sz, cf = p.Size, p.CFrame
            local hx,hy,hz = sz.X*.5, sz.Y*.5, sz.Z*.5
            for _, c in ipairs({
                Vector3.new( hx, hy, hz), Vector3.new(-hx, hy, hz),
                Vector3.new( hx,-hy, hz), Vector3.new(-hx,-hy, hz),
                Vector3.new( hx, hy,-hz), Vector3.new(-hx, hy,-hz),
                Vector3.new( hx,-hy,-hz), Vector3.new(-hx,-hy,-hz),
            }) do
                local s, v = w2s((cf * CFrame.new(c)).Position)
                if v then
                    any = true
                    if s.X < minX then minX = s.X end
                    if s.Y < minY then minY = s.Y end
                    if s.X > maxX then maxX = s.X end
                    if s.Y > maxY then maxY = s.Y end
                end
            end
        end
    end
    if not any then return nil end
    return Vector2.new(minX, minY), Vector2.new(maxX-minX, maxY-minY)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- STAFF PROTECTION
-- ═══════════════════════════════════════════════════════════════════════════
local function checkStaff()
    if not CFG.StaffProtection then return false end
    local now = tick()
    if now - CFG._lastStaffCheck < 3 then return false end
    CFG._lastStaffCheck = now
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local nm = p.Name:lower()
            local dn = p.DisplayName:lower()
            for _, kw in ipairs({"staff","mod","admin","dev","owner","delta"}) do
                if nm:find(kw,1,true) or dn:find(kw,1,true) then
                    CFG.Aim=false; CFG.NoRecoil=false; CFG.NoSpread=false
                    CFG.InstantReload=false; CFG.PlayerESP=false
                    CFG.BotESP=false; CFG.LootESP=false; CFG.MineESP=false
                    pcall(function()
                        game:GetService("StarterGui"):SetCore("SendNotification",{
                            Title="⚠ Staff Detected",
                            Text="All features disabled.",
                            Duration=8,
                        })
                    end)
                    return true
                end
            end
        end
    end
    return false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- GUN MODS (property mutation, UAC-safe)
-- ═══════════════════════════════════════════════════════════════════════════
local function applyGunMods()
    if not (CFG.NoRecoil or CFG.NoSpread or CFG.InstantReload) then return end
    local char = LP.Character; if not char then return end
    local tool = char:FindFirstChildOfClass("Tool"); if not tool then return end
    for _, d in ipairs(tool:GetDescendants()) do
        if d:IsA("NumberValue") then
            local nm = d.Name:lower()
            if CFG.NoRecoil     and nm:find("recoil",1,true) then d.Value = 0     end
            if CFG.NoSpread     and nm:find("spread",1,true) then d.Value = 0     end
            if CFG.InstantReload and nm:find("reload",1,true) then d.Value = 0.01 end
        end
    end
end

local gunTimer = 0
table.insert(CONN, RunService.Heartbeat:Connect(function(dt)
    gunTimer = gunTimer + dt
    if gunTimer >= 0.5 then gunTimer = 0; applyGunMods() end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- PLAYER ESP OBJECTS
-- ═══════════════════════════════════════════════════════════════════════════
local P_ESP = {}

local function mkP()
    local skelCount = #R15
    local skel = {}
    for i = 1, skelCount do skel[i] = newLine(1) end
    return {
        -- corner box (8 lines)
        corners = newCornerBox(),
        -- filled background (subtle)
        fill    = newSquare(0, true),
        -- HP bar: bg line + fill line (vertical, left of box)
        hpBgLine   = newLine(3),
        hpFillLine = newLine(3),
        -- HP text (shows numeric HP, small, right side)
        hpText  = newText(9, 2),
        -- Name (large, above box)
        name    = newText(14, 2),
        -- Display name small subtitle / distance row
        dist    = newText(11, 2),
        -- Weapon below box
        weapon  = newText(10, 2),
        -- Tracer from screen bottom to feet
        tracer  = newLine(1),
        -- Skeleton
        skel    = skel,
    }
end

local function hideAllP(o)
    if not o then return end
    if o.corners then for _, l in ipairs(o.corners) do if l then l.Visible=false end end end
    local simple = {"fill","hpBgLine","hpFillLine","hpText","name","dist","weapon","tracer"}
    for _, k in ipairs(simple) do if o[k] then o[k].Visible=false end end
    if o.skel then for _, l in ipairs(o.skel) do if l then l.Visible=false end end end
end

local function removeP(p)
    local o = P_ESP[p]; if not o then return end
    if o.corners then for _, l in ipairs(o.corners) do pcall(function() l:Remove() end) end end
    local simple = {"fill","hpBgLine","hpFillLine","hpText","name","dist","weapon","tracer"}
    for _, k in ipairs(simple) do if o[k] then pcall(function() o[k]:Remove() end) end end
    if o.skel then for _, l in ipairs(o.skel) do pcall(function() l:Remove() end) end end
    P_ESP[p] = nil
end

local function addP(p)
    if p == LP or P_ESP[p] then return end
    P_ESP[p] = mkP()
end

for _, p in ipairs(Players:GetPlayers()) do addP(p) end
table.insert(CONN, Players.PlayerAdded:Connect(addP))
table.insert(CONN, Players.PlayerRemoving:Connect(removeP))

-- ═══════════════════════════════════════════════════════════════════════════
-- BOT ESP OBJECTS
-- ═══════════════════════════════════════════════════════════════════════════
local B_ESP = {}

local function mkB()
    return {
        corners    = newCornerBox(),
        fill       = newSquare(0, true),
        hpBgLine   = newLine(3),
        hpFillLine = newLine(3),
        name       = newText(13, 2),   -- tier-colored
        info       = newText(10, 2),   -- "Xm  Xhp" in dim color
        tracer     = newLine(1),
    }
end

local function hideAllB(o)
    if not o then return end
    if o.corners then for _, l in ipairs(o.corners) do if l then l.Visible=false end end end
    local simple = {"fill","hpBgLine","hpFillLine","name","info","tracer"}
    for _, k in ipairs(simple) do if o[k] then o[k].Visible=false end end
end

local function removeB(m)
    local b = B_ESP[m]; if not b then return end
    local o = b.obj
    if o.corners then for _, l in ipairs(o.corners) do pcall(function() l:Remove() end) end end
    local simple = {"fill","hpBgLine","hpFillLine","name","info","tracer"}
    for _, k in ipairs(simple) do if o[k] then pcall(function() o[k]:Remove() end) end end
    if b.conn then pcall(function() b.conn:Disconnect() end) end
    B_ESP[m] = nil
end

local function addB(m)
    if B_ESP[m] or not m:IsA("Model") then return end
    local d = classify(m); if not d then return end
    local cn = m.AncestryChanged:Connect(function()
        if not m.Parent then removeB(m) end
    end)
    B_ESP[m] = {obj=mkB(), data=d, conn=cn}
end

for _, c in ipairs(Workspace:GetDescendants()) do
    if c:IsA("Model") then addB(c) end
end
table.insert(CONN, Workspace.DescendantAdded:Connect(function(d)
    if d:IsA("Model") then task.wait(0.2); addB(d) end
end))
table.insert(CONN, Workspace.DescendantRemoving:Connect(function(d)
    if d:IsA("Model") then removeB(d) end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- MINE ESP OBJECTS
-- ═══════════════════════════════════════════════════════════════════════════
local MINE_KEYWORDS = {"mine","landmine","claymore","tripmire","trap","explosive"}

local function isMine(obj)
    if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end
    local nm = obj.Name:lower()
    for _, kw in ipairs(MINE_KEYWORDS) do
        if nm:find(kw,1,true) then return true end
    end
    return false
end

local M_ESP = {}

local function mkM()
    local circ   = newCircle()
    local cross1 = newLine(1.5)
    local cross2 = newLine(1.5)
    local lbl    = newText(11, 2)
    local RED    = Color3.fromRGB(255, 50, 50)
    if circ   then circ.Color   = RED end
    if cross1 then cross1.Color = RED end
    if cross2 then cross2.Color = RED end
    if lbl    then lbl.Color    = Color3.fromRGB(255, 100, 100) end
    return {circle=circ, cross1=cross1, cross2=cross2, lbl=lbl}
end

local function hideAllM(e)
    if not e then return end
    if e.circle then e.circle.Visible=false end
    if e.cross1 then e.cross1.Visible=false end
    if e.cross2 then e.cross2.Visible=false end
    if e.lbl    then e.lbl.Visible=false    end
end

local function removeM(obj)
    local e = M_ESP[obj]; if not e then return end
    if e.circle then pcall(function() e.circle:Remove() end) end
    if e.cross1 then pcall(function() e.cross1:Remove() end) end
    if e.cross2 then pcall(function() e.cross2:Remove() end) end
    if e.lbl    then pcall(function() e.lbl:Remove()    end) end
    if e.conn   then pcall(function() e.conn:Disconnect() end) end
    M_ESP[obj] = nil
end

local function addM(obj)
    if M_ESP[obj] then return end
    if not obj or not obj.Parent then return end
    if not isMine(obj) then return end
    local e = mkM()
    e.conn = obj.AncestryChanged:Connect(function()
        if not obj.Parent then removeM(obj) end
    end)
    M_ESP[obj] = e
end

for _, d in ipairs(Workspace:GetDescendants()) do addM(d) end
table.insert(CONN, Workspace.DescendantAdded:Connect(function(d)
    task.wait(0.1)
    if d and d.Parent then addM(d) end
end))
table.insert(CONN, Workspace.DescendantRemoving:Connect(function(d)
    if M_ESP[d] then removeM(d) end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOT ESP OBJECTS
-- ═══════════════════════════════════════════════════════════════════════════
local L_ESP    = {}
local ContainerRoot = Workspace:FindFirstChild("Containers") or Workspace

local LOOT_ICON = {
    ["Military Crate"]="🟫",["Military Box"]="🟫",["KGB Cache"]="🔴",
    ["Safe"]="🔒",["Medbag"]="🩺",["Cash Register"]="💰",
    ["Backpack"]="🎒",["Weapon Cache"]="🔫",["Ammo Box"]="📦",
    ["Dead Body"]="💀",["Airdrop"]="🪂",["Supply Drop"]="🪂",["Corpse"]="💀",
}
local LOOT_PRIO = {
    ["Safe"]=5,["KGB Cache"]=5,["Airdrop"]=5,
    ["Military Crate"]=4,["Military Box"]=4,["Supply Drop"]=4,["Weapon Cache"]=4,
    ["Medbag"]=3,["Cash Register"]=3,
    ["Ammo Box"]=2,["Backpack"]=2,
}

local function lootIcon(n)
    for k,v in pairs(LOOT_ICON) do if n:find(k,1,true) then return v end end
    return "📦"
end
local function lootColor(p)
    if p>=5 then return Color3.fromRGB(255,36,0)   end
    if p>=4 then return Color3.fromRGB(255,150,0)  end
    if p>=3 then return Color3.fromRGB(255,220,0)  end
    if p>=2 then return Color3.fromRGB(100,220,255) end
    return               Color3.fromRGB(200,200,200)
end

local function mkL()
    local backdrop = newSquare(0, true)
    local lblName  = newText(12, 2)
    local lblInfo  = newText(10, 2)
    if backdrop then
        backdrop.Color        = Color3.new(0,0,0)
        backdrop.Transparency = 0.5
    end
    if lblName then
        lblName.Center = true; lblName.Outline = true
        lblName.OutlineColor = Color3.new(0,0,0)
    end
    if lblInfo then
        lblInfo.Center = true; lblInfo.Outline = true
        lblInfo.OutlineColor = Color3.new(0,0,0)
        lblInfo.Color = Color3.fromRGB(160,160,160)
    end
    return {backdrop=backdrop, lblName=lblName, lblInfo=lblInfo, opened=false, conns={}}
end

local function hideAllL(e)
    if not e then return end
    if e.backdrop then e.backdrop.Visible=false end
    if e.lblName  then e.lblName.Visible=false  end
    if e.lblInfo  then e.lblInfo.Visible=false   end
end

local function removeL(c)
    local e = L_ESP[c]; if not e then return end
    if e.backdrop then pcall(function() e.backdrop:Remove() end) end
    if e.lblName  then pcall(function() e.lblName:Remove()  end) end
    if e.lblInfo  then pcall(function() e.lblInfo:Remove()  end) end
    for _, cc in ipairs(e.conns) do pcall(function() cc:Disconnect() end) end
    L_ESP[c] = nil
end

local function addL(c)
    if L_ESP[c] or not c:IsA("Model") then return end
    local e = mkL()
    L_ESP[c] = e

    -- Trigger 1: attribute change
    for _, attr in ipairs({"Opened","IsOpened","IsOpen"}) do
        pcall(function()
            local cn = c:GetAttributeChangedSignal(attr):Connect(function()
                local ok, v = pcall(function() return c:GetAttribute(attr) end)
                if ok and v == true then e.opened = true end
            end)
            table.insert(e.conns, cn)
        end)
    end

    -- Trigger 2: ProximityPrompt.Triggered
    local function hookPrompt(prompt)
        local cn = prompt.Triggered:Connect(function() e.opened = true end)
        table.insert(e.conns, cn)
    end
    for _, d in ipairs(c:GetDescendants()) do
        if d:IsA("ProximityPrompt") then hookPrompt(d) end
    end
    local cDesc = c.DescendantAdded:Connect(function(d)
        if d:IsA("ProximityPrompt") then hookPrompt(d) end
        -- Trigger 3: loot spawns inside
        if d:IsA("Model") or d:IsA("BasePart") then e.opened = true end
    end)
    table.insert(e.conns, cDesc)

    -- Trigger 4: PrimaryPart cleared (container consumed)
    pcall(function()
        local cn = c:GetPropertyChangedSignal("PrimaryPart"):Connect(function()
            if c.PrimaryPart == nil then e.opened = true end
        end)
        table.insert(e.conns, cn)
    end)

    -- Cleanup
    local cAnc = c.AncestryChanged:Connect(function()
        if not c.Parent then removeL(c) end
    end)
    table.insert(e.conns, cAnc)
end

for _, c in ipairs(ContainerRoot:GetDescendants()) do
    if c:IsA("Model") then addL(c) end
end
table.insert(CONN, ContainerRoot.DescendantAdded:Connect(function(c)
    if c:IsA("Model") then task.wait(0.2); addL(c) end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- AIM BUTTON (touch, draggable)
-- ═══════════════════════════════════════════════════════════════════════════
local Gui = Instance.new("ScreenGui")
Gui.Name="PD_V12"; Gui.ResetOnSpawn=false; Gui.IgnoreGuiInset=true
pcall(function() Gui.Parent = CoreGui end)
table.insert(GUI_OBJ, Gui)

local AimBtn = Instance.new("TextButton")
AimBtn.Size             = UDim2.new(0,64,0,64)
AimBtn.Position         = UDim2.new(1,-90,0.5,0)
AimBtn.BackgroundColor3 = Color3.fromRGB(15,15,20)
AimBtn.TextColor3       = Color3.fromRGB(0,200,255)
AimBtn.Font             = Enum.Font.GothamBold
AimBtn.Text             = "AIM"
AimBtn.TextSize         = 14
AimBtn.BorderSizePixel  = 0
AimBtn.Parent           = Gui
local _uic = Instance.new("UICorner"); _uic.CornerRadius=UDim.new(1,0); _uic.Parent=AimBtn
local _uis = Instance.new("UIStroke"); _uis.Color=Color3.fromRGB(0,200,255)
_uis.Thickness=1.5; _uis.Transparency=0.3; _uis.Parent=AimBtn

do
    local drag, dragStart, startPos
    AimBtn.InputBegan:Connect(function(inp)
        local t = inp.UserInputType
        if t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseButton1 then
            drag=true; dragStart=inp.Position; startPos=AimBtn.Position
            CFG._aimHolding=true
            AimBtn.BackgroundColor3=Color3.fromRGB(0,200,255)
            AimBtn.TextColor3      =Color3.fromRGB(15,15,20)
        end
    end)
    AimBtn.InputChanged:Connect(function(inp)
        local t = inp.UserInputType
        if drag and (t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseMovement) then
            local delta = inp.Position - dragStart
            AimBtn.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    AimBtn.InputEnded:Connect(function(inp)
        local t = inp.UserInputType
        if t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseButton1 then
            drag=false; CFG._aimHolding=false
            AimBtn.BackgroundColor3=Color3.fromRGB(15,15,20)
            AimBtn.TextColor3      =Color3.fromRGB(0,200,255)
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- FOV CIRCLE
-- ═══════════════════════════════════════════════════════════════════════════
local fovCircle = safeDraw("Circle")
if fovCircle then
    fovCircle.Thickness = 1.2
    fovCircle.Color     = Color3.fromRGB(0, 200, 255)
    fovCircle.Filled    = false
    fovCircle.NumSides  = 48
    fovCircle.Visible   = false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- RENDER LOOP — all Drawing updates here, executor-safe (no bare `continue`)
-- ═══════════════════════════════════════════════════════════════════════════
local lootAccum  = 0
local MINE_PHASE = 0
local vp_center  = Camera.ViewportSize / 2

-- helper: hide all ESP when staff detected
local function hideAll()
    for _, o in pairs(P_ESP) do hideAllP(o) end
    for _, b in pairs(B_ESP) do hideAllB(b.obj) end
    for _, e in pairs(L_ESP) do hideAllL(e) end
    for _, e in pairs(M_ESP) do hideAllM(e) end
    if fovCircle then fovCircle.Visible = false end
end

-- helper: draw vertical HP bar using two Drawing.Lines
-- barX = left edge of bar, top = screen Y top of box, height = box screen height
local function drawHpBar(bgLine, fillLine, barX, topY, boxH, ratio, visible)
    if not bgLine or not fillLine then return end
    if not visible then
        bgLine.Visible   = false
        fillLine.Visible = false
        return
    end
    local bh = math.max(boxH, 4)
    -- background
    bgLine.From      = Vector2.new(barX, topY)
    bgLine.To        = Vector2.new(barX, topY + bh)
    bgLine.Color     = Color3.fromRGB(0,0,0)
    bgLine.Visible   = true
    -- colored fill from bottom
    local fillH = bh * ratio
    fillLine.From    = Vector2.new(barX, topY + bh)
    fillLine.To      = Vector2.new(barX, topY + bh - fillH)
    fillLine.Color   = Color3.fromHSV(ratio * 0.33, 1, 1)
    fillLine.Visible = true
end

table.insert(CONN, RunService.RenderStepped:Connect(function(dt)

    -- viewport center may change on mobile orientation change
    vp_center = Camera.ViewportSize / 2

    -- staff gate
    if checkStaff() then hideAll(); return end

    local rp = rootPart()
    if not rp then hideAll(); return end

    MINE_PHASE = MINE_PHASE + dt * 3   -- pulse ~3 rad/s

    -- best aim candidate this frame
    local aimTarget, aimWorldPos, bestDist = nil, nil, CFG.AimFOV + 1
    local now = tick()

    -- ── PLAYERS ─────────────────────────────────────────────────────────
    for p, o in pairs(P_ESP) do
        local skip = not p.Parent or p==LP or not CFG.PlayerESP
        if not skip then
            local char = p.Character
            skip = not char
            if not skip then
                local hum   = char:FindFirstChildOfClass("Humanoid")
                local rootP = char:FindFirstChild("HumanoidRootPart")
                skip = not hum or not rootP or hum.Health <= 0
                if not skip then
                    local d = (rootP.Position - rp.Position).Magnitude
                    skip = d > CFG.P_RenderDist
                    if not skip then
                        local bp, bs = getBBox(char)
                        skip = not bp
                        if not skip then
                            local sp, onScreen = w2s(rootP.Position)
                            skip = not onScreen
                            if not skip then

                                -- ── aim candidate check ──────────────────
                                if CFG.Aim and CFG.AimPlayers and CFG._aimHolding then
                                    local aimPart = char:FindFirstChild(CFG.AimPart) or rootP
                                    local ap3     = Camera:WorldToViewportPoint(aimPart.Position)
                                    if ap3.Z > 0 then
                                        local sd = (Vector2.new(ap3.X, ap3.Y) - vp_center).Magnitude
                                        if sd < bestDist then
                                            bestDist = sd; aimTarget = aimPart
                                            aimWorldPos = aimPart.Position
                                        end
                                    end
                                end

                                local col = CFG.P_BoxColor

                                -- corner box
                                drawCornerBox(o.corners, bp, bs, col,
                                    CFG.P_CornerBox)

                                -- subtle fill
                                if o.fill then
                                    o.fill.Visible = CFG.P_Fill
                                    if CFG.P_Fill then
                                        o.fill.Position     = bp
                                        o.fill.Size         = bs
                                        o.fill.Color        = CFG.P_FillColor
                                        o.fill.Transparency = 0.82
                                    end
                                end

                                -- HP bar (3px line, left of box, gap 5px)
                                local ratio = math.clamp(hum.Health/hum.MaxHealth,0,1)
                                drawHpBar(o.hpBgLine, o.hpFillLine,
                                    bp.X - 7, bp.Y, bs.Y, ratio, CFG.P_Health)

                                -- HP numeric text (small, right of bar, top-align)
                                if o.hpText then
                                    o.hpText.Visible = CFG.P_Health
                                    if CFG.P_Health then
                                        o.hpText.Text     = math.floor(hum.Health)
                                        o.hpText.Color    = Color3.fromHSV(ratio*0.33,1,1)
                                        o.hpText.Position = Vector2.new(bp.X + bs.X + 10, bp.Y)
                                        o.hpText.Center   = false
                                    end
                                end

                                -- Name — large, white, centered above box
                                if o.name then
                                    o.name.Visible = CFG.P_Name
                                    if CFG.P_Name then
                                        o.name.Text     = p.DisplayName
                                        o.name.Color    = CFG.P_NameColor
                                        o.name.Size     = 14
                                        o.name.Position = Vector2.new(sp.X, bp.Y - 20)
                                    end
                                end

                                -- Distance row — smaller, dimmer, below name
                                if o.dist then
                                    o.dist.Visible = CFG.P_Dist
                                    if CFG.P_Dist then
                                        local distTxt = math.floor(d).."m"
                                        local tool = char:FindFirstChildOfClass("Tool")
                                        if CFG.P_Weapon and tool then
                                            distTxt = distTxt.." · "..tool.Name
                                        end
                                        o.dist.Text     = distTxt
                                        o.dist.Color    = CFG.P_DistColor
                                        o.dist.Size     = 11
                                        o.dist.Position = Vector2.new(sp.X, bp.Y - 7)
                                    end
                                end

                                -- Weapon line (kept but merged into dist row above)
                                if o.weapon then o.weapon.Visible = false end

                                -- Tracer from screen bottom center to player feet
                                if o.tracer then
                                    o.tracer.Visible = CFG.P_Tracer
                                    if CFG.P_Tracer then
                                        o.tracer.From  = vp_center + Vector2.new(0, Camera.ViewportSize.Y/2)
                                        o.tracer.To    = Vector2.new(sp.X, bp.Y + bs.Y)
                                        o.tracer.Color = CFG.P_TracerColor
                                        o.tracer.Thickness = 1
                                    end
                                end

                                -- Skeleton
                                if o.skel then
                                    local bones = char:FindFirstChild("LowerTorso") and R15 or R6
                                    for i = 1, #o.skel do
                                        local line = o.skel[i]
                                        if CFG.P_Skeleton and bones[i] then
                                            local pa = char:FindFirstChild(bones[i][1])
                                            local pb = char:FindFirstChild(bones[i][2])
                                            if pa and pb then
                                                local sa, va = w2s(pa.Position)
                                                local sb, vb = w2s(pb.Position)
                                                if va and vb then
                                                    line.Visible = true
                                                    line.From    = sa; line.To = sb
                                                    line.Color   = CFG.P_SkelColor
                                                    line.Thickness = 1
                                                else
                                                    line.Visible = false
                                                end
                                            else
                                                line.Visible = false
                                            end
                                        else
                                            line.Visible = false
                                        end
                                    end
                                end

                            end -- onScreen
                        end -- bbox
                    end -- renderDist
                end -- hum/health
            end -- char
        end -- p.Parent / LP / PlayerESP
        if skip then hideAllP(o) end
    end

    -- ── BOTS ────────────────────────────────────────────────────────────
    for m, b in pairs(B_ESP) do
        local o, data = b.obj, b.data
        local skip = not m.Parent or not CFG.BotESP
        if not skip then
            local hum   = m:FindFirstChildOfClass("Humanoid")
            local rootP = m:FindFirstChild("HumanoidRootPart")
            skip = not hum or not rootP or hum.Health <= 0
            if not skip then
                local d = (rootP.Position - rp.Position).Magnitude
                skip = d > CFG.B_RenderDist
                if not skip then
                    local bp, bs = getBBox(m)
                    skip = not bp
                    if not skip then
                        local sp, onScreen = w2s(rootP.Position)
                        skip = not onScreen
                        if not skip then

                            -- aim candidate
                            if CFG.Aim and CFG.AimBots and CFG._aimHolding then
                                local aimPart = m:FindFirstChild(CFG.AimPart) or rootP
                                local ap3     = Camera:WorldToViewportPoint(aimPart.Position)
                                if ap3.Z > 0 then
                                    local sd = (Vector2.new(ap3.X,ap3.Y) - vp_center).Magnitude
                                    if sd < bestDist then
                                        bestDist=sd; aimTarget=aimPart
                                        aimWorldPos=aimPart.Position
                                    end
                                end
                            end

                            local col = data.color

                            -- corner box colored by tier
                            drawCornerBox(o.corners, bp, bs, col, CFG.B_CornerBox)

                            -- subtle fill
                            if o.fill then
                                o.fill.Visible = CFG.B_Fill
                                if CFG.B_Fill then
                                    o.fill.Position     = bp
                                    o.fill.Size         = bs
                                    o.fill.Color        = col
                                    o.fill.Transparency = 0.84
                                end
                            end

                            -- HP bar
                            local ratio = math.clamp(hum.Health/hum.MaxHealth,0,1)
                            drawHpBar(o.hpBgLine, o.hpFillLine,
                                bp.X - 7, bp.Y, bs.Y, ratio, CFG.B_Health)

                            -- Name — tier-colored, with tier icon
                            if o.name then
                                o.name.Visible = CFG.B_Name
                                if CFG.B_Name then
                                    local sfx = data.tier==4 and " ☠"
                                             or data.tier==3 and " ⚠"
                                             or data.tier==2 and " ◆"
                                             or " ·"
                                    o.name.Text     = m.Name .. sfx
                                    o.name.Color    = col
                                    o.name.Size     = 13
                                    o.name.Position = Vector2.new(sp.X, bp.Y - 20)
                                end
                            end

                            -- Info row: distance + HP numeric, dimmer
                            if o.info then
                                o.info.Visible = CFG.B_Dist
                                if CFG.B_Dist then
                                    o.info.Text     = math.floor(d).."m  "
                                                    ..math.floor(hum.Health).."hp"
                                    o.info.Color    = Color3.fromRGB(160,160,160)
                                    o.info.Size     = 10
                                    o.info.Position = Vector2.new(sp.X, bp.Y - 8)
                                end
                            end

                            -- Tracer
                            if o.tracer then
                                o.tracer.Visible = CFG.B_Tracer
                                if CFG.B_Tracer then
                                    o.tracer.From  = vp_center + Vector2.new(0, Camera.ViewportSize.Y/2)
                                    o.tracer.To    = Vector2.new(sp.X, bp.Y + bs.Y)
                                    o.tracer.Color = col
                                    o.tracer.Thickness = 1
                                end
                            end

                        end -- onScreen
                    end -- bbox
                end -- renderDist
            end -- hum/health
        end -- parent/BotESP
        if skip then hideAllB(o) end
    end

    -- ── MINES (per-frame, cheap) ─────────────────────────────────────────
    if CFG.MineESP then
        local pulse = math.abs(math.sin(MINE_PHASE))  -- 0..1
        for obj, e in pairs(M_ESP) do
            local mskip = not obj.Parent
            if not mskip then
                local pos
                if obj:IsA("BasePart") then
                    pos = obj.Position
                elseif obj:IsA("Model") then
                    local pp = obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart")
                    if pp then pos = pp.Position else mskip = true end
                else
                    mskip = true
                end
                if not mskip then
                    local md = (pos - rp.Position).Magnitude
                    if md > CFG.M_RenderDist then
                        mskip = true
                    else
                        local sp, onScr = w2s(pos)
                        if not onScr then
                            mskip = true
                        else
                            local bright = 100 + math.floor(pulse * 155)
                            local mCol   = Color3.fromRGB(255, bright, bright)
                            local radius = 10 + pulse * 5

                            if e.circle then
                                e.circle.Visible   = true
                                e.circle.Position  = sp
                                e.circle.Radius    = radius
                                e.circle.Color     = mCol
                                e.circle.Thickness = 1 + pulse * 1.5
                            end
                            local cr = 6
                            if e.cross1 then
                                e.cross1.Visible = true
                                e.cross1.From = sp + Vector2.new(-cr,-cr)
                                e.cross1.To   = sp + Vector2.new( cr, cr)
                                e.cross1.Color= Color3.fromRGB(255,60,60)
                            end
                            if e.cross2 then
                                e.cross2.Visible = true
                                e.cross2.From = sp + Vector2.new( cr,-cr)
                                e.cross2.To   = sp + Vector2.new(-cr, cr)
                                e.cross2.Color= Color3.fromRGB(255,60,60)
                            end
                            if e.lbl then
                                e.lbl.Visible   = true
                                e.lbl.Text      = "⚠ MINE  "..math.floor(md).."m"
                                e.lbl.Position  = sp + Vector2.new(0, radius + 8)
                                e.lbl.Color     = mCol
                            end
                        end
                    end
                end
            end
            if mskip then hideAllM(e) end
        end
    else
        for _, e in pairs(M_ESP) do hideAllM(e) end
    end

    -- ── LOOT (throttled 4× / sec) ────────────────────────────────────────
    lootAccum = lootAccum + dt
    if lootAccum >= 0.25 then
        lootAccum = lootAccum - 0.25
        for c, e in pairs(L_ESP) do
            local lskip = not c.Parent or e.opened or not CFG.LootESP
            if not lskip then
                local pp = c.PrimaryPart or c:FindFirstChildOfClass("BasePart")
                lskip = not pp
                if not lskip then
                    local ld = (pp.Position - rp.Position).Magnitude
                    lskip = ld > CFG.L_RenderDist
                    if not lskip then
                        local sp, onScr = w2s(pp.Position)
                        lskip = not onScr
                        if not lskip then
                            local dn   = c:GetAttribute("DisplayName") or c.Name
                            local prio = 0
                            for k,v in pairs(LOOT_PRIO) do
                                if dn:find(k,1,true) then prio=v; break end
                            end
                            local col     = lootColor(prio)
                            local icon    = CFG.L_ShowIcons and (lootIcon(dn).." ") or ""
                            local nameTxt = icon .. dn
                            local tierTag = prio>=5 and " [RARE]"
                                         or prio>=4 and " [MIL]"
                                         or prio>=3 and " [MED]"
                                         or prio>=2 and " [COM]"
                                         or ""
                            local infoTxt = math.floor(ld).."m"..tierTag

                            local txtW = #nameTxt * 6
                            local padX, padY = 6, 4

                            if e.backdrop then
                                e.backdrop.Visible      = true
                                e.backdrop.Position     = Vector2.new(sp.X - txtW/2 - padX, sp.Y - padY)
                                e.backdrop.Size         = Vector2.new(txtW + padX*2, 32)
                                e.backdrop.Color        = Color3.new(0,0,0)
                                e.backdrop.Transparency = 0.5
                            end
                            if e.lblName then
                                e.lblName.Visible   = true
                                e.lblName.Text      = nameTxt
                                e.lblName.Color     = col
                                e.lblName.Position  = Vector2.new(sp.X, sp.Y)
                            end
                            if e.lblInfo then
                                e.lblInfo.Visible   = true
                                e.lblInfo.Text      = infoTxt
                                e.lblInfo.Color     = Color3.fromRGB(160,160,160)
                                e.lblInfo.Position  = Vector2.new(sp.X, sp.Y + 14)
                            end
                        end
                    end
                end
            end
            if lskip then hideAllL(e) end
        end
    end

    -- ── AIM (safety-gated) ───────────────────────────────────────────────
    if CFG.Aim and CFG._aimHolding then

        -- sticky: if we had a lock and it's still fresh, prefer the sticky target
        local sObj = CFG._aimStickyObj
        if sObj and sObj.Parent and (now - CFG._aimStickyT) < CFG.AimStickyTime then
            -- carry forward sticky target if it's closer than the new best
            local ap3 = Camera:WorldToViewportPoint(sObj.Position)
            if ap3.Z > 0 then
                local sd = (Vector2.new(ap3.X, ap3.Y) - vp_center).Magnitude
                if sd < CFG.AimFOV * 1.3 then
                    -- keep sticky: don't override aimTarget only if no better found
                    if not aimTarget then
                        aimTarget   = sObj
                        aimWorldPos = sObj.Position
                    end
                end
            end
        end

        if aimTarget and aimWorldPos then
            -- update sticky state
            CFG._aimStickyObj = aimTarget
            CFG._aimStickyT   = now

            -- angle-gate: abort if camera is already far off
            local camPos = Camera.CFrame.Position
            local toTarget = (aimWorldPos - camPos).Unit
            local camLook  = Camera.CFrame.LookVector
            local dotVal   = camLook:Dot(toTarget)
            local angleDeg = math.deg(math.acos(math.clamp(dotVal,-1,1)))

            if angleDeg <= CFG.AimMaxAngle then
                -- velocity prediction
                if CFG._aimPrevPos and dt > 0 then
                    local el = now - CFG._aimPrevTime
                    if el > 0 and el < 0.5 then
                        CFG._aimVel = CFG._aimVel:Lerp(
                            (aimWorldPos - CFG._aimPrevPos) / el, 0.3)
                    end
                end
                CFG._aimPrevPos  = aimWorldPos
                CFG._aimPrevTime = now

                local tPos = aimWorldPos + CFG._aimVel * CFG.AimPrediction
                if CFG.AimHumanize > 0 then
                    tPos = tPos + Vector3.new(
                        (math.random()-0.5)*CFG.AimHumanize,
                        (math.random()-0.5)*CFG.AimHumanize,
                        0) * 2
                end

                local look  = CFrame.lookAt(camPos, tPos)
                local alpha = math.clamp(CFG.AimSmooth * dt * 60, 0.02, 0.45)
                pcall(function() Camera.CFrame = Camera.CFrame:Lerp(look, alpha) end)
            end
        else
            -- no target — decay velocity so prediction doesn't drift
            CFG._aimVel = CFG._aimVel * 0.85
        end
    else
        -- button not held — reset state
        CFG._aimVel       = Vector3.new(0,0,0)
        CFG._aimPrevPos   = nil
        CFG._aimStickyObj = nil
    end

    -- FOV circle
    if fovCircle then
        if CFG.Aim and CFG._aimHolding then
            fovCircle.Position = vp_center
            fovCircle.Radius   = CFG.AimFOV
            fovCircle.Visible  = true
        else
            fovCircle.Visible  = false
        end
    end

end))  -- end RenderStepped

-- ═══════════════════════════════════════════════════════════════════════════
-- RAYFIELD UI
-- ═══════════════════════════════════════════════════════════════════════════
local ok, Rayfield = pcall(function()
    return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)
if not ok or not Rayfield then
    warn("[PD v12] Rayfield unavailable — features active without UI")
    Rayfield = nil
end
_G.PD_Rayfield = Rayfield

if Rayfield then
    local function hookRayfieldGui(g)
        table.insert(CONN, g:GetPropertyChangedSignal("Enabled"):Connect(function()
            if not g.Enabled then hideAll() end
        end))
    end
    local function scanRF(parent)
        for _,v in ipairs(parent:GetChildren()) do
            if v.Name:lower():find("rayfield",1,true) then hookRayfieldGui(v); return true end
        end
        return false
    end
    if not scanRF(CoreGui) and not scanRF(LP.PlayerGui) then
        local c1, c2
        c1 = CoreGui.ChildAdded:Connect(function(v)
            if v.Name:lower():find("rayfield",1,true) then
                hookRayfieldGui(v); c1:Disconnect(); if c2 then c2:Disconnect() end end
        end)
        c2 = LP.PlayerGui.ChildAdded:Connect(function(v)
            if v.Name:lower():find("rayfield",1,true) then
                hookRayfieldGui(v); c2:Disconnect(); if c1 then c1:Disconnect() end end
        end)
        table.insert(CONN,c1); table.insert(CONN,c2)
    end

    local Window = Rayfield:CreateWindow({
        Name           = "Project Delta — v12",
        LoadingTitle   = "olliE's bench",
        LoadingSubtitle= "Unified / Mobile / Final",
        ConfigurationSaving={Enabled=true,FolderName="PD_V12",FileName="cfg"},
        Discord={Enabled=false}, KeySystem=false,
    })

    local CombatTab = Window:CreateTab("⚔ Combat",   4483362458)
    local EspTab    = Window:CreateTab("👁 ESP",      4483362458)
    local VisTab    = Window:CreateTab("🌐 Visuals",  4483362458)
    local SetTab    = Window:CreateTab("🛡 Safety",   4483362458)

    -- Combat
    CombatTab:CreateSection("Aim")
    CombatTab:CreateToggle({Name="Enable Aim",     CurrentValue=false, Flag="Aim_On",    Callback=function(v) CFG.Aim=v end})
    CombatTab:CreateSlider({Name="Smoothness",     Range={0.02,0.30},  Increment=0.01,   CurrentValue=0.12,  Flag="Aim_Smooth",  Callback=function(v) CFG.AimSmooth=v end})
    CombatTab:CreateSlider({Name="FOV Radius",     Range={30,300},     Increment=5,      CurrentValue=160,   Flag="Aim_FOV",     Callback=function(v) CFG.AimFOV=v end})
    CombatTab:CreateSlider({Name="Max Angle (°)",  Range={1,30},       Increment=1,      CurrentValue=8,     Flag="Aim_Angle",   Callback=function(v) CFG.AimMaxAngle=v end})
    CombatTab:CreateDropdown({Name="Target Part",  Options={"Head","UpperTorso","HumanoidRootPart"}, CurrentOption={"Head"}, Flag="Aim_Part", Callback=function(opt) CFG.AimPart=type(opt)=="table" and opt[1] or opt end})
    CombatTab:CreateSlider({Name="Humanization",   Range={0,1},        Increment=0.05,   CurrentValue=0.35,  Flag="Aim_Human",   Callback=function(v) CFG.AimHumanize=v end})
    CombatTab:CreateSlider({Name="Prediction",     Range={0,0.15},     Increment=0.005,  CurrentValue=0.045, Flag="Aim_Pred",    Callback=function(v) CFG.AimPrediction=v end})
    CombatTab:CreateSlider({Name="Sticky Time (s)",Range={0,0.5},      Increment=0.05,   CurrentValue=0.15,  Flag="Aim_Sticky",  Callback=function(v) CFG.AimStickyTime=v end})
    CombatTab:CreateToggle({Name="Aim Bots",       CurrentValue=true,  Flag="Aim_Bots",  Callback=function(v) CFG.AimBots=v end})
    CombatTab:CreateToggle({Name="Aim Players",    CurrentValue=false, Flag="Aim_Players",Callback=function(v) CFG.AimPlayers=v end})

    CombatTab:CreateSection("Gun Mods (UAC-safe)")
    CombatTab:CreateToggle({Name="No Recoil",      CurrentValue=false, Flag="G_Recoil",  Callback=function(v) CFG.NoRecoil=v end})
    CombatTab:CreateToggle({Name="No Spread",      CurrentValue=false, Flag="G_Spread",  Callback=function(v) CFG.NoSpread=v end})
    CombatTab:CreateToggle({Name="Instant Reload", CurrentValue=false, Flag="G_Reload",  Callback=function(v) CFG.InstantReload=v end})

    -- ESP
    EspTab:CreateSection("Players")
    EspTab:CreateToggle({Name="Player ESP",    CurrentValue=true,  Flag="P_ESP",     Callback=function(v) CFG.PlayerESP=v end})
    EspTab:CreateToggle({Name="Corner Box",    CurrentValue=true,  Flag="P_CBox",    Callback=function(v) CFG.P_CornerBox=v end})
    EspTab:CreateToggle({Name="Fill",          CurrentValue=true,  Flag="P_Fill",    Callback=function(v) CFG.P_Fill=v end})
    EspTab:CreateToggle({Name="Name",          CurrentValue=true,  Flag="P_Name",    Callback=function(v) CFG.P_Name=v end})
    EspTab:CreateToggle({Name="Distance",      CurrentValue=true,  Flag="P_Dist",    Callback=function(v) CFG.P_Dist=v end})
    EspTab:CreateToggle({Name="Health Bar",    CurrentValue=true,  Flag="P_HP",      Callback=function(v) CFG.P_Health=v end})
    EspTab:CreateToggle({Name="Skeleton",      CurrentValue=true,  Flag="P_Skel",    Callback=function(v) CFG.P_Skeleton=v end})
    EspTab:CreateToggle({Name="Weapon in Dist",CurrentValue=true,  Flag="P_Weapon",  Callback=function(v) CFG.P_Weapon=v end})
    EspTab:CreateToggle({Name="Tracer",        CurrentValue=false, Flag="P_Tracer",  Callback=function(v) CFG.P_Tracer=v end})
    EspTab:CreateSlider({Name="Max Distance",  Range={100,2000},   Increment=50,     CurrentValue=500,   Flag="P_DistMax", Callback=function(v) CFG.P_RenderDist=v end})

    EspTab:CreateSection("Bots (Hostile Only)")
    EspTab:CreateToggle({Name="Bot ESP",       CurrentValue=true,  Flag="B_ESP",     Callback=function(v) CFG.BotESP=v end})
    EspTab:CreateToggle({Name="Corner Box",    CurrentValue=true,  Flag="B_CBox",    Callback=function(v) CFG.B_CornerBox=v end})
    EspTab:CreateToggle({Name="Fill",          CurrentValue=true,  Flag="B_Fill",    Callback=function(v) CFG.B_Fill=v end})
    EspTab:CreateToggle({Name="Name",          CurrentValue=true,  Flag="B_Name",    Callback=function(v) CFG.B_Name=v end})
    EspTab:CreateToggle({Name="Distance & HP", CurrentValue=true,  Flag="B_Dist",    Callback=function(v) CFG.B_Dist=v end})
    EspTab:CreateToggle({Name="Health Bar",    CurrentValue=true,  Flag="B_HP",      Callback=function(v) CFG.B_Health=v end})
    EspTab:CreateToggle({Name="Tracer",        CurrentValue=false, Flag="B_Tracer",  Callback=function(v) CFG.B_Tracer=v end})
    EspTab:CreateSlider({Name="Max Distance",  Range={50,1500},    Increment=50,     CurrentValue=300,   Flag="B_DistMax", Callback=function(v) CFG.B_RenderDist=v end})

    EspTab:CreateSection("Loot (Instant-Hide on Open)")
    EspTab:CreateToggle({Name="Loot ESP",      CurrentValue=true,  Flag="L_ESP",     Callback=function(v) CFG.LootESP=v end})
    EspTab:CreateToggle({Name="Show Icons",    CurrentValue=true,  Flag="L_Icons",   Callback=function(v) CFG.L_ShowIcons=v end})
    EspTab:CreateSlider({Name="Max Distance",  Range={50,1000},    Increment=25,     CurrentValue=250,   Flag="L_DistMax", Callback=function(v) CFG.L_RenderDist=v end})

    EspTab:CreateSection("Mines / Traps")
    EspTab:CreateToggle({Name="Mine ESP",      CurrentValue=true,  Flag="M_ESP",     Callback=function(v) CFG.MineESP=v end})
    EspTab:CreateSlider({Name="Max Distance",  Range={50,500},     Increment=25,     CurrentValue=200,   Flag="M_DistMax", Callback=function(v) CFG.M_RenderDist=v end})

    -- Visuals
    VisTab:CreateSection("World")
    VisTab:CreateToggle({Name="Fullbright",    CurrentValue=false, Flag="FB",        Callback=function(v)
        CFG.Fullbright=v
        pcall(function()
            if v then
                Lighting.Brightness=2; Lighting.Ambient=Color3.new(1,1,1)
                Lighting.OutdoorAmbient=Color3.new(1,1,1)
                Lighting.GlobalShadows=false; Lighting.ClockTime=14; Lighting.FogEnd=1e5
            else
                Lighting.Brightness=1; Lighting.Ambient=Color3.fromRGB(70,70,70)
                Lighting.OutdoorAmbient=Color3.fromRGB(128,128,128)
                Lighting.GlobalShadows=true
            end
        end)
    end})

    -- Safety + Colors
    SetTab:CreateSection("Safety")
    SetTab:CreateToggle({Name="Staff Protection",CurrentValue=true, Flag="Staff",     Callback=function(v) CFG.StaffProtection=v end})
    SetTab:CreateSection("ESP Colors")
    SetTab:CreateColorPicker({Name="Player Box / Corners",Color=CFG.P_BoxColor,  Flag="C_Box",   Callback=function(c) CFG.P_BoxColor=c end})
    SetTab:CreateColorPicker({Name="Player Fill",         Color=CFG.P_FillColor, Flag="C_Fill",  Callback=function(c) CFG.P_FillColor=c end})
    SetTab:CreateColorPicker({Name="Player Name",         Color=CFG.P_NameColor, Flag="C_Name",  Callback=function(c) CFG.P_NameColor=c end})
    SetTab:CreateColorPicker({Name="Skeleton",            Color=CFG.P_SkelColor, Flag="C_Skel",  Callback=function(c) CFG.P_SkelColor=c end})
    SetTab:CreateColorPicker({Name="Tracer",              Color=CFG.P_TracerColor,Flag="C_Tracer",Callback=function(c) CFG.P_TracerColor=c end})

    Rayfield:Notify({
        Title   = "Project Delta v12",
        Content = "Corner-box ESP · Mine pulse · Rich labels · Aim safety",
        Duration= 5,
    })
end

-- ═══════════════════════════════════════════════════════════════════════════
-- TELEPORT CLEANUP
-- ═══════════════════════════════════════════════════════════════════════════
table.insert(CONN, LP.OnTeleport:Connect(function()
    pcall(function() getgenv().PD_V12_DESTROY() end)
end))
