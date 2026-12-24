-- ============================================================
-- Simple Quest Farm (Old Style GUI) + New ZAP Attacks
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
-- LOADING (اختياري سريع)
-- ============================================================
local function createLoading()
    local old = pg:FindFirstChild("AimobLoading")
    if old then old:Destroy() end
    local gui = Instance.new("ScreenGui", pg)
    gui.Name = "AimobLoading"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 1000

    local bg = Instance.new("Frame", gui)
    bg.Size = UDim2.new(1,0,1,0)
    bg.BackgroundColor3 = Color3.fromRGB(12,12,16)
    bg.BorderSizePixel = 0

    local c = Instance.new("Frame", bg)
    c.Size = UDim2.new(0,280,0,100)
    c.Position = UDim2.new(0.5,-140,0.5,-50)
    c.BackgroundColor3 = Color3.fromRGB(22,22,30)
    c.BorderSizePixel = 0
    Instance.new("UICorner", c).CornerRadius = UDim.new(0,10)

    local t = Instance.new("TextLabel", c)
    t.Size = UDim2.new(1,0,0,30); t.Position = UDim2.new(0,0,0,12)
    t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBold
    t.Text = "Aimob"; t.TextColor3 = Color3.fromRGB(245,245,250); t.TextSize = 20

    local st = Instance.new("TextLabel", c)
    st.Size = UDim2.new(1,0,0,20); st.Position = UDim2.new(0,0,0,42)
    st.BackgroundTransparency = 1; st.Font = Enum.Font.Gotham
    st.Text = "Loading..."; st.TextColor3 = Color3.fromRGB(180,180,195); st.TextSize = 12

    local bb = Instance.new("Frame", c)
    bb.Size = UDim2.new(1,-40,0,8); bb.Position = UDim2.new(0,20,0,74)
    bb.BackgroundColor3 = Color3.fromRGB(40,40,50); bb.BorderSizePixel = 0
    Instance.new("UICorner", bb).CornerRadius = UDim.new(0,4)

    local b = Instance.new("Frame", bb)
    b.Size = UDim2.new(0,0,1,0); b.BackgroundColor3 = Color3.fromRGB(63,124,235)
    b.BorderSizePixel = 0
    Instance.new("UICorner", b).CornerRadius = UDim.new(0,4)

    TS:Create(b, TweenInfo.new(2.2), {Size = UDim2.new(1,0,1,0)}):Play()
    task.delay(2.4, function()
        TS:Create(bg, TweenInfo.new(0.4), {BackgroundTransparency = 1}):Play()
        task.wait(0.4)
        gui:Destroy()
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
local data = player:FindFirstChild("data")
local qd = data and data:FindFirstChild("questData")

local ABUF = buffer.fromstring("\000\006\000Attack\002\002\001\001")
local ATAG = "Att\208\176ck"

-- ============================================================
-- SETTINGS (نفس القديم + سرعة الهجوم والحركة)
-- ============================================================
local S = {
    Run = true,
    Pos = "Above",
    H = 6,
    Spd = 60,
    Int = 0.35,
    MaxD = 30,
    Cur = nil,
    CurR = nil,
    Last = 0,
    Drift = Vector3.zero,
    DT = 0,
    FT = 0,
    AutoRepeat = false,
    SkillOn = {Z=true, X=true, C=true, V=false},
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

local function attack(tr, pr)
    if not tr or not tr.Parent then return end
    if (tr.Position - pr.Position).Magnitude > S.MaxD then return end
    local now = os.clock()
    if now - S.Last < S.Int then return end
    S.Last = now
    local dv = tr.Position - pr.Position
    if dv.Magnitude < 0.1 then return end
    local args = {
        ABUF,
        {{castRay = {origin = pr.CFrame, direction = vector.create(dv.X, dv.Y, dv.Z)}}, ATAG}
    }
    pcall(function() zap:FireServer(unpack(args)) end)
end

-- ============================================================
-- FLOAT + MOVE
-- ============================================================
RunService.RenderStepped:Connect(function(dt)
    if not S.Run then return end
    local _, hum, root = getChar()
    if not hum or not root or not S.CurR or not S.CurR.Parent then return end
    S.FT = S.FT + dt
    S.DT = S.DT + dt
    if S.DT > 3 then
        S.DT = 0
        S.Drift = Vector3.new((math.random()-0.5)*0.6, 0, (math.random()-0.5)*0.6)
    end
    local v = (S.Pos == "Above") and S.H or -S.H
    local bob = math.sin(S.FT*0.7)*0.5
    local des = S.CurR.Position + Vector3.new(S.Drift.X, v+bob, S.Drift.Z)
    local cur = root.Position
    local diff = des - cur
    local d = diff.Magnitude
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
    S.Cur = nil
    S.CurR = nil
    local _, h, r = getChar()
    if h then h.AutoRotate = true end
    if r then
        r.AssemblyLinearVelocity = Vector3.zero
        r.AssemblyAngularVelocity = Vector3.zero
    end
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
                if t and (not t.Parent or not isAlive(t)) then
                    t = nil
                    S.CurR = nil
                end
                if not t then
                    t = findTarget(getQuest(), root)
                    if t then
                        S.Cur = t
                        S.CurR = getRoot(t)
                    else
                        stopFly()
                        return
                    end
                end
                if S.CurR and S.CurR.Parent and isAlive(t) then
                    attack(S.CurR, root)
                end
            end)
        end
        task.wait(0.1)
    end
end)

-- ============================================================
-- GUI (Old Style)
-- ============================================================
local function buildGUI()
    local old = pg:FindFirstChild("FarmingMenu")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui", pg)
    gui.Name = "FarmingMenu"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = 999

    local main = Instance.new("Frame", gui)
    main.Size = UDim2.new(0, 350, 0, 490)
    main.Position = UDim2.new(0, 25, 0.5, -200)
    main.BackgroundColor3 = Color3.fromRGB(18, 18, 23)
    main.BorderSizePixel = 0
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
    local stroke = Instance.new("UIStroke", main)
    stroke.Color = Color3.fromRGB(70, 70, 82); stroke.Thickness = 1

    local titleBar = Instance.new("Frame", main)
    titleBar.Size = UDim2.new(1, 0, 0, 44)
    titleBar.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
    titleBar.BorderSizePixel = 0
    Instance.new("UICorner", titleBar).CornerRadius = UDim.new(0, 10)

    local title = Instance.new("TextLabel", titleBar)
    title.BackgroundTransparency = 1
    title.Position = UDim2.new(0, 14, 0, 0)
    title.Size = UDim2.new(1, -55, 1, 0)
    title.Font = Enum.Font.GothamBold
    title.Text = "Simple Quest Farm"
    title.TextColor3 = Color3.fromRGB(245, 245, 250)
    title.TextSize = 17
    title.TextXAlignment = Enum.TextXAlignment.Left

    local minimize = Instance.new("TextButton", titleBar)
    minimize.Size = UDim2.new(0, 34, 0, 30)
    minimize.Position = UDim2.new(1, -40, 0, 7)
    minimize.BackgroundTransparency = 1
    minimize.Font = Enum.Font.GothamBold
    minimize.Text = "—"
    minimize.TextColor3 = Color3.fromRGB(230, 230, 235)
    minimize.TextSize = 20

    local content = Instance.new("Frame", main)
    content.BackgroundTransparency = 1
    content.Position = UDim2.new(0, 12, 0, 52)
    content.Size = UDim2.new(1, -24, 1, -60)

    local function makeButton(name, text, y, w)
        local b = Instance.new("TextButton", content)
        b.Name = name
        b.Size = UDim2.new(w or 1, 0, 0, 36)
        b.Position = UDim2.new(0, 0, 0, y)
        b.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
        b.BorderSizePixel = 0
        b.AutoButtonColor = true
        b.Font = Enum.Font.GothamSemibold
        b.Text = text
        b.TextColor3 = Color3.fromRGB(235, 235, 240)
        b.TextSize = 13
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
        return b
    end

    local toggleBtn = makeButton("Toggle", "Farming: ON", 0)
    toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 100, 62)
    toggleBtn.Activated:Connect(function()
        S.Run = not S.Run
        toggleBtn.Text = "Farming: " .. (S.Run and "ON" or "OFF")
        toggleBtn.BackgroundColor3 = S.Run and Color3.fromRGB(35,100,62) or Color3.fromRGB(36,36,44)
        if not S.Run then stopFly() end
    end)

    local autoBtn = makeButton("AutoRepeat", "Auto Repeat: OFF", 42)
    autoBtn.Activated:Connect(function()
        S.AutoRepeat = not S.AutoRepeat
        autoBtn.Text = "Auto Repeat: " .. (S.AutoRepeat and "ON" or "OFF")
        autoBtn.BackgroundColor3 = S.AutoRepeat and Color3.fromRGB(63,124,235) or Color3.fromRGB(36,36,44)
    end)

    local aboveBtn = makeButton("Above", "Position: ABOVE", 84)
    local downBtn = makeButton("Down", "Position: DOWN", 126)
    local function updPos()
        aboveBtn.BackgroundColor3 = S.Pos == "Above" and Color3.fromRGB(63,124,235) or Color3.fromRGB(36,36,44)
        downBtn.BackgroundColor3 = S.Pos == "Down" and Color3.fromRGB(63,124,235) or Color3.fromRGB(36,36,44)
    end
    aboveBtn.Activated:Connect(function() S.Pos = "Above"; updPos() end)
    downBtn.Activated:Connect(function() S.Pos = "Down"; updPos() end)
    updPos()

    local skillsBtn = makeButton("Skills", "Skills: ALL ON", 168)
    local skillToggles = Instance.new("Frame", content)
    skillToggles.BackgroundTransparency = 1
    skillToggles.Position = UDim2.new(0, 0, 0, 210)
    skillToggles.Size = UDim2.new(1, 0, 0, 32)
    local sKeys = {"Z","X","C","V"}
    local skillBtns = {}
    for i, k in ipairs(sKeys) do
        local b = Instance.new("TextButton", skillToggles)
        b.Size = UDim2.new(0.25, -4, 1, 0)
        b.Position = UDim2.new(0.25*(i-1), 4*(i-1), 0, 0)
        b.BackgroundColor3 = S.SkillOn[k] and Color3.fromRGB(63,124,235) or Color3.fromRGB(36,36,44)
        b.BorderSizePixel = 0
        b.Font = Enum.Font.GothamSemibold
        b.Text = k
        b.TextColor3 = Color3.fromRGB(235,235,240)
        b.TextSize = 14
        Instance.new("UICorner", b).CornerRadius = UDim.new(0,7)
        b.Activated:Connect(function()
            S.SkillOn[k] = not S.SkillOn[k]
            b.BackgroundColor3 = S.SkillOn[k] and Color3.fromRGB(63,124,235) or Color3.fromRGB(36,36,44)
        end)
        skillBtns[i] = b
    end

    local heightBox = Instance.new("TextBox", content)
    heightBox.Size = UDim2.new(1, 0, 0, 32)
    heightBox.Position = UDim2.new(0, 0, 0, 252)
    heightBox.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
    heightBox.BorderSizePixel = 0
    heightBox.ClearTextOnFocus = false
    heightBox.Font = Enum.Font.Gotham
    heightBox.TextSize = 13
    heightBox.TextColor3 = Color3.fromRGB(240, 240, 245)
    heightBox.Text = "Height: " .. S.H
    Instance.new("UICorner", heightBox).CornerRadius = UDim.new(0, 7)
    heightBox.FocusLost:Connect(function()
        local n = tonumber(tostring(heightBox.Text):match("[-%d%.]+"))
        if n then S.H = math.clamp(n, 3, 80) end
        heightBox.Text = "Height: " .. S.H
    end)

    local timerLabel = Instance.new("TextLabel", content)
    timerLabel.Size = UDim2.new(1, 0, 0, 24)
    timerLabel.Position = UDim2.new(0, 0, 0, 294)
    timerLabel.BackgroundTransparency = 1
    timerLabel.Font = Enum.Font.Gotham
    timerLabel.TextSize = 14
    timerLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
    timerLabel.TextXAlignment = Enum.TextXAlignment.Center
    timerLabel.Text = "Time: 00:00:00"

    local startT = os.clock()
    RunService.Heartbeat:Connect(function()
        local el = os.clock() - startT
        local h = math.floor(el/3600)
        local m = math.floor((el%3600)/60)
        local s2 = math.floor(el%60)
        timerLabel.Text = string.format("Time: %02d:%02d:%02d", h, m, s2)
    end)

    local npcDropdown = Instance.new("TextButton", content)
    npcDropdown.Size = UDim2.new(0.7, 0, 0, 32)
    npcDropdown.Position = UDim2.new(0, 0, 0, 328)
    npcDropdown.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
    npcDropdown.BorderSizePixel = 0
    npcDropdown.Font = Enum.Font.GothamSemibold
    npcDropdown.Text = "Select NPC"
    npcDropdown.TextColor3 = Color3.fromRGB(235, 235, 240)
    npcDropdown.TextSize = 13
    Instance.new("UICorner", npcDropdown).CornerRadius = UDim.new(0, 7)

    local npcTP = Instance.new("TextButton", content)
    npcTP.Size = UDim2.new(0.28, 0, 0, 32)
    npcTP.Position = UDim2.new(0.72, 0, 0, 328)
    npcTP.BackgroundColor3 = Color3.fromRGB(0, 160, 80)
    npcTP.BorderSizePixel = 0
    npcTP.Font = Enum.Font.GothamSemibold
    npcTP.Text = "TP to NPC"
    npcTP.TextColor3 = Color3.fromRGB(235, 235, 240)
    npcTP.TextSize = 13
    Instance.new("UICorner", npcTP).CornerRadius = UDim.new(0, 7)

    local npcList = Instance.new("ScrollingFrame", content)
    npcList.Size = UDim2.new(1, 0, 0, 100)
    npcList.Position = UDim2.new(0, 0, 0, 366)
    npcList.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
    npcList.BorderSizePixel = 0
    npcList.ScrollBarThickness = 4
    npcList.CanvasSize = UDim2.new(0, 0, 0, 0)
    npcList.Visible = false
    Instance.new("UICorner", npcList).CornerRadius = UDim.new(0, 7)
    local ll = Instance.new("UIListLayout", npcList)
    ll.SortOrder = Enum.SortOrder.LayoutOrder
    ll.Padding = UDim.new(0, 2)

    local selected = nil
    local buttons = {}
    local function refreshNPCList()
        for _, b in ipairs(buttons) do b:Destroy() end
        buttons = {}
        local list = getNPCs()
        npcList.CanvasSize = UDim2.new(0, 0, 0, #list * 34)
        for i, n in ipairs(list) do
            local b = Instance.new("TextButton", npcList)
            b.Size = UDim2.new(1, -10, 0, 30)
            b.Position = UDim2.new(0, 5, 0, 0)
            b.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
            b.BorderSizePixel = 0
            b.Font = Enum.Font.Gotham
            b.Text = n.Name
            b.TextColor3 = Color3.fromRGB(240, 240, 245)
            b.TextSize = 13
            Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
            b.Activated:Connect(function()
                selected = n
                npcDropdown.Text = n.Name
                npcList.Visible = false
            end)
            table.insert(buttons, b)
        end
    end

    npcDropdown.Activated:Connect(function()
        npcList.Visible = not npcList.Visible
        if npcList.Visible then refreshNPCList() end
    end)

    npcTP.Activated:Connect(function()
        if not selected then return end
        local r = getRoot(selected)
        local _, _, pr = getChar()
        if r and pr then
            pr.CFrame = CFrame.new(r.Position + Vector3.new(0, 3, 0))
        end
    end)

    -- أزرار صغيرة إضافية في الأسفل (Bosses/Quests)
    local extra = Instance.new("Frame", content)
    extra.Size = UDim2.new(1, 0, 0, 30)
    extra.Position = UDim2.new(0, 0, 0, 470)
    extra.BackgroundTransparency = 1

    local evB = Instance.new("TextButton", extra)
    evB.Size = UDim2.new(0.48, 0, 1, 0)
    evB.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
    evB.BorderSizePixel = 0
    evB.Font = Enum.Font.GothamSemibold
    evB.Text = "Event Quest"
    evB.TextColor3 = Color3.fromRGB(235, 235, 240)
    evB.TextSize = 12
    Instance.new("UICorner", evB).CornerRadius = UDim.new(0, 6)
    evB.Activated:Connect(function() notify("Aimob", "Event quests: DialogueNPCs") end)

    local lvB = Instance.new("TextButton", extra)
    lvB.Size = UDim2.new(0.48, 0, 1, 0)
    lvB.Position = UDim2.new(0.52, 0, 0, 0)
    lvB.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
    lvB.BorderSizePixel = 0
    lvB.Font = Enum.Font.GothamSemibold
    lvB.Text = "Level Quest"
    lvB.TextColor3 = Color3.fromRGB(235, 235, 240)
    lvB.TextSize = 12
    Instance.new("UICorner", lvB).CornerRadius = UDim.new(0, 6)
    lvB.Activated:Connect(function() notify("Aimob", "Level quests: LowQuest / MediumQuest / StrongQuest") end)

    -- تصغير
    local mn = false
    minimize.Activated:Connect(function()
        mn = not mn
        content.Visible = not mn
        main.Size = mn and UDim2.new(0, 350, 0, 44) or UDim2.new(0, 350, 0, 490)
        minimize.Text = mn and "+" or "—"
    end)

    -- سحب
    local drag, ds, sp = false, nil, nil
    titleBar.InputBegan:Connect(function(inp)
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

    -- اختصارات
    UIS.InputBegan:Connect(function(inp, proc)
        if proc then return end
        if inp.KeyCode == Enum.KeyCode.K then
            main.Visible = not main.Visible
        elseif inp.KeyCode == Enum.KeyCode.Up then
            S.H = math.clamp(S.H + 1, 3, 80); heightBox.Text = "Height: "..S.H
        elseif inp.KeyCode == Enum.KeyCode.Down then
            S.H = math.clamp(S.H - 1, 3, 80); heightBox.Text = "Height: "..S.H
        elseif inp.KeyCode == Enum.KeyCode.PageUp then
            S.H = math.clamp(S.H + 5, 3, 80); heightBox.Text = "Height: "..S.H
        elseif inp.KeyCode == Enum.KeyCode.PageDown then
            S.H = math.clamp(S.H - 5, 3, 80); heightBox.Text = "Height: "..S.H
        end
    end)
end

task.delay(2.5, buildGUI)
