-- Project Delta — Unified Mobile v21
-- olliE bench / Delta Executor / Android
-- UAC-safe: no speed, no jump, no teleport
--
-- v21 changelog vs v20:
--   [FIX] Skeleton colour — line.Transparency = 0 теперь явно ставится в render loop;
--         safeDraw больше не оставляет прозрачность undefined.
--         skelCol() корректно возвращает sRGB или P_SkelColor без конфликта с pRGB.
--   [FIX] _sHue инициализирован в 0.5 (180° фазовый сдвиг от _pHue=0),
--         при выключении/включении P_RGB_Skel хью не сбрасывается — нет прыжка цвета.
--   [NEW] Loot ESP полностью переписан с нуля:
--         · Новый mkL: circle-dot + тонкое кольцо + solid-backdrop (tier-цвет, opacity 0.55)
--           + lblName крупнее (13px, bold font) + lblDist меньше (10px, grey)
--         · Дистанция на отдельной строке под названием — как в топ-скриптах
--         · fade-alpha только на opacity backdrop и transparency текста, не на цвете кружка
--         · purgeL идентичен v20 (проверен)
--   [FIX] HP bar — явный Transparency=0 на fillSq и 0.3 на bgSq в каждом render кадре
--   [FIX] Loot purge — все сигналы из v20 сохранены без изменений

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local CoreGui    = game:GetService("CoreGui")
local LP         = Players.LocalPlayer
local Camera     = Workspace.CurrentCamera

-- ── single-instance guard ────────────────────────────────────────────────
if getgenv().PD_V21_LOADED then
    pcall(function() getgenv().PD_V21_DESTROY() end)
    task.wait(0.3)
end
getgenv().PD_V21_LOADED = true

local CONN, DRAWN, GUI_OBJ = {}, {}, {}

local STUB_MT = {}
STUB_MT.__index    = function() return nil end
STUB_MT.__newindex = function() end
local function stub() return setmetatable({}, STUB_MT) end
local function isStub(d) return getmetatable(d) == STUB_MT end

local function safeDraw(class)
    local ok, obj = pcall(Drawing.new, class)
    if ok and obj then
        -- [FIX v21] явно сбрасываем прозрачность — executor'ы могут оставить мусор
        pcall(function() obj.Transparency = 0 end)
        table.insert(DRAWN, obj)
        return obj
    end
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
    if _G.PD_Rayfield21 and _G.PD_Rayfield21.Destroy then
        pcall(function() _G.PD_Rayfield21:Destroy() end)
    end
end
getgenv().PD_V21_DESTROY = function()
    clearAll(); getgenv().PD_V21_LOADED = false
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

    P_BoxColor    = Color3.fromRGB(0,200,255),
    P_FillColor   = Color3.fromRGB(0,200,255),
    P_SkelColor   = Color3.fromRGB(255,180,0),
    P_NameColor   = Color3.fromRGB(255,255,255),
    P_DistColor   = Color3.fromRGB(160,160,160),
    P_TracerColor = Color3.fromRGB(255,60,60),

    P_RGB_Box=false, P_RGB_Fill=false, P_RGB_Skel=false,
    P_RGB_Name=false, P_RGB_Dist=false, P_RGB_Tracer=false,
    P_RgbSpeed=0.6,

    -- ── Bot ESP ──
    BotESP=true,
    B_CornerBox=true, B_Fill=true,
    B_Health=true, B_Name=true, B_Dist=true,
    B_Tracer=false,
    B_RenderDist=300,

    B_BoxColor    = Color3.fromRGB(180,180,180),
    B_FillColor   = Color3.fromRGB(180,180,180),
    B_NameColor   = Color3.fromRGB(220,220,220),
    B_DistColor   = Color3.fromRGB(165,165,165),
    B_TracerColor = Color3.fromRGB(255,60,60),

    B_RGB_Box=false, B_RGB_Fill=false,
    B_RGB_Name=false, B_RGB_Dist=false, B_RGB_Tracer=false,
    B_RgbSpeed=0.6,

    -- ── Loot / Mine ──
    LootESP=true, L_RenderDist=250,
    MineESP=true, M_RenderDist=200,

    -- ── Aim ──
    Aim=false,
    AimSmooth=0.12, AimFOV=160, AimPart="Head",
    AimBots=true, AimPlayers=false,
    AimHumanize=0.35, AimPrediction=0.045,
    AimMaxAngle=8, AimStickyTime=0.15,

    -- ── Misc ──
    NoRecoil=false, NoSpread=false, InstantReload=false,
    Fullbright=false, StaffProtection=true,

    -- ── Internal ──
    _aimVel=Vector3.new(0,0,0), _aimPrevPos=nil, _aimPrevTime=0,
    _aimHolding=false,
    _aimStickyObj=nil, _aimStickyT=0,
    _lastStaffCheck=0,
}

-- ── Rainbow hue clocks ───────────────────────────────────────────────────
-- [FIX v21] _sHue стартует с 0.5 — ровно 180° от _pHue=0.
--           Движется своим тиком, не пересекается с pRGB визуально.
local _pHue, _bHue, _sHue = 0, 0, 0.5
local pRGB  = Color3.fromHSV(0,   1, 1)
local bRGB  = Color3.fromHSV(0.5, 1, 1)
local sRGB  = Color3.fromHSV(0.5, 1, 1)   -- skeleton — стартует с другого hue

local function pCol(flag, staticCol) return CFG[flag] and pRGB or staticCol end
local function bCol(flag, staticCol) return CFG[flag] and bRGB or staticCol end
-- [FIX v21] skelCol() — использует sRGB (независимый clock), не pRGB
local function skelCol()
    return CFG.P_RGB_Skel and sRGB or CFG.P_SkelColor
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
    l.Thickness=thick or 1
    l.Color=col or Color3.new(1,1,1)
    l.Transparency=0          -- [FIX v21] явно
    l.Visible=false
    return l
end
local function dSquare(thick, filled)
    local s = safeDraw("Square")
    s.Thickness=thick or 1
    s.Filled=filled or false
    s.Transparency=0          -- [FIX v21] явно
    s.Visible=false
    return s
end
local function dText(sz, font)
    local t = safeDraw("Text")
    t.Size=sz or 13; t.Center=true; t.Outline=true
    t.OutlineColor=Color3.new(0,0,0)
    t.Font=font or 3
    t.Transparency=0          -- [FIX v21] явно
    t.Visible=false
    return t
end
local function dCircle()
    local c = safeDraw("Circle")
    c.Thickness=1.5; c.Filled=false; c.NumSides=24
    c.Transparency=0          -- [FIX v21] явно
    c.Visible=false
    return c
end
local function dCircleFilled()
    local c = safeDraw("Circle")
    c.Filled=true; c.NumSides=20
    c.Transparency=0          -- [FIX v21] явно
    c.Visible=false
    return c
end

-- ── Corner box ───────────────────────────────────────────────────────────
local CORNER_FRAC = 0.30
local function newCornerBox(col)
    local t = {}
    for i = 1, 8 do t[i] = dLine(1.8, col or Color3.fromRGB(0,200,255)) end
    return t
end
local function hideCorners(cb)
    for i = 1, 8 do local l = rawget(cb,i); if l then l.Visible=false end end
end
local function drawCornerBox(cb, bp, bs, col, show)
    if not show then hideCorners(cb); return end
    local lx = math.max(bs.X * CORNER_FRAC, 6)
    local ly = math.max(bs.Y * CORNER_FRAC, 6)
    local x1,y1 = bp.X, bp.Y
    local x2,y2 = bp.X+bs.X, bp.Y+bs.Y
    local function set(i,fx,fy,tx,ty)
        local l=cb[i]
        if l then
            l.From=Vector2.new(fx,fy); l.To=Vector2.new(tx,ty)
            l.Color=col
            l.Transparency=0  -- [FIX v21]
            l.Visible=true
        end
    end
    set(1,x1,y1,x1+lx,y1); set(2,x1,y1,x1,y1+ly)
    set(3,x2,y1,x2-lx,y1); set(4,x2,y1,x2,y1+ly)
    set(5,x1,y2,x1+lx,y2); set(6,x1,y2,x1,y2-ly)
    set(7,x2,y2,x2-lx,y2); set(8,x2,y2,x2,y2-ly)
end

-- ── Health bar: вертикальная полоска, БЕЗ цифр ───────────────────────────
-- [FIX v21] Transparency явно ставится в каждом кадре — не оставляем undefined
local function drawHpBar(bgSq, fillSq, barX, topY, boxH, ratio, show)
    if not show then
        bgSq.Visible=false; fillSq.Visible=false; return
    end
    local h   = math.max(boxH, 6)
    local BAR = 4
    -- фон
    bgSq.Position    = Vector2.new(barX, topY)
    bgSq.Size        = Vector2.new(BAR, h)
    bgSq.Color       = Color3.fromRGB(15, 15, 15)
    bgSq.Transparency= 0.3   -- [FIX v21] всегда 0.3, не мусор от executor
    bgSq.Visible     = true
    -- заливка: зелёный → жёлтый → красный
    local fh = math.max(h * ratio, 1)
    fillSq.Position    = Vector2.new(barX, topY + h - fh)
    fillSq.Size        = Vector2.new(BAR, fh)
    fillSq.Color       = Color3.fromHSV(ratio * 0.33, 1, 1)
    fillSq.Transparency= 0   -- [FIX v21] всегда 0
    fillSq.Visible     = true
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
local P_FIELDS = {"fill","hpBg","hpFill","name","dist","tracer"}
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

-- [v21] Новые поля лута: dot, ring, backdrop, lblName, lblDist
local function hideAllL(e)
    e.dot.Visible=false; e.ring.Visible=false
    e.backdrop.Visible=false
    e.lblName.Visible=false; e.lblDist.Visible=false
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
            if CFG.NoRecoil      and nm:find("recoil",1,true) then d.Value=0    end
            if CFG.NoSpread      and nm:find("spread",1,true) then d.Value=0    end
            if CFG.InstantReload and nm:find("reload",1,true) then d.Value=0.01 end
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
    for i = 1, SKEL_N do
        local l = dLine(1, CFG.P_SkelColor)
        l.Transparency = 0  -- [FIX v21]
        skel[i] = l
    end
    return {
        corners = newCornerBox(CFG.P_BoxColor),
        fill    = dSquare(0, true),
        hpBg    = dSquare(0, true),
        hpFill  = dSquare(0, true),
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
        hpBg    = dSquare(0, true),
        hpFill  = dSquare(0, true),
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
-- LOOT ESP  — v21: переписан с нуля
-- ═══════════════════════════════════════════════════════════════════════════

-- ── Loot priority / colour ───────────────────────────────────────────────
local LOOT_PRIO = {
    -- tier 5 — RARE (красный)
    Safe=5, ["KGB Cache"]=5, ["KGB Satchel Bag"]=5, ["KGB Satchel"]=5,
    Airdrop=5, ["Military Supply Drop"]=5, ["EDF Supply Drop"]=5,
    ["Hidden Cache"]=5, ["Hidden Stash"]=5, Stash=5, ["Secret Cache"]=5,
    ["Helix Case"]=5, ["Organ Cooler"]=5, ["Serum Case"]=5, ["Stim Box"]=5,
    ["Gift Box"]=5, ["Small Gift Box"]=5, ["Medium Gift Box"]=5, ["Large Gift Box"]=5,
    ["Large Abpopa Box"]=5, ["Large Abpopa Crate"]=5,
    ["Small Abpopa Box"]=5, ["Small Abpopa Crate"]=5,
    PC=5, Computer=5, Laptop=5, Server=5, ["Server Rack"]=5,
    ["Hacker Computer"]=5, Electronics=5,
    -- tier 4 — MIL (оранжевый)
    ["Military Crate"]=4, ["Military Box"]=4, ["Supply Drop"]=4,
    ["Weapon Cache"]=4, ["Weapon Box"]=4, ["Weapon Crate"]=4,
    ["Ammo Box"]=4, ["Ammo Crate"]=4, ["Grenade Crate"]=4, ["Grenade Box"]=4,
    ["Shipping Crate"]=4, ["Large Shipping Crate"]=4,
    ["Filing Cabinet"]=4, Locker=4,
    ["Modification Station"]=4, Toolbox=4, ["Tool Box"]=4,
    ["Sports Bag"]=4, ["Satchel Bag"]=4, ["Tactical Bag"]=4,
    -- tier 3 — MED (жёлтый)
    Medbag=3, ["Medical Bag"]=3, Medkit=3, ["First Aid Kit"]=3,
    ["Crash Bag"]=3, ["Cash Register"]=3, Lunchbox=3,
    ["Food Crate"]=3, Fridge=3, Freezer=3,
    -- tier 2 — COM (голубой)
    ["Ammo Pouch"]=2, Backpack=2, Rucksack=2, Bag=2,
}

-- [v21] Цвета лута с насыщенностью как в топ-скриптах
local function lootColor(p)
    if p>=5 then return Color3.fromRGB(255, 60,  60)  end  -- RED   (редкий)
    if p>=4 then return Color3.fromRGB(255,165,   0)  end  -- ORANGE (военный)
    if p>=3 then return Color3.fromRGB(240,210,   0)  end  -- YELLOW (мед/еда)
    if p>=2 then return Color3.fromRGB(80, 210, 255)  end  -- CYAN  (обычный)
    return               Color3.fromRGB(185,185, 185)       -- GREY  (неизвестный)
end

-- [v21] Фон backdrop тоже по тиру, но темнее
local function lootBdColor(p)
    if p>=5 then return Color3.fromRGB(80,  10, 10) end
    if p>=4 then return Color3.fromRGB(70,  40,  0) end
    if p>=3 then return Color3.fromRGB(55,  50,  0) end
    if p>=2 then return Color3.fromRGB(0,   45, 70) end
    return               Color3.fromRGB(20,  20, 20)
end

local function lootPrio(dn)
    if LOOT_PRIO[dn] then return LOOT_PRIO[dn] end
    local lo = dn:lower()
    for k,v in pairs(LOOT_PRIO) do
        if lo:find(k:lower(),1,true) then return v end
    end
    return 0
end

-- ── Вспомогательные проверки ─────────────────────────────────────────────
local OPEN_ATTRS = {"Opened","IsOpened","IsOpen","Open","Looted","Used"}

local function isLootContainer(obj)
    if not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end
    if obj:GetAttribute("CanSpawnLoot") ~= nil then return true end
    if obj:FindFirstChild("Inventory") then return true end
    local lo = obj.Name:lower()
    for k in pairs(LOOT_PRIO) do
        if lo == k:lower() then return true end
    end
    return false
end

local function isAlreadyOpened(c)
    local ok, v = pcall(function() return c:GetAttribute("CanSpawnLoot") end)
    if ok and v == false then return true end
    ok, v = pcall(function() return c:GetAttribute("IsOpened") end)
    if ok and v == true then return true end
    for _, nm in ipairs(OPEN_ATTRS) do
        local ch = c:FindFirstChild(nm)
        if ch then
            if ch:IsA("BoolValue") and ch.Value == true then return true end
            if ch:IsA("StringValue") and ch.Value ~= "" then return true end
        end
    end
    return false
end

local function hasPrompt(c)
    return c:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil
end

-- ── State ────────────────────────────────────────────────────────────────
local L_ESP          = {}
local OpenedContainers  = setmetatable({}, {__mode="k"})  -- weak-key
local WatchedContainers = {}
local AttrConns         = {}
local PromptConns       = {}

-- ── Drawing factory для лута [v21: полностью переписано] ─────────────────
--
-- Визуальная концепция (как в топ-скриптах Project Delta):
--   • Filled circle-dot (цвет по тиру, dotR по тиру)
--   • Тонкое кольцо-контур чёрное (1px)
--   • solid backdrop-прямоугольник (тёмный тир-цвет, opacity ~0.55)
--     с небольшим скруглением эффекта (нет в Drawing, делаем padding)
--   • lblName — название контейнера, жирный шрифт 13px, цвет по тиру
--   • lblDist — дистанция отдельной строкой под названием, 10px, серый
--
local function mkL()
    -- dot: заполненный кружок
    local dot = dCircleFilled()

    -- ring: контурный кружок, чёрный — создаём тонкий контур
    local ring = safeDraw("Circle")
    ring.NumSides=20; ring.Filled=false; ring.Thickness=1.2
    ring.Color=Color3.new(0,0,0); ring.Transparency=0.4; ring.Visible=false
    table.insert(DRAWN, ring)

    -- backdrop
    local bd = dSquare(0, true)
    bd.Color=Color3.new(0,0,0); bd.Transparency=0.45

    -- lblName — название, крупный, по тиру
    local nLbl = dText(13, 3)
    nLbl.Center=true; nLbl.Outline=true; nLbl.OutlineColor=Color3.new(0,0,0)

    -- lblDist — дистанция, мелкий, серый
    local dLbl = dText(10, 2)
    dLbl.Center=true; dLbl.Outline=true
    dLbl.OutlineColor=Color3.new(0,0,0)
    dLbl.Color=Color3.fromRGB(180,180,180)

    return {dot=dot, ring=ring, backdrop=bd, lblName=nLbl, lblDist=dLbl, conns={}}
end

-- ── Core purge ────────────────────────────────────────────────────────────
local function purgeL(c)
    local e = L_ESP[c]; if not e then return end   -- guard двойного вызова
    safeRemove(e.dot); safeRemove(e.ring)
    safeRemove(e.backdrop); safeRemove(e.lblName); safeRemove(e.lblDist)
    for _, cc in ipairs(e.conns) do pcall(function() cc:Disconnect() end) end
    L_ESP[c] = nil
end

-- ── Attribute hooks (идентичны v20, проверены) ───────────────────────────
local function hookContainerAttrs(c)
    if WatchedContainers[c] then return end
    WatchedContainers[c] = true
    if not AttrConns[c] then AttrConns[c] = {} end

    pcall(function()
        table.insert(AttrConns[c], c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function()
            local ok2, v = pcall(function() return c:GetAttribute("CanSpawnLoot") end)
            if ok2 and v == false then OpenedContainers[c]=true; purgeL(c) end
        end))
    end)

    for _, attr in ipairs(OPEN_ATTRS) do
        pcall(function()
            table.insert(AttrConns[c], c:GetAttributeChangedSignal(attr):Connect(function()
                local ok2, v = pcall(function() return c:GetAttribute(attr) end)
                if ok2 and v == true then OpenedContainers[c]=true; purgeL(c) end
            end))
        end)
    end

    local inv = c:FindFirstChild("Inventory")
    if inv then
        local initializing = true
        task.delay(2, function() initializing = false end)
        local function onInvChanged()
            if initializing then return end
            if #inv:GetChildren() == 0 then
                OpenedContainers[c]=true; purgeL(c)
            end
        end
        pcall(function()
            table.insert(AttrConns[c], inv.ChildAdded:Connect(onInvChanged))
            table.insert(AttrConns[c], inv.ChildRemoved:Connect(onInvChanged))
        end)
    end

    local function watchValChild(v)
        if v:IsA("BoolValue") then
            table.insert(AttrConns[c], v.Changed:Connect(function(val)
                if val == true then OpenedContainers[c]=true; purgeL(c) end
            end))
        elseif v:IsA("StringValue") then
            table.insert(AttrConns[c], v.Changed:Connect(function(val)
                if val ~= "" then OpenedContainers[c]=true; purgeL(c) end
            end))
        end
    end
    for _, nm in ipairs(OPEN_ATTRS) do
        local v = c:FindFirstChild(nm); if v then watchValChild(v) end
    end

    pcall(function()
        table.insert(AttrConns[c], c.AncestryChanged:Connect(function()
            if not c.Parent then
                task.defer(function() purgeL(c) end)
            end
        end))
    end)

    table.insert(AttrConns[c], c.DescendantAdded:Connect(function(d)
        if d:IsA("ProximityPrompt") then
            pcall(function()
                if not PromptConns[c] then PromptConns[c] = {} end
                table.insert(PromptConns[c], d.PromptTriggered:Connect(function()
                    OpenedContainers[c]=true; purgeL(c)
                end))
                table.insert(PromptConns[c], d.PromptButtonHoldBegan:Connect(function()
                    OpenedContainers[c]=true; purgeL(c)
                end))
            end)
        elseif d:IsA("ClickDetector") then
            pcall(function()
                if not PromptConns[c] then PromptConns[c] = {} end
                table.insert(PromptConns[c], d.MouseClick:Connect(function()
                    OpenedContainers[c]=true; purgeL(c)
                end))
            end)
        else
            for _, nm in ipairs(OPEN_ATTRS) do
                if d.Name == nm then watchValChild(d) end
            end
        end
    end))

    table.insert(AttrConns[c], c.DescendantRemoving:Connect(function(d)
        if d:IsA("ProximityPrompt") then
            task.delay(0.15, function()
                if L_ESP[c] and not hasPrompt(c) then
                    OpenedContainers[c]=true; purgeL(c)
                end
            end)
        end
    end))
end

local function hookPrompt(c)
    if PromptConns[c] and #PromptConns[c] > 0 then return end
    if not PromptConns[c] then PromptConns[c] = {} end

    local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        pcall(function()
            table.insert(PromptConns[c], prompt.PromptTriggered:Connect(function()
                OpenedContainers[c]=true; purgeL(c)
            end))
            table.insert(PromptConns[c], prompt.PromptButtonHoldBegan:Connect(function()
                OpenedContainers[c]=true; purgeL(c)
            end))
        end)
    end

    local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function()
            table.insert(PromptConns[c], cd.MouseClick:Connect(function()
                OpenedContainers[c]=true; purgeL(c)
            end))
        end)
    end
end

local function watchContainer(c)
    hookContainerAttrs(c)
    hookPrompt(c)
end

local function addL(c)
    if L_ESP[c] then return end
    if OpenedContainers[c] then return end
    if not isLootContainer(c) then return end
    if c:FindFirstChildOfClass("Humanoid") then return end
    if Players:GetPlayerFromCharacter(c) then return end
    if isAlreadyOpened(c) then OpenedContainers[c]=true; return end

    local e = mkL(); L_ESP[c] = e
    watchContainer(c)
end

local CONTAINER_SCAN_ROOTS = {
    "Containers","Map","World","Level","Props","Loot",
    "Objects","Interactables","Buildings","Lootables","Items","Static",
}

local function scanFolder(folder, depth)
    if not folder or depth > 4 then return end
    for _, c in ipairs(folder:GetChildren()) do
        if OpenedContainers[c] then continue end
        if isLootContainer(c) then
            addL(c)
        elseif c:IsA("Folder") or c:IsA("Model") then
            scanFolder(c, depth+1)
        end
    end
end

local function initialScan()
    local found = false
    for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do
        local folder = Workspace:FindFirstChild(rootName)
        if folder then found=true; scanFolder(folder, 1) end
    end
    if not found then
        for _, child in ipairs(Workspace:GetChildren()) do
            local lo = child.Name:lower()
            if lo ~= "camera" and lo ~= "terrain" and lo ~= "nocollision" then
                if child:IsA("Folder") or child:IsA("Model") then
                    scanFolder(child, 1)
                end
            end
        end
    end
end

initialScan()

for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do
    local folder = Workspace:FindFirstChild(rootName)
    if folder then
        table.insert(CONN, folder.DescendantAdded:Connect(function(d)
            if d:IsA("Model") then
                task.wait(0.25); if d and d.Parent then addL(d) end
            end
        end))
    end
end
table.insert(CONN, Workspace.ChildAdded:Connect(function(child)
    for _, rootName in ipairs(CONTAINER_SCAN_ROOTS) do
        if child.Name == rootName then
            task.wait(0.5)
            scanFolder(child, 1)
            child.DescendantAdded:Connect(function(d)
                if d:IsA("Model") then
                    task.wait(0.25); if d and d.Parent then addL(d) end
                end
            end)
            break
        end
    end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- AIM BUTTON (draggable touch)
-- ═══════════════════════════════════════════════════════════════════════════
local Gui = Instance.new("ScreenGui")
Gui.Name="PD_V21"; Gui.ResetOnSpawn=false; Gui.IgnoreGuiInset=true
pcall(function() Gui.Parent=CoreGui end)
table.insert(GUI_OBJ, Gui)

local AimBtn = Instance.new("TextButton")
AimBtn.Size=UDim2.new(0,64,0,64)
AimBtn.Position=UDim2.new(1,-90,0.5,0)
AimBtn.BackgroundColor3=Color3.fromRGB(12,12,18)
AimBtn.TextColor3=Color3.fromRGB(0,200,255)
AimBtn.Font=Enum.Font.GothamBold; AimBtn.Text="AIM"; AimBtn.TextSize=14
AimBtn.BorderSizePixel=0; AimBtn.Parent=Gui
do
    local u=Instance.new("UICorner"); u.CornerRadius=UDim.new(1,0); u.Parent=AimBtn
    local s=Instance.new("UIStroke"); s.Color=Color3.fromRGB(0,200,255)
    s.Thickness=1.6; s.Transparency=0.25; s.Parent=AimBtn
    local g=Instance.new("UIGradient")
    g.Color=ColorSequence.new{
        ColorSequenceKeypoint.new(0, Color3.fromRGB(0,170,220)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(0,80,140)),
    }
    g.Rotation=90; g.Parent=AimBtn
end
do
    local drag,dragStart,startPos
    local function setActive(on)
        CFG._aimHolding=on
        AimBtn.BackgroundColor3 = on and Color3.fromRGB(0,200,255) or Color3.fromRGB(12,12,18)
        AimBtn.TextColor3       = on and Color3.fromRGB(12,12,18)  or Color3.fromRGB(0,200,255)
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
    -- [FIX v21] _sHue движется независимо, стартовая фаза 0.5 (180°)
    --           При включении/выключении P_RGB_Skel hue не сбрасывается — нет прыжка
    _sHue = (_sHue + dt * CFG.P_RgbSpeed) % 1
    pRGB  = Color3.fromHSV(_pHue, 1, 1)
    bRGB  = Color3.fromHSV(_bHue, 1, 1)
    sRGB  = Color3.fromHSV(_sHue, 1, 1)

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
            if Camera:WorldToViewportPoint(rootP.Position).Z <= 0 then break end

            local boxCol = pCol("P_RGB_Box", CFG.P_BoxColor)
            if CFG.P_TeamColor and not CFG.P_RGB_Box then
                pcall(function() local tc=p.TeamColor; if tc then boxCol=tc.Color end end)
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
            drawHpBar(o.hpBg, o.hpFill, bp.X + bs.X + 3, bp.Y, bs.Y, ratio, CFG.P_Health)

            o.name.Visible = CFG.P_Name
            if CFG.P_Name then
                o.name.Text     = p.DisplayName
                o.name.Color    = pCol("P_RGB_Name", CFG.P_NameColor)
                o.name.Size     = 14
                o.name.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-24)
                o.name.Transparency = 0  -- [FIX v21]
            end

            o.dist.Visible = CFG.P_Dist
            if CFG.P_Dist then
                local wep = char:FindFirstChildOfClass("Tool")
                local dtxt = (CFG.P_Weapon and wep)
                    and ("[" .. wep.Name .. "]  " .. math.floor(d) .. "m")
                    or  (math.floor(d) .. "m")
                o.dist.Text     = dtxt
                o.dist.Color    = pCol("P_RGB_Dist", CFG.P_DistColor)
                o.dist.Size     = 11
                o.dist.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-11)
                o.dist.Transparency = 0  -- [FIX v21]
            end

            o.tracer.Visible = CFG.P_Tracer
            if CFG.P_Tracer then
                o.tracer.From  = Vector2.new(center.X, vp.Y)
                o.tracer.To    = Vector2.new(bp.X+bs.X*0.5, bp.Y+bs.Y)
                o.tracer.Color = pCol("P_RGB_Tracer", CFG.P_TracerColor)
                o.tracer.Thickness = 1
                o.tracer.Transparency = 0  -- [FIX v21]
            end

            -- [FIX v21] Skeleton — skelCol() = sRGB когда P_RGB_Skel, иначе P_SkelColor
            --           Transparency явно 0 — ключевой фикс невидимых цветов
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
                            line.From=sa; line.To=sb
                            line.Color=skelCol()
                            line.Transparency=0  -- [FIX v21] ключевое
                            line.Thickness=1.2
                            line.Visible=true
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
            if Camera:WorldToViewportPoint(rootP.Position).Z <= 0 then break end

            if CFG.Aim and CFG.AimBots and CFG._aimHolding then
                local ap  = FindPartDeep(m, CFG.AimPart) or rootP
                local ap3 = Camera:WorldToViewportPoint(ap.Position)
                if ap3.Z > 0 then
                    local sd=(Vector2.new(ap3.X,ap3.Y)-center).Magnitude
                    if sd < bestPx then bestPx=sd; aimTarget=ap; aimWorldPos=ap.Position end
                end
            end

            local boxCol = CFG.B_RGB_Box and bRGB or data.color
            drawCornerBox(o.corners, bp, bs, boxCol, CFG.B_CornerBox)

            o.fill.Visible = CFG.B_Fill
            if CFG.B_Fill then
                o.fill.Position=bp; o.fill.Size=bs
                o.fill.Color = CFG.B_RGB_Fill and bRGB or data.color
                o.fill.Transparency=0.84
            end

            local ratio = math.clamp(hum.Health/hum.MaxHealth, 0, 1)
            drawHpBar(o.hpBg, o.hpFill, bp.X + bs.X + 3, bp.Y, bs.Y, ratio, CFG.B_Health)

            o.name.Visible = CFG.B_Name
            if CFG.B_Name then
                local tierTag = data.tier==4 and " BOSS"
                             or data.tier==3 and " ELITE"
                             or data.tier==2 and " ARMED" or ""
                o.name.Text     = m.Name .. tierTag
                o.name.Color    = bCol("B_RGB_Name", CFG.B_NameColor)
                o.name.Size     = 13
                o.name.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-22)
                o.name.Transparency = 0  -- [FIX v21]
            end

            o.info.Visible = CFG.B_Dist
            if CFG.B_Dist then
                o.info.Text     = math.floor(d).."m  "..math.floor(hum.Health).."hp"
                o.info.Color    = bCol("B_RGB_Dist", CFG.B_DistColor)
                o.info.Size     = 10
                o.info.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-10)
                o.info.Transparency = 0  -- [FIX v21]
            end

            o.tracer.Visible = CFG.B_Tracer
            if CFG.B_Tracer then
                o.tracer.From  = Vector2.new(center.X, vp.Y)
                o.tracer.To    = Vector2.new(bp.X+bs.X*0.5, bp.Y+bs.Y)
                o.tracer.Color = bCol("B_RGB_Tracer", CFG.B_TracerColor)
                o.tracer.Thickness=1
                o.tracer.Transparency=0  -- [FIX v21]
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
                e.circle.Transparency=0  -- [FIX v21]
                local cr=6
                e.cross1.Visible=true
                e.cross1.From=sp+Vector2.new(-cr,-cr); e.cross1.To=sp+Vector2.new(cr,cr)
                e.cross1.Color=Color3.fromRGB(255,60,60); e.cross1.Transparency=0
                e.cross2.Visible=true
                e.cross2.From=sp+Vector2.new(cr,-cr);  e.cross2.To=sp+Vector2.new(-cr,cr)
                e.cross2.Color=Color3.fromRGB(255,60,60); e.cross2.Transparency=0
                e.lbl.Visible=true
                e.lbl.Text="[!] MINE  "..math.floor(md).."m"
                e.lbl.Position=sp+Vector2.new(0,radius+8); e.lbl.Color=mCol
                e.lbl.Transparency=0  -- [FIX v21]
                drawn=true
            until true
            if not drawn then hideAllM(e) end
        end
    else
        for _, e in pairs(M_ESP) do hideAllM(e) end
    end

    -- ══ LOOT ════════════════════════════════════════════════════════════
    -- [v21] render loop — полностью переписан.
    --       purgeL() удаляет запись асинхронно из сигналов.
    --       Здесь только рисуем то, что живо в L_ESP.
    --
    -- Визуал:
    --   dot  — заполненный кружок цвета тира (dotR по тиру)
    --   ring — чёрный контур-кружок
    --   backdrop — solid тёмный прямоугольник (opacity по дистанции)
    --   lblName  — "Название" цветом тира (13px)
    --   lblDist  — "000m" серый (10px) на строку ниже
    --
    if CFG.LootESP then
        for c, e in pairs(L_ESP) do
            local drawn = false
            repeat
                if not c.Parent then break end
                local pp = c.PrimaryPart or c:FindFirstChildOfClass("BasePart")
                if not pp then break end
                local ld = (pp.Position - rp.Position).Magnitude
                if ld > CFG.L_RenderDist then break end

                -- рендер-точка — чуть выше центра контейнера
                local sp, onScr = w2s(pp.Position + Vector3.new(0, 1.4, 0))
                if not onScr then break end

                local dn   = c:GetAttribute("DisplayName") or c.Name
                local prio = lootPrio(dn)
                local col  = lootColor(prio)
                local bdCol= lootBdColor(prio)

                -- fade: вблизи opacity=1, у границы opacity~0.4
                local t    = math.clamp(ld / CFG.L_RenderDist, 0, 1)
                local fade = math.max(0.35, 1 - t * 0.65)

                -- dotR по тиру: 5=RARE, 4=MIL, 3=MED, rest=3
                local dotR = prio >= 5 and 5 or prio >= 4 and 4 or 3

                -- dot
                e.dot.Position     = sp
                e.dot.Radius       = dotR
                e.dot.Color        = col
                e.dot.Transparency = 1 - fade  -- вблизи=0, вдали~0.65
                e.dot.Visible      = true

                -- ring (чёрный контур)
                e.ring.Position     = sp
                e.ring.Radius       = dotR + 2
                e.ring.Color        = Color3.new(0,0,0)
                e.ring.Transparency = math.min(0.85, (1-fade)+0.35)
                e.ring.Visible      = true

                -- текст
                local distTxt = math.floor(ld) .. "m"
                -- ширина строки названия (approximate): ~6.2px на символ для size 13
                local nameW   = #dn * 6.2
                local distW   = #distTxt * 5.8
                local maxW    = math.max(nameW, distW)
                local padX    = 7
                local padY    = 3
                -- backdrop: 2 строки (name + dist) = ~28px высота
                local bdH     = 28
                local bdW     = maxW + padX * 2
                local lblY    = sp.Y + dotR + 5

                -- backdrop
                e.backdrop.Position     = Vector2.new(sp.X - bdW*0.5, lblY)
                e.backdrop.Size         = Vector2.new(bdW, bdH)
                e.backdrop.Color        = bdCol
                e.backdrop.Transparency = math.max(0.35, 1 - fade * 0.6)
                e.backdrop.Visible      = true

                -- lblName — строка 1
                e.lblName.Text          = dn
                e.lblName.Color         = col
                e.lblName.Size          = 13
                e.lblName.Position      = Vector2.new(sp.X, lblY + padY + 1)
                e.lblName.Transparency  = math.max(0, 1 - fade)
                e.lblName.Center        = true
                e.lblName.Visible       = true

                -- lblDist — строка 2 (на 14px ниже)
                e.lblDist.Text          = distTxt
                e.lblDist.Color         = Color3.fromRGB(190,190,190)
                e.lblDist.Size          = 10
                e.lblDist.Position      = Vector2.new(sp.X, lblY + padY + 15)
                e.lblDist.Transparency  = math.max(0, 1 - fade + 0.1)
                e.lblDist.Center        = true
                e.lblDist.Visible       = true

                drawn = true
            until true
            if not drawn then hideAllL(e) end
        end
    else
        for _, e in pairs(L_ESP) do hideAllL(e) end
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
                        CFG._aimVel=CFG._aimVel:Lerp((aimWorldPos-CFG._aimPrevPos)/el, 0.3)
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
    warn("[PD v21] Rayfield unavailable"); Rayfield=nil
end
_G.PD_Rayfield21 = Rayfield
_G.PD_Rayfield   = _G.PD_Rayfield21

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
        Name="Project Delta v21", LoadingTitle="olliE's bench",
        LoadingSubtitle="v21 · Skel Fix · Loot Rewrite · HP Fixed",
        ConfigurationSaving={Enabled=true,FolderName="PD_V21",FileName="cfg"},
        Discord={Enabled=false}, KeySystem=false,
    })
    local CT  = W:CreateTab("Combat",  4483362458)
    local ET  = W:CreateTab("ESP",     4483362458)
    local RGB = W:CreateTab("RGB",     4483362458)
    local VT  = W:CreateTab("Visuals", 4483362458)
    local ST  = W:CreateTab("Safety",  4483362458)

    -- ── Combat ──────────────────────────────────────────────────────────
    CT:CreateSection("Aimbot")
    CT:CreateToggle({Name="Enable Aim",     CurrentValue=false, Flag="Aim_On",     Callback=function(v) CFG.Aim=v end})
    CT:CreateSlider({Name="Smoothness",     Range={0.02,0.30},  Increment=0.01,    CurrentValue=0.12, Flag="Aim_Smooth",  Callback=function(v) CFG.AimSmooth=v end})
    CT:CreateSlider({Name="FOV Radius",     Range={30,300},     Increment=5,       CurrentValue=160,  Flag="Aim_FOV",     Callback=function(v) CFG.AimFOV=v end})
    CT:CreateSlider({Name="Max Angle",      Range={1,30},       Increment=1,       CurrentValue=8,    Flag="Aim_Angle",   Callback=function(v) CFG.AimMaxAngle=v end})
    CT:CreateDropdown({Name="Target Part",  Options={"Head","UpperTorso","HumanoidRootPart"}, CurrentOption={"Head"}, Flag="Aim_Part",
        Callback=function(opt) CFG.AimPart=type(opt)=="table" and opt[1] or opt end})
    CT:CreateSlider({Name="Humanization",   Range={0,1},        Increment=0.05,    CurrentValue=0.35, Flag="Aim_Human",   Callback=function(v) CFG.AimHumanize=v end})
    CT:CreateSlider({Name="Prediction",     Range={0,0.15},     Increment=0.005,   CurrentValue=0.045,Flag="Aim_Pred",    Callback=function(v) CFG.AimPrediction=v end})
    CT:CreateSlider({Name="Sticky Time",    Range={0,0.5},      Increment=0.05,    CurrentValue=0.15, Flag="Aim_Sticky",  Callback=function(v) CFG.AimStickyTime=v end})
    CT:CreateToggle({Name="Aim Bots",       CurrentValue=true,  Flag="Aim_Bots",   Callback=function(v) CFG.AimBots=v end})
    CT:CreateToggle({Name="Aim Players",    CurrentValue=false, Flag="Aim_Players",Callback=function(v) CFG.AimPlayers=v end})
    CT:CreateSection("Gun Mods (UAC-safe)")
    CT:CreateToggle({Name="No Recoil",      CurrentValue=false, Flag="G_Recoil",   Callback=function(v) CFG.NoRecoil=v end})
    CT:CreateToggle({Name="No Spread",      CurrentValue=false, Flag="G_Spread",   Callback=function(v) CFG.NoSpread=v end})
    CT:CreateToggle({Name="Instant Reload", CurrentValue=false, Flag="G_Reload",   Callback=function(v) CFG.InstantReload=v end})

    -- ── ESP ──────────────────────────────────────────────────────────────
    ET:CreateSection("Players")
    ET:CreateToggle({Name="Player ESP",     CurrentValue=true,  Flag="P_ESP",    Callback=function(v) CFG.PlayerESP=v end})
    ET:CreateToggle({Name="Corner Box",     CurrentValue=true,  Flag="P_CBox",   Callback=function(v) CFG.P_CornerBox=v end})
    ET:CreateToggle({Name="Fill",           CurrentValue=true,  Flag="P_Fill",   Callback=function(v) CFG.P_Fill=v end})
    ET:CreateToggle({Name="Name",           CurrentValue=true,  Flag="P_Name",   Callback=function(v) CFG.P_Name=v end})
    ET:CreateToggle({Name="Distance",       CurrentValue=true,  Flag="P_Dist",   Callback=function(v) CFG.P_Dist=v end})
    ET:CreateToggle({Name="Health Bar",     CurrentValue=true,  Flag="P_HP",     Callback=function(v) CFG.P_Health=v end})
    ET:CreateToggle({Name="Skeleton",       CurrentValue=true,  Flag="P_Skel",   Callback=function(v) CFG.P_Skeleton=v end})
    ET:CreateToggle({Name="Weapon in Dist", CurrentValue=true,  Flag="P_Weapon", Callback=function(v) CFG.P_Weapon=v end})
    ET:CreateToggle({Name="Tracer",         CurrentValue=false, Flag="P_Tracer", Callback=function(v) CFG.P_Tracer=v end})
    ET:CreateToggle({Name="Team Color Box", CurrentValue=false, Flag="P_TeamC",  Callback=function(v) CFG.P_TeamColor=v end})
    ET:CreateSlider({Name="Max Distance",   Range={100,2000},   Increment=50, CurrentValue=500, Flag="P_DistMax",
        Callback=function(v) CFG.P_RenderDist=v end})

    ET:CreateSection("Bots (Hostile Only)")
    ET:CreateToggle({Name="Bot ESP",        CurrentValue=true,  Flag="B_ESP",    Callback=function(v) CFG.BotESP=v end})
    ET:CreateToggle({Name="Corner Box",     CurrentValue=true,  Flag="B_CBox",   Callback=function(v) CFG.B_CornerBox=v end})
    ET:CreateToggle({Name="Fill",           CurrentValue=true,  Flag="B_Fill",   Callback=function(v) CFG.B_Fill=v end})
    ET:CreateToggle({Name="Name",           CurrentValue=true,  Flag="B_Name",   Callback=function(v) CFG.B_Name=v end})
    ET:CreateToggle({Name="Distance & HP",  CurrentValue=true,  Flag="B_Dist",   Callback=function(v) CFG.B_Dist=v end})
    ET:CreateToggle({Name="Health Bar",     CurrentValue=true,  Flag="B_HP",     Callback=function(v) CFG.B_Health=v end})
    ET:CreateToggle({Name="Tracer",         CurrentValue=false, Flag="B_Tracer", Callback=function(v) CFG.B_Tracer=v end})
    ET:CreateSlider({Name="Max Distance",   Range={50,1500},    Increment=50, CurrentValue=300, Flag="B_DistMax",
        Callback=function(v) CFG.B_RenderDist=v end})

    ET:CreateSection("Loot (Auto-hides on Open)")
    ET:CreateToggle({Name="Loot ESP",       CurrentValue=true,  Flag="L_ESP",    Callback=function(v) CFG.LootESP=v end})
    ET:CreateSlider({Name="Max Distance",   Range={50,1000},    Increment=25, CurrentValue=250, Flag="L_DistMax",
        Callback=function(v) CFG.L_RenderDist=v end})

    ET:CreateSection("Mines / Traps")
    ET:CreateToggle({Name="Mine ESP",       CurrentValue=true,  Flag="M_ESP",    Callback=function(v) CFG.MineESP=v end})
    ET:CreateSlider({Name="Max Distance",   Range={50,500},     Increment=25, CurrentValue=200, Flag="M_DistMax",
        Callback=function(v) CFG.M_RenderDist=v end})

    -- ── RGB ──────────────────────────────────────────────────────────────
    RGB:CreateSection("Players — Rainbow")
    RGB:CreateSlider({Name="Speed", Range={0.1,5.0}, Increment=0.1, CurrentValue=0.6,
        Flag="P_RgbSpeed", Callback=function(v) CFG.P_RgbSpeed=v end})
    RGB:CreateToggle({Name="Box",      CurrentValue=false, Flag="P_RGB_Box",    Callback=function(v) CFG.P_RGB_Box=v    end})
    RGB:CreateToggle({Name="Fill",     CurrentValue=false, Flag="P_RGB_Fill",   Callback=function(v) CFG.P_RGB_Fill=v   end})
    -- [FIX v21] Skeleton RGB — _sHue независимый, 180° фазовый сдвиг
    RGB:CreateToggle({Name="Skeleton", CurrentValue=false, Flag="P_RGB_Skel",   Callback=function(v) CFG.P_RGB_Skel=v   end})
    RGB:CreateToggle({Name="Nickname", CurrentValue=false, Flag="P_RGB_Name",   Callback=function(v) CFG.P_RGB_Name=v   end})
    RGB:CreateToggle({Name="Distance", CurrentValue=false, Flag="P_RGB_Dist",   Callback=function(v) CFG.P_RGB_Dist=v   end})
    RGB:CreateToggle({Name="Tracer",   CurrentValue=false, Flag="P_RGB_Tracer", Callback=function(v) CFG.P_RGB_Tracer=v end})

    RGB:CreateSection("Players — Static Colour")
    RGB:CreateColorPicker({Name="Box",      Color=CFG.P_BoxColor,    Flag="C_P_Box",    Callback=function(c) CFG.P_BoxColor=c    end})
    RGB:CreateColorPicker({Name="Fill",     Color=CFG.P_FillColor,   Flag="C_P_Fill",   Callback=function(c) CFG.P_FillColor=c   end})
    RGB:CreateColorPicker({Name="Skeleton", Color=CFG.P_SkelColor,   Flag="C_P_Skel",   Callback=function(c) CFG.P_SkelColor=c   end})
    RGB:CreateColorPicker({Name="Nickname", Color=CFG.P_NameColor,   Flag="C_P_Name",   Callback=function(c) CFG.P_NameColor=c   end})
    RGB:CreateColorPicker({Name="Distance", Color=CFG.P_DistColor,   Flag="C_P_Dist",   Callback=function(c) CFG.P_DistColor=c   end})
    RGB:CreateColorPicker({Name="Tracer",   Color=CFG.P_TracerColor, Flag="C_P_Tracer", Callback=function(c) CFG.P_TracerColor=c end})

    RGB:CreateSection("Bots — Rainbow")
    RGB:CreateSlider({Name="Speed", Range={0.1,5.0}, Increment=0.1, CurrentValue=0.6,
        Flag="B_RgbSpeed", Callback=function(v) CFG.B_RgbSpeed=v end})
    RGB:CreateToggle({Name="Box",      CurrentValue=false, Flag="B_RGB_Box",    Callback=function(v) CFG.B_RGB_Box=v    end})
    RGB:CreateToggle({Name="Fill",     CurrentValue=false, Flag="B_RGB_Fill",   Callback=function(v) CFG.B_RGB_Fill=v   end})
    RGB:CreateToggle({Name="Nickname", CurrentValue=false, Flag="B_RGB_Name",   Callback=function(v) CFG.B_RGB_Name=v   end})
    RGB:CreateToggle({Name="Distance", CurrentValue=false, Flag="B_RGB_Dist",   Callback=function(v) CFG.B_RGB_Dist=v   end})
    RGB:CreateToggle({Name="Tracer",   CurrentValue=false, Flag="B_RGB_Tracer", Callback=function(v) CFG.B_RGB_Tracer=v end})

    RGB:CreateSection("Bots — Static Colour")
    RGB:CreateColorPicker({Name="Box",      Color=CFG.B_BoxColor,    Flag="C_B_Box",    Callback=function(c) CFG.B_BoxColor=c    end})
    RGB:CreateColorPicker({Name="Fill",     Color=CFG.B_FillColor,   Flag="C_B_Fill",   Callback=function(c) CFG.B_FillColor=c   end})
    RGB:CreateColorPicker({Name="Nickname", Color=CFG.B_NameColor,   Flag="C_B_Name",   Callback=function(c) CFG.B_NameColor=c   end})
    RGB:CreateColorPicker({Name="Distance", Color=CFG.B_DistColor,   Flag="C_B_Dist",   Callback=function(c) CFG.B_DistColor=c   end})
    RGB:CreateColorPicker({Name="Tracer",   Color=CFG.B_TracerColor, Flag="C_B_Tracer", Callback=function(c) CFG.B_TracerColor=c end})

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
        Title="Project Delta v21",
        Content="Skel RGB fixed · Loot ESP rebuilt · HP bar fixed",
        Duration=5,
    })
end

table.insert(CONN, LP.OnTeleport:Connect(function()
    pcall(function() getgenv().PD_V21_DESTROY() end)
end))
