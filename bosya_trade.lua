local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local PlayerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local URL = "https://gist.githubusercontent.com/vasek8254-prog/68f216b0963f560bb7e362b45c789f92/raw/mm2_values.json"

-- Автозагрузка барса (работает на Delta, Solara, Wave и др. без ручной установки файлов)
local BARS_ASSET_ID = ""
local BARS_IMAGE_URL = "https://i.ibb.co/8L031FN7/bars.jpg"
local BARS_LOCAL_FILE = "bosya_bars.jpg"

local old = PlayerGui:FindFirstChild("MM2BarsByBosya")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "MM2BarsByBosya"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = PlayerGui

-- Универсальный HTTP-запрос
local function httpGetBytes(targetUrl)
    local req = request or http_request or (syn and syn.request)
    if req then
        local ok, res = pcall(function() return req({ Url = targetUrl, Method = "GET" }) end)
        if ok and res and res.Body and #res.Body > 0 then
            return res.Body
        end
    end
    local ok, res = pcall(function() return game:HttpGet(targetUrl) end)
    if ok and res and #res > 0 then
        return res
    end
    return nil
end

-- Загрузка картинки: rbxassetid -> локальный файл -> автоскачивание по URL
local function resolveBarsAsset()
    if BARS_ASSET_ID ~= "" then
        return BARS_ASSET_ID
    end

    if getcustomasset and isfile then
        for _, fname in ipairs({BARS_LOCAL_FILE, "bars.png", "bars.jpg", "bars.jpeg"}) do
            if isfile(fname) then
                local ok, asset = pcall(function() return getcustomasset(fname) end)
                if ok and asset then return asset end
            end
        end

        if BARS_IMAGE_URL ~= "" and writefile then
            local imgData = httpGetBytes(BARS_IMAGE_URL)
            if imgData then
                local okWrite = pcall(function() writefile(BARS_LOCAL_FILE, imgData) end)
                if okWrite then
                    local okAsset, asset = pcall(function() return getcustomasset(BARS_LOCAL_FILE) end)
                    if okAsset and asset then return asset end
                end
            end
        end
    end

    return nil
end

-- Перетаскивание (мышка на ПК + палец на телефоне/планшете)
local function makeDraggable(frame)
    local dragging = false
    local dragStart, startPos

    frame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- ==========================================
-- 1. ЭКРАН ЗАГРУЗКИ (By Bosya)
-- ==========================================
local loadBg = Instance.new("Frame")
loadBg.Size = UDim2.new(0, 300, 0, 200)
loadBg.Position = UDim2.new(0.5, -150, 0.5, -100)
loadBg.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
loadBg.BackgroundTransparency = 0.08
loadBg.Parent = gui
Instance.new("UICorner", loadBg).CornerRadius = UDim.new(0, 16)

local loadStroke = Instance.new("UIStroke", loadBg)
loadStroke.Color = Color3.fromRGB(120, 160, 195)
loadStroke.Thickness = 1.2
loadStroke.Transparency = 0.4

local loadImg = Instance.new("ImageLabel")
loadImg.Size = UDim2.new(0, 86, 0, 86)
loadImg.Position = UDim2.new(0.5, -43, 0, 14)
loadImg.BackgroundTransparency = 1
loadImg.ScaleType = Enum.ScaleType.Crop
loadImg.Image = ""
loadImg.Parent = loadBg
Instance.new("UICorner", loadImg).CornerRadius = UDim.new(0, 14)

local loadFallback = Instance.new("TextLabel", loadImg)
loadFallback.Size = UDim2.new(1, 0, 1, 0)
loadFallback.BackgroundTransparency = 1
loadFallback.Text = "🐾"
loadFallback.TextSize = 42

local loadTitle = Instance.new("TextLabel")
loadTitle.Size = UDim2.new(1, -20, 0, 24)
loadTitle.Position = UDim2.new(0, 10, 0, 110)
loadTitle.BackgroundTransparency = 1
loadTitle.Text = "Загрузка трейд скрипта By Bosya"
loadTitle.TextColor3 = Color3.fromRGB(230, 235, 242)
loadTitle.Font = Enum.Font.GothamBold
loadTitle.TextSize = 14
loadTitle.Parent = loadBg

local loadSub = Instance.new("TextLabel")
loadSub.Size = UDim2.new(1, -20, 0, 18)
loadSub.Position = UDim2.new(0, 10, 0, 136)
loadSub.BackgroundTransparency = 1
loadSub.Text = "Подготавливаю интерфейс..."
loadSub.TextColor3 = Color3.fromRGB(155, 165, 180)
loadSub.Font = Enum.Font.Gotham
loadSub.TextSize = 12
loadSub.Parent = loadBg

local barTrack = Instance.new("Frame")
barTrack.Size = UDim2.new(1, -44, 0, 7)
barTrack.Position = UDim2.new(0, 22, 0, 168)
barTrack.BackgroundColor3 = Color3.fromRGB(36, 38, 48)
barTrack.Parent = loadBg
Instance.new("UICorner", barTrack).CornerRadius = UDim.new(1, 0)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0.05, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(115, 185, 225)
barFill.Parent = barTrack
Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

local function setProgress(p, text)
    if text then loadSub.Text = text end
    TweenService:Create(
        barFill,
        TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = UDim2.new(math.clamp(p, 0, 1), 0, 1, 0) }
    ):Play()
end

-- ==========================================
-- 2. ЛОГИКА ЦЕН, ЧИСЕЛ И ТРЕНДОВ
-- ==========================================
local values = {}
local badges = {}
local hookedElements = {}
local shown = false
local thinkToken = 0
local lastTriggerTime = 0
local currentDevice = "PC"

local PRESETS = {
    PC = {
        btnSize = UDim2.new(0, 165, 0, 32),
        btnPos = UDim2.new(0.5, -82, 0, 12),
        btnTextSize = 13,
        tradeSize = UDim2.new(0, 310, 0, 56),
        tradePos = UDim2.new(0.5, -155, 0, 52),
        tradeSubSize = 12,
        tradeMainSize = 13,
        barsSize = 84,
        barsPos = UDim2.new(0.5, -42, 0.5, -42),
        bubbleW = 235,
        bubbleH = 74,
        bubbleTitleSize = 13,
        bubbleTextSize = 12,
        badgeH = 18,
        badgeTextSize = 11
    },
    Tablet = {
        btnSize = UDim2.new(0, 185, 0, 38),
        btnPos = UDim2.new(0.5, -92, 0, 14),
        btnTextSize = 14,
        tradeSize = UDim2.new(0, 300, 0, 58),
        tradePos = UDim2.new(0.5, -150, 0, 58),
        tradeSubSize = 12,
        tradeMainSize = 14,
        barsSize = 76,
        barsPos = UDim2.new(0.5, -38, 0.5, -38),
        bubbleW = 225,
        bubbleH = 74,
        bubbleTitleSize = 13,
        bubbleTextSize = 12,
        badgeH = 19,
        badgeTextSize = 11
    },
    Phone = {
        btnSize = UDim2.new(0, 138, 0, 30),
        btnPos = UDim2.new(0.5, -69, 0, 6),
        btnTextSize = 11,
        tradeSize = UDim2.new(0, 236, 0, 48),
        tradePos = UDim2.new(0.5, -118, 0, 40),
        tradeSubSize = 10,
        tradeMainSize = 11,
        barsSize = 60,
        barsPos = UDim2.new(0.5, -30, 0.5, -30),
        bubbleW = 190,
        bubbleH = 66,
        bubbleTitleSize = 11,
        bubbleTextSize = 10,
        badgeH = 15,
        badgeTextSize = 9
    }
}

local function convertTierToValue(raw)
    local s = tostring(raw)
    local low = string.lower(s)
    if string.find(low, "t%d") or string.find(low, "common") or string.find(low, "rare") or string.find(low, "legend") then
        local mult = tonumber(string.match(low, "x?(%d+)")) or 1
        local base = 0.05
        if string.find(low, "uncommon") then base = 0.15
        elseif string.find(low, "rare") then base = 0.35
        elseif string.find(low, "legend") then base = 0.6 end
        local res = math.floor((mult * base) * 10 + 0.5) / 10
        if res < 0.1 then res = 0.1 end
        return tostring(res)
    end
    return s
end

local function parseNumValue(str)
    local clean = string.lower(tostring(str or "")):gsub(",", ""):gsub("%s+", "")
    local mult = 1
    if string.sub(clean, -1) == "k" then
        mult = 1000
        clean = string.sub(clean, 1, -2)
    elseif string.sub(clean, -1) == "m" then
        mult = 1000000
        clean = string.sub(clean, 1, -2)
    end
    local n = tonumber(string.match(clean, "%d+%.?%d*"))
    return n and (n * mult) or 0
end

local function formatNum(n)
    n = math.floor(n * 10 + 0.5) / 10
    if n == math.floor(n) then return tostring(math.floor(n)) end
    return tostring(n)
end

local function getTrendInfo(stab)
    local low = string.lower(tostring(stab or ""))
    if string.find(low, "rising") or string.find(low, "doing well") or string.find(low, "improv") or string.find(low, "overpaid") or string.find(low, "hype") then
        return "НЕ падает! Растёт — выгодно брать.", Color3.fromRGB(115, 195, 145), "▲"
    elseif string.find(low, "drop") or string.find(low, "decreas") or string.find(low, "reced") or string.find(low, "underpaid") then
        return "Да, ПАДАЕТ в цене! Лучше не брать.", Color3.fromRGB(205, 115, 120), "▼"
    elseif string.find(low, "fluctuat") then
        return "Скачет то вверх, то вниз — осторожно.", Color3.fromRGB(205, 175, 110), "~"
    elseif string.find(low, "stable") then
        return "НЕ падает — держится стабильно.", Color3.fromRGB(130, 165, 195), "•"
    else
        return "Нет данных о росте (обнови базу).", Color3.fromRGB(145, 150, 165), ""
    end
end

local function loadValues()
    setProgress(0.4, "Загружаю цены и тренды...")
    local body = httpGetBytes(URL)
    if not body then return false end

    setProgress(0.78, "Обрабатываю предметы...")
    local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not ok or type(data) ~= "table" then return false end

    local count = 0
    for k, item in pairs(data) do
        local clean = string.lower((tostring(k):gsub("^%s*(.-)%s*$", "%1")))
        local vStr = (type(item) == "table") and convertTierToValue(item.v or "0") or convertTierToValue(item)
        local sStr = (type(item) == "table") and tostring(item.s or "Unknown") or "Unknown"

        values[clean] = {
            name = tostring(k),
            v = vStr,
            num = parseNumValue(vStr),
            s = sStr
        }
        count = count + 1
    end
    setProgress(1, "Готово! Предметов: " .. tostring(count))
    return true
end

local function lookupItem(rawText)
    if not rawText then return nil end
    local key = string.lower((tostring(rawText):gsub("^%s*(.-)%s*$", "%1")))
    if #key < 2 or #key > 40 then return nil end

    if values[key] then return values[key] end

    local bestMatch = nil
    for k, info in pairs(values) do
        if string.sub(k, 1, #key + 2) == (key .. " (") then
            if not bestMatch or #k < #bestMatch.name then
                bestMatch = info
            end
        end
    end
    return bestMatch
end

local function isVisibleInTree(obj, stopAt)
    local curr = obj
    while curr and curr ~= stopAt and not curr:IsA("ScreenGui") do
        if curr:IsA("GuiObject") and not curr.Visible then
            return false
        end
        curr = curr.Parent
    end
    return true
end

local function findCard(obj)
    local curr = obj
    for _ = 1, 5 do
        if not curr or curr:IsA("ScreenGui") then break end
        if curr:IsA("Frame") or curr:IsA("ImageButton") or curr:IsA("TextButton") then
            local sz = curr.AbsoluteSize
            if sz.X >= 42 and sz.X <= 230 and sz.Y >= 42 and sz.Y <= 230 then
                return curr
            end
        end
        curr = curr.Parent
    end
    return nil
end

local function readCurrentItemFromCard(card)
    for _, d in ipairs(card:GetDescendants()) do
        if d:IsA("TextLabel") and d.Name ~= "MM2ValBadge" and d.Visible then
            local txt = d.Text
            if #txt >= 2 and #txt <= 40 and not string.match(txt, "^%s*[xX]%d+%s*$") then
                local info = lookupItem(txt)
                if info then return info end
            end
        end
    end
    return nil
end

local function getCardMultiplier(card)
    for _, d in ipairs(card:GetDescendants()) do
        if d:IsA("TextLabel") and d.Name ~= "MM2ValBadge" and d.Visible then
            local qty = string.match(d.Text, "^%s*[xX](%d+)%s*$")
            if qty then
                local n = tonumber(qty)
                if n and n > 1 then return n end
            end
        end
    end
    return 1
end

local function clearBadges()
    for i = 1, #badges do
        if badges[i] and badges[i].Parent then
            badges[i]:Destroy()
        end
    end
    badges = {}
end

-- ==========================================
-- 3. ОСНОВНОЙ ИНТЕРФЕЙС
-- ==========================================
local toggleBtn = Instance.new("TextButton")
toggleBtn.BackgroundColor3 = Color3.fromRGB(22, 24, 32)
toggleBtn.BackgroundTransparency = 0.1
toggleBtn.TextColor3 = Color3.fromRGB(210, 215, 225)
toggleBtn.Font = Enum.Font.GothamSemibold
toggleBtn.Text = "Валью: ВЫКЛ"
toggleBtn.Visible = false
toggleBtn.Parent = gui
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 10)
makeDraggable(toggleBtn)

local toggleStroke = Instance.new("UIStroke", toggleBtn)
toggleStroke.Color = Color3.fromRGB(80, 85, 105)
toggleStroke.Thickness = 1.2

local tradePanel = Instance.new("Frame")
tradePanel.BackgroundColor3 = Color3.fromRGB(20, 22, 29)
tradePanel.BackgroundTransparency = 0.1
tradePanel.Visible = false
tradePanel.Parent = gui
Instance.new("UICorner", tradePanel).CornerRadius = UDim.new(0, 12)
makeDraggable(tradePanel)

local tradeStroke = Instance.new("UIStroke", tradePanel)
tradeStroke.Color = Color3.fromRGB(95, 105, 125)
tradeStroke.Thickness = 1.2

local tradeSums = Instance.new("TextLabel")
tradeSums.Size = UDim2.new(1, -12, 0.45, 0)
tradeSums.Position = UDim2.new(0, 6, 0, 4)
tradeSums.BackgroundTransparency = 1
tradeSums.Text = "Ты отдаёшь: 0 • Тебе дают: 0"
tradeSums.TextColor3 = Color3.fromRGB(185, 195, 210)
tradeSums.Font = Enum.Font.GothamMedium
tradeSums.Parent = tradePanel

local tradeVerdict = Instance.new("TextLabel")
tradeVerdict.Size = UDim2.new(1, -12, 0.5, 0)
tradeVerdict.Position = UDim2.new(0, 6, 0.46, 0)
tradeVerdict.BackgroundTransparency = 1
tradeVerdict.Text = "Добавь предметы в трейд"
tradeVerdict.TextColor3 = Color3.fromRGB(215, 220, 230)
tradeVerdict.Font = Enum.Font.GothamBold
tradeVerdict.Parent = tradePanel

-- Барс по центру БЕЗ рамки
local barsBtn = Instance.new("ImageButton")
barsBtn.Name = "BarsCharacter"
barsBtn.BackgroundTransparency = 1
barsBtn.BorderSizePixel = 0
barsBtn.Image = ""
barsBtn.ScaleType = Enum.ScaleType.Crop
barsBtn.Visible = false
barsBtn.Parent = gui
Instance.new("UICorner", barsBtn).CornerRadius = UDim.new(0, 16)
makeDraggable(barsBtn)

local barsFallback = Instance.new("TextLabel", barsBtn)
barsFallback.Size = UDim2.new(1, 0, 1, 0)
barsFallback.BackgroundTransparency = 1
barsFallback.Text = "🐾"
barsFallback.TextSize = 38

local bubble = Instance.new("Frame")
bubble.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
bubble.BackgroundTransparency = 0.08
bubble.Visible = false
bubble.ZIndex = 60
bubble.Parent = barsBtn
Instance.new("UICorner", bubble).CornerRadius = UDim.new(0, 12)

local bubbleStroke = Instance.new("UIStroke", bubble)
bubbleStroke.Color = Color3.fromRGB(115, 160, 195)
bubbleStroke.Thickness = 1.2

local bubbleTitle = Instance.new("TextLabel")
bubbleTitle.Size = UDim2.new(1, -14, 0, 18)
bubbleTitle.Position = UDim2.new(0, 7, 0, 5)
bubbleTitle.BackgroundTransparency = 1
bubbleTitle.Text = "Барс"
bubbleTitle.TextColor3 = Color3.fromRGB(225, 230, 240)
bubbleTitle.Font = Enum.Font.GothamBold
bubbleTitle.TextXAlignment = Enum.TextXAlignment.Left
bubbleTitle.ZIndex = 61
bubbleTitle.Parent = bubble

local bubbleText = Instance.new("TextLabel")
bubbleText.Size = UDim2.new(1, -14, 1, -26)
bubbleText.Position = UDim2.new(0, 7, 0, 24)
bubbleText.BackgroundTransparency = 1
bubbleText.Text = ""
bubbleText.TextColor3 = Color3.fromRGB(190, 200, 215)
bubbleText.Font = Enum.Font.Gotham
bubbleText.TextWrapped = true
bubbleText.TextXAlignment = Enum.TextXAlignment.Left
bubbleText.TextYAlignment = Enum.TextYAlignment.Top
bubbleText.ZIndex = 61
bubbleText.Parent = bubble

local function applyDeviceLayout(device)
    currentDevice = device
    local p = PRESETS[device] or PRESETS.PC

    toggleBtn.Size = p.btnSize
    toggleBtn.Position = p.btnPos
    toggleBtn.TextSize = p.btnTextSize

    tradePanel.Size = p.tradeSize
    tradePanel.Position = p.tradePos
    tradeSums.TextSize = p.tradeSubSize
    tradeVerdict.TextSize = p.tradeMainSize

    barsBtn.Size = UDim2.new(0, p.barsSize, 0, p.barsSize)
    barsBtn.Position = p.barsPos

    bubble.Size = UDim2.new(0, p.bubbleW, 0, p.bubbleH)
    bubble.Position = UDim2.new(0.5, -math.floor(p.bubbleW / 2), 0, -(p.bubbleH + 8))
    bubbleTitle.TextSize = p.bubbleTitleSize
    bubbleText.TextSize = p.bubbleTextSize
end

-- ==========================================
-- 4. РЕАКЦИЯ БАРСА ПО КЛИКУ НА КАРТИНКУ ИЛИ НАЗВАНИЕ
-- ==========================================
local function barsRespondToItem(info)
    local now = os.clock()
    if now - lastTriggerTime < 0.12 then return end
    lastTriggerTime = now

    thinkToken = thinkToken + 1
    local myToken = thinkToken

    local p = PRESETS[currentDevice] or PRESETS.PC
    local baseSz = p.barsSize
    bubble.Visible = true

    TweenService:Create(barsBtn, TweenInfo.new(0.1), { Size = UDim2.new(0, baseSz + 5, 0, baseSz + 5) }):Play()
    task.wait(0.1)
    if thinkToken ~= myToken then return end
    TweenService:Create(barsBtn, TweenInfo.new(0.1), { Size = UDim2.new(0, baseSz, 0, baseSz) }):Play()

    bubbleStroke.Color = Color3.fromRGB(140, 150, 175)
    bubbleTitle.Text = info.name
    bubbleText.TextColor3 = Color3.fromRGB(190, 200, 215)

    local dots = {"🤔 Думаю.", "🤔 Думаю..", "🤔 Думаю..."}
    for i = 1, 3 do
        if thinkToken ~= myToken then return end
        bubbleText.Text = dots[i]
        TweenService:Create(barsBtn, TweenInfo.new(0.1), { Rotation = (i % 2 == 0 and -5 or 5) }):Play()
        task.wait(0.16)
    end
    if thinkToken ~= myToken then return end
    TweenService:Create(barsBtn, TweenInfo.new(0.12), { Rotation = 0 }):Play()

    local trendText, trendColor = getTrendInfo(info.s)
    bubbleTitle.Text = info.name .. " • " .. info.v
    bubbleText.Text = trendText
    bubbleText.TextColor3 = trendColor
    bubbleStroke.Color = trendColor
end

UserInputService.InputBegan:Connect(function(input)
    if not shown then return end
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end

    local pos = input.Position
    local hitObjects = PlayerGui:GetGuiObjectsAtPosition(pos.X, pos.Y)

    for _, obj in ipairs(hitObjects) do
        if obj:IsDescendantOf(gui) then
            return
        end
    end

    local checked = {}
    for _, obj in ipairs(hitObjects) do
        local card = findCard(obj)
        if card and not checked[card] then
            checked[card] = true
            local freshInfo = readCurrentItemFromCard(card)
            if freshInfo then
                task.spawn(barsRespondToItem, freshInfo)
                return
            end
        end
    end
end)

barsBtn.MouseButton1Click:Connect(function()
    bubble.Visible = not bubble.Visible
    if bubble.Visible and bubbleText.Text == "" then
        bubbleTitle.Text = "Барс-трейдер"
        bubbleText.Text = "Нажми на картинку или название любого оружия — я скажу, падает оно или нет!"
        bubbleText.TextColor3 = Color3.fromRGB(190, 200, 215)
        bubbleStroke.Color = Color3.fromRGB(115, 160, 195)
    end
end)

-- ==========================================
-- 5. ПЛАШКИ ВАЛЮТ И ПРИВЯЗКА КЛИКА К КАРТОЧКЕ
-- ==========================================
local function hookCardClicks(card)
    local targets = { card }
    for _, d in ipairs(card:GetDescendants()) do
        if d:IsA("GuiButton") or d:IsA("ImageLabel") then
            table.insert(targets, d)
        end
    end

    for _, elem in ipairs(targets) do
        if not hookedElements[elem] then
            hookedElements[elem] = true
            elem.InputBegan:Connect(function(input)
                if not shown then return end
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    local freshInfo = readCurrentItemFromCard(card)
                    if freshInfo then
                        task.spawn(barsRespondToItem, freshInfo)
                    end
                end
            end)
        end
    end
end

local function attachOrUpdateBadge(card, info)
    local p = PRESETS[currentDevice] or PRESETS.PC
    local _, trendColor, arrow = getTrendInfo(info.s)
    local displayStr = (arrow ~= "" and (arrow .. " " .. info.v) or info.v)

    hookCardClicks(card)

    local existing = card:FindFirstChild("MM2ValBadge")
    if existing then
        if existing.Text ~= displayStr then
            existing.Text = displayStr
            local st = existing:FindFirstChildOfClass("UIStroke")
            if st then st.Color = trendColor end
        end
        return false
    end

    local badge = Instance.new("TextLabel")
    badge.Name = "MM2ValBadge"
    badge.Size = UDim2.new(0, 0, 0, p.badgeH)
    badge.AutomaticSize = Enum.AutomaticSize.X
    badge.Position = UDim2.new(0, 4, 0, 4)
    badge.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
    badge.BackgroundTransparency = 0.25
    badge.TextColor3 = Color3.fromRGB(200, 208, 220)
    badge.Font = Enum.Font.GothamSemibold
    badge.TextSize = p.badgeTextSize
    badge.Text = displayStr
    badge.ZIndex = 50
    badge.Active = false
    badge.Parent = card

    local pad = Instance.new("UIPadding", badge)
    pad.PaddingLeft = UDim.new(0, 5)
    pad.PaddingRight = UDim.new(0, 5)
    Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 5)

    local bStroke = Instance.new("UIStroke", badge)
    bStroke.Color = trendColor
    bStroke.Thickness = 1
    bStroke.Transparency = 0.35
    bStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

    table.insert(badges, badge)
    return true
end

local function scan(clearFirst)
    if clearFirst then clearBadges() end
    local foundCount = 0
    local seenCards = {}

    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Name ~= "MM2ValBadge" and obj.Visible then
            local txt = obj.Text
            if #txt >= 2 and #txt <= 40 then
                local info = lookupItem(txt)
                if info then
                    local card = findCard(obj.Parent)
                    if card and not seenCards[card] then
                        seenCards[card] = true
                        attachOrUpdateBadge(card, info)
                        foundCount = foundCount + 1
                    end
                end
            end
        end
    end

    return foundCount
end

-- ==========================================
-- 6. АВТОПОДСЧЁТ ТРЕЙДА (ПЕРЕПЛАЧИВАЕШЬ ИЛИ НЕТ)
-- ==========================================
local function findActiveTradeContainer()
    for _, g in ipairs(PlayerGui:GetChildren()) do
        if g:IsA("ScreenGui") and g.Enabled and string.find(string.lower(g.Name), "trade") then
            local container = g:FindFirstChild("Container")
            if container and container:IsA("GuiObject") and container.Visible then
                return container
            end
            for _, child in ipairs(g:GetChildren()) do
                if child:IsA("GuiObject") and child.Visible and child.AbsoluteSize.X > 220 then
                    return child
                end
            end
        end
    end
    return nil
end

local function sumOfferSide(rootObj)
    local total = 0
    local visited = {}
    for _, obj in ipairs(rootObj:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Name ~= "MM2ValBadge" and isVisibleInTree(obj, rootObj) then
            local info = lookupItem(obj.Text)
            if info then
                local card = findCard(obj.Parent) or obj.Parent
                if card and not visited[card] then
                    visited[card] = true
                    local mult = getCardMultiplier(card)
                    total = total + (info.num * mult)
                    if shown then
                        attachOrUpdateBadge(card, info)
                    end
                end
            end
        end
    end
    return total
end

local function updateTradePanel()
    local container = findActiveTradeContainer()
    if not container then
        tradePanel.Visible = false
        return
    end

    tradePanel.Visible = true

    local yourOffer, theirOffer = nil, nil
    for _, d in ipairs(container:GetDescendants()) do
        local low = string.lower(d.Name)
        if not yourOffer and string.find(low, "youroffer") then
            yourOffer = d
        elseif not theirOffer and string.find(low, "theiroffer") then
            theirOffer = d
        end
    end

    local yourTotal, theirTotal = 0, 0
    if yourOffer and theirOffer then
        yourTotal = sumOfferSide(yourOffer)
        theirTotal = sumOfferSide(theirOffer)
    else
        local centerX = container.AbsolutePosition.X + (container.AbsoluteSize.X / 2)
        local visited = {}
        for _, obj in ipairs(container:GetDescendants()) do
            if obj:IsA("TextLabel") and obj.Name ~= "MM2ValBadge" and isVisibleInTree(obj, container) then
                local info = lookupItem(obj.Text)
                if info then
                    local card = findCard(obj.Parent)
                    if card and not visited[card] then
                        visited[card] = true
                        local mult = getCardMultiplier(card)
                        local cardCenterX = card.AbsolutePosition.X + (card.AbsoluteSize.X / 2)
                        if cardCenterX < centerX then
                            yourTotal = yourTotal + (info.num * mult)
                        else
                            theirTotal = theirTotal + (info.num * mult)
                        end
                        if shown then
                            attachOrUpdateBadge(card, info)
                        end
                    end
                end
            end
        end
    end

    tradeSums.Text = "Ты отдаёшь: " .. formatNum(yourTotal) .. " • Тебе дают: " .. formatNum(theirTotal)

    local diff = theirTotal - yourTotal
    if yourTotal == 0 and theirTotal == 0 then
        tradeVerdict.Text = "Добавь предметы в трейд"
        tradeVerdict.TextColor3 = Color3.fromRGB(185, 195, 210)
        tradeStroke.Color = Color3.fromRGB(90, 100, 120)
    elseif math.abs(diff) < 0.05 then
        tradeVerdict.Text = "Равный трейд (без переплаты)"
        tradeVerdict.TextColor3 = Color3.fromRGB(135, 185, 220)
        tradeStroke.Color = Color3.fromRGB(115, 160, 195)
    elseif diff < 0 then
        tradeVerdict.Text = "Ты переплачиваешь на " .. formatNum(math.abs(diff))
        tradeVerdict.TextColor3 = Color3.fromRGB(220, 125, 130)
        tradeStroke.Color = Color3.fromRGB(195, 105, 110)
    else
        tradeVerdict.Text = "Ты в плюсе на +" .. formatNum(diff) .. " (выгодно)"
        tradeVerdict.TextColor3 = Color3.fromRGB(125, 205, 155)
        tradeStroke.Color = Color3.fromRGB(105, 180, 135)
    end
end

toggleBtn.MouseButton1Click:Connect(function()
    shown = not shown
    if shown then
        local count = scan(true)
        toggleBtn.Text = "Валью: " .. tostring(count) .. " (Скрыть)"
        toggleBtn.TextColor3 = Color3.fromRGB(135, 205, 160)
        toggleStroke.Color = Color3.fromRGB(105, 175, 130)
    else
        clearBadges()
        bubble.Visible = false
        toggleBtn.Text = "Валью: ВЫКЛ"
        toggleBtn.TextColor3 = Color3.fromRGB(210, 215, 225)
        toggleStroke.Color = Color3.fromRGB(80, 85, 105)
    end
end)

-- ==========================================
-- 7. ОКНО ВЫБОРА УСТРОЙСТВА (ПК / ТЕЛЕФОН / ПЛАНШЕТ)
-- ==========================================
local function showDeviceSelector()
    local devFrame = Instance.new("Frame")
    devFrame.Size = UDim2.new(0, 300, 0, 165)
    devFrame.Position = UDim2.new(0.5, -150, 0.5, -82)
    devFrame.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
    devFrame.BackgroundTransparency = 0.06
    devFrame.Parent = gui
    Instance.new("UICorner", devFrame).CornerRadius = UDim.new(0, 16)

    local st = Instance.new("UIStroke", devFrame)
    st.Color = Color3.fromRGB(115, 160, 195)
    st.Thickness = 1.2
    st.Transparency = 0.35

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -20, 0, 26)
    title.Position = UDim2.new(0, 10, 0, 14)
    title.BackgroundTransparency = 1
    title.Text = "С чего ты играешь?"
    title.TextColor3 = Color3.fromRGB(230, 235, 242)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 15
    title.Parent = devFrame

    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -20, 0, 18)
    sub.Position = UDim2.new(0, 10, 0, 40)
    sub.BackgroundTransparency = 1
    sub.Text = "Подстрою кнопки и барса под экран"
    sub.TextColor3 = Color3.fromRGB(155, 165, 180)
    sub.Font = Enum.Font.Gotham
    sub.TextSize = 12
    sub.Parent = devFrame

    local options = {
        { id = "PC",     label = "💻 ПК",      x = 14 },
        { id = "Phone",  label = "📱 Телефон", x = 108 },
        { id = "Tablet", label = "📟 Планшет", x = 202 }
    }

    for _, opt in ipairs(options) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 84, 0, 74)
        b.Position = UDim2.new(0, opt.x, 0, 72)
        b.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
        b.TextColor3 = Color3.fromRGB(225, 230, 240)
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = 12
        b.Text = opt.label
        b.Parent = devFrame
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)

        local bs = Instance.new("UIStroke", b)
        bs.Color = Color3.fromRGB(85, 95, 115)
        bs.Thickness = 1.1

        b.MouseButton1Click:Connect(function()
            applyDeviceLayout(opt.id)
            devFrame:Destroy()
            toggleBtn.Visible = true
            barsBtn.Visible = true
        end)
    end
end

-- ==========================================
-- 8. ЗАПУСК ЗАГРУЗКИ И ФОНОВОЕ ОБНОВЛЕНИЕ
-- ==========================================
task.spawn(function()
    setProgress(0.18, "Загружаю барса...")
    local barsAsset = resolveBarsAsset()
    if barsAsset then
        loadImg.Image = barsAsset
        barsBtn.Image = barsAsset
        loadFallback.Visible = false
        barsFallback.Visible = false
    end

    local ok = loadValues()
    if not ok then
        loadSub.Text = "Ошибка загрузки базы!"
        loadSub.TextColor3 = Color3.fromRGB(210, 115, 120)
        task.wait(1.8)
    else
        task.wait(0.6)
    end

    TweenService:Create(loadBg, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
    TweenService:Create(loadStroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
    TweenService:Create(loadImg, TweenInfo.new(0.3), { ImageTransparency = 1 }):Play()
    TweenService:Create(loadFallback, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
    TweenService:Create(loadTitle, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
    TweenService:Create(loadSub, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
    TweenService:Create(barTrack, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
    TweenService:Create(barFill, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
    task.wait(0.35)
    loadBg:Destroy()

    showDeviceSelector()

    local tickCounter = 0
    while gui.Parent do
        pcall(updateTradePanel)
        tickCounter = tickCounter + 1
        if shown and tickCounter % 3 == 0 then
            pcall(scan, false)
        end
        task.wait(0.5)
    end
end)