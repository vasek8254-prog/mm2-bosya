local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local VALUES_URL = "https://gist.githubusercontent.com/vasek8254-prog/68f216b0963f560bb7e362b45c789f92/raw/mm2_values.json"
local BARS_IMAGE_URL = "https://i.ibb.co/8L031FN7/bars.jpg"
local BARS_LOCAL_FILE = "bosya_bars_v2.jpg"

for _, name in ipairs({ "MM2BarsByBosya", "BosyaMM2CleanUI", "BosyaMM2InvUI", "BosyaMM2Overlay" }) do
    local old = PlayerGui:FindFirstChild(name)
    if old then old:Destroy() end
end

local THEME = {
    Bg = Color3.fromRGB(18, 20, 26),
    BgSoft = Color3.fromRGB(28, 31, 39),
    BgHover = Color3.fromRGB(42, 47, 58),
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
    itemsByRarityKey = {},
    mm2Database = {},
    allTags = {},
    cardToItem = setmetatable({}, { __mode = "k" }),
    selectedPlayerName = LocalPlayer.Name,
    selectedTotalValue = 0,
    selectedItemsCount = 0,
    inTradeNow = false,
    savedBarsPos = nil,
    barsQuotes = {
        "Барс на месте. Выбери ник сверху, чтобы чекнуть весь инвентарь игрока.",
        "Нажми на любое оружие в инвентаре или трейде — покажу цену и тренд.",
        "Смотри на полоску сверху трейда, чтобы не уйти в минус.",
        "Кнопка сверху скрывает и возвращает ценники без лагов."
    },
    quoteIdx = 1
}

local function loadMM2Database()
    local ok, db = pcall(function()
        local databaseFolder = ReplicatedStorage:FindFirstChild("Database")
        local syncFolder = databaseFolder and databaseFolder:FindFirstChild("Sync")
        local itemModule = syncFolder and syncFolder:FindFirstChild("Item")
        if itemModule and itemModule:IsA("ModuleScript") then
            return require(itemModule)
        end
        return nil
    end)
    if ok and type(db) == "table" then
        state.mm2Database = db
    end
end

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
    local s = tostring(str or ""):lower()
    s = (s:gsub("&", "and"))
    s = (s:gsub("%s*[xX×]%d+%s*$", ""))
    s = (s:gsub("^c%.%s*", "chroma"))
    s = (s:gsub("^c%s+", "chroma"))
    s = (s:gsub("[^%w]", ""))
    return s
end

local function normRarity(raw)
    if not raw then return nil end
    local r = tostring(raw):lower()
    if r:find("uncommon") then return "uncommon" end
    if r:find("common") then return "common" end
    if r:find("rare") then return "rare" end
    if r:find("legend") then return "legendary" end
    if r:find("godl") then return "godly" end
    if r:find("ancient") then return "ancient" end
    if r:find("vintage") then return "vintage" end
    if r:find("unique") then return "unique" end
    if r:find("chroma") then return "chroma" end
    return nil
end

local function detectCardRarity(card)
    local bar = card:FindFirstChild("ItemName", true)
    if bar and bar:IsA("GuiObject") then
        local c = bar.BackgroundColor3
        local r, g, b = c.R, c.G, c.B
        -- Сначала проверяем фиолетовый (Ancient) и розовый (Godly), чтобы они не путались с синим (Rare)
        if b > 0.5 and r > 0.25 and g < 0.35 then
            if r > 0.6 then return "godly" end
            return "ancient"
        end
        if g > r + 0.15 and g > b + 0.15 then return "uncommon" end
        if b > 0.5 and r < 0.25 then return "rare" end
        if r > 0.65 and g < 0.25 and b < 0.25 then return "legendary" end
        if r > 0.65 and g > 0.55 and b < 0.25 then return "vintage" end
        if math.abs(r - g) < 0.08 and math.abs(g - b) < 0.08 then return "common" end
    end
    return nil
end

local function parseNumber(raw)
    if type(raw) == "number" then return raw end
    if type(raw) == "string" then
        local cleaned = (raw:gsub(",", "")):gsub("%s+", "")
        if cleaned == "<1" then return 0.5 end
        local num = tonumber(cleaned)
        if num then return num end
        local matched = cleaned:match("[%d%.]+")
        if matched then return tonumber(matched) end
    end
    return nil
end

local function fmtNum(n)
    if not n then return "0" end
    if n >= 1000 then
        return tostring(math.floor(n + 0.5))
    end
    local r = math.floor(n * 10 + 0.5) / 10
    if math.abs(r - math.floor(r)) < 0.05 then
        return tostring(math.floor(r))
    end
    return string.format("%.1f", r)
end

local function isTrulyVisible(obj)
    local cur = obj
    while cur and not cur:IsA("ScreenGui") do
        if cur:IsA("GuiObject") and not cur.Visible then
            return false
        end
        cur = cur.Parent
    end
    if cur and cur:IsA("ScreenGui") then
        return cur.Enabled
    end
    return true
end

local function loadValues()
    local raw = httpFetch(VALUES_URL .. "?t=" .. tostring(os.time()))
    if not raw then
        warn("[Bosya] Не удалось загрузить mm2_values.json")
        return
    end
    local ok, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok or type(decoded) ~= "table" then
        warn("[Bosya] Ошибка чтения JSON")
        return
    end

    local count = 0

    local function addEntry(ck, entry)
        if #ck < 2 then return end
        if not state.itemsByKey[ck] then
            state.itemsByKey[ck] = {}
        end
        table.insert(state.itemsByKey[ck], entry)
        if entry.rarity then
            local rk = entry.rarity .. ":" .. ck
            if not state.itemsByRarityKey[rk] then
                state.itemsByRarityKey[rk] = entry
            end
        end
    end

    local function registerItem(name, val, trend, rarityRaw)
        local num = parseNumber(val)
        if not name or not num or num <= 0 then return end
        local ck = cleanKey(name)
        if #ck >= 2 then
            local entry = {
                name = tostring(name),
                value = num,
                trend = tostring(trend or "Стабильно"),
                rarity = normRarity(rarityRaw)
            }
            addEntry(ck, entry)

            local baseNoType = (ck:gsub("knife$", "")):gsub("gun$", "")
            if #baseNoType >= 3 and baseNoType ~= ck then
                addEntry(baseNoType, entry)
            end

            if ck:sub(1, 6) == "chroma" then
                addEntry("c" .. ck:sub(7), entry)
            end
            local noThe = (ck:gsub("^the", ""))
            if #noThe >= 3 and noThe ~= ck then
                addEntry(noThe, entry)
            end
            count = count + 1
        end
    end

    local function walk(tbl, parentKey, inheritedRarity)
        if type(tbl) ~= "table" then return end

        local currentRarity = normRarity(parentKey) or inheritedRarity
        local foundName, foundVal, foundTrend, foundRarity

        for k, v in pairs(tbl) do
            if type(k) == "string" then
                local kl = k:lower()
                if kl == "name" or kl == "title" or kl == "item" then
                    foundName = v
                elseif kl == "value" or kl == "val" or kl == "price" or kl == "v" or kl == "supreme" then
                    foundVal = v
                elseif kl == "trend" or kl == "stability" or kl == "demand" or kl == "status" then
                    foundTrend = v
                elseif kl == "rarity" or kl == "tier" or kl == "category" then
                    foundRarity = v
                end
            end
        end

        if foundVal ~= nil and (foundName ~= nil or type(parentKey) == "string") then
            registerItem(foundName or parentKey, foundVal, foundTrend, foundRarity or currentRarity)
            return
        end

        for k, v in pairs(tbl) do
            if type(v) == "table" then
                walk(v, k, currentRarity)
            elseif type(k) == "string" and (type(v) == "number" or type(v) == "string") then
                local kl = k:lower()
                if kl ~= "updated" and kl ~= "timestamp" and kl ~= "version" then
                    registerItem(k, v, "Стабильно", currentRarity)
                end
            end
        end
    end

    walk(decoded, nil, nil)
    print("[Bosya] Загружено цен из Gist:", count)
end

local function pickBestCandidate(ck, rarityHint)
    if rarityHint then
        local exact = state.itemsByRarityKey[rarityHint .. ":" .. ck]
        if exact then return exact end
    end

    local list = state.itemsByKey[ck]
    if not list or #list == 0 then return nil end

    -- Если с этим именем только 1 предмет (например, Harvester), отдаём его сразу
    if #list == 1 then
        if (rarityHint == "common" or rarityHint == "uncommon") and list[1].value > 50 and list[1].rarity ~= rarityHint then
            return nil
        end
        return list[1]
    end

    -- Если в базе несколько предметов с одним именем (например, Sunset Uncommon и Sunset Godly)
    if rarityHint == "common" or rarityHint == "uncommon" or rarityHint == "rare" then
        local bestLow = nil
        for _, e in ipairs(list) do
            if e.rarity == rarityHint then return e end
            if not bestLow or e.value < bestLow.value then
                bestLow = e
            end
        end
        if bestLow and bestLow.value > 50 and bestLow.rarity ~= rarityHint then
            return nil
        end
        return bestLow
    end

    return list[1]
end

local function findItemData(rawName, isChromaHint, rarityHint, typeHint)
    local ck = cleanKey(rawName)
    if #ck < 2 or #ck > 50 then return nil end
    local rHint = normRarity(rarityHint)
    local tHint = typeHint and tostring(typeHint):lower() or nil

    if isChromaHint and not ck:find("^chroma") then
        local chromaHit = pickBestCandidate("chroma" .. ck, "chroma")
        if chromaHit then return chromaHit end
    end

    if tHint == "knife" or tHint == "gun" then
        local typedHit = pickBestCandidate(ck .. tHint, rHint)
        if typedHit then return typedHit end
    end

    local direct = pickBestCandidate(ck, rHint)
    if direct then return direct end

    local variants = {
        (ck .. "knife"),
        (ck .. "gun"),
        (ck:gsub("knife$", "")),
        (ck:gsub("gun$", "")),
        (ck:gsub("k$", "")),
        (ck:gsub("g$", "")),
        (ck:gsub("20%d%d$", "")),
        (ck:gsub("^the", ""))
    }
    for _, v in ipairs(variants) do
        if type(v) == "string" and #v >= 3 then
            if isChromaHint then
                local ch = pickBestCandidate("chroma" .. v, "chroma")
                if ch then return ch end
            end
            local hit = pickBestCandidate(v, rHint)
            if hit then return hit end
        end
    end

    return nil
end

local function resolveInventoryItem(itemId)
    local dbEntry = state.mm2Database[itemId]
    if type(dbEntry) == "table" then
        local displayName = dbEntry.ItemName or itemId
        local rarity = dbEntry.Rarity
        local itemType = dbEntry.ItemType
        local isChroma = (dbEntry.Chroma == true) or tostring(itemId):lower():find("chroma") ~= nil
        local data = findItemData(displayName, isChroma, rarity, itemType)
        if data then return data end
    end
    local isChromaFallback = tostring(itemId):lower():find("chroma") ~= nil
    return findItemData(itemId, isChromaFallback, nil, nil)
end

local function fetchPlayerInventory(playerName)
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    if not remotes then return nil end

    local extras = remotes:FindFirstChild("Extras")
    local getFullInv = extras and extras:FindFirstChild("GetFullInventory")
    if not getFullInv then
        getFullInv = remotes:FindFirstChild("GetFullInventory", true)
    end
    if not getFullInv or not getFullInv:IsA("RemoteFunction") then
        return nil
    end

    local ok, data = pcall(function()
        return getFullInv:InvokeServer(playerName)
    end)
    if ok and type(data) == "table" then
        return data
    end
    return nil
end

local function calculatePlayerInventory(playerName)
    local invData = fetchPlayerInventory(playerName)
    if not invData then
        return nil, 0, {}
    end

    local total = 0
    local totalItems = 0
    local foundList = {}
    local seenIds = {}

    local function processOwned(ownedTable)
        if type(ownedTable) ~= "table" then return end
        for itemId, amount in pairs(ownedTable) do
            if not seenIds[itemId] then
                seenIds[itemId] = true
                local qty = tonumber(amount) or 1
                if qty > 0 then
                    local data = resolveInventoryItem(itemId)
                    if data then
                        local sum = data.value * qty
                        total = total + sum
                        totalItems = totalItems + qty
                        table.insert(foundList, {
                            name = data.name,
                            value = data.value,
                            qty = qty,
                            sum = sum
                        })
                    end
                end
            end
        end
    end

    if type(invData.Weapons) == "table" then
        processOwned(invData.Weapons.Owned or invData.Weapons)
    end
    if type(invData.Pets) == "table" then
        processOwned(invData.Pets.Owned or invData.Pets)
    end
    if not invData.Weapons and not invData.Pets then
        processOwned(invData)
    end

    table.sort(foundList, function(a, b)
        return a.sum > b.sum
    end)

    return total, totalItems, foundList
end

local function getCardQuantity(card)
    local amt = card:FindFirstChild("Amount", true) or card:FindFirstChild("Count", true)
    if amt and amt:IsA("TextLabel") and isTrulyVisible(amt) then
        local numStr = amt.Text:match("(%d+)")
        if numStr then
            local n = tonumber(numStr)
            if n and n > 1 then return n end
        end
    end
    return 1
end

local function findActiveTradeFrame()
    local tradeGui = PlayerGui:FindFirstChild("TradeGUI") or PlayerGui:FindFirstChild("TradeGUI_Phone")
    if tradeGui and tradeGui:IsA("ScreenGui") and tradeGui.Enabled then
        local container = tradeGui:FindFirstChild("Container")
        if container and container:IsA("GuiObject") and isTrulyVisible(container) then
            return container
        end
    end
    return nil
end

local function getTargetContainers()
    local targets = {}
    local mainGui = PlayerGui:FindFirstChild("MainGUI")
    if mainGui and mainGui:IsA("ScreenGui") and mainGui.Enabled then
        for _, pathName in ipairs({ "Inventory", "ViewProfile" }) do
            local found = mainGui:FindFirstChild(pathName, true)
            if found and found:IsA("GuiObject") and isTrulyVisible(found) then
                table.insert(targets, { container = found, inTrade = false })
            end
        end
    end

    local tradeFrame = findActiveTradeFrame()
    if tradeFrame then
        table.insert(targets, { container = tradeFrame, inTrade = true })
    end
    return targets, tradeFrame
end

local function makeDraggable(handle, target, saveBarsPos)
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
            if saveBarsPos and not state.inTradeNow then
                state.savedBarsPos = target.Position
            end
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
            loadMM2Database()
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

    local invFontSize = isPhone and 14 or (isTablet and 16 or 17)
    local tradeFontSize = isPhone and 17 or (isTablet and 19 or 21)
    local barsSize = isPhone and 80 or (isTablet and 100 or 112)

    local topHolder = Instance.new("Frame")
    topHolder.Name = "TopHolder"
    topHolder.Size = UDim2.new(0, isPhone and 330 or 430, 0, isPhone and 36 or 40)
    topHolder.Position = UDim2.new(0.5, -(isPhone and 165 or 215), 0, 12)
    topHolder.BackgroundTransparency = 1
    topHolder.Parent = gui

    local topPill = Instance.new("TextButton")
    topPill.Size = UDim2.new(0.62, -4, 1, 0)
    topPill.Position = UDim2.new(0, 0, 0, 0)
    topPill.BackgroundColor3 = THEME.Bg
    topPill.BackgroundTransparency = 0.08
    topPill.Text = "Вэлью: 0 (Скрыть)"
    topPill.TextColor3 = THEME.Text
    topPill.Font = Enum.Font.GothamBold
    topPill.TextSize = isPhone and 13 or 15
    topPill.Parent = topHolder
    Instance.new("UICorner", topPill).CornerRadius = UDim.new(0, 8)
    local tpStroke = Instance.new("UIStroke", topPill)
    tpStroke.Color = THEME.Border
    tpStroke.Thickness = 1

    local playerBtn = Instance.new("TextButton")
    playerBtn.Size = UDim2.new(0.38, -4, 1, 0)
    playerBtn.Position = UDim2.new(0.62, 4, 0, 0)
    playerBtn.BackgroundColor3 = THEME.BgSoft
    playerBtn.BackgroundTransparency = 0.05
    playerBtn.Text = "Игрок: " .. LocalPlayer.Name
    playerBtn.TextColor3 = THEME.Text
    playerBtn.Font = Enum.Font.GothamBold
    playerBtn.TextSize = isPhone and 12 or 14
    playerBtn.TextTruncate = Enum.TextTruncate.AtEnd
    playerBtn.Parent = topHolder
    Instance.new("UICorner", playerBtn).CornerRadius = UDim.new(0, 8)
    local pbStroke = Instance.new("UIStroke", playerBtn)
    pbStroke.Color = THEME.Border
    pbStroke.Thickness = 1

    makeDraggable(topPill, topHolder, false)

    local dropdown = Instance.new("ScrollingFrame")
    dropdown.Size = UDim2.new(0.55, 0, 0, isPhone and 170 or 220)
    dropdown.Position = UDim2.new(0.45, 0, 1, 6)
    dropdown.BackgroundColor3 = THEME.Bg
    dropdown.BackgroundTransparency = 0.04
    dropdown.BorderSizePixel = 0
    dropdown.ScrollBarThickness = 4
    dropdown.Visible = false
    dropdown.CanvasSize = UDim2.new(0, 0, 0, 0)
    dropdown.Parent = topHolder
    Instance.new("UICorner", dropdown).CornerRadius = UDim.new(0, 8)
    local ddStroke = Instance.new("UIStroke", dropdown)
    ddStroke.Color = THEME.Border
    ddStroke.Thickness = 1

    local ddLayout = Instance.new("UIListLayout", dropdown)
    ddLayout.Padding = UDim.new(0, 4)
    ddLayout.SortOrder = Enum.SortOrder.LayoutOrder

    local ddPad = Instance.new("UIPadding", dropdown)
    ddPad.PaddingTop = UDim.new(0, 6)
    ddPad.PaddingBottom = UDim.new(0, 6)
    ddPad.PaddingLeft = UDim.new(0, 6)
    ddPad.PaddingRight = UDim.new(0, 6)

    local function updatePillText()
        local suffix = state.valuesEnabled and "(Скрыть)" or "(Показать)"
        topPill.Text = "Вэлью: " .. fmtNum(state.selectedTotalValue) .. " " .. suffix
    end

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

    -- ОТДЕЛЬНАЯ ПОЛОСКА ТРЕЙДА
    local stripW = isPhone and 320 or 440
    local stripH = isPhone and 62 or 70

    local tradeStrip = Instance.new("Frame")
    tradeStrip.Name = "BosyaTradeStrip"
    tradeStrip.Size = UDim2.new(0, stripW, 0, stripH)
    tradeStrip.Position = UDim2.new(0.5, -math.floor(stripW / 2), 0, 62)
    tradeStrip.BackgroundColor3 = THEME.Bg
    tradeStrip.BackgroundTransparency = 0.04
    tradeStrip.BorderSizePixel = 0
    tradeStrip.Visible = false
    tradeStrip.Parent = gui
    Instance.new("UICorner", tradeStrip).CornerRadius = UDim.new(0, 10)
    local tsStroke = Instance.new("UIStroke", tradeStrip)
    tsStroke.Color = THEME.Border
    tsStroke.Thickness = 1.5

    makeDraggable(tradeStrip, tradeStrip, false)

    local stripGiveLbl = Instance.new("TextLabel")
    stripGiveLbl.Size = UDim2.new(0.34, -8, 0, 24)
    stripGiveLbl.Position = UDim2.new(0, 10, 0, 6)
    stripGiveLbl.BackgroundTransparency = 1
    stripGiveLbl.Text = "Даёшь: 0"
    stripGiveLbl.TextColor3 = THEME.Text
    stripGiveLbl.Font = Enum.Font.GothamBold
    stripGiveLbl.TextSize = isPhone and 12 or 14
    stripGiveLbl.TextXAlignment = Enum.TextXAlignment.Left
    stripGiveLbl.Parent = tradeStrip

    local stripVerdictLbl = Instance.new("TextLabel")
    stripVerdictLbl.Size = UDim2.new(0.32, 0, 0, 24)
    stripVerdictLbl.Position = UDim2.new(0.34, 0, 0, 6)
    stripVerdictLbl.BackgroundTransparency = 1
    stripVerdictLbl.Text = "РОВНО (0)"
    stripVerdictLbl.TextColor3 = THEME.Stable
    stripVerdictLbl.Font = Enum.Font.GothamBold
    stripVerdictLbl.TextSize = isPhone and 13 or 16
    stripVerdictLbl.TextXAlignment = Enum.TextXAlignment.Center
    stripVerdictLbl.Parent = tradeStrip

    local stripTakeLbl = Instance.new("TextLabel")
    stripTakeLbl.Size = UDim2.new(0.34, -10, 0, 24)
    stripTakeLbl.Position = UDim2.new(0.66, 0, 0, 6)
    stripTakeLbl.BackgroundTransparency = 1
    stripTakeLbl.Text = "Получаешь: 0"
    stripTakeLbl.TextColor3 = THEME.Text
    stripTakeLbl.Font = Enum.Font.GothamBold
    stripTakeLbl.TextSize = isPhone and 12 or 14
    stripTakeLbl.TextXAlignment = Enum.TextXAlignment.Right
    stripTakeLbl.Parent = tradeStrip

    local stripBarBg = Instance.new("Frame")
    stripBarBg.Size = UDim2.new(1, -20, 0, 14)
    stripBarBg.Position = UDim2.new(0, 10, 0, 34)
    stripBarBg.BackgroundColor3 = THEME.BgSoft
    stripBarBg.BorderSizePixel = 0
    stripBarBg.Parent = tradeStrip
    Instance.new("UICorner", stripBarBg).CornerRadius = UDim.new(0, 6)
    local sbStroke = Instance.new("UIStroke", stripBarBg)
    sbStroke.Color = THEME.Border
    sbStroke.Thickness = 1

    local stripBarFill = Instance.new("Frame")
    stripBarFill.Size = UDim2.new(0.5, 0, 1, 0)
    stripBarFill.BackgroundColor3 = THEME.Stable
    stripBarFill.BorderSizePixel = 0
    stripBarFill.Parent = stripBarBg
    Instance.new("UICorner", stripBarFill).CornerRadius = UDim.new(0, 6)

    local stripCenterLine = Instance.new("Frame")
    stripCenterLine.Size = UDim2.new(0, 2, 1, 4)
    stripCenterLine.Position = UDim2.new(0.5, -1, 0, -2)
    stripCenterLine.BackgroundColor3 = THEME.Text
    stripCenterLine.BorderSizePixel = 0
    stripCenterLine.ZIndex = stripBarFill.ZIndex + 2
    stripCenterLine.Parent = stripBarBg

    local scaleLbls = {
        { text = "ЛУЗ", align = Enum.TextXAlignment.Left },
        { text = "РОВНО", align = Enum.TextXAlignment.Center },
        { text = "ВИН", align = Enum.TextXAlignment.Right }
    }
    for _, sc in ipairs(scaleLbls) do
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -20, 0, 14)
        l.Position = UDim2.new(0, 10, 1, -16)
        l.BackgroundTransparency = 1
        l.Text = sc.text
        l.TextColor3 = THEME.Muted
        l.Font = Enum.Font.GothamBold
        l.TextSize = 10
        l.TextXAlignment = sc.align
        l.Parent = tradeStrip
    end

    -- Барс + облачко реплик
    local defaultBarsPos = UDim2.new(1, -(barsSize + 18), 1, -(barsSize + 18))
    state.savedBarsPos = defaultBarsPos

    local barsHolder = Instance.new("Frame")
    barsHolder.Name = "BarsHolder"
    barsHolder.Size = UDim2.new(0, barsSize, 0, barsSize)
    barsHolder.Position = defaultBarsPos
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

    makeDraggable(barsBtn, barsHolder, true)

    local speechW = isPhone and 230 or 280
    local speechH = isPhone and 68 or 74

    local speechBox = Instance.new("Frame")
    speechBox.Size = UDim2.new(0, speechW, 0, speechH)
    speechBox.Position = UDim2.new(1, -speechW, 0, -(speechH + 8))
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
    speechTitle.TextTruncate = Enum.TextTruncate.AtEnd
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

    local scanOptimized

    local function showBarsItem(itemData, isTrade)
        local prefix = isTrade and "[Трейд] " or ""
        speechTitle.Text = prefix .. itemData.name .. " • " .. fmtNum(itemData.value)
        speechTitle.TextColor3 = THEME.Text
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

    local function updateTradeStrip(yourSum, theirSum)
        local diff = theirSum - yourSum
        local totalSum = yourSum + theirSum
        local ratio = 0.5
        if totalSum > 0 then
            ratio = math.clamp(theirSum / totalSum, 0.04, 0.96)
        end

        stripGiveLbl.Text = "Даёшь: " .. fmtNum(yourSum)
        stripTakeLbl.Text = "Получаешь: " .. fmtNum(theirSum)
        stripBarFill.Size = UDim2.new(ratio, 0, 1, 0)

        if yourSum == 0 and theirSum == 0 then
            stripVerdictLbl.Text = "ЖДУ ПРЕДМЕТЫ"
            stripVerdictLbl.TextColor3 = THEME.Muted
            stripBarFill.BackgroundColor3 = THEME.Border
        elseif diff > 0.05 then
            stripVerdictLbl.Text = "ВИН (+" .. fmtNum(diff) .. ")"
            stripVerdictLbl.TextColor3 = THEME.Up
            stripBarFill.BackgroundColor3 = THEME.Up
        elseif diff < -0.05 then
            stripVerdictLbl.Text = "ЛУЗ (-" .. fmtNum(math.abs(diff)) .. ")"
            stripVerdictLbl.TextColor3 = THEME.Down
            stripBarFill.BackgroundColor3 = THEME.Down
        else
            stripVerdictLbl.Text = "РОВНО (0)"
            stripVerdictLbl.TextColor3 = THEME.Stable
            stripBarFill.BackgroundColor3 = THEME.Stable
        end
    end

    local function selectPlayerAndScan(plrName)
        state.selectedPlayerName = plrName
        playerBtn.Text = "Игрок: " .. plrName
        dropdown.Visible = false
        topPill.Text = "Загрузка..."

        task.spawn(function()
            local ok, total, qty, topItems = pcall(calculatePlayerInventory, plrName)
            if not ok or total == nil then
                state.selectedTotalValue = 0
                updatePillText()
                speechTitle.Text = plrName
                speechTitle.TextColor3 = THEME.Text
                speechBody.Text = "Не удалось получить инвентарь игрока."
                speechBody.TextColor3 = THEME.Down
                return
            end

            state.selectedTotalValue = total
            state.selectedItemsCount = qty
            updatePillText()

            speechTitle.Text = plrName .. " • " .. fmtNum(total) .. " (" .. tostring(qty) .. " шт.)"
            speechTitle.TextColor3 = THEME.Text
            if #topItems > 0 then
                local parts = {}
                for i = 1, math.min(3, #topItems) do
                    local it = topItems[i]
                    local qStr = it.qty > 1 and (" x" .. it.qty) or ""
                    table.insert(parts, it.name .. qStr .. " (" .. fmtNum(it.sum) .. ")")
                end
                speechBody.Text = "Топ: " .. table.concat(parts, ", ")
                speechBody.TextColor3 = THEME.Text
            else
                speechBody.Text = "Оценённых предметов не найдено."
                speechBody.TextColor3 = THEME.Muted
            end
        end)
    end

    local function rebuildPlayerList()
        for _, child in ipairs(dropdown:GetChildren()) do
            if child:IsA("TextButton") then
                child:Destroy()
            end
        end

        local list = Players:GetPlayers()
        table.sort(list, function(a, b)
            if a == LocalPlayer then return true end
            if b == LocalPlayer then return false end
            return a.Name:lower() < b.Name:lower()
        end)

        for idx, plr in ipairs(list) do
            local row = Instance.new("TextButton")
            row.Size = UDim2.new(1, 0, 0, 30)
            row.LayoutOrder = idx
            row.BackgroundColor3 = (plr.Name == state.selectedPlayerName) and THEME.BgHover or THEME.BgSoft
            row.Text = (plr == LocalPlayer) and (plr.Name .. " (Ты)") or plr.Name
            row.TextColor3 = THEME.Text
            row.Font = Enum.Font.GothamBold
            row.TextSize = 13
            row.TextXAlignment = Enum.TextXAlignment.Left
            row.Parent = dropdown
            Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

            local pad = Instance.new("UIPadding", row)
            pad.PaddingLeft = UDim.new(0, 8)

            row.MouseButton1Click:Connect(function()
                selectPlayerAndScan(plr.Name)
            end)
        end

        dropdown.CanvasSize = UDim2.new(0, 0, 0, #list * 34 + 12)
    end

    playerBtn.MouseButton1Click:Connect(function()
        dropdown.Visible = not dropdown.Visible
        if dropdown.Visible then
            rebuildPlayerList()
        end
    end)

    barsBtn.MouseButton1Click:Connect(function()
        if state.inTradeNow and scanOptimized then
            pcall(scanOptimized)
        end
        state.quoteIdx = (state.quoteIdx % #state.barsQuotes) + 1
        speechTitle.Text = "Барс • By Bosya"
        speechTitle.TextColor3 = THEME.Text
        speechBody.Text = state.barsQuotes[state.quoteIdx]
        speechBody.TextColor3 = THEME.Muted
        speechBox.Visible = true
    end)

    local clickConn
    clickConn = UserInputService.InputBegan:Connect(function(input)
        if not gui.Parent then
            clickConn:Disconnect()
            return
        end
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end

        local pos = input.Position
        local objects = PlayerGui:GetGuiObjectsAtPosition(pos.X, pos.Y)
        for _, obj in ipairs(objects) do
            if not obj:IsDescendantOf(gui) then
                local cur = obj
                for _ = 1, 5 do
                    if not cur or cur:IsA("ScreenGui") then break end
                    local mapped = state.cardToItem[cur]
                    if mapped and isTrulyVisible(cur) then
                        showBarsItem(mapped.data, mapped.inTrade)
                        return
                    end
                    cur = cur.Parent
                end
            end
        end
    end)

    local function attachPriceTag(card, itemData, inTrade)
        state.cardToItem[card] = { data = itemData, inTrade = inTrade }

        local tag = card:FindFirstChild("BosyaPriceTag")
        if not tag then
            tag = Instance.new("TextLabel")
            tag.Name = "BosyaPriceTag"
            tag.AnchorPoint = Vector2.new(1, 0)
            tag.AutomaticSize = Enum.AutomaticSize.X
            tag.Size = UDim2.new(0, 24, 0, inTrade and 22 or 20)
            tag.Position = UDim2.new(1, -3, 0, 3)
            tag.BackgroundColor3 = THEME.Bg
            tag.BackgroundTransparency = 0.1
            tag.BorderSizePixel = 0
            tag.Font = Enum.Font.GothamBold
            tag.TextColor3 = THEME.Text
            tag.TextSize = inTrade and tradeFontSize or invFontSize
            tag.ZIndex = card.ZIndex + 15
            tag.Visible = state.valuesEnabled
            tag.Parent = card
            Instance.new("UICorner", tag).CornerRadius = UDim.new(0, 5)
            local pad = Instance.new("UIPadding", tag)
            pad.PaddingLeft = UDim.new(0, 5)
            pad.PaddingRight = UDim.new(0, 5)
            table.insert(state.allTags, tag)
        end
        tag.Text = fmtNum(itemData.value)
        tag.Visible = state.valuesEnabled
    end

    local function clearCardTag(card)
        local oldTag = card:FindFirstChild("BosyaPriceTag")
        if oldTag then oldTag.Visible = false end
        state.cardToItem[card] = nil
    end

    local function updateTradeLayout(tradeFrame)
        if tradeFrame then
            state.inTradeNow = true
            local tPos = tradeFrame.AbsolutePosition
            local tSize = tradeFrame.AbsoluteSize

            local stripX = math.max(10, tPos.X + (tSize.X / 2) - (stripW / 2))
            local stripY = math.max(58, tPos.Y - stripH - 10)
            tradeStrip.Position = UDim2.new(0, stripX, 0, stripY)
            tradeStrip.Visible = true

            local barsX = math.max(8, stripX - barsSize - 10)
            local barsY = math.max(58, stripY + stripH - barsSize)
            barsHolder.Position = UDim2.new(0, barsX, 0, barsY)
            speechBox.Position = UDim2.new(0, 0, 0, -(speechH + 8))
        else
            if state.inTradeNow then
                state.inTradeNow = false
                tradeStrip.Visible = false
                barsHolder.Position = state.savedBarsPos or defaultBarsPos
                speechBox.Position = UDim2.new(1, -speechW, 0, -(speechH + 8))
            end
        end
    end

    local function processCard(card, inTrade)
        local itemNameObj = card:FindFirstChild("ItemName", true)
        if not itemNameObj or not isTrulyVisible(itemNameObj) then
            clearCardTag(card)
            return nil
        end

        local lbl = itemNameObj:IsA("TextLabel") and itemNameObj or itemNameObj:FindFirstChild("Label") or itemNameObj:FindFirstChildWhichIsA("TextLabel")
        if not lbl or #lbl.Text < 2 then
            clearCardTag(card)
            return nil
        end

        local existing = state.cardToItem[card]
        if existing and existing.rawText == lbl.Text then
            return existing.data
        end

        local isChroma = card:FindFirstChild("Chroma", true) ~= nil
        local rarityHint = detectCardRarity(card)
        local itemData = findItemData(lbl.Text, isChroma, rarityHint, nil)
        if not itemData and state.mm2Database[card.Name] and card.Name ~= "Fade" then
            itemData = resolveInventoryItem(card.Name)
        end

        if itemData then
            attachPriceTag(card, itemData, inTrade)
            state.cardToItem[card].rawText = lbl.Text
            return itemData
        else
            clearCardTag(card)
        end
        return nil
    end

    scanOptimized = function()
        local targets, activeTradeFrame = getTargetContainers()
        updateTradeLayout(activeTradeFrame)

        if #targets == 0 then
            return
        end

        if activeTradeFrame then
            local function sumOfferFolder(folderName)
                local folder = activeTradeFrame:FindFirstChild(folderName, true)
                if not folder then return 0 end
                local s = 0
                local seen = {}
                for _, obj in ipairs(folder:GetDescendants()) do
                    if obj.Name == "ItemName" and obj.Parent and obj.Parent:IsA("GuiObject") then
                        local card = obj.Parent
                        if card.Name == "Container" and card.Parent and card.Parent:IsA("GuiObject") then
                            card = card.Parent
                        end
                        if not seen[card] then
                            seen[card] = true
                            if isTrulyVisible(card) then
                                local data = processCard(card, true)
                                if data then
                                    s = s + (data.value * getCardQuantity(card))
                                end
                            else
                                clearCardTag(card)
                            end
                        end
                    end
                end
                return s
            end

            local yourSum = sumOfferFolder("YourOffer")
            local theirSum = sumOfferFolder("TheirOffer")
            updateTradeStrip(yourSum, theirSum)
        end

        for _, t in ipairs(targets) do
            for _, obj in ipairs(t.container:GetDescendants()) do
                if obj.Name == "ItemName" and obj.Parent and obj.Parent:IsA("GuiObject") then
                    local card = obj.Parent
                    if card.Name == "Container" and card.Parent and card.Parent:IsA("GuiObject") then
                        card = card.Parent
                    end
                    if card.AbsoluteSize.X >= 32 and card.AbsoluteSize.X <= 300 then
                        if isTrulyVisible(card) then
                            processCard(card, t.inTrade)
                        else
                            clearCardTag(card)
                        end
                    end
                end
            end
        end
    end

    selectPlayerAndScan(LocalPlayer.Name)

    task.spawn(function()
        while gui.Parent do
            pcall(scanOptimized)
            task.wait(state.inTradeNow and 0.6 or 1.4)
        end
    end)
end
