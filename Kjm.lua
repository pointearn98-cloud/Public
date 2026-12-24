-- ============================================================
-- Aimob - Wide GUI (SpeedHubX Style) + Loading
-- Tabs: Farming | Bosses | Player | Map | Quest
-- Delta Compatible
-- ============================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
if not player then return end
local playerGui = player:WaitForChild("PlayerGui")

-- ============================================================
-- LOADING SCREEN
-- ============================================================
local function createLoading()
    local old = playerGui:FindFirstChild("AimobLoading")
    if old then old:Destroy() end
    local gui = Instance.new("ScreenGui")
    gui.Name = "AimobLoading"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.Parent = playerGui

    local bg = Instance.new("Frame")
    bg.Size = UDim2.new(1, 0, 1, 0)
    bg.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
    bg.BorderSizePixel = 0
    bg.Parent = gui

    local center = Instance.new("Frame")
    center.Size = UDim2.new(0, 300, 0, 110)
    center.Position = UDim2.new(0.5, -150, 0.5, -55)
    center.BackgroundColor3 = Color3.fromRGB(22, 22, 30)
    center.BorderSizePixel = 0
    center.Parent = bg
    Instance.new("UICorner", center).CornerRadius = UDim.new(0, 10)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 30)
    title.Position = UDim2.new(0, 0, 0, 10)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.GothamBold
    title.Text = "Aimob"
    title.TextColor3 = Color3.fromRGB(245, 245, 250)
    title.TextSize = 20
    title.Parent = center

    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, 0, 0, 20)
    status.Position = UDim2.new(0, 0, 0, 42)
    status.BackgroundTransparency = 1
    status.Font = Enum.Font.Gotham
    status.Text = "Loading..."
    status.TextColor3 = Color3.fromRGB(180, 180, 195)
    status.TextSize = 12
    status.Parent = center

    local barBg = Instance.new("Frame")
    barBg.Size = UDim2.new(1, -40, 0, 8)
    barBg.Position = UDim2.new(0, 20, 0, 74)
    barBg.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
    barBg.BorderSizePixel = 0
    barBg.Parent = center
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 4)

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(0, 0, 1, 0)
    bar.BackgroundColor3 = Color3.fromRGB(63, 124, 235)
    bar.BorderSizePixel = 0
    bar.Parent = barBg
    Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 4)

    TweenService:Create(bar, TweenInfo.new(2.2, Enum.EasingStyle.Quad), {Size = UDim2.new(1, 0, 1, 0)}):Play()

    task.delay(2.4, function()
        TweenService:Create(bg, TweenInfo.new(0.4), {BackgroundTransparency = 1}):Play()
        task.wait(0.4)
        gui:Destroy()
    end)
    return gui
end
createLoading()

-- ============================================================
-- PATHS
-- ============================================================
local zap = ReplicatedStorage:WaitForChild("ProjectGhoulNetwork"):WaitForChild("ZAP_RELIABLE")
local GameObjects = workspace:FindFirstChild("GameObjects")
local NPCsFolder = GameObjects and GameObjects:FindFirstChild("NPCs")
local aliveFolder = NPCsFolder and NPCsFolder:FindFirstChild("Alive")
local Interactions = GameObjects and GameObjects:FindFirstChild("Interactions")
local dialoguesFolder = Interactions and Interactions:FindFirstChild("DialogueNPCs")
local data = player:FindFirstChild("data")
local questData = data and data:FindFirstChild("questData")

local ATTACK_BUF = buffer.fromstring("\000\006\000Attack\002\002\001\001")
local ATTACK_TAG = "Att\208\176ck"

-- ============================================================
-- SETTINGS
-- ============================================================
local Settings = {
    Running = true,
    Position = "Above",
    Height = 6,
    MoveSpeed = 60,
    AttackInterval = 0.35,
    MaxEngageDist = 30,
    CurrentTarget = nil,
    CurrentRoot = nil,
    LastAttack = 0,
    DriftOffset = Vector3.zero,
    DriftTimer = 0,
    FloatTime = 0,
    WalkSpeed = 16,
    JumpPower = 50,
}

local function notify(t, txt, d)
    pcall(function()
        StarterGui:SetCore("SendNotification", {Title = t, Text = txt, Duration = d or 4})
    end)
end

-- ============================================================
-- HELPERS
-- ============================================================
local function getCharacter()
    local c = player.Character
    if not c then return nil, nil, nil end
    local h = c:FindFirstChildOfClass("Humanoid")
    local r = c:FindFirstChild("HumanoidRootPart")
    if not h or not r or not r:IsA("BasePart") or h.Health <= 0 then return nil, nil, nil end
    return c, h, r
end

local function getModelRoot(inst)
    if not inst or not inst:IsA("Model") then return nil end
    local r = inst.PrimaryPart or inst:FindFirstChild("HumanoidRootPart")
    if r and r:IsA("BasePart") then return r end
    local t = inst:FindFirstChild("UpperTorso") or inst:FindFirstChild("Torso")
    if t and t:IsA("BasePart") then return t end
    return nil
end

local function isAliveNPC(inst)
    if not inst or not inst:IsA("Model") then return false end
    local h = inst:FindFirstChildOfClass("Humanoid")
    if not h or h.Health <= 0 then return false end
    return getModelRoot(inst) ~= nil
end

local function getLiveNPCs()
    local out = {}
    if aliveFolder then
        for _, obj in ipairs(aliveFolder:GetChildren()) do
            if isAliveNPC(obj) and not Players:GetPlayerFromCharacter(obj) then
                table.insert(out, obj)
            end
        end
    end
    return out
end

local function getQuest()
    if not questData then return nil end
    local raw = questData.Value
    if not raw or raw == "" or raw == "{}" then return nil end
    local ok, res = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok or type(res) ~= "table" or next(res) == nil then return nil end
    return res
end

local function normalizeName(n)
    return tostring(n or ""):lower():gsub("[^%w]", "")
end

local function findBestTarget(quest, playerRoot)
    local npcs = getLiveNPCs()
    if #npcs == 0 then return nil end
    local wanted = quest and normalizeName(quest.targetNPC or quest.questName or "") or ""
    local named = {}
    if wanted ~= "" then
        for _, npc in ipairs(npcs) do
            local base = normalizeName(npc.Name):gsub("%d+$", "")
            if base == wanted then table.insert(named, npc) end
        end
    end
    local cand = (#named > 0) and named or npcs
    local best, bestD = nil, math.huge
    for _, npc in ipairs(cand) do
        local r = getModelRoot(npc)
        if r then
            local d = (r.Position - playerRoot.Position).Magnitude
            if d < bestD then bestD, best = d, npc end
        end
    end
    return best
end

-- ============================================================
-- ATTACK
-- ============================================================
local function attackTarget(targetRoot, playerRoot)
    if not targetRoot or not targetRoot.Parent then return end
    local dist = (targetRoot.Position - playerRoot.Position).Magnitude
    if dist > Settings.MaxEngageDist then return end
    local now = os.clock()
    if now - Settings.LastAttack < Settings.AttackInterval then return end
    Settings.LastAttack = now
    local dirVec = targetRoot.Position - playerRoot.Position
    if dirVec.Magnitude < 0.1 then return end
    local args = {
        ATTACK_BUF,
        {
            {
                castRay = {
                    origin = playerRoot.CFrame,
                    direction = vector.create(dirVec.X, dirVec.Y, dirVec.Z)
                }
            },
            ATTACK_TAG
        }
    }
    pcall(function() zap:FireServer(unpack(args)) end)
end

-- ============================================================
-- FLOAT + MOVE
-- ============================================================
RunService.RenderStepped:Connect(function(dt)
    if not Settings.Running then return end
    local _, humanoid, root = getCharacter()
    if not humanoid or not root then return end
    local targetRoot = Settings.CurrentRoot
    if not targetRoot or not targetRoot.Parent then return end

    Settings.FloatTime += dt
    Settings.DriftTimer += dt
    if Settings.DriftTimer > 3 then
        Settings.DriftTimer = 0
        Settings.DriftOffset = Vector3.new((math.random()-0.5)*0.6, 0, (math.random()-0.5)*0.6)
    end

    local v = (Settings.Position == "Above") and Settings.Height or -Settings.Height
    local bob = math.sin(Settings.FloatTime*0.7)*0.5
    local desired = targetRoot.Position + Vector3.new(Settings.DriftOffset.X, v+bob, Settings.DriftOffset.Z)
    local cur = root.Position
    local diff = desired - cur
    local dist = diff.Magnitude
    if dist > 0.05 then
        local step = math.min(dist, Settings.MoveSpeed * dt)
        root.CFrame = CFrame.lookAt(cur + diff.Unit * step, targetRoot.Position)
    else
        root.CFrame = CFrame.lookAt(desired, targetRoot.Position)
    end
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    humanoid.AutoRotate = false
end)

local function stopFly()
    Settings.CurrentTarget = nil
    Settings.CurrentRoot = nil
    local _, h, r = getCharacter()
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
        if Settings.Running then
            pcall(function()
                local char, hum, root = getCharacter()
                if not char then stopFly() return end
                local target = Settings.CurrentTarget
                if target then
                    if not target.Parent or not isAliveNPC(target) then
                        target = nil
                        Settings.CurrentRoot = nil
                    else
                        Settings.CurrentRoot = getModelRoot(target)
                    end
                end
                if not target then
                    local quest = getQuest()
                    target = findBestTarget(quest, root)
                    if target then
                        Settings.CurrentTarget = target
                        Settings.CurrentRoot = getModelRoot(target)
                    else
                        stopFly()
                        return
                    end
                end
                local tr = Settings.CurrentRoot
                if tr and tr.Parent and isAliveNPC(target) then
                    attackTarget(tr, root)
                end
            end)
        end
        task.wait(0.1)
    end
end)

-- ============================================================
-- BUILD GUI (Wide + Tabs)
-- ============================================================
task.delay(2.5, function()
    local old = playerGui:FindFirstChild("Aimob")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "Aimob"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 999
    gui.Parent = playerGui

    -- الإطار العريض
    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 520, 0, 320)
    main.Position = UDim2.new(0.5, -260, 0.5, -160)
    main.BackgroundColor3 = Color3.fromRGB(18, 18, 23)
    main.BorderSizePixel = 0
    main.Parent = gui
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(80, 80, 95); stroke.Thickness = 1; stroke.Parent = main

    -- شريط العنوان
    local titleBar = Instance.new("Frame")
    titleBar.Size = UDim2.new(1, 0, 0, 32)
    titleBar.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
    titleBar.BorderSizePixel = 0
    titleBar.Parent = main
    Instance.new("UICorner", titleBar).CornerRadius = UDim.new(0, 10)

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Position = UDim2.new(0, 12, 0, 0)
    title.Size = UDim2.new(1, -50, 1, 0)
    title.Font = Enum.Font.GothamBold
    title.Text = "Aimob"
    title.TextColor3 = Color3.fromRGB(245, 245, 250)
    title.TextSize = 15
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = titleBar

    local minimize = Instance.new("TextButton")
    minimize.Size = UDim2.new(0, 28, 0, 24)
    minimize.Position = UDim2.new(1, -32, 0, 4)
    minimize.BackgroundTransparency = 1
    minimize.Font = Enum.Font.GothamBold
    minimize.Text = "—"
    minimize.TextColor3 = Color3.fromRGB(230, 230, 235)
    minimize.TextSize = 18
    minimize.Parent = titleBar

    -- تبويبات (Tabs)
    local tabsBar = Instance.new("Frame")
    tabsBar.Size = UDim2.new(1, 0, 0, 28)
    tabsBar.Position = UDim2.new(0, 0, 0, 32)
    tabsBar.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
    tabsBar.BorderSizePixel = 0
    tabsBar.Parent = main

    local tabs = {"Farming", "Bosses", "Player", "Map", "Quest"}
    local tabButtons = {}
    local pages = {}
    for i, name in ipairs(tabs) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.2, 0, 1, 0)
        b.Position = UDim2.new(0.2*(i-1), 0, 0, 0)
        b.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
        b.BorderSizePixel = 0
        b.Font = Enum.Font.GothamSemibold
        b.Text = name
        b.TextColor3 = Color3.fromRGB(200, 200, 210)
        b.TextSize = 11
        b.Parent = tabsBar
        tabButtons[i] = b
    end

    -- منطقة الصفحات
    local pagesFrame = Instance.new("Frame")
    pagesFrame.Size = UDim2.new(1, -16, 1, -96)
    pagesFrame.Position = UDim2.new(0, 8, 0, 68)
    pagesFrame.BackgroundTransparency = 1
    pagesFrame.Parent = main

    local function createPage(i)
        local page = Instance.new("Frame")
        page.Size = UDim2.new(1, 0, 1, 0)
        page.BackgroundTransparency = 1
        page.Visible = (i == 1)
        page.Parent = pagesFrame
        pages[i] = page
        return page
    end

    -- دالة مساعدة لزر
    local function makeBtn(parent, text, x, y, w, h)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(w or 0.48, 0, 0, h or 28)
        b.Position = UDim2.new(x or 0, 0, y or 0, 0)
        b.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
        b.BorderSizePixel = 0
        b.Font = Enum.Font.GothamSemibold
        b.Text = text
        b.TextColor3 = Color3.fromRGB(235, 235, 240)
        b.TextSize = 12
        b.Parent = parent
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        return b
    end

    -- دالة مساعدة لـ TextBox
    local function makeBox(parent, text, x, y, w)
        local tb = Instance.new("TextBox")
        tb.Size = UDim2.new(w or 0.3, 0, 0, 26)
        tb.Position = UDim2.new(x or 0, 0, y or 0, 0)
        tb.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
        tb.BorderSizePixel = 0
        tb.Font = Enum.Font.Gotham
        tb.Text = tostring(text)
        tb.TextColor3 = Color3.fromRGB(240, 240, 245)
        tb.TextSize = 12
        tb.ClearTextOnFocus = false
        tb.Parent = parent
        Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 6)
        return tb
    end

    -- ========== 1) Farming ==========
    local pFarm = createPage(1)
    local toggleBtn = makeBtn(pFarm, "Auto Attack: ON", 0, 0, 0.48, 30)
    toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 100, 62)
    toggleBtn.Activated:Connect(function()
        Settings.Running = not Settings.Running
        toggleBtn.Text = "Auto Attack: " .. (Settings.Running and "ON" or "OFF")
        toggleBtn.BackgroundColor3 = Settings.Running and Color3.fromRGB(35, 100, 62) or Color3.fromRGB(36, 36, 44)
        if not Settings.Running then stopFly() end
    end)
    local posBtn = makeBtn(pFarm, "Position: Above", 0.52, 0, 0.48, 30)
    posBtn.Activated:Connect(function()
        Settings.Position = (Settings.Position == "Above") and "Down" or "Above"
        posBtn.Text = "Position: " .. Settings.Position
    end)

    local heightLabel = Instance.new("TextLabel")
    heightLabel.Size = UDim2.new(0.3, 0, 0, 26)
    heightLabel.Position = UDim2.new(0, 0, 0, 40)
    heightLabel.BackgroundTransparency = 1
    heightLabel.Font = Enum.Font.Gotham
    heightLabel.Text = "Height: " .. Settings.Height
    heightLabel.TextColor3 = Color3.fromRGB(220, 220, 230)
    heightLabel.TextSize = 12
    heightLabel.TextXAlignment = Enum.TextXAlignment.Left
    heightLabel.Parent = pFarm
    local heightBox = makeBox(pFarm, Settings.Height, 0.35, 40, 0.2)
    heightBox.FocusLost:Connect(function()
        local n = tonumber(heightBox.Text)
        if n then Settings.Height = math.clamp(n, 3, 50) end
        heightBox.Text = tostring(Settings.Height)
        heightLabel.Text = "Height: " .. Settings.Height
    end)

    local speedLabel = Instance.new("TextLabel")
    speedLabel.Size = UDim2.new(0.3, 0, 0, 26)
    speedLabel.Position = UDim2.new(0.55, 0, 0, 40)
    speedLabel.BackgroundTransparency = 1
    speedLabel.Font = Enum.Font.Gotham
    speedLabel.Text = "MoveSpeed: " .. Settings.MoveSpeed
    speedLabel.TextColor3 = Color3.fromRGB(220, 220, 230)
    speedLabel.TextSize = 12
    speedLabel.TextXAlignment = Enum.TextXAlignment.Left
    speedLabel.Parent = pFarm
    local speedBox = makeBox(pFarm, Settings.MoveSpeed, 0.85, 40, 0.15)
    speedBox.FocusLost:Connect(function()
        local n = tonumber(speedBox.Text)
        if n then Settings.MoveSpeed = math.clamp(n, 10, 300) end
        speedBox.Text = tostring(Settings.MoveSpeed)
        speedLabel.Text = "MoveSpeed: " .. Settings.MoveSpeed
    end)

    local rateLabel = Instance.new("TextLabel")
    rateLabel.Size = UDim2.new(0.3, 0, 0, 26)
    rateLabel.Position = UDim2.new(0, 0, 0, 78)
    rateLabel.BackgroundTransparency = 1
    rateLabel.Font = Enum.Font.Gotham
    rateLabel.Text = "AttackInterval: " .. Settings.AttackInterval
    rateLabel.TextColor3 = Color3.fromRGB(220, 220, 230)
    rateLabel.TextSize = 12
    rateLabel.TextXAlignment = Enum.TextXAlignment.Left
    rateLabel.Parent = pFarm
    local rateBox = makeBox(pFarm, Settings.AttackInterval, 0.35, 78, 0.2)
    rateBox.FocusLost:Connect(function()
        local n = tonumber(rateBox.Text)
        if n then Settings.AttackInterval = math.clamp(n, 0.1, 2) end
        rateBox.Text = tostring(Settings.AttackInterval)
        rateLabel.Text = "AttackInterval: " .. Settings.AttackInterval
    end)

    -- ========== 2) Bosses ==========
    local pBoss = createPage(2)
    local bossList = Instance.new("ScrollingFrame")
    bossList.Size = UDim2.new(1, 0, 1, 0)
    bossList.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
    bossList.BorderSizePixel = 0
    bossList.ScrollBarThickness = 4
    bossList.CanvasSize = UDim2.new(0, 0, 0, 0)
    bossList.Parent = pBoss
    Instance.new("UICorner", bossList).CornerRadius = UDim.new(0, 6)
    local listLayout = Instance.new("UIListLayout")
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Padding = UDim.new(0, 2)
    listLayout.Parent = bossList

    local bossButtons = {}
    local function refreshBosses()
        for _, b in ipairs(bossButtons) do b:Destroy() end
        bossButtons = {}
        local source = {}
        if dialoguesFolder then
            for _, n in ipairs(dialoguesFolder:GetChildren()) do
                if n:IsA("Model") then table.insert(source, n) end
            end
        end
        for _, n in ipairs(getLiveNPCs()) do
            local hum = n:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then table.insert(source, n) end
        end
        local seen = {}
        local count = 0
        for _, n in ipairs(source) do
            if not seen[n.Name] then
                seen[n.Name] = true
                count += 1
                local btn = Instance.new("TextButton")
                btn.Size = UDim2.new(1, -8, 0, 26)
                btn.Position = UDim2.new(0, 4, 0, 0)
                btn.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
                btn.BorderSizePixel = 0
                btn.Font = Enum.Font.Gotham
                btn.Text = n.Name
                btn.TextColor3 = Color3.fromRGB(235, 235, 240)
                btn.TextSize = 11
                btn.Parent = bossList
                Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
                btn.Activated:Connect(function()
                    Settings.CurrentTarget = n
                    Settings.CurrentRoot = getModelRoot(n)
                    notify("Aimob", "Target: " .. n.Name, 3)
                end)
                table.insert(bossButtons, btn)
            end
        end
        bossList.CanvasSize = UDim2.new(0, 0, 0, count * 28)
    end
    refreshBosses()
    task.spawn(function()
        while gui.Parent do
            task.wait(2)
            pcall(refreshBosses)
        end
    end)

    -- ========== 3) Player ==========
    local pPlayer = createPage(3)
    local wsBtn = makeBtn(pPlayer, "Set WalkSpeed", 0, 0, 0.48, 28)
    local wsBox = makeBox(pPlayer, 16, 0.52, 0, 0.2)
    wsBtn.Activated:Connect(function()
        local n = tonumber(wsBox.Text)
        local c = player.Character
        local h = c and c:FindFirstChildOfClass("Humanoid")
        if h and n then h.WalkSpeed = math.clamp(n, 1, 500) end
    end)
    local jpBtn = makeBtn(pPlayer, "Set JumpPower", 0, 40, 0.48, 28)
    local jpBox = makeBox(pPlayer, 50, 0.52, 40, 0.2)
    jpBtn.Activated:Connect(function()
        local n = tonumber(jpBox.Text)
        local c = player.Character
        local h = c and c:FindFirstChildOfClass("Humanoid")
        if h and n then h.JumpPower = math.clamp(n, 1, 500) end
    end)
    local healBtn = makeBtn(pPlayer, "Refill HP", 0, 80, 0.48, 28)
    healBtn.Activated:Connect(function()
        local c = player.Character
        local h = c and c:FindFirstChildOfClass("Humanoid")
        if h then h.Health = h.MaxHealth end
    end)
    local noclipBtn = makeBtn(pPlayer, "Noclip (hold)", 0.52, 80, 0.48, 28)
    local noclip = false
    noclipBtn.Activated:Connect(function()
        noclip = not noclip
        noclipBtn.BackgroundColor3 = noclip and Color3.fromRGB(63, 124, 235) or Color3.fromRGB(36, 36, 44)
    end)
    RunService.Stepped:Connect(function()
        if not noclip then return end
        local c = player.Character
        if not c then return end
        for _, part in ipairs(c:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = false end
        end
    end)

    -- ========== 4) Map ==========
    local pMap = createPage(4)
    local mapInfo = Instance.new("TextLabel")
    mapInfo.Size = UDim2.new(1, 0, 0, 40)
    mapInfo.Position = UDim2.new(0, 0, 0, 0)
    mapInfo.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
    mapInfo.BorderSizePixel = 0
    mapInfo.Font = Enum.Font.Gotham
    mapInfo.Text = "Map: Workspace.Map"
    mapInfo.TextColor3 = Color3.fromRGB(220, 220, 230)
    mapInfo.TextSize = 12
    mapInfo.Parent = pMap
    Instance.new("UICorner", mapInfo).CornerRadius = UDim.new(0, 6)

    local tpCities = {"Anteiku", "CCG", "BloodArena", "Sewer", "Park"}
    for i, name in ipairs(tpCities) do
        local b = makeBtn(pMap, "TP: " .. name, (i-1) % 2 == 0 and 0 or 0.52, 50 + math.floor((i-1)/2) * 34, 0.48, 28)
        b.Activated:Connect(function()
            local map = workspace:FindFirstChild("Map")
            local target = map and map:FindFirstChild(name)
            if target then
                local root = target:FindFirstChild("HumanoidRootPart", true) or target:FindFirstChildWhichIsA("BasePart", true)
                local c = player.Character
                local hrp = c and c:FindFirstChild("HumanoidRootPart")
                if hrp and root then hrp.CFrame = CFrame.new(root.Position + Vector3.new(0, 3, 0)) end
            end
        end)
    end

    -- ========== 5) Quest ==========
    local pQuest = createPage(5)
    local questLabel = Instance.new("TextLabel")
    questLabel.Size = UDim2.new(1, 0, 0, 60)
    questLabel.Position = UDim2.new(0, 0, 0, 0)
    questLabel.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
    questLabel.BorderSizePixel = 0
    questLabel.Font = Enum.Font.Gotham
    questLabel.TextSize = 11
    questLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
    questLabel.Text = "Quest: loading..."
    questLabel.TextWrapped = true
    questLabel.Parent = pQuest
    Instance.new("UICorner", questLabel).CornerRadius = UDim.new(0, 6)

    local eventBtn = makeBtn(pQuest, "Event Quests", 0, 70, 0.48, 28)
    eventBtn.Activated:Connect(function()
        notify("Aimob", "Event quests: check DialogueNPCs", 4)
    end)
    local lvlBtn = makeBtn(pQuest, "Level Quests", 0.52, 70, 0.48, 28)
    lvlBtn.Activated:Connect(function()
        notify("Aimob", "Level quests: LowQuest / MediumQuest / StrongQuest", 4)
    end)

    task.spawn(function()
        while gui.Parent do
            task.wait(1)
            pcall(function()
                local q = getQuest()
                if q and q.questName then
                    local prog = tonumber(q.progress) or 0
                    local maxp = tonumber(q.maxProgress) or 0
                    questLabel.Text = "Quest: " .. tostring(q.questName) .. "\nProgress: " .. prog .. "/" .. maxp .. " | Target: " .. tostring(q.targetNPC or "?")
                else
                    questLabel.Text = "Quest: none (accept a quest)"
                end
            end)
        end
    end)

    -- تبديل التبويبات
    for i, b in ipairs(tabButtons) do
        b.Activated:Connect(function()
            for j, p in ipairs(pages) do
                p.Visible = (j == i)
            end
            for j, tb in ipairs(tabButtons) do
                tb.BackgroundColor3 = (j == i) and Color3.fromRGB(63, 124, 235) or Color3.fromRGB(28, 28, 35)
                tb.TextColor3 = (j == i) and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(200, 200, 210)
            end
        end)
    end
    -- تهيئة التبويب الأول
    tabButtons[1].BackgroundColor3 = Color3.fromRGB(63, 124, 235)
    tabButtons[1].TextColor3 = Color3.fromRGB(255, 255, 255)

    -- تصغير
    local minimized = false
    minimize.Activated:Connect(function()
        minimized = not minimized
        pagesFrame.Visible = not minimized
        tabsBar.Visible = not minimized
        main.Size = minimized and UDim2.new(0, 520, 0, 32) or UDim2.new(0, 520, 0, 320)
        minimize.Text = minimized and "+" or "—"
    end)

    -- سحب
    local dragging, dragStart, startPos = false, nil, nil
    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
            input.Changed:Connect(function()
                if input.User
