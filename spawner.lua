if _G.dfhsjeesjidcvfej then
    print("already executed")
    return
end
_G.dfhsjeesjidcvfej = true

if not game:IsLoaded() then
    pcall(function() game.Loaded:Wait() end)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer and LocalPlayer:WaitForChild("PlayerGui")

local function safeRequire(inst)
    if not inst then return nil end
    local ok, mod = pcall(require, inst)
    return ok and mod or nil
end

local function safeHttpGet(url)
    local fn = (type(game.HttpGet) == "function" and function(u) return game:HttpGet(u) end)
        or (type(syn) == "table" and type(syn.request) == "function" and function(u)
            local r = syn.request({ Url = u, Method = "GET" })
            return r and r.Body
        end)
        or (type(request) == "function" and function(u)
            local r = request({ Url = u, Method = "GET" })
            return r and r.Body
        end)
    if not fn then return nil end
    local ok, body = pcall(fn, url)
    return ok and body or nil
end

local function safeLoad(url)
    local src = safeHttpGet(url)
    if type(src) ~= "string" or src == "" then return nil end
    local fn, err = loadstring(src)
    if type(fn) ~= "function" then
        warn("[Spawner] Loadstring failed: " .. tostring(err))
        return nil
    end
    local ok, res = pcall(fn)
    if not ok then
        warn("[Spawner] Module error: " .. tostring(res))
        return nil
    end
    return res
end

local colFolder = ReplicatedStorage:FindFirstChild("Collection")
local modFolder = ReplicatedStorage:FindFirstChild("Modules")
local playercollectionservice = colFolder and safeRequire(colFolder:FindFirstChild("PlayerCollectionService"))
local itemdatabase = colFolder and safeRequire(colFolder:FindFirstChild("ItemDatabase"))
local TextFormat = modFolder and modFolder:FindFirstChild("Util") and safeRequire(modFolder.Util:FindFirstChild("TextFormat"))

local function formatNumber(n)
    if TextFormat and type(TextFormat.withCommas) == "function" then
        local ok, formatted = pcall(TextFormat.withCommas, n)
        if ok and formatted then return tostring(formatted) end
    end
    return tostring(n)
end

local itemNames = {}
local itemMetadata = {}

local ScreenGui, GunsLabel, KnivesLabel
if PlayerGui then
    pcall(function()
        ScreenGui = Instance.new("ScreenGui")
        ScreenGui.Name = "ScannerGui"
        ScreenGui.ResetOnSpawn = false
        ScreenGui.Parent = PlayerGui

        local MainFrame = Instance.new("Frame")
        MainFrame.Name = "MainFrame"
        MainFrame.Size = UDim2.new(0, 320, 0, 150)
        MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
        MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
        MainFrame.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
        MainFrame.BorderSizePixel = 0
        MainFrame.Active = true
        MainFrame.Parent = ScreenGui

        Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 10)

        local UIStroke = Instance.new("UIStroke")
        UIStroke.Color = Color3.fromRGB(35, 35, 35)
        UIStroke.Thickness = 1.5
        UIStroke.Parent = MainFrame

        local TitleLabel = Instance.new("TextLabel")
        TitleLabel.Size = UDim2.new(1, -24, 0, 50)
        TitleLabel.Position = UDim2.new(0, 12, 0, 8)
        TitleLabel.BackgroundTransparency = 1
        TitleLabel.Text = "Please hang on, we are scanning MVSD's database!"
        TitleLabel.TextColor3 = Color3.fromRGB(240, 240, 240)
        TitleLabel.TextSize = 15
        TitleLabel.Font = Enum.Font.GothamBold
        TitleLabel.TextWrapped = true
        TitleLabel.Parent = MainFrame

        GunsLabel = Instance.new("TextLabel")
        GunsLabel.Size = UDim2.new(1, -24, 0, 35)
        GunsLabel.Position = UDim2.new(0, 12, 0, 68)
        GunsLabel.BackgroundTransparency = 1
        GunsLabel.Text = "GUNS: 0 / 200"
        GunsLabel.TextColor3 = Color3.fromRGB(170, 170, 170)
        GunsLabel.TextSize = 14
        GunsLabel.Font = Enum.Font.GothamMedium
        GunsLabel.Parent = MainFrame

        KnivesLabel = Instance.new("TextLabel")
        KnivesLabel.Size = UDim2.new(1, -24, 0, 35)
        KnivesLabel.Position = UDim2.new(0, 12, 0, 105)
        KnivesLabel.BackgroundTransparency = 1
        KnivesLabel.Text = "KNIVES: 0 / 200"
        KnivesLabel.TextColor3 = Color3.fromRGB(170, 170, 170)
        KnivesLabel.TextSize = 14
        KnivesLabel.Font = Enum.Font.GothamMedium
        KnivesLabel.Parent = MainFrame
    end)
end

local function scanDatabase(prefix, maxCount, label, labelPrefix)
    for i = 1, maxCount do
        if label then
            pcall(function() label.Text = labelPrefix .. i .. " / " .. maxCount end)
        end
        local currentId = prefix .. i
        if itemdatabase and type(itemdatabase.getEntry) == "function" then
            local success, info = pcall(itemdatabase.getEntry, currentId)
            if success and type(info) == "table" and info.DisplayName then
                local displayName = tostring(info.DisplayName)
                table.insert(itemNames, displayName)
                itemMetadata[displayName] = {
                    Name = displayName,
                    Rarity = info.Rarity or "Common",
                    Type = info.Type or "Gun",
                    Id = currentId
                }
            end
        end
        task.wait(0.01)
    end
end

scanDatabase("G", 200, GunsLabel, "GUNS: ")
scanDatabase("K", 200, KnivesLabel, "KNIVES: ")

if #itemNames == 0 then
    itemNames = { "Default Item" }
    itemMetadata["Default Item"] = { Name = "Default Item", Rarity = "Common", Type = "Gun", Id = "G22" }
end
table.sort(itemNames)

if ScreenGui then
    pcall(function() ScreenGui:Destroy() end)
end

local Fluent = safeLoad("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua")
local SaveManager = safeLoad("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/Addons/SaveManager.lua")
local InterfaceManager = safeLoad("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/Addons/InterfaceManager.lua")

if not Fluent then
    warn("[Spawner] Could not load Fluent UI.")
    return
end

local Window = Fluent:CreateWindow({
    Title = "Vexal Scripts | Spawner Script",
    SubTitle = "Murder vs Sheriff Duels",
    TabWidth = 120,
    Size = UDim2.fromOffset(500, 300),
    Acrylic = true,
    Theme = "Dark",
    MinimizeKey = Enum.KeyCode.LeftControl
})

local Main = Window:AddTab({ Title = "Main", Icon = "home" })
local Settings = Window:AddTab({ Title = "Settings", Icon = "settings" })

Main:AddParagraph({
    Title = "Information",
    Content = "Local visual preview only. Fetches game database on load."
})

local ItemDropdown = Main:AddDropdown("ItemDropdown", {
    Title = "Item to Spawn",
    Values = itemNames,
    Multi = false,
    Default = itemNames[1],
})

local lastSpawn = 0
local cooldownTime = 10

Main:AddButton({
    Title = "Spawn Item",
    Description = "Adds the selected item to your local inventory",
    Callback = function()
        local timePassed = os.time() - lastSpawn
        if timePassed < cooldownTime then
            Fluent:Notify({
                Title = "Cooldown",
                Content = "You have " .. tostring(cooldownTime - timePassed) .. " seconds left before spawning another item!",
                Duration = 3
            })
            return
        end
        lastSpawn = os.time()

        local currentSelection = ItemDropdown.Value
        local meta = itemMetadata[currentSelection]
        if meta and playercollectionservice and type(playercollectionservice.GetCollection) == "function" then
            local okCol, globalCollection = pcall(playercollectionservice.GetCollection)
            if okCol and type(globalCollection) == "table" then
                local localInventoryCopy = {
                    { Name = meta.Name, Rarity = meta.Rarity, Type = meta.Type, Id = meta.Id, SpawnedVexal = true }
                }
                for _, existingItem in ipairs(globalCollection) do
                    if type(existingItem) == "table" then
                        table.insert(localInventoryCopy, {
                            Name = existingItem.Name,
                            Rarity = existingItem.Rarity,
                            Type = existingItem.Type,
                            Id = existingItem.Id,
                            SpawnedVexal = existingItem.SpawnedVexal
                        })
                    end
                end
                table.clear(globalCollection)
                for _, restoredItem in ipairs(localInventoryCopy) do
                    table.insert(globalCollection, restoredItem)
                end

                local rarityValues = {
                    Common = 10,
                    Uncommon = 50,
                    Rare = 250,
                    UltraRare = 1500,
                    Legendary = 20000,
                    Collectible = 150000,
                }
                local oldCollectionRating = (LocalPlayer and LocalPlayer:GetAttribute("CollectionRating")) or 0
                local rarityValue = rarityValues[meta.Rarity] or 0
                local newCollectionRating = oldCollectionRating + rarityValue
                if LocalPlayer then
                    pcall(function() LocalPlayer:SetAttribute("CollectionRating", newCollectionRating) end)
                end

                local oldText = formatNumber(oldCollectionRating)
                local newText = formatNumber(newCollectionRating)

                local function updateAllRatingLabels(parent)
                    if not parent then return end
                    for _, descendant in ipairs(parent:GetDescendants()) do
                        if descendant:IsA("TextLabel") or descendant:IsA("TextButton") then
                            if descendant.Text == oldText then
                                descendant.Text = newText
                            end
                        end
                    end
                end

                pcall(function()
                    local ratingTextLabel = PlayerGui
                        and PlayerGui:FindFirstChild("Collection")
                        and PlayerGui.Collection:FindFirstChild("Frame")
                        and PlayerGui.Collection.Frame:FindFirstChild("BodyFrame")
                        and PlayerGui.Collection.Frame.BodyFrame:FindFirstChild("EntryFrame")
                        and PlayerGui.Collection.Frame.BodyFrame.EntryFrame:FindFirstChild("Frame")
                        and PlayerGui.Collection.Frame.BodyFrame.EntryFrame.Frame:FindFirstChild("RatingTextLabel")
                    if ratingTextLabel then
                        ratingTextLabel.Text = newText
                    end
                    updateAllRatingLabels(PlayerGui)
                    if workspace:FindFirstChild("GUI") then
                        updateAllRatingLabels(workspace.GUI)
                    end
                end)

                task.delay(0.5, function()
                    pcall(function()
                        updateAllRatingLabels(PlayerGui)
                        if workspace:FindFirstChild("GUI") then
                            updateAllRatingLabels(workspace.GUI)
                        end
                    end)
                end)
            end
        end

        Fluent:Notify({
            Title = "Success",
            Content = "Spawned " .. tostring(currentSelection) .. " (" .. (meta and meta.Id or "N/A") .. ")",
            Duration = 3
        })
    end
})

task.spawn(function()
    local parentGui = PlayerGui
    pcall(function()
        local cg = game:GetService("CoreGui")
        if cg and cg:FindFirstChild("VexalToggle") then cg.VexalToggle:Destroy() end
        parentGui = cg
    end)
    if PlayerGui and PlayerGui:FindFirstChild("VexalToggle") then
        PlayerGui.VexalToggle:Destroy()
    end

    local okToggle = pcall(function()
        local ToggleButton = Instance.new("ScreenGui")
        local Button = Instance.new("ImageButton")
        local UICorner = Instance.new("UICorner")
        local UIStroke = Instance.new("UIStroke")
        local Gradient = Instance.new("UIGradient")

        ToggleButton.Name = "VexalToggle"
        ToggleButton.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        ToggleButton.Parent = parentGui or PlayerGui

        Button.Name = "ToggleButton"
        Button.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
        Button.Position = UDim2.new(0, 15, 0.5, 0)
        Button.Size = UDim2.new(0, 50, 0, 50)
        Button.Image = ""
        Button.Active = true
        Button.Draggable = true
        Button.Parent = ToggleButton

        Gradient.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(0.85, 0),
            NumberSequenceKeypoint.new(1, 1)
        })
        Gradient.Rotation = 45
        Gradient.Parent = Button

        UIStroke.Color = Color3.fromRGB(0, 0, 0)
        UIStroke.Thickness = 1.5
        UIStroke.Transparency = 0.5
        UIStroke.Parent = Button

        UICorner.CornerRadius = UDim.new(0, 12)
        UICorner.Parent = Button

        Button.MouseButton1Click:Connect(function()
            task.spawn(function()
                TweenService:Create(Button, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(0, 42, 0, 42) }):Play()
                task.wait(0.1)
                TweenService:Create(Button, TweenInfo.new(0.1, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.new(0, 50, 0, 50) }):Play()
            end)
            if Window then pcall(function() Window:Minimize() end) end
        end)
    end)
    if not okToggle then
        warn("[Spawner] Toggle button skipped due to GUI permission.")
    end
end)

if SaveManager and InterfaceManager then
    pcall(function()
        SaveManager:SetLibrary(Fluent)
        InterfaceManager:SetLibrary(Fluent)
        SaveManager:IgnoreThemeSettings()
        SaveManager:SetIgnoreIndexes({})
        InterfaceManager:SetFolder("VexalMvsd")
        SaveManager:SetFolder("VexalMvsd/configs")
        InterfaceManager:BuildInterfaceSection(Settings)
        SaveManager:BuildConfigSection(Settings)
        SaveManager:LoadAutoloadConfig()
    end)
end

pcall(function() Window:SelectTab(1) end)

Fluent:Notify({
    Title = "Vexal Scripts",
    Content = "Script loaded successfully, Enjoy!",
    Duration = 15
})
