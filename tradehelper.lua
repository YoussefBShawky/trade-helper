if getgenv().VexalTradeHelperLoaded then
    warn("Trade Helper is already running.")
    return
end
getgenv().VexalTradeHelperLoaded = true

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

local function safeRequire(instance)
    if not instance then return nil end
    local ok, mod = pcall(require, instance)
    return ok and mod or nil
end

local function safeCopy(text)
    local copyFn = setclipboard or toclipboard or set_clipboard
    if type(copyFn) == "function" then
        pcall(copyFn, text)
    end
end

local function safeHttpGet(url)
    local reqFn = (type(game.HttpGet) == "function" and function(u) return game:HttpGet(u) end)
        or (type(syn) == "table" and type(syn.request) == "function" and function(u)
            local res = syn.request({ Url = u, Method = "GET" })
            return res and res.Body
        end)
        or (type(request) == "function" and function(u)
            local res = request({ Url = u, Method = "GET" })
            return res and res.Body
        end)

    if not reqFn then return nil end
    local ok, body = pcall(reqFn, url)
    return ok and body or nil
end

-- Soft place check (warns instead of kicking)
local collectionFolder = ReplicatedStorage:FindFirstChild("Collection")
local placesFolder = ReplicatedStorage:FindFirstChild("Places")
local placeEnum = placesFolder and safeRequire(placesFolder:FindFirstChild("PlaceEnum"))
local placeService = placesFolder and safeRequire(placesFolder:FindFirstChild("PlaceService"))

if placeService and placeEnum and type(placeService.IsThisPlace) == "function" then
    local okPlace, inTrading = pcall(placeService.IsThisPlace, placeEnum.Trading)
    if okPlace and not inTrading then
        warn("[TradeHelper] Not detected in Trading place; some trade-specific data may be limited.")
    end
end

local ItemDatabase = collectionFolder and safeRequire(collectionFolder:FindFirstChild("ItemDatabase"))
local PlayerCollection = collectionFolder and safeRequire(collectionFolder:FindFirstChild("PlayerCollectionService"))

if not ItemDatabase then
    warn("[TradeHelper] ItemDatabase could not be loaded.")
end

local myItems = {}
if PlayerCollection and type(PlayerCollection.GetCollection) == "function" then
    local okCol, col = pcall(PlayerCollection.GetCollection)
    if okCol and type(col) == "table" then
        myItems = col
    end
end

local valueData = {}
local rawData = safeHttpGet("https://vexal.fun/files/d/valueList.json")
if type(rawData) == "string" and rawData ~= "" then
    local okDecode, decoded = pcall(function()
        return HttpService:JSONDecode(rawData)
    end)
    if okDecode and type(decoded) == "table" then
        valueData = decoded
    else
        warn("[TradeHelper] Failed to parse valueList.json.")
    end
else
    warn("[TradeHelper] Could not fetch valueList.json; values will show as Not Found.")
end

local function scanInventory()
    local colorKeywords = {
        "Purple", "Blue", "Yellow", "Gold", "Red", "Green",
        "Pink", "Orange", "Black", "White", "Cyan", "Magenta"
    }
    local idMap = {
        ["SG"] = "Sniper",
        ["G"]  = "Gun",
        ["K"]  = "Knife",
        ["LC"] = "Case",
        ["CD"] = "Banner",
        ["C"]  = "Case"
    }

    local function getCleanName(color, name, idName)
        local raw = table.concat({ color or "", name or "", idName or "" }, " ")
        local seen = {}
        local result = {}
        for word in raw:gmatch("%S+") do
            local upper = string.upper(word)
            if not seen[upper] then
                table.insert(result, word)
                seen[upper] = true
            end
        end
        return table.concat(result, " ")
    end

    local function fetchValue(color, name, idName)
        local fallbackLabel = getCleanName(color, name, idName)
        if type(valueData) ~= "table" or #valueData == 0 then
            return "Not Found", fallbackLabel
        end

        local typeFallback = (idName == "Gun" and "Revolver") or (idName == "Knife" and "Axe") or ""
        local checks = {
            { color, name, idName },
            { name, idName, color },
            { color, name, typeFallback },
            { name, typeFallback, color }
        }

        for _, set in ipairs(checks) do
            local query = getCleanName(set[1], set[2], set[3])
            if query ~= "" then
                local upperQuery = string.upper(query)
                for _, entry in ipairs(valueData) do
                    if type(entry) == "table" then
                        local apiName = string.upper(tostring(entry.pets or ""))
                        local allMatch = true
                        for word in upperQuery:gmatch("%S+") do
                            if not apiName:find(word, 1, true) then
                                allMatch = false
                                break
                            end
                        end
                        if allMatch then
                            return entry.value or "N/A", query
                        end
                    end
                end
            end
        end

        return "Not Found", fallbackLabel
    end

    local results = {}
    local calculatedInventory = {}

    if not ItemDatabase or type(ItemDatabase.getEntry) ~= "function" then
        return results, calculatedInventory
    end

    for i = 1, #myItems do
        local item = myItems[i]
        if type(item) == "table" and item.Id ~= nil then
            local okInfo, info = pcall(ItemDatabase.getEntry, item.Id)
            if okInfo and type(info) == "table" then
                local baseName = tostring(info.DisplayName or "")
                local uiName = tostring(info.DisplayNameOverride or info.DisplayName or "")
                local foundColor = ""

                for _, color in ipairs(colorKeywords) do
                    if string.find(string.lower(baseName), string.lower(color), 1, true) then
                        foundColor = color
                        break
                    end
                end

                local prefix = string.match(tostring(item.Id), "^%a+") or ""
                local idName = idMap[prefix] or ""
                local itemValue, finalName = fetchValue(foundColor, uiName, idName)

                local last = results[#results]
                if last and last.name == finalName and last.value == itemValue then
                    last.stop = i
                else
                    table.insert(results, {
                        start = i,
                        stop = i,
                        name = finalName,
                        value = itemValue
                    })
                end

                table.insert(calculatedInventory, {
                    Index = i,
                    Name = finalName,
                    Value = itemValue
                })
            end
        end
    end

    return results, calculatedInventory
end

local grouped, fullList = scanInventory()

local uiSource = safeHttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua")
if not uiSource then
    warn("[TradeHelper] Failed to download WindUI.")
    return
end

local WindUI = loadstring(uiSource)()
local Window = WindUI:CreateWindow({
    Title = "Murder vs Sheriff Duels - Trade Helper",
    Icon = "rbxassetid://139687752061139",
    Author = "by Vexal Scripts",
    Folder = "MVSDTRADEHELPERVEXALSCRIPTS",
    Size = UDim2.fromOffset(650, 430),
    MinSize = Vector2.new(450, 250),
    MaxSize = Vector2.new(850, 560),
    Transparent = true,
    Theme = "Sky",
    Resizable = true,
    SideBarWidth = 200,
    BackgroundImageTransparency = 0.42,
    HideSearchBar = true,
    ScrollBarEnabled = false,
    User = {
        Enabled = true,
        Anonymous = false,
        Callback = function() end,
    },
})

Window:EditOpenButton({
    Title = "Vexal",
    Icon = "rbxassetid://139687752061139",
    CornerRadius = UDim.new(0, 16),
    StrokeThickness = 2,
    Color = ColorSequence.new(
        Color3.fromHex("0A1128"),
        Color3.fromHex("4B0082")
    ),
    OnlyMobile = false,
    Enabled = true,
    Draggable = true,
})

Window:Tag({
    Title = "NEW UPDATE",
    Icon = "shield-check",
    Color = Color3.fromHex("#30aaff"),
    Radius = 5,
})

local Welcome = Window:Tab({
    Title = "Welcome",
    Icon = "shield-user",
    Locked = false,
})

Welcome:Paragraph({
    Title = "Welcome to Vexal Scripts!!",
    Desc = "We hope you find this script useful, if you find any issues please report them below to my discord by making a ticket, thank you for using us!",
    Color = "Blue",
    Image = "rbxassetid://139687752061139",
    ImageSize = 60,
    Locked = false,
    Buttons = {
        {
            Icon = "link",
            Title = "Copy our Discord Link",
            Callback = function()
                safeCopy("https://dsc.gg/vexalscripts")
            end,
        }
    }
})

local ControlsTab = Window:Tab({
    Title = "My Inventory Controls",
    Icon = "settings",
})

local DatabaseTab = Window:Tab({
    Title = "123 Demands",
    Icon = "circle-check-big",
})

local ResultsTab = Window:Tab({
    Title = "Results",
    Icon = "list",
})

local LogParagraph = ResultsTab:Paragraph({
    Title = "Inventory Log",
    Desc = "Waiting for you to click some buttons!",
    Color = "Blue",
})

WindUI:Notify({
    Title = "Welcome to Vexal Scripts MVSD",
    Duration = 15,
    Icon = "rbxassetid://139687752061139",
})

local searchQuery = ""
local dbSearchQuery = ""

local function updateUI(groupedResults)
    local lines = {}
    for _, entry in ipairs(groupedResults) do
        local range = (entry.start == entry.stop) and tostring(entry.start) or (entry.start .. "-" .. entry.stop)
        table.insert(lines, string.format("[%s] %s | Value: %s", range, entry.name, entry.value))
    end
    LogParagraph:SetTitle("Success")
    LogParagraph:SetDesc(#lines > 0 and table.concat(lines, "\n") or "No grouped items found.")
end

ControlsTab:Input({
    Title = "Search Inventory",
    Desc = "Search an item from your inventory",
    Value = "",
    Type = "Input",
    Placeholder = "e.g. Reef",
    Locked = false,
    Callback = function(input)
        searchQuery = tostring(input or "")
    end
})

ControlsTab:Button({
    Title = "Find Item",
    Desc = "Search an item's value from your inventory",
    Locked = false,
    Callback = function()
        if searchQuery == "" then return end
        local lines = {}
        local upperQuery = string.upper(searchQuery)
        for _, item in ipairs(fullList) do
            if string.find(string.upper(item.Name), upperQuery, 1, true) then
                table.insert(lines, string.format("[%d] %s | Value: %s", item.Index, item.Name, item.Value))
            end
        end
        LogParagraph:SetTitle("Search: " .. searchQuery .. " (" .. #lines .. " Found)")
        LogParagraph:SetDesc(#lines > 0 and table.concat(lines, "\n") or "No matches found.")
        ResultsTab:Select()
    end
})

ControlsTab:Button({
    Title = "Load Calculated Inventory",
    Desc = "Show all values of your inventory",
    Locked = false,
    Callback = function()
        local totalValue = 0
        local lines = {}
        for _, v in ipairs(fullList) do
            local numValue = tonumber(v.Value) or 0
            totalValue = totalValue + numValue
            table.insert(lines, string.format("[%d] %s | %s", v.Index, v.Name, v.Value))
        end

        local formattedTotal
        if totalValue >= 1000000 then
            formattedTotal = string.format("%.2fM", totalValue / 1000000)
        elseif totalValue >= 1000 then
            formattedTotal = string.format("%.2fK", totalValue / 1000)
        else
            formattedTotal = tostring(totalValue)
        end

        local header = "Total Inventory Value: " .. formattedTotal .. "\n\n"
        LogParagraph:SetTitle("Calculated Inventory (" .. #fullList .. " Items)")
        LogParagraph:SetDesc(#lines > 0 and (header .. table.concat(lines, "\n")) or "Inventory is empty or could not be read.")
        ResultsTab:Select()
    end
})

ControlsTab:Button({
    Title = "Load Grouped View",
    Desc = "Show condensed values of your inventory",
    Locked = false,
    Callback = function()
        updateUI(grouped)
        ResultsTab:Select()
    end
})

DatabaseTab:Input({
    Title = "Detailed Searching",
    Desc = "Search any item using 123demands!",
    Value = "",
    Type = "Input",
    Placeholder = "e.g. Shimmer",
    Locked = false,
    Callback = function(input)
        dbSearchQuery = tostring(input or "")
    end
})

DatabaseTab:Button({
    Title = "Search 123Demands",
    Desc = "Search global values, demand, and rarity",
    Locked = false,
    Callback = function()
        if dbSearchQuery == "" then return end
        local lines = {}
        local upperQuery = string.upper(dbSearchQuery)

        if type(valueData) == "table" then
            for _, entry in ipairs(valueData) do
                if type(entry) == "table" then
                    local itemName = tostring(entry.pets or "Unknown")
                    if string.find(string.upper(itemName), upperQuery, 1, true) then
                        local val = tostring(entry.value or "N/A")
                        local dem = tostring(entry.demand or "N/A")
                        local rar = tostring(entry.rarity or "N/A")
                        table.insert(lines, string.format("%s\nValue: %s | Demand: %s\nRarity: %s", itemName, val, dem, rar))
                        if #lines >= 20 then
                            table.insert(lines, "...and more. Try a specific search!")
                            break
                        end
                    end
                end
            end
        end

        LogParagraph:SetTitle("Database Results: " .. dbSearchQuery)
        LogParagraph:SetDesc(#lines > 0 and table.concat(lines, "\n\n") or "No items found from 123demands")
        ResultsTab:Select()
    end
})

Welcome:Select()
