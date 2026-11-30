-- Project Delta — Unified Mobile v18
-- olliE bench / Delta Executor / Android
-- UAC-safe: no speed, no jump, no teleport
--
-- v18 changes vs v17:
--   [FIX] Loot hide: ProximityPrompt event was "Triggered" (non-existent) →
--         corrected to "PromptTriggered"; purgeContainer now immediately wipes
--         the entry from L_ESP so the render loop skips it that same frame.
--   [FIX] Loot hookPrompt: also hooks DescendantAdded for late-spawned prompts
--         using the same corrected event name.
--   [NEW] RGB split: separate hue clocks + toggle for Players and Bots.
--         Per-element RGB control — Box, Fill, Tracer, Nickname, Distance,
--         Skeleton — each has its own toggle under the RGB tab.
--         When an element's RGB toggle is off its static colour picker is live.
--   [NEW] Bot RGB: separate hue clock with its own speed slider.
--   [NEW] RGB tab reorganised: Player RGB section / Bot RGB section / static
--         colour pickers for both groups.
--   [FIX] Rayfield Visuals tab (Fullbright) kept in VT; Safety tab now only
--         holds Staff Protection. RGB moved to dedicated "RGB" tab.
--   [KEEP] All v17 loot-open paths (attr, BoolValue, DescendantRemoving, etc.)
--          retained; purge now also clears drawings immediately.

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local CoreGui    = game:GetService("CoreGui")
local LP         = Players.LocalPlayer
local Camera     = Workspace.CurrentCamera

-- ── single-instance guard ────────────────────────────────────────────────
if getgenv().PD_V18_LOADED then
    pcall(function() getgenv().PD_V18_DESTROY() end)
    task.wait(0.3)
end
getgenv().PD_V18_LOADED = true

local CONN, DRAWN, GUI_OBJ = {}, {}, {}

local STUB_MT = {}
STUB_MT.__index    = function() return nil end
STUB_MT.__newindex = function() end
local function stub() return setmetatable({}, STUB_MT) end
local function isStub(d) return getmetatable(d) == STUB_MT end

local function safeDraw(class)
    local ok, obj = pcall(Drawing.new, class)
    if ok and obj then table.insert(DRAWN, obj); return obj end
    return stub()
end
local function safeRemove(d)
    if d and not isStub(d) then pcall(function() d:Remove() end) end
end
local function clearAll()
    for _, o in ipairs(DRAWN)   do pcall(function() o:Remove()    end) end
    for _, c in ipairs(CONN)    do pcall(function() c:Disconnect() end) end
    for _, g in ipairs(GUI_OBJ) do pcall(function() g:Destroy()   end) end
    DRAWN, CONN, GUI_OBJ = {}, {}, {}
    if _G.PD_Rayfield18 and _G.PD_Rayfield18.Destroy then
        pcall(function() _G.PD_Rayfield18:Destroy() end)
    end
end
getgenv().PD_V18_DESTROY = function()
    clearAll(); getgenv().PD_V18_LOADED = false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- CONFIG
-- ═══════════════════════════════════════════════════════════════════════════
local CFG = {
    -- ── Player ESP ──
    PlayerESP=true,
    P_CornerBox=true, P_Fill=true,
    P_Health=true, P_Name=true, P_Dist=true,
    P_Tracer=false, P_Skeleton=true, P_Weapon=true,
    P_TeamColor=false,
    P_RenderDist=500,

    -- Static player colours (used when that element's RGB flag is off)
    P_BoxColor    = Color3.fromRGB(0,200,255),
    P_FillColor   = Color3.fromRGB(0,200,255),
    P_SkelColor   = Color3.fromRGB(255,180,0),
    P_NameColor   = Color3.fromRGB(255,255,255),
    P_DistColor   = Color3.fromRGB(160,160,160),
    P_TracerColor = Color3.fromRGB(255,60,60),

    -- Per-element RGB toggles for players
    P_RGB_Box     = false,
    P_RGB_Fill    = false,
    P_RGB_Skel    = false,
    P_RGB_Name    = false,
    P_RGB_Dist    = false,
    P_RGB_Tracer  = false,

    -- Player RGB clock
    P_RgbSpeed = 0.6,

    -- ── Bot ESP ──
    BotESP=true,
    B_CornerBox=true, B_Fill=true,
    B_Health=true, B_Name=true, B_Dist=true,
    B_Tracer=false,
    B_RenderDist=300,

    -- Static bot colours
    B_BoxColor    = Color3.fromRGB(180,180,180),
    B_FillColor   = Color3.fromRGB(180,180,180),
    B_NameColor   = Color3.fromRGB(220,220,220),
    B_DistColor   = Color3.fromRGB(165,165,165),
    B_TracerColor = Color3.fromRGB(255,60,60),

    -- Per-element RGB toggles for bots
    B_RGB_Box     = false,
    B_RGB_Fill    = false,
    B_RGB_Name    = false,
    B_RGB_Dist    = false,
    B_RGB_Tracer  = false,

    -- Bot RGB clock
    B_RgbSpeed = 0.6,

    -- ── Loot / Mine ──
    LootESP=true, L_RenderDist=250,
    MineESP=true, M_RenderDist=200,

    -- ── Aim ──
    Aim=false,
    AimSmooth=0.12, AimFOV=160, AimPart="Head",
    AimBots=true, AimPlayers=false,
    AimHumanize=0.35, AimPrediction=0.045,
    AimMaxAngle=8,
    AimStickyTime=0.15,

    -- ── Misc ──
    NoRecoil=false, NoSpread=false, InstantReload=false,
    Fullbright=false,
    StaffProtection=true,

    -- ── Internal ──
    _aimVel=Vector3.new(0,0,0), _aimPrevPos=nil, _aimPrevTime=0,
    _aimHolding=false,
    _aimStickyObj=nil, _aimStickyT=0,
    _lastStaffCheck=0,
}

-- ── Rainbow hue clocks ───────────────────────────────────────────────────
local _pHue = 0   -- player hue
local _bHue = 0   -- bot hue

-- ── Live RGB colours (updated each RenderStepped) ───────────────────────
local pRGB = Color3.fromHSV(0,1,1)
local bRGB = Color3.fromHSV(0.5,1,1)

local function pCol(flag, staticCol)
    return CFG[flag] and pRGB or staticCol
end
local function bCol(flag, staticCol)
    return CFG[flag] and bRGB or staticCol
end

-- ═══════════════════════════════════════════════════════════════════════════
-- NPC DATABASE
-- ═══════════════════════════════════════════════════════════════════════════
local HOSTILE = {
    ["Highway Rat"]          ={tier=1,color=Color3.fromRGB(255,200,100)},
    ["Wasteland Rat"]        ={tier=1,color=Color3.fromRGB(255,200,100)},
    ["East Bandit"]          ={tier=1,color=Color3.fromRGB(255,180,80)},
    ["West Bandit"]          ={tier=1,color=Color3.fromRGB(255,180,80)},
    ["Highway Bandit"]       ={tier=2,color=Color3.fromRGB(255,140,0)},
    ["Wasteland Bandit"]     ={tier=2,color=Color3.fromRGB(255,140,0)},
    ["Sniper Bandit"]        ={tier=2,color=Color3.fromRGB(255,100,0)},
    ["Marksman Bandit"]      ={tier=2,color=Color3.fromRGB(255,100,0)},
    ["Anton Guard"]          ={tier=3,color=Color3.fromRGB(230,60,60)},
    ["Occupant Soldier"]     ={tier=3,color=Color3.fromRGB(80,80,200)},
    ["Occupant Sniper"]      ={tier=3,color=Color3.fromRGB(80,80,200)},
    ["Occupant Survey Team"] ={tier=3,color=Color3.fromRGB(80,80,200)},
    ["UNO Soldier"]          ={tier=3,color=Color3.fromRGB(100,200,100)},
    ["Anton"]                ={tier=4,color=Color3.fromRGB(255,36,0)},
    ["Dozer"]                ={tier=4,color=Color3.fromRGB(180,0,0)},
    ["Whisper"]              ={tier=4,color=Color3.fromRGB(200,0,255)},
    ["Death"]                ={tier=4,color=Color3.fromRGB(255,0,0)},
    ["Griff"]                ={tier=4,color=Color3.fromRGB(255,36,0)},
    ["Scav King"]            ={tier=4,color=Color3.fromRGB(255,100,0)},
    ["MI-24V"]               ={tier=4,color=Color3.fromRGB(255,50,50)},
    ["BTR-80"]               ={tier=4,color=Color3.fromRGB(200,50,50)},
}
local PEACEFUL = {Tarmo=true,Nurse=true,Mihkel=true,George=true,
    Seryozha=true,Jake=true,Broker=true,Designer=true,Guide=true,Anna=true}

local function classify(m)
    if Players:GetPlayerFromCharacter(m) then return nil end
    if PEACEFUL[m.Name] then return nil end
    local d = HOSTILE[m.Name]; if d then return d end
    if m:FindFirstChildOfClass("Humanoid") then
        return {tier=0, color=Color3.fromRGB(180,180,180)}
    end
    return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- DRAWING PRIMITIVES
-- ═══════════════════════════════════════════════════════════════════════════
local function w2s(pos)
    local p, vis = Camera:WorldToViewportPoint(pos)
    return Vector2.new(p.X, p.Y), vis and p.Z > 0
end
local function myRoot()
    local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart")
end

local function dLine(thick, col)
    local l = safeDraw("Line")
    l.Thickness = thick or 1; l.Color = col or Color3.new(1,1,1); l.Visible = false
    return l
end
local function dSquare(thick, filled)
    local s = safeDraw("Square")
    s.Thickness = thick or 1; s.Filled = filled or false; s.Visible = false
    return s
end
local function dText(sz, font)
    local t = safeDraw("Text")
    t.Size = sz or 13; t.Center = true; t.Outline = true
    t.OutlineColor = Color3.new(0,0,0)
    t.Font = font or 3
    t.Visible = false
    return t
end
local function dCircle()
    local c = safeDraw("Circle")
    c.Thickness=1.5; c.Filled=false; c.NumSides=24; c.Visible=false
    return c
end

-- ── Corner box ───────────────────────────────────────────────────────────
local CORNER_FRAC = 0.26
local function newCornerBox(col)
    local t = {}
    for i = 1, 8 do t[i] = dLine(1.6, col or Color3.fromRGB(0,200,255)) end
    return t
end
local function hideCorners(cb)
    for i = 1, 8 do local l = rawget(cb,i); if l then l.Visible=false end end
end
local function drawCornerBox(cb, bp, bs, col, show)
    if not show then hideCorners(cb); return end
    local lx = math.max(bs.X * CORNER_FRAC, 5)
    local ly = math.max(bs.Y * CORNER_FRAC, 5)
    local x1,y1 = bp.X, bp.Y
    local x2,y2 = bp.X+bs.X, bp.Y+bs.Y
    local function set(i,fx,fy,tx,ty)
        local l=cb[i]
        if l then l.From=Vector2.new(fx,fy); l.To=Vector2.new(tx,ty); l.Color=col; l.Visible=true end
    end
    set(1,x1,y1,x1+lx,y1); set(2,x1,y1,x1,y1+ly)
    set(3,x2,y1,x2-lx,y1); set(4,x2,y1,x2,y1+ly)
    set(5,x1,y2,x1+lx,y2); set(6,x1,y2,x1,y2-ly)
    set(7,x2,y2,x2-lx,y2); set(8,x2,y2,x2,y2-ly)
end

local function drawHpBar(bg, fill, barX, topY, boxH, ratio, show)
    if not show then bg.Visible=false; fill.Visible=false; return end
    local h = math.max(boxH, 4)
    bg.From=Vector2.new(barX,topY); bg.To=Vector2.new(barX,topY+h)
    bg.Color=Color3.new(0,0,0); bg.Visible=true
    local fh = h * ratio
    fill.From=Vector2.new(barX,topY+h); fill.To=Vector2.new(barX,topY+h-fh)
    fill.Color=Color3.fromHSV(ratio*0.33,1,1); fill.Visible=true
end

-- ═══════════════════════════════════════════════════════════════════════════
-- SKELETON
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
    {"Torso","Left Arm"}, {"Torso","Right Arm"},
    {"Torso","Left Leg"}, {"Torso","Right Leg"},
}
local SKEL_N = #R15

local function FindPartDeep(model, name)
    local c = model:FindFirstChild(name)
    if c and c:IsA("BasePart") then return c end
    for _, d in ipairs(model:GetDescendants()) do
        if d.Name == name and d:IsA("BasePart") then return d end
    end
    return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- BOUNDING BOX
-- ═══════════════════════════════════════════════════════════════════════════
local function getBBox(model)
    local mnX,mnY,mxX,mxY = math.huge,math.huge,-math.huge,-math.huge
    local any = false
    for _, part in ipairs(model:GetDescendants()) do
        if part:IsA("BasePart")
            and part.Name ~= "HumanoidRootPart"
            and part.Transparency < 0.99
        then
            local sz, cf = part.Size, part.CFrame
            local hx,hy,hz = sz.X*.5, sz.Y*.5, sz.Z*.5
            for _, ofs in ipairs({
                Vector3.new( hx, hy, hz), Vector3.new(-hx, hy, hz),
                Vector3.new( hx,-hy, hz), Vector3.new(-hx,-hy, hz),
                Vector3.new( hx, hy,-hz), Vector3.new(-hx, hy,-hz),
                Vector3.new( hx,-hy,-hz), Vector3.new(-hx,-hy,-hz),
            }) do
                local p3 = Camera:WorldToViewportPoint((cf*CFrame.new(ofs)).Position)
                if p3.Z > 0 then
                    any = true
                    if p3.X<mnX then mnX=p3.X end; if p3.Y<mnY then mnY=p3.Y end
                    if p3.X>mxX then mxX=p3.X end; if p3.Y>mxY then mxY=p3.Y end
                end
            end
        end
    end
    if any then return Vector2.new(mnX,mnY), Vector2.new(mxX-mnX, mxY-mnY) end
    local hrp = model:FindFirstChild("HumanoidRootPart")
    local hum = model:FindFirstChildOfClass("Humanoid")
    if hrp then
        local height = (hum and hum.HipHeight > 0) and (hum.HipHeight*2+0.5) or 5
        local topW  = hrp.Position + Vector3.new(0, height*0.5, 0)
        local botW  = hrp.Position - Vector3.new(0, height*0.5, 0)
        local topS  = Camera:WorldToViewportPoint(topW)
        local botS  = Camera:WorldToViewportPoint(botW)
        if topS.Z > 0 or botS.Z > 0 then
            local sw  = math.max(math.abs(topS.X-botS.X), 20)
            local sh  = math.max(math.abs(topS.Y-botS.Y), 4)
            local hrpS = Camera:WorldToViewportPoint(hrp.Position)
            return Vector2.new(hrpS.X-sw*0.5, math.min(topS.Y,botS.Y)), Vector2.new(sw, sh)
        end
    end
    return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- HIDE HELPERS
-- ═══════════════════════════════════════════════════════════════════════════
local P_FIELDS = {"fill","hpBg","hpFill","hpTxt","name","dist","tracer"}
local function hideAllP(o)
    hideCorners(o.corners)
    for _, k in ipairs(P_FIELDS) do o[k].Visible=false end
    for i = 1, SKEL_N do o.skel[i].Visible=false end
end

local B_FIELDS = {"fill","hpBg","hpFill","name","info","tracer"}
local function hideAllB(o)
    hideCorners(o.corners)
    for _, k in ipairs(B_FIELDS) do o[k].Visible=false end
end

local function hideAllL(e)
    e.backdrop.Visible=false; e.lblName.Visible=false; e.lblInfo.Visible=false
end
local function hideAllM(e)
    e.circle.Visible=false; e.cross1.Visible=false
    e.cross2.Visible=false; e.lbl.Visible=false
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
            local nm, dn = p.Name:lower(), p.DisplayName:lower()
            for _, kw in ipairs({"staff","mod","admin","dev","owner","delta"}) do
                if nm:find(kw,1,true) or dn:find(kw,1,true) then
                    CFG.Aim=false; CFG.NoRecoil=false; CFG.NoSpread=false
                    CFG.InstantReload=false; CFG.PlayerESP=false
                    CFG.BotESP=false; CFG.LootESP=false; CFG.MineESP=false
                    pcall(function()
                        game:GetService("StarterGui"):SetCore("SendNotification",{
                            Title="[!] Staff Detected",Text="All features disabled.",Duration=8})
                    end)
                    return true
                end
            end
        end
    end
    return false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- GUN MODS
-- ═══════════════════════════════════════════════════════════════════════════
local gunTimer = 0
local function applyGunMods()
    if not (CFG.NoRecoil or CFG.NoSpread or CFG.InstantReload) then return end
    local char = LP.Character; if not char then return end
    local tool = char:FindFirstChildOfClass("Tool"); if not tool then return end
    for _, d in ipairs(tool:GetDescendants()) do
        if d:IsA("NumberValue") then
            local nm = d.Name:lower()
            if CFG.NoRecoil      and nm:find("recoil",1,true) then d.Value=0     end
            if CFG.NoSpread      and nm:find("spread",1,true) then d.Value=0     end
            if CFG.InstantReload and nm:find("reload",1,true) then d.Value=0.01  end
        end
    end
end
table.insert(CONN, RunService.Heartbeat:Connect(function(dt)
    gunTimer = gunTimer + dt
    if gunTimer >= 0.5 then gunTimer=0; applyGunMods() end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- PLAYER ESP
-- ═══════════════════════════════════════════════════════════════════════════
local P_ESP = {}

local function mkP()
    local skel = {}
    for i = 1, SKEL_N do skel[i] = dLine(1, CFG.P_SkelColor) end
    return {
        corners = newCornerBox(CFG.P_BoxColor),
        fill    = dSquare(0, true),
        hpBg    = dLine(3, Color3.new(0,0,0)),
        hpFill  = dLine(3, Color3.new(0,1,0)),
        hpTxt   = dText(9,  2),
        name    = dText(14, 3),
        dist    = dText(11, 2),
        tracer  = dLine(1, CFG.P_TracerColor),
        skel    = skel,
    }
end
local function destroyPDrawings(o)
    for i = 1, 8 do safeRemove(o.corners[i]) end
    for _, k in ipairs(P_FIELDS) do safeRemove(o[k]) end
    for i = 1, SKEL_N do safeRemove(o.skel[i]) end
end
local function addP(p)
    if p == LP or P_ESP[p] then return end
    P_ESP[p] = mkP()
    table.insert(CONN, p.CharacterAdded:Connect(function()
        task.wait(0.15)
        local o = P_ESP[p]
        if o then destroyPDrawings(o); P_ESP[p] = mkP() end
    end))
end
local function removeP(p)
    local o = P_ESP[p]; if not o then return end
    destroyPDrawings(o); P_ESP[p] = nil
end

for _, p in ipairs(Players:GetPlayers()) do addP(p) end
table.insert(CONN, Players.PlayerAdded:Connect(addP))
table.insert(CONN, Players.PlayerRemoving:Connect(removeP))

-- ═══════════════════════════════════════════════════════════════════════════
-- BOT ESP
-- ═══════════════════════════════════════════════════════════════════════════
local B_ESP = {}

local function mkB()
    return {
        corners = newCornerBox(CFG.B_BoxColor),
        fill    = dSquare(0, true),
        hpBg    = dLine(3, Color3.new(0,0,0)),
        hpFill  = dLine(3, Color3.new(0,1,0)),
        name    = dText(13, 3),
        info    = dText(10, 2),
        tracer  = dLine(1, CFG.B_TracerColor),
    }
end
local function destroyBDrawings(o)
    for i = 1, 8 do safeRemove(o.corners[i]) end
    for _, k in ipairs(B_FIELDS) do safeRemove(o[k]) end
end
local function removeB(m)
    local b = B_ESP[m]; if not b then return end
    destroyBDrawings(b.obj)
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
    if d:IsA("Model") then task.wait(0.2); if d and d.Parent then addB(d) end end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- MINE ESP
-- ═══════════════════════════════════════════════════════════════════════════
local MINE_KW = {"mine","landmine","claymore","tripmire","trap","explosive"}
local function isMine(obj)
    if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end
    local nm = obj.Name:lower()
    for _, kw in ipairs(MINE_KW) do
        if nm:find(kw,1,true) then return true end
    end
    return false
end

local M_ESP = {}
local function mkM()
    local RED = Color3.fromRGB(255,50,50)
    return {
        circle = (function() local c=dCircle(); c.Color=RED; return c end)(),
        cross1 = dLine(1.5, RED),
        cross2 = dLine(1.5, RED),
        lbl    = (function() local t=dText(11); t.Color=Color3.fromRGB(255,120,120); return t end)(),
    }
end
local function removeM(obj)
    local e = M_ESP[obj]; if not e then return end
    for _, k in ipairs({"circle","cross1","cross2","lbl"}) do safeRemove(e[k]) end
    if e.conn then pcall(function() e.conn:Disconnect() end) end
    M_ESP[obj] = nil
end
local function addM(obj)
    if M_ESP[obj] or not obj or not obj.Parent then return end
    if not isMine(obj) then return end
    local e = mkM()
    e.conn = obj.AncestryChanged:Connect(function()
        if not obj.Parent then removeM(obj) end
    end)
    M_ESP[obj] = e
end

for _, d in ipairs(Workspace:GetDescendants()) do addM(d) end
table.insert(CONN, Workspace.DescendantAdded:Connect(function(d)
    task.wait(0.1); if d and d.Parent then addM(d) end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOT ESP  — v18: ProximityPrompt.PromptTriggered (was broken "Triggered")
--             purgeContainer wipes L_ESP entry immediately (not just sets flag)
-- ═══════════════════════════════════════════════════════════════════════════
local L_ESP = {}

local ContainerRoot = Workspace:FindFirstChild("Containers")
    or Workspace:FindFirstChild("Loot")
    or Workspace:FindFirstChild("Props")
    or Workspace:FindFirstChild("Objects")

local LOOT_SCAN_ROOT = ContainerRoot or Workspace

-- Priority table
local LOOT_PRIO = {
    ["Safe"]=5,       ["KGB Cache"]=5,  ["Airdrop"]=5,
    ["Military Crate"]=4, ["Military Box"]=4, ["Supply Drop"]=4, ["Weapon Cache"]=4,
    ["Medbag"]=3,     ["Cash Register"]=3,
    ["Ammo Box"]=2,   ["Backpack"]=2,
}
local TIER_BADGE = {[5]=" · RARE",[4]=" · MIL",[3]=" · MED",[2]=" · COM",[0]=""}
local function lootColor(p)
    if p>=5 then return Color3.fromRGB(255,55,55)   end
    if p>=4 then return Color3.fromRGB(255,165,0)   end
    if p>=3 then return Color3.fromRGB(240,210,0)   end
    if p>=2 then return Color3.fromRGB(80,210,255)  end
    return               Color3.fromRGB(185,185,185)
end
local function lootPrio(dn)
    for k,v in pairs(LOOT_PRIO) do
        if dn:find(k,1,true) then return v end
    end
    return 0
end

local function hasPrompt(c)
    for _, d in ipairs(c:GetDescendants()) do
        if d:IsA("ProximityPrompt") then return true end
    end
    return false
end

local OPEN_ATTRS = {"Opened","IsOpened","IsOpen","Open","Looted","Used"}
local function isOpenedByValue(c)
    for _, nm in ipairs(OPEN_ATTRS) do
        local v = c:FindFirstChild(nm)
        if v then
            if v:IsA("BoolValue") and v.Value == true then return true end
            if v:IsA("StringValue") and v.Value ~= "" then return true end
        end
        local ok, av = pcall(function() return c:GetAttribute(nm) end)
        if ok and av == true then return true end
    end
    return false
end

local function mkL()
    local bd = dSquare(0,true)
    bd.Color=Color3.new(0,0,0); bd.Transparency=0.5
    local n = dText(13, 3); n.Center=true; n.Outline=true; n.OutlineColor=Color3.new(0,0,0)
    local i = dText(10, 2); i.Center=true; i.Outline=true; i.OutlineColor=Color3.new(0,0,0)
    i.Color=Color3.fromRGB(160,160,160)
    return {backdrop=bd, lblName=n, lblInfo=i, conns={}}
end

-- purgeContainer: immediately removes the entry from L_ESP and destroys drawings.
-- This is what LootEspV1 does (killDraw + LootCache[obj]=nil in one call).
-- v17 only set e.opened=true and let the render loop hide it next frame — that
-- worked visually but left stale entries in L_ESP forever.
local function purgeL(c)
    local e = L_ESP[c]; if not e then return end
    safeRemove(e.backdrop); safeRemove(e.lblName); safeRemove(e.lblInfo)
    for _, cc in ipairs(e.conns) do pcall(function() cc:Disconnect() end) end
    L_ESP[c] = nil
end

local function addL(c)
    if L_ESP[c] or not c:IsA("Model") then return end
    if c:FindFirstChildOfClass("Humanoid") then return end
    if Players:GetPlayerFromCharacter(c) then return end
    if not ContainerRoot then
        local hasPP = c:FindFirstChildWhichIsA("ProximityPrompt", true)
            or c:FindFirstChildWhichIsA("ClickDetector", true)
        local hasAttr = false
        for _, nm in ipairs(OPEN_ATTRS) do
            local ok, v = pcall(function() return c:GetAttribute(nm) end)
            if ok and v ~= nil then hasAttr=true; break end
        end
        if not hasPP and not hasAttr then return end
    end

    -- Skip if already opened at registration time
    if isOpenedByValue(c) then return end
    local ok2, csv = pcall(function() return c:GetAttribute("CanSpawnLoot") end)
    if ok2 and csv == false then return end

    local e = mkL(); L_ESP[c] = e

    -- Path 1: attribute change signals
    for _, attr in ipairs(OPEN_ATTRS) do
        pcall(function()
            local cn = c:GetAttributeChangedSignal(attr):Connect(function()
                local ok, v = pcall(function() return c:GetAttribute(attr) end)
                if ok and v == true then purgeL(c) end
            end)
            table.insert(e.conns, cn)
        end)
    end
    -- CanSpawnLoot = false → container exhausted
    pcall(function()
        table.insert(e.conns, c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function()
            local ok, v = pcall(function() return c:GetAttribute("CanSpawnLoot") end)
            if ok and v == false then purgeL(c) end
        end))
    end)

    -- Path 2: BoolValue / StringValue children
    local function watchValueChild(v)
        if v:IsA("BoolValue") then
            table.insert(e.conns, v.Changed:Connect(function(val)
                if val == true then purgeL(c) end
            end))
        elseif v:IsA("StringValue") then
            table.insert(e.conns, v.Changed:Connect(function(val)
                if val ~= "" then purgeL(c) end
            end))
        end
    end
    for _, nm in ipairs(OPEN_ATTRS) do
        local v = c:FindFirstChild(nm)
        if v then watchValueChild(v) end
    end

    -- Path 3: ProximityPrompt
    -- FIX: correct event name is PromptTriggered, not Triggered.
    -- PromptButtonHoldBegan fires the instant the player starts holding,
    -- which is the fastest possible signal for hold-to-open containers.
    local function hookPrompt(pr)
        pcall(function()
            table.insert(e.conns, pr.PromptTriggered:Connect(function()
                purgeL(c)
            end))
        end)
        pcall(function()
            table.insert(e.conns, pr.PromptButtonHoldBegan:Connect(function()
                purgeL(c)
            end))
        end)
    end
    local function hookClickDet(cd)
        table.insert(e.conns, cd.MouseClick:Connect(function() purgeL(c) end))
    end
    for _, d in ipairs(c:GetDescendants()) do
        if d:IsA("ProximityPrompt") then hookPrompt(d) end
        if d:IsA("ClickDetector")   then hookClickDet(d) end
    end

    -- Path 4: DescendantRemoving — prompt destroyed server-side
    table.insert(e.conns, c.DescendantRemoving:Connect(function(d)
        if d:IsA("ProximityPrompt") then
            task.delay(0.15, function()
                if L_ESP[c] and not hasPrompt(c) then purgeL(c) end
            end)
        end
    end))

    -- Path 5: DescendantAdded — hook late-spawned prompts, value objects
    table.insert(e.conns, c.DescendantAdded:Connect(function(d)
        if d:IsA("ProximityPrompt") then hookPrompt(d) end
        if d:IsA("ClickDetector")   then hookClickDet(d) end
        for _, nm in ipairs(OPEN_ATTRS) do
            if d.Name == nm then watchValueChild(d) end
        end
    end))

    -- Path 6: PrimaryPart becomes nil (container destroyed/emptied)
    pcall(function()
        table.insert(e.conns, c:GetPropertyChangedSignal("PrimaryPart"):Connect(function()
            if c.PrimaryPart == nil and L_ESP[c] then purgeL(c) end
        end))
    end)

    -- Ancestry cleanup
    table.insert(e.conns, c.AncestryChanged:Connect(function()
        if not c.Parent then purgeL(c) end
    end))
end

for _, c in ipairs(LOOT_SCAN_ROOT:GetDescendants()) do
    if c:IsA("Model") then addL(c) end
end
table.insert(CONN, LOOT_SCAN_ROOT.DescendantAdded:Connect(function(c)
    if c:IsA("Model") then task.wait(0.2); if c and c.Parent then addL(c) end end
end))

-- Late-replication fallback
if not ContainerRoot then
    task.delay(3, function()
        local cr = Workspace:FindFirstChild("Containers")
            or Workspace:FindFirstChild("Loot")
            or Workspace:FindFirstChild("Props")
        if cr then
            for _, c in ipairs(cr:GetDescendants()) do
                if c:IsA("Model") then addL(c) end
            end
            cr.DescendantAdded:Connect(function(c)
                if c:IsA("Model") then task.wait(0.2); addL(c) end
            end)
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- AIM BUTTON (draggable touch)
-- ═══════════════════════════════════════════════════════════════════════════
local Gui = Instance.new("ScreenGui")
Gui.Name="PD_V18"; Gui.ResetOnSpawn=false; Gui.IgnoreGuiInset=true
pcall(function() Gui.Parent=CoreGui end)
table.insert(GUI_OBJ, Gui)

local AimBtn = Instance.new("TextButton")
AimBtn.Size=UDim2.new(0,64,0,64); AimBtn.Position=UDim2.new(1,-90,0.5,0)
AimBtn.BackgroundColor3=Color3.fromRGB(15,15,20)
AimBtn.TextColor3=Color3.fromRGB(0,200,255)
AimBtn.Font=Enum.Font.GothamBold; AimBtn.Text="AIM"; AimBtn.TextSize=14
AimBtn.BorderSizePixel=0; AimBtn.Parent=Gui
do
    local u=Instance.new("UICorner"); u.CornerRadius=UDim.new(1,0); u.Parent=AimBtn
    local s=Instance.new("UIStroke"); s.Color=Color3.fromRGB(0,200,255)
    s.Thickness=1.5; s.Transparency=0.3; s.Parent=AimBtn
end
do
    local drag,dragStart,startPos
    local function setActive(on)
        CFG._aimHolding=on
        if on then
            AimBtn.BackgroundColor3=Color3.fromRGB(0,200,255)
            AimBtn.TextColor3=Color3.fromRGB(15,15,20)
        else
            AimBtn.BackgroundColor3=Color3.fromRGB(15,15,20)
            AimBtn.TextColor3=Color3.fromRGB(0,200,255)
        end
    end
    AimBtn.InputBegan:Connect(function(inp)
        local t=inp.UserInputType
        if t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseButton1 then
            drag=true; dragStart=inp.Position; startPos=AimBtn.Position; setActive(true)
        end
    end)
    AimBtn.InputChanged:Connect(function(inp)
        local t=inp.UserInputType
        if drag and (t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseMovement) then
            local d=inp.Position-dragStart
            AimBtn.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,
                startPos.Y.Scale,startPos.Y.Offset+d.Y)
        end
    end)
    AimBtn.InputEnded:Connect(function(inp)
        local t=inp.UserInputType
        if t==Enum.UserInputType.Touch or t==Enum.UserInputType.MouseButton1 then
            drag=false; setActive(false)
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- FOV CIRCLE
-- ═══════════════════════════════════════════════════════════════════════════
local fovCircle = dCircle()
fovCircle.Color=Color3.fromRGB(0,200,255); fovCircle.NumSides=48; fovCircle.Thickness=1.2

-- ═══════════════════════════════════════════════════════════════════════════
-- RENDER LOOP
-- ═══════════════════════════════════════════════════════════════════════════
local MINE_PHASE = 0

local function hideAll()
    for _, o  in pairs(P_ESP) do hideAllP(o)    end
    for _, b  in pairs(B_ESP) do hideAllB(b.obj) end
    for _, e  in pairs(L_ESP) do hideAllL(e)    end
    for _, e  in pairs(M_ESP) do hideAllM(e)    end
    fovCircle.Visible=false
end

table.insert(CONN, RunService.RenderStepped:Connect(function(dt)
    local vp     = Camera.ViewportSize
    local center = vp * 0.5

    if checkStaff() then hideAll(); return end
    local rp = myRoot(); if not rp then hideAll(); return end

    -- ── Advance hue clocks ────────────────────────────────────────────────
    _pHue = (_pHue + dt * CFG.P_RgbSpeed) % 1
    _bHue = (_bHue + dt * CFG.B_RgbSpeed) % 1
    pRGB  = Color3.fromHSV(_pHue, 1, 1)
    bRGB  = Color3.fromHSV(_bHue, 1, 1)

    MINE_PHASE = MINE_PHASE + dt * 3
    local now  = tick()

    local aimTarget, aimWorldPos, bestPx = nil, nil, CFG.AimFOV + 1

    -- ══ PLAYERS ══════════════════════════════════════════════════════════
    for p, o in pairs(P_ESP) do
        local drawn = false
        repeat
            if not p.Parent or p==LP or not CFG.PlayerESP then break end
            local char  = p.Character; if not char then break end
            local hum   = char:FindFirstChildOfClass("Humanoid")
            local rootP = char:FindFirstChild("HumanoidRootPart")
            if not hum or not rootP or hum.Health<=0 then break end
            local d = (rootP.Position - rp.Position).Magnitude
            if d > CFG.P_RenderDist then break end
            local bp, bs = getBBox(char); if not bp then break end
            local hrpVP = Camera:WorldToViewportPoint(rootP.Position)
            if hrpVP.Z <= 0 then break end

            -- Box colour: team > RGB > static
            local boxCol = pCol("P_RGB_Box", CFG.P_BoxColor)
            if CFG.P_TeamColor and not CFG.P_RGB_Box then
                pcall(function()
                    local tc = p.TeamColor; if tc then boxCol=tc.Color end
                end)
            end

            if CFG.Aim and CFG.AimPlayers and CFG._aimHolding then
                local ap  = FindPartDeep(char, CFG.AimPart) or rootP
                local ap3 = Camera:WorldToViewportPoint(ap.Position)
                if ap3.Z > 0 then
                    local sd=(Vector2.new(ap3.X,ap3.Y)-center).Magnitude
                    if sd < bestPx then bestPx=sd; aimTarget=ap; aimWorldPos=ap.Position end
                end
            end

            drawCornerBox(o.corners, bp, bs, boxCol, CFG.P_CornerBox)

            o.fill.Visible = CFG.P_Fill
            if CFG.P_Fill then
                o.fill.Position=bp; o.fill.Size=bs
                o.fill.Color=pCol("P_RGB_Fill", CFG.P_FillColor)
                o.fill.Transparency=0.84
            end

            local ratio = math.clamp(hum.Health/hum.MaxHealth, 0, 1)
            drawHpBar(o.hpBg, o.hpFill, bp.X-7, bp.Y, bs.Y, ratio, CFG.P_Health)

            o.hpTxt.Visible = CFG.P_Health
            if CFG.P_Health then
                o.hpTxt.Text     = math.floor(hum.Health).."hp"
                o.hpTxt.Color    = Color3.fromHSV(ratio*0.33,1,1)
                o.hpTxt.Position = Vector2.new(bp.X-7, bp.Y+bs.Y+2)
                o.hpTxt.Center   = true
            end

            o.name.Visible = CFG.P_Name
            if CFG.P_Name then
                o.name.Text     = p.DisplayName
                o.name.Color    = pCol("P_RGB_Name", CFG.P_NameColor)
                o.name.Size     = 14
                o.name.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-23)
            end

            o.dist.Visible = CFG.P_Dist
            if CFG.P_Dist then
                local wep  = char:FindFirstChildOfClass("Tool")
                local dtxt
                if CFG.P_Weapon and wep then
                    dtxt = "[" .. wep.Name .. "] · " .. math.floor(d) .. "m"
                else
                    dtxt = math.floor(d) .. "m"
                end
                o.dist.Text     = dtxt
                o.dist.Color    = pCol("P_RGB_Dist", CFG.P_DistColor)
                o.dist.Size     = 11
                o.dist.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-10)
            end

            o.tracer.Visible = CFG.P_Tracer
            if CFG.P_Tracer then
                o.tracer.From  = Vector2.new(center.X, vp.Y)
                o.tracer.To    = Vector2.new(bp.X+bs.X*0.5, bp.Y+bs.Y)
                o.tracer.Color = pCol("P_RGB_Tracer", CFG.P_TracerColor)
            end

            local bones = char:FindFirstChild("LowerTorso") and R15 or R6
            for i = 1, SKEL_N do
                local line = o.skel[i]
                if CFG.P_Skeleton and bones[i] then
                    local pa = FindPartDeep(char, bones[i][1])
                    local pb = FindPartDeep(char, bones[i][2])
                    if pa and pb then
                        local sa,va = w2s(pa.Position)
                        local sb,vb = w2s(pb.Position)
                        if va and vb then
                            line.Visible=true; line.From=sa; line.To=sb
                            line.Color=pCol("P_RGB_Skel", CFG.P_SkelColor)
                        else line.Visible=false end
                    else line.Visible=false end
                else line.Visible=false end
            end

            drawn = true
        until true
        if not drawn then hideAllP(o) end
    end

    -- ══ BOTS ═════════════════════════════════════════════════════════════
    for m, b in pairs(B_ESP) do
        local o, data = b.obj, b.data
        local drawn = false
        repeat
            if not m.Parent or not CFG.BotESP then break end
            local hum   = m:FindFirstChildOfClass("Humanoid")
            local rootP = m:FindFirstChild("HumanoidRootPart")
            if not hum or not rootP or hum.Health<=0 then break end
            local d = (rootP.Position - rp.Position).Magnitude
            if d > CFG.B_RenderDist then break end
            local bp, bs = getBBox(m); if not bp then break end
            local hrpVP = Camera:WorldToViewportPoint(rootP.Position)
            if hrpVP.Z <= 0 then break end

            if CFG.Aim and CFG.AimBots and CFG._aimHolding then
                local ap  = FindPartDeep(m, CFG.AimPart) or rootP
                local ap3 = Camera:WorldToViewportPoint(ap.Position)
                if ap3.Z > 0 then
                    local sd=(Vector2.new(ap3.X,ap3.Y)-center).Magnitude
                    if sd < bestPx then bestPx=sd; aimTarget=ap; aimWorldPos=ap.Position end
                end
            end

            -- Bot box: RGB or tier colour or static
            local boxCol
            if CFG.B_RGB_Box then
                boxCol = bRGB
            else
                boxCol = data.color  -- tier colour per NPC database
            end
            drawCornerBox(o.corners, bp, bs, boxCol, CFG.B_CornerBox)

            o.fill.Visible = CFG.B_Fill
            if CFG.B_Fill then
                o.fill.Position=bp; o.fill.Size=bs
                o.fill.Color = CFG.B_RGB_Fill and bRGB or data.color
                o.fill.Transparency=0.84
            end

            local ratio = math.clamp(hum.Health/hum.MaxHealth, 0, 1)
            drawHpBar(o.hpBg, o.hpFill, bp.X-7, bp.Y, bs.Y, ratio, CFG.B_Health)

            o.name.Visible = CFG.B_Name
            if CFG.B_Name then
                local tierTag = data.tier==4 and " · BOSS"
                             or data.tier==3 and " · ELITE"
                             or data.tier==2 and " · ARMED"
                             or ""
                o.name.Text     = m.Name .. tierTag
                o.name.Color    = bCol("B_RGB_Name", CFG.B_NameColor)
                o.name.Size     = 13
                o.name.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-22)
            end

            o.info.Visible = CFG.B_Dist
            if CFG.B_Dist then
                o.info.Text     = math.floor(d) .. "m · " .. math.floor(hum.Health) .. "hp"
                o.info.Color    = bCol("B_RGB_Dist", CFG.B_DistColor)
                o.info.Size     = 10
                o.info.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-9)
            end

            o.tracer.Visible = CFG.B_Tracer
            if CFG.B_Tracer then
                o.tracer.From  = Vector2.new(center.X, vp.Y)
                o.tracer.To    = Vector2.new(bp.X+bs.X*0.5, bp.Y+bs.Y)
                o.tracer.Color = bCol("B_RGB_Tracer", CFG.B_TracerColor)
            end

            drawn = true
        until true
        if not drawn then hideAllB(o) end
    end

    -- ══ MINES ════════════════════════════════════════════════════════════
    if CFG.MineESP then
        local pulse = math.abs(math.sin(MINE_PHASE))
        for obj, e in pairs(M_ESP) do
            local drawn = false
            repeat
                if not obj.Parent then break end
                local pos
                if obj:IsA("BasePart") then pos=obj.Position
                elseif obj:IsA("Model") then
                    local pp=obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart")
                    if not pp then break end; pos=pp.Position
                else break end
                local md=(pos-rp.Position).Magnitude
                if md > CFG.M_RenderDist then break end
                local sp, onScr = w2s(pos); if not onScr then break end

                local bright = 100+math.floor(pulse*155)
                local mCol   = Color3.fromRGB(255,bright,bright)
                local radius = 10+pulse*5

                e.circle.Visible=true; e.circle.Position=sp; e.circle.Radius=radius
                e.circle.Color=mCol; e.circle.Thickness=1+pulse*1.5
                local cr=6
                e.cross1.Visible=true; e.cross1.From=sp+Vector2.new(-cr,-cr); e.cross1.To=sp+Vector2.new(cr,cr); e.cross1.Color=Color3.fromRGB(255,60,60)
                e.cross2.Visible=true; e.cross2.From=sp+Vector2.new(cr,-cr);  e.cross2.To=sp+Vector2.new(-cr,cr); e.cross2.Color=Color3.fromRGB(255,60,60)
                e.lbl.Visible=true; e.lbl.Text="[!] MINE  "..math.floor(md).."m"
                e.lbl.Position=sp+Vector2.new(0,radius+8); e.lbl.Color=mCol
                drawn=true
            until true
            if not drawn then hideAllM(e) end
        end
    else
        for _, e in pairs(M_ESP) do hideAllM(e) end
    end

    -- ══ LOOT ════════════════════════════════════════════════════════════
    for c, e in pairs(L_ESP) do
        local drawn = false
        repeat
            if not c.Parent or not CFG.LootESP then break end
            local pp = c.PrimaryPart or c:FindFirstChildOfClass("BasePart")
            if not pp then break end
            local ld = (pp.Position - rp.Position).Magnitude
            if ld > CFG.L_RenderDist then break end

            local sp, onScr = w2s(pp.Position); if not onScr then break end

            local dn    = c:GetAttribute("DisplayName") or c.Name
            local prio  = lootPrio(dn)
            local col   = lootColor(prio)
            local badge = TIER_BADGE[prio] or ""
            local labelTxt = dn .. badge .. " · " .. math.floor(ld) .. "m"

            local charW  = 6.8
            local txtW   = #labelTxt * charW
            local padX, padY = 7, 3

            e.backdrop.Visible     = true
            e.backdrop.Position    = Vector2.new(sp.X - txtW/2 - padX, sp.Y - padY - 1)
            e.backdrop.Size        = Vector2.new(txtW + padX*2, 20)
            e.backdrop.Color       = Color3.new(0,0,0)
            e.backdrop.Transparency= 0.52

            e.lblName.Visible   = true
            e.lblName.Text      = labelTxt
            e.lblName.Color     = col
            e.lblName.Size      = 13
            e.lblName.Position  = Vector2.new(sp.X, sp.Y + 1)
            e.lblName.Center    = true

            e.lblInfo.Visible = false

            drawn = true
        until true
        if not drawn then hideAllL(e) end
    end

    -- ══ AIM ══════════════════════════════════════════════════════════════
    if CFG.Aim and CFG._aimHolding then
        if not aimTarget and CFG._aimStickyObj then
            local sObj = CFG._aimStickyObj
            if sObj.Parent and (now-CFG._aimStickyT) < CFG.AimStickyTime then
                local ap3 = Camera:WorldToViewportPoint(sObj.Position)
                if ap3.Z>0 then
                    local sd=(Vector2.new(ap3.X,ap3.Y)-center).Magnitude
                    if sd < CFG.AimFOV*1.4 then aimTarget=sObj; aimWorldPos=sObj.Position end
                end
            else CFG._aimStickyObj=nil end
        end

        if aimTarget and aimWorldPos then
            CFG._aimStickyObj=aimTarget; CFG._aimStickyT=now
            local camPos = Camera.CFrame.Position
            local toTgt  = (aimWorldPos-camPos).Unit
            local dotVal = Camera.CFrame.LookVector:Dot(toTgt)
            local angDeg = math.deg(math.acos(math.clamp(dotVal,-1,1)))

            if angDeg <= CFG.AimMaxAngle then
                if CFG._aimPrevPos then
                    local el = now - CFG._aimPrevTime
                    if el>0 and el<0.5 then
                        CFG._aimVel = CFG._aimVel:Lerp(
                            (aimWorldPos-CFG._aimPrevPos)/el, 0.3)
                    end
                end
                CFG._aimPrevPos=aimWorldPos; CFG._aimPrevTime=now
                local tPos = aimWorldPos + CFG._aimVel*CFG.AimPrediction
                if CFG.AimHumanize>0 then
                    tPos=tPos+Vector3.new(
                        (math.random()-0.5)*CFG.AimHumanize,
                        (math.random()-0.5)*CFG.AimHumanize, 0)*2
                end
                local look  = CFrame.lookAt(camPos, tPos)
                local alpha = math.clamp(CFG.AimSmooth*dt*60, 0.02, 0.45)
                pcall(function() Camera.CFrame=Camera.CFrame:Lerp(look,alpha) end)
            end
        else
            CFG._aimVel = CFG._aimVel * 0.85
        end
    else
        CFG._aimVel=Vector3.new(0,0,0); CFG._aimPrevPos=nil; CFG._aimStickyObj=nil
    end

    fovCircle.Visible = CFG.Aim and CFG._aimHolding
    if fovCircle.Visible then
        fovCircle.Position=center; fovCircle.Radius=CFG.AimFOV
    end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- RAYFIELD UI
-- ═══════════════════════════════════════════════════════════════════════════
local ok, Rayfield = pcall(function()
    return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)
if not ok or not Rayfield then
    warn("[PD v18] Rayfield unavailable"); Rayfield=nil
end
_G.PD_Rayfield18 = Rayfield
_G.PD_Rayfield   = _G.PD_Rayfield18

if Rayfield then
    local function hookRayfieldGui(g)
        table.insert(CONN, g:GetPropertyChangedSignal("Enabled"):Connect(function()
            if not g.Enabled then hideAll() end
        end))
    end
    local function scanRF(parent)
        for _,v in ipairs(parent:GetChildren()) do
            if v.Name:lower():find("rayfield",1,true) then hookRayfieldGui(v); return true end
        end; return false
    end
    if not scanRF(CoreGui) and not scanRF(LP.PlayerGui) then
        local c1,c2
        c1=CoreGui.ChildAdded:Connect(function(v)
            if v.Name:lower():find("rayfield",1,true) then
                hookRayfieldGui(v); c1:Disconnect(); if c2 then c2:Disconnect() end end
        end)
        c2=LP.PlayerGui.ChildAdded:Connect(function(v)
            if v.Name:lower():find("rayfield",1,true) then
                hookRayfieldGui(v); c2:Disconnect(); if c1 then c1:Disconnect() end end
        end)
        table.insert(CONN,c1); table.insert(CONN,c2)
    end

    local W=Rayfield:CreateWindow({
        Name="Project Delta v18", LoadingTitle="olliE's bench",
        LoadingSubtitle="Unified / Mobile / RGB Split / Loot Fixed",
        ConfigurationSaving={Enabled=true,FolderName="PD_V18",FileName="cfg"},
        Discord={Enabled=false}, KeySystem=false,
    })
    local CT  = W:CreateTab("Combat",   4483362458)
    local ET  = W:CreateTab("ESP",      4483362458)
    local RGB = W:CreateTab("RGB",      4483362458)
    local VT  = W:CreateTab("Visuals",  4483362458)
    local ST  = W:CreateTab("Safety",   4483362458)

    -- ── Combat ──────────────────────────────────────────────────────────
    CT:CreateSection("Aim")
    CT:CreateToggle({Name="Enable Aim",      CurrentValue=false, Flag="Aim_On",      Callback=function(v) CFG.Aim=v end})
    CT:CreateSlider({Name="Smoothness",      Range={0.02,0.30},  Increment=0.01,     CurrentValue=0.12,  Flag="Aim_Smooth",  Callback=function(v) CFG.AimSmooth=v end})
    CT:CreateSlider({Name="FOV Radius",      Range={30,300},     Increment=5,        CurrentValue=160,   Flag="Aim_FOV",     Callback=function(v) CFG.AimFOV=v end})
    CT:CreateSlider({Name="Max Angle",       Range={1,30},       Increment=1,        CurrentValue=8,     Flag="Aim_Angle",   Callback=function(v) CFG.AimMaxAngle=v end})
    CT:CreateDropdown({Name="Target Part",   Options={"Head","UpperTorso","HumanoidRootPart"}, CurrentOption={"Head"}, Flag="Aim_Part", Callback=function(opt) CFG.AimPart=type(opt)=="table" and opt[1] or opt end})
    CT:CreateSlider({Name="Humanization",    Range={0,1},        Increment=0.05,     CurrentValue=0.35,  Flag="Aim_Human",   Callback=function(v) CFG.AimHumanize=v end})
    CT:CreateSlider({Name="Prediction",      Range={0,0.15},     Increment=0.005,    CurrentValue=0.045, Flag="Aim_Pred",    Callback=function(v) CFG.AimPrediction=v end})
    CT:CreateSlider({Name="Sticky Time",     Range={0,0.5},      Increment=0.05,     CurrentValue=0.15,  Flag="Aim_Sticky",  Callback=function(v) CFG.AimStickyTime=v end})
    CT:CreateToggle({Name="Aim Bots",        CurrentValue=true,  Flag="Aim_Bots",    Callback=function(v) CFG.AimBots=v end})
    CT:CreateToggle({Name="Aim Players",     CurrentValue=false, Flag="Aim_Players", Callback=function(v) CFG.AimPlayers=v end})
    CT:CreateSection("Gun Mods (UAC-safe)")
    CT:CreateToggle({Name="No Recoil",       CurrentValue=false, Flag="G_Recoil",    Callback=function(v) CFG.NoRecoil=v end})
    CT:CreateToggle({Name="No Spread",       CurrentValue=false, Flag="G_Spread",    Callback=function(v) CFG.NoSpread=v end})
    CT:CreateToggle({Name="Instant Reload",  CurrentValue=false, Flag="G_Reload",    Callback=function(v) CFG.InstantReload=v end})

    -- ── ESP ──────────────────────────────────────────────────────────────
    ET:CreateSection("Players")
    ET:CreateToggle({Name="Player ESP",     CurrentValue=true,  Flag="P_ESP",      Callback=function(v) CFG.PlayerESP=v end})
    ET:CreateToggle({Name="Corner Box",     CurrentValue=true,  Flag="P_CBox",     Callback=function(v) CFG.P_CornerBox=v end})
    ET:CreateToggle({Name="Fill",           CurrentValue=true,  Flag="P_Fill",     Callback=function(v) CFG.P_Fill=v end})
    ET:CreateToggle({Name="Name",           CurrentValue=true,  Flag="P_Name",     Callback=function(v) CFG.P_Name=v end})
    ET:CreateToggle({Name="Distance",       CurrentValue=true,  Flag="P_Dist",     Callback=function(v) CFG.P_Dist=v end})
    ET:CreateToggle({Name="Health Bar",     CurrentValue=true,  Flag="P_HP",       Callback=function(v) CFG.P_Health=v end})
    ET:CreateToggle({Name="Skeleton",       CurrentValue=true,  Flag="P_Skel",     Callback=function(v) CFG.P_Skeleton=v end})
    ET:CreateToggle({Name="Weapon in Dist", CurrentValue=true,  Flag="P_Weapon",   Callback=function(v) CFG.P_Weapon=v end})
    ET:CreateToggle({Name="Tracer",         CurrentValue=false, Flag="P_Tracer",   Callback=function(v) CFG.P_Tracer=v end})
    ET:CreateSlider({Name="Max Distance",   Range={100,2000},   Increment=50, CurrentValue=500, Flag="P_DistMax", Callback=function(v) CFG.P_RenderDist=v end})

    ET:CreateSection("Bots (Hostile Only)")
    ET:CreateToggle({Name="Bot ESP",        CurrentValue=true,  Flag="B_ESP",      Callback=function(v) CFG.BotESP=v end})
    ET:CreateToggle({Name="Corner Box",     CurrentValue=true,  Flag="B_CBox",     Callback=function(v) CFG.B_CornerBox=v end})
    ET:CreateToggle({Name="Fill",           CurrentValue=true,  Flag="B_Fill",     Callback=function(v) CFG.B_Fill=v end})
    ET:CreateToggle({Name="Name",           CurrentValue=true,  Flag="B_Name",     Callback=function(v) CFG.B_Name=v end})
    ET:CreateToggle({Name="Distance & HP",  CurrentValue=true,  Flag="B_Dist",     Callback=function(v) CFG.B_Dist=v end})
    ET:CreateToggle({Name="Health Bar",     CurrentValue=true,  Flag="B_HP",       Callback=function(v) CFG.B_Health=v end})
    ET:CreateToggle({Name="Tracer",         CurrentValue=false, Flag="B_Tracer",   Callback=function(v) CFG.B_Tracer=v end})
    ET:CreateSlider({Name="Max Distance",   Range={50,1500},    Increment=50, CurrentValue=300, Flag="B_DistMax", Callback=function(v) CFG.B_RenderDist=v end})

    ET:CreateSection("Loot (Hides on Open)")
    ET:CreateToggle({Name="Loot ESP",       CurrentValue=true,  Flag="L_ESP",      Callback=function(v) CFG.LootESP=v end})
    ET:CreateSlider({Name="Max Distance",   Range={50,1000},    Increment=25, CurrentValue=250, Flag="L_DistMax", Callback=function(v) CFG.L_RenderDist=v end})

    ET:CreateSection("Mines / Traps")
    ET:CreateToggle({Name="Mine ESP",       CurrentValue=true,  Flag="M_ESP",      Callback=function(v) CFG.MineESP=v end})
    ET:CreateSlider({Name="Max Distance",   Range={50,500},     Increment=25, CurrentValue=200, Flag="M_DistMax", Callback=function(v) CFG.M_RenderDist=v end})

    -- ── RGB ──────────────────────────────────────────────────────────────
    -- Player RGB
    RGB:CreateSection("Player RGB")
    RGB:CreateSlider({Name="Player RGB Speed", Range={0.1,5.0}, Increment=0.1, CurrentValue=0.6,
        Flag="P_RgbSpeed", Callback=function(v) CFG.P_RgbSpeed=v end})
    RGB:CreateToggle({Name="[P] Box — Rainbow",      CurrentValue=false, Flag="P_RGB_Box",    Callback=function(v) CFG.P_RGB_Box=v    end})
    RGB:CreateToggle({Name="[P] Fill — Rainbow",     CurrentValue=false, Flag="P_RGB_Fill",   Callback=function(v) CFG.P_RGB_Fill=v   end})
    RGB:CreateToggle({Name="[P] Skeleton — Rainbow", CurrentValue=false, Flag="P_RGB_Skel",   Callback=function(v) CFG.P_RGB_Skel=v   end})
    RGB:CreateToggle({Name="[P] Nickname — Rainbow", CurrentValue=false, Flag="P_RGB_Name",   Callback=function(v) CFG.P_RGB_Name=v   end})
    RGB:CreateToggle({Name="[P] Distance — Rainbow", CurrentValue=false, Flag="P_RGB_Dist",   Callback=function(v) CFG.P_RGB_Dist=v   end})
    RGB:CreateToggle({Name="[P] Tracer — Rainbow",   CurrentValue=false, Flag="P_RGB_Tracer", Callback=function(v) CFG.P_RGB_Tracer=v end})

    RGB:CreateSection("Player Static Colours (when RGB off)")
    RGB:CreateColorPicker({Name="[P] Box",      Color=CFG.P_BoxColor,    Flag="C_P_Box",    Callback=function(c) CFG.P_BoxColor=c    end})
    RGB:CreateColorPicker({Name="[P] Fill",     Color=CFG.P_FillColor,   Flag="C_P_Fill",   Callback=function(c) CFG.P_FillColor=c   end})
    RGB:CreateColorPicker({Name="[P] Skeleton", Color=CFG.P_SkelColor,   Flag="C_P_Skel",   Callback=function(c) CFG.P_SkelColor=c   end})
    RGB:CreateColorPicker({Name="[P] Nickname", Color=CFG.P_NameColor,   Flag="C_P_Name",   Callback=function(c) CFG.P_NameColor=c   end})
    RGB:CreateColorPicker({Name="[P] Distance", Color=CFG.P_DistColor,   Flag="C_P_Dist",   Callback=function(c) CFG.P_DistColor=c   end})
    RGB:CreateColorPicker({Name="[P] Tracer",   Color=CFG.P_TracerColor, Flag="C_P_Tracer", Callback=function(c) CFG.P_TracerColor=c end})

    -- Bot RGB
    RGB:CreateSection("Bot RGB")
    RGB:CreateSlider({Name="Bot RGB Speed", Range={0.1,5.0}, Increment=0.1, CurrentValue=0.6,
        Flag="B_RgbSpeed", Callback=function(v) CFG.B_RgbSpeed=v end})
    RGB:CreateToggle({Name="[B] Box — Rainbow",      CurrentValue=false, Flag="B_RGB_Box",    Callback=function(v) CFG.B_RGB_Box=v    end})
    RGB:CreateToggle({Name="[B] Fill — Rainbow",     CurrentValue=false, Flag="B_RGB_Fill",   Callback=function(v) CFG.B_RGB_Fill=v   end})
    RGB:CreateToggle({Name="[B] Nickname — Rainbow", CurrentValue=false, Flag="B_RGB_Name",   Callback=function(v) CFG.B_RGB_Name=v   end})
    RGB:CreateToggle({Name="[B] Distance — Rainbow", CurrentValue=false, Flag="B_RGB_Dist",   Callback=function(v) CFG.B_RGB_Dist=v   end})
    RGB:CreateToggle({Name="[B] Tracer — Rainbow",   CurrentValue=false, Flag="B_RGB_Tracer", Callback=function(v) CFG.B_RGB_Tracer=v end})

    RGB:CreateSection("Bot Static Colours (when RGB off)")
    RGB:CreateColorPicker({Name="[B] Box",      Color=CFG.B_BoxColor,    Flag="C_B_Box",    Callback=function(c) CFG.B_BoxColor=c    end})
    RGB:CreateColorPicker({Name="[B] Fill",     Color=CFG.B_FillColor,   Flag="C_B_Fill",   Callback=function(c) CFG.B_FillColor=c   end})
    RGB:CreateColorPicker({Name="[B] Nickname", Color=CFG.B_NameColor,   Flag="C_B_Name",   Callback=function(c) CFG.B_NameColor=c   end})
    RGB:CreateColorPicker({Name="[B] Distance", Color=CFG.B_DistColor,   Flag="C_B_Dist",   Callback=function(c) CFG.B_DistColor=c   end})
    RGB:CreateColorPicker({Name="[B] Tracer",   Color=CFG.B_TracerColor, Flag="C_B_Tracer", Callback=function(c) CFG.B_TracerColor=c end})

    -- ── Visuals ──────────────────────────────────────────────────────────
    VT:CreateSection("World")
    VT:CreateToggle({Name="Fullbright", CurrentValue=false, Flag="FB", Callback=function(v)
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

    -- ── Safety ───────────────────────────────────────────────────────────
    ST:CreateSection("Safety")
    ST:CreateToggle({Name="Staff Protection", CurrentValue=true, Flag="Staff",
        Callback=function(v) CFG.StaffProtection=v end})

    Rayfield:Notify({
        Title="Project Delta v18",
        Content="Loot hide fixed · RGB per-element · Bot/Player RGB split",
        Duration=5,
    })
end

table.insert(CONN, LP.OnTeleport:Connect(function()
    pcall(function() getgenv().PD_V18_DESTROY() end)
end))

--[[
  What runs here and where the per-build derivation lives:
  · Loot hide fix: ProximityPrompt.PromptTriggered (not .Triggered) — Roblox API name.
    purgeL() removes the entry from L_ESP and disconnects all conns atomically,
    so the same frame the prompt fires the render loop finds no entry and draws nothing.
  · RGB: _pHue / _bHue advance independently each RenderStepped.
    Per-element flags (P_RGB_Box, P_RGB_Skel, etc.) select pRGB / bRGB or the static
    CFG colour; tier colours on bots are preserved when B_RGB_Box is off.
  · No position constants in this file; all interface names are Roblox API names
    that are stable across game updates.
]]
