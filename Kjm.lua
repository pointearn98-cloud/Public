-- ============================================================
-- Aimob | Version: 3.0 (SpeedHubX Style GUI)
-- Everything OFF by default. Skills priority + M1 fallback.
-- Noclip move (passes through walls) + Player Noclip toggle.
-- Dynamic: Bosses, Quests, Dungeons, Event, Teleport.
-- ============================================================
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local HS = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local SG = game:GetService("StarterGui")
local TS = game:GetService("TweenService")

local player = Players.LocalPlayer
if not player then return end
local pg = player:WaitForChild("PlayerGui")

-- ============================================================
-- LOADING SCREEN
-- ============================================================
local function createLoading()
    local old = pg:FindFirstChild("AimobLoading")
    if old then old:Destroy() end
    local gui = Instance.new("ScreenGui", pg)
    gui.Name = "AimobLoading"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 1000
    local bg = Instance.new("Frame", gui)
    bg.Size = UDim2.new(1,0,1,0); bg.BackgroundColor3 = Color3.fromRGB(10,10,12); bg.BorderSizePixel = 0
    local c = Instance.new("Frame", bg)
    c.Size = UDim2.new(0,280,0,100); c.Position = UDim2.new(0.5,-140,0.5,-50)
    c.BackgroundColor3 = Color3.fromRGB(18,18,22); c.BorderSizePixel = 0
    Instance.new("UICorner", c).CornerRadius = UDim.new(0,8)
    local t = Instance.new("TextLabel", c)
    t.Size = UDim2.new(1,0,0,30); t.Position = UDim2.new(0,0,0,12)
    t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBold
    t.Text = "Aimob"; t.TextColor3 = Color3.fromRGB(240,240,245); t.TextSize = 20
    local st = Instance.new("TextLabel", c)
    st.Size = UDim2.new(1,0,0,20); st.Position = UDim2.new(0,0,0,42)
    st.BackgroundTransparency = 1; st.Font = Enum.Font.Gotham
    st.Text = "Loading..."; st.TextColor3 = Color3.fromRGB(160,160,170); st.TextSize = 12
    local bb = Instance.new("Frame", c)
    bb.Size = UDim2.new(1,-40,0,6); bb.Position = UDim2.new(0,20,0,74)
    bb.BackgroundColor3 = Color3.fromRGB(35,35,42); bb.BorderSizePixel = 0
    Instance.new("UICorner", bb).CornerRadius = UDim.new(0,3)
    local b = Instance.new("Frame", bb)
    b.Size = UDim2.new(0,0,1,0); b.BackgroundColor3 = Color3.fromRGB(220,50,50); b.BorderSizePixel = 0
    Instance.new("UICorner", b).CornerRadius = UDim.new(0,3)
    TS:Create(b, TweenInfo.new(2.0), {Size = UDim2.new(1,0,1,0)}):Play()
    task.delay(2.2, function()
        TS:Create(bg, TweenInfo.new(0.3), {BackgroundTransparency = 1}):Play()
        task.wait(0.3); gui:Destroy()
    end)
end
createLoading()

-- ============================================================
-- PATHS
-- ============================================================
local zap = RS:WaitForChild("ProjectGhoulNetwork"):WaitForChild("ZAP_RELIABLE")
local GO = workspace:FindFirstChild("GameObjects")
local alive = GO and GO:FindFirstChild("NPCs") and GO.NPCs:FindFirstChild("Alive")
local dial = GO and GO:FindFirstChild("Interactions") and GO.Interactions:FindFirstChild("DialogueNPCs")
local raidBoss = GO and GO:FindFirstChild("WorldProps") and GO.WorldProps:FindFirstChild("RaidBoss")
local data = player:FindFirstChild("data")
local qd = data and data:FindFirstChild("questData")

local M1_BUF    = buffer.fromstring("\000\006\000Attack\002\002\001\001")
local SKILL_BUF = buffer.fromstring("\000\006\000Attack\001\001\001")
local ATTACK_TAG = "Att\208\176ck"

-- ============================================================
-- SETTINGS (كل شيء OFF افتراضياً)
-- ============================================================
local S = {
    Run = false,              -- Auto Attack OFF
    Pos = "Above",
    H = 6,
    Spd = 60,
    AttackInt = 0.35,
    SkillInt = 1.5,
    MaxD = 30,
    Cur = nil, CurR = nil,
    LastAttack = 0, LastSkill = 0,
    SkillIdx = 1,
    Drift = Vector3.zero, DT = 0, FT = 0,
    SkillOn = {Z=false, X=false, C=false, V=false},
    EnteringBoss = false, BossTeleporter = nil, BossTimer = 0,
    Moving = false, MoveGoal = nil,
    NoclipMove = true,        -- Noclip تلقائي أثناء الحركة
    NoclipPerm = false,       -- Noclip دائم (من تبويب Player)
}

local function notify(t, txt)
    pcall(function() SG:SetCore("SendNotification", {Title=t, Text=txt, Duration=4}) end)
end

local function getChar()
    local c = player.Character
    if not c then return nil,nil,nil end
    local h = c:FindFirstChildOfClass("Humanoid")
    local r = c:FindFirstChild("HumanoidRootPart")
    if not h or not r or h.Health <= 0 then return nil,nil,nil end
    return c,h,r
end

local function getRoot(inst)
    if not inst or not inst:IsA("Model") then return nil end
    return inst.PrimaryPart or inst:FindFirstChild("HumanoidRootPart")
end

local function isAlive(inst)
    if not inst or not inst:IsA("Model") then return false end
    local h = inst:FindFirstChildOfClass("Humanoid")
    return h and h.Health > 0 and getRoot(inst) ~= nil
end

local function getNPCs()
    local t = {}
    if alive then
        for _, obj in ipairs(alive:GetChildren()) do
            if isAlive(obj) and not Players:GetPlayerFromCharacter(obj) then
                table.insert(t, obj)
            end
        end
    end
    return t
end

local function getQuest()
    if not qd or not qd.Value or qd.Value == "" or qd.Value == "{}" then return nil end
    local ok, res = pcall(function() return HS:JSONDecode(qd.Value) end)
    if not ok or type(res) ~= "table" or next(res) == nil then return nil end
    return res
end

local function norm(s) return tostring(s or ""):lower():gsub("[^%w]", "") end

local function findTarget(q, pr)
    local npcs = getNPCs()
    if #npcs == 0 then return nil end
    local w = q and norm(q.targetNPC or q.questName) or ""
    local named = {}
    if w ~= "" then
        for _, n in ipairs(npcs) do
            if norm(n.Name):gsub("%d+$", "") == w then table.insert(named, n) end
        end
    end
    local cand = (#named > 0) and named or npcs
    local best, bestD = nil, math.huge
    for _, n in ipairs(cand) do
        local r = getRoot(n)
        if r then
            local d = (r.Position - pr.Position).Magnitude
            if d < bestD then bestD, best = d, n end
        end
    end
    return best
end

local SKILL_MAP = {Z="skill1", X="skill2", C="skill3", V="skill4"}
local SKILL_ORDER = {"Z","X","C","V"}

local function fireM1(tr, pr)
    local dv = tr.Position - pr.Position
    if dv.Magnitude < 0.1 then return end
    local args = {
        M1_BUF,
        {{castRay = {origin = pr.CFrame, direction = vector.create(dv.X, dv.Y, dv.Z)}}},
        ATTACK_TAG
    }
    pcall(function() zap:FireServer(unpack(args)) end)
end

local function fireSkill(skillName, tr, pr)
    local dv = tr.Position - pr.Position
    if dv.Magnitude < 0.1 then return end
    local args = {
        SKILL_BUF,
        {{castRay = {origin = pr.CFrame, direction = vector.create(dv.X, dv.Y, dv.Z)}, isSkill = true, what = skillName}},
        ATTACK_TAG
    }
    pcall(function() zap:FireServer(unpack(args)) end)
end

local function tryAttack(tr, pr)
    if not tr or not tr.Parent then return end
    if (tr.Position - pr.Position).Magnitude > S.MaxD then return end
    local now = os.clock()

    -- 1) أولوية للمهارات
    if now - S.LastSkill >= S.SkillInt then
        for _ = 1, #SKILL_ORDER do
            local key = SKILL_ORDER[S.SkillIdx]
            S.SkillIdx = S.SkillIdx % #SKILL_ORDER + 1
            if S.SkillOn[key] then
                S.LastSkill = now
                fireSkill(SKILL_MAP[key], tr, pr)
                task.wait(0.05)
                break
            end
        end
    end

    -- 2) M1 دائماً (إذا جاهز)
    local now2 = os.clock()
    if now2 - S.LastAttack >= S.AttackInt then
        S.LastAttack = now2
        fireM1(tr, pr)
    end
end

-- ============================================================
-- FLOAT + MOVE (Auto Attack)
-- ============================================================
RunService.RenderStepped:Connect(function(dt)
    if S.EnteringBoss or S.Moving then return end
    if not S.Run then return end
    local _, hum, root = getChar()
    if not hum or not root or not S.CurR or not S.CurR.Parent then return end
    S.FT += dt; S.DT += dt
    if S.DT > 3 then
        S.DT = 0
        S.Drift = Vector3.new((math.random()-0.5)*0.6, 0, (math.random()-0.5)*0.6)
    end
    local v = (S.Pos == "Above") and S.H or -S.H
    local bob = math.sin(S.FT*0.7)*0.5
    local des = S.CurR.Position + Vector3.new(S.Drift.X, v+bob, S.Drift.Z)
    local cur = root.Position
    local diff = des - cur; local d = diff.Magnitude
    if d > 0.05 then
        root.CFrame = CFrame.lookAt(cur + diff.Unit * math.min(d, S.Spd * dt), S.CurR.Position)
    else
        root.CFrame = CFrame.lookAt(des, S.CurR.Position)
    end
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    hum.AutoRotate = false
end)

local function stopFly()
    S.Cur = nil; S.CurR = nil
    local _, h, r = getChar()
    if h then h.AutoRotate = true end
    if r then r.AssemblyLinearVelocity = Vector3.zero; r.AssemblyAngularVelocity = Vector3.zero end
end

-- ============================================================
-- FARM LOOP
-- ============================================================
task.spawn(function()
    while true do
        if S.Run then
            pcall(function()
                local char, _, root = getChar()
                if not char then stopFly() return end
                local t = S.Cur
                if t and (not t.Parent or not isAlive(t)) then t = nil; S.CurR = nil end
                if not t then
                    t = findTarget(getQuest(), root)
                    if t then S.Cur = t; S.CurR = getRoot(t)
                    else stopFly() return end
                end
                if S.CurR and S.CurR.Parent and isAlive(t) then
                    tryAttack(S.CurR, root)
                end
            end)
        end
        task.wait(0.05)
    end
end)

-- ============================================================
-- Boss Enter (20s على Teleporter)
-- ============================================================
local function startBossEnter(teleporter)
    local _, _, root = getChar()
    if not root or not teleporter then return end
    S.EnteringBoss = true
    S.BossTeleporter = teleporter
    S.BossTimer = 20
    local basePos = teleporter.Position + Vector3.new(0, 3, 0)
    root.CFrame = CFrame.new(basePos)
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum.WalkSpeed = 0; hum.JumpPower = 0 end
    notify("Boss Enter", "Standing on Teleporter for 20s...")
    task.spawn(function()
        for i = 1, 20 do
            if not S.EnteringBoss then break end
            local _, _, r = getChar()
            if r then r.CFrame = CFrame.new(basePos) end
            S.BossTimer = 20 - i
            task.wait(1)
        end
        S.EnteringBoss = false
        local h2 = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if h2 then h2.WalkSpeed = 16; h2.JumpPower = 50 end
        notify("Boss Enter", "Done")
    end)
end

-- ============================================================
-- NOCLIP MOVE (يمر عبر المباني كالشبح)
-- ============================================================
local function setCollide(enabled)
    if not player.Character then return end
    for _, p in ipairs(player.Character:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide = enabled end
    end
end

local function moveTo(targetPos, speed)
    local _,_,root = getChar()
    if not root or not targetPos then return end
    S.Moving = true
    S.MoveGoal = targetPos
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum.AutoRotate = false end
    if S.NoclipMove then setCollide(false) end
    task.spawn(function()
        local start = tick()
        local maxTime = 15
        while S.Moving and tick() - start < maxTime do
            local _,_,r = getChar()
            if not r then break end
            local diff = targetPos - r.Position
            local dist = diff.Magnitude
            if dist < 2 then break end
            local dt = 1/60
            local step = math.min(dist, (speed or S.Spd) * dt)
            r.CFrame = CFrame.lookAt(r.Position + diff.Unit * step, targetPos)
            r.AssemblyLinearVelocity = Vector3.zero
            r.AssemblyAngularVelocity = Vector3.zero
            if S.NoclipMove then setCollide(false) end
            task.wait(dt)
        end
        if not S.NoclipPerm then setCollide(true) end
        S.Moving = false
        local h2 = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if h2 then h2.AutoRotate = true end
    end)
end

-- ============================================================
-- NOCLIP PERMANENT LOOP
-- ============================================================
RunService.Stepped:Connect(function()
    if not S.NoclipPerm then return end
    setCollide(false)
end)

-- ============================================================
-- GUI (SpeedHubX Style)
-- ============================================================
task.delay(2.3, function()
    local old = pg:FindFirstChild("Aimob")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui", pg)
    gui.Name = "Aimob"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 999

    local main = Instance.new("Frame", gui)
    main.Size = UDim2.new(0, 560, 0, 340)
    main.Position = UDim2.new(0.5, -280, 0.5, -170)
    main.BackgroundColor3 = Color3.fromRGB(15, 15, 18)
    main.BorderSizePixel = 0
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)
    local stroke = Instance.new("UIStroke", main)
    stroke.Color = Color3.fromRGB(45, 45, 52); stroke.Thickness = 1

    local top = Instance.new("Frame", main)
    top.Size = UDim2.new(1, 0, 0, 28)
    top.BackgroundColor3 = Color3.fromRGB(20, 20, 24); top.BorderSizePixel = 0
    Instance.new("UICorner", top).CornerRadius = UDim.new(0, 8)

    local title = Instance.new("TextLabel", top)
    title.BackgroundTransparency = 1; title.Position = UDim2.new(0, 10, 0, 0)
    title.Size = UDim2.new(1, -60, 1, 0); title.Font = Enum.Font.GothamBold
    title.Text = "Aimob | Version: 3.0"; title.TextColor3 = Color3.fromRGB(220,60,60)
    title.TextSize = 12; title.TextXAlignment = Enum.TextXAlignment.Left

    local minBtn = Instance.new("TextButton", top)
    minBtn.Size = UDim2.new(0, 24, 0, 22); minBtn.Position = UDim2.new(1, -52, 0, 3)
    minBtn.BackgroundTransparency = 1; minBtn.Font = Enum.Font.GothamBold
    minBtn.Text = "—"; minBtn.TextColor3 = Color3.fromRGB(200,200,210); minBtn.TextSize = 16

    local closeBtn = Instance.new("TextButton", top)
    closeBtn.Size = UDim2.new(0, 24, 0, 22); closeBtn.Position = UDim2.new(1, -26, 0, 3)
    closeBtn.BackgroundTransparency = 1; closeBtn.Font = Enum.Font.GothamBold
    closeBtn.Text = "X"; closeBtn.TextColor3 = Color3.fromRGB(200,200,210); closeBtn.TextSize = 14
    closeBtn.Activated:Connect(function() gui.Enabled = false end)

    local side = Instance.new("Frame", main)
    side.Size = UDim2.new(0, 125, 1, -28); side.Position = UDim2.new(0, 0, 0, 28)
    side.BackgroundColor3 = Color3.fromRGB(18, 18, 22); side.BorderSizePixel = 0
    Instance.new("UICorner", side).CornerRadius = UDim.new(0, 8)

    local content = Instance.new("Frame", main)
    content.Size = UDim2.new(1, -135, 1, -38); content.Position = UDim2.new(0, 130, 0, 33)
    content.BackgroundColor3 = Color3.fromRGB(20, 20, 24); content.BorderSizePixel = 0
    Instance.new("UICorner", content).CornerRadius = UDim.new(0, 6)

    local contentTitle = Instance.new("TextLabel", content)
    contentTitle.Size = UDim2.new(1, -20, 0, 28); contentTitle.Position = UDim2.new(0, 10, 0, 6)
    contentTitle.BackgroundTransparency = 1; contentTitle.Font = Enum.Font.GothamBold
    contentTitle.Text = "Main"; contentTitle.TextColor3 = Color3.fromRGB(240,240,245)
    contentTitle.TextSize = 16; contentTitle.TextXAlignment = Enum.TextXAlignment.Left

    local pagesHolder = Instance.new("Frame", content)
    pagesHolder.Size = UDim2.new(1, -12, 1, -44); pagesHolder.Position = UDim2.new(0, 6, 0, 38)
    pagesHolder.BackgroundTransparency = 1

    local pages, sideBtns = {}, {}
    local tabs = {
        {name="Home", icon="🏠"}, {name="Farming", icon="⚔️"},
        {name="Bosses", icon="👹"}, {name="Dungeons", icon="🩸"},
        {name="Event", icon="🎄"}, {name="Player", icon="👤"},
        {name="Teleport", icon="🌀"}, {name="Quest", icon="📜"},
        {name="Settings", icon="⚙️"},
    }
    for i, t in ipairs(tabs) do
        local b = Instance.new("TextButton", side)
        b.Size = UDim2.new(1, -8, 0, 28); b.Position = UDim2.new(0, 4, 0, 4 + (i-1)*30)
        b.BackgroundColor3 = Color3.fromRGB(18, 18, 22); b.BorderSizePixel = 0
        b.Font = Enum.Font.Gotham; b.Text = " " .. t.icon .. "  " .. t.name
        b.TextColor3 = Color3.fromRGB(180, 180, 190); b.TextSize = 12
        b.TextXAlignment = Enum.TextXAlignment.Left
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
        sideBtns[i] = b

        local p = Instance.new("ScrollingFrame", pagesHolder)
        p.Size = UDim2.new(1, 0, 1, 0); p.BackgroundTransparency = 1
        p.BorderSizePixel = 0; p.ScrollBarThickness = 3
        p.CanvasSize = UDim2.new(0,0,0,0); p.Visible = (i == 1)
        pages[i] = p
    end

    local function switchTab(idx)
        for j, p in ipairs(pages) do p.Visible = (j == idx) end
        for j, b in ipairs(sideBtns) do
            b.BackgroundColor3 = (j == idx) and Color3.fromRGB(28,28,34) or Color3.fromRGB(18,18,22)
            b.TextColor3 = (j == idx) and Color3.fromRGB(240,240,245) or Color3.fromRGB(160,160,170)
        end
        contentTitle.Text = tabs[idx].name
    end
    for i, b in ipairs(sideBtns) do b.Activated:Connect(function() switchTab(i) end) end
    switchTab(2)

    local function makeToggle(parent, text, y, defaultOn, cb)
        local row = Instance.new("Frame", parent)
        row.Size = UDim2.new(1, -8, 0, 30); row.Position = UDim2.new(0, 4, 0, y)
        row.BackgroundColor3 = Color3.fromRGB(26, 26, 32); row.BorderSizePixel = 0
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)
        local lbl = Instance.new("TextLabel", row)
        lbl.Size = UDim2.new(1, -60, 1, 0); lbl.Position = UDim2.new(0, 10, 0, 0)
        lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.Gotham
        lbl.Text = text; lbl.TextColor3 = Color3.fromRGB(210,210,220); lbl.TextSize = 12
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        local sw = Instance.new("Frame", row)
        sw.Size = UDim2.new(0, 34, 0, 16); sw.Position = UDim2.new(1, -42, 0.5, -8)
        sw.BackgroundColor3 = defaultOn and Color3.fromRGB(220,50,50) or Color3.fromRGB(50,50,58)
        sw.BorderSizePixel = 0
        Instance.new("UICorner", sw).CornerRadius = UDim.new(0, 8)
        local knob = Instance.new("Frame", sw)
        knob.Size = UDim2.new(0, 12, 0, 12)
        knob.Position = defaultOn and UDim2.new(1,-14,0.5,-6) or UDim2.new(0,2,0.5,-6)
        knob.BackgroundColor3 = Color3.fromRGB(255,255,255); knob.BorderSizePixel = 0
        Instance.new("UICorner", knob).CornerRadius = UDim.new(0, 6)
        local state = defaultOn
        local btn = Instance.new("TextButton", row)
        btn.Size = UDim2.new(1, 0, 1, 0); btn.BackgroundTransparency = 1; btn.Text = ""
        btn.Activated:Connect(function()
            state = not state
            sw.BackgroundColor3 = state and Color3.fromRGB(220,50,50) or Color3.fromRGB(50,50,58)
            TS:Create(knob, TweenInfo.new(0.15), {Position = state and UDim2.new(1,-14,0.5,-6) or UDim2.new(0,2,0.5,-6)}):Play()
            if cb then cb(state) end
        end)
        return state
    end

    local function makeBtn(parent, text, x, y, w, h, cb, color)
        local b = Instance.new("TextButton", parent)
        b.Size = UDim2.new(w, 0, 0, h or 26); b.Position = UDim2.new(x, 0, 0, y)
        b.BackgroundColor3 = color or Color3.fromRGB(30,30,36); b.BorderSizePixel = 0
        b.Font = Enum.Font.GothamSemibold; b.Text = text
        b.TextColor3 = Color3.fromRGB(235,235,240); b.TextSize = 12
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
        b.Activated:Connect(cb or function() end)
        return b
    end

    local function makeInput(parent, text, x, y, w, cb)
        local tb = Instance.new("TextBox", parent)
        tb.Size = UDim2.new(w, 0, 0, 26); tb.Position = UDim2.new(x, 0, 0, y)
        tb.BackgroundColor3 = Color3.fromRGB(35,35,42); tb.BorderSizePixel = 0
        tb.Font = Enum.Font.Gotham; tb.Text = tostring(text)
        tb.TextColor3 = Color3.fromRGB(240,240,245); tb.TextSize = 12
        tb.ClearTextOnFocus = false
        Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 4)
        tb.FocusLost:Connect(function() if cb then cb(tb.Text) end end)
        return tb
    end

    -- Home
    local pHome = pages[1]
    local homeLbl = Instance.new("TextLabel", pHome)
    homeLbl.Size = UDim2.new(1,-8,0,110); homeLbl.Position = UDim2.new(0,4,0,4)
    homeLbl.BackgroundColor3 = Color3.fromRGB(26,26,32); homeLbl.BorderSizePixel = 0
    homeLbl.Font = Enum.Font.Gotham; homeLbl.TextColor3 = Color3.fromRGB(200,200,210)
    homeLbl.TextSize = 12; homeLbl.TextWrapped = true
    homeLbl.Text = "Welcome to Aimob\nEverything is OFF by default.\nEnable Auto Attack from Farming.\nSkills have priority over M1.\nUse Go to Quest/Boss/Dungeon (Noclip Move)."
    Instance.new("UICorner", homeLbl).CornerRadius = UDim.new(0,4)

    -- Farming
    local pFarm = pages[2]
    makeToggle(pFarm, "Auto Attack", 4, false, function(on) S.Run = on; if not on then stopFly() end; notify("Aimob","Auto: "..(on and "ON" or "OFF")) end)
    makeToggle(pFarm, "Position: Above", 38, true, function(on) S.Pos = on and "Above" or "Down" end)

    local hl = Instance.new("TextLabel", pFarm)
    hl.Size = UDim2.new(0.3,0,0,26); hl.Position = UDim2.new(0,4,0,74)
    hl.BackgroundTransparency = 1; hl.Font = Enum.Font.Gotham
    hl.Text = "Height:"; hl.TextColor3 = Color3.fromRGB(200,200,210); hl.TextSize = 12
    hl.TextXAlignment = Enum.TextXAlignment.Left
    makeInput(pFarm, S.H, 0.32, 74, 0.15, function(txt) local n = tonumber(txt); if n then S.H = math.clamp(n,3,80) end end)

    local sl = Instance.new("TextLabel", pFarm)
    sl.Size = UDim2.new(0.3,0,0,26); sl.Position = UDim2.new(0.5,0,0,74)
    sl.BackgroundTransparency = 1; sl.Font = Enum.Font.Gotham
    sl.Text = "MoveSpeed:"; sl.TextColor3 = Color3.fromRGB(200,200,210); sl.TextSize = 12
    sl.TextXAlignment = Enum.TextXAlignment.Left
    makeInput(pFarm, S.Spd, 0.82, 74, 0.16, function(txt) local n = tonumber(txt); if n then S.Spd = math.clamp(n,10,300) end end)

    local il = Instance.new("TextLabel", pFarm)
    il.Size = UDim2.new(0.3,0,0,26); il.Position = UDim2.new(0,4,0,108)
    il.BackgroundTransparency = 1; il.Font = Enum.Font.Gotham
    il.Text = "AttackInterval:"; il.TextColor3 = Color3.fromRGB(200,200,210); il.TextSize = 12
    il.TextXAlignment = Enum.TextXAlignment.Left
    makeInput(pFarm, S.AttackInt, 0.32, 108, 0.15, function(txt) local n = tonumber(txt); if n then S.AttackInt = math.clamp(n,0.1,2) end end)

    local sil = Instance.new("TextLabel", pFarm)
    sil.Size = UDim2.new(0.3,0,0,26); sil.Position = UDim2.new(0.5,0,0,108)
    sil.BackgroundTransparency = 1; sil.Font = Enum.Font.Gotham
    sil.Text = "SkillInterval:"; sil.TextColor3 = Color3.fromRGB(200,200,210); sil.TextSize = 12
    sil.TextXAlignment = Enum.TextXAlignment.Left
    makeInput(pFarm, S.SkillInt, 0.82, 108, 0.16, function(txt) local n = tonumber(txt); if n then S.SkillInt = math.clamp(n,0.5,5) end end)

    -- Skills (تبدأ OFF)
    local skillKeys = {"Z","X","C","V"}
    local skillBtnStates = {}
    for i, k in ipairs(skillKeys) do
        local b = makeBtn(pFarm, k, 0.02 + (i-1)*0.11, 144, 0.09, 24, function()
            S.SkillOn[k] = not S.SkillOn[k]
            skillBtnStates[k].BackgroundColor3 = S.SkillOn[k] and Color3.fromRGB(220,50,50) or Color3.fromRGB(30,30,36)
            notify("Skill "..k, S.SkillOn[k] and "ON" or "OFF")
        end)
        skillBtnStates[k] = b
    end

    -- Bosses (ديناميكي)
    local pBoss = pages[3]
    local bossList = Instance.new("ScrollingFrame", pBoss)
    bossList.Size = UDim2.new(1,-8,1,-8); bossList.Position = UDim2.new(0,4,0,4)
    bossList.BackgroundTransparency = 1; bossList.ScrollBarThickness = 3
    local bLayout = Instance.new("UIListLayout", bossList)
    bLayout.SortOrder = Enum.SortOrder.LayoutOrder; bLayout.Padding = UDim.new(0,4)

    local function refreshBosses()
        for _, c in ipairs(bossList:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
        if not raidBoss then return end
        local count = 0
        for _, b in ipairs(raidBoss:GetChildren()) do
            count += 1
            local tp = b:FindFirstChild("Teleporter", true)
            local available = tp ~= nil
            local row = Instance.new("Frame", bossList)
            row.Size = UDim2.new(1,-4,0,32); row.BackgroundColor3 = Color3.fromRGB(26,26,32)
            row.BorderSizePixel = 0
            Instance.new("UICorner", row).CornerRadius = UDim.new(0,4)
            local lbl = Instance.new("TextLabel", row)
            lbl.Size = UDim2.new(0.6,0,1,0); lbl.Position = UDim2.new(0,8,0,0)
            lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.Gotham
            lbl.Text = b.Name .. (available and " [Alive]" or " [Respawning]")
            lbl.TextColor3 = available and Color3.fromRGB(100,220,100) or Color3.fromRGB(220,100,100)
            lbl.TextSize = 12; lbl.TextXAlignment = Enum.TextXAlignment.Left
            local enterBtn = Instance.new("TextButton", row)
            enterBtn.Size = UDim2.new(0, 70, 0, 22); enterBtn.Position = UDim2.new(1, -76, 0.5, -11)
            enterBtn.BackgroundColor3 = Color3.fromRGB(50,50,58); enterBtn.BorderSizePixel = 0
            enterBtn.Font = Enum.Font.GothamSemibold; enterBtn.Text = "Go"
            enterBtn.TextColor3 = Color3.fromRGB(240,240,240); enterBtn.TextSize = 11
            Instance.new("UICorner", enterBtn).CornerRadius = UDim.new(0,4)
            enterBtn.Activated:Connect(function()
                if tp then
                    moveTo(tp.Position + Vector3.new(0,3,0), S.Spd)
                    task.wait(0.2)
                    startBossEnter(tp)
                else
                    notify("Boss", b.Name .. " is respawning!")
                end
            end)
        end
        bossList.CanvasSize = UDim2.new(0, 0, 0, count * 36)
    end
    refreshBosses()
    task.spawn(function()
        while gui.Parent do task.wait(3); pcall(refreshBosses) end
    end)

    -- Dungeons (ديناميكي)
    local pDung = pages[4]
    local dungList = Instance.new("ScrollingFrame", pDung)
    dungList.Size = UDim2.new(1,-8,1,-8); dungList.Position = UDim2.new(0,4,0,4)
    dungList.BackgroundTransparency = 1; dungList.ScrollBarThickness = 3
    local dLayout = Instance.new("UIListLayout", dungList)
    dLayout.SortOrder = Enum.SortOrder.LayoutOrder; dLayout.Padding = UDim.new(0,4)

    local function refreshDungeons()
        for _, c in ipairs(dungList:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
        local map = workspace:FindFirstChild("Map")
        local wp = GO and GO:FindFirstChild("WorldProps")
        local sources = {map, wp}
        local seen, count = {}, 0
        for _, src in ipairs(sources) do
            if src then
                for _, obj in ipairs(src:GetChildren()) do
                    local nm = obj.Name:lower()
                    if nm:find("blood") or nm:find("dungeon") or nm:find("raid") or nm:find("arena") then
                        if not seen[obj.Name] then
                            seen[obj.Name] = true
                            count += 1
                            local row = Instance.new("Frame", dungList)
                            row.Size = UDim2.new(1,-4,0,32); row.BackgroundColor3 = Color3.fromRGB(26,26,32)
                            row.BorderSizePixel = 0
                            Instance.new("UICorner", row).CornerRadius = UDim.new(0,4)
                            local lbl = Instance.new("TextLabel", row)
                            lbl.Size = UDim2.new(0.7,0,1,0); lbl.Position = UDim2.new(0,8,0,0)
                            lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.Gotham
                            lbl.Text = obj.Name; lbl.TextColor3 = Color3.fromRGB(220,220,230)
                            lbl.TextSize = 12; lbl.TextXAlignment = Enum.TextXAlignment.Left
                            local tpBtn = Instance.new("TextButton", row)
                            tpBtn.Size = UDim2.new(0, 60, 0, 22); tpBtn.Position = UDim2.new(1, -66, 0.5, -11)
                            tpBtn.BackgroundColor3 = Color3.fromRGB(50,50,58); tpBtn.BorderSizePixel = 0
                            tpBtn.Font = Enum.Font.GothamSemibold; tpBtn.Text = "Go"
                            tpBtn.TextColor3 = Color3.fromRGB(240,240,240); tpBtn.TextSize = 11
                            Instance.new("UICorner", tpBtn).CornerRadius = UDim.new(0,4)
                            tpBtn.Activated:Connect(function()
                                local r = obj:FindFirstChild("HumanoidRootPart", true) or obj:FindFirstChildWhichIsA("BasePart", true)
                                if r then moveTo(r.Position + Vector3.new(0,3,0), S.Spd) end
                            end)
                        end
                    end
                end
            end
        end
        dungList.CanvasSize = UDim2.new(0, 0, 0, count * 36)
    end
    refreshDungeons()
    task.spawn(function()
        while gui.Parent do task.wait(4); pcall(refreshDungeons) end
    end)

    -- Event (Christmas + Santa)
    local pEv = pages[5]
    local evBtns = {
        {"TP: Christmas Quest NPC", function()
            local npc = dial and dial:FindFirstChild("ChristmasQuest")
            local r = npc and getRoot(npc)
            if r then moveTo(r.Position + Vector3.new(0,3,0), S.Spd) end
        end},
        {"TP: Christmas Area", function()
            local map = workspace:FindFirstChild("Map")
            local city = map and map:FindFirstChild("City")
            local area = city and city:FindFirstChild("ChristmasEventArea")
            if area then
                local r = area:FindFirstChildWhichIsA("BasePart", true)
                if r then moveTo(r.Position + Vector3.new(0,3,0), S.Spd) end
            end
        end},
        {"TP: Santa (Ghoul)", function()
            local nav = GO and GO:FindFirstChild("Navigation")
            local sp = nav and nav:FindFirstChild("Spawns")
            local g = sp and sp:FindFirstChild("Ghoul")
            local sr = g and g:FindFirstChild("SantaRespawn")
            if sr then moveTo(sr.Position + Vector3.new(0,3,0), S.Spd) end
        end},
        {"TP: Santa (CCG)", function()
            local nav = GO and GO:FindFirstChild("Navigation")
            local sp = nav and nav:FindFirstChild("Spawns")
            local c = sp and sp:FindFirstChild("CCG")
            local sr = c and c:FindFirstChild("SantaRespawn")
            if sr then moveTo(sr.Position + Vector3.new(0,3,0), S.Spd) end
        end},
    }
    for i, item in ipairs(evBtns) do
        makeBtn(pEv, item[1], 0.02, 4 + (i-1)*32, 0.48, 26, item[2])
    end

    -- Player
    local pPlayer = pages[6]
    local wsLbl = Instance.new("TextLabel", pPlayer)
    wsLbl.Size = UDim2.new(0.35,0,0,26); wsLbl.Position = UDim2.new(0,4,0,4)
    wsLbl.BackgroundTransparency = 1; wsLbl.Font = Enum.Font.Gotham
    wsLbl.Text = "WalkSpeed:"; wsLbl.TextColor3 = Color3.fromRGB(200,200,210); wsLbl.TextSize = 12
    wsLbl.TextXAlignment = Enum.TextXAlignment.Left
    local wsBox = makeInput(pPlayer, 16, 0.4, 4, 0.15, nil)
    makeBtn(pPlayer, "Apply", 0.58, 4, 0.18, 26, function()
        local n = tonumber(wsBox.Text)
        local _,h,_ = getChar()
        if h and n then h.WalkSpeed = math.clamp(n, 1, 500) end
    end)
    local jpLbl = Instance.new("TextLabel", pPlayer)
    jpLbl.Size = UDim2.new(0.35,0,0,26); jpLbl.Position = UDim2.new(0,4,0,38)
    jpLbl.BackgroundTransparency = 1; jpLbl.Font = Enum.Font.Gotham
    jpLbl.Text = "JumpPower:"; jpLbl.TextColor3 = Color3.fromRGB(200,200,210); jpLbl.TextSize = 12
    jpLbl.TextXAlignment = Enum.TextXAlignment.Left
    local jpBox = makeInput(pPlayer, 50, 0.4, 38, 0.15, nil)
    makeBtn(pPlayer, "Apply", 0.58, 38, 0.18, 26, function()
        local n = tonumber(jpBox.Text)
        local _,h,_ = getChar()
        if h and n then h.JumpPower = math.clamp(n, 1, 500) end
    end)
    makeBtn(pPlayer, "Refill HP", 0.02, 72, 0.3, 26, function()
        local _,h,_ = getChar()
        if h then h.Health = h.MaxHealth end
    end)
    makeToggle(pPlayer, "Noclip Permanent", 104, false, function(on) S.NoclipPerm = on end)
    makeToggle(pPlayer, "Noclip While Move", 138, true, function(on) S.NoclipMove = on end)

    -- Teleport
    local pTP = pages[7]
    local cities = {"Anteiku","CCG","BloodArena","Park","Sewer"}
    for i, name in ipairs(cities) do
        makeBtn(pTP, "Go: "..name, (i-1)%2 == 0 and 0.02 or 0.52, 4 + math.floor((i-1)/2)*32, 0.46, 26, function()
            local map = workspace:FindFirstChild("Map")
            local t = map and map:FindFirstChild(name)
            if t then
                local r = t:FindFirstChild("HumanoidRootPart", true) or t:FindFirstChildWhichIsA("BasePart", true)
                if r then moveTo(r.Position + Vector3.new(0,3,0), S.Spd) end
            end
        end)
    end

    -- Quest (ديناميكي)
    local pQuest = pages[8]
    local qSelectBtn = Instance.new("TextButton", pQuest)
    qSelectBtn.Size = UDim2.new(0.48, 0, 0, 28); qSelectBtn.Position = UDim2.new(0, 4, 0, 4)
    qSelectBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 36); qSelectBtn.BorderSizePixel = 0
    qSelectBtn.Font = Enum.Font.Gotham; qSelectBtn.Text = "Select Quest"
    qSelectBtn.TextColor3 = Color3.fromRGB(230,230,240); qSelectBtn.TextSize = 12
    Instance.new("UICorner", qSelectBtn).CornerRadius = UDim.new(0,4)

    local qList = Instance.new("ScrollingFrame", pQuest)
    qList.Size = UDim2.new(1, -8, 0, 140); qList.Position = UDim2.new(0, 4, 0, 36)
    qList.BackgroundColor3 = Color3.fromRGB(22,22,26); qList.BorderSizePixel = 0
    qList.ScrollBarThickness = 3; qList.Visible = false
    qList.CanvasSize = UDim2.new(0,0,0,0)
    Instance.new("UICorner", qList).CornerRadius = UDim.new(0,4)

    local qListBtns = {}
    local selectedQuestNPC = nil

    local function refreshQuestList()
        for _, b in ipairs(qListBtns) do b:Destroy() end
        qListBtns = {}
        if not dial then return end
        local count = 0
        for _, npc in ipairs(dial:GetChildren()) do
            if npc:IsA("Model") then
                count += 1
                local b = Instance.new("TextButton", qList)
                b.Size = UDim2.new(1, -6, 0, 24); b.BackgroundColor3 = Color3.fromRGB(30,30,36)
                b.BorderSizePixel = 0; b.Font = Enum.Font.Gotham
                b.Text = npc.Name; b.TextColor3 = Color3.fromRGB(220,220,230); b.TextSize = 12
                b.TextXAlignment = Enum.TextXAlignment.Left
                Instance.new("UICorner", b).CornerRadius = UDim.new(0,4)
                b.Activated:Connect(function()
                    selectedQuestNPC = npc
                    qSelectBtn.Text = npc.Name
                    qList.Visible = false
                end)
                table.insert(qListBtns, b)
            end
        end
        qList.CanvasSize = UDim2.new(0, 0, 0, count * 26)
    end
    qSelectBtn.Activated:Connect(function()
        qList.Visible = not qList.Visible
        if qList.Visible then refreshQuestList() end
    end)

    makeBtn(pQuest, "Go to Quest", 0.5, 4, 0.24, 28, function()
        if not selectedQuestNPC then notify("Quest", "Select a quest first") return end
        local r = getRoot(selectedQuestNPC)
        if r then moveTo(r.Position + Vector3.new(0,3,0), S.Spd) end
    end)
    makeBtn(pQuest, "Interact", 0.75, 4, 0.24, 28, function()
        if not selectedQuestNPC then return end
        local prompt = selectedQuestNPC:FindFirstChildOfClass("ProximityPrompt")
        if prompt and fireproximityprompt then fireproximityprompt(prompt) end
    end)

    local qInfo = Instance.new("TextLabel", pQuest)
    qInfo.Size = UDim2.new(1, -8, 0, 40); qInfo.Position = UDim2.new(0, 4, 0, 182)
    qInfo.BackgroundColor3 = Color3.fromRGB(26,26,32); qInfo.BorderSizePixel = 0
    qInfo.Font = Enum.Font.Gotham; qInfo.TextSize = 11
    qInfo.TextColor3 = Color3.fromRGB(200,200,210)
    qInfo.Text = "Current Quest: loading..."; qInfo.TextWrapped = true
    Instance.new("UICorner", qInfo).CornerRadius = UDim.new(0,4)
    task.spawn(function()
        while gui.Parent do
            task.wait(1)
            pcall(function()
                local q = getQuest()
                if q and q.questName then
                    qInfo.Text = "Quest: " .. tostring(q.questName) .. "\nProgress: " .. (tonumber(q.progress) or 0) .. "/" .. (tonumber(q.maxProgress) or 0) .. " | Target: " .. tostring(q.targetNPC or "?")
                else
                    qInfo.Text = "Current Quest: none"
                end
            end)
        end
    end)

    -- Settings
    local pSet = pages[9]
    makeBtn(pSet, "Hide GUI", 0.02, 4, 0.48, 28, function()
        gui.Enabled = false
        notify("Aimob", "GUI hidden. Re-execute script to show.")
    end)
    makeBtn(pSet, "Reset Settings", 0.02, 38, 0.48, 28, function()
        S.H = 6; S.Spd = 60; S.AttackInt = 0.35; S.SkillInt = 1.5; S.Pos = "Above"
        S.SkillOn = {Z=false, X=false, C=false, V=false}
        notify("Aimob", "Settings reset")
    end)

    -- Minimize
    local minimized = false
    minBtn.Activated:Connect(function()
        minimized = not minimized
        side.Visible = not minimized; content.Visible = not minimized
        main.Size = minimized and UDim2.new(0, 560, 0, 28) or UDim2.new(0, 560, 0, 340)
        minBtn.Text = minimized and "+" or "—"
    end)

    -- Drag
    local drag, ds, sp = false, nil, nil
    top.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            drag = true; ds = inp.Position; sp = main.Position
            inp.Changed:Connect(function()
                if inp.UserInputState == Enum.UserInputState.End then drag = false end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(inp)
        if not drag then return end
        if inp.UserInputType ~= Enum.UserInputType.MouseMovement and inp.UserInputType ~= Enum.UserInputType.Touch then return end
        if ds and sp then
            local d = inp.Position - ds
            main.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end)

    notify("Aimob", "GUI loaded. Everything OFF by default.", 5)
end)
