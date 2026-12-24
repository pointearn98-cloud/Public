-- ============================================================
-- Aimob - Auto Farm GUI (Narukami RE)
-- Includes: Quest info, Bosses list, MoveSpeed, Height, Attack rate
-- ============================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local player = Players.LocalPlayer
if not player then return end
local playerGui = player:WaitForChild("PlayerGui")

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
    Running        = true,
    Position       = "Above",
    Height         = 6,
    MoveSpeed      = 60,
    AttackInterval = 0.35,
    MaxEngageDist  = 30,
    CurrentTarget  = nil,
    CurrentRoot    = nil,
    LastAttack     = 0,
    DriftOffset    = Vector3.zero,
    DriftTimer     = 0,
    FloatTime      = 0,
}

local function notify(title, text, duration)
    pcall(function()
        StarterGui:SetCore("SendNotification", {Title = title, Text = text, Duration = duration or 5})
    end)
end

-- ============================================================
-- HELPERS (كما في السكربت السابق)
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
-- ATTACK (2-arg format)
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
-- MOVEMENT + FLOAT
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
-- GUI: Aimob
-- ============================================================
local old = playerGui:FindFirstChild("Aimob")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "Aimob"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local main = Instance.new("Frame")
main.Size = UDim2.new(0, 320, 0, 520)
main.Position = UDim2.new(0, 20, 0.5, -260)
main.BackgroundColor3 = Color3.fromRGB(18, 18, 23)
main.BorderSizePixel = 0
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(80, 80, 95); stroke.Thickness = 1; stroke.Parent = main

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 36)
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
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = titleBar

local minimize = Instance.new("TextButton")
minimize.Size = UDim2.new(0, 30, 0, 28)
minimize.Position = UDim2.new(1, -34, 0, 4)
minimize.BackgroundTransparency = 1
minimize.Font = Enum.Font.GothamBold
minimize.Text = "—"
minimize.TextColor3 = Color3.fromRGB(230, 230, 235)
minimize.TextSize = 18
minimize.Parent = titleBar

local content = Instance.new("Frame")
content.BackgroundTransparency = 1
content.Position = UDim2.new(0, 10, 0, 44)
content.Size = UDim2.new(1, -20, 1, -50)
content.Parent = main

local function makeButton(parent, text, y, h)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, h or 30)
    b.Position = UDim2.new(0, 0, 0, y)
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

-- زر تبديل الهجوم
local toggleBtn = makeButton(content, "Auto Attack: ON", 0, 30)
toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 100, 62)
toggleBtn.Activated:Connect(function()
    Settings.Running = not Settings.Running
    toggleBtn.Text = "Auto Attack: " .. (Settings.Running and "ON" or "OFF")
    toggleBtn.BackgroundColor3 = Settings.Running and Color3.fromRGB(35, 100, 62) or Color3.fromRGB(36, 36, 44)
    if not Settings.Running then stopFly() end
end)

-- معلومات المهمة
local questLabel = Instance.new("TextLabel")
questLabel.Size = UDim2.new(1, 0, 0, 44)
questLabel.Position = UDim2.new(0, 0, 0, 36)
questLabel.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
questLabel.BorderSizePixel = 0
questLabel.Font = Enum.Font.Gotham
questLabel.TextSize = 11
questLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
questLabel.Text = "Quest: loading..."
questLabel.TextWrapped = true
questLabel.Parent = content
Instance.new("UICorner", questLabel).CornerRadius = UDim.new(0, 6)

-- سرعة الحركة
local speedLabel = Instance.new("TextLabel")
speedLabel.Size = UDim2.new(0, 110, 0, 26)
speedLabel.Position = UDim2.new(0, 0, 0, 86)
speedLabel.BackgroundTransparency = 1
speedLabel.Font = Enum.Font.Gotham
speedLabel.Text = "MoveSpeed: " .. Settings.MoveSpeed
speedLabel.TextColor3 = Color3.fromRGB(220, 220, 230)
speedLabel.TextSize = 12
speedLabel.TextXAlignment = Enum.TextXAlignment.Left
speedLabel.Parent = content

local speedBox = Instance.new("TextBox")
speedBox.Size = UDim2.new(0, 70, 0, 26)
speedBox.Position = UDim2.new(1, -70, 0, 86)
speedBox.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
speedBox.BorderSizePixel = 0
speedBox.Font = Enum.Font.Gotham
speedBox.Text = tostring(Settings.MoveSpeed)
speedBox.TextColor3 = Color3.fromRGB(240, 240, 245)
speedBox.TextSize = 12
speedBox.ClearTextOnFocus = false
speedBox.Parent = content
Instance.new("UICorner", speedBox).CornerRadius = UDim.new(0, 6)
speedBox.FocusLost:Connect(function()
    local n = tonumber(speedBox.Text)
    if n then Settings.MoveSpeed = math.clamp(n, 10, 300) end
    speedBox.Text = tostring(Settings.MoveSpeed)
    speedLabel.Text = "MoveSpeed: " .. Settings.MoveSpeed
end)

-- الارتفاع
local heightLabel = Instance.new("TextLabel")
heightLabel.Size = UDim2.new(0, 110, 0, 26)
heightLabel.Position = UDim2.new(0, 0, 0, 118)
heightLabel.BackgroundTransparency = 1
heightLabel.Font = Enum.Font.Gotham
heightLabel.Text = "Height: " .. Settings.Height
heightLabel.TextColor3 = Color3.fromRGB(220, 220, 230)
heightLabel.TextSize = 12
heightLabel.TextXAlignment = Enum.TextXAlignment.Left
heightLabel.Parent = content

local heightBox = Instance.new("TextBox")
heightBox.Size = UDim2.new(0, 70, 0, 26)
heightBox.Position = UDim2.new(1, -70, 0, 118)
heightBox.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
heightBox.BorderSizePixel = 0
heightBox.Font = Enum.Font.Gotham
heightBox.Text = tostring(Settings.Height)
heightBox.TextColor3 = Color3.fromRGB(240, 240, 245)
heightBox.TextSize = 12
heightBox.ClearTextOnFocus = false
heightBox.Parent = content
Instance.new("UICorner", heightBox).CornerRadius = UDim.new(0, 6)
heightBox.FocusLost:Connect(function()
    local n = tonumber(heightBox.Text)
    if n then Settings.Height = math.clamp(n, 3, 50) end
    heightBox.Text = tostring(Settings.Height)
    heightLabel.Text = "Height: " .. Settings.Height
end)

-- أزرار فوق/تحت
local aboveBtn = makeButton(content, "Above", 150, 26)
aboveBtn.Size = UDim2.new(0.48, 0, 0, 26)
aboveBtn.Activated:Connect(function()
    Settings.Position = "Above"
    aboveBtn.BackgroundColor3 = Color3.fromRGB(63, 124, 235)
    downBtn.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
end)

local downBtn = makeButton(content, "Down", 150, 26)
downBtn.Size = UDim2.new(0.48, 0, 0, 26)
downBtn.Position = UDim2.new(0.52, 0, 0, 150)
downBtn.Activated:Connect(function()
    Settings.Position = "Down"
    downBtn.BackgroundColor3 = Color3.fromRGB(63, 124, 235)
    aboveBtn.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
end)

-- معدل الهجوم
local rateLabel = Instance.new("TextLabel")
rateLabel.Size = UDim2.new(0, 130, 0, 26)
rateLabel.Position = UDim2.new(0, 0, 0, 184)
rateLabel.BackgroundTransparency = 1
rateLabel.Font = Enum.Font.Gotham
rateLabel.Text = "AttackInterval: " .. Settings.AttackInterval
rateLabel.TextColor3 = Color3.fromRGB(220, 220, 230)
rateLabel.TextSize = 12
rateLabel.TextXAlignment = Enum.TextXAlignment.Left
rateLabel.Parent = content

local rateBox = Instance.new("TextBox")
rateBox.Size = UDim2.new(0, 70, 0, 26)
rateBox.Position = UDim2.new(1, -70, 0, 184)
rateBox.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
rateBox.BorderSizePixel = 0
rateBox.Font = Enum.Font.Gotham
rateBox.Text = tostring(Settings.AttackInterval)
rateBox.TextColor3 = Color3.fromRGB(240, 240, 245)
rateBox.TextSize = 12
rateBox.ClearTextOnFocus = false
rateBox.Parent = content
Instance.new("UICorner", rateBox).CornerRadius = UDim.new(0, 6)
rateBox.FocusLost:Connect(function()
    local n = tonumber(rateBox.Text)
    if n then Settings.AttackInterval = math.clamp(n, 0.1, 2) end
    rateBox.Text = tostring(Settings.AttackInterval)
    rateLabel.Text = "AttackInterval: " .. Settings.AttackInterval
end)

-- قائمة البوسات
local bossLabel = Instance.new("TextLabel")
bossLabel.Size = UDim2.new(1, 0, 0, 22)
bossLabel.Position = UDim2.new(0, 0, 0, 216)
bossLabel.BackgroundTransparency = 1
bossLabel.Font = Enum.Font.GothamBold
bossLabel.Text = "Bosses / NPCs"
bossLabel.TextColor3 = Color3.fromRGB(240, 240, 245)
bossLabel.TextSize = 13
bossLabel.TextXAlignment = Enum.TextXAlignment.Left
bossLabel.Parent = content

local bossList = Instance.new("ScrollingFrame")
bossList.Size = UDim2.new(1, 0, 0, 200)
bossList.Position = UDim2.new(0, 0, 0, 242)
bossList.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
bossList.BorderSizePixel = 0
bossList.ScrollBarThickness = 4
bossList.CanvasSize = UDim2.new(0, 0, 0, 0)
bossList.Parent = content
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
                notify("Aimob", "Target set: " .. n.Name, 3)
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

-- تحديث معلومات المهمة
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

-- تصغير الواجهة
local minimized = false
minimize.Activated:Connect(function()
    minimized = not minimized
    content.Visible = not minimized
    main.Size = minimized and UDim2.new(0, 320, 0, 36) or UDim2.new(0, 320, 0, 520)
    minimize.Text = minimized and "+" or "—"
end)

-- سحب الواجهة
do
    local dragging, dragStart, startPos = false, nil, nil
    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        if dragStart and startPos then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

-- إشعار عند البدء
notify("Aimob", "GUI loaded. Auto Attack is ON", 5)
