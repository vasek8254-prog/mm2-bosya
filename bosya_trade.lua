local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local VALUES_URL = "https://gist.githubusercontent.com/vasek8254-prog/68f216b0963f560bb7e362b45c789f92/raw/mm2_values.json"
local BARS_IMAGE_URL = "https://i.ibb.co/8L031FN7/bars.jpg"
local BARS_LOCAL_FILE = "bosya_bars_v2.jpg"

-- Чистим старые версии GUI, если были запущены
for _, name in ipairs({ "MM2BarsByBosya", "BosyaMM2CleanUI", "BosyaMM2InvUI", "BosyaMM2Overlay" }) do
    local old = PlayerGui:FindFirstChild(name)
    if old then old:Destroy() end
end

-- Строгая матовая палитра без неона и свечения
local THEME = {
    Bg = Color3.fromRGB(18, 20, 26),
    BgSoft = Color3.fromRGB(28, 31, 39),
    Border = Color3.fromRGB(58, 64, 76),
    Text = Color3.fromRGB(242, 244, 248),
    Muted = Color3.fromRGB(170, 178, 190),
    Up = Color3.fromRGB(120, 205, 140),
    Down = Color3.fromRGB(220, 115, 115),
    Stable = Color3.fromRGB(195, 200, 210)
}

local state = {
    device = "PC",
    valuesEnabled = true,
    itemsByKey = {},
    allTags = {},         -- кэш всех созданных ценников для мгновенного скрытия/показа без лагов
    hookedSlots = {},     -- чтобы не вешать повторные клики на один и тот же слот
    totalInvValue = 0,
    barsQuotes = {
        "Барс на месте. Кликни на оружие в инвентаре или трейде — скажу цену и тренд.",
        "Смотри на тренд перед обменом, чтобы не слить растущий предмет.",
        "Если дают оверпей стабильными вещами — можно брать.",
        "Нажми на плашку сверху, чтобы быстро скрыть или вернуть ценники."
    },
    quoteIdx = 1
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

local function loadBarsAsset()
    if isfile and writefile and getcustomasset then
        if not isfile(BARS_LOCAL_FILE) then
            local data = httpFetch(BARS_IMAGE_URL)
            if data then
                pcall(function() writefile(BARS_LOCAL_FILE, data) end)
            end
        end
        if isfile(BARS_LOCAL_FILE) then
            local ok, asset = pcall(function() return getcustomasset(BARS_LOCAL_FILE) end)
            if ok and asset then return asset end
        end
    end
    return BARS_IMAGE_URL
end

local function cleanKey(str)
    return tostring(str or ""):lower():gsub("[^%w]", "")
end

local function fmtNum(n)
    if not n then return "0" end
    if n >= 1000 then
        local rounded = math.floor(n + 0.5)
        return tostring(rounded)
    end
    local r = math.floor(n * 10 + 0.5) / 10
    if math.abs(r - math.floor(r)) < 0.05 then
        return tostring(math.floor(r))
    end
    return string.format("%.1f", r)
end

local function loadValues()
    local raw = httpFetch(VALUES_URL .. "?t=" .. tostring(os.time()))
    if not raw then return end
    local ok, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok or type(decoded) ~= "table" then return end

    local src = (type(decoded.items) == "table") and decoded.items or decoded
    for k, v in pairs(src) do
        local name, val, trend
        if type(v) == "table" then
            name = tostring(v.name or v.title or k)
            val = tonumber(v.value or v.val or v.price) or 0
            trend = tostring(v.trend or v.stability or v.demand or "Стабильно")
        elseif type(v) == "number" then
            name = tostring(k)
            val = v
            trend = "Стабильно"
        end
        if name and val and val > 0 then
            local ck = cleanKey(name)
            if #ck >= 2 then
                state.itemsByKey[ck] = {
                    name = name,
                    value = val,
                    trend = trend
                }
            end
        end
    end
end

local function findItemData(rawName)
    local ck = cleanKey(rawName)
    if #ck < 2 then return nil end
    if state.itemsByKey[ck] then
        return state.itemsByKey[ck]
    end
    return nil
end

local function makeDraggable(handle, target)
    local dragging = false
    local dragInput, dragStart, startPos

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = target.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

local gui = Instance.new("ScreenGui")
gui.Name = "BosyaMM2Overlay"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = PlayerGui

local barsAsset = loadBarsAsset()

-- Окно выбора устройства
local pickFrame = Instance.new("Frame")
pickFrame.Size = UDim2.new(0, 300, 0, 200)
pickFrame.Position = UDim2.new(0.5, -150, 0.5, -100)
pickFrame.BackgroundColor3 = THEME.Bg
pickFrame.BorderSizePixel = 0
pickFrame.Parent = gui
Instance.new("UICorner", pickFrame).CornerRadius = UDim.new(0, 10)
local pStroke = Instance.new("UIStroke", pickFrame)
pStroke.Color = THEME.Border
pStroke.Thickness = 1

local pickTitle = Instance.new("TextLabel")
pickTitle.Size = UDim2.new(1, -20, 0, 32)
pickTitle.Position = UDim2.new(0, 10, 0, 10)
pickTitle.BackgroundTransparency = 1
pickTitle.Text = "MM2 Value • By Bosya"
pickTitle.TextColor3 = THEME.Text
pickTitle.Font = Enum.Font.GothamBold
pickTitle.TextSize = 17
pickTitle.Parent = pickFrame

local startOverlay

local function addDevBtn(text, mode, y)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -24, 0, 38)
    b.Position = UDim2.new(0, 12, 0, y)
    b.BackgroundColor3 = THEME.BgSoft
    b.Text = text
    b.TextColor3 = THEME.Text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 14
    b.Parent = pickFrame
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", b).Color = THEME.Border

    b.MouseButton1Click:Connect(function()
        state.device = mode
        pickFrame:Destroy()
        task.spawn(function()
            loadValues()
            startOverlay()
        end)
    end)
end

addDevBtn("ПК (Solara)", "PC", 52)
addDevBtn("Телефон (Delta)", "Phone", 98)
addDevBtn("Планшет", "Tablet", 144)

startOverlay = function()
    local isPhone = (state.device == "Phone")
    local isTablet = (state.device == "Tablet")

    local invFontSize = isPhone and 16 or (isTablet and 18 or 19)
    local tradeFontSize = isPhone and 20 or (isTablet and 22 or 24)
    local barsSize = isPhone and 96 or (isTablet and 124 or 144)

    -- 1. Верхняя компактная плашка с общим вэлью и кнопкой вкл/выкл (без лагов)
    local topPill = Instance.new("TextButton")
    topPill.Name = "TotalValuePill"
    topPill.Size = UDim2.new(0, isPhone and 210 or 260, 0, isPhone and 34 or 38)
    topPill.Position = UDim2.new(0.5, -(isPhone and 105 or 130), 0, 12)
    topPill.BackgroundColor3 = THEME.Bg
    topPill.BackgroundTransparency = 0.08
    topPill.Text = "Вэлью: 0 (Скрыть)"
    topPill.TextColor3 = THEME.Text
    topPill.Font = Enum.Font.GothamBold
    topPill.TextSize = isPhone and 14 or 16
    topPill.Parent = gui
    Instance.new("UICorner", topPill).CornerRadius = UDim.new(0, 8)
    local tpStroke = Instance.new("UIStroke", topPill)
    tpStroke.Color = THEME.Border
    tpStroke.Thickness = 1

    makeDraggable(topPill, topPill)

    local function updatePillText()
        local suffix = state.valuesEnabled and "(Скрыть)" or "(Показать)"
        topPill.Text = "Вэлью: " .. fmtNum(state.totalInvValue) .. " " .. suffix
    end

    -- Мгновенное переключение без пересканирования = 0 лагов
    topPill.MouseButton1Click:Connect(function()
        state.valuesEnabled = not state.valuesEnabled
        updatePillText()
        local vis = state.valuesEnabled
        for i = #state.allTags, 1, -1 do
            local tag = state.allTags[i]
            if tag and tag.Parent then
                tag.Visible = vis
            else
                table.remove(state.allTags, i)
            end
        end
    end)

    -- 2. Крупный Барс на видном месте (справа внизу, можно перетаскивать)
    local barsHolder = Instance.new("Frame")
    barsHolder.Name = "BarsHolder"
    barsHolder.Size = UDim2.new(0, barsSize, 0, barsSize)
    barsHolder.Position = UDim2.new(1, -(barsSize + 18), 1, -(barsSize + 18))
    barsHolder.BackgroundColor3 = THEME.Bg
    barsHolder.BorderSizePixel = 0
    barsHolder.Parent = gui
    Instance.new("UICorner", barsHolder).CornerRadius = UDim.new(0, 12)
    local bhStroke = Instance.new("UIStroke", barsHolder)
    bhStroke.Color = THEME.Border
    bhStroke.Thickness = 1.5

    local barsBtn = Instance.new("ImageButton")
    barsBtn.Size = UDim2.new(1, -6, 1, -6)
    barsBtn.Position = UDim2.new(0, 3, 0, 3)
    barsBtn.BackgroundTransparency = 1
    barsBtn.Image = barsAsset
    barsBtn.ScaleType = Enum.ScaleType.Crop
    barsBtn.Parent = barsHolder
    Instance.new("UICorner", barsBtn).CornerRadius = UDim.new(0, 10)

    makeDraggable(barsBtn, barsHolder)

    -- Облачко реплик Барса (появляется над ним)
    local speechBox = Instance.new("Frame")
    speechBox.Size = UDim2.new(0, isPhone and 210 or 260, 0, isPhone and 64 or 72)
    speechBox.Position = UDim2.new(1, -(isPhone and 210 or 260), 0, -(isPhone and 72 or 80))
    speechBox.BackgroundColor3 = THEME.Bg
    speechBox.BackgroundTransparency = 0.05
    speechBox.BorderSizePixel = 0
    speechBox.Parent = barsHolder
    Instance.new("UICorner", speechBox).CornerRadius = UDim.new(0, 8)
    local spStroke = Instance.new("UIStroke", speechBox)
    spStroke.Color = THEME.Border
    spStroke.Thickness = 1

    local speechTitle = Instance.new("TextLabel")
    speechTitle.Size = UDim2.new(1, -14, 0, 22)
    speechTitle.Position = UDim2.new(0, 7, 0, 6)
    speechTitle.BackgroundTransparency = 1
    speechTitle.Text = "Барс • By Bosya"
    speechTitle.TextColor3 = THEME.Text
    speechTitle.Font = Enum.Font.GothamBold
    speechTitle.TextSize = isPhone and 13 or 15
    speechTitle.TextXAlignment = Enum.TextXAlignment.Left
    speechTitle.Parent = speechBox

    local speechBody = Instance.new("TextLabel")
    speechBody.Size = UDim2.new(1, -14, 1, -30)
    speechBody.Position = UDim2.new(0, 7, 0, 28)
    speechBody.BackgroundTransparency = 1
    speechBody.Text = state.barsQuotes[1]
    speechBody.TextColor3 = THEME.Muted
    speechBody.Font = Enum.Font.Gotham
    speechBody.TextSize = isPhone and 11 or 13
    speechBody.TextWrapped = true
    speechBody.TextXAlignment = Enum.TextXAlignment.Left
    speechBody.TextYAlignment = Enum.TextYAlignment.Top
    speechBody.Parent = speechBox

    local function showBarsItem(itemData, isTrade)
        local prefix = isTrade and "[Трейд] " or ""
        speechTitle.Text = prefix .. itemData.name .. " • " .. fmtNum(itemData.value)
        local tr = tostring(itemData.trend or "Стабильно")
        local trLow = tr:lower()
        if trLow:find("раст") or trLow:find("ris") or trLow:find("over") or trLow:find("hyp") then
            speechBody.Text = "Растёт / хороший спрос (" .. tr .. ")"
            speechBody.TextColor3 = THEME.Up
        elseif trLow:find("пад") or trLow:find("drop") or trLow:find("under") or trLow:find("low") then
            speechBody.Text = "Падает / слабый спрос (" .. tr .. ")"
            speechBody.TextColor3 = THEME.Down
        else
            speechBody.Text = "Держится стабильно (" .. tr .. ")"
            speechBody.TextColor3 = THEME.Stable
        end
        speechBox.Visible = true
    end

    barsBtn.MouseButton1Click:Connect(function()
        state.quoteIdx = (state.quoteIdx % #state.barsQuotes) + 1
        speechTitle.Text = "Барс • By Bosya"
        speechBody.Text = state.barsQuotes[state.quoteIdx]
        speechBody.TextColor3 = THEME.Muted
        speechBox.Visible = true
    end)

    -- 3. Определение, находится ли слот в окне трейда
    local function isInsideTradeGui(obj)
        local cur = obj
        for _ = 1, 8 do
            if not cur then break end
            local n = cur.Name:lower()
            if n:find("trade") then
                return true
            end
            cur = cur.Parent
        end
        return false
    end

    -- 4. Навешивание крупного ценника и клика Барса на слот (инвентарь + трейд)
    local function attachToSlot(slot, itemData, inTrade)
        local tag = slot:FindFirstChild("BosyaPriceTag")
        if not tag then
            tag = Instance.new("TextLabel")
            tag.Name = "BosyaPriceTag"
            tag.Size = UDim2.new(1, -4, 0, inTrade and 28 or 24)
            tag.Position = UDim2.new(0, 2, 1, inTrade and -30 or -26)
            tag.BackgroundColor3 = THEME.Bg
            tag.BackgroundTransparency = 0.15
            tag.BorderSizePixel = 0
            tag.Font = Enum.Font.GothamBold
            tag.TextColor3 = THEME.Text
            tag.TextSize = inTrade and tradeFontSize or invFontSize
            tag.TextScaled = false
            tag.ZIndex = slot.ZIndex + 10
            tag.Visible = state.valuesEnabled
            tag.Parent = slot
            Instance.new("UICorner", tag).CornerRadius = UDim.new(0, 5)
            table.insert(state.allTags, tag)
        end

        tag.Text = fmtNum(itemData.value)
        tag.Visible = state.valuesEnabled

        -- Вешаем отклик Барса на клик по слоту (работает и в инвентаре, и в трейде)
        if not state.hookedSlots[slot] then
            state.hookedSlots[slot] = true
            slot.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    showBarsItem(itemData, inTrade)
                end
            end)
        end
    end

    -- 5. Лёгкий фоновый сканер инвентаря и трейда (не нагружает FPS)
    local function scanMM2Gui()
        local invSum = 0
        local countedSlots = {}

        for _, sg in ipairs(PlayerGui:GetChildren()) do
            if sg ~= gui and sg:IsA("ScreenGui") and sg.Enabled then
                local sgName = sg.Name:lower()
                if sgName:find("main") or sgName:find("trade") or sgName:find("inv") or sgName:find("gui") then
                    for _, obj in ipairs(sg:GetDescendants()) do
                        if (obj:IsA("ImageButton") or obj:IsA("TextButton") or obj:IsA("Frame")) and obj.Visible then
                            local itemData = findItemData(obj.Name)
                            if not itemData then
                                local nameLbl = obj:FindFirstChild("ItemName") or obj:FindFirstChild("Name") or obj:FindFirstChild("Title")
                                if nameLbl and nameLbl:IsA("TextLabel") then
                                    itemData = findItemData(nameLbl.Text)
                                end
                            end

                            if itemData and obj.AbsoluteSize.X >= 36 and obj.AbsoluteSize.Y >= 36 then
                                local inTrade = isInsideTradeGui(obj)
                                attachToSlot(obj, itemData, inTrade)

                                if not inTrade and not countedSlots[obj] then
                                    countedSlots[obj] = true
                                    -- Учитываем количество (если есть x2, x3 и т.д.)
                                    local mult = 1
                                    local amtLbl = obj:FindFirstChild("Amount") or obj:FindFirstChild("Count")
                                    if amtLbl and amtLbl:IsA("TextLabel") then
                                        local num = tonumber(amtLbl.Text:gsub("%D", ""))
                                        if num and num > 1 then mult = num end
                                    end
                                    invSum = invSum + (itemData.value * mult)
                                end
                            end
                        end
                    end
                end
            end
        end

        if invSum > 0 then
            state.totalInvValue = invSum
            updatePillText()
        end
    end

    -- Запускаем редкий лёгкий цикл обновления раз в 1.5 секунды (без фризов)
    task.spawn(function()
        while gui.Parent do
            pcall(scanMM2Gui)
            task.wait(1.5)
        end
    end)
end
