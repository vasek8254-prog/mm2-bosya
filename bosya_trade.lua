local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local VALUES_URL = "https://gist.githubusercontent.com/vasek8254-prog/68f216b0963f560bb7e362b45c789f92/raw/mm2_values.json"
local BARS_IMAGE_URL = "https://i.ibb.co/8L031FN7/bars.jpg"
local BARS_LOCAL_FILE = "bosya_bars_v2.jpg"
local TYPE_SOUND_ID = "rbxassetid://9118823107"

for _, name in ipairs({ "MM2BarsByBosya", "BosyaMM2CleanUI", "BosyaMM2InvUI", "BosyaMM2Overlay" }) do
    local old = PlayerGui:FindFirstChild(name)
    if old then old:Destroy() end
end

local THEME = {
    Bg = Color3.fromRGB(22, 24, 30),
    BgSoft = Color3.fromRGB(34, 38, 48),
    BgHover = Color3.fromRGB(48, 53, 66),
    Border = Color3.fromRGB(68, 74, 88),
    Text = Color3.fromRGB(245, 247, 250),
    Muted = Color3.fromRGB(175, 182, 195),
    StripOuter = Color3.fromRGB(190, 194, 200),
    StripWin = Color3.fromRGB(64, 196, 122),
    StripLose = Color3.fromRGB(218, 76, 76),
    StripFair = Color3.fromRGB(115, 125, 140),
    DotStable = Color3.fromRGB(120, 175, 245),
    DotUp = Color3.fromRGB(95, 215, 130),
    DotDown = Color3.fromRGB(235, 95, 95),
    DotFluct = Color3.fromRGB(195, 130, 245),
    BadgeTop = Color3.fromRGB(46, 175, 105),
    BadgeNorm = Color3.fromRGB(70, 120, 215),
    BadgeLow = Color3.fromRGB(215, 60, 65),
    BubbleBg = Color3.fromRGB(248, 249, 252),
    BubbleText = Color3.fromRGB(26, 28, 34)
}

local state = {
    device = "PC",
    valuesEnabled = true,
    soundEnabled = true,
    itemsByKey = {},
    itemsByRarityKey = {},
    mm2Database = {},
    allTags = {},
    cardToItem = setmetatable({}, { __mode = "k" }),
    playerValueCache = {},
    selectedPlayerName = LocalPlayer.Name,
    selectedTotalValue = 0,
    inTradeNow = false,
    lastYourSum = 0,
    lastTheirSum = 0,
    savedBarsPos = nil,
    lastClickTime = 0,
    typeSeq = 0,
    lastTradeSpeechKey = ""
}

local typeSound = Instance.new("Sound")
typeSound.Name = "BosyaTypeSound"
typeSound.SoundId = TYPE_SOUND_ID
typeSound.Volume = 0.25
typeSound.Parent = SoundService

local function playTypeBlip()
    if not state.soundEnabled then return end
    pcall(function()
        typeSound.PlaybackSpeed = 0.92 + (math.random() * 0.26)
        typeSound:Play()
    end)
end

local function getViewport()
    local cam = workspace.CurrentCamera
    if cam then
        return cam.ViewportSize
    end
    return Vector2.new(800, 450)
end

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

local function evaluateItem(itemData)
    local tr = tostring(itemData.trend or "Stable"):lower()
    local dm = parseNumber(itemData.demand)
    local score = 6

    if dm then
        if dm <= 10 then
            score = math.clamp(math.floor(dm + 0.5), 0, 10)
        else
            score = math.clamp(math.floor((dm / 10) + 0.5), 0, 10)
        end
    else
        if tr:find("over") or tr:find("hyp") then
            score = 9
        elseif tr:find("ris") or tr:find("раст") or tr:find("imp") then
            score = 8
        elseif tr:find("fluct") then
            score = 5
        elseif tr:find("drop") or tr:find("under") or tr:find("пад") or tr:find("low") then
            score = 3
        else
            score = (itemData.value >= 100) and 7 or 6
        end
    end

    if tr:find("over") or tr:find("hyp") then
        score = math.min(10, score + 1)
    elseif tr:find("drop") or tr:find("under") or tr:find("пад") then
        score = math.max(1, score - 2)
    end

    local badgeText, badgeColor, isLow, verdict
    if score >= 8 then
        badgeText = "ТОП"
        badgeColor = THEME.BadgeTop
        isLow = false
        verdict = "Топ, смело бери!"
    elseif score >= 5 then
        badgeText = "НОРМ"
        badgeColor = THEME.BadgeNorm
        isLow = false
        verdict = "Норм, можно брать по цене."
    else
        badgeText = "ЛОУ"
        badgeColor = THEME.BadgeLow
        isLow = true
        verdict = "Хард-трейд, лучше не брать!"
    end

    return score, badgeText, badgeColor, isLow, verdict
end

local function getTrendMeta(trendStr)
    local t = tostring(trendStr or "Stable"):lower()
    if t:find("over") or t:find("hyp") then
        return "OVERPAID", THEME.DotUp
    elseif t:find("ris") or t:find("раст") or t:find("imp") then
        return "RISING", THEME.DotUp
    elseif t:find("drop") or t:find("under") or t:find("пад") or t:find("low") then
        return "DROPPING", THEME.DotDown
    elseif t:find("fluct") then
        return "FLUCTUATING", THEME.DotFluct
    else
        return "STABLE", THEME.DotStable
    end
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
        return 0
    end
    local ok, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok or type(decoded) ~= "table" then
        warn("[Bosya] Ошибка чтения JSON")
        return 0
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

    local function registerItem(name, val, trend, demand, rarityRaw)
        local num = parseNumber(val)
        if not name or not num or num <= 0 then return end
        local ck = cleanKey(name)
        if #ck >= 2 then
            local entry = {
                name = tostring(name),
                value = num,
                trend = tostring(trend or "Stable"),
                demand = demand,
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
        local foundName, foundVal, foundTrend, foundDemand, foundRarity

        for k, v in pairs(tbl) do
            if type(k) == "string" then
                local kl = k:lower()
                if kl == "name" or kl == "title" or kl == "item" then
                    foundName = v
                elseif kl == "value" or kl == "val" or kl == "price" or kl == "v" or kl == "supreme" then
                    foundVal = v
                elseif kl == "trend" or kl == "stability" or kl == "status" then
                    foundTrend = v
                elseif kl == "demand" or kl == "score" or kl == "rating" then
                    foundDemand = v
                elseif kl == "rarity" or kl == "tier" or kl == "category" then
                    foundRarity = v
                end
            end
        end

        if foundVal ~= nil and (foundName ~= nil or type(parentKey) == "string") then
            registerItem(foundName or parentKey, foundVal, foundTrend, foundDemand, foundRarity or currentRarity)
            return
        end

        for k, v in pairs(tbl) do
            if type(v) == "table" then
                walk(v, k, currentRarity)
            elseif type(k) == "string" and (type(v) == "number" or type(v) == "string") then
                local kl = k:lower()
                if kl ~= "updated" and kl ~= "timestamp" and kl ~= "version" then
                    registerItem(k, v, "Stable", nil, currentRarity)
                end
            end
        end
    end

    walk(decoded, nil, nil)
    print("[Bosya] Загружено цен из Gist:", count)
    return count
end

local function pickBestCandidate(ck, rarityHint)
    if rarityHint then
        local exact = state.itemsByRarityKey[rarityHint .. ":" .. ck]
        if exact then return exact end
    end

    local list = state.itemsByKey[ck]
    if not list or #list == 0 then return nil end

    if #list == 1 then
        if (rarityHint == "common" or rarityHint == "uncommon") and list[1].value > 50 and list[1].rarity ~= rarityHint then
            return nil
        end
        return list[1]
    end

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
    if not invData then return nil, 0, {} end

    local total = 0
    local totalItems = 0
    local foundList = {}
    local seenIds = {}

    local function processOwned(ownedTable, category)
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
                            id = itemId,
                            category = category,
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
        processOwned(invData.Weapons.Owned or invData.Weapons, "Weapons")
    end
    if type(invData.Pets) == "table" then
        processOwned(invData.Pets.Owned or invData.Pets, "Pets")
    end
    if not invData.Weapons and not invData.Pets then
        processOwned(invData, "Weapons")
    end

    table.sort(foundList, function(a, b) return a.sum > b.sum end)
    state.playerValueCache[playerName] = total
    return total, totalItems, foundList
end

local function sendOfferItem(itemId, category)
    local tradeFolder = ReplicatedStorage:FindFirstChild("Trade")
    local offerRemote = tradeFolder and tradeFolder:FindFirstChild("OfferItem")
    if not offerRemote then
        offerRemote = ReplicatedStorage:FindFirstChild("OfferItem", true)
    end
    if offerRemote and offerRemote:IsA("RemoteEvent") then
        pcall(function()
            offerRemote:FireServer(itemId, category or "Weapons")
        end)
        return true
    end
    return false
end

local function runAutoOffer(mode)
    if not state.inTradeNow then return "Сначала открой трейд!" end
    local theirSum = state.lastTheirSum
    if theirSum <= 0 then
        return "Подожди, пока соперник положит предметы!"
    end

    local targetSum = theirSum
    if mode == "MEGA_WIN" then
        targetSum = theirSum * 0.55
    elseif mode == "WIN" then
        targetSum = theirSum * 0.75
    elseif mode == "SMALL_WIN" then
        targetSum = theirSum * 0.90
    elseif mode == "FAIR" then
        targetSum = theirSum * 1.00
    elseif mode == "LOSE" then
        targetSum = theirSum * 1.25
    end

    local _, _, myItems = calculatePlayerInventory(LocalPlayer.Name)
    if not myItems or #myItems == 0 then
        return "Не удалось прочитать твой инвентарь."
    end

    local chosen = {}
    local currentSum = 0
    for _, item in ipairs(myItems) do
        if #chosen >= 4 then break end
        if item.value <= (targetSum - currentSum) * 1.15 and item.value >= 1 then
            table.insert(chosen, item)
            currentSum = currentSum + item.value
            if currentSum >= targetSum * 0.92 then
                break
            end
        end
    end

    if #chosen == 0 then
        return "Нет подходящих предметов под эту цель."
    end

    for _, item in ipairs(chosen) do
        sendOfferItem(item.id, item.category)
        task.wait(0.12)
    end
    return "Закинул " .. tostring(#chosen) .. " шт. на " .. fmtNum(currentSum) .. "!"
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

-- Исправленный поиск окна трейда: работает и на ПК (TradeGUI), и на телефоне (TradeGUI_Phone)
local function findActiveTradeFrame()
    for _, sg in ipairs(PlayerGui:GetChildren()) do
        if sg:IsA("ScreenGui") and sg.Enabled and sg.Name:lower():find("trade") then
            local container = sg:FindFirstChild("Container") or sg:FindFirstChild("Trade") or sg:FindFirstChild("Main")
            if container and container:IsA("GuiObject") and isTrulyVisible(container) and container.AbsoluteSize.X > 120 then
                return container
            end
            for _, child in ipairs(sg:GetChildren()) do
                if child:IsA("GuiObject") and isTrulyVisible(child) and child.AbsoluteSize.X > 120 and child.AbsoluteSize.Y > 120 then
                    return child
                end
            end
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

local function typeText(label, fullText, delayPerChar)
    state.typeSeq = state.typeSeq + 1
    local mySeq = state.typeSeq
    delayPerChar = delayPerChar or 0.022

    task.spawn(function()
        label.Text = ""
        local chars = {}
        for _, code in utf8.codes(fullText) do
            table.insert(chars, utf8.char(code))
        end

        local acc = ""
        for i = 1, #chars do
            if state.typeSeq ~= mySeq or not label.Parent then return end
            acc = acc .. chars[i]
            label.Text = acc
            if i % 2 == 1 and chars[i] ~= " " then
                playTypeBlip()
            end
            task.wait(delayPerChar)
        end
    end)
end

local pickFrame = Instance.new("Frame")
pickFrame.Size = UDim2.new(0, 300, 0, 200)
pickFrame.Position = UDim2.new(0.5, -150, 0.5, -100)
pickFrame.BackgroundColor3 = THEME.Bg
pickFrame.BorderSizePixel = 0
pickFrame.Parent = gui
Instance.new("UICorner", pickFrame).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", pickFrame).Color = THEME.Border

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

local function showStartupSplash(onDone)
    local splash = Instance.new("Frame")
    splash.Size = UDim2.new(0, 330, 0, 166)
    splash.Position = UDim2.new(0.5, -165, 0.5, -83)
    splash.BackgroundColor3 = THEME.Bg
    splash.BorderSizePixel = 0
    splash.Parent = gui
    Instance.new("UICorner", splash).CornerRadius = UDim.new(0, 12)
    Instance.new("UIStroke", splash).Color = THEME.Border

    local img = Instance.new("ImageLabel")
    img.Size = UDim2.new(0, 72, 0, 72)
    img.Position = UDim2.new(0, 14, 0, 16)
    img.BackgroundTransparency = 1
    img.Image = barsAsset
    img.ScaleType = Enum.ScaleType.Crop
    img.Parent = splash
    Instance.new("UICorner", img).CornerRadius = UDim.new(0, 12)

    local bubble = Instance.new("Frame")
    bubble.Size = UDim2.new(1, -104, 0, 72)
    bubble.Position = UDim2.new(0, 94, 0, 16)
    bubble.BackgroundColor3 = THEME.BubbleBg
    bubble.BorderSizePixel = 0
    bubble.Parent = splash
    Instance.new("UICorner", bubble).CornerRadius = UDim.new(0, 10)

    local bText = Instance.new("TextLabel")
    bText.Size = UDim2.new(1, -14, 1, -10)
    bText.Position = UDim2.new(0, 7, 0, 5)
    bText.BackgroundTransparency = 1
    bText.Text = ""
    bText.TextColor3 = THEME.BubbleText
    bText.Font = Enum.Font.GothamBold
    bText.TextSize = 12
    bText.TextWrapped = true
    bText.TextXAlignment = Enum.TextXAlignment.Left
    bText.TextYAlignment = Enum.TextYAlignment.Center
    bText.Parent = bubble

    local barBg = Instance.new("Frame")
    barBg.Size = UDim2.new(1, -28, 0, 14)
    barBg.Position = UDim2.new(0, 14, 1, -48)
    barBg.BackgroundColor3 = THEME.BgSoft
    barBg.BorderSizePixel = 0
    barBg.Parent = splash
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 7)

    local barFill = Instance.new("Frame")
    barFill.Size = UDim2.new(0.15, 0, 1, 0)
    barFill.BackgroundColor3 = THEME.StripWin
    barFill.BorderSizePixel = 0
    barFill.Parent = barBg
    Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 7)

    local stLbl = Instance.new("TextLabel")
    stLbl.Size = UDim2.new(1, -28, 0, 20)
    stLbl.Position = UDim2.new(0, 14, 1, -28)
    stLbl.BackgroundTransparency = 1
    stLbl.Text = "Загружаю базу MM2 и цены..."
    stLbl.TextColor3 = THEME.Muted
    stLbl.Font = Enum.Font.GothamBold
    stLbl.TextSize = 12
    stLbl.Parent = splash

    typeText(bText, "Привет! Я Барс от Bosya. Сейчас загружу свежие цены и помогу не слить в трейде!", 0.022)

    task.spawn(function()
        loadMM2Database()
        barFill.Size = UDim2.new(0.55, 0, 1, 0)
        local loaded = loadValues()
        barFill.Size = UDim2.new(1, 0, 1, 0)
        stLbl.Text = "Цены загружены (" .. tostring(loaded) .. " шт.) • Готово!"
        stLbl.TextColor3 = THEME.StripWin
        task.wait(1.2)
        splash:Destroy()
        onDone()
    end)
end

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
        showStartupSplash(startOverlay)
    end)
end

addDevBtn("ПК (Solara)", "PC", 52)
addDevBtn("Телефон (Delta)", "Phone", 98)
addDevBtn("Планшет", "Tablet", 144)

startOverlay = function()
    local isPhone = (state.device == "Phone")
    local isTablet = (state.device == "Tablet")

    local invFontSize = isPhone and 11 or (isTablet and 13 or 14)
    local tradeFontSize = isPhone and 12 or (isTablet and 14 or 15)
    local barsSize = isPhone and 54 or (isTablet and 80 or 90)

    -- 1. Верхняя панель
    local topHolder = Instance.new("Frame")
    topHolder.Name = "TopHolder"
    topHolder.Size = UDim2.new(0, isPhone and 320 or 450, 0, isPhone and 32 or 38)
    topHolder.Position = UDim2.new(0.5, -(isPhone and 160 or 225), 0, isPhone and 6 or 10)
    topHolder.BackgroundTransparency = 1
    topHolder.Parent = gui

    local topPill = Instance.new("TextButton")
    topPill.Size = UDim2.new(0.54, -4, 1, 0)
    topPill.BackgroundColor3 = THEME.Bg
    topPill.BackgroundTransparency = 0.08
    topPill.Text = "Вэлью: 0 (Скрыть)"
    topPill.TextColor3 = THEME.Text
    topPill.Font = Enum.Font.GothamBold
    topPill.TextSize = isPhone and 11 or 14
    topPill.Parent = topHolder
    Instance.new("UICorner", topPill).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", topPill).Color = THEME.Border

    local playerBtn = Instance.new("TextButton")
    playerBtn.Size = UDim2.new(0.36, -4, 1, 0)
    playerBtn.Position = UDim2.new(0.54, 4, 0, 0)
    playerBtn.BackgroundColor3 = THEME.BgSoft
    playerBtn.BackgroundTransparency = 0.05
    playerBtn.Text = "Игрок: " .. LocalPlayer.Name
    playerBtn.TextColor3 = THEME.Text
    playerBtn.Font = Enum.Font.GothamBold
    playerBtn.TextSize = isPhone and 11 or 13
    playerBtn.TextTruncate = Enum.TextTruncate.AtEnd
    playerBtn.Parent = topHolder
    Instance.new("UICorner", playerBtn).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", playerBtn).Color = THEME.Border

    local soundBtn = Instance.new("TextButton")
    soundBtn.Size = UDim2.new(0.10, -2, 1, 0)
    soundBtn.Position = UDim2.new(0.90, 2, 0, 0)
    soundBtn.BackgroundColor3 = THEME.BgSoft
    soundBtn.Text = "🔊"
    soundBtn.TextColor3 = THEME.Text
    soundBtn.Font = Enum.Font.GothamBold
    soundBtn.TextSize = isPhone and 13 or 15
    soundBtn.Parent = topHolder
    Instance.new("UICorner", soundBtn).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", soundBtn).Color = THEME.Border

    soundBtn.MouseButton1Click:Connect(function()
        state.soundEnabled = not state.soundEnabled
        soundBtn.Text = state.soundEnabled and "🔊" or "🔇"
    end)

    makeDraggable(topPill, topHolder, false)

    local dropdown = Instance.new("ScrollingFrame")
    dropdown.Size = UDim2.new(0.55, 0, 0, isPhone and 150 or 210)
    dropdown.Position = UDim2.new(0.45, 0, 1, 6)
    dropdown.BackgroundColor3 = THEME.Bg
    dropdown.BackgroundTransparency = 0.04
    dropdown.BorderSizePixel = 0
    dropdown.ScrollBarThickness = 4
    dropdown.Visible = false
    dropdown.CanvasSize = UDim2.new(0, 0, 0, 0)
    dropdown.Parent = topHolder
    Instance.new("UICorner", dropdown).CornerRadius = UDim.new(0, 8)
    Instance.new("UIStroke", dropdown).Color = THEME.Border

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

    -- 2. ВЕРХНЯЯ ПОЛОСКА ТРЕЙДА (WIN / LOSE / FAIR)
    local stripW = isPhone and 220 or 330
    local stripH = isPhone and 44 or 56

    local tradeStrip = Instance.new("Frame")
    tradeStrip.Name = "BosyaTradeStrip"
    tradeStrip.Size = UDim2.new(0, stripW, 0, stripH)
    tradeStrip.Position = UDim2.new(0.5, -math.floor(stripW / 2), 0, 6)
    tradeStrip.BackgroundColor3 = THEME.StripOuter
    tradeStrip.BorderSizePixel = 0
    tradeStrip.Visible = false
    tradeStrip.Parent = gui
    Instance.new("UICorner", tradeStrip).CornerRadius = UDim.new(0, 10)
    local tsStroke = Instance.new("UIStroke", tradeStrip)
    tsStroke.Color = Color3.fromRGB(140, 145, 152)
    tsStroke.Thickness = 1.5

    makeDraggable(tradeStrip, tradeStrip, false)

    local stripHeader = Instance.new("TextLabel")
    stripHeader.Size = UDim2.new(1, 0, 0, isPhone and 14 or 16)
    stripHeader.Position = UDim2.new(0, 0, 0, 1)
    stripHeader.BackgroundTransparency = 1
    stripHeader.Text = "FAIR"
    stripHeader.TextColor3 = Color3.fromRGB(32, 35, 40)
    stripHeader.Font = Enum.Font.GothamBlack
    stripHeader.TextSize = isPhone and 10 or 12
    stripHeader.Parent = tradeStrip

    local stripInner = Instance.new("Frame")
    stripInner.Size = UDim2.new(1, -8, 1, -(isPhone and 18 or 21))
    stripInner.Position = UDim2.new(0, 4, 0, isPhone and 14 or 17)
    stripInner.BackgroundColor3 = THEME.StripFair
    stripInner.BorderSizePixel = 0
    stripInner.Parent = tradeStrip
    Instance.new("UICorner", stripInner).CornerRadius = UDim.new(0, 7)

    local stripLeftLbl = Instance.new("TextLabel")
    stripLeftLbl.Size = UDim2.new(0.36, -6, 1, 0)
    stripLeftLbl.Position = UDim2.new(0, 6, 0, 0)
    stripLeftLbl.BackgroundTransparency = 1
    stripLeftLbl.Text = "0"
    stripLeftLbl.TextColor3 = Color3.new(1, 1, 1)
    stripLeftLbl.Font = Enum.Font.GothamBlack
    stripLeftLbl.TextSize = isPhone and 15 or 22
    stripLeftLbl.TextXAlignment = Enum.TextXAlignment.Left
    stripLeftLbl.Parent = stripInner

    local stripMidLbl = Instance.new("TextLabel")
    stripMidLbl.Size = UDim2.new(0.28, 0, 1, 0)
    stripMidLbl.Position = UDim2.new(0.36, 0, 0, 0)
    stripMidLbl.BackgroundTransparency = 1
    stripMidLbl.Text = "0"
    stripMidLbl.TextColor3 = Color3.new(1, 1, 1)
    stripMidLbl.Font = Enum.Font.GothamBold
    stripMidLbl.TextSize = isPhone and 11 or 15
    stripMidLbl.TextXAlignment = Enum.TextXAlignment.Center
    stripMidLbl.Parent = stripInner

    local stripRightLbl = Instance.new("TextLabel")
    stripRightLbl.Size = UDim2.new(0.36, -6, 1, 0)
    stripRightLbl.Position = UDim2.new(0.64, 0, 0, 0)
    stripRightLbl.BackgroundTransparency = 1
    stripRightLbl.Text = "0"
    stripRightLbl.TextColor3 = Color3.new(1, 1, 1)
    stripRightLbl.Font = Enum.Font.GothamBlack
    stripRightLbl.TextSize = isPhone and 15 or 22
    stripRightLbl.TextXAlignment = Enum.TextXAlignment.Right
    stripRightLbl.Parent = stripInner

    -- 3. ПАНЕЛЬ AUTO OFFER (на ПК — вертикальная справа, на телефоне — компактная горизонтальная снизу)
    local autoPanel = Instance.new("Frame")
    autoPanel.Name = "BosyaAutoOffer"
    autoPanel.BackgroundColor3 = THEME.Bg
    autoPanel.BackgroundTransparency = 0.05
    autoPanel.BorderSizePixel = 0
    autoPanel.Visible = false
    autoPanel.Parent = gui
    Instance.new("UICorner", autoPanel).CornerRadius = UDim.new(0, 9)
    Instance.new("UIStroke", autoPanel).Color = THEME.Border

    if isPhone then
        autoPanel.Size = UDim2.new(0, 330, 0, 34)
        autoPanel.Position = UDim2.new(0.5, -165, 1, -40)
    else
        autoPanel.Size = UDim2.new(0, 136, 0, 198)
        autoPanel.Position = UDim2.new(1, -148, 0.5, -99)
        local autoTitle = Instance.new("TextLabel")
        autoTitle.Size = UDim2.new(1, 0, 0, 24)
        autoTitle.BackgroundTransparency = 1
        autoTitle.Text = "AUTO OFFER"
        autoTitle.TextColor3 = THEME.Text
        autoTitle.Font = Enum.Font.GothamBlack
        autoTitle.TextSize = 12
        autoTitle.Parent = autoPanel
    end

    makeDraggable(autoPanel, autoPanel, false)

    -- 4. БАРС + ОБЛАЧКО РЕПЛИК
    local defaultBarsPos = UDim2.new(1, -(barsSize + 14), 1, -(barsSize + 14))
    state.savedBarsPos = defaultBarsPos

    local barsHolder = Instance.new("Frame")
    barsHolder.Name = "BarsHolder"
    barsHolder.Size = UDim2.new(0, barsSize, 0, barsSize)
    barsHolder.Position = defaultBarsPos
    barsHolder.BackgroundTransparency = 1
    barsHolder.Parent = gui

    local barsBtn = Instance.new("ImageButton")
    barsBtn.Size = UDim2.new(1, 0, 1, 0)
    barsBtn.BackgroundTransparency = 1
    barsBtn.Image = barsAsset
    barsBtn.ScaleType = Enum.ScaleType.Crop
    barsBtn.Parent = barsHolder
    Instance.new("UICorner", barsBtn).CornerRadius = UDim.new(0, 12)
    local bStroke = Instance.new("UIStroke", barsBtn)
    bStroke.Color = Color3.fromRGB(230, 234, 242)
    bStroke.Thickness = 2

    makeDraggable(barsBtn, barsHolder, true)

    local bubbleW = isPhone and 160 or 230
    local bubbleH = isPhone and 42 or 54

    local speechBox = Instance.new("Frame")
    speechBox.Size = UDim2.new(0, bubbleW, 0, bubbleH)
    speechBox.Position = UDim2.new(0, -(bubbleW + 8), 1, -bubbleH)
    speechBox.BackgroundColor3 = THEME.BubbleBg
    speechBox.BorderSizePixel = 0
    speechBox.Parent = barsHolder
    Instance.new("UICorner", speechBox).CornerRadius = UDim.new(0, 9)
    local spStroke = Instance.new("UIStroke", speechBox)
    spStroke.Color = Color3.fromRGB(190, 196, 206)
    spStroke.Thickness = 1

    local speechBody = Instance.new("TextLabel")
    speechBody.Size = UDim2.new(1, -12, 1, -6)
    speechBody.Position = UDim2.new(0, 6, 0, 3)
    speechBody.BackgroundTransparency = 1
    speechBody.Text = "Барс готов! Нажми на предмет для оценки 0–10."
    speechBody.TextColor3 = THEME.BubbleText
    speechBody.Font = Enum.Font.GothamBold
    speechBody.TextSize = isPhone and 9 or 12
    speechBody.TextWrapped = true
    speechBody.TextXAlignment = Enum.TextXAlignment.Left
    speechBody.TextYAlignment = Enum.TextYAlignment.Center
    speechBody.Parent = speechBox

    -- Кнопки AUTO OFFER
    local autoModes = {
        { text = isPhone and "MEGA" or "MEGA WIN", mode = "MEGA_WIN", col = Color3.fromRGB(46, 175, 105) },
        { text = isPhone and "WIN" or "WIN OFFER", mode = "WIN", col = Color3.fromRGB(64, 196, 122) },
        { text = isPhone and "SMALL" or "SMALL WIN", mode = "SMALL_WIN", col = Color3.fromRGB(85, 165, 125) },
        { text = isPhone and "FAIR" or "FAIR OFFER", mode = "FAIR", col = Color3.fromRGB(95, 110, 130) },
        { text = isPhone and "LOSE" or "LOSE OFFER", mode = "LOSE", col = Color3.fromRGB(205, 75, 75) }
    }
    for i, cfg in ipairs(autoModes) do
        local ab = Instance.new("TextButton")
        if isPhone then
            ab.Size = UDim2.new(0.2, -5, 1, -8)
            ab.Position = UDim2.new((i - 1) * 0.2, 3, 0, 4)
        else
            ab.Size = UDim2.new(1, -14, 0, 28)
            ab.Position = UDim2.new(0, 7, 0, 26 + (i - 1) * 33)
        end
        ab.BackgroundColor3 = cfg.col
        ab.Text = cfg.text
        ab.TextColor3 = Color3.new(1, 1, 1)
        ab.Font = Enum.Font.GothamBold
        ab.TextSize = isPhone and 10 or 11
        ab.Parent = autoPanel
        Instance.new("UICorner", ab).CornerRadius = UDim.new(0, 6)

        ab.MouseButton1Click:Connect(function()
            state.lastClickTime = os.clock()
            local msg = runAutoOffer(cfg.mode)
            typeText(speechBody, msg, 0.018)
        end)
    end

    local scanOptimized

    local function showBarsItem(itemData)
        state.lastClickTime = os.clock()
        local score, badgeText, _, _, verdict = evaluateItem(itemData)
        local msg = itemData.name .. " (" .. fmtNum(itemData.value) .. ") — " .. tostring(score) .. "/10 (" .. badgeText .. "). " .. verdict
        typeText(speechBody, msg, 0.018)
        speechBox.Visible = true
    end

    local function updateTradeUI(yourSum, theirSum)
        state.lastYourSum = yourSum
        state.lastTheirSum = theirSum

        local diff = theirSum - yourSum
        stripLeftLbl.Text = fmtNum(yourSum)
        stripRightLbl.Text = fmtNum(theirSum)

        local speechKey = fmtNum(yourSum) .. ":" .. fmtNum(theirSum)
        local shouldSpeak = (os.clock() - state.lastClickTime > 4) and (state.lastTradeSpeechKey ~= speechKey)

        if yourSum == 0 and theirSum == 0 then
            stripHeader.Text = "FAIR"
            stripMidLbl.Text = "0"
            stripInner.BackgroundColor3 = THEME.StripFair
            if shouldSpeak then
                state.lastTradeSpeechKey = speechKey
                typeText(speechBody, "Жду предметы в трейде...", 0.02)
            end
        elseif diff > 0.05 then
            stripHeader.Text = "WIN"
            stripMidLbl.Text = "+" .. fmtNum(diff)
            stripInner.BackgroundColor3 = THEME.StripWin
            if shouldSpeak then
                state.lastTradeSpeechKey = speechKey
                if yourSum == 0 then
                    typeText(speechBody, "Бесплатный подарок! Бери скорее!", 0.02)
                else
                    local pct = math.floor((diff / yourSum) * 100 + 0.5)
                    if pct >= 15 then
                        typeText(speechBody, "Бери скорее! Жирный вин (+" .. tostring(pct) .. "%)!", 0.02)
                    else
                        typeText(speechBody, "Хороший плюс (+" .. tostring(pct) .. "%), можно брать!", 0.02)
                    end
                end
            end
        elseif diff < -0.05 then
            stripHeader.Text = "LOSE"
            stripMidLbl.Text = "-" .. fmtNum(math.abs(diff))
            stripInner.BackgroundColor3 = THEME.StripLose
            if shouldSpeak then
                state.lastTradeSpeechKey = speechKey
                local pct = yourSum > 0 and math.floor((math.abs(diff) / yourSum) * 100 + 0.5) or 100
                if pct >= 15 then
                    typeText(speechBody, "Не соглашайся! Сильный минус (-" .. tostring(pct) .. "%).", 0.02)
                else
                    typeText(speechBody, "Небольшой луз (-" .. tostring(pct) .. "%), проси докинуть.", 0.02)
                end
            end
        else
            stripHeader.Text = "FAIR"
            stripMidLbl.Text = "0"
            stripInner.BackgroundColor3 = THEME.StripFair
            if shouldSpeak then
                state.lastTradeSpeechKey = speechKey
                typeText(speechBody, "Ровный обмен (0%). Кликни по оружию для оценки 0–10!", 0.02)
            end
        end
    end

    local function selectPlayerAndScan(plrName)
        state.selectedPlayerName = plrName
        playerBtn.Text = "Игрок: " .. plrName
        dropdown.Visible = false
        topPill.Text = "Загрузка..."

        task.spawn(function()
            local ok, total, _, topItems = pcall(calculatePlayerInventory, plrName)
            if not ok or total == nil then
                state.selectedTotalValue = 0
                updatePillText()
                if not state.inTradeNow then
                    typeText(speechBody, plrName .. ": не удалось открыть инвентарь.", 0.018)
                end
                return
            end

            state.selectedTotalValue = total
            updatePillText()

            if not state.inTradeNow then
                if #topItems > 0 then
                    local it = topItems[1]
                    typeText(speechBody, plrName .. ": " .. fmtNum(total) .. " | Топ: " .. it.name .. " (" .. fmtNum(it.sum) .. ")", 0.018)
                else
                    typeText(speechBody, plrName .. ": оценённых вещей нет.", 0.018)
                end
            end
        end)
    end

    local function rebuildPlayerList()
        for _, child in ipairs(dropdown:GetChildren()) do
            if child:IsA("TextButton") then child:Destroy() end
        end

        local list = Players:GetPlayers()
        table.sort(list, function(a, b)
            if a == LocalPlayer then return true end
            if b == LocalPlayer then return false end
            return a.Name:lower() < b.Name:lower()
        end)

        for idx, plr in ipairs(list) do
            local row = Instance.new("TextButton")
            row.Size = UDim2.new(1, 0, 0, 28)
            row.LayoutOrder = idx
            row.BackgroundColor3 = (plr.Name == state.selectedPlayerName) and THEME.BgHover or THEME.BgSoft
            local cachedVal = state.playerValueCache[plr.Name]
            local valSuffix = cachedVal and (" • " .. fmtNum(cachedVal)) or ""
            row.Text = ((plr == LocalPlayer) and (plr.Name .. " (Ты)") or plr.Name) .. valSuffix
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
        dropdown.CanvasSize = UDim2.new(0, 0, 0, #list * 32 + 12)
    end

    playerBtn.MouseButton1Click:Connect(function()
        dropdown.Visible = not dropdown.Visible
        if dropdown.Visible then rebuildPlayerList() end
    end)

    barsBtn.MouseButton1Click:Connect(function()
        state.lastClickTime = 0
        state.lastTradeSpeechKey = ""
        if state.inTradeNow and scanOptimized then
            pcall(scanOptimized)
        else
            typeText(speechBody, "Нажми на любое оружие — дам оценку 0–10 и скажу, брать или нет!", 0.018)
        end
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
                        showBarsItem(mapped.data)
                        return
                    end
                    cur = cur.Parent
                end
            end
        end
    end)

    local function attachCardOverlay(card, itemData, inTrade)
        state.cardToItem[card] = { data = itemData, inTrade = inTrade }

        local holder = card:FindFirstChild("BosyaCardOverlay")
        if not holder then
            holder = Instance.new("Frame")
            holder.Name = "BosyaCardOverlay"
            holder.Size = UDim2.new(1, 0, 1, 0)
            holder.BackgroundTransparency = 1
            holder.ZIndex = card.ZIndex + 15
            holder.Visible = state.valuesEnabled
            holder.Parent = card

            local lowStroke = Instance.new("UIStroke")
            lowStroke.Name = "LowStroke"
            lowStroke.Color = THEME.BadgeLow
            lowStroke.Thickness = 2
            lowStroke.Enabled = false
            lowStroke.Parent = holder

            local valLbl = Instance.new("TextLabel")
            valLbl.Name = "ValLbl"
            valLbl.Size = UDim2.new(0.75, 0, 0, 16)
            valLbl.Position = UDim2.new(0, 4, 0, 2)
            valLbl.BackgroundTransparency = 1
            valLbl.Font = Enum.Font.GothamBlack
            valLbl.TextColor3 = Color3.new(1, 1, 1)
            valLbl.TextSize = inTrade and tradeFontSize or invFontSize
            valLbl.TextXAlignment = Enum.TextXAlignment.Left
            valLbl.TextStrokeTransparency = 0.25
            valLbl.TextStrokeColor3 = Color3.fromRGB(10, 12, 16)
            valLbl.ZIndex = holder.ZIndex + 1
            valLbl.Parent = holder

            local trendPill = Instance.new("Frame")
            trendPill.Name = "TrendPill"
            trendPill.AnchorPoint = Vector2.new(0.5, 1)
            trendPill.Size = UDim2.new(1, -6, 0, 12)
            trendPill.Position = UDim2.new(0.5, 0, 1, -31)
            trendPill.BackgroundColor3 = Color3.fromRGB(24, 28, 36)
            trendPill.BackgroundTransparency = 0.22
            trendPill.BorderSizePixel = 0
            trendPill.ZIndex = holder.ZIndex + 1
            trendPill.Parent = holder
            Instance.new("UICorner", trendPill).CornerRadius = UDim.new(0, 4)

            local dot = Instance.new("Frame")
            dot.Name = "Dot"
            dot.Size = UDim2.new(0, 5, 0, 5)
            dot.Position = UDim2.new(0, 4, 0.5, -2)
            dot.BorderSizePixel = 0
            dot.ZIndex = trendPill.ZIndex + 1
            dot.Parent = trendPill
            Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

            local tLbl = Instance.new("TextLabel")
            tLbl.Name = "TLbl"
            tLbl.Size = UDim2.new(1, -12, 1, 0)
            tLbl.Position = UDim2.new(0, 10, 0, 0)
            tLbl.BackgroundTransparency = 1
            tLbl.Font = Enum.Font.GothamBold
            tLbl.TextColor3 = Color3.fromRGB(235, 240, 248)
            tLbl.TextSize = isPhone and 7 or 8
            tLbl.TextXAlignment = Enum.TextXAlignment.Center
            tLbl.TextTruncate = Enum.TextTruncate.AtEnd
            tLbl.ZIndex = trendPill.ZIndex + 1
            tLbl.Parent = trendPill

            local demandBadge = Instance.new("TextLabel")
            demandBadge.Name = "DemandBadge"
            demandBadge.AnchorPoint = Vector2.new(0.5, 1)
            demandBadge.Size = UDim2.new(1, -6, 0, 12)
            demandBadge.Position = UDim2.new(0.5, 0, 1, -17)
            demandBadge.BackgroundColor3 = THEME.BadgeNorm
            demandBadge.BorderSizePixel = 0
            demandBadge.Font = Enum.Font.GothamBlack
            demandBadge.TextColor3 = Color3.new(1, 1, 1)
            demandBadge.TextSize = isPhone and 7 or 9
            demandBadge.ZIndex = holder.ZIndex + 2
            demandBadge.Parent = holder
            Instance.new("UICorner", demandBadge).CornerRadius = UDim.new(0, 4)

            table.insert(state.allTags, holder)
        end

        local trendText, dotColor = getTrendMeta(itemData.trend)
        local score, badgeText, badgeColor, isLow = evaluateItem(itemData)

        holder.ValLbl.Text = fmtNum(itemData.value)
        holder.TrendPill.Dot.BackgroundColor3 = dotColor
        holder.TrendPill.TLbl.Text = trendText
        holder.DemandBadge.Text = badgeText .. " • " .. tostring(score) .. "/10"
        holder.DemandBadge.BackgroundColor3 = badgeColor
        holder.LowStroke.Enabled = isLow
        holder.Visible = state.valuesEnabled
    end

    local function clearCardTag(card)
        local oldTag = card:FindFirstChild("BosyaCardOverlay")
        if oldTag then oldTag.Visible = false end
        state.cardToItem[card] = nil
    end

    -- Адаптивное расположение в трейде (с защитой от вылета за края экрана на телефонах)
    local function updateTradeLayout(tradeFrame)
        local vp = getViewport()
        if tradeFrame then
            state.inTradeNow = true
            local tPos = tradeFrame.AbsolutePosition
            local tSize = tradeFrame.AbsoluteSize

            if isPhone then
                -- Прячем верхнюю панель на время трейда, чтобы WIN/LOSE всегда было на виду сверху
                topHolder.Visible = false

                local stripX = math.clamp(vp.X - stripW - 8, 8, math.max(8, vp.X - stripW - 8))
                tradeStrip.Position = UDim2.new(0, stripX, 0, 4)
                tradeStrip.Visible = true

                -- Барс и облачко слева от полоски, внутри экрана
                local barsX = math.max(6, stripX - barsSize - 6)
                barsHolder.Position = UDim2.new(0, barsX, 0, 4)
                if barsX >= bubbleW + 8 then
                    speechBox.Position = UDim2.new(0, -(bubbleW + 6), 0, 2)
                else
                    speechBox.Position = UDim2.new(0, 0, 1, 4)
                end

                -- AUTO OFFER — компактная нижняя полоска по центру экрана
                local autoW = math.min(vp.X - 16, 340)
                autoPanel.Size = UDim2.new(0, autoW, 0, 34)
                autoPanel.Position = UDim2.new(0.5, -math.floor(autoW / 2), 1, -38)
                autoPanel.Visible = true
            else
                local stripX = math.clamp(tPos.X + tSize.X - stripW, 10, math.max(10, vp.X - stripW - 10))
                local stripY = math.max(54, tPos.Y - stripH - 6)
                tradeStrip.Position = UDim2.new(0, stripX, 0, stripY)
                tradeStrip.Visible = true

                local barsX = math.max(8, stripX - barsSize - 10)
                local barsY = math.max(48, tPos.Y - barsSize + 4)
                barsHolder.Position = UDim2.new(0, barsX, 0, barsY)
                speechBox.Position = UDim2.new(0, -(bubbleW + 8), 1, -bubbleH)

                local autoX = math.min(tPos.X + tSize.X + 8, vp.X - 144)
                local autoY = math.clamp(tPos.Y, 54, math.max(54, vp.Y - 206))
                autoPanel.Position = UDim2.new(0, autoX, 0, autoY)
                autoPanel.Visible = true
            end
        else
            if state.inTradeNow then
                state.inTradeNow = false
                state.lastTradeSpeechKey = ""
                topHolder.Visible = true
                tradeStrip.Visible = false
                autoPanel.Visible = false
                barsHolder.Position = state.savedBarsPos or defaultBarsPos
                speechBox.Position = UDim2.new(0, -(bubbleW + 8), 1, -bubbleH)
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
            attachCardOverlay(card, itemData, inTrade)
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

        if #targets == 0 then return end

        if activeTradeFrame then
            local function sumOfferFolder(namesList)
                local folder = nil
                for _, fname in ipairs(namesList) do
                    folder = activeTradeFrame:FindFirstChild(fname, true)
                    if folder then break end
                end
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

            local yourSum = sumOfferFolder({ "YourOffer", "Offer1" })
            local theirSum = sumOfferFolder({ "TheirOffer", "Offer2" })
            updateTradeUI(yourSum, theirSum)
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

    task.spawn(function()
        selectPlayerAndScan(LocalPlayer.Name)
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and gui.Parent then
                pcall(calculatePlayerInventory, plr.Name)
                task.wait(0.6)
            end
        end
    end)

    task.spawn(function()
        while gui.Parent do
            pcall(scanOptimized)
            task.wait(state.inTradeNow and 0.6 or 1.4)
        end
    end)
end
