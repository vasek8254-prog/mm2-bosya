local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local VALUES_URL = "https://gist.githubusercontent.com/vasek8254-prog/68f216b0963f560bb7e362b45c789f92/raw/mm2_values.json"
local BARS_IMAGE_URL = "https://i.ibb.co/8L031FN7/bars.jpg"
local BARS_LOCAL_FILE = "bosya_bars_big.jpg"

local existingGui = PlayerGui:FindFirstChild("BosyaMM2CleanUI")
if existingGui then
    existingGui:Destroy()
end

local THEME = {
    BgMain = Color3.fromRGB(20, 22, 27),
    BgCard = Color3.fromRGB(29, 32, 39),
    BgHeader = Color3.fromRGB(25, 28, 34),
    BgButton = Color3.fromRGB(38, 42, 51),
    BgButtonActive = Color3.fromRGB(62, 72, 88),
    Border = Color3.fromRGB(54, 60, 72),
    TextMain = Color3.fromRGB(238, 241, 246),
    TextMuted = Color3.fromRGB(158, 166, 178),
    Accent = Color3.fromRGB(110, 145, 185),
    Plus = Color3.fromRGB(115, 190, 135),
    Minus = Color3.fromRGB(210, 110, 115),
    Neutral = Color3.fromRGB(185, 190, 200)
}

local CURRENCY_RATES = {
    VAL = 1,
    R = 1.25,
    G = 0.85,
    B = 1.10
}

local CURRENCY_ORDER = { "VAL", "R", "G", "B" }

local state = {
    device = nil, -- "PC" | "Phone" | "Tablet"
    currencies = { VAL = true, R = false, G = false, B = false },
    items = {},
    barsReplies = {
        "Барс смотрит за сделкой. Проверь спрос перед обменом.",
        "Похоже на ровный трейд — смотри на динамику предмета.",
        "Не спеши отдавать редкое за проседающий предмет.",
        "Если дают оверпей в хороших предметах — можно брать.",
        "Кликни по любой карточке, чтобы добавить в трейд и чекнуть тренд."
    }
}

local function httpFetch(url)
    local req = request or http_request or (syn and syn.request)
    if req then
        local ok, res = pcall(function()
            return req({ Url = url, Method = "GET" })
        end)
        if ok and res and type(res.Body) == "string" and #res.Body > 0 then
            return res.Body
        end
    end
    local ok, res = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and type(res) == "string" and #res > 0 then
        return res
    end
    return nil
end

local function getBarsImage()
    if isfile and readfile and writefile and getcustomasset then
        if not isfile(BARS_LOCAL_FILE) then
            local raw = httpFetch(BARS_IMAGE_URL)
            if raw then
                pcall(function()
                    writefile(BARS_LOCAL_FILE, raw)
                end)
            end
        end
        if isfile(BARS_LOCAL_FILE) then
            local ok, asset = pcall(function()
                return getcustomasset(BARS_LOCAL_FILE)
            end)
            if ok and asset then
                return asset
            end
        end
    end
    return BARS_IMAGE_URL
end

local function normalizeItems(decoded)
    local list = {}
    local sourceTable = decoded
    if type(decoded) == "table" and type(decoded.items) == "table" then
        sourceTable = decoded.items
    end

    if type(sourceTable) == "table" then
        for k, v in pairs(sourceTable) do
            if type(v) == "table" then
                local name = tostring(v.name or v.title or k)
                local baseVal = tonumber(v.value or v.val or v.price) or 1
                local demand = tostring(v.demand or v.trend or "Стабильно")
                table.insert(list, {
                    name = name,
                    value = math.max(0.01, baseVal),
                    demand = demand
                })
            elseif type(v) == "number" then
                table.insert(list, {
                    name = tostring(k),
                    value = math.max(0.01, v),
                    demand = "Стабильно"
                })
            end
        end
    end

    if #list == 0 then
        list = {
            { name = "Harvester", value = 550, demand = "Растёт" },
            { name = "Icepiercer", value = 480, demand = "Стабильно" },
            { name = "Sakura Set", value = 410, demand = "Растёт" },
            { name = "Bat", value = 365, demand = "Стабильно" },
            { name = "Turkey", value = 290, demand = "Падает" },
            { name = "Ocean", value = 165, demand = "Стабильно" },
            { name = "Luger", value = 65, demand = "Стабильно" },
            { name = "Lightbringer", value = 45, demand = "Падает" }
        }
    end

    table.sort(list, function(a, b)
        return a.value > b.value
    end)
    return list
end

local function loadValuesFromGist()
    local raw = httpFetch(VALUES_URL .. "?t=" .. tostring(os.time()))
    if raw then
        local ok, decoded = pcall(function()
            return HttpService:JSONDecode(raw)
        end)
        if ok and type(decoded) == "table" then
            state.items = normalizeItems(decoded)
            return
        end
    end
    state.items = normalizeItems(nil)
end

local function formatNumber(n)
    local absN = math.abs(n)
    if math.abs(absN - math.floor(absN + 0.5)) < 0.01 then
        return tostring(math.floor(n + (n >= 0 and 0.5 or -0.5)))
    end
    return string.format("%.1f", n)
end

local function buildActiveCurrencyList()
    local active = {}
    for _, code in ipairs(CURRENCY_ORDER) do
        if state.currencies[code] then
            table.insert(active, { code = code, rate = CURRENCY_RATES[code] or 1 })
        end
    end
    if #active == 0 then
        table.insert(active, { code = "VAL", rate = 1 })
    end
    return active
end

local function formatWithActive(baseValue, activeList, signedPrefix)
    local parts = {}
    for i = 1, #activeList do
        local entry = activeList[i]
        local converted = baseValue * entry.rate
        local numStr = formatNumber(converted)
        if signedPrefix and converted > 0.01 and not numStr:find("^%-") then
            numStr = signedPrefix .. numStr
        end
        parts[i] = entry.code .. " " .. numStr
    end
    return table.concat(parts, "  |  ")
end

local function makeDraggable(dragHandle, targetFrame)
    local dragging = false
    local dragInput, dragStart, startPos

    dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = targetFrame.Position

            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    dragHandle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            targetFrame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BosyaMM2CleanUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = PlayerGui

local barsAssetId = getBarsImage()

local deviceModal = Instance.new("Frame")
deviceModal.Size = UDim2.new(0, 340, 0, 230)
deviceModal.Position = UDim2.new(0.5, -170, 0.5, -115)
deviceModal.BackgroundColor3 = THEME.BgMain
deviceModal.BorderSizePixel = 0
deviceModal.Parent = screenGui
Instance.new("UICorner", deviceModal).CornerRadius = UDim.new(0, 10)

local modalStroke = Instance.new("UIStroke", deviceModal)
modalStroke.Color = THEME.Border
modalStroke.Thickness = 1

local modalTitle = Instance.new("TextLabel")
modalTitle.Size = UDim2.new(1, -24, 0, 36)
modalTitle.Position = UDim2.new(0, 12, 0, 14)
modalTitle.BackgroundTransparency = 1
modalTitle.Text = "MM2 Value • By Bosya"
modalTitle.TextColor3 = THEME.TextMain
modalTitle.Font = Enum.Font.GothamBold
modalTitle.TextSize = 18
modalTitle.TextXAlignment = Enum.TextXAlignment.Left
modalTitle.Parent = deviceModal

local modalSub = Instance.new("TextLabel")
modalSub.Size = UDim2.new(1, -24, 0, 24)
modalSub.Position = UDim2.new(0, 12, 0, 48)
modalSub.BackgroundTransparency = 1
modalSub.Text = "Выбери устройство для масштабирования:"
modalSub.TextColor3 = THEME.TextMuted
modalSub.Font = Enum.Font.Gotham
modalSub.TextSize = 13
modalSub.TextXAlignment = Enum.TextXAlignment.Left
modalSub.Parent = deviceModal

local function createDeviceChoice(labelText, devKey, yPos)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -24, 0, 38)
    btn.Position = UDim2.new(0, 12, 0, yPos)
    btn.BackgroundColor3 = THEME.BgButton
    btn.Text = labelText
    btn.TextColor3 = THEME.TextMain
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 14
    btn.Parent = deviceModal
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

    local bStroke = Instance.new("UIStroke", btn)
    bStroke.Color = THEME.Border
    bStroke.Thickness = 1

    btn.MouseButton1Click:Connect(function()
        state.device = devKey
        deviceModal.Visible = false
        loadValuesFromGist()
        buildMainInterface()
    end)
end

createDeviceChoice("ПК (Solara / Desktop)", "PC", 82)
createDeviceChoice("Телефон (Delta / Mobile)", "Phone", 128)
createDeviceChoice("Планшет", "Tablet", 174)

function buildMainInterface()
    local isPhone = (state.device == "Phone")
    local isTablet = (state.device == "Tablet")

    local winWidth = isPhone and 368 or (isTablet and 660 or 800)
    local winHeight = isPhone and 490 or (isTablet and 460 or 480)
    local barsSize = isPhone and 96 or (isTablet and 126 or 144)
    local cardCurrencySize = isPhone and 15 or 17
    local tradeMainSize = isPhone and 16 or 20
    local tradeDiffSize = isPhone and 17 or 21

    local mainWindow = Instance.new("Frame")
    mainWindow.Name = "MainWindow"
    mainWindow.Size = UDim2.new(0, winWidth, 0, winHeight)
    mainWindow.Position = UDim2.new(0.5, -math.floor(winWidth / 2), 0.5, -math.floor(winHeight / 2))
    mainWindow.BackgroundColor3 = THEME.BgMain
    mainWindow.BorderSizePixel = 0
    mainWindow.Parent = screenGui
    Instance.new("UICorner", mainWindow).CornerRadius = UDim.new(0, 10)

    local winStroke = Instance.new("UIStroke", mainWindow)
    winStroke.Color = THEME.Border
    winStroke.Thickness = 1

    local topBar = Instance.new("Frame")
    topBar.Size = UDim2.new(1, 0, 0, 42)
    topBar.BackgroundColor3 = THEME.BgHeader
    topBar.BorderSizePixel = 0
    topBar.Parent = mainWindow
    Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(0.55, -12, 1, 0)
    titleLbl.Position = UDim2.new(0, 12, 0, 0)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = "MM2 Value • By Bosya (" .. tostring(state.device) .. ")"
    titleLbl.TextColor3 = THEME.TextMain
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = isPhone and 13 or 15
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Parent = topBar

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 28, 0, 28)
    closeBtn.Position = UDim2.new(1, -36, 0.5, -14)
    closeBtn.BackgroundColor3 = THEME.BgButton
    closeBtn.Text = "X"
    closeBtn.TextColor3 = THEME.TextMain
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 13
    closeBtn.Parent = topBar
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

    closeBtn.MouseButton1Click:Connect(function()
        screenGui:Destroy()
    end)

    makeDraggable(topBar, mainWindow)

    local currencyBar = Instance.new("Frame")
    currencyBar.Size = UDim2.new(1, -20, 0, 36)
    currencyBar.Position = UDim2.new(0, 10, 0, 48)
    currencyBar.BackgroundColor3 = THEME.BgCard
    currencyBar.BorderSizePixel = 0
    currencyBar.Parent = mainWindow
    Instance.new("UICorner", currencyBar).CornerRadius = UDim.new(0, 8)

    local currStroke = Instance.new("UIStroke", currencyBar)
    currStroke.Color = THEME.Border
    currStroke.Thickness = 1

    local currLabel = Instance.new("TextLabel")
    currLabel.Size = UDim2.new(0, 72, 1, 0)
    currLabel.Position = UDim2.new(0, 10, 0, 0)
    currLabel.BackgroundTransparency = 1
    currLabel.Text = "Валюты:"
    currLabel.TextColor3 = THEME.TextMuted
    currLabel.Font = Enum.Font.GothamBold
    currLabel.TextSize = 13
    currLabel.TextXAlignment = Enum.TextXAlignment.Left
    currLabel.Parent = currencyBar

    local activeCurrencies = buildActiveCurrencyList()
    local sumA = 0
    local sumB = 0

    local lblA, lblB, diffLbl
    local cardLabels = {}
    local cardItems = {}

    local function applyTradeLabels()
        if not lblA then return end
        lblA.Text = "Даёшь: " .. formatWithActive(sumA, activeCurrencies, nil)
        lblB.Text = "Получаешь: " .. formatWithActive(sumB, activeCurrencies, nil)
        local diff = sumB - sumA
        if diff > 0.01 then
            diffLbl.Text = "Плюс: " .. formatWithActive(diff, activeCurrencies, "+")
            diffLbl.TextColor3 = THEME.Plus
        elseif diff < -0.01 then
            diffLbl.Text = "Минус: " .. formatWithActive(diff, activeCurrencies, nil)
            diffLbl.TextColor3 = THEME.Minus
        else
            diffLbl.Text = "Ровно: 0"
            diffLbl.TextColor3 = THEME.Neutral
        end
    end

    -- Обновляем карточки без лагов: пакетом по шагам через task.spawn
    local updateToken = 0
    local function applyCardCurrenciesFast()
        updateToken = updateToken + 1
        local myToken = updateToken
        local currentActive = activeCurrencies
        task.spawn(function()
            local batchSize = 24
            for i = 1, #cardLabels do
                if myToken ~= updateToken then return end
                cardLabels[i].Text = formatWithActive(cardItems[i].value, currentActive, nil)
                if i % batchSize == 0 then
                    task.wait()
                end
            end
        end)
    end

    local currencyButtons = {}
    local currencyStrokes = {}

    local function refreshCurrencyButtons()
        for _, code in ipairs(CURRENCY_ORDER) do
            local active = state.currencies[code]
            local b = currencyButtons[code]
            local s = currencyStrokes[code]
            if b and s then
                b.BackgroundColor3 = active and THEME.BgButtonActive or THEME.BgButton
                b.TextColor3 = active and THEME.TextMain or THEME.TextMuted
                s.Color = active and THEME.Accent or THEME.Border
            end
        end
    end

    for idx, code in ipairs(CURRENCY_ORDER) do
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, isPhone and 56 or 68, 0, 26)
        btn.Position = UDim2.new(0, 76 + (idx - 1) * (isPhone and 63 or 76), 0.5, -13)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 12
        btn.Text = code
        btn.Parent = currencyBar
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

        local s = Instance.new("UIStroke", btn)
        s.Thickness = 1

        currencyButtons[code] = btn
        currencyStrokes[code] = s

        btn.MouseButton1Click:Connect(function()
            state.currencies[code] = not state.currencies[code]
            local anyActive = false
            for _, c in ipairs(CURRENCY_ORDER) do
                if state.currencies[c] then
                    anyActive = true
                    break
                end
            end
            if not anyActive then
                state.currencies["VAL"] = true
            end
            activeCurrencies = buildActiveCurrencyList()
            refreshCurrencyButtons()
            applyTradeLabels()
            applyCardCurrenciesFast()
        end)
    end

    refreshCurrencyButtons()

    local contentArea = Instance.new("Frame")
    contentArea.Size = UDim2.new(1, -20, 1, -94)
    contentArea.Position = UDim2.new(0, 10, 0, 90)
    contentArea.BackgroundTransparency = 1
    contentArea.Parent = mainWindow

    local leftWidth = isPhone and 176 or math.floor(winWidth * 0.48)
    local rightWidth = winWidth - 20 - leftWidth - 10

    local listScroll = Instance.new("ScrollingFrame")
    listScroll.Size = UDim2.new(0, leftWidth, 1, 0)
    listScroll.Position = UDim2.new(0, 0, 0, 0)
    listScroll.BackgroundColor3 = THEME.BgCard
    listScroll.BorderSizePixel = 0
    listScroll.ScrollBarThickness = 5
    listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    listScroll.Parent = contentArea
    Instance.new("UICorner", listScroll).CornerRadius = UDim.new(0, 8)

    local listStroke = Instance.new("UIStroke", listScroll)
    listStroke.Color = THEME.Border
    listStroke.Thickness = 1

    local listLayout = Instance.new("UIListLayout", listScroll)
    listLayout.Padding = UDim.new(0, 6)
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder

    local listPad = Instance.new("UIPadding", listScroll)
    listPad.PaddingTop = UDim.new(0, 8)
    listPad.PaddingBottom = UDim.new(0, 8)
    listPad.PaddingLeft = UDim.new(0, 8)
    listPad.PaddingRight = UDim.new(0, 8)

    local rightPanel = Instance.new("Frame")
    rightPanel.Size = UDim2.new(0, rightWidth, 1, 0)
    rightPanel.Position = UDim2.new(0, leftWidth + 10, 0, 0)
    rightPanel.BackgroundColor3 = THEME.BgCard
    rightPanel.BorderSizePixel = 0
    rightPanel.Parent = contentArea
    Instance.new("UICorner", rightPanel).CornerRadius = UDim.new(0, 8)

    local rightStroke = Instance.new("UIStroke", rightPanel)
    rightStroke.Color = THEME.Border
    rightStroke.Thickness = 1

    local barsCard = Instance.new("Frame")
    barsCard.Size = UDim2.new(1, -16, 0, barsSize + 14)
    barsCard.Position = UDim2.new(0, 8, 0, 8)
    barsCard.BackgroundColor3 = THEME.BgMain
    barsCard.BorderSizePixel = 0
    barsCard.Parent = rightPanel
    Instance.new("UICorner", barsCard).CornerRadius = UDim.new(0, 8)

    local barsStroke = Instance.new("UIStroke", barsCard)
    barsStroke.Color = THEME.Border
    barsStroke.Thickness = 1

    local barsBtn = Instance.new("ImageButton")
    barsBtn.Size = UDim2.new(0, barsSize, 0, barsSize)
    barsBtn.Position = UDim2.new(0, 7, 0.5, -math.floor(barsSize / 2))
    barsBtn.BackgroundColor3 = THEME.BgButton
    barsBtn.Image = barsAssetId
    barsBtn.ScaleType = Enum.ScaleType.Crop
    barsBtn.Parent = barsCard
    Instance.new("UICorner", barsBtn).CornerRadius = UDim.new(0, 8)

    local barsTag = Instance.new("TextLabel")
    barsTag.Size = UDim2.new(1, -(barsSize + 22), 0, 20)
    barsTag.Position = UDim2.new(0, barsSize + 14, 0, 8)
    barsTag.BackgroundTransparency = 1
    barsTag.Text = "БАРС • НАЖМИ"
    barsTag.TextColor3 = THEME.Accent
    barsTag.Font = Enum.Font.GothamBold
    barsTag.TextSize = isPhone and 12 or 14
    barsTag.TextXAlignment = Enum.TextXAlignment.Left
    barsTag.Parent = barsCard

    local barsSpeech = Instance.new("TextLabel")
    barsSpeech.Size = UDim2.new(1, -(barsSize + 22), 1, -34)
    barsSpeech.Position = UDim2.new(0, barsSize + 14, 0, 30)
    barsSpeech.BackgroundTransparency = 1
    barsSpeech.Text = state.barsReplies[1]
    barsSpeech.TextColor3 = THEME.TextMain
    barsSpeech.Font = Enum.Font.Gotham
    barsSpeech.TextSize = isPhone and 11 or 13
    barsSpeech.TextWrapped = true
    barsSpeech.TextXAlignment = Enum.TextXAlignment.Left
    barsSpeech.TextYAlignment = Enum.TextYAlignment.Top
    barsSpeech.Parent = barsCard

    local replyIndex = 1
    barsBtn.MouseButton1Click:Connect(function()
        replyIndex = (replyIndex % #state.barsReplies) + 1
        barsSpeech.Text = state.barsReplies[replyIndex]
    end)

    -- Увеличенный блок трейда под барсом
    local tradeFrame = Instance.new("Frame")
    tradeFrame.Size = UDim2.new(1, -16, 1, -(barsSize + 30))
    tradeFrame.Position = UDim2.new(0, 8, 0, barsSize + 22)
    tradeFrame.BackgroundColor3 = THEME.BgMain
    tradeFrame.BorderSizePixel = 0
    tradeFrame.Parent = rightPanel
    Instance.new("UICorner", tradeFrame).CornerRadius = UDim.new(0, 8)

    local tradeStroke = Instance.new("UIStroke", tradeFrame)
    tradeStroke.Color = THEME.Border
    tradeStroke.Thickness = 1

    local tradeTitle = Instance.new("TextLabel")
    tradeTitle.Size = UDim2.new(1, -16, 0, 24)
    tradeTitle.Position = UDim2.new(0, 10, 0, 8)
    tradeTitle.BackgroundTransparency = 1
    tradeTitle.Text = "ТРЕЙД"
    tradeTitle.TextColor3 = THEME.Accent
    tradeTitle.Font = Enum.Font.GothamBold
    tradeTitle.TextSize = isPhone and 13 or 15
    tradeTitle.TextXAlignment = Enum.TextXAlignment.Left
    tradeTitle.Parent = tradeFrame

    lblA = Instance.new("TextLabel")
    lblA.Size = UDim2.new(1, -16, 0, isPhone and 28 or 34)
    lblA.Position = UDim2.new(0, 10, 0, 36)
    lblA.BackgroundTransparency = 1
    lblA.Text = "Даёшь: VAL 0"
    lblA.TextColor3 = THEME.TextMain
    lblA.Font = Enum.Font.GothamBold
    lblA.TextSize = tradeMainSize
    lblA.TextWrapped = true
    lblA.TextXAlignment = Enum.TextXAlignment.Left
    lblA.Parent = tradeFrame

    lblB = Instance.new("TextLabel")
    lblB.Size = UDim2.new(1, -16, 0, isPhone and 28 or 34)
    lblB.Position = UDim2.new(0, 10, 0, isPhone and 68 or 74)
    lblB.BackgroundTransparency = 1
    lblB.Text = "Получаешь: VAL 0"
    lblB.TextColor3 = THEME.TextMain
    lblB.Font = Enum.Font.GothamBold
    lblB.TextSize = tradeMainSize
    lblB.TextWrapped = true
    lblB.TextXAlignment = Enum.TextXAlignment.Left
    lblB.Parent = tradeFrame

    diffLbl = Instance.new("TextLabel")
    diffLbl.Size = UDim2.new(1, -16, 0, isPhone and 30 or 36)
    diffLbl.Position = UDim2.new(0, 10, 0, isPhone and 102 or 114)
    diffLbl.BackgroundTransparency = 1
    diffLbl.Text = "Ровно: 0"
    diffLbl.TextColor3 = THEME.Neutral
    diffLbl.Font = Enum.Font.GothamBold
    diffLbl.TextSize = tradeDiffSize
    diffLbl.TextWrapped = true
    diffLbl.TextXAlignment = Enum.TextXAlignment.Left
    diffLbl.Parent = tradeFrame

    local clearBtn = Instance.new("TextButton")
    clearBtn.Size = UDim2.new(1, -20, 0, 32)
    clearBtn.Position = UDim2.new(0, 10, 1, -40)
    clearBtn.BackgroundColor3 = THEME.BgButton
    clearBtn.Text = "Очистить трейд"
    clearBtn.TextColor3 = THEME.TextMain
    clearBtn.Font = Enum.Font.GothamBold
    clearBtn.TextSize = 13
    clearBtn.Parent = tradeFrame
    Instance.new("UICorner", clearBtn).CornerRadius = UDim.new(0, 6)

    clearBtn.MouseButton1Click:Connect(function()
        sumA = 0
        sumB = 0
        applyTradeLabels()
        barsSpeech.Text = "Трейд очищен. Выбирай предметы заново."
    end)

    for i, item in ipairs(state.items) do
        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, isPhone and 66 or 60)
        card.LayoutOrder = i
        card.BackgroundColor3 = THEME.BgMain
        card.BorderSizePixel = 0
        card.Parent = listScroll
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 6)

        local cStroke = Instance.new("UIStroke", card)
        cStroke.Color = THEME.Border
        cStroke.Thickness = 1

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Size = UDim2.new(1, -12, 0, 20)
        nameLbl.Position = UDim2.new(0, 8, 0, 5)
        nameLbl.BackgroundTransparency = 1
        nameLbl.Text = item.name .. "  [" .. item.demand .. "]"
        nameLbl.TextColor3 = THEME.TextMain
        nameLbl.Font = Enum.Font.GothamBold
        nameLbl.TextSize = isPhone and 12 or 14
        nameLbl.TextXAlignment = Enum.TextXAlignment.Left
        nameLbl.Parent = card

        local valLbl = Instance.new("TextLabel")
        valLbl.Size = UDim2.new(1, -12, 0, 26)
        valLbl.Position = UDim2.new(0, 8, 0, 27)
        valLbl.BackgroundTransparency = 1
        valLbl.Text = formatWithActive(item.value, activeCurrencies, nil)
        valLbl.TextColor3 = THEME.TextMain
        valLbl.Font = Enum.Font.GothamBold
        valLbl.TextSize = cardCurrencySize
        valLbl.TextXAlignment = Enum.TextXAlignment.Left
        valLbl.Parent = card

        cardLabels[i] = valLbl
        cardItems[i] = item

        local clickBtn = Instance.new("TextButton")
        clickBtn.Size = UDim2.new(1, 0, 1, 0)
        clickBtn.BackgroundTransparency = 1
        clickBtn.Text = ""
        clickBtn.Parent = card

        clickBtn.MouseButton1Click:Connect(function()
            sumB = sumB + item.value
            applyTradeLabels()
            barsSpeech.Text = item.name .. " • Тренд: " .. item.demand
        end)
    end

    applyTradeLabels()

    listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        listScroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 16)
    end)
    listScroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 16)
end
