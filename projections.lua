-- Project Delta — Unified Mobile v10 (Final)
-- olliE bench / Delta Executor / Android
-- UAC-safe: no speed, no jump, no teleport

if not game:IsLoaded() then repeat task.wait() until game:IsLoaded() end

local Players   = game:GetService("Players")
local RunService= game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting  = game:GetService("Lighting")
local CoreGui   = game:GetService("CoreGui")
local LP        = Players.LocalPlayer
local Camera    = Workspace.CurrentCamera

-- single-instance guard
if getgenv().PD_V10_LOADED then
    pcall(function() getgenv().PD_V10_DESTROY() end)
    task.wait(0.3)
end
getgenv().PD_V10_LOADED = true

local CONN, DRAWN, GUI_OBJ = {}, {}, {}

local function safeDraw(class)
    local ok, obj = pcall(Drawing.new, class)
    if ok then table.insert(DRAWN, obj); return obj end
    return nil
end

local function clearAll()
    for _, o in ipairs(DRAWN) do pcall(function() o:Remove() end) end
    DRAWN = {}
    for _, c in ipairs(CONN) do pcall(function() c:Disconnect() end) end
    CONN = {}
    for _, g in ipairs(GUI_OBJ) do pcall(function() g:Destroy() end) end
    GUI_OBJ = {}
    if _G.PD_Rayfield and _G.PD_Rayfield.Destroy then
        pcall(function() _G.PD_Rayfield:Destroy() end)
    end
end
getgenv().PD_V10_DESTROY = function() clearAll(); getgenv().PD_V10_LOADED = false end

-- ═══════════════════════════════════════════════════════════════════════════
-- CONFIG
-- ═══════════════════════════════════════════════════════════════════════════
local CFG = {
    PlayerESP=true, P_Box=true, P_Fill=true, P_Outline=true,
    P_Health=true, P_Name=true, P_Dist=true, P_Tracer=false,
    P_Skeleton=true, P_Weapon=true, P_RenderDist=500,

    BotESP=true, B_Box=true, B_Fill=true, B_Outline=true,
    B_Health=true, B_Name=true, B_Dist=true, B_Tracer=false,
    B_RenderDist=300,

    LootESP=true, L_RenderDist=250, L_ShowIcons=true,

    Aim=false, AimSmooth=0.12, AimFOV=160, AimPart="Head",
    AimBots=true, AimPlayers=false, AimHumanize=0.35,
    AimPrediction=0.045, AimSticky=true,

    NoRecoil=false, NoSpread=false, InstantReload=false,
    Fullbright=false,
    StaffProtection=true,

    _aimVel=Vector3.new(0,0,0), _aimPrevPos=nil, _aimPrevTime=0,
    _aimHolding=false, _lastStaffCheck=0,

    P_BoxColor=Color3.fromRGB(0,255,127),
    P_FillColor=Color3.fromRGB(0,255,127),
    P_SkelColor=Color3.fromRGB(255,180,0),
    P_TracerColor=Color3.fromRGB(255,60,60),
}

-- ═══════════════════════════════════════════════════════════════════════════
-- HOSTILE NPC DATABASE (полный)
-- ═══════════════════════════════════════════════════════════════════════════
local HOSTILE = {
    ["Highway Rat"]={tier=1,color=Color3.fromRGB(255,200,100)},
    ["Wasteland Rat"]={tier=1,color=Color3.fromRGB(255,200,100)},
    ["East Bandit"]={tier=1,color=Color3.fromRGB(255,180,80)},
    ["West Bandit"]={tier=1,color=Color3.fromRGB(255,180,80)},
    ["Highway Bandit"]={tier=2,color=Color3.fromRGB(255,140,0)},
    ["Wasteland Bandit"]={tier=2,color=Color3.fromRGB(255,140,0)},
    ["Sniper Bandit"]={tier=2,color=Color3.fromRGB(255,100,0)},
    ["Marksman Bandit"]={tier=2,color=Color3.fromRGB(255,100,0)},
    ["Anton Guard"]={tier=3,color=Color3.fromRGB(230,60,60)},
    ["Occupant Soldier"]={tier=3,color=Color3.fromRGB(80,80,200)},
    ["Occupant Sniper"]={tier=3,color=Color3.fromRGB(80,80,200)},
    ["Occupant Survey Team"]={tier=3,color=Color3.fromRGB(80,80,200)},
    ["UNO Soldier"]={tier=3,color=Color3.fromRGB(100,200,100)},
    ["Anton"]={tier=4,color=Color3.fromRGB(255,36,0)},
    ["Dozer"]={tier=4,color=Color3.fromRGB(180,0,0)},
    ["Whisper"]={tier=4,color=Color3.fromRGB(200,0,255)},
    ["Death"]={tier=4,color=Color3.fromRGB(255,0,0)},
    ["Griff"]={tier=4,color=Color3.fromRGB(255,36,0)},
    ["Scav King"]={tier=4,color=Color3.fromRGB(255,100,0)},
    ["MI-24V"]={tier=4,color=Color3.fromRGB(255,50,50)},
    ["BTR-80"]={tier=4,color=Color3.fromRGB(200,50,50)},
}
local PEACEFUL = {
    ["Tarmo"]=true,["Nurse"]=true,["Mihkel"]=true,["George"]=true,
    ["Seryozha"]=true,["Jake"]=true,["Broker"]=true,["Designer"]=true,
    ["Guide"]=true,["Anna"]=true,
}
local function classify(m)
    if Players:GetPlayerFromCharacter(m) then return nil end
    if PEACEFUL[m.Name] then return nil end
    local d = HOSTILE[m.Name]
    if d then return d end
    local h = m:FindFirstChildOfClass("Humanoid")
    if h and not Players:GetPlayerFromCharacter(m) then
        return {tier=0,color=Color3.fromRGB(180,180,180)}
    end
    return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- UTILS
-- ═══════════════════════════════════════════════════════════════════════════
local function rootPart()
    local c=LP.Character; return c and c:FindFirstChild("HumanoidRootPart")
end
local function w2s(pos)
    local p,vis=Camera:WorldToViewportPoint(pos)
    return Vector2.new(p.X,p.Y), vis and p.Z>0
end
local R15={
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},
}
local R6={{"Head","Torso"},{"Torso","Left Arm"},{"Torso","Right Arm"},{"Torso","Left Leg"},{"Torso","Right Leg"}}

local function getBBox(model)
    local minX,minY,maxX,maxY=math.huge,math.huge,-math.huge,-math.huge
    local any=false
    for _,p in ipairs(model:GetChildren()) do
        if p:IsA("BasePart") and p.Name~="HumanoidRootPart" then
            local sz,cf=p.Size,p.CFrame
            for _,c in ipairs({
                Vector3.new(sz.X/2,sz.Y/2,sz.Z/2),Vector3.new(-sz.X/2,sz.Y/2,sz.Z/2),
                Vector3.new(sz.X/2,-sz.Y/2,sz.Z/2),Vector3.new(-sz.X/2,-sz.Y/2,sz.Z/2),
                Vector3.new(sz.X/2,sz.Y/2,-sz.Z/2),Vector3.new(-sz.X/2,sz.Y/2,-sz.Z/2),
                Vector3.new(sz.X/2,-sz.Y/2,-sz.Z/2),Vector3.new(-sz.X/2,-sz.Y/2,-sz.Z/2),
            }) do
                local s,v=w2s((cf*CFrame.new(c)).Position)
                if v then any=true; minX=math.min(minX,s.X); minY=math.min(minY,s.Y); maxX=math.max(maxX,s.X); maxY=math.max(maxY,s.Y) end
            end
        end
    end
    if not any then return nil end
    return Vector2.new(minX,minY),Vector2.new(maxX-minX,maxY-minY)
end

local function newSquare(t,f)
    local s=safeDraw("Square"); if not s then return nil end
    s.Thickness=t or 1; s.Filled=f or false; s.Visible=false; return s
end
local function newText(sz)
    local t=safeDraw("Text"); if not t then return nil end
    t.Size=sz or 13; t.Center=true; t.Outline=true
    t.OutlineColor=Color3.new(0,0,0); t.Font=2; t.Visible=false; return t
end
local function newLine(t)
    local l=safeDraw("Line"); if not l then return nil end
    l.Thickness=t or 1; l.Visible=false; return l
end

-- ═══════════════════════════════════════════════════════════════════════════
-- STAFF PROTECTION
-- ═══════════════════════════════════════════════════════════════════════════
local function checkStaff()
    if not CFG.StaffProtection then return false end
    local now=tick(); if now-CFG._lastStaffCheck<3 then return false end
    CFG._lastStaffCheck=now
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=LP then
            local nm,dn=p.Name:lower(),p.DisplayName:lower()
            for _,kw in ipairs({"staff","mod","admin","dev","owner","delta"}) do
                if nm:find(kw) or dn:find(kw) then
                    CFG.Aim=false; CFG.NoRecoil=false; CFG.NoSpread=false
                    CFG.InstantReload=false; CFG.PlayerESP=false
                    CFG.BotESP=false; CFG.LootESP=false
                    pcall(function()
                        game:GetService("StarterGui"):SetCore("SendNotification",{
                            Title="⚠ Staff Detected",Text="Functions disabled.",Duration=8})
                    end)
                    return true
                end
            end
        end
    end
    return false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- GUN MODS (UAC-safe, property only)
-- ═══════════════════════════════════════════════════════════════════════════
local function applyGunMods()
    if not (CFG.NoRecoil or CFG.NoSpread or CFG.InstantReload) then return end
    local char=LP.Character; if not char then return end
    local tool=char:FindFirstChildOfClass("Tool"); if not tool then return end
    if CFG.NoRecoil then pcall(function()
        for _,d in ipairs(tool:GetDescendants()) do
            if d:IsA("NumberValue") and d.Name:lower():find("recoil") then d.Value=0 end
        end
    end) end
    if CFG.NoSpread then pcall(function()
        for _,d in ipairs(tool:GetDescendants()) do
            if d:IsA("NumberValue") and d.Name:lower():find("spread") then d.Value=0 end
        end
    end) end
    if CFG.InstantReload then pcall(function()
        for _,d in ipairs(tool:GetDescendants()) do
            if d:IsA("NumberValue") and d.Name:lower():find("reload") then d.Value=0.01 end
        end
    end) end
end
table.insert(CONN,RunService.Heartbeat:Connect(function()
    if tick()%0.5<0.02 then applyGunMods() end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- PLAYER ESP
-- ═══════════════════════════════════════════════════════════════════════════
local P_ESP={}
local function mkP()
    return{box=newSquare(1,false),boxOut=newSquare(2,false),fill=newSquare(0,true),
        name=newText(13),dist=newText(11),weapon=newText(10),
        hpbg=newSquare(0,true),hpfill=newSquare(0,true),tracer=newLine(1),
        skel=(function() local t={} for i=1,#R15 do t[i]=newLine(1) end return t end)()}
end
local function hideP(o)
    for _,v in pairs(o) do
        if type(v)=="userdata" then v.Visible=false
        elseif type(v)=="table" then for _,l in ipairs(v) do if l then l.Visible=false end end end
    end
end
local function removeP(p)
    local o=P_ESP[p]; if not o then return end
    for _,v in pairs(o) do
        if type(v)=="userdata" then pcall(function() v:Remove() end)
        elseif type(v)=="table" then for _,l in ipairs(v) do pcall(function() l:Remove() end) end end
    end
    P_ESP[p]=nil
end
local function addP(p)
    if p==LP or P_ESP[p] then return end
    P_ESP[p]=mkP()
end
for _,p in ipairs(Players:GetPlayers()) do addP(p) end
table.insert(CONN,Players.PlayerAdded:Connect(addP))
table.insert(CONN,Players.PlayerRemoving:Connect(removeP))

-- ═══════════════════════════════════════════════════════════════════════════
-- BOT ESP (hostile only)
-- ═══════════════════════════════════════════════════════════════════════════
local B_ESP={}
local function mkB()
    return{box=newSquare(1,false),boxOut=newSquare(2,false),fill=newSquare(0,true),
        name=newText(12),dist=newText(10),hpbg=newSquare(0,true),hpfill=newSquare(0,true),tracer=newLine(1)}
end
local function hideB(o) for _,v in pairs(o) do if type(v)=="userdata" then v.Visible=false end end end
local function removeB(m)
    local b=B_ESP[m]; if not b then return end
    for _,v in pairs(b.obj) do pcall(function() v:Remove() end) end
    if b.conn then pcall(function() b.conn:Disconnect() end) end
    B_ESP[m]=nil
end
local function addB(m)
    if B_ESP[m] or not m:IsA("Model") then return end
    local d=classify(m); if not d then return end
    local cn=m.AncestryChanged:Connect(function() if not m.Parent then removeB(m) end end)
    B_ESP[m]={obj=mkB(),data=d,conn=cn}
end
for _,c in ipairs(Workspace:GetDescendants()) do if c:IsA("Model") then addB(c) end end
table.insert(CONN,Workspace.DescendantAdded:Connect(function(d)
    if d:IsA("Model") then task.wait(0.2); addB(d) end
end))
table.insert(CONN,Workspace.DescendantRemoving:Connect(function(d)
    if d:IsA("Model") then removeB(d) end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOT ESP — MOMENTAL DISAPPEAR ON OPEN
-- ═══════════════════════════════════════════════════════════════════════════
local L_ESP={}
local Containers=Workspace:FindFirstChild("Containers") or Workspace

local LOOT_ICON={
    ["Military Crate"]="🟫",["Military Box"]="🟫",["KGB Cache"]="🔴",
    ["Safe"]="🔒",["Medbag"]="🩺",["Cash Register"]="💰",
    ["Backpack"]="🎒",["Weapon Cache"]="🔫",["Ammo Box"]="📦",
    ["Dead Body"]="💀",["Airdrop"]="🪂",["Supply Drop"]="🪂",
}
local LOOT_PRIO={
    ["Safe"]=5,["KGB Cache"]=5,["Airdrop"]=5,
    ["Military Crate"]=4,["Military Box"]=4,["Supply Drop"]=4,
    ["Weapon Cache"]=4,["Medbag"]=3,["Cash Register"]=3,
}
local function lootIcon(n)
    for k,v in pairs(LOOT_ICON) do if n:find(k) then return v end end
    return "📦"
end
local function lootColor(p)
    if p>=5 then return Color3.fromRGB(255,36,0) end
    if p>=4 then return Color3.fromRGB(255,150,0) end
    if p>=3 then return Color3.fromRGB(255,220,0) end
    return Color3.fromRGB(200,200,200)
end

local function mkL()
    return{lbl=newText(12),opened=false,conns={}}
end

-- Моментальный детект открытия: любой из трёх триггеров
local function addL(c)
    if L_ESP[c] or not c:IsA("Model") then return end
    local e=mkL(); L_ESP[c]=e

    -- 1) атрибут Opened / IsOpened / IsOpen
    for _,attr in ipairs({"Opened","IsOpened","IsOpen"}) do
        pcall(function()
            local cn=c:GetAttributeChangedSignal(attr):Connect(function()
                local ok,v=pcall(function() return c:GetAttribute(attr) end)
                if ok and v==true then e.opened=true end
            end)
            table.insert(e.conns,cn)
        end)
    end

    -- 2) ProximityPrompt.Triggered — срабатывает в момент открытия
    local prompt=c:FindFirstChildWhichIsA("ProximityPrompt",true)
    if prompt then
        local cn=prompt.Triggered:Connect(function()
            e.opened=true
        end)
        table.insert(e.conns,cn)
    end

    -- 3) ChildAdded — если при открытии внутрь добавляется модель лута
    local cn=c.ChildAdded:Connect(function(child)
        if child:IsA("Model") or child:IsA("BasePart") then
            e.opened=true
        end
    end)
    table.insert(e.conns,cn)

    -- очистка при удалении
    local ac=c.AncestryChanged:Connect(function()
        if not c.Parent then
            local x=L_ESP[c]
            if x then
                if x.lbl then pcall(function() x.lbl:Remove() end) end
                for _,cc in ipairs(x.conns) do pcall(function() cc:Disconnect() end) end
            end
            L_ESP[c]=nil
        end
    end)
    table.insert(e.conns,ac)
end

for _,c in ipairs(Containers:GetDescendants()) do if c:IsA("Model") then addL(c) end end
table.insert(CONN,Containers.DescendantAdded:Connect(function(c)
    if c:IsA("Model") then task.wait(0.2); addL(c) end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- AIM BUTTON (touch, draggable)
-- ═══════════════════════════════════════════════════════════════════════════
local Gui=Instance.new("ScreenGui")
Gui.Name="PD_V10"; Gui.ResetOnSpawn=false; Gui.IgnoreGuiInset=true
pcall(function() Gui.Parent=CoreGui end)
table.insert(GUI_OBJ,Gui)

local AimBtn=Instance.new("TextButton")
AimBtn.Size=UDim2.new(0,64,0,64)
AimBtn.Position=UDim2.new(1,-90,0.5,0)
AimBtn.BackgroundColor3=Color3.fromRGB(20,20,25)
AimBtn.TextColor3=Color3.fromRGB(0,255,180)
AimBtn.Font=Enum.Font.GothamBold; AimBtn.Text="AIM"; AimBtn.TextSize=14
AimBtn.BorderSizePixel=0; AimBtn.Parent=Gui
local UIC=Instance.new("UICorner"); UIC.CornerRadius=UDim.new(1,0); UIC.Parent=AimBtn
local UIS=Instance.new("UIStroke"); UIS.Color=Color3.fromRGB(0,255,180); UIS.Thickness=1.5; UIS.Transparency=0.4; UIS.Parent=AimBtn

local drag,dragStart,startPos
AimBtn.InputBegan:Connect(function(inp)
    if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
        drag=true; dragStart=inp.Position; startPos=AimBtn.Position
        CFG._aimHolding=true
        AimBtn.BackgroundColor3=Color3.fromRGB(0,255,180); AimBtn.TextColor3=Color3.fromRGB(20,20,25)
    end
end)
AimBtn.InputChanged:Connect(function(inp)
    if drag and (inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseMovement) then
        local d=inp.Position-dragStart
        AimBtn.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y)
    end
end)
AimBtn.InputEnded:Connect(function(inp)
    if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
        drag=false; CFG._aimHolding=false
        AimBtn.BackgroundColor3=Color3.fromRGB(20,20,25); AimBtn.TextColor3=Color3.fromRGB(0,255,180)
    end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- RENDER LOOP
-- ═══════════════════════════════════════════════════════════════════════════
local fovCircle=safeDraw("Circle")
if fovCircle then
    fovCircle.Thickness=1; fovCircle.Color=Color3.fromRGB(0,220,90)
    fovCircle.Filled=false; fovCircle.NumSides=36; fovCircle.Visible=false
end
local espAccum=0

table.insert(CONN,RunService.RenderStepped:Connect(function(dt)
    if checkStaff() then
        for _,o in pairs(P_ESP) do hideP(o) end
        for _,b in pairs(B_ESP) do hideB(b.obj) end
        for _,e in pairs(L_ESP) do if e.lbl then e.lbl.Visible=false end end
        if fovCircle then fovCircle.Visible=false end
        return
    end

    local rp=rootPart(); if not rp then return end
    local vp=Camera.ViewportSize; local center=vp/2
    local aimT,aimPos,best=nil,nil,CFG.AimFOV+1

    -- ── Players ──
    for p,o in pairs(P_ESP) do
        if not p.Parent or p==LP or not CFG.PlayerESP then hideP(o); continue end
        local char=p.Character; if not char then hideP(o); continue end
        local hum=char:FindFirstChildOfClass("Humanoid")
        local rootP=char:FindFirstChild("HumanoidRootPart")
        if not hum or not rootP or hum.Health<=0 then hideP(o); continue end
        local d=(rootP.Position-rp.Position).Magnitude
        if d>CFG.P_RenderDist then hideP(o); continue end
        local bp,bs=getBBox(char); if not bp then hideP(o); continue end
        local sp,on=w2s(rootP.Position); if not on then hideP(o); continue end

        if CFG.Aim and CFG.AimPlayers and CFG._aimHolding then
            local ap=char:FindFirstChild(CFG.AimPart) or rootP
            local asp,av=Camera:WorldToViewportPoint(ap.Position)
            if av then local sd=(Vector2.new(asp.X,asp.Y)-center).Magnitude
                if sd<best then best=sd; aimT=ap; aimPos=ap.Position end end
        end

        if o.fill then o.fill.Visible=CFG.P_Fill; o.fill.Position=bp; o.fill.Size=bs; o.fill.Color=CFG.P_FillColor; o.fill.Transparency=0.75 end
        if o.box then o.box.Visible=CFG.P_Box; o.box.Position=bp; o.box.Size=bs; o.box.Color=CFG.P_BoxColor end
        if o.boxOut then o.boxOut.Visible=CFG.P_Box and CFG.P_Outline
            if o.boxOut.Visible then o.boxOut.Position=bp-Vector2.new(1,1); o.boxOut.Size=bs+Vector2.new(2,2); o.boxOut.Color=Color3.new(0,0,0) end end
        if o.hpbg and o.hpfill then
            o.hpbg.Visible=CFG.P_Health; o.hpfill.Visible=CFG.P_Health
            if CFG.P_Health then local ratio=math.clamp(hum.Health/hum.MaxHealth,0,1)
                local bw=4; local bx=bp.X-bw-3
                o.hpbg.Position=Vector2.new(bx,bp.Y); o.hpbg.Size=Vector2.new(bw,bs.Y); o.hpbg.Color=Color3.new(0,0,0)
                o.hpfill.Position=Vector2.new(bx,bp.Y+bs.Y*(1-ratio)); o.hpfill.Size=Vector2.new(bw,bs.Y*ratio); o.hpfill.Color=Color3.fromHSV(ratio*0.33,1,1) end end
        if o.name then o.name.Visible=CFG.P_Name
            if CFG.P_Name then o.name.Text=p.DisplayName; o.name.Color=Color3.new(1,1,1); o.name.Position=Vector2.new(sp.X,bp.Y-16) end end
        if o.dist then o.dist.Visible=CFG.P_Dist
            if CFG.P_Dist then o.dist.Text=math.floor(d).."m"; o.dist.Color=Color3.fromRGB(180,180,180); o.dist.Position=Vector2.new(sp.X,bp.Y+bs.Y+4) end end
        if o.weapon then local tool=char:FindFirstChildOfClass("Tool")
            o.weapon.Visible=CFG.P_Weapon and tool~=nil
            if o.weapon.Visible then o.weapon.Text=tool.Name; o.weapon.Color=Color3.fromRGB(200,200,255); o.weapon.Position=Vector2.new(sp.X,bp.Y+bs.Y+18) end end
        if o.skel then
            local bones=char:FindFirstChild("LowerTorso") and R15 or R6
            for i=1,#o.skel do local line=o.skel[i]
                if CFG.P_Skeleton and bones[i] then
                    local a=char:FindFirstChild(bones[i][1]); local b=char:FindFirstChild(bones[i][2])
                    if a and b then local sa,va=w2s(a.Position); local sb,vb=w2s(b.Position)
                        if va and vb then line.Visible=true; line.From=sa; line.To=sb; line.Color=CFG.P_SkelColor
                        else line.Visible=false end
                    else line.Visible=false end
                else line.Visible=false end end end
    end

    -- ── Bots ──
    for m,b in pairs(B_ESP) do
        local o,data=b.obj,b.data
        if not m.Parent or not CFG.BotESP then hideB(o); continue end
        local hum=m:FindFirstChildOfClass("Humanoid")
        local rootP=m:FindFirstChild("HumanoidRootPart")
        if not hum or not rootP or hum.Health<=0 then hideB(o); continue end
        local d=(rootP.Position-rp.Position).Magnitude
        if d>CFG.B_RenderDist then hideB(o); continue end
        local bp,bs=getBBox(m); if not bp then hideB(o); continue end
        local sp,on=w2s(rootP.Position); if not on then hideB(o); continue end
        if CFG.Aim and CFG.AimBots and CFG._aimHolding then
            local ap=m:FindFirstChild(CFG.AimPart) or rootP
            local asp,av=Camera:WorldToViewportPoint(ap.Position)
            if av then local sd=(Vector2.new(asp.X,asp.Y)-center).Magnitude
                if sd<best then best=sd; aimT=ap; aimPos=ap.Position end end end

        if o.fill then o.fill.Visible=CFG.B_Fill; o.fill.Position=bp; o.fill.Size=bs; o.fill.Color=data.color; o.fill.Transparency=0.8 end
        if o.box then o.box.Visible=CFG.B_Box; o.box.Position=bp; o.box.Size=bs; o.box.Color=data.color end
        if o.boxOut then o.boxOut.Visible=CFG.B_Box and CFG.B_Outline
            if o.boxOut.Visible then o.boxOut.Position=bp-Vector2.new(1,1); o.boxOut.Size=bs+Vector2.new(2,2); o.boxOut.Color=Color3.new(0,0,0) end end
        if o.hpbg and o.hpfill then
            o.hpbg.Visible=CFG.B_Health; o.hpfill.Visible=CFG.B_Health
            if CFG.B_Health then local ratio=math.clamp(hum.Health/hum.MaxHealth,0,1)
                local bw=4; local bx=bp.X-bw-3
                o.hpbg.Position=Vector2.new(bx,bp.Y); o.hpbg.Size=Vector2.new(bw,bs.Y); o.hpbg.Color=Color3.new(0,0,0)
                o.hpfill.Position=Vector2.new(bx,bp.Y+bs.Y*(1-ratio)); o.hpfill.Size=Vector2.new(bw,bs.Y*ratio); o.hpfill.Color=Color3.fromHSV(ratio*0.33,1,1) end end
        if o.name then o.name.Visible=CFG.B_Name
            if CFG.B_Name then local sfx=data.tier==4 and " ☠" or data.tier==3 and " ⚠" or ""
                o.name.Text=m.Name..sfx; o.name.Color=data.color; o.name.Position=Vector2.new(sp.X,bp.Y-16) end end
        if o.dist then o.dist.Visible=CFG.B_Dist
            if CFG.B_Dist then o.dist.Text=math.floor(d).."m  "..math.floor(hum.Health).."hp"; o.dist.Color=Color3.fromRGB(180,180,180); o.dist.Position=Vector2.new(sp.X,bp.Y+bs.Y+4) end end
    end

    -- ── Loot (моментальное исчезновение) ──
    espAccum+=dt
    if espAccum>=0.25 then
        espAccum-=0.25
        for c,e in pairs(L_ESP) do
            local lbl=e.lbl; if not lbl then continue end
            if not c.Parent or e.opened or not CFG.LootESP then lbl.Visible=false; continue end
            local pp=c.PrimaryPart; if not pp then lbl.Visible=false; continue end
            local d=(pp.Position-rp.Position).Magnitude
            if d>CFG.L_RenderDist then lbl.Visible=false; continue end
            local sp,on=w2s(pp.Position); if not on then lbl.Visible=false; continue end
            local dn=c:GetAttribute("DisplayName") or c.Name
            local prio=0; for k,v in pairs(LOOT_PRIO) do if dn:find(k) then prio=v; break end end
            local txt=""; if CFG.L_ShowIcons then txt=lootIcon(dn).." " end
            txt=txt..dn.." ["..math.floor(d).."m]"
            lbl.Text=txt; lbl.Position=Vector2.new(sp.X,sp.Y); lbl.Color=lootColor(prio); lbl.Visible=true
        end
    end

    -- ── Aim ──
    if CFG.Aim and CFG._aimHolding and aimT and aimPos and rp then
        local now=tick()
        if CFG._aimPrevPos and dt>0 then
            local el=now-CFG._aimPrevTime
            if el>0 and el<0.5 then CFG._aimVel=CFG._aimVel:Lerp((aimPos-CFG._aimPrevPos)/el,0.3) end
        end
        CFG._aimPrevPos=aimPos; CFG._aimPrevTime=now
        local tPos=aimPos+CFG._aimVel*CFG.AimPrediction
        if CFG.AimHumanize>0 then tPos=tPos+Vector3.new((math.random()-0.5)*CFG.AimHumanize,(math.random()-0.5)*CFG.AimHumanize,0)*2 end
        local look=CFrame.lookAt(Camera.CFrame.Position,tPos)
        local alpha=math.clamp(CFG.AimSmooth*dt*60,0.02,0.5)
        pcall(function() Camera.CFrame=Camera.CFrame:Lerp(look,alpha) end)
    end

    if fovCircle then
        if CFG.Aim and CFG._aimHolding then fovCircle.Position=center; fovCircle.Radius=CFG.AimFOV; fovCircle.Visible=true
        else fovCircle.Visible=false end
    end
end))

-- ═══════════════════════════════════════════════════════════════════════════
-- RAYFIELD UI (тёмная тема)
-- ═══════════════════════════════════════════════════════════════════════════
local Rayfield=loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
_G.PD_Rayfield=Rayfield

local function hookRayfield(g)
    local cn=g:GetPropertyChangedSignal("Enabled"):Connect(function()
        if not g.Enabled then
            for _,o in pairs(P_ESP) do hideP(o) end
            for _,b in pairs(B_ESP) do hideB(b.obj) end
            for _,e in pairs(L_ESP) do if e.lbl then e.lbl.Visible=false end end
            if fovCircle then fovCircle.Visible=false end
        end
    end)
    table.insert(CONN,cn)
end
local function findRF(parent)
    for _,v in ipairs(parent:GetChildren()) do
        if v.Name:lower():find("rayfield") then hookRayfield(v); return true end
    end
    return false
end
if not findRF(CoreGui) and not findRF(LP.PlayerGui) then
    local c1,c2
    c1=CoreGui.ChildAdded:Connect(function(v) if v.Name:lower():find("rayfield") then hookRayfield(v); c1:Disconnect(); if c2 then c2:Disconnect() end end end)
    c2=LP.PlayerGui.ChildAdded:Connect(function(v) if v.Name:lower():find("rayfield") then hookRayfield(v); c2:Disconnect(); if c1 then c1:Disconnect() end end end)
    table.insert(CONN,c1); table.insert(CONN,c2)
end

local Window=Rayfield:CreateWindow({
    Name="Project Delta — Unified v10",
    LoadingTitle="olliE's bench",
    LoadingSubtitle="Safe Mode / Final",
    ConfigurationSaving={Enabled=true,FolderName="PD_V10",FileName="cfg"},
    Discord={Enabled=false}, KeySystem=false,
})

local CombatTab=Window:CreateTab("Combat",4483362458)
local EspTab=Window:CreateTab("ESP",4483362458)
local VisTab=Window:CreateTab("Visuals",4483362458)
local SetTab=Window:CreateTab("Safety / Settings",4483362458)

-- Combat
CombatTab:CreateSection("Aim")
CombatTab:CreateToggle({Name="Enable Aim",CurrentValue=false,Flag="Aim_On",Callback=function(v) CFG.Aim=v end})
CombatTab:CreateSlider({Name="Smoothness",Range={0.02,0.30},Increment=0.01,CurrentValue=0.12,Flag="Aim_Smooth",Callback=function(v) CFG.AimSmooth=v end})
CombatTab:CreateSlider({Name="FOV Radius",Range={30,300},Increment=10,CurrentValue=160,Flag="Aim_FOV",Callback=function(v) CFG.AimFOV=v end})
CombatTab:CreateDropdown({Name="Target Part",Options={"Head","UpperTorso","HumanoidRootPart"},CurrentOption={"Head"},Flag="Aim_Part",Callback=function(opt) CFG.AimPart=type(opt)=="table" and opt[1] or opt end})
CombatTab:CreateSlider({Name="Humanization",Range={0,1},Increment=0.05,CurrentValue=0.35,Flag="Aim_Human",Callback=function(v) CFG.AimHumanize=v end})
CombatTab:CreateSlider({Name="Prediction",Range={0,0.15},Increment=0.005,CurrentValue=0.045,Flag="Aim_Pred",Callback=function(v) CFG.AimPrediction=v end})
CombatTab:CreateToggle({Name="Aim Bots",CurrentValue=true,Flag="Aim_Bots",Callback=function(v) CFG.AimBots=v end})
CombatTab:CreateToggle({Name="Aim Players",CurrentValue=false,Flag="Aim_Players",Callback=function(v) CFG.AimPlayers=v end})

CombatTab:CreateSection("Gun Mods (UAC-safe)")
CombatTab:CreateToggle({Name="No Recoil",CurrentValue=false,Flag="G_Recoil",Callback=function(v) CFG.NoRecoil=v end})
CombatTab:CreateToggle({Name="No Spread",CurrentValue=false,Flag="G_Spread",Callback=function(v) CFG.NoSpread=v end})
CombatTab:CreateToggle({Name="Instant Reload",CurrentValue=false,Flag="G_Reload",Callback=function(v) CFG.InstantReload=v end})

-- ESP
EspTab:CreateSection("Players")
EspTab:CreateToggle({Name="Player ESP",CurrentValue=true,Flag="P_ESP",Callback=function(v) CFG.PlayerESP=v end})
EspTab:CreateToggle({Name="Box",CurrentValue=true,Flag="P_Box",Callback=function(v) CFG.P_Box=v end})
EspTab:CreateToggle({Name="Filled",CurrentValue=true,Flag="P_Fill",Callback=function(v) CFG.P_Fill=v end})
EspTab:CreateToggle({Name="Name",CurrentValue=true,Flag="P_Name",Callback=function(v) CFG.P_Name=v end})
EspTab:CreateToggle({Name="Distance",CurrentValue=true,Flag="P_Dist",Callback=function(v) CFG.P_Dist=v end})
EspTab:CreateToggle({Name="Health",CurrentValue=true,Flag="P_HP",Callback=function(v) CFG.P_Health=v end})
EspTab:CreateToggle({Name="Skeleton",CurrentValue=true,Flag="P_Skel",Callback=function(v) CFG.P_Skeleton=v end})
EspTab:CreateToggle({Name="Weapon",CurrentValue=true,Flag="P_Weapon",Callback=function(v) CFG.P_Weapon=v end})
EspTab:CreateSlider({Name="Max Distance",Range={100,2000},Increment=50,CurrentValue=500,Flag="P_DistMax",Callback=function(v) CFG.P_RenderDist=v end})

EspTab:CreateSection("Bots (Hostile Only)")
EspTab:CreateToggle({Name="Bot ESP",CurrentValue=true,Flag="B_ESP",Callback=function(v) CFG.BotESP=v end})
EspTab:CreateToggle({Name="Box",CurrentValue=true,Flag="B_Box",Callback=function(v) CFG.B_Box=v end})
EspTab:CreateToggle({Name="Filled",CurrentValue=true,Flag="B_Fill",Callback=function(v) CFG.B_Fill=v end})
EspTab:CreateToggle({Name="Name",CurrentValue=true,Flag="B_Name",Callback=function(v) CFG.B_Name=v end})
EspTab:CreateToggle({Name="Distance",CurrentValue=true,Flag="B_Dist",Callback=function(v) CFG.B_Dist=v end})
EspTab:CreateSlider({Name="Max Distance",Range={50,1500},Increment=50,CurrentValue=300,Flag="B_DistMax",Callback=function(v) CFG.B_RenderDist=v end})

EspTab:CreateSection("Loot (Insta-Hide on Open)")
EspTab:CreateToggle({Name="Loot ESP",CurrentValue=true,Flag="L_ESP",Callback=function(v) CFG.LootESP=v end})
EspTab:CreateSlider({Name="Max Distance",Range={50,1000},Increment=25,CurrentValue=250,Flag="L_DistMax",Callback=function(v) CFG.L_RenderDist=v end})
EspTab:CreateToggle({Name="Show Icons",CurrentValue=true,Flag="L_Icons",Callback=function(v) CFG.L_ShowIcons=v end})

-- Visuals
VisTab:CreateSection("World")
VisTab:CreateToggle({Name="Fullbright",CurrentValue=false,Flag="FB",Callback=function(v) CFG.Fullbright=v
    pcall(function() if v then Lighting.Brightness=2; Lighting.Ambient=Color3.new(1,1,1); Lighting.OutdoorAmbient=Color3.new(1,1,1); Lighting.GlobalShadows=false; Lighting.ClockTime=14; Lighting.FogEnd=1e5 else Lighting.Brightness=1; Lighting.Ambient=Color3.fromRGB(70,70,70); Lighting.OutdoorAmbient=Color3.fromRGB(128,128,128); Lighting.GlobalShadows=true end end)
end})

-- Safety / Settings
SetTab:CreateSection("Safety")
SetTab:CreateToggle({Name="Staff Protection",CurrentValue=true,Flag="Staff_Prot",Callback=function(v) CFG.StaffProtection=v end})
SetTab:CreateSection("Colors")
SetTab:CreateColorPicker({Name="Player Box",Color=CFG.P_BoxColor,Flag="C_Box",Callback=function(c) CFG.P_BoxColor=c end})
SetTab:CreateColorPicker({Name="Player Fill",Color=CFG.P_FillColor,Flag="C_Fill",Callback=function(c) CFG.P_FillColor=c end})
SetTab:CreateColorPicker({Name="Skeleton",Color=CFG.P_SkelColor,Flag="C_Skel",Callback=function(c) CFG.P_SkelColor=c end})

Rayfield:Notify({Title="Unified v10",Content="Insta-hide loot / Full NPC DB / Staff Prot",Duration=5})

table.insert(CONN,LP.OnTeleport:Connect(function()
    pcall(function() getgenv().PD_V10_DESTROY() end)
end))
