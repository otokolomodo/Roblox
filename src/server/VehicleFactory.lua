-- Builds Raycer-compatible vehicle models and attaches MadWheel visual shells.
local VehicleFactory = {}

local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local raycerFolder = ReplicatedStorage:WaitForChild("MadWheelShared"):WaitForChild("Raycer")
local Raycer = require(raycerFolder:WaitForChild("initModule"))

local CREATOR_STORE_ASSETS = {
    Wheelchair = 136484762793914,
    Dumpster = 5445733952,
    Lawnmower = 72706756,
    ["Gaming Chair"] = 9435226454,
    ["Sitting Closet"] = 961375507,
    ["Shopping Cart"] = 14425133205,
}

local VISUAL_TARGET_SIZE = {
    Wheelchair = Vector3.new(5.8, 4.6, 6.2),
    Dumpster = Vector3.new(7.2, 4.4, 7.0),
    Lawnmower = Vector3.new(6.8, 3.4, 7.2),
    ["Gaming Chair"] = Vector3.new(5.4, 7.6, 6.4),
    ["Sitting Closet"] = Vector3.new(6.2, 6.4, 6.2),
    ["Shopping Cart"] = Vector3.new(5.4, 5.8, 7.4),
}

local assetTemplates = {}

local function loadCreatorStoreTemplate(vehicleName)
    local assetId = CREATOR_STORE_ASSETS[vehicleName]
    if not assetId then return nil end
    if assetTemplates[vehicleName] and assetTemplates[vehicleName].Parent then
        return assetTemplates[vehicleName]
    end

    local loaded
    -- Do not read AssetService.AllowInsertFreeAssets from game code: its access is
    -- restricted. Attempt the load inside pcall and handle disabled permissions.
    local ok, result = pcall(function()
        return AssetService:LoadAssetAsync(assetId)
    end)
    if ok then loaded = result end

    -- If third-party loading is disabled, InsertService can still load models
    -- the experience creator has already added to their Roblox inventory.
    if not loaded then
        local ok, result = pcall(function()
            return InsertService:LoadAsset(assetId)
        end)
        if ok then loaded = result end
    end
    if not loaded then
        warn("[MadWheel] Cannot load Creator Store asset " .. tostring(assetId)
            .. " for " .. vehicleName .. ". Add it to the experience creator inventory or enable Allow Loading Third Party Assets.")
        return nil
    end

    for _, item in ipairs(loaded:GetDescendants()) do
        if item:IsA("LuaSourceContainer") or item:IsA("Sound") or item:IsA("Animation")
            or item:IsA("Tool") or item:IsA("Humanoid") or item:IsA("Seat")
            or item:IsA("VehicleSeat") or item:IsA("Constraint") or item:IsA("JointInstance") then
            item:Destroy()
        elseif item:IsA("BasePart") then
            item.Anchored = true
            item.CanCollide = false
            item.CanTouch = false
            item.CanQuery = false
            item.Massless = true
        end
    end

    loaded.Name = "MadWheelAsset_" .. vehicleName:gsub("%s+", "")
    loaded.Parent = ServerStorage
    assetTemplates[vehicleName] = loaded
    return loaded
end

local function attachCreatorStoreVisual(model, chassis, config)
    local template = loadCreatorStoreTemplate(config.DisplayName)
    if not template then return false end

    local visual = template:Clone()
    visual.Name = config.DisplayName:gsub("%s+", "") .. "Visual"
    local targetSize = VISUAL_TARGET_SIZE[config.DisplayName] or (config.ChassisSize + Vector3.new(1, 3, 1))
    local _, currentSize = visual:GetBoundingBox()
    if currentSize.X > 0 and currentSize.Y > 0 and currentSize.Z > 0 then
        local scale = math.min(targetSize.X / currentSize.X, targetSize.Y / currentSize.Y, targetSize.Z / currentSize.Z)
        visual:ScaleTo(math.clamp(scale, 0.05, 8))
    end

    local pivot = visual:GetPivot()
    local boundsCFrame = visual:GetBoundingBox()
    local pivotToBounds = pivot:ToObjectSpace(boundsCFrame)
    local targetBounds = chassis.CFrame * CFrame.new(0, config.SeatOffsetY - 0.35, 0)
    visual:PivotTo(targetBounds * pivotToBounds:Inverse())
    visual.Parent = model:FindFirstChild("Body") or model

    local partCount = 0
    for _, item in ipairs(visual:GetDescendants()) do
        if item:IsA("BasePart") then
            item.Anchored = false
            item.CanCollide = false
            item.CanTouch = false
            item.CanQuery = false
            item.Massless = true
            partCount += 1
        end
    end
    if partCount == 0 then
        visual:Destroy()
        warn("[MadWheel] Creator Store asset has no BaseParts: " .. config.DisplayName)
        return false
    end
    return true
end


local function makeVisualPart(model, root, name, size, offset, color, material, shape, rotation)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Color = color
    part.Material = material or Enum.Material.SmoothPlastic
    part.Shape = shape or Enum.PartType.Block
    part.Anchored = false
    part.CanCollide = false
    part.CanTouch = true
    part.Massless = true
    part.CFrame = root.CFrame * CFrame.new(offset) * (rotation or CFrame.identity)
    part.Parent = model:FindFirstChild("Body") or model
    return part
end

local function addVehicleBody(model, chassis, config)
    local name = config.DisplayName
    if CREATOR_STORE_ASSETS[name] and attachCreatorStoreVisual(model, chassis, config) then
        return
    elseif CREATOR_STORE_ASSETS[name] then
        warn("[MadWheel] Creator Store visual unavailable for " .. name .. "; using visible procedural fallback.")
    end
    if name == "Dumpster" then
        -- Gameplay placeholder silhouette: rectangular dumpster, not a round bin.
        makeVisualPart(model, chassis, "DumpsterBody", Vector3.new(5.7, 3.2, 5.4), Vector3.new(0, 1.65, 0), config.BodyColor, Enum.Material.Metal)
        makeVisualPart(model, chassis, "DumpsterRimFront", Vector3.new(5.9, 0.22, 0.22), Vector3.new(0, 3.28, -2.72), Color3.fromRGB(70, 76, 82), Enum.Material.Metal)
        makeVisualPart(model, chassis, "DumpsterRimBack", Vector3.new(5.9, 0.22, 0.22), Vector3.new(0, 3.28, 2.72), Color3.fromRGB(70, 76, 82), Enum.Material.Metal)
        makeVisualPart(model, chassis, "DumpsterLid", Vector3.new(5.8, 0.2, 5.5), Vector3.new(0, 3.38, 0), Color3.fromRGB(55, 62, 68), Enum.Material.Metal)
        makeVisualPart(model, chassis, "DumpsterFrontPanel", Vector3.new(5.4, 0.35, 0.16), Vector3.new(0, 0.25, -2.72), Color3.fromRGB(75, 82, 90), Enum.Material.Metal)
    elseif name == "Sitting Closet" then
        -- "Sitting Closet" is the portable toilet / porta-potty vehicle, not a wardrobe.
        makeVisualPart(model, chassis, "PortaPottyCabin", Vector3.new(5.0, 4.8, 4.8), Vector3.new(0, 1.0, 0), Color3.fromRGB(35, 115, 175), Enum.Material.SmoothPlastic)
        makeVisualPart(model, chassis, "PortaPottyRoof", Vector3.new(5.35, 0.35, 5.2), Vector3.new(0, 3.55, 0), Color3.fromRGB(24, 82, 132), Enum.Material.SmoothPlastic)
        makeVisualPart(model, chassis, "PortaPottyDoor", Vector3.new(0.12, 4.0, 2.2), Vector3.new(0, 1.05, -2.46), Color3.fromRGB(20, 92, 148), Enum.Material.SmoothPlastic)
        makeVisualPart(model, chassis, "PortaPottyDoorVent", Vector3.new(0.14, 0.55, 1.25), Vector3.new(0, 2.45, -2.54), Color3.fromRGB(12, 56, 90), Enum.Material.Metal)
        makeVisualPart(model, chassis, "ToiletBowl", Vector3.new(2.0, 1.05, 2.0), Vector3.new(0, 0.35, 0.35), Color3.fromRGB(238, 240, 242), Enum.Material.SmoothPlastic)
        makeVisualPart(model, chassis, "ToiletSeat", Vector3.new(2.1, 0.18, 2.1), Vector3.new(0, 0.95, 0.35), Color3.fromRGB(250, 250, 248), Enum.Material.SmoothPlastic)
        makeVisualPart(model, chassis, "ToiletTank", Vector3.new(2.0, 1.5, 0.65), Vector3.new(0, 1.0, 1.55), Color3.fromRGB(238, 240, 242), Enum.Material.SmoothPlastic)
    elseif name == "Shopping Cart" then
        for _, x in ipairs({-2, 2}) do
            makeVisualPart(model, chassis, "CartSideRail", Vector3.new(0.22, 2.5, 0.22), Vector3.new(x, 2, 0), Color3.fromRGB(190, 200, 205), Enum.Material.Metal)
            makeVisualPart(model, chassis, "CartCrossRail", Vector3.new(4, 0.16, 0.16), Vector3.new(0, 2.9, 0), Color3.fromRGB(190, 200, 205), Enum.Material.Metal)
        end
        for y = 1.1, 2.5, 0.45 do
            makeVisualPart(model, chassis, "CartWireFront", Vector3.new(4, 0.12, 0.12), Vector3.new(0, y, 2.2), Color3.fromRGB(190, 200, 205), Enum.Material.Metal)
            makeVisualPart(model, chassis, "CartWireBack", Vector3.new(4, 0.12, 0.12), Vector3.new(0, y, -2.2), Color3.fromRGB(190, 200, 205), Enum.Material.Metal)
        end
        for _, x in ipairs({-1.8, 1.8}) do
            makeVisualPart(model, chassis, "CartHandleSupport", Vector3.new(0.14, 1.5, 0.14), Vector3.new(x, 3, -2.4), Color3.fromRGB(65, 70, 75), Enum.Material.Metal)
        end
        makeVisualPart(model, chassis, "CartHandle", Vector3.new(4.1, 0.22, 0.25), Vector3.new(0, 3.75, -2.4), Color3.fromRGB(45, 48, 52), Enum.Material.Metal)
    elseif name == "Lawnmower" then
        -- Walk-behind push mower: compact deck, engine, rear grass catcher and long push handle.
        makeVisualPart(model, chassis, "PushMowerDeck", Vector3.new(5.4, 0.72, 4.3), Vector3.new(0, 0.8, -0.15), Color3.fromRGB(45, 145, 58), Enum.Material.Metal)
        makeVisualPart(model, chassis, "PushMowerEngine", Vector3.new(2.5, 1.45, 2.2), Vector3.new(0, 1.75, -0.2), Color3.fromRGB(38, 55, 38), Enum.Material.Metal)
        makeVisualPart(model, chassis, "PushMowerEngineTop", Vector3.new(1.7, 0.22, 1.5), Vector3.new(0, 2.58, -0.2), Color3.fromRGB(28, 35, 30), Enum.Material.Metal)
        makeVisualPart(model, chassis, "GrassCatcher", Vector3.new(3.0, 1.45, 1.25), Vector3.new(0, 1.45, 1.8), Color3.fromRGB(35, 65, 38), Enum.Material.Fabric)
        for _, x in ipairs({-1.45, 1.45}) do
            makeVisualPart(model, chassis, "PushHandleLeg", Vector3.new(0.16, 2.9, 0.16), Vector3.new(x, 2.05, 2.45), Color3.fromRGB(45, 50, 45), Enum.Material.Metal)
        end
        makeVisualPart(model, chassis, "PushHandleGrip", Vector3.new(3.1, 0.2, 0.24), Vector3.new(0, 3.45, 2.45), Color3.fromRGB(25, 30, 25), Enum.Material.Rubber)
        makeVisualPart(model, chassis, "HandleCrossbar", Vector3.new(2.4, 0.12, 0.14), Vector3.new(0, 2.9, 2.45), Color3.fromRGB(55, 60, 55), Enum.Material.Metal)
    elseif name == "Gaming Chair" then
        makeVisualPart(model, chassis, "ChairSeat", Vector3.new(3.8, 0.7, 3.5), Vector3.new(0, 1.5, 0), config.BodyColor)
        makeVisualPart(model, chassis, "ChairBack", Vector3.new(3.5, 4.4, 0.8), Vector3.new(0, 3.7, 1.7), config.BodyColor)
        makeVisualPart(model, chassis, "ChairHeadrest", Vector3.new(2.4, 1, 0.9), Vector3.new(0, 6, 1.7), Color3.fromRGB(35, 30, 45))
        for _, x in ipairs({-2.2, 2.2}) do
            makeVisualPart(model, chassis, "ChairArm", Vector3.new(0.35, 0.35, 2), Vector3.new(x, 2.5, 0.2), Color3.fromRGB(30, 32, 40), Enum.Material.Metal)
        end
        makeVisualPart(model, chassis, "ChairBase", Vector3.new(0.45, 1.4, 0.45), Vector3.new(0, 0.4, 0), Color3.fromRGB(45, 48, 55), Enum.Material.Metal)
    elseif name == "Wheelchair" then
        makeVisualPart(model, chassis, "WheelchairSeat", Vector3.new(3.8, 0.45, 3.5), Vector3.new(0, 1.2, 0), config.BodyColor)
        makeVisualPart(model, chassis, "WheelchairBack", Vector3.new(3.8, 2.8, 0.45), Vector3.new(0, 2.6, 1.55), config.BodyColor)
        -- Actual rear wheels and front casters are generated by the shared wheel modules below.
        for _, x in ipairs({-1.6, 1.6}) do
            makeVisualPart(model, chassis, "FootRest", Vector3.new(0.18, 0.18, 1.5), Vector3.new(x, 0.25, -2.1), Color3.fromRGB(75, 80, 88), Enum.Material.Metal)
            makeVisualPart(model, chassis, "ArmRest", Vector3.new(0.22, 0.22, 2.4), Vector3.new(x, 2.1, 0.1), Color3.fromRGB(45, 48, 55), Enum.Material.Metal)
        end
    else
        makeVisualPart(model, chassis, "MowerDeck", Vector3.new(6.2, 0.85, 4.5), Vector3.new(0, 1, 0.5), config.BodyColor, Enum.Material.Metal)
        makeVisualPart(model, chassis, "MowerEngine", Vector3.new(3.1, 1.7, 2.8), Vector3.new(0, 2.1, -0.1), Color3.fromRGB(45, 85, 38), Enum.Material.Metal)
        makeVisualPart(model, chassis, "MowerEngineCap", Vector3.new(2.4, 0.35, 2.1), Vector3.new(0, 3.05, -0.1), Color3.fromRGB(35, 45, 35), Enum.Material.Metal)
        for _, x in ipairs({-1.5, 1.5}) do
            makeVisualPart(model, chassis, "MowerHandleSupport", Vector3.new(0.16, 2.5, 0.16), Vector3.new(x, 2.1, 2.6), Color3.fromRGB(35, 40, 35), Enum.Material.Metal)
        end
        makeVisualPart(model, chassis, "MowerHandleGrip", Vector3.new(3.3, 0.22, 0.22), Vector3.new(0, 3.35, 2.6), Color3.fromRGB(25, 28, 25), Enum.Material.Rubber)
    end
end

function VehicleFactory.create(player, spawnCFrame, config, isPreview)
    local model = Instance.new("Model")
    model.Name = (isPreview and "MadWheelShowcase_" or "MadWheelVehicle_") .. player.UserId
    model:SetAttribute("VehicleName", config.DisplayName)
    if not isPreview then
        model:SetAttribute("DriverUserId", player.UserId)
        model:SetAttribute("Durability", config.Durability)
        model:SetAttribute("MaxDurability", config.Durability)
        model:SetAttribute("CanJump", config.CanJump)
        player:SetAttribute("VehicleDurability", config.Durability)
        player:SetAttribute("VehicleDurabilityMax", config.Durability)
        player:SetAttribute("VehicleDestroyed", false)
    end

    -- Raycer is the single vehicle physics system for every MadWheel vehicle.
    -- Its required model contract is DriveSeat + Wheels/FL,FR,RL,RR + optional Body.
    local driveSeat = Instance.new("VehicleSeat")
    driveSeat.Name = "DriveSeat"
    driveSeat.Size = Vector3.new(2, 0.5, 2)
    driveSeat.CFrame = spawnCFrame
    driveSeat.Transparency = 1
    driveSeat.Anchored = false
    driveSeat.CanCollide = false
    driveSeat.CanTouch = true
    driveSeat.CanQuery = false
    driveSeat.Massless = false
    driveSeat.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0.2, 1, 1)
    driveSeat.MaxSpeed = 0
    driveSeat.Torque = 0
    driveSeat.TurnSpeed = 0
    driveSeat.Parent = model
    model.PrimaryPart = driveSeat

    local body = Instance.new("Folder")
    body.Name = "Body"
    body.Parent = model

    local footprint = Instance.new("Part")
    footprint.Name = "BodyFootprint"
    footprint.Size = config.ChassisSize
    footprint.CFrame = driveSeat.CFrame
    footprint.Transparency = 1
    footprint.Anchored = false
    footprint.CanCollide = false
    footprint.CanTouch = false
    footprint.CanQuery = false
    footprint.Massless = true
    footprint.Parent = body

    local wheels = Instance.new("Folder")
    wheels.Name = "Wheels"
    wheels.Parent = model
    local wheelRadius = config.WheelRadius or 0.85
    local wheelWidth = config.WheelWidth or 0.42
    local halfX = math.max(config.ChassisSize.X * 0.5 - wheelWidth * 0.5, 1.1)
    local halfZ = math.max(config.ChassisSize.Z * 0.5 - wheelRadius * 0.45, 1.1)
    local wheelGroundParams = RaycastParams.new()
    wheelGroundParams.FilterType = Enum.RaycastFilterType.Include
    local generatedArena = workspace:FindFirstChild("GeneratedArena")
    local bowlSurface = generatedArena and generatedArena:FindFirstChild("BowlSurface")
    wheelGroundParams.FilterDescendantsInstances = bowlSurface and {bowlSurface} or {}
    wheelGroundParams.RespectCanCollide = true

    for _, corner in ipairs({
        {name = "FL", x = -halfX, z = -halfZ},
        {name = "FR", x = halfX, z = -halfZ},
        {name = "RL", x = -halfX, z = halfZ},
        {name = "RR", x = halfX, z = halfZ},
    }) do
        local wheel = Instance.new("Part")
        wheel.Name = corner.name
        wheel.Shape = Enum.PartType.Cylinder
        wheel.Size = Vector3.new(wheelWidth, wheelRadius * 2, wheelRadius * 2)
        wheel.Material = Enum.Material.Rubber
        wheel.Color = Color3.fromRGB(24, 25, 29)
        wheel.Anchored = false
        wheel.CanCollide = false
        wheel.CanTouch = false
        wheel.CanQuery = false
        wheel.Massless = true
        local wheelLocalY = wheelRadius - config.SeatOffsetY
        if bowlSurface then
            local wheelXZ = driveSeat.CFrame:PointToWorldSpace(Vector3.new(corner.x, 0, corner.z))
            local ground = workspace:Raycast(
                Vector3.new(wheelXZ.X, driveSeat.Position.Y + 120, wheelXZ.Z),
                Vector3.new(0, -240, 0),
                wheelGroundParams
            )
            if ground then
                local wheelCentre = driveSeat.CFrame:PointToObjectSpace(
                    Vector3.new(wheelXZ.X, ground.Position.Y + wheelRadius, wheelXZ.Z)
                )
                wheelLocalY = wheelCentre.Y
            else
                warn("[MadWheel] No bowl ground under wheel " .. corner.name .. " for " .. config.DisplayName)
            end
        end
        wheel.CFrame = driveSeat.CFrame * CFrame.new(corner.x, wheelLocalY, corner.z)
        wheel.Parent = wheels
    end

    local configObject = Instance.new("ObjectValue")
    configObject.Name = "Config"
    local configFolder = ReplicatedStorage:WaitForChild("MadWheelShared"):WaitForChild("RaycerConfigs")
    local configModuleName = config.DisplayName == "Trash Can" and "Dumpster" or config.DisplayName:gsub("%s+", "")
    configObject.Value = configFolder:FindFirstChild(configModuleName)
    assert(configObject.Value and configObject.Value:IsA("ModuleScript"),
        "Missing Raycer tune for " .. config.DisplayName)
    configObject.Parent = model

    addVehicleBody(model, driveSeat, config)

    if isPreview then
        model.Parent = workspace
        for _, item in ipairs(model:GetDescendants()) do
            if item:IsA("BasePart") then
                item.Anchored = true
                item.CanCollide = false
                item.CanTouch = false
                item.CanQuery = false
            end
        end
    else
        Raycer.new(model):Init()
        local hull = body:FindFirstChild("#Hull")
        if hull and hull:IsA("BasePart") then
            local volume = math.max(hull.Size.X * hull.Size.Y * hull.Size.Z, 0.01)
            local targetHullDensity = math.clamp((config.Mass - driveSeat:GetMass()) / volume, 0.01, 100)
            hull.CustomPhysicalProperties = PhysicalProperties.new(targetHullDensity, 0, 0.2, 100, 1)
        end
        model.Parent = workspace
    end
    return model, driveSeat
end

function VehicleFactory.destroy(vehicleModel)
    if vehicleModel and vehicleModel.Parent then vehicleModel:Destroy() end
end

return VehicleFactory
