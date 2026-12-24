-- ============================================================
-- Aimob | Version: 8.0 (Final Merged - SpeedHubX Style)
-- Everything OFF by default. All features merged.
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
local guiMarkers = GO and GO:FindFirstChild("Navigation") and GO.Navigation:FindFirstChild("GUIMarkers")
local data = player:FindFirstChild("data")
local qd = data and data:FindFirstChild("questData")

local M1_BUF    = buffer.fromstring("\000\006\000Attack\002\002\001\001")
local SKILL_BUF = buffer.fromstring("\000\006\000Attack\001\001\001")
local ATTACK_TAG = "Att\208\176ck"

-- ============================================================
-- SETTINGS
-- ============================================================
local S = {
    Run = false,
    Dir = "Above",
    GroundMode = false,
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
    Moving = false,
    MoveSpeed = 30,
    SelectedBosses = {},
    FarmRunning = false,
    AutoRepeatQuest = false,
    ChristmasCollect = false,
    CollectRunning = false,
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
    local now2 = os.clock()
    if now2 - S.LastAttack >= S.AttackInt then
        S.LastAttack = now2
        fireM1(tr, pr)
    end
end

local function getOffsetPos(targetPos, playerPos)
    local h = S.H
    if S.Dir == "Above" then return targetPos + Vector3.new(0, h, 0)
    elseif S.Dir == "Below" then return targetPos - Vector3.new(0, h, 0)
    elseif S.Dir == "Front" then
        local dir = targetPos - playerPos
        if dir.Magnitude < 0.1 then return targetPos + Vector3.new(0,0,-h) end
        return targetPos + dir.Unit * h
    elseif S.Dir == "Back" then
        local dir = targetPos - playerPos
        if dir.Magnitude < 0.1 then return targetPos + Vector3.new(0,0,h) end
        return targetPos - dir.Unit * h
    end
    return targetPos + Vector3.new(0, h, 0)
end

RunService.RenderStepped:Connect(function(dt)
    if S.Moving or not S.Run then return end
    local _, hum, root = getChar()
    if not hum or not root or not S.CurR or not S.CurR.Parent then return end
    S.FT += dt; S.DT += dt
    if S.DT > 3 then
        S.DT = 0
        S.Drift = Vector3.new((math.random()-0.5)*0.6, 0, (math.random()-0.5)*0.6)
    end
    local desired = getOffsetPos(S.CurR.Position, root.Position)
    local cur = root.Position
    local diff = desired - cur; local d = diff.Magnitude
    if d > 0.05 then
        root.CFrame = CFrame.lookAt(cur + diff.Unit * math.min(d, S.Spd * dt), S.CurR.Position)
    else
        root.CFrame = CFrame.lookAt(desired, S.CurR.Position)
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
                if S.CurR and S.CurR.Parent and isAlive(t) then tryAttack(S.CurR, root) end
            end)
        end
        task.wait(0.05)
    end
end)

task.spawn(function()
    while true do
        task.wait(0.5)
        if S.AutoRepeatQuest then
            pcall(function()
                local hud = pg:FindFirstChild("HUD")
                local rq = hud and hud:FindFirstChild("RepeatQuest")
                if rq and rq.Visible and rq:FindFirstChild("repeat") then rq.repeat:Activate() end
            end)
        end
    end
end)

local function setNoclip(state)
    local c = player.Character
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide = not state end
    end
end

local function moveToTarget(targetPos, callback)
    local _, hum, root = getChar()
    if not hum or not root then return end
    S.Moving = true
    hum.AutoRotate = false
    setNoclip(true)

    local function finish()
        setNoclip(false); hum.AutoRotate = true; S.Moving = false
        if callback then callback() end
    end

    if S.GroundMode then
        local groundTarget = Vector3.new(targetPos.X, root.Position.Y, targetPos.Z)
        local startPos = root.Position
        local dist = (groundTarget - startPos).Magnitude
        local duration = math.max(1, dist / S.MoveSpeed)
        local startTime = tick()
        local conn
        conn = RunService.RenderStepped:Connect(function()
            local _, h, r = getChar()
            if not h or not r then if conn then conn:Disconnect() end finish() return end
            local elapsed = tick() - startTime
            local alpha = math.min(elapsed / duration, 1)
            local newPos = startPos:Lerp(groundTarget, alpha)
            r.CFrame = CFrame.lookAt(newPos, groundTarget)
            r.AssemblyLinearVelocity = Vector3.zero
            r.AssemblyAngularVelocity = Vector3.zero
            if alpha >= 1 then
                if conn then conn:Disconnect() end
                local vertStart = r.Position
                local vertTarget = Vector3.new(groundTarget.X, targetPos.Y, groundTarget.Z)
                local vdist = math.abs(vertTarget.Y - vertStart.Y)
                local vdur = math.max(1, vdist / S.MoveSpeed)
                local vstart = tick()
                local vconn
                vconn = RunService.RenderStepped:Connect(function()
                    local _, h2, r2 = getChar()
                    if not h2 or not r2 then if vconn then vconn:Disconnect() end finish() return end
                    local ve = tick() - vstart
                    local va = math.min(ve / vdur, 1)
                    local vnew = vertStart:Lerp(vertTarget, va)
                    r2.CFrame = CFrame.lookAt(vnew, vnew + (targetPos - vnew).Unit)
                    r2.AssemblyLinearVelocity = Vector3.zero
                    r2.AssemblyAngularVelocity = Vector3.zero
                    if va >= 1 then if vconn then vconn:Disconnect() end finish() end
                end)
            end
        end)
    else
        local startPos = root.Position
        local dist = (targetPos - startPos).Magnitude
        local duration = math.max(1, dist / S.MoveSpeed)
        local startTime = tick()
        local conn
        conn = RunService.RenderStepped:Connect(function()
            local _, h, r = getChar()
            if not h or not r then if conn then conn:Disconnect() end finish() return end
            local elapsed = tick() - startTime
            local alpha = math.min(elapsed / duration, 1)
            local newPos = startPos:Lerp(targetPos, alpha)
            r.CFrame = CFrame.lookAt(newPos, targetPos)
            r.AssemblyLinearVelocity = Vector3.zero
            r.AssemblyAngularVelocity = Vector3.zero
            if alpha >= 1 then if conn then conn:Disconnect() end finish() end
        end)
    end
end

local function findChristmasGifts()
    local gifts = {}
    local map = workspace:FindFirstChild("Map")
    local city = map and map:FindFirstChild("City")
    local area = city and city:FindFirstChild("ChristmasEventArea")
    for _, src in ipairs({area, GO}) do
        if src then
            for _, d in ipairs(src:GetDescendants()) do
                if d:IsA("BasePart") and (d.Name:lower():find("gift") or d.Name:lower():find("present") or d.Name:lower():find("christmas")) then
                    table.insert(gifts, d)
                end
            end
        end
    end
    return gifts
end

task.spawn(function()
    while true do
        task.wait(1)
        if S.ChristmasCollect and not S.CollectRunning then
            S.CollectRunning = true
            task.spawn(function()
                local gifts = findChristmasGifts()
                notify("Christmas", "Found " .. #gifts .. " gifts")
                for i, g in ipairs(gifts) do
                    if not S.ChristmasCollect then break end
                    if g and g.Parent then
                        notify("Gift "..i, g.Name)
                        moveToTarget(g.Position + Vector3.new(0,1,0))
                        task.wait(1)
                    end
                end
                S.CollectRunning = false
            end)
        end
    end
end)

local BOSS_NAMES = {"Arima", "Kuzen", "Prime Arima", "Noro"}

local function getBossMarkers()
    local t = {}
    if not guiMarkers then return t end
    for _, p in ipairs(guiMarkers:GetChildren()) do
        if p:IsA("BasePart") then
            for _, bn in ipairs(BOSS_NAMES) do
                if p.Name == bn then table.insert(t, {name=p.Name, pos=p.Position}) break end
            end
        end
    end
    return t
end

local function getQuestNPCs()
    local t = {}
    if not dial then return t end
    for _, npc in ipairs(dial:GetChildren()) do
        if npc:IsA("Model") then
            local r = getRoot(npc)
            if r then table.insert(t, {name=npc.Name, pos=r.Position, npc=npc}) end
        end
    end
    return t
end

local function getDungeons()
    local t = {}
    local map = workspace:FindFirstChild("Map")
    local wp = GO and GO:FindFirstChild("WorldProps")
    local seen = {}
    for _, src in ipairs({map, wp}) do
        if src then
            for _, obj in ipairs(src:GetChildren()) do
                local nm = obj.Name:lower()
                if nm:find("blood") or nm:find("dungeon") or nm:find("raid") or nm:find("arena") then
                    if not seen[obj.Name] then
                        seen[obj.Name] = true
                        local r = obj:FindFirstChild("HumanoidRootPart", true) or obj:FindFirstChildWhichIsA("BasePart", true)
                        if r then table.insert(t, {name=obj.Name, pos=r.Position}) end
                    end
                end
            end
        end
    end
    return t
end

-- GUI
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
    title.Text = "Aimob | Version: 8.0"; title.TextColor3 = Color3.fromRGB(220,60,60)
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

    local pHome = pages[1]
    local homeLbl = Instance.new("TextLabel", pHome)
    homeLbl.Size = UDim2.new(1,-8,0,130); homeLbl.Position = UDim2.new(0,4,0,4)
    homeLbl.BackgroundColor3 = Color3.fromRGB(26,26,32); homeLbl.BorderSizePixel = 0
    homeLbl.Font = Enum.Font.Gotham; homeLbl.TextColor3 = Color3.fromRGB(200,200,210)
    homeLbl.TextSize = 12; homeLbl.TextWrapped = true
    homeLbl.Text = "Welcome to Aimob\nEverything is OFF by default.\n- Farming: Auto Attack, Direction, Ground Mode, Skills\n- Bosses: Multi-Select + Farm Selected\n- Quest: Auto Repeat Quest toggle\n- Event: Christmas Gift Collector toggle"
    Instance.new("UICorner", homeLbl).CornerRadius = UDim.new(0,4)

    local pFarm = pages[2]
    makeToggle(pFarm, "Auto Attack", 4, false, function(on) S.Run = on; if not on then stopFly() end; notify("Aimob","Auto: "..(on and "ON" or "OFF")) end)
    makeToggle(pFarm, "Ground Mode", 38, false, function(on) S.GroundMode = on; notify("Aimob", "Ground Mode: "..(on and "ON" or "OFF")) end)

    local dirs = {"Above", "Front", "Below", "Back"}
    local dirBtns = {}
    for i, d in ipairs(dirs) do
        local b = makeBtn(pFarm, d, 0.02 + (i-1)*0.24, 72, 0.22, 26, function()
            S.Dir = d
            for j, bb in ipairs(dirBtns) do
                bb.BackgroundColor3 = (dirs[j] == d) and Color3.fromRGB(220,50,50) or Color3.fromRGB(30,30,36)
            end
            notify("Direction", d)
        end)
        dirBtns[i] = b
        if S.Dir == d then b.BackgroundColor3 = Color3.fromRGB(220,50,50) end
    end

    local hl = Instance.new("TextLabel", pFarm)
    hl.Size = UDim2.new(0.3,0,0,26); hl.Position = UDim2.new(0,4,0,108)
    hl.BackgroundTransparency = 1; hl.Font = Enum.Font.Gotham
    hl.Text = "Height:"; hl.TextColor3 = Color3.fromRGB(200,200,210); hl.TextSize = 12
    hl.TextXAlignment = Enum.TextXAlignment.Left
    makeInput(pFarm, S.H, 0.32, 108, 0.15, function(txt) local n = tonumber(txt); if n then S.H = math.clamp(n,3,80) end end)

    local sl = Instance.new("TextLabel", pFarm)
    sl.Size = UDim2.new(0.3,0,0,26); sl.Position = UDim2.new(0.5,0,0,108)
    sl.BackgroundTransparency = 1; sl.Font = Enum.Font.Gotham
    sl.Text = "MoveSpeed:"; sl.TextColor3 = Color3.fromRGB(200,200,210); sl.TextSize = 12
    sl.TextXAlignment = Enum.TextXAlignment.Left
    makeInput(pFarm, S.Spd, 0.82, 108, 0.16, function(txt) local n = tonumber(txt); if n then S.Spd = math.clamp(n,10,300) end end)

    local il = Instance.new("TextLabel", pFarm)
    il.Size = UDim2.new(0.3,0,0,26); il.Position = UDim2.new(0,4,0,142)
    il.BackgroundTransparency = 1; il.Font = Enum.Font.Gotham
    il.Text = "AttackInterval:"; il.TextColor3 = Color3.fromRGB(200,200,210); il.TextSize = 12
    il.TextXAlignment = Enum.TextXAlignment.Left
    makeInput(pFarm, S.AttackInt, 0.32, 142, 0.15, function(txt) local n = tonumber(txt); if n then S.AttackInt = math.clamp(n,0.1,2) end end)

    local sil = Instance.new("TextLabel", pFarm)
    sil.Size = UDim2.new(0.3,0,0,26); sil.Position = UDim2.new(0.5,0,0,142)
    sil.BackgroundTransparency = 1; sil.Font = Enum.Font.Gotham
    sil.Text = "SkillInterval:"; sil.TextColor3 = Color3.fromRGB(200,200,210); sil.TextSize = 12
    sil.TextXAlignment = Enum.TextXAlignment.Left
    makeInput(pFarm, S.SkillInt, 0.82, 142, 0.16, function(txt) local n = tonumber(txt); if n then S.SkillInt = math.clamp(n,0.5,5) end end)

    local skillKeys = {"Z","X","C","V"}
    local skillBtnStates = {}
    for i, k in ipairs(skillKeys) do
        local b = makeBtn(pFarm, k, 0.02 + (i-1)*0.11, 178, 0.09, 24, function()
            S.SkillOn[k] = not S.SkillOn[k]
            skillBtnStates[k].BackgroundColor3 = S.SkillOn[k] and Color3.fromRGB(220,50,50) or Color3.fromRGB(30,30,36)
            notify("Skill "..k, S.SkillOn[k] and "ON" or "OFF")
        end)
        skillBtnStates[k] = b
    end

    local pBoss = pages[3]
    makeBtn(pBoss, "Farm Selected Bosses", 0.02, 4, 0.48, 28, function()
        if S.FarmRunning then
            S.FarmRunning = false
            notify("Bosses", "Stopped")
            return
        end
        local selected = {}
        for name, on in pairs(S.SelectedBosses) do
            if on then table.insert(selected, name) end
        end
        if #selected == 0 then notify("Bosses", "Select a boss first") return end
        S.FarmRunning = true
        task.spawn(function()
            for i, name in ipairs(selected) do
                if not S.FarmRunning then break end
                local marker
                for _, p in ipairs(guiMarkers:GetChildren()) do
                    if p:IsA("BasePart") and p.Name == name then marker = p break end
                end
                if marker then
                    notify("Farm "..i, name)
                    moveToTarget(marker.Position + Vector3.new(0,3,0))
                    task.wait(20)
                end
            end
            S.FarmRunning = false
            notify("Bosses", "Done")
        end)
    end)

    local bossList = Instance.new("ScrollingFrame", pBoss)
    bossList.Size = UDim2.new(1,-8,1,-40); bossList.Position = UDim2.new(0,4,0,38)
    bossList.BackgroundTransparency = 1; bossList.ScrollBarThickness = 3
    local bLayout = Instance.new("UIListLayout", bossList)
    bLayout.SortOrder = Enum.SortOrder.LayoutOrder; bLayout.Padding = UDim.new(0,4)

    local bossBtns = {}
    local function refreshBosses()
        for _, b in ipairs(bossBtns) do b:Destroy() end
        bossBtns = {}
        local bosses = getBossMarkers()
        local count = 0
        for _, b in ipairs(bosses) do
            count += 1
            local btn = Instance.new("TextButton", bossList)
            btn.Size = UDim2.new(1,-4,0,26)
            btn.BackgroundColor3 = S.SelectedBosses[b.name] and Color3.fromRGB(63,124,235) or Color3.fromRGB(26,26,32)
            btn.Text = b.name
            btn.TextColor3 = S.SelectedBosses[b.name] and Color3.fromRGB(255,255,255) or Color3.fromRGB(220,220,230)
            btn.Font = Enum.Font.Gotham; btn.TextSize = 12
            btn.TextXAlignment = Enum.TextXAlignment.Left
            Instance.new("UICorner", btn).CornerRadius = UDim.new(0,4)
            btn.Activated:Connect(function()
                S.SelectedBosses[b.name] = not S.SelectedBosses[b.name]
                btn.BackgroundColor3 = S.SelectedBosses[b.name] and Color3.fromRGB(63,124,235) or Color3.fromRGB(26,26,32)
                btn.TextColor3 = S.SelectedBosses[b.name] and Color3.fromRGB(255,255,255) or Color3.fromRGB(220,220,230)
            end)
            table.insert(bossBtns, btn)
        end
        bossList.CanvasSize = UDim2.new(0, 0, 0, count * 28)
    end
    refreshBosses()

    local pDung = pages[4]
    makeBtn(pDung, "Farm All Dungeons", 0.02, 4, 0.48, 28, function()
        local d = getDungeons()
        if #d == 0 then notify("Dungeons", "No dungeons found") return end
        notify("Dungeons", "Farming all...")
        task.spawn(function()
            for i, x in ipairs(d) do
                notify("Dungeon "..i, x.name)
                moveToTarget(x.pos + Vector3.new(0,3,0))
                task.wait(20)
            end
            notify("Dungeons", "Done.")
        end)
    end)

    local dungList = Instance.new("ScrollingFrame", pDung)
    dungList.Size = UDim2.new(1,-8,1,-40); dungList.Position = UDim2.new(0,4,0,38)
    dungList.BackgroundTransparency = 1; dungList.ScrollBarThickness = 3
    local dLayout = Instance.new("UIListLayout", dungList)
    dLayout.SortOrder = Enum.SortOrder.LayoutOrder; dLayout.Padding = UDim.new(0,4)

    local function refreshDungeons()
        for _, c in ipairs(dungList:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
        local dungeons = getDungeons()
        local count = 0
        for _, d in ipairs(dungeons) do
            count += 1
            local row = Instance.new("Frame", dungList)
            row.Size = UDim2.new(1,-4,0,32); row.BackgroundColor3 = Color3.fromRGB(26,26,32)
            row.BorderSizePixel = 0
            Instance.new("UICorner", row).CornerRadius = UDim.new(0,4)
            local lbl = Instance.new("TextLabel", row)
            lbl.Size = UDim2.new(0.6,0,1,0); lbl.Position = UDim2.new(0,8,0,0)
            lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.Gotham
            lbl.Text = d.name; lbl.TextColor3 = Color3.fromRGB(220,220,230)
            lbl.TextSize = 12; lbl.TextXAlignment = Enum.TextXAlignment.Left
            local goBtn = Instance.new("TextButton", row)
            goBtn.Size = UDim2.new(0, 70, 0, 22); goBtn.Position = UDim2.new(1, -76, 0.5, -11)
            goBtn.BackgroundColor3 = Color3.fromRGB(50,50,58); goBtn.BorderSizePixel = 0
            goBtn.Font = Enum.Font.GothamSemibold; goBtn.Text = "Go"
            goBtn.TextColor3 = Color3.fromRGB(240,240,240); goBtn.TextSize = 11
            Instance.new("UICorner", goBtn).CornerRadius = UDim.new(0,4)
            goBtn.Activated:Connect(function()
                moveToTarget(d.pos + Vector3.new(0,3,0))
                notify("Dungeon", "Moving to "..d.name)
            end)
        end
        dungList.CanvasSize = UDim2.new(0, 0, 0, count * 36)
    end
    refreshDungeons()

    local pEv = pages[5]
    local evBtns = {
        {"Go: Christmas Quest NPC", function()
            local npc = dial and dial:FindFirstChild("ChristmasQuest")
            local r = npc and getRoot(npc)
            if r then moveToTarget(r.Position + Vector3.new(0,3,0)) end
        end},
        {"Go: Christmas Area", function()
            local map = workspace:FindFirstChild("Map")
            local city = map and map:FindFirstChild("City")
            local area = city and city:FindFirstChild("ChristmasEventArea")
            if area then
                local r = area:FindFirstChildWhichIsA("BasePart", true)
                if r then moveToTarget(r.Position + Vector3.new(0,3,0)) end
            end
        end},
        {"Go: Santa (Ghoul)", function()
            local nav = GO and GO:FindFirstChild("Navigation")
            local sp = nav and nav:FindFirstChild("Spawns")
            local g = sp and sp:FindFirstChild("Ghoul")
            local sr = g and g:FindFirstChild("SantaRespawn")
            if sr then moveToTarget(sr.Position + Vector3.new(0,3,0)) end
        end},
        {"Go: Santa (CCG)", function()
            local nav = GO and GO:FindFirstChild("Navigation")
            local sp = nav and nav:FindFirstChild("Spawns")
            local c = sp and sp:FindFirstChild("CCG")
            local sr = c and c:FindFirstChild("SantaRespawn")
            if sr then moveToTarget(sr.Position + Vector3.new(0,3,0)) end
        end},
    }
    for i, item in ipairs(evBtns) do
        makeBtn(pEv, item[1], 0.02, 4 + (i-1)*32, 0.48, 26, item[2])
    end
    makeToggle(pEv, "Collect Christmas Gifts", 4 + #evBtns*32 + 8, false, function(on)
        S.ChristmasCollect = on
        notify("Christmas", "Collector: "..(on and "ON" or "OFF"))
    end)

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

    local pTP = pages[7]
    local cities = {"Anteiku","CCG","BloodArena","Park","Sewer"}
    for i, name in ipairs(cities) do
        makeBtn(pTP, "Go: "..name, (i-1)%2 == 0 and 0.02 or 0.52, 4 + math.floor((i-1)/2)*32, 0.46, 26, function()
            local map = workspace:FindFirstChild("Map")
            local t = map and map:FindFirstChild(name)
            if t then
                local r = t:FindFirstChild("HumanoidRootPart", true) or t:FindFirstChildWhichIsA("BasePart", true)
                if r then moveToTarget(r.Position + Vector3.new(0,3,0)) end
            end
        end)
    end

    local pQuest = pages[8]
    makeToggle(pQuest, "Auto Repeat Quest", 4, false, function(on)
        S.AutoRepeatQuest = on
        notify("Quest", "Auto Repeat: "..(on and "ON" or "OFF"))
    end)
    makeBtn(pQuest, "Farm All Quests", 0.02, 42, 0.48, 28, function()
        local qs = getQuestNPCs()
        if #qs == 0 then notify("Quests", "No quests found") return end
        notify("Quests", "Farming all...")
        task.spawn(function()
            for i, q in ipairs(qs) do
                notify("Quest "..i, q.name)
                moveToTarget(q.pos + Vector3.new(0,3,0))
                task.wait(5)
            end
            notify("Quests", "Done.")
        end)
    end)

    local qSelectBtn = Instance.new("TextButton", pQuest)
    qSelectBtn.Size = UDim2.new(0.48, 0, 0, 28); qSelectBtn.Position = UDim2.new(0, 4, 0, 76)
    qSelectBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 36); qSelectBtn.BorderSizePixel = 0
    qSelectBtn.Font = Enum.Font.Gotham; qSelectBtn.Text = "Select Quest"
    qSelectBtn.TextColor3 = Color3.fromRGB(230,230,240); qSelectBtn.TextSize = 12
    Instance.new("UICorner", qSelectBtn).CornerRadius = UDim.new(0,4)

    local qList = Instance.new("ScrollingFrame", pQuest)
    qList.Size = UDim2.new(1, -8, 0, 100); qList.Position = UDim2.new(0, 4, 0, 108)
    qList.BackgroundColor3 = Color3.fromRGB(22,22,26); qList.BorderSizePixel = 0
    qList.ScrollBarThickness = 3; qList.Visible = false
    qList.CanvasSize = UDim2.new(0,0,0,0)
    Instance.new("UICorner", qList).CornerRadius = UDim.new(0,4)

    local qListBtns = {}
    local selectedQuestNPC = nil

    local function refreshQuestList()
        for _, b in ipairs(qListBtns) do b:Destroy() end
        qListBtns = {}
        local quests = getQuestNPCs()
        local count = 0
        for _, q in ipairs(quests) do
            count += 1
            local b = Instance.new("TextButton", qList)
            b.Size = UDim2.new(1, -6, 0, 24); b.BackgroundColor3 = Color3.fromRGB(30,30,36)
            b.BorderSizePixel = 0; b.Font = Enum.Font.Gotham
            b.Text = q.name; b.TextColor3 = Color3.fromRGB(220,220,230); b.TextSize = 12
            b.TextXAlignment = Enum.TextXAlignment.Left
            Instance.new("UICorner", b).CornerRadius = UDim.new(0,4)
            b.Activated:Connect(function()
                selectedQuestNPC = q.npc
                qSelectBtn.Text = q.name
                qList.Visible = false
            end)
            table.insert(qListBtns, b)
        end
        qList.CanvasSize = UDim2.new(0, 0, 0, count * 26)
    end
    qSelectBtn.Activated:Connect(function()
        qList.Visible = not qList.Visible
        if qList.Visible then refreshQuestList() end
    end)

    makeBtn(pQuest, "Go to Quest", 0.5, 76, 0.24, 28, function()
        if not selectedQuestNPC then notify("Quest", "Select a quest first") return end
        local r = getRoot(selectedQuestNPC)
        if r then moveToTarget(r.Position + Vector3.new(0,3,0)) end
    end)
    makeBtn(pQuest, "Interact", 0.75, 76, 0.24, 28, function()
        if not selectedQuestNPC then return end
        local prompt = selectedQuestNPC:FindFirstChildOfClass("ProximityPrompt")
        if prompt and fireproximityprompt then fireproximityprompt(prompt) end
    end)

    local qInfo = Instance.new("TextLabel", pQuest)
    qInfo.Size = UDim2.new(1, -8, 0, 40); qInfo.Position = UDim2.new(0, 4, 0, 218)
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

    local pSet = pages[9]
    makeBtn(pSet, "Hide GUI", 0.02, 4, 0.48, 28, function()
        gui.Enabled = false
        notify("Aimob", "GUI hidden.")
    end)
    makeBtn(pSet, "Reset Settings", 0.02, 38, 0.48, 28, function()
        S.H = 6; S.Spd = 60; S.AttackInt = 0.35; S.SkillInt = 1.5; S.Dir = "Above"; S.GroundMode = false
        S.SkillOn = {Z=false, X=false, C=false, V=false}
        notify("Aimob", "Settings reset")
    end)

    local minimized = false
    minBtn.Activated:Connect(function()
        minimized = not minimized
        side.Visible = not minimized; content.Visible = not minimized
        main.Size = minimized and UDim2.new(0, 560, 0, 28) or UDim2.new(0, 560, 0, 340)
        minBtn.Text = minimized and "+" or "—"
    end)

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

    notify("Aimob", "Version 8.0 loaded. Everything OFF by default.", 5)
end)
