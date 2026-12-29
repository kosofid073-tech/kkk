--[[
    =========================================================
      KOSOFI HUB  —  Blox Fruits
      Rebranded Redz-style automation hub  |  keyless / free
      Version: 1.2.0
    =========================================================
    Load:
        loadstring(game:HttpGet("YOUR_RAW_URL"))()

    Load with settings (optional):
        getgenv().KOSOFI = { JoinTeam = "Marines", Translator = false }
        loadstring(game:HttpGet("YOUR_RAW_URL"))()
]]

local KOSOFI = {
    Name       = "KOSOFI",
    Version    = "1.2.0",
    JoinTeam   = "Pirates",   -- Pirates / Marines
    Translator = true,        -- true / false
    FastAttack = true,
    Chip       = "Flame",
    Theme      = { Accent = Color3.fromRGB(150, 100, 255), Accent2 = Color3.fromRGB(90, 220, 255) },
}
if type(getgenv().KOSOFI) == "table" then
    for k, v in pairs(getgenv().KOSOFI) do KOSOFI[k] = v end
end

--// services
local Players      = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local TeleportSvc  = game:GetService("TeleportService")
local VirtualUser  = game:GetService("VirtualUser")
local Replicated   = game:GetService("ReplicatedStorage")
local UserInput    = game:GetService("UserInputService")

local plr     = Players.LocalPlayer
local Remotes = Replicated:FindFirstChild("Remotes") or Replicated:WaitForChild("Remotes", 20)

local SEA = game.PlaceId == 2753915549 and 1
         or game.PlaceId == 4442272183 and 2
         or game.PlaceId == 7449423635 and 3

--// theme
local ACCENT  = KOSOFI.Theme.Accent
local ACCENT2 = KOSOFI.Theme.Accent2
local BG      = Color3.fromRGB(20, 20, 26)
local PANEL   = Color3.fromRGB(28, 28, 36)
local STROKE  = Color3.fromRGB(48, 48, 60)
local TEXT    = Color3.fromRGB(235, 235, 245)
local MUTED   = Color3.fromRGB(150, 150, 168)
local OFF     = Color3.fromRGB(58, 58, 72)

--// state
local State = {
    AutoFarm = false, AutoQuest = false, AutoChest = false, AutoFruit = false,
    AutoBoss = false, AutoStats = false, AutoHaki = false, BringMobs = false,
    KillAura = false, AutoRejoin = false, AntiAFK = true,
    ESP = false, ESPBoss = false, FastAttack = KOSOFI.FastAttack,
    AutoBuyChip = false, AutoRaid = false, AutoNextIsland = true,
    AutoTrial = false, AutoV4Skill = false,
    FruitSniper = false, AutoStore = false, AutoMastery = false,
    MasteryTool = nil, RaidAttempts = 0,
    StatTarget = "Melee", FarmRange = 120, TeleportDelay = 0.25,
}

---------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------
local function new(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props) do inst[k] = v end
    inst.Parent = parent
    return inst
end

local function corner(inst, r)
    new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, inst)
    return inst
end

local function stroke(inst, c, t)
    new("UIStroke", { Color = c or STROKE, Thickness = t or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst)
    return inst
end

local function char()
    return plr.Character or plr.CharacterAdded:Wait()
end

local function hrp()
    local c = plr.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function humanoid()
    local c = plr.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function tp(pos)
    local root = hrp()
    if root and pos then
        root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
    end
end

local function attack()
    local c = plr.Character
    if not c then return end
    local tool = c:FindFirstChildOfClass("Tool")
    if tool then pcall(function() tool:Activate() end) end
end

local function alive(inst)
    local h = inst and inst:FindFirstChildOfClass("Humanoid")
    return h and h.Health > 0 and inst:FindFirstChild("HumanoidRootPart")
end

local function enemies()
    local out = {}
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return out end
    for _, m in ipairs(folder:GetChildren()) do
        if alive(m) then table.insert(out, m) end
    end
    return out
end

local function nearestEnemy(maxRange)
    local root = hrp()
    if not root then return nil end
    local best, bestD = nil, maxRange or State.FarmRange
    for _, m in ipairs(enemies()) do
        local d = (m.HumanoidRootPart.Position - root.Position).Magnitude
        if d < bestD then best, bestD = m, d end
    end
    return best
end

local function invoke(...)
    if Remotes and Remotes:FindFirstChild("CommF_") then
        return Remotes.CommF_:InvokeServer(...)
    end
end

local npcCache = {}
local function findNPC(name)
    if npcCache[name] and npcCache[name].Parent then return npcCache[name] end
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") and d.Name == name then
            local root = d:FindFirstChild("HumanoidRootPart") or d.PrimaryPart
            if root then
                npcCache[name] = root
                return root
            end
        end
    end
end

local function backpack()
    return plr:FindFirstChild("Backpack")
end

local function hasTool(name)
    local bp = backpack()
    return bp and bp:FindFirstChild(name) ~= nil
end

local function hasChip()
    return hasTool("Special Microchip")
end

local function inRaid()
    return workspace:FindFirstChild("Raid_Island") ~= nil
        or workspace:FindFirstChild("RaidIsland") ~= nil
end

local function fireInteractables(radius)
    local root = hrp()
    if not root then return end
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Parent then
            local part = d.Parent
            local pos = part:IsA("BasePart") and part.Position
                or (part:FindFirstChild("HumanoidRootPart") and part.HumanoidRootPart.Position)
            if pos and (pos - root.Position).Magnitude <= radius then
                pcall(function() fireproximityprompt(d) end)
            end
        elseif d:IsA("ClickDetector") and d.Parent then
            local part = d.Parent
            local pos = part:IsA("BasePart") and part.Position
                or (part:FindFirstChild("HumanoidRootPart") and part.HumanoidRootPart.Position)
            if pos and (pos - root.Position).Magnitude <= radius then
                pcall(function() fireclickdetector(d) end)
            end
        end
    end
end

---------------------------------------------------------------------
-- quests
---------------------------------------------------------------------
local QUESTS = {
    {1, "Bandit"}, {10, "Monkey"}, {15, "Gorilla"}, {20, "Pirate"},
    {30, "Brute"}, {40, "Desert Bandit"}, {55, "Desert Officer"},
    {70, "Snow Bandit"}, {80, "Snowman"}, {90, "Chief Petty Officer"},
    {100, "Sky Bandit"}, {120, "Prisoner"}, {150, "Dangerous Prisoner"},
    {175, "Toga Warrior"}, {200, "Gladiator"}, {225, "Military Soldier"},
    {250, "Military Spy"}, {275, "Fishman Soldier"}, {300, "Fishman Warrior"},
    {325, "Fishman Lord"}, {350, "Wysper"}, {375, "Thunder God"},
    {400, "Cyborg"}, {425, "Military Raider"}, {450, "Galley Pirate"},
    {475, "Galley Captain"},
}

local function questForLevel(lvl)
    local pick
    for _, q in ipairs(QUESTS) do
        if lvl >= q[1] then pick = q[2] end
    end
    return pick
end

local function startQuest()
    local h = humanoid()
    if not h then return end
    local lvl = plr.Data and plr.Data.Level.Value or 1
    local q = questForLevel(lvl)
    if q then pcall(invoke, "StartQuest", q, lvl) end
end

---------------------------------------------------------------------
-- fruits
---------------------------------------------------------------------
local FRUITS = {
    "Rocket","Spin","Chop","Spring","Bomb","Smoke","Spike","Flame","Falcon",
    "Ice","Sand","Dark","Diamond","Light","Rubber","Barrier","Ghost","Magma",
    "Door","Quake","Human: Buddha","Love","Spider","Sound","Phoenix","Rumble",
    "Paw","Gravity","Dough","Shadow","Venom","Control","Spirit","Dragon","Leopard",
    "Kitsune","Yeti","Gas","Blizzard","Creation","Portal","Mammoth","T-Rex",
}

local function isFruit(name)
    for _, f in ipairs(FRUITS) do
        if f == name or f:gsub("Human: ", "") == name then return true end
    end
    return name:find("Fruit") ~= nil
end

local function invFruit(name)
    local bp = backpack()
    if not bp then return nil end
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") and (t.Name == name or t.Name == name .. " Fruit") then return t end
    end
end

---------------------------------------------------------------------
-- UI
---------------------------------------------------------------------
local gui = new("ScreenGui", {
    Name = "KOSOFI",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 99,
}, plr:WaitForChild("PlayerGui"))

local toastHolder = new("Frame", {
    Size = UDim2.new(0, 260, 1, -40),
    Position = UDim2.new(1, -275, 0, 20),
    BackgroundTransparency = 1,
}, gui)
new("UIListLayout", {
    VerticalAlignment = Enum.VerticalAlignment.Bottom,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 8),
}, toastHolder)

local function notify(text)
    local card = new("Frame", {
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = PANEL,
        BackgroundTransparency = 0.05,
    }, toastHolder)
    corner(card, 8)
    stroke(card, ACCENT, 1)
    new("Frame", { Size = UDim2.new(0, 3, 1, -12), Position = UDim2.new(0, 6, 0, 6), BackgroundColor3 = ACCENT }, card)
    new("TextLabel", {
        Size = UDim2.new(1, -24, 1, 0), Position = UDim2.new(0, 16, 0, 0),
        BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 12,
        TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left, Text = text,
    }, card)
    task.delay(3, function()
        TweenService:Create(card, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
        task.wait(0.3)
        card:Destroy()
    end)
end

local win = new("Frame", {
    Size = UDim2.new(0, 560, 0, 360),
    Position = UDim2.new(0.5, -280, 0.5, -180),
    BackgroundColor3 = BG,
    BorderSizePixel = 0,
}, gui)
corner(win, 12)
stroke(win, STROKE, 1)

local header = new("Frame", {
    Size = UDim2.new(1, 0, 0, 42),
    BackgroundColor3 = PANEL,
    BorderSizePixel = 0,
}, win)
corner(header, 12)
new("Frame", { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 1, -14), BackgroundColor3 = PANEL, BorderSizePixel = 0 }, header)

new("Frame", { Size = UDim2.new(0, 3, 0, 22), Position = UDim2.new(0, 14, 0, 10), BackgroundColor3 = ACCENT }, header)
new("TextLabel", {
    Size = UDim2.new(0, 200, 1, 0), Position = UDim2.new(0, 24, 0, 0), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBlack, TextSize = 16, TextColor3 = TEXT,
    TextXAlignment = Enum.TextXAlignment.Left, Text = KOSOFI.Name,
}, header)
new("TextLabel", {
    Size = UDim2.new(0, 80, 1, 0), Position = UDim2.new(0, 96, 0, 1), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = ACCENT2,
    TextXAlignment = Enum.TextXAlignment.Left, Text = "v" .. KOSOFI.Version .. "  |  Sea " .. tostring(SEA),
}, header)

local close = new("TextButton", {
    Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, -36, 0, 8),
    BackgroundColor3 = Color3.fromRGB(60, 30, 40), Text = "x",
    Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = TEXT, AutoButtonColor = false,
}, header)
corner(close, 6)

local min = new("TextButton", {
    Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, -68, 0, 8),
    BackgroundColor3 = OFF, Text = "-", Font = Enum.Font.GothamBold, TextSize = 14,
    TextColor3 = TEXT, AutoButtonColor = false,
}, header)
corner(min, 6)

do
    local dragging, startPos, startInput
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            startPos = win.Position
            startInput = i.Position
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInput.InputChanged:Connect(function(i)
        if dragging then
            local d = i.Position - startInput
            win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

local tabBar = new("ScrollingFrame", {
    Size = UDim2.new(0, 132, 1, -54), Position = UDim2.new(0, 12, 0, 48),
    BackgroundColor3 = PANEL, BorderSizePixel = 0, ScrollBarThickness = 0,
    CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, win)
corner(tabBar, 8)
new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)
new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, tabBar)

local pageHolder = new("Frame", {
    Size = UDim2.new(1, -160, 1, -54), Position = UDim2.new(0, 152, 0, 48),
    BackgroundTransparency = 1,
}, win)

local pages, tabButtons = {}, {}

local function makeTab(name)
    local btn = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = BG, BackgroundTransparency = 0.4,
        Text = name, Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = MUTED,
        AutoButtonColor = false, BorderSizePixel = 0,
    }, tabBar)
    corner(btn, 6)

    local page = new("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        BorderSizePixel = 0, ScrollBarThickness = 3,
        ScrollBarImageColor3 = ACCENT, CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
    }, pageHolder)
    new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)

    pages[name] = page
    table.insert(tabButtons, btn)

    btn.MouseButton1Click:Connect(function()
        for n, p in pairs(pages) do p.Visible = (n == name) end
        for _, b in ipairs(tabButtons) do
            b.BackgroundColor3 = BG
            b.TextColor3 = MUTED
        end
        btn.BackgroundColor3 = ACCENT
        btn.TextColor3 = Color3.new(1, 1, 1)
    end)

    return page
end

local function section(page, text)
    return new("TextLabel", {
        Size = UDim2.new(1, -8, 0, 22), BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = ACCENT2,
        TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(text),
    }, page)
end

local function toggle(page, text, key, callback)
    local row = new("Frame", { Size = UDim2.new(1, -8, 0, 28), BackgroundTransparency = 1 }, page)
    new("TextLabel", {
        Size = UDim2.new(1, -52, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
        TextSize = 12, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left, Text = text,
    }, row)

    local sw = new("Frame", {
        Size = UDim2.new(0, 34, 0, 17), Position = UDim2.new(1, -34, 0.5, -8),
        BackgroundColor3 = OFF, BorderSizePixel = 0,
    }, row)
    corner(sw, 9)

    local knob = new("Frame", {
        Size = UDim2.new(0, 13, 0, 13), Position = UDim2.new(0, 2, 0.5, -6),
        BackgroundColor3 = TEXT, BorderSizePixel = 0,
    }, sw)
    corner(knob, 7)

    local click = new("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "" }, row)

    local function render(v)
        TweenService:Create(knob, TweenInfo.new(0.15), {
            Position = v and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 2, 0.5, -6),
        }):Play()
        TweenService:Create(sw, TweenInfo.new(0.15), {
            BackgroundColor3 = v and ACCENT or OFF,
        }):Play()
    end

    State[key] = State[key] or false
    render(State[key])

    click.MouseButton1Click:Connect(function()
        State[key] = not State[key]
        render(State[key])
        if callback then callback(State[key]) end
    end)
    return row
end

local function button(page, text, callback)
    local btn = new("TextButton", {
        Size = UDim2.new(1, -8, 0, 28), BackgroundColor3 = PANEL,
        Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = TEXT,
        AutoButtonColor = false, Text = text, BorderSizePixel = 0,
    }, page)
    corner(btn, 6)
    stroke(btn, STROKE, 1)
    btn.MouseEnter:Connect(function() btn.BackgroundColor3 = Color3.fromRGB(42, 42, 54) end)
    btn.MouseLeave:Connect(function() btn.BackgroundColor3 = PANEL end)
    btn.MouseButton1Click:Connect(function()
        btn.BackgroundColor3 = ACCENT
        task.delay(0.12, function() btn.BackgroundColor3 = PANEL end)
        pcall(callback)
    end)
    return btn
end

local function slider(page, text, key, minV, maxV, step)
    local row = new("Frame", { Size = UDim2.new(1, -8, 0, 38), BackgroundTransparency = 1 }, page)
    local lbl = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
        TextSize = 11, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left,
        Text = text .. ": " .. tostring(State[key]),
    }, row)
    local bar = new("Frame", {
        Size = UDim2.new(1, -8, 0, 5), Position = UDim2.new(0, 0, 0, 26),
        BackgroundColor3 = OFF, BorderSizePixel = 0,
    }, row)
    corner(bar, 3)
    local fill = new("Frame", {
        Size = UDim2.new((State[key] - minV) / (maxV - minV), 0, 1, 0),
        BackgroundColor3 = ACCENT, BorderSizePixel = 0,
    }, bar)
    corner(fill, 3)
    local hit = new("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "" }, bar)

    hit.MouseButton1Click:Connect(function()
        local mx = UserInput:GetMouseLocation().X
        local abs = bar.AbsolutePosition.X
        local pct = math.clamp((mx - abs) / bar.AbsoluteSize.X, 0, 1)
        local val = math.floor((minV + (maxV - minV) * pct) / step + 0.5) * step
        State[key] = val
        fill.Size = UDim2.new(pct, 0, 1, 0)
        lbl.Text = text .. ": " .. tostring(val)
    end)
    return row
end

local function textbox(page, placeholder, callback)
    local box = new("TextBox", {
        Size = UDim2.new(1, -8, 0, 28), BackgroundColor3 = PANEL,
        Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = TEXT,
        PlaceholderText = placeholder, PlaceholderColor3 = MUTED,
        Text = "", ClearTextOnFocus = false, BorderSizePixel = 0,
    }, page)
    corner(box, 6)
    stroke(box, STROKE, 1)
    box.FocusLost:Connect(function() pcall(callback, box.Text) end)
    return box
end

---------------------------------------------------------------------
-- pages
---------------------------------------------------------------------
local farmPage = makeTab("Farm")
section(farmPage, "Automation")
toggle(farmPage, "Auto Farm Level", "AutoFarm")
toggle(farmPage, "Auto Quest", "AutoQuest")
toggle(farmPage, "Auto Chest", "AutoChest")
toggle(farmPage, "Auto Fruit", "AutoFruit")
toggle(farmPage, "Auto Boss", "AutoBoss")
toggle(farmPage, "Bring Mobs", "BringMobs")
toggle(farmPage, "Kill Aura", "KillAura")
section(farmPage, "Range")
slider(farmPage, "Farm range", "FarmRange", 20, 400, 10)
section(farmPage, "Actions")
button(farmPage, "Teleport to Quest NPC", function()
    local q = questForLevel(plr.Data and plr.Data.Level.Value or 1)
    if not q then return notify("No quest for your level") end
    local root = findNPC(q .. " Quest Giver")
    if root then tp(root.Position) notify("Teleported to " .. q) else notify("Quest NPC not found") end
end)

---------------------------------------------------------------------
-- FRUIT page
---------------------------------------------------------------------
local fruitPage = makeTab("Fruit")
section(fruitPage, "Sniper")
new("TextLabel", {
    Size = UDim2.new(1, -8, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
    TextSize = 11, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left,
    Text = "Comma-separated fruit names, e.g. Kitsune, Leopard, Dough",
}, fruitPage)

local WANTED = {}
local wantedLabel = new("TextLabel", {
    Size = UDim2.new(1, -8, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
    TextSize = 11, TextColor3 = ACCENT2, TextXAlignment = Enum.TextXAlignment.Left,
    Text = "Watchlist: (empty)",
}, fruitPage)

textbox(fruitPage, "Type wishlist and press Enter", function(text)
    WANTED = {}
    local count = 0
    for name in text:gmatch("[^,]+") do
        name = name:match("^%s*(.-)%s*$")
        if name ~= "" then
            WANTED[name] = true
            count += 1
        end
    end
    wantedLabel.Text = count > 0 and ("Watchlist: " .. text) or "Watchlist: (empty)"
    notify(count .. " fruit(s) watched")
end)

toggle(fruitPage, "Fruit Sniper (auto buy)", "FruitSniper")
section(fruitPage, "Inventory")
toggle(fruitPage, "Auto Store Fruits", "AutoStore")
button(fruitPage, "Store All Fruits Now", function()
    local bp = backpack()
    if not bp then return end
    local n = 0
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") and isFruit(t.Name) then
            pcall(invoke, "StoreFruit", "Fruit", t.Name)
            pcall(invoke, "StoreFruit", t.Name)
            n += 1
            task.wait(0.3)
        end
    end
    notify("Stored " .. n .. " fruit(s)")
end)
button(fruitPage, "Check Dealer Stock", function()
    local ok, stock = pcall(invoke, "GetFruits")
    if not ok or type(stock) ~= "table" then return notify("Could not read stock") end
    local names = {}
    for _, f in ipairs(stock) do
        local n = type(f) == "table" and (f.Name or f[1]) or f
        if n then table.insert(names, tostring(n)) end
    end
    notify(#names > 0 and ("Stock: " .. table.concat(names, ", ")) or "Dealer empty")
end)

---------------------------------------------------------------------
-- CHARACTER page
---------------------------------------------------------------------
local charPage = makeTab("Character")
section(charPage, "Combat")
toggle(charPage, "Fast Attack", "FastAttack")
toggle(charPage, "Auto Haki", "AutoHaki")
section(charPage, "Stats")
for _, s in ipairs({ "Melee", "Defense", "Sword", "Gun", "Blox Fruit" }) do
    button(charPage, "Set stat: " .. s, function()
        State.StatTarget = s
        notify("Stat target: " .. s)
    end)
end
toggle(charPage, "Auto Allocate Stats", "AutoStats")
button(charPage, "Allocate 1 Point Now", function()
    pcall(invoke, "AddPoint", State.StatTarget, 1)
    notify("Allocated 1 point -> " .. State.StatTarget)
end)

section(charPage, "Mastery")
toggle(charPage, "Auto Mastery Farm", "AutoMastery")
new("TextLabel", {
    Size = UDim2.new(1, -8, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
    TextSize = 11, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left,
    Text = "Tool: (none selected)",
}, charPage).Name = "ToolLabel"

local toolLabel = charPage:FindFirstChild("ToolLabel")
local toolList = new("Frame", {
    Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
}, charPage)
new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, toolList)

local function refreshTools()
    for _, c in ipairs(toolList:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    local bp = backpack()
    local found = 0
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") and not isFruit(t.Name) and t.Name ~= "Special Microchip" then
                found += 1
                button(toolList, t.Name, function()
                    State.MasteryTool = t.Name
                    toolLabel.Text = "Tool: " .. t.Name
                    notify("Mastery tool: " .. t.Name)
                end)
            end
        end
    end
    if found == 0 then
        new("TextLabel", {
            Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
            TextSize = 11, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left,
            Text = "No tools in backpack",
        }, toolList)
    end
end
button(charPage, "Refresh Tool List", refreshTools)

---------------------------------------------------------------------
-- RAID page
---------------------------------------------------------------------
local raidPage = makeTab("Raid")
section(raidPage, "Chip")
local CHIPS = { "Flame", "Ice", "Quake", "Light", "Dark", "String", "Rumble", "Magma", "Human", "Bird", "Spider", "Dough" }
local chipLabel = new("TextLabel", {
    Size = UDim2.new(1, -8, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
    TextSize = 11, TextColor3 = ACCENT2, TextXAlignment = Enum.TextXAlignment.Left,
    Text = "Selected: " .. KOSOFI.Chip,
}, raidPage)
for _, chip in ipairs(CHIPS) do
    button(raidPage, "Chip: " .. chip, function()
        KOSOFI.Chip = chip
        State.Chip = chip
        chipLabel.Text = "Selected: " .. chip
    end)
end

section(raidPage, "Automation")
toggle(raidPage, "Auto Buy Chip", "AutoBuyChip")
toggle(raidPage, "Auto Raid (verified)", "AutoRaid")
toggle(raidPage, "Auto Next Island", "AutoNextIsland")
section(raidPage, "Actions")
button(raidPage, "Buy Chip Now", function()
    local sci = findNPC("Mysterious Scientist")
    if sci then tp(sci.Position) end
    task.wait(0.4)
    pcall(invoke, "Raids", "Buy", State.Chip or KOSOFI.Chip)
    notify("Buying " .. (State.Chip or KOSOFI.Chip) .. " chip")
end)
button(raidPage, "Start Raid", function()
    local raider = findNPC("Raider")
    if raider then tp(raider.Position) end
    task.wait(0.4)
    pcall(invoke, "Raids", "Start", State.Chip or KOSOFI.Chip)
    notify("Starting raid")
end)
button(raidPage, "Leave Raid", function()
    pcall(invoke, "Raids", "Leave")
    notify("Left raid")
end)

---------------------------------------------------------------------
-- V4 page
---------------------------------------------------------------------
local v4Page = makeTab("V4")
section(v4Page, "Info")
new("TextLabel", {
    Size = UDim2.new(1, -8, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
    TextSize = 11, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left,
    Text = "Sea 3 only. Stand in the trial, then enable Auto Trial.",
}, v4Page)
new("TextLabel", {
    Size = UDim2.new(1, -8, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
    TextSize = 11, TextColor3 = ACCENT2, TextXAlignment = Enum.TextXAlignment.Left,
    Text = "Race: " .. tostring(plr.Data and plr.Data.Race and plr.Data.Race.Value or "?"),
}, v4Page)
section(v4Page, "Automation")
toggle(v4Page, "Auto Trial (orbs / prompts)", "AutoTrial")
toggle(v4Page, "Auto V4 Skill", "AutoV4Skill")
section(v4Page, "Actions")
button(v4Page, "Teleport to Temple of Time", function()
    tp(Vector3.new(-1200, 900, 6500))
    notify("Teleported to temple area")
end)
button(v4Page, "Fire Nearby Prompts / Orbs", function()
    fireInteractables(80)
    notify("Fired nearby interactables")
end)
button(v4Page, "Request Trial Start", function()
    pcall(invoke, "RaceV4", "Start")
    pcall(invoke, "Trial", "Start")
    notify("Sent trial start")
end)
button(v4Page, "Awaken Race (if trial done)", function()
    pcall(invoke, "RaceV4", "Awaken")
    notify("Sent awaken request")
end)

---------------------------------------------------------------------
-- remaining pages
---------------------------------------------------------------------
local tpPage = makeTab("Teleport")
section(tpPage, "Islands")
local ISLANDS = {
    [1] = {
        ["Starter Island"] = Vector3.new(1034, 6, 132),
        ["Middle Town"]    = Vector3.new(-690, 6, 1400),
        ["Jungle"]         = Vector3.new(-1250, 6, 400),
        ["Pirate Village"] = Vector3.new(-1250, 6, 850),
        ["Desert"]         = Vector3.new(950, 6, 1650),
        ["Frozen Village"] = Vector3.new(-1300, 6, -1300),
        ["Marine Fortress"]= Vector3.new(-4880, 6, 4350),
        ["Colosseum"]      = Vector3.new(-1300, 6, 4200),
        ["Prison"]         = Vector3.new(4800, 6, 4300),
        ["Magma Village"]  = Vector3.new(-5300, 6, 850),
        ["Underwater City"]= Vector3.new(-5000, 6, -4000),
        ["Fountain City"]  = Vector3.new(5100, 6, 4000),
    },
    [2] = {
        ["Kingdom of Rose"]= Vector3.new(-620, 20, 4500),
        ["Green Zone"]     = Vector3.new(-700, 20, 3500),
        ["Graveyard"]      = Vector3.new(-2000, 20, 2500),
        ["Snow Mountain"]  = Vector3.new(200, 20, 1500),
        ["Hot and Cold"]   = Vector3.new(-3000, 20, -2000),
        ["Cursed Ship"]    = Vector3.new(950, 20, -1300),
        ["Ice Castle"]     = Vector3.new(-5300, 20, -4200),
        ["Forgotten Island"]= Vector3.new(-3000, 20, -4000),
    },
    [3] = {
        ["Port Town"]      = Vector3.new(-300, 20, 5000),
        ["Hydra Island"]   = Vector3.new(5500, 20, 1000),
        ["Great Tree"]     = Vector3.new(-1200, 300, 6500),
        ["Castle on the Sea"]= Vector3.new(-5000, 20, 3000),
        ["Haunted Castle"] = Vector3.new(-8000, 20, -4000),
        ["Sea of Treats"]  = Vector3.new(-1000, 20, -6000),
        ["Tiki Outpost"]   = Vector3.new(500, 20, -8000),
    },
}
for name, pos in pairs(ISLANDS[SEA] or {}) do
    button(tpPage, name, function()
        tp(pos)
        notify("Teleported: " .. name)
    end)
end
section(tpPage, "Utility")
button(tpPage, "Back to Spawn", function()
    local sp = workspace:FindFirstChild("SpawnLocation")
    if sp then tp(sp.Position) end
end)

local visualPage = makeTab("Visual")
section(visualPage, "ESP")
toggle(visualPage, "Player ESP", "ESP")
toggle(visualPage, "Boss ESP", "ESPBoss")
button(visualPage, "Clear ESP", function()
    for _, h in ipairs(game:GetService("Lighting"):GetChildren()) do
        if h:IsA("Highlight") and h.Name:sub(1, 5) == "KOSOFI" then h:Destroy() end
    end
    notify("ESP cleared")
end)

local miscPage = makeTab("Misc")
section(miscPage, "Utility")
toggle(miscPage, "Anti AFK", "AntiAFK")
button(miscPage, "Redeem All Codes", function()
    local codes = {
        "KITT_RESET", "Sub2UncleKizaru", "Sub2OfficialNoobie", "StrawHat", "FoxyGrandpa",
        "AXIORE", "ADMINFIGHT", "CHRISTMAS", "Tantastic", "Fudd10", "Bignews", "Sec_code",
        "TheGreatAce", "Kittgaming", "Bluxxy", "Magicbus", "Dohs_Bounty", "King_Curse",
    }
    for _, c in ipairs(codes) do
        pcall(invoke, "Redeem", c)
        task.wait(0.4)
    end
    notify("Codes redeemed")
end)
button(miscPage, "Join Team", function()
    pcall(invoke, "SetTeam", KOSOFI.JoinTeam)
    notify("Joining " .. KOSOFI.JoinTeam)
end)
button(miscPage, "Rejoin Server", function()
    TeleportSvc:Teleport(game.PlaceId, plr)
end)
toggle(miscPage, "Auto Rejoin on Kick", "AutoRejoin")
section(miscPage, "Hub")
button(miscPage, "Unload " .. KOSOFI.Name, function()
    gui:Destroy()
    getgenv().KOSOFI_LOADED = false
end)

for n, p in pairs(pages) do p.Visible = (n == "Farm") end
tabButtons[1].BackgroundColor3 = ACCENT
tabButtons[1].TextColor3 = Color3.new(1, 1, 1)

close.MouseButton1Click:Connect(function() gui.Enabled = false end)
min.MouseButton1Click:Connect(function() win.Visible = not win.Visible end)
UserInput.InputBegan:Connect(function(i, gp)
    if not gp and i.KeyCode == Enum.KeyCode.RightShift then
        win.Visible = not win.Visible
    end
end)

---------------------------------------------------------------------
-- loops
---------------------------------------------------------------------
task.spawn(function()
    while task.wait(State.TeleportDelay) do
        if State.AutoFarm then
            if State.AutoQuest then startQuest() end
            local mob = nearestEnemy()
            if mob then
                tp(mob.HumanoidRootPart.Position + Vector3.new(0, 0, 4))
                attack()
            end
        end
    end
end)

task.spawn(function()
    while task.wait(0.4) do
        if State.AutoBoss then
            if hrp() then
                for _, m in ipairs(enemies()) do
                    local h = m:FindFirstChildOfClass("Humanoid")
                    if h and h.MaxHealth >= 5000 then
                        tp(m.HumanoidRootPart.Position + Vector3.new(0, 0, 4))
                        attack()
                        break
                    end
                end
            end
        end
    end
end)

task.spawn(function()
    while task.wait(0.15) do
        if State.KillAura then
            local root = hrp()
            if root then
                for _, m in ipairs(enemies()) do
                    if (m.HumanoidRootPart.Position - root.Position).Magnitude < 40 then
                        attack()
                        break
                    end
                end
            end
        end
    end
end)

task.spawn(function()
    while task.wait(0.35) do
        local root = hrp()
        if State.BringMobs and root then
            for _, m in ipairs(enemies()) do
                if (m.HumanoidRootPart.Position - root.Position).Magnitude < 300 then
                    m.HumanoidRootPart.CFrame = root.CFrame * CFrame.new(0, 0, -6)
                end
            end
        end
    end
end)

task.spawn(function()
    while task.wait(0.6) do
        if State.AutoChest then
            for _, c in ipairs(workspace:GetChildren()) do
                if c.Name == "Chest" and c:FindFirstChild("HumanoidRootPart") then
                    tp(c.HumanoidRootPart.Position)
                    task.wait(0.4)
                end
            end
        end
    end
end)

task.spawn(function()
    while task.wait(0.6) do
        if State.AutoFruit then
            local folder = workspace:FindFirstChild("Fruits")
            if folder then
                for _, f in ipairs(folder:GetChildren()) do
                    if f:FindFirstChild("Handle") then
                        tp(f.Handle.Position)
                        task.wait(0.4)
                    end
                end
            end
        end
    end
end)

task.spawn(function()
    while task.wait(0.6) do
        if State.AutoStats then pcall(invoke, "AddPoint", State.StatTarget, 1) end
    end
end)

task.spawn(function()
    while task.wait(2) do
        if State.AutoHaki then
            pcall(invoke, "BuyHaki", "Busoshoku Haki")
            pcall(invoke, "BuyHaki", "Kenbunshoku Haki")
            local c = plr.Character
            if c then
                for _, t in ipairs(c:GetChildren()) do
                    if t:IsA("Tool") and (t.Name:find("Buso") or t.Name:find("Ken")) then
                        pcall(function() humanoid():EquipTool(t) end)
                    end
                end
            end
        end
    end
end)

-- MASTERY LOOP
task.spawn(function()
    while task.wait(0.35) do
        if State.AutoMastery then
            if State.MasteryTool then
                local c = plr.Character
                local t = c and c:FindFirstChild(State.MasteryTool)
                if not t then
                    local bp = backpack()
                    local inBag = bp and bp:FindFirstChild(State.MasteryTool)
                    if inBag then pcall(function() humanoid():EquipTool(inBag) end) end
                end
            end
            local mob = nearestEnemy(State.FarmRange)
            if mob then
                tp(mob.HumanoidRootPart.Position + Vector3.new(0, 0, 4))
                attack()
            end
        end
    end
end)

-- FRUIT SNIPER LOOP
local sniped = {}
task.spawn(function()
    while task.wait(2) do
        if State.FruitSniper and next(WANTED) then
            local ok, stock = pcall(invoke, "GetFruits")
            if ok and type(stock) == "table" then
                for _, f in ipairs(stock) do
                    local name = type(f) == "table" and (f.Name or f[1]) or f
                    name = name and tostring(name)
                    if name and WANTED[name] and not invFruit(name) and not sniped[name] then
                        sniped[name] = os.clock()
                        local dealer = findNPC("Blox Fruit Dealer") or findNPC("Blox Fruit Dealer (Cousin)")
                        if dealer then
                            tp(dealer.Position)
                            task.wait(0.6)
                            pcall(invoke, "PurchaseRawFruit", name)
                            notify("Sniped: " .. name)
                            task.wait(1)
                            if State.AutoStore then
                                pcall(invoke, "StoreFruit", "Fruit", name)
                                pcall(invoke, "StoreFruit", name)
                            end
                        end
                    end
                end
            end
            for n, t in pairs(sniped) do
                if os.clock() - t > 60 then sniped[n] = nil end
            end
        end
    end
end)

-- AUTO STORE LOOP
task.spawn(function()
    while task.wait(3) do
        if State.AutoStore then
            local bp = backpack()
            if bp then
                for _, t in ipairs(bp:GetChildren()) do
                    if t:IsA("Tool") and isFruit(t.Name) then
                        pcall(invoke, "StoreFruit", "Fruit", t.Name)
                        pcall(invoke, "StoreFruit", t.Name)
                        task.wait(0.3)
                    end
                end
            end
        end
    end
end)

-- RAID LOOP (verified with retries)
task.spawn(function()
    while task.wait(0.5) do
        if State.AutoRaid then
            local chip = State.Chip or KOSOFI.Chip
            if inRaid() then
                State.RaidAttempts = 0
                local mob = nearestEnemy(400)
                if mob then
                    tp(mob.HumanoidRootPart.Position + Vector3.new(0, 0, 4))
                    attack()
                end
                if State.AutoNextIsland then fireInteractables(60) end
            else
                if not hasChip() then
                    if State.AutoBuyChip then
                        local sci = findNPC("Mysterious Scientist")
                        if sci then
                            tp(sci.Position)
                            task.wait(0.5)
                            pcall(invoke, "Raids", "Buy", chip)
                            task.wait(1.2)
                        end
                    else
                        notify("Auto Raid on but no chip and Auto Buy is off")
                        State.AutoRaid = false
                    end
                end
                if hasChip() then
                    local raider = findNPC("Raider")
                    if raider then
                        tp(raider.Position)
                        task.wait(0.4)
                        pcall(invoke, "Raids", "Start", chip)
                        task.wait(2.5)
                        if inRaid() then
                            notify("Raid started (" .. chip .. ")")
                            State.RaidAttempts = 0
                        else
                            State.RaidAttempts += 1
                            notify("Raid start unverified (" .. State.RaidAttempts .. "/5)")
                            if State.RaidAttempts >= 5 then
                                State.RaidAttempts = 0
                                local sci = findNPC("Mysterious Scientist")
                                if sci and State.AutoBuyChip then
                                    tp(sci.Position)
                                    task.wait(0.5)
                                    pcall(invoke, "Raids", "Buy", chip)
                                    task.wait(1.2)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end)

-- V4 LOOPS
task.spawn(function()
    while task.wait(0.35) do
        if State.AutoTrial then
            fireInteractables(90)
            attack()
        end
    end
end)

task.spawn(function()
    while task.wait(1.5) do
        if State.AutoV4Skill then
            pcall(invoke, "RaceV4", "Skill", "RaceV4")
            pcall(invoke, "RaceV4", "Skill")
        end
    end
end)

-- ESP
local tracked = {}
task.spawn(function()
    while task.wait(0.8) do
        if State.ESP or State.ESPBoss then
            local list = {}
            if State.ESP then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= plr and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                        list[p.Character] = Color3.fromRGB(90, 220, 255)
                    end
                end
            end
            if State.ESPBoss then
                for _, m in ipairs(enemies()) do
                    local h = m:FindFirstChildOfClass("Humanoid")
                    if h and h.MaxHealth >= 5000 then list[m] = Color3.fromRGB(255, 90, 90) end
                end
            end
            for inst, col in pairs(list) do
                if not tracked[inst] or not tracked[inst].Parent then
                    tracked[inst] = new("Highlight", {
                        Name = "KOSOFI_ESP",
                        FillColor = col,
                        FillTransparency = 0.65,
                        OutlineColor = col,
                        DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
                    }, inst)
                end
            end
            for inst, hl in pairs(tracked) do
                if not list[inst] or not inst.Parent then
                    hl:Destroy()
                    tracked[inst] = nil
                end
            end
        elseif next(tracked) then
            for _, hl in pairs(tracked) do hl:Destroy() end
            tracked = {}
        end
    end
end)

plr.Idled:Connect(function()
    if State.AntiAFK then
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end
end)

plr.OnTeleport:Connect(function()
    if State.AutoRejoin then
        task.wait(6)
        pcall(function() TeleportSvc:Teleport(game.PlaceId, plr) end)
    end
end)

task.spawn(function()
    local ok, err = pcall(function()
        local mt = getrawmetatable(game)
        local old = mt.__namecall
        setreadonly(mt, false)
        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            if method == "Attack" and State.FastAttack and not checkcaller() then
                old(self, ...)
                old(self, ...)
                old(self, ...)
                return
            end
            return old(self, ...)
        end)
        setreadonly(mt, true)
    end)
    if not ok then notify("Fast attack hook failed: " .. tostring(err)) end
end)

---------------------------------------------------------------------
notify(KOSOFI.Name .. " v" .. KOSOFI.Version .. " loaded")
if SEA then notify("Detected Sea " .. SEA) end
if KOSOFI.JoinTeam then pcall(invoke, "SetTeam", KOSOFI.JoinTeam) end
getgenv().KOSOFI_LOADED = true
