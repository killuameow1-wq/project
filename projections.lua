-- Project Delta — Unified Mobile v20
-- olliE bench / Delta Executor / Android
-- UAC-safe: no speed, no jump, no teleport
--
-- v20 changes vs v19:
--   [FIX] Loot ESP полностью переписан с нуля:
--         · Архитектура из loot_purge_patch + LootEspV1
--         · Удаление ESP при открытии контейнера (все 4 сигнала)
--         · Слабые weak-таблицы — нет утечек памяти
--         · Нет иконок/символов в названии лута (★▲+·)
--         · Красивый стиль: цветная полоска-акцент + имя + дистанция
--         · Категории: RARE (красный) / MIL (оранжевый) / MED (жёлтый) / STD (серый)
--   [FIX] Skeleton colour: Color пишется в каждом фрейме независимо от Visible
--         → убраны все пути, где line.Color мог не обновляться
--   [FIX] HP bar: чистая вертикальная полоска слева от бокса, без текста hp
--         · Плавный цветовой градиент green→red по здоровью
--         · Тонкая тёмная подложка 3px, fill поверх
--   [FIX] B_FillColor теперь корректно читается (был баг v18)
--   [FIX] cleanWatchedContainers: dead-лист перед killLootDraw
--   [FIX] hookPrompt: нет дублирования соединений
--   [NEW] Loot рендер: backdrop с закруглённым акцентом, чёткий читабельный текст
--   [KEEP] RGB per-element, dual hue clocks, corner box, mine ESP, aimbot

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace  = game:GetService("Workspace")
local Lighting   = game:GetService("Lighting")
local CoreGui    = game:GetService("CoreGui")
local LP         = Players.LocalPlayer
local Camera     = Workspace.CurrentCamera

-- ── single-instance guard ────────────────────────────────────────────────
if getgenv().PD_V20_LOADED then
    pcall(function() getgenv().PD_V20_DESTROY() end)
    task.wait(0.3)
end
getgenv().PD_V20_LOADED = true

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
    for _, o in ipairs(DRAWN)   do pcall(function() o:Remove()     end) end
    for _, c in ipairs(CONN)    do pcall(function() c:Disconnect() end) end
    for _, g in ipairs(GUI_OBJ) do pcall(function() g:Destroy()    end) end
    DRAWN, CONN, GUI_OBJ = {}, {}, {}
    if _G.PD_Rayfield20 and _G.PD_Rayfield20.Destroy then
        pcall(function() _G.PD_Rayfield20:Destroy() end)
    end
end
getgenv().PD_V20_DESTROY = function()
    clearAll(); getgenv().PD_V20_LOADED = false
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

    -- ── Loot ──
    LootESP=true, L_RenderDist=250,

    -- ── Mine ──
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
local _pHue, _bHue = 0, 0
local pRGB = Color3.fromHSV(0,1,1)
local bRGB = Color3.fromHSV(0.5,1,1)

local function pCol(flag, staticCol) return CFG[flag] and pRGB or staticCol end
local function bCol(flag, staticCol) return CFG[flag] and bRGB or staticCol end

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
    l.Thickness=thick or 1; l.Color=col or Color3.new(1,1,1); l.Visible=false
    return l
end
local function dSquare(thick, filled)
    local s = safeDraw("Square")
    s.Thickness=thick or 1; s.Filled=filled or false; s.Visible=false
    return s
end
local function dText(sz, font)
    local t = safeDraw("Text")
    t.Size=sz or 13; t.Center=true; t.Outline=true
    t.OutlineColor=Color3.new(0,0,0); t.Font=font or 3; t.Visible=false
    return t
end
local function dCircle()
    local c = safeDraw("Circle")
    c.Thickness=1.5; c.Filled=false; c.NumSides=24; c.Visible=false
    return c
end
local function dCircleFilled()
    local c = safeDraw("Circle")
    c.Filled=true; c.NumSides=20; c.Visible=false
    return c
end

-- ── Corner box (thicker corners, 30% fraction) ───────────────────────────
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
        if l then l.From=Vector2.new(fx,fy); l.To=Vector2.new(tx,ty); l.Color=col; l.Visible=true end
    end
    set(1,x1,y1,x1+lx,y1); set(2,x1,y1,x1,y1+ly)
    set(3,x2,y1,x2-lx,y1); set(4,x2,y1,x2,y1+ly)
    set(5,x1,y2,x1+lx,y2); set(6,x1,y2,x1,y2-ly)
    set(7,x2,y2,x2-lx,y2); set(8,x2,y2,x2,y2-ly)
end

-- ── Health bar: вертикальная полоска СЛЕВА от бокса (3px wide) ──────────
-- [FIX v20] убран hpTxt / цифры; полоска рисуется чисто
-- barX = левый край бокса - 6
local function drawHpBar(bgSq, fillSq, barX, topY, boxH, ratio, show)
    if not show then
        bgSq.Visible=false; fillSq.Visible=false; return
    end
    local h   = math.max(boxH, 6)
    local BAR = 3
    -- подложка
    bgSq.Position    = Vector2.new(barX, topY)
    bgSq.Size        = Vector2.new(BAR, h)
    bgSq.Color       = Color3.fromRGB(15,15,15)
    bgSq.Transparency= 0.25
    bgSq.Visible     = true
    -- заливка: зелёный при полном HP, красный при низком
    local fh = math.max(h * ratio, 1)
    fillSq.Position    = Vector2.new(barX, topY + h - fh)
    fillSq.Size        = Vector2.new(BAR, fh)
    fillSq.Color       = Color3.fromHSV(ratio * 0.33, 0.95, 1)
    fillSq.Transparency= 0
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

local function hideAllL(e)
    e.accent.Visible=false; e.backdrop.Visible=false
    e.dot.Visible=false; e.lblName.Visible=false; e.lblDist.Visible=false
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
    for i = 1, SKEL_N do skel[i] = dLine(1, CFG.P_SkelColor) end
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
-- LOOT ESP v20 — ПОЛНАЯ ПЕРЕЗАПИСЬ
-- Архитектура: loot_purge_patch + LootEspV1 + новый визуальный стиль
-- ═══════════════════════════════════════════════════════════════════════════

-- ── Категории лута ────────────────────────────────────────────────────────
-- Тир 5 — RARE (красный): тайники, сейфы, электроника, аирдроп, ABPOPA
local RARE_EXACT = {
    ["hidden cache"]=true,["hidden stash"]=true,["stash"]=true,
    ["secret cache"]=true,["buried cache"]=true,["hidden box"]=true,
    ["safe"]=true,["cash register"]=true,
    ["helix case"]=true,["organ cooler"]=true,
    ["serum case"]=true,["stim box"]=true,
    ["kgb satchel bag"]=true,["kgb satchel"]=true,
    ["weapon harness"]=true,["rucksack"]=true,
    ["keychain"]=true,
    ["gift box"]=true,["small gift box"]=true,
    ["medium gift box"]=true,["large gift box"]=true,
    ["large abpopa box"]=true,["large abpopa crate"]=true,
    ["small abpopa box"]=true,["small abpopa crate"]=true,
    ["abpopa box"]=true,["abpopa crate"]=true,
    ["pc"]=true,["computer"]=true,["computer case"]=true,
    ["system unit"]=true,["pc case"]=true,["server"]=true,
    ["server rack"]=true,["hacker computer"]=true,
    ["laptop"]=true,["electronics"]=true,
    ["military supply drop"]=true,["edf supply drop"]=true,
}
local RARE_KEYS = {
    "hidden","cache","stash","secret","buried",
    "safe","register","helix","organ","serum","stim",
    "kgb satchel","abpopa","gift box",
    "weapon harness","rucksack","keychain",
    "supply drop","military supply",
    "laptop","hacker","server rack","server",
    "pc case","system unit","electronics",
}

-- Тир 4 — MIL (оранжевый): военные ящики, оружие, снаряжение
local MIL_EXACT = {
    ["military box"]=true,["military crate"]=true,
    ["large military box"]=true,["small military box"]=true,
    ["weapon box"]=true,["weapon crate"]=true,
    ["ammo box"]=true,["ammo crate"]=true,
    ["grenade crate"]=true,["grenade box"]=true,
    ["satchel bag"]=true,["kgb bag"]=true,
    ["sports bag"]=true,
    ["toolbox"]=true,["tool box"]=true,
    ["modification station"]=true,["modification bench"]=true,
    ["filing cabinet"]=true,["locker"]=true,
    ["shipping crate"]=true,
    ["large shipping crate"]=true,["small shipping crate"]=true,
    ["air drop"]=true,["edf supply"]=true,
    ["military supply"]=true,["arsenal"]=true,["armory"]=true,
    ["gun case"]=true,["rifle case"]=true,["pistol case"]=true,
    ["tactical bag"]=true,["army bag"]=true,
}
local MIL_KEYS = {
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

-- Тир 3 — MED (жёлтый): медицина, еда, холодильники
local MED_EXACT = {
    ["med bag"]=true,["medical bag"]=true,["medkit"]=true,
    ["first aid"]=true,["first aid kit"]=true,
    ["crash bag"]=true,["lunchbox"]=true,
    ["food crate"]=true,["ration"]=true,["provisions"]=true,
    ["medical supply"]=true,["pharmacy"]=true,
    ["fridge"]=true,["freezer"]=true,
}
local MED_KEYS = {
    "med bag","medical bag","medkit","first aid","crash bag",
    "lunchbox","food crate","ration","provision",
    "medical supply","pharmacy","fridge","freezer",
    "medical","food","water","heal","health","aid","drink",
    "kitchen","grocery","drug","consumable",
}

-- Приоритет: rare > med > mil. Всё неизвестное → mil.
local function lootCategory(name)
    if not name then return "mil" end
    local lo = name:lower()
    if RARE_EXACT[lo] then return "rare" end
    if MED_EXACT[lo]  then return "med"  end
    if MIL_EXACT[lo]  then return "mil"  end
    for _, k in ipairs(RARE_KEYS) do if lo:find(k,1,true) then return "rare" end end
    for _, k in ipairs(MED_KEYS)  do if lo:find(k,1,true) then return "med"  end end
    for _, k in ipairs(MIL_KEYS)  do if lo:find(k,1,true) then return "mil"  end end
    return "mil"
end

local CAT_COLOR = {
    rare = Color3.fromRGB(255, 55,  55),   -- красный
    mil  = Color3.fromRGB(255, 155,  0),   -- оранжевый
    med  = Color3.fromRGB(230, 215,  0),   -- жёлтый
    std  = Color3.fromRGB(175, 175, 175),  -- серый
}

-- ── Loot state tables ──────────────────────────────────────────────────────
-- L_ESP: obj → drawing entry. Присутствие = контейнер не открыт.
local L_ESP             = {}
-- Weak-key: GC'd Instance авто-удаляется (нет утечки)
local LOpenedContainers = setmetatable({}, {__mode="k"})
local LWatched          = {}   -- obj → true; защита от двойного hookup
local LAttrConns        = {}   -- obj → {conn, ...}
local LPromptConns      = {}   -- obj → {conn, ...}
local LWatchedCorpses   = {}   -- corpse → true
local lastLWatchClean   = 0
local L_WATCH_INT       = 6

-- ── Loot drawing factory ──────────────────────────────────────────────────
-- Стиль v20: цветная полоска-акцент слева + тёмный backdrop + имя + дистанция
local function mkL()
    -- accent: вертикальная цветная полоска слева от backdrop
    local accent = dSquare(0, true)
    -- backdrop: тёмный фон за текстом
    local bd = dSquare(0, true)
    bd.Color=Color3.new(0,0,0); bd.Transparency=0.52
    -- dot: маленькая точка в мире (позиция контейнера)
    local dot = dCircleFilled()
    -- name label
    local n = dText(13, 3)
    n.Center=false; n.Outline=true; n.OutlineColor=Color3.new(0,0,0)
    -- dist label
    local ds = dText(11, 2)
    ds.Center=false; ds.Outline=true; ds.OutlineColor=Color3.new(0,0,0)
    ds.Color=Color3.fromRGB(180,180,180)
    return {
        accent=accent, backdrop=bd,
        dot=dot, lblName=n, lblDist=ds,
        conns={},
    }
end

-- ── Core purge ─────────────────────────────────────────────────────────────
local function purgeL(c)
    local e = L_ESP[c]; if not e then return end
    safeRemove(e.accent); safeRemove(e.backdrop)
    safeRemove(e.dot); safeRemove(e.lblName); safeRemove(e.lblDist)
    for _, cc in ipairs(e.conns) do pcall(function() cc:Disconnect() end) end
    L_ESP[c] = nil
end

-- ── Attribute hooks ────────────────────────────────────────────────────────
local OPEN_ATTRS = {"Opened","IsOpened","IsOpen","Open","Looted","Used"}

local function hookContainerAttrs(c)
    if LWatched[c] then return end
    LWatched[c] = true
    if not LAttrConns[c] then LAttrConns[c] = {} end

    -- CanSpawnLoot = false → контейнер исчерпан (главный сигнал в PD)
    pcall(function()
        table.insert(LAttrConns[c], c:GetAttributeChangedSignal("CanSpawnLoot"):Connect(function()
            local ok, v = pcall(function() return c:GetAttribute("CanSpawnLoot") end)
            if ok and v == false then LOpenedContainers[c]=true; purgeL(c) end
        end))
    end)

    -- Variants: IsOpened / Opened / etc.
    for _, attr in ipairs(OPEN_ATTRS) do
        pcall(function()
            table.insert(LAttrConns[c], c:GetAttributeChangedSignal(attr):Connect(function()
                local ok, v = pcall(function() return c:GetAttribute(attr) end)
                if ok and v == true then LOpenedContainers[c]=true; purgeL(c) end
            end))
        end)
    end

    -- Inventory.ChildRemoved: 2s guard на инициализацию мира
    local inv = c:FindFirstChild("Inventory")
    if inv then
        local initializing = true
        task.delay(2, function() initializing = false end)
        local function onInvChanged()
            if initializing then return end
            if #inv:GetChildren() == 0 then
                LOpenedContainers[c]=true; purgeL(c)
            end
        end
        pcall(function()
            table.insert(LAttrConns[c], inv.ChildAdded:Connect(onInvChanged))
            table.insert(LAttrConns[c], inv.ChildRemoved:Connect(onInvChanged))
        end)
    end

    -- AncestryChanged: контейнер удалён из Workspace
    pcall(function()
        table.insert(LAttrConns[c], c.AncestryChanged:Connect(function()
            if not c.Parent then task.defer(function() purgeL(c) end) end
        end))
    end)

    -- DescendantAdded: late-spawn ProximityPrompt
    table.insert(LAttrConns[c], c.DescendantAdded:Connect(function(d)
        if d:IsA("ProximityPrompt") then
            pcall(function()
                if not LPromptConns[c] then LPromptConns[c]={} end
                table.insert(LPromptConns[c], d.PromptTriggered:Connect(function()
                    LOpenedContainers[c]=true; purgeL(c)
                end))
                table.insert(LPromptConns[c], d.PromptButtonHoldBegan:Connect(function()
                    LOpenedContainers[c]=true; purgeL(c)
                end))
            end)
        elseif d:IsA("ClickDetector") then
            pcall(function()
                if not LPromptConns[c] then LPromptConns[c]={} end
                table.insert(LPromptConns[c], d.MouseClick:Connect(function()
                    LOpenedContainers[c]=true; purgeL(c)
                end))
            end)
        end
    end))

    -- DescendantRemoving: prompt destroyed = opened
    table.insert(LAttrConns[c], c.DescendantRemoving:Connect(function(d)
        if d:IsA("ProximityPrompt") then
            task.delay(0.15, function()
                if L_ESP[c] and not c:FindFirstChildWhichIsA("ProximityPrompt",true) then
                    LOpenedContainers[c]=true; purgeL(c)
                end
            end)
        end
    end))
end

-- ── Prompt hooks ──────────────────────────────────────────────────────────
local function hookPrompt(c)
    -- [FIX v20] Защита от двойного соединения
    if LPromptConns[c] and #LPromptConns[c] > 0 then return end
    if not LPromptConns[c] then LPromptConns[c]={} end

    local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        pcall(function()
            table.insert(LPromptConns[c], prompt.PromptTriggered:Connect(function()
                LOpenedContainers[c]=true; purgeL(c)
            end))
            table.insert(LPromptConns[c], prompt.PromptButtonHoldBegan:Connect(function()
                LOpenedContainers[c]=true; purgeL(c)
            end))
        end)
    end

    local cd = c:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        pcall(function()
            table.insert(LPromptConns[c], cd.MouseClick:Connect(function()
                LOpenedContainers[c]=true; purgeL(c)
            end))
        end)
    end
end

local function watchContainer(c)
    hookContainerAttrs(c)
    hookPrompt(c)
end

-- ── Corpse inventory watch ─────────────────────────────────────────────────
local function watchCorpseInv(corpse)
    if LWatchedCorpses[corpse] then return end
    LWatchedCorpses[corpse] = true
    local inv = corpse:FindFirstChild("Inventory")
    if not inv then return end
    if not LAttrConns[corpse] then LAttrConns[corpse]={} end
    pcall(function()
        table.insert(LAttrConns[corpse], inv.ChildRemoved:Connect(function()
            if #inv:GetChildren() == 0 then
                LOpenedContainers[corpse]=true; purgeL(corpse)
            end
        end))
    end)
end

-- ── Periodic dead-container cleanup ───────────────────────────────────────
-- [FIX v20] dead-лист ПЕРЕД killLootDraw — не модифицируем во время pairs
local function cleanLWatched()
    local now = tick()
    if now - lastLWatchClean < L_WATCH_INT then return end
    lastLWatchClean = now

    local dead = {}
    for c in pairs(LWatched) do
        if not c or not c.Parent then dead[#dead+1]=c end
    end
    for _, c in ipairs(dead) do
        LWatched[c]           = nil
        LOpenedContainers[c]  = nil
        purgeL(c)   -- safe: guard внутри purgeL
        if LPromptConns[c] then
            for _, cn in ipairs(LPromptConns[c]) do pcall(function() cn:Disconnect() end) end
            LPromptConns[c]=nil
        end
        if LAttrConns[c] then
            for _, cn in ipairs(LAttrConns[c]) do pcall(function() cn:Disconnect() end) end
            LAttrConns[c]=nil
        end
    end

    local deadC = {}
    for corpse in pairs(LWatchedCorpses) do
        if not corpse or not corpse.Parent then deadC[#deadC+1]=corpse end
    end
    for _, corpse in ipairs(deadC) do
        LWatchedCorpses[corpse]=nil
        if LAttrConns[corpse] then
            for _, cn in ipairs(LAttrConns[corpse]) do pcall(function() cn:Disconnect() end) end
            LAttrConns[corpse]=nil
        end
    end
end

-- ── isLootContainer ────────────────────────────────────────────────────────
local CONTAINER_KNOWN = {}
-- заполняем из всех трёх словарей
for k in pairs(RARE_EXACT) do CONTAINER_KNOWN[k]=true end
for k in pairs(MIL_EXACT)  do CONTAINER_KNOWN[k]=true end
for k in pairs(MED_EXACT)  do CONTAINER_KNOWN[k]=true end

local function isLootContainer(obj)
    if not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end
    if obj:GetAttribute("CanSpawnLoot") ~= nil then return true end
    if obj:FindFirstChild("Inventory") then return true end
    local lo = obj.Name:lower()
    if CONTAINER_KNOWN[lo] then return true end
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
            if ch:IsA("BoolValue") and ch.Value==true then return true end
            if ch:IsA("StringValue") and ch.Value~="" then return true end
        end
    end
    return false
end

-- ── addL: зарегистрировать один контейнер ─────────────────────────────────
local function addL(c)
    if L_ESP[c] then return end
    if LOpenedContainers[c] then return end
    if not isLootContainer(c) then return end
    if c:FindFirstChildOfClass("Humanoid") then return end
    if Players:GetPlayerFromCharacter(c) then return end
    if isAlreadyOpened(c) then LOpenedContainers[c]=true; return end

    L_ESP[c] = mkL()
    watchContainer(c)
end

-- ── Scan roots ─────────────────────────────────────────────────────────────
local CONTAINER_SCAN_ROOTS = {
    "Containers","Map","World","Level","Props","Loot",
    "Objects","Interactables","Buildings","Lootables","Items","Static",
}

local function scanFolder(folder, depth)
    if not folder or depth > 4 then return end
    for _, c in ipairs(folder:GetChildren()) do
        if LOpenedContainers[c] then continue end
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

-- Hook DescendantAdded на scan roots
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
-- Поздняя репликация папок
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
Gui.Name="PD_V20"; Gui.ResetOnSpawn=false; Gui.IgnoreGuiInset=true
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
            -- [FIX v20] HP bar слева от бокса (barX = bp.X - 6)
            drawHpBar(o.hpBg, o.hpFill, bp.X - 6, bp.Y, bs.Y, ratio, CFG.P_Health)

            -- Name: одна строка выше бокса
            o.name.Visible = CFG.P_Name
            if CFG.P_Name then
                o.name.Text     = p.DisplayName
                o.name.Color    = pCol("P_RGB_Name", CFG.P_NameColor)
                o.name.Size     = 14
                o.name.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-24)
            end

            -- Distance / weapon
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
            end

            o.tracer.Visible = CFG.P_Tracer
            if CFG.P_Tracer then
                o.tracer.From  = Vector2.new(center.X, vp.Y)
                o.tracer.To    = Vector2.new(bp.X+bs.X*0.5, bp.Y+bs.Y)
                o.tracer.Color = pCol("P_RGB_Tracer", CFG.P_TracerColor)
                o.tracer.Thickness = 1
            end

            -- [FIX v20] Skeleton: Color пишется ВСЕГДА, независимо от Visible
            -- Это устраняет баг некоторых executor-ов, кешируюших Color при Visible=false
            local skelCol = pCol("P_RGB_Skel", CFG.P_SkelColor)
            local bones = char:FindFirstChild("LowerTorso") and R15 or R6
            for i = 1, SKEL_N do
                local line = o.skel[i]
                -- Всегда пишем Color — даже когда Visible=false
                line.Color = skelCol
                if CFG.P_Skeleton and bones[i] then
                    local pa = FindPartDeep(char, bones[i][1])
                    local pb = FindPartDeep(char, bones[i][2])
                    if pa and pb then
                        local sa,va = w2s(pa.Position)
                        local sb,vb = w2s(pb.Position)
                        if va and vb then
                            line.From=sa; line.To=sb
                            line.Thickness=1
                            line.Visible=true
                        else
                            line.Visible=false
                        end
                    else
                        line.Visible=false
                    end
                else
                    line.Visible=false
                end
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
                -- [FIX v20] B_FillColor теперь корректно читается
                o.fill.Color = CFG.B_RGB_Fill and bRGB or CFG.B_FillColor
                o.fill.Transparency=0.84
            end

            local ratio = math.clamp(hum.Health/hum.MaxHealth, 0, 1)
            drawHpBar(o.hpBg, o.hpFill, bp.X - 6, bp.Y, bs.Y, ratio, CFG.B_Health)

            o.name.Visible = CFG.B_Name
            if CFG.B_Name then
                local tierTag = data.tier==4 and " BOSS"
                             or data.tier==3 and " ELITE"
                             or data.tier==2 and " ARMED" or ""
                o.name.Text     = m.Name .. tierTag
                o.name.Color    = bCol("B_RGB_Name", CFG.B_NameColor)
                o.name.Size     = 13
                o.name.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-22)
            end

            o.info.Visible = CFG.B_Dist
            if CFG.B_Dist then
                o.info.Text     = math.floor(d).."m  "..math.floor(hum.Health).."hp"
                o.info.Color    = bCol("B_RGB_Dist", CFG.B_DistColor)
                o.info.Size     = 10
                o.info.Position = Vector2.new(bp.X+bs.X*0.5, bp.Y-10)
            end

            o.tracer.Visible = CFG.B_Tracer
            if CFG.B_Tracer then
                o.tracer.From  = Vector2.new(center.X, vp.Y)
                o.tracer.To    = Vector2.new(bp.X+bs.X*0.5, bp.Y+bs.Y)
                o.tracer.Color = bCol("B_RGB_Tracer", CFG.B_TracerColor)
                o.tracer.Thickness=1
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
                e.cross1.Visible=true
                e.cross1.From=sp+Vector2.new(-cr,-cr); e.cross1.To=sp+Vector2.new(cr,cr)
                e.cross1.Color=Color3.fromRGB(255,60,60)
                e.cross2.Visible=true
                e.cross2.From=sp+Vector2.new(cr,-cr);  e.cross2.To=sp+Vector2.new(-cr,cr)
                e.cross2.Color=Color3.fromRGB(255,60,60)
                e.lbl.Visible=true
                e.lbl.Text="[!] MINE  "..math.floor(md).."m"
                e.lbl.Position=sp+Vector2.new(0,radius+8); e.lbl.Color=mCol
                drawn=true
            until true
            if not drawn then hideAllM(e) end
        end
    else
        for _, e in pairs(M_ESP) do hideAllM(e) end
    end

    -- ══ LOOT ════════════════════════════════════════════════════════════
    -- [v20] Визуальный стиль: цветная полоска-акцент + тёмный фон + чистый текст
    -- Нет иконок (★▲+·), нет badge-ов — только имя + дистанция
    cleanLWatched()

    if CFG.LootESP then
        for c, e in pairs(L_ESP) do
            local drawn = false
            repeat
                if not c.Parent then break end
                local pp = c.PrimaryPart or c:FindFirstChildOfClass("BasePart")
                if not pp then break end
                local ld = (pp.Position - rp.Position).Magnitude
                if ld > CFG.L_RenderDist then break end

                local sp, onScr = w2s(pp.Position + Vector3.new(0,1.4,0))
                if not onScr then break end

                -- Имя: DisplayName или Name, без символов
                local dn = c:GetAttribute("DisplayName") or c.Name
                -- Категория и цвет
                local cat = lootCategory(dn)
                local col = CAT_COLOR[cat]

                -- Fade: near=bright, far=dim
                local t     = math.clamp(ld / CFG.L_RenderDist, 0, 1)
                local fade  = 1 - t * 0.60   -- [1.0 … 0.40]
                local trans = 1 - fade        -- Drawing.Transparency: 0=opaque

                -- ── Dot: маленькая точка ─────────────────────────────────
                local dotR = (cat=="rare") and 5 or (cat=="mil") and 4 or 3
                e.dot.Visible      = true
                e.dot.Position     = sp
                e.dot.Radius       = dotR
                e.dot.Color        = col
                e.dot.Transparency = trans

                -- ── Текстовый блок: backdrop + accent + name + dist ──────
                -- Раскладка:
                --   [ accent(2px) | name        ]
                --                   dist (серый)
                -- accent прилегает к левому краю backdrop
                local nameStr = dn
                local distStr = math.floor(ld).."m"

                local charW   = 6.2
                local nameW   = #nameStr * charW
                local distW   = #distStr * 5.6
                local lblW    = math.max(nameW, distW)
                local padX, padY = 7, 3
                local accentW = 2
                local blockW  = accentW + 4 + lblW + padX
                local blockH  = 28   -- name(13) + dist(11) + gap

                local bx = sp.X - blockW * 0.5
                local by = sp.Y + dotR + 5

                -- backdrop
                e.backdrop.Visible      = true
                e.backdrop.Position     = Vector2.new(bx, by)
                e.backdrop.Size         = Vector2.new(blockW, blockH)
                e.backdrop.Color        = Color3.new(0,0,0)
                e.backdrop.Transparency = math.min(0.95, trans + 0.35)

                -- accent полоска (2px, левый край backdrop)
                e.accent.Visible      = true
                e.accent.Position     = Vector2.new(bx, by)
                e.accent.Size         = Vector2.new(accentW, blockH)
                e.accent.Color        = col
                e.accent.Transparency = trans

                -- name
                local txtX = bx + accentW + 5
                e.lblName.Visible      = true
                e.lblName.Text         = nameStr
                e.lblName.Color        = col
                e.lblName.Size         = 13
                e.lblName.Center       = false
                e.lblName.Position     = Vector2.new(txtX, by + padY)
                e.lblName.Transparency = trans

                -- dist (серый, меньше)
                e.lblDist.Visible      = true
                e.lblDist.Text         = distStr
                e.lblDist.Color        = Color3.fromRGB(175,175,175)
                e.lblDist.Size         = 11
                e.lblDist.Center       = false
                e.lblDist.Position     = Vector2.new(txtX, by + padY + 14)
                e.lblDist.Transparency = math.min(1, trans + 0.15)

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
    warn("[PD v20] Rayfield unavailable"); Rayfield=nil
end
_G.PD_Rayfield20 = Rayfield
_G.PD_Rayfield   = _G.PD_Rayfield20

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
        Name="Project Delta v20", LoadingTitle="olliE's bench",
        LoadingSubtitle="Unified · Mobile · RGB Split · Loot v20",
        ConfigurationSaving={Enabled=true,FolderName="PD_V20",FileName="cfg"},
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
        Title="Project Delta v20",
        Content="Loot rebuild · Skeleton fix · HP bar left · No icons",
        Duration=5,
    })
end

table.insert(CONN, LP.OnTeleport:Connect(function()
    pcall(function() getgenv().PD_V20_DESTROY() end)
end))
