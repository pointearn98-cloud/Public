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

-- 1) Loading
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
    t.Size = UDim2.new(1,0,0,30)
    t.Position = UDim2.new(0,0,0,12)
    t.BackgroundTransparency = 1
    t.Font = Enum.Font.GothamBold
    t.Text = "Aimob"
    t.TextColor3 = Color3.fromRGB(245,245,250)
    t.TextSize = 20
    local st = Instance.new("TextLabel", c)
    st.Size = UDim2.new(1,0,0,20)
    st.Position = UDim2.new(0,0,0,42)
    st.BackgroundTransparency = 1
    st.Font = Enum.Font.Gotham
    st.Text = "Loading..."
    st.TextColor3 = Color3.fromRGB(180,180,195)
    st.TextSize = 12
    local bb = Instance.new("Frame", c)
    bb.Size = UDim2.new(1,-40,0,8)
    bb.Position = UDim2.new(0,20,0,74)
    bb.BackgroundColor3 = Color3.fromRGB(40,40,50)
    bb.BorderSizePixel = 0
    Instance.new("UICorner", bb).CornerRadius = UDim.new(0,4)
    local b = Instance.new("Frame", bb)
    b.Size = UDim2.new(0,0,1,0)
    b.BackgroundColor3 = Color3.fromRGB(63,124,235)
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

-- 2) Paths
local zap = RS:WaitForChild("ProjectGhoulNetwork"):WaitForChild("ZAP_RELIABLE")
local GO = workspace:FindFirstChild("GameObjects")
local alive = GO and GO:FindFirstChild("NPCs") and GO.NPCs:FindFirstChild("Alive")
local dial = GO and GO:FindFirstChild("Interactions") and GO.Interactions:FindFirstChild("DialogueNPCs")
local data = player:FindFirstChild("data")
local qd = data and data:FindFirstChild("questData")

local ABUF = buffer.fromstring("\000\006\000Attack\002\002\001\001")
local ATAG = "Att\208\176ck"

local S = {
    Run = true, Pos = "Above", H = 6, Spd = 60, Int = 0.35,
    MaxD = 30, Cur = nil, CurR = nil, Last = 0,
    Drift = Vector3.zero, DT = 0, FT = 0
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

-- 3) Wide GUI
task.delay(2.5, function()
    local old = pg:FindFirstChild("Aimob")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui", pg)
    gui.Name = "Aimob"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 999

    local main = Instance.new("Frame", gui)
    main.Size = UDim2.new(0, 520, 0, 320)
    main.Position = UDim2.new(0.5, -260, 0.5, -160)
    main.BackgroundColor3 = Color3.fromRGB(18, 18, 23)
    main.BorderSizePixel = 0
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
    local st = Instance.new("UIStroke", main)
    st.Color = Color3.fromRGB(80, 80, 95)

    local tb = Instance.new("Frame", main)
    tb.Size = UDim2.new(1, 0, 0, 32)
    tb.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
    tb.BorderSizePixel = 0
    Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 10)

    local title = Instance.new("TextLabel", tb)
    title.BackgroundTransparency = 1
    title.Position = UDim2.new(0, 12, 0, 0)
    title.Size = UDim2.new(1, -50, 1, 0)
    title.Font = Enum.Font.GothamBold
    title.Text = "Aimob"
    title.TextColor3 = Color3.fromRGB(245, 245, 250)
    title.TextSize = 15
    title.TextXAlignment = Enum.TextXAlignment.Left

    local min = Instance.new("TextButton", tb)
    min.Size = UDim2.new(0, 28, 0, 24)
    min.Position = UDim2.new(1, -32, 0, 4)
    min.BackgroundTransparency = 1
    min.Font = Enum.Font.GothamBold
    min.Text = "—"
    min.TextColor3 = Color3.fromRGB(230, 230, 235)
    min.TextSize = 18

    local tabsBar = Instance.new("Frame", main)
    tabsBar.Size = UDim2.new(1, 0, 0, 28)
    tabsBar.Position = UDim2.new(0, 0, 0, 32)
    tabsBar.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
    tabsBar.BorderSizePixel = 0

    local tabs = {"Farming", "Bosses", "Player", "Map", "Quest"}
    local tabBtns, pages = {}, {}

    local pf = Instance.new("Frame", main)
    pf.Size = UDim2.new(1, -16, 1, -96)
    pf.Position = UDim2.new(0, 8, 0, 68)
    pf.BackgroundTransparency = 1

    for i, name in ipairs(tabs) do
        local b = Instance.new("TextButton", tabsBar)
        b.Size = UDim2.new(0.2, 0, 1, 0)
        b.Position = UDim2.new(0.2*(i-1), 0, 0, 0)
        b.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
        b.BorderSizePixel = 0
        b.Font = Enum.Font.GothamSemibold
        b.Text = name
        b.TextColor3 = Color3.fromRGB(200, 200, 210)
        b.TextSize = 11
        tabBtns[i] = b
    end

    local function mkPage(i)
        local p = Instance.new("Frame", pf)
        p.Size = UDim2.new(1, 0, 1, 0)
        p.BackgroundTransparency = 1
        p.Visible = (i == 1)
        pages[i] = p
        return p
    end

    local function mkBtn(par, txt, x, y, w, h)
        local b = Instance.new("TextButton", par)
        b.Size = UDim2.new(w or 0.48, 0, 0, h or 28)
        b.Position = UDim2.new(x or 0, 0, y or 0, 0)
        b.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
        b.BorderSizePixel = 0
        b.Font = Enum.Font.GothamSemibold
        b.Text = txt
        b.TextColor3 = Color3.fromRGB(235, 235, 240)
        b.TextSize = 12
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        return b
    end

    local function mkBox(par, txt, x, y, w)
        local b = Instance.new("TextBox", par)
        b.Size = UDim2.new(w or 0.3, 0, 0, 26)
        b.Position = UDim2.new(x or 0, 0, y or 0, 0)
        b.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
        b.BorderSizePixel = 0
        b.Font = Enum.Font.Gotham
        b.Text = tostring(txt)
        b.TextColor3 = Color3.fromRGB(240, 240, 245)
        b.TextSize = 12
        b.ClearTextOnFocus = false
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        return b
    end

    -- Farming
    local p1 = mkPage(1)
    local tBtn = mkBtn(p1, "Auto Attack: ON", 0, 0, 0.48, 30)
    tBtn.BackgroundColor3 = Color3.fromRGB(35, 100, 62)
    tBtn.Activated:Connect(function()
        S.Run = not S.Run
        tBtn.Text = "Auto Attack: " .. (S.Run and "ON" or "OFF")
        tBtn.BackgroundColor3 = S.Run and Color3.fromRGB(35, 100, 62) or Color3.fromRGB(36, 36, 44)
        if not S.Run then stopFly() end
    end)
    local pBtn = mkBtn(p1, "Pos: Above", 0.52, 0, 0.48, 30)
    pBtn.Activated:Connect(function()
        S.Pos = (S.Pos == "Above") and "Down" or "Above"
        pBtn.Text = "Pos: " .. S.Pos
    end)

    local hl = Instance.new("TextLabel", p1)
    hl.Size = UDim2.new(0.3, 0, 0, 26); hl.Position = UDim2.new(0, 0, 0, 40)
    hl.BackgroundTransparency = 1; hl.Font = Enum.Font.Gotham
    hl.Text = "Height: " .. S.H; hl.TextColor3 = Color3.fromRGB(220, 220, 230)
    hl.TextSize = 12; hl.TextXAlignment = Enum.TextXAlignment.Left
    local hb = mkBox(p1, S.H, 0.35, 40, 0.2)
    hb.FocusLost:Connect(function()
        local n = tonumber(hb.Text); if n then S.H = math.clamp(n, 3, 50) end
        hb.Text = tostring(S.H); hl.Text = "Height: " .. S.H
    end)

    local sl = Instance.new("TextLabel", p1)
    sl.Size = UDim2.new(0.3, 0, 0, 26); sl.Position = UDim2.new(0.55, 0, 0, 40)
    sl.BackgroundTransparency = 1; sl.Font = Enum.Font.Gotham
    sl.Text = "MoveSpeed: " .. S.Spd; sl.TextColor3 = Color3.fromRGB(220, 220, 230)
    sl.TextSize = 12; sl.TextXAlignment = Enum.TextXAlignment.Left
    local sb = mkBox(p1, S.Spd, 0.85, 40, 0.15)
    sb.FocusLost:Connect(function()
        local n = tonumber(sb.Text); if n then S.Spd = math.clamp(n, 10, 300) end
        sb.Text = tostring(S.Spd); sl.Text = "MoveSpeed: " .. S.Spd
    end)

    local rl = Instance.new("TextLabel", p1)
    rl.Size = UDim2.new(0.3, 0, 0, 26); rl.Position = UDim2.new(0, 0, 0, 78)
    rl.BackgroundTransparency = 1; rl.Font = Enum.Font.Gotham
    rl.Text = "AttackInterval: " .. S.Int; rl.TextColor3 = Color3.fromRGB(220, 220, 230)
    rl.TextSize = 12; rl.TextXAlignment = Enum.TextXAlignment.Left
    local rb = mkBox(p1, S.Int, 0.35, 78, 0.2)
    rb.FocusLost:Connect(function()
        local n = tonumber(rb.Text); if n then S.Int = math.clamp(n, 0.1, 2) end
        rb.Text = tostring(S.Int); rl.Text = "AttackInterval: " .. S.Int
    end)

    -- Bosses
    local p2 = mkPage(2)
    local bl = Instance.new("ScrollingFrame", p2)
    bl.Size = UDim2.new(1, 0, 1, 0)
    bl.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
    bl.BorderSizePixel = 0; bl.ScrollBarThickness = 4
    bl.CanvasSize = UDim2.new(0, 0, 0, 0)
    Instance.new("UICorner", bl).CornerRadius = UDim.new(0, 6)
    local ll = Instance.new("UIListLayout", bl)
    ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Padding = UDim.new(0, 2)

    local bBtns = {}
    local function refreshB()
        for _, b in ipairs(bBtns) do b:Destroy() end
        bBtns = {}
        local src = {}
        if dial then
            for _, n in ipairs(dial:GetChildren()) do
                if n:IsA("Model") then table.insert(src, n) end
            end
        end
        for _, n in ipairs(getNPCs()) do
            local h = n:FindFirstChildOfClass("Humanoid")
            if h and h.Health > 0 then table.insert(src, n) end
        end
        local seen, count = {}, 0
        for _, n in ipairs(src) do
            if not seen[n.Name] then
                seen[n.Name] = true; count = count + 1
                local b = Instance.new("TextButton", bl)
                b.Size = UDim2.new(1, -8, 0, 26)
                b.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
                b.BorderSizePixel = 0; b.Font = Enum.Font.Gotham
                b.Text = n.Name; b.TextColor3 = Color3.fromRGB(235, 235, 240)
                b.TextSize = 11
                Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
                b.Activated:Connect(function()
                    S.Cur = n; S.CurR = getRoot(n)
                    notify("Aimob", "Target: " .. n.Name)
                end)
                table.insert(bBtns, b)
            end
        end
        bl.CanvasSize = UDim2.new(0, 0, 0, count * 28)
    end
    refreshB()
    task.spawn(function()
        while gui.Parent do task.wait(2); pcall(refreshB) end
    end)

    -- Player
    local p3 = mkPage(3)
    local wsB = mkBtn(p3, "Set WalkSpeed", 0, 0, 0.48, 28)
    local wsX = mkBox(p3, 16, 0.52, 0, 0.2)
    wsB.Activated:Connect(function()
        local n = tonumber(wsX.Text)
        local c = player.Character; local h = c and c:FindFirstChildOfClass("Humanoid")
        if h and n then h.WalkSpeed = math.clamp(n, 1, 500) end
    end)
    local jpB = mkBtn(p3, "Set JumpPower", 0, 40, 0.48, 28)
    local jpX = mkBox(p3, 50, 0.52, 40, 0.2)
    jpB.Activated:Connect(function()
        local n = tonumber(jpX.Text)
        local c = player.Character; local h = c and c:FindFirstChildOfClass("Humanoid")
        if h and n then h.JumpPower = math.clamp(n, 1, 500) end
    end)
    local heB = mkBtn(p3, "Refill HP", 0, 80, 0.48, 28)
    heB.Activated:Connect(function()
        local c = player.Character; local h = c and c:FindFirstChildOfClass("Humanoid")
        if h then h.Health = h.MaxHealth end
    end)
    local ncB = mkBtn(p3, "Noclip: OFF", 0.52, 80, 0.48, 28)
    local nc = false
    ncB.Activated:Connect(function()
        nc = not nc; ncB.Text = "Noclip: " .. (nc and "ON" or "OFF")
        ncB.BackgroundColor3 = nc and Color3.fromRGB(63,124,235) or Color3.fromRGB(36,36,44)
    end)
    RunService.Stepped:Connect(function()
        if not nc then return end
        local c = player.Character; if not c then return end
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end)

    -- Map
    local p4 = mkPage(4)
    local mi = Instance.new("TextLabel", p4)
    mi.Size = UDim2.new(1,0,0,36); mi.Position = UDim2.new(0,0,0,0)
    mi.BackgroundColor3 = Color3.fromRGB(28,28,35); mi.BorderSizePixel = 0
    mi.Font = Enum.Font.Gotham; mi.Text = "Map: Workspace.Map"
    mi.TextColor3 = Color3.fromRGB(220,220,230); mi.TextSize = 12
    Instance.new("UICorner", mi).CornerRadius = UDim.new(0,6)
    local cities = {"Anteiku","CCG","BloodArena","Sewer","Park"}
    for i, name in ipairs(cities) do
        local b = mkBtn(p4, "TP: "..name, (i-1)%2==0 and 0 or 0.52, 46 + math.floor((i-1)/2)*34, 0.48, 28)
        b.Activated:Connect(function()
            local m = workspace:FindFirstChild("Map")
            local t = m and m:FindFirstChild(name)
            if t then
                local r = t:FindFirstChild("HumanoidRootPart", true) or t:FindFirstChildWhichIsA("BasePart", true)
                local c = player.Character; local h = c and c:FindFirstChild("HumanoidRootPart")
                if h and r then h.CFrame = CFrame.new(r.Position + Vector3.new(0,3,0)) end
            end
        end)
    end

    -- Quest
    local p5 = mkPage(5)
    local ql = Instance.new("TextLabel", p5)
    ql.Size = UDim2.new(1,0,0,60); ql.BackgroundColor3 = Color3.fromRGB(28,28,35)
    ql.BorderSizePixel = 0; ql.Font = Enum.Font.Gotham
    ql.TextSize = 11; ql.TextColor3 = Color3.fromRGB(200,200,210)
    ql.Text = "Quest: loading..."; ql.TextWrapped = true
    Instance.new("UICorner", ql).CornerRadius = UDim.new(0,6)
    local evB = mkBtn(p5, "Event Quests", 0, 70, 0.48, 28)
    evB.Activated:Connect(function() notify("Aimob", "Event quests: DialogueNPCs") end)
    local lvB = mkBtn(p5, "Level Quests", 0.52, 70, 0.48, 28)
    lvB.Activated:Connect(function() notify("Aimob", "LowQuest / MediumQuest / StrongQuest") end)
    task.spawn(function()
        while gui.Parent do
            task.wait(1)
            pcall(function()
                local q = getQuest()
                if q and q.questName then
                    ql.Text = "Quest: "..tostring(q.questName).."\nProgress: "..(tonumber(q.progress) or 0).."/"..(tonumber(q.maxProgress) or 0).." | Target: "..tostring(q.targetNPC or "?")
                else
                    ql.Text = "Quest: none (accept a quest)"
                end
            end)
        end
    end)

    -- Tabs switch
    for i, b in ipairs(tabBtns) do
        b.Activated:Connect(function()
            for j, p in ipairs(pages) do p.Visible = (j == i) end
            for j, tb2 in ipairs(tabBtns) do
                tb2.BackgroundColor3 = (j == i) and Color3.fromRGB(63,124,235) or Color3.fromRGB(28,28,35)
                tb2.TextColor3 = (j == i) and Color3.fromRGB(255,255,255) or Color3.fromRGB(200,200,210)
            end
        end)
    end
    tabBtns[1].BackgroundColor3 = Color3.fromRGB(63,124,235)
    tabBtns[1].TextColor3 = Color3.fromRGB(255,255,255)

    -- Minimize
    local mn = false
    min.Activated:Connect(function()
        mn = not mn
        pf.Visible = not mn; tabsBar.Visible = not mn
        main.Size = mn and UDim2.new(0,520,0,32) or UDim2.new(0,520,0,320)
        min.Text = mn and "+" or "—"
    end)

    -- Drag
    local drag, ds, sp = false, nil, nil
    tb.InputBegan:Connect(function(inp)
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
end)
