local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local VALUES_URL = "https://gist.githubusercontent.com/vasek8254-prog/68f216b0963f560bb7e362b45c789f92/raw/mm2_values.json"
local BARS_IMAGE_URL = "https://i.ibb.co/8L031FN7/bars.jpg"
local BARS_LOCAL_FILE = "bosya_bars_clean.jpg"

local existingGui = PlayerGui:FindFirstChild("BosyaMM2InvUI")
if existingGui then
    existingGui:Destroy()
end

local THEME = {
    BgMain = Color3.fromRGB(21, 23, 28),
    BgPanel = Color3.fromRGB(30, 33, 40),
    BgHeader = Color3.fromRGB(26, 29, 35),
    BgBtn = Color3.fromRGB(40, 44, 54),
    BgBtnActive = Color3.fromRGB(65, 76, 94),
    Border = Color3.fromRGB(58, 64, 76),
    Text = Color3.fromRGB(240, 243, 248),
    Muted = Color3.fromRGB(165, 173, 186),
    Accent = Color3.fromRGB(115, 150, 190),
    Plus = Color3.fromRGB(120, 195, 140),
    Minus = Color3.fromRGB(215, 115, 120)
}

local CURRENCIES = {
    { id = "VAL", label = "VAL", mult = 1 },
    { id = "SUP", label = "SUP", mult = 1 },
    { id = "SHARK", label = "SHARK", mult = 1 }
}

local state = {
    device = nil,
    currency = "VAL",
    itemsByName = {},
    itemsList = {},
    giveVal = 0,
    takeVal = 0,
    invBadges = {},
    barsNotes = {
        "Барс следит за инвентарём и общим вэлью.",
        "Нажми на предмет — добавится в трейд и обновит итог.",
        "Смотри на разницу в трейде, чтобы не уйти в минус.",
        "Общее вэлью считается по всем найденным предметам."
    }
}

local function fetchText(url)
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

local function loadBarsImage()
    if isfile and readfile and writefile and getcustomasset then
        if not isfile(BARS_LOCAL_FILE) then
            local raw = fetchText(BARS_IMAGE_URL)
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

local function cleanKey(str)
    return tostring(str or ""):lower():gsub("[^%w]", "")
end

local function getMultiplier()
    for _, c in ipairs(CURRENCIES) do
        if c.id == state.currency then
            return c.mult
        end
    end
    return 1
end

local function fmtNum(n)
    local rounded = math.floor(n * 10 + 0.5) / 10
    if math.abs(rounded - math.floor(rounded)) < 0.05 then
        return tostring(math.floor(rounded))
    end
    return string.format("%.1f", rounded)
end

local function fmtVal(baseVal)
    local converted = baseVal * getMultiplier()
    return state.currency .. " " .. fmtNum(converted)
end

local function parseValuesData(decoded)
    local mapByClean = {}
    local list = {}

    local src = decoded
    if type(decoded) == "table" and type(decoded.items) == "table" then
        src = decoded.items
    end

    if type(src) == "table" then
        for k, v in pairs(src) do
            local name, val, demand
            if type(v) == "table" then
                name = tostring(v.name or v.title or k)
                val = tonumber(v.value or v.val or v.price) or 0
                demand = tostring(v.demand or v.trend or "Стабильно")
            elseif type(v) == "number" then
                name = tostring(k)
                val = v
                demand = "Стабильно"
            end
            if name and val > 0 then
                local entry = { name = name, value = val, demand = demand }
                table.insert(list, entry)
                mapByClean[cleanKey(name)] = entry
            end
        end
    end

    if #list == 0 then
        local fallback = {
            { name = "Harvester", value = 550, demand = "Растёт" },
            { name = "Icepiercer", value = 480, demand = "Стабильно" },
            { name = "Sakura Set", value = 410, demand = "Растёт" },
            { name = "Bat", value = 365, demand = "Стабильно" },
            { name = "Turkey", value = 290, demand = "Падает" },
            { name = "Ocean", value = 165, demand = "Стабильно" },
            { name = "Luger", value = 65, demand = "Стабильно" }
        }
        for _, entry in ipairs(fallback) do
            table.insert(list, entry)
            mapByClean[cleanKey(entry.name)] = entry
        end
    end

    table.sort(list, function(a, b)
        return a.value > b.value
    end)

    state.itemsList = list
    state.itemsByName = mapByClean
end

local function loadPrices()
    local raw = fetchText(VALUES_URL .. "?t=" .. tostring(os.time()))
    if raw then
        local ok, decoded = pcall(function()
            return HttpService:JSONDecode(raw)
        end)
        if ok and type(decoded) == "table" then
            parseValuesData(decoded)
            return
        end
    end
    parseValuesData(nil)
end

local function matchItemByText(text)
    local ck = cleanKey(text)
    if ck == "" or #ck < 3 then return nil end
    if state.itemsByName[ck] then
        return state.itemsByName[ck]
    end
    for k, entry in pairs(state.itemsByName) do
        if #k >= 4 and string.find(ck, k, 1, true) then
            return entry
        end
    end
    return nil
end

-- Вешаем ценники на видимые карточки в инвентаре MM2 и считаем общую стоимость инвентаря
local function scanInventoryAndGetTotal()
    local totalBase = 0
    local foundCount = 0
    state.invBadges = {}

    for _, gui in ipairs(PlayerGui:GetChildren()) do
        if gui ~= existingGui and gui:IsA("ScreenGui") and gui.Enabled then
            for _, obj in ipairs(gui:GetDescendants()) do
                if obj:IsA("GuiObject") and obj.Visible and obj.AbsoluteSize.X >= 45 and obj.AbsoluteSize.Y >= 45 then
                    local matchedItem = nil
                    for _, child in ipairs(obj:GetDescendants()) do
                        if child:IsA("TextLabel") or child:IsA("TextButton") then
                            local m = matchItemByText(child.Text)
                            if m then
                                matchedItem = m
                                break
                            end
                        end
                    end

                    if matchedItem then
                        totalBase = totalBase + matchedItem.value
                        foundCount = foundCount + 1

                        local tag = obj:FindFirstChild("BosyaInvPriceTag")
                        if not tag then
                            tag = Instance.new("TextLabel")
                            tag.Name = "BosyaInvPriceTag"
                            tag.Size = UDim2.new(1, -4, 0, 18)
                            tag.Position = UDim2.new(0, 2, 1, -20)
                            tag.BackgroundColor3 = THEME.BgMain
                            tag.BackgroundTransparency = 0.12
                            tag.BorderSizePixel = 0
                            tag.Font = Enum.Font.GothamBold
                            tag.TextSize = 12
                            tag.TextColor3 = THEME.Text
                            tag.ZIndex = obj.ZIndex + 5
                            tag.Parent = obj
                            Instance.new("UICorner", tag).CornerRadius = UDim.new(0, 4)
                        end
                        tag.Text = fmtVal(matchedItem.value)
                        table.insert(state.invBadges, { label = tag, item = matchedItem })
                    end
                end
            end
        end
    end

    if foundCount == 0 then
        for i = 1, math.min(5, #state.itemsList) do
            totalBase = totalBase + state.itemsList[i].value
        end
    end

    return totalBase, foundCount
end

local function makeDraggable(handle, frame)
    local dragging = false
    local inputObj, startMouse, startFramePos

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            startMouse = input.Position
            startFramePos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            inputObj = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and input == inputObj then
            local delta = input.Position - startMouse
            frame.Position = UDim2.new(
                startFramePos.X.Scale,
                startFramePos.X.Offset + delta.X,
                startFramePos.Y.Scale,
                startFramePos.Y.Offset + delta.Y
            )
        end
    end)
end

local guiRoot = Instance.new("ScreenGui")
guiRoot.Name = "BosyaMM2InvUI"
guiRoot.ResetOnSpawn = false
guiRoot.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
guiRoot.Parent = PlayerGui
existingGui = guiRoot

local barsImg = loadBarsImage()

-- Выбор устройства
local pickBox = Instance.new("Frame")
pickBox.Size = UDim2.new(0, 320, 0, 210)
pickBox.Position = UDim2.new(0.5, -160, 0.5, -105)
pickBox.BackgroundColor3 = THEME.BgMain
pickBox.BorderSizePixel = 0
pickBox.Parent = guiRoot
Instance.new("UICorner", pickBox).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", pickBox).Color = THEME.Border

local pickTitle = Instance.new("TextLabel")
pickTitle.Size = UDim2.new(1, -20, 0, 32)
pickTitle.Position = UDim2.new(0, 10, 0, 12)
pickTitle.BackgroundTransparency = 1
pickTitle.Text = "MM2 Value • By Bosya"
pickTitle.TextColor3 = THEME.Text
pickTitle.Font = Enum.Font.GothamBold
pickTitle.TextSize = 17
pickTitle.TextXAlignment = Enum.TextXAlignment.Left
pickTitle.Parent = pickBox

local function addDeviceBtn(txt, dev, y)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -24, 0, 36)
    b.Position = UDim2.new(0, 12, 0, y)
    b.BackgroundColor3 = THEME.BgBtn
    b.Text = txt
    b.TextColor3 = THEME.Text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 13
    b.Parent = pickBox
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", b).Color = THEME.Border
    b.MouseButton1Click:Connect(function()
        state.device = dev
        pickBox.Visible = false
        loadPrices()
        openMainWindow()
    end)
end

addDeviceBtn("ПК (Solara)", "PC", 56)
addDeviceBtn("Телефон (Delta)", "Phone", 100)
addDeviceBtn("Планшет", "Tablet", 144)

function openMainWindow()
    local isPhone = (state.device == "Phone")
    local w = isPhone and 366 or 760
    local h = isPhone and 485 or 460
    local barsSz = isPhone and 92 or 136

    local win = Instance.new("Frame")
    win.Size = UDim2.new(0, w, 0, h)
    win.Position = UDim2.new(0.5, -math.floor(w / 2), 0.5, -math.floor(h / 2))
    win.BackgroundColor3 = THEME.BgMain
    win.BorderSizePixel = 0
    win.Parent = guiRoot
    Instance.new("UICorner", win).CornerRadius = UDim.new(0, 10)
    Instance.new("UIStroke", win).Color = THEME.Border

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 40)
    header.BackgroundColor3 = THEME.BgHeader
    header.BorderSizePixel = 0
    header.Parent = win
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

    local hTitle = Instance.new("TextLabel")
    hTitle.Size = UDim2.new(0.65, -10, 1, 0)
    hTitle.Position = UDim2.new(0, 12, 0, 0)
    hTitle.BackgroundTransparency = 1
    hTitle.Text = "MM2 Value • By Bosya (" .. tostring(state.device) .. ")"
    hTitle.TextColor3 = THEME.Text
    hTitle.Font = Enum.Font.GothamBold
    hTitle.TextSize = isPhone and 13 or 15
    hTitle.TextXAlignment = Enum.TextXAlignment.Left
    hTitle.Parent = header

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 28, 0, 28)
    closeBtn.Position = UDim2.new(1, -36, 0.5, -14)
    closeBtn.BackgroundColor3 = THEME.BgBtn
    closeBtn.Text = "X"
    closeBtn.TextColor3 = THEME.Text
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 13
    closeBtn.Parent = header
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)
    closeBtn.MouseButton1Click:Connect(function()
        guiRoot:Destroy()
    end)

    makeDraggable(header, win)

    -- Верхняя панель: валюта + кнопка скана инвентаря + общее вэлью
    local topPanel = Instance.new("Frame")
    topPanel.Size = UDim2.new(1, -20, 0, 42)
    topPanel.Position = UDim2.new(0, 10, 0, 46)
    topPanel.BackgroundColor3 = THEME.BgPanel
    topPanel.BorderSizePixel = 0
    topPanel.Parent = win
    Instance.new("UICorner", topPanel).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", topPanel).Color = THEME.Border

    local totalLbl = Instance.new("TextLabel")
    totalLbl.Size = UDim2.new(0.45, -10, 1, 0)
    totalLbl.Position = UDim2.new(0, 10, 0, 0)
    totalLbl.BackgroundTransparency = 1
    totalLbl.Text = "Общее: VAL 0"
    totalLbl.TextColor3 = THEME.Text
    totalLbl.Font = Enum.Font.GothamBold
    totalLbl.TextSize = isPhone and 13 or 16
    totalLbl.TextXAlignment = Enum.TextXAlignment.Left
    totalLbl.Parent = topPanel

    local scanBtn = Instance.new("TextButton")
    scanBtn.Size = UDim2.new(0, isPhone and 96 or 126, 0, 28)
    scanBtn.Position = UDim2.new(1, isPhone and -104 or -136, 0.5, -14)
    scanBtn.BackgroundColor3 = THEME.BgBtn
    scanBtn.Text = "Скан инвентаря"
    scanBtn.TextColor3 = THEME.Text
    scanBtn.Font = Enum.Font.GothamBold
    scanBtn.TextSize = 12
    scanBtn.Parent = topPanel
    Instance.new("UICorner", scanBtn).CornerRadius = UDim.new(0, 6)
    Instance.new("UIStroke", scanBtn).Color = THEME.Border

    local currButtons = {}
    local listValueLabels = {}

    local function refreshTotalsAndLabels()
        local invBase, countFound = scanInventoryAndGetTotal()
        local allBase = invBase + state.giveVal + state.takeVal
        totalLbl.Text = "Общее: " .. fmtVal(allBase) .. (countFound > 0 and (" (" .. countFound .. ")") or "")

        for _, entry in ipairs(state.invBadges) do
            if entry.label and entry.label.Parent then
                entry.label.Text = fmtVal(entry.item.value)
            end
        end

        for _, row in ipairs(listValueLabels) do
            row.lbl.Text = fmtVal(row.item.value)
        end
    end

    for idx, c in ipairs(CURRENCIES) do
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, isPhone and 44 or 54, 0, 26)
        btn.Position = UDim2.new(0, (isPhone and 136 or 230) + (idx - 1) * (isPhone and 48 or 60), 0.5, -13)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.Text = c.label
        btn.Parent = topPanel
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
        local st = Instance.new("UIStroke", btn)
        st.Thickness = 1

        local function syncCurrBtn()
            local active = (state.currency == c.id)
            btn.BackgroundColor3 = active and THEME.BgBtnActive or THEME.BgBtn
            btn.TextColor3 = active and THEME.Text or THEME.Muted
            st.Color = active and THEME.Accent or THEME.Border
        end
        syncCurrBtn()
        table.insert(currButtons, syncCurrBtn)

        btn.MouseButton1Click:Connect(function()
            if state.currency == c.id then return end
            state.currency = c.id
            for _, fn in ipairs(currButtons) do
                fn()
            end
            refreshTotalsAndLabels()
        end)
    end

    scanBtn.MouseButton1Click:Connect(function()
        refreshTotalsAndLabels()
    end)

    -- Основная область: каталог предметов слева, барс + трейд справа
    local body = Instance.new("Frame")
    body.Size = UDim2.new(1, -20, 1, -98)
    body.Position = UDim2.new(0, 10, 0, 94)
    body.BackgroundTransparency = 1
    body.Parent = win

    local leftW = isPhone and 174 or 380
    local rightW = w - 20 - leftW - 10

    local catalog = Instance.new("ScrollingFrame")
    catalog.Size = UDim2.new(0, leftW, 1, 0)
    catalog.BackgroundColor3 = THEME.BgPanel
    catalog.BorderSizePixel = 0
    catalog.ScrollBarThickness = 5
    catalog.CanvasSize = UDim2.new(0, 0, 0, 0)
    catalog.Parent = body
    Instance.new("UICorner", catalog).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", catalog).Color = THEME.Border

    local catLayout = Instance.new("UIListLayout", catalog)
    catLayout.Padding = UDim.new(0, 6)
    catLayout.SortOrder = Enum.SortOrder.LayoutOrder

    local catPad = Instance.new("UIPadding", catalog)
    catPad.PaddingTop = UDim.new(0, 8)
    catPad.PaddingBottom = UDim.new(0, 8)
    catPad.PaddingLeft = UDim.new(0, 8)
    catPad.PaddingRight = UDim.new(0, 8)

    local rightCol = Instance.new("Frame")
    rightCol.Size = UDim2.new(0, rightW, 1, 0)
    rightCol.Position = UDim2.new(0, leftW + 10, 0, 0)
    rightCol.BackgroundColor3 = THEME.BgPanel
    rightCol.BorderSizePixel = 0
    rightCol.Parent = body
    Instance.new("UICorner", rightCol).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", rightCol).Color = THEME.Border

    -- Крупный барс
    local barsBox = Instance.new("Frame")
    barsBox.Size = UDim2.new(1, -16, 0, barsSz + 14)
    barsBox.Position = UDim2.new(0, 8, 0, 8)
    barsBox.BackgroundColor3 = THEME.BgMain
    barsBox.BorderSizePixel = 0
    barsBox.Parent = rightCol
    Instance.new("UICorner", barsBox).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", barsBox).Color = THEME.Border

    local barsBtn = Instance.new("ImageButton")
    barsBtn.Size = UDim2.new(0, barsSz, 0, barsSz)
    barsBtn.Position = UDim2.new(0, 7, 0.5, -math.floor(barsSz / 2))
    barsBtn.BackgroundColor3 = THEME.BgBtn
    barsBtn.Image = barsImg
    barsBtn.ScaleType = Enum.ScaleType.Crop
    barsBtn.Parent = barsBox
    Instance.new("UICorner", barsBtn).CornerRadius = UDim.new(0, 8)

    local barsText = Instance.new("TextLabel")
    barsText.Size = UDim2.new(1, -(barsSz + 20), 1, -14)
    barsText.Position = UDim2.new(0, barsSz + 14, 0, 7)
    barsText.BackgroundTransparency = 1
    barsText.Text = state.barsNotes[1]
    barsText.TextColor3 = THEME.Text
    barsText.Font = Enum.Font.Gotham
    barsText.TextSize = isPhone and 11 or 13
    barsText.TextWrapped = true
    barsText.TextXAlignment = Enum.TextXAlignment.Left
    barsText.TextYAlignment = Enum.TextYAlignment.Top
    barsText.Parent = barsBox

    local noteIdx = 1
    barsBtn.MouseButton1Click:Connect(function()
        noteIdx = (noteIdx % #state.barsNotes) + 1
        barsText.Text = state.barsNotes[noteIdx]
    end)

    -- Блок трейда
    local tradeBox = Instance.new("Frame")
    tradeBox.Size = UDim2.new(1, -16, 1, -(barsSz + 30))
    tradeBox.Position = UDim2.new(0, 8, 0, barsSz + 22)
    tradeBox.BackgroundColor3 = THEME.BgMain
    tradeBox.BorderSizePixel = 0
    tradeBox.Parent = rightCol
    Instance.new("UICorner", tradeBox).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", tradeBox).Color = THEME.Border

    local giveLbl = Instance.new("TextLabel")
    giveLbl.Size = UDim2.new(1, -16, 0, 30)
    giveLbl.Position = UDim2.new(0, 10, 0, 10)
    giveLbl.BackgroundTransparency = 1
    giveLbl.TextColor3 = THEME.Text
    giveLbl.Font = Enum.Font.GothamBold
    giveLbl.TextSize = isPhone and 15 or 18
    giveLbl.TextXAlignment = Enum.TextXAlignment.Left
    giveLbl.Parent = tradeBox

    local takeLbl = Instance.new("TextLabel")
    takeLbl.Size = UDim2.new(1, -16, 0, 30)
    takeLbl.Position = UDim2.new(0, 10, 0, 44)
    takeLbl.BackgroundTransparency = 1
    takeLbl.TextColor3 = THEME.Text
    takeLbl.Font = Enum.Font.GothamBold
    takeLbl.TextSize = isPhone and 15 or 18
    takeLbl.TextXAlignment = Enum.TextXAlignment.Left
    takeLbl.Parent = tradeBox

    local diffLbl = Instance.new("TextLabel")
    diffLbl.Size = UDim2.new(1, -16, 0, 32)
    diffLbl.Position = UDim2.new(0, 10, 0, 78)
    diffLbl.BackgroundTransparency = 1
    diffLbl.Font = Enum.Font.GothamBold
    diffLbl.TextSize = isPhone and 16 or 19
    diffLbl.TextXAlignment = Enum.TextXAlignment.Left
    diffLbl.Parent = tradeBox

    local function refreshTradeBox()
        giveLbl.Text = "Даёшь: " .. fmtVal(state.giveVal)
        takeLbl.Text = "Получаешь: " .. fmtVal(state.takeVal)
        local d = state.takeVal - state.giveVal
        if d > 0.01 then
            diffLbl.Text = "Итог: +" .. fmtVal(d)
            diffLbl.TextColor3 = THEME.Plus
        elseif d < -0.01 then
            diffLbl.Text = "Итог: -" .. fmtVal(math.abs(d))
            diffLbl.TextColor3 = THEME.Minus
        else
            diffLbl.Text = "Итог: Ровно"
            diffLbl.TextColor3 = THEME.Muted
        end
    end

    local resetBtn = Instance.new("TextButton")
    resetBtn.Size = UDim2.new(1, -20, 0, 32)
    resetBtn.Position = UDim2.new(0, 10, 1, -40)
    resetBtn.BackgroundColor3 = THEME.BgBtn
    resetBtn.Text = "Сбросить трейд"
    resetBtn.TextColor3 = THEME.Text
    resetBtn.Font = Enum.Font.GothamBold
    resetBtn.TextSize = 13
    resetBtn.Parent = tradeBox
    Instance.new("UICorner", resetBtn).CornerRadius = UDim.new(0, 6)
    resetBtn.MouseButton1Click:Connect(function()
        state.giveVal = 0
        state.takeVal = 0
        refreshTradeBox()
        refreshTotalsAndLabels()
    end)

    for i, item in ipairs(state.itemsList) do
        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 56)
        card.LayoutOrder = i
        card.BackgroundColor3 = THEME.BgMain
        card.BorderSizePixel = 0
        card.Parent = catalog
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 6)
        Instance.new("UIStroke", card).Color = THEME.Border

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Size = UDim2.new(1, -12, 0, 20)
        nameLbl.Position = UDim2.new(0, 8, 0, 4)
        nameLbl.BackgroundTransparency = 1
        nameLbl.Text = item.name .. " • " .. item.demand
        nameLbl.TextColor3 = THEME.Muted
        nameLbl.Font = Enum.Font.GothamBold
        nameLbl.TextSize = 12
        nameLbl.TextXAlignment = Enum.TextXAlignment.Left
        nameLbl.Parent = card

        local priceLbl = Instance.new("TextLabel")
        priceLbl.Size = UDim2.new(1, -12, 0, 24)
        priceLbl.Position = UDim2.new(0, 8, 0, 26)
        priceLbl.BackgroundTransparency = 1
        priceLbl.Text = fmtVal(item.value)
        priceLbl.TextColor3 = THEME.Text
        priceLbl.Font = Enum.Font.GothamBold
        priceLbl.TextSize = 15
        priceLbl.TextXAlignment = Enum.TextXAlignment.Left
        priceLbl.Parent = card

        table.insert(listValueLabels, { lbl = priceLbl, item = item })

        local clickZone = Instance.new("TextButton")
        clickZone.Size = UDim2.new(1, 0, 1, 0)
        clickZone.BackgroundTransparency = 1
        clickZone.Text = ""
        clickZone.Parent = card

        clickZone.MouseButton1Click:Connect(function()
            state.takeVal = state.takeVal + item.value
            barsText.Text = item.name .. ": " .. fmtVal(item.value) .. " (" .. item.demand .. ")"
            refreshTradeBox()
            refreshTotalsAndLabels()
        end)
    end

    refreshTradeBox()
    refreshTotalsAndLabels()

    catLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        catalog.CanvasSize = UDim2.new(0, 0, 0, catLayout.AbsoluteContentSize.Y + 16)
    end)
    catalog.CanvasSize = UDim2.new(0, 0, 0, catLayout.AbsoluteContentSize.Y + 16)
end
