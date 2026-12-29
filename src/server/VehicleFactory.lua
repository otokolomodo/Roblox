-- Creates the shared physical chassis and four-corner suspension for every vehicle.
local VehicleFactory = {}
local weldParts

local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local CREATOR_STORE_ASSETS = {
    Wheelchair = 136484762793914,
    ["Trash Can"] = 5018305314,
    Lawnmower = 404730882,
    ["Gaming Chair"] = 9435226454,
    ["Sitting Closet"] = 961375507,
    ["Shopping Cart"] = 14425133205,
}

local VISUAL_TARGET_SIZE = {
    Wheelchair = Vector3.new(5.8, 4.6, 6.2),
    ["Trash Can"] = Vector3.new(7.2, 4.4, 7.0),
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
    visual.Parent = model

    local partCount = 0
    for _, item in ipairs(visual:GetDescendants()) do
        if item:IsA("BasePart") then
            item.Anchored = false
            item.CanCollide = false
            item.CanTouch = false
            item.CanQuery = false
            item.Massless = true
            weldParts(chassis, item)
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


weldParts = function(root, part)
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = root
    weld.Part1 = part
    weld.Parent = root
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
    part.Parent = model
    weldParts(root, part)
    return part
end

local function addVehicleBody(model, chassis, config)
    local name = config.DisplayName
    if CREATOR_STORE_ASSETS[name] and attachCreatorStoreVisual(model, chassis, config) then
        return
    elseif CREATOR_STORE_ASSETS[name] then
        warn("[MadWheel] Creator Store visual unavailable for " .. name .. "; using visible procedural fallback.")
    end
    if name == "Trash Can" then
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

    local chassis = Instance.new("Part")
    chassis.Name = "Chassis"
    chassis.Size = config.ChassisSize
    chassis.Color = config.BodyColor
    chassis.Material = Enum.Material.Metal
    chassis.Anchored = false
    chassis.CanCollide = not isPreview
    chassis.CanTouch = not isPreview
    local chassisVolume = config.ChassisSize.X * config.ChassisSize.Y * config.ChassisSize.Z
    local physicalDensity = math.clamp(config.Mass / chassisVolume, 0.1, 100)
    chassis.CustomPhysicalProperties = PhysicalProperties.new(physicalDensity, config.Traction, 0.15, 1, 1)
    chassis.CFrame = spawnCFrame
    chassis.Parent = model
    model.PrimaryPart = chassis

    addVehicleBody(model, chassis, config)

    -- A dedicated collidable support surface keeps the mounted ragdoll from
    -- falling through non-collidable cosmetic body panels. It is welded to
    -- the chassis but intentionally is not included in body-vs-chassis
    -- NoCollisionConstraints created by the driver mount code.
    local seatSupport = Instance.new("Part")
    seatSupport.Name = "DriverSeatSupport"
    seatSupport.Size = Vector3.new(
        math.min(config.ChassisSize.X * 0.72, 3.5),
        0.32,
        math.min(config.ChassisSize.Z * 0.58, 3.0)
    )
    seatSupport.Transparency = 1
    seatSupport.Anchored = false
    seatSupport.CanCollide = not isPreview
    seatSupport.CanTouch = false
    seatSupport.Massless = true
    seatSupport.CFrame = chassis.CFrame * CFrame.new(0, config.SeatOffsetY - 0.72, 0)
    seatSupport.Parent = model
    weldParts(chassis, seatSupport)

    -- Four independent wheel modules: vertical suspension travel,
    -- spring/damper support, and powered axle hinges for real tire contact.
    local halfWheelX = config.ChassisSize.X * 0.48
    local halfWheelZ = config.ChassisSize.Z * 0.36
    local springStiffness = config.Mass * workspace.Gravity / 0.6
    -- Slightly over-critical damping reduces repeated chassis bounce after impacts.
    local springDamping = 2 * math.sqrt(springStiffness * config.Mass / 4) * 1.1
    for _, corner in ipairs({
        {name = "FL", x = -halfWheelX, z = -halfWheelZ},
        {name = "FR", x = halfWheelX, z = -halfWheelZ},
        {name = "RL", x = -halfWheelX, z = halfWheelZ},
        {name = "RR", x = halfWheelX, z = halfWheelZ},
    }) do
        local wheelRadius = 0.95
        if config.DisplayName == "Trash Can" then
            wheelRadius = 1.15
        elseif config.DisplayName == "Wheelchair" then
            wheelRadius = corner.name:sub(1, 1) == "R" and 1.65 or 0.48
        elseif config.DisplayName == "Gaming Chair" then
            wheelRadius = 0.55
        elseif config.DisplayName == "Shopping Cart" then
            wheelRadius = 0.45
        elseif config.DisplayName == "Lawnmower" then
            wheelRadius = corner.name:sub(1, 1) == "R" and 0.9 or 0.72
        elseif config.DisplayName == "Sitting Closet" then
            wheelRadius = 0.75
        end
        local wheelWidth = config.DisplayName == "Shopping Cart" and 0.24 or (config.DisplayName == "Wheelchair" and corner.name:sub(1, 1) == "F" and 0.22 or 0.42)
        local wheelCenter = Vector3.new(corner.x, wheelRadius - (config.ChassisSize.Y / 2 + 1.0), corner.z)
        local carrier = Instance.new("Part")
        carrier.Name = "WheelCarrier_" .. corner.name
        carrier.Size = Vector3.new(0.3, 0.3, 0.3)
        carrier.Transparency = 1
        carrier.Anchored = false
        carrier.CanCollide = false
        carrier.CanTouch = false
        carrier.Massless = false
        carrier.CustomPhysicalProperties = PhysicalProperties.new(0.35, 0.8, 0.02, 1, 1)
        carrier.CFrame = chassis.CFrame * CFrame.new(wheelCenter)
        carrier.Parent = model

        local chassisSlide = Instance.new("Attachment")
        chassisSlide.Name = "SuspensionSlide_" .. corner.name
        chassisSlide.Position = wheelCenter
        chassisSlide.Axis = Vector3.yAxis
        chassisSlide.SecondaryAxis = Vector3.xAxis
        chassisSlide.Parent = chassis

        local carrierSlide = Instance.new("Attachment")
        carrierSlide.Name = "CarrierSlide_" .. corner.name
        carrierSlide.Axis = -Vector3.yAxis
        carrierSlide.SecondaryAxis = Vector3.xAxis
        carrierSlide.Parent = carrier

        local travel = Instance.new("PrismaticConstraint")
        travel.Name = "SuspensionTravel_" .. corner.name
        travel.Attachment0 = chassisSlide
        travel.Attachment1 = carrierSlide
        travel.LimitsEnabled = true
        travel.LowerLimit = -0.25
        travel.UpperLimit = 0.35
        travel.Parent = chassis

        local springTop = Instance.new("Attachment")
        springTop.Name = "SpringTop_" .. corner.name
        springTop.Position = wheelCenter + Vector3.new(0, 0.5, 0)
        springTop.Parent = chassis

        local springBottom = Instance.new("Attachment")
        springBottom.Name = "SpringBottom_" .. corner.name
        springBottom.Parent = carrier

        local spring = Instance.new("SpringConstraint")
        spring.Name = "SuspensionSpring_" .. corner.name
        spring.Attachment0 = springTop
        spring.Attachment1 = springBottom
        spring.FreeLength = 0.65
        spring.Stiffness = springStiffness
        spring.Damping = springDamping
        spring.LimitsEnabled = true
        spring.MinLength = 0.2
        spring.MaxLength = 0.75
        spring.MaxForce = config.Mass * workspace.Gravity * 1.5
        spring.Parent = chassis

        local wheel = Instance.new("Part")
        wheel.Name = "RoadWheel_" .. corner.name
        wheel.Shape = Enum.PartType.Cylinder
        wheel.Size = Vector3.new(wheelWidth, wheelRadius * 2, wheelRadius * 2)
        wheel.Material = Enum.Material.Rubber
        wheel.Color = Color3.fromRGB(24, 25, 29)
        wheel.Anchored = false
        wheel.CanCollide = not isPreview
        wheel.CanTouch = not isPreview
        wheel.Massless = false
        wheel.CustomPhysicalProperties = PhysicalProperties.new(0.7, math.clamp(config.Traction, 0.1, 2.0), 0.02, 1, 1)
        wheel.CFrame = carrier.CFrame
        wheel.Parent = model

        -- The support platform is for the driver's ragdoll, never a tire stop.
        -- Large wheelchair rear tires otherwise overlap its footprint and can
        -- repeatedly kick the suspension when the chassis rolls or compresses.
        local supportNoCollision = Instance.new("NoCollisionConstraint")
        supportNoCollision.Name = "NoSeatSupportTireCollision_" .. corner.name
        supportNoCollision.Part0 = seatSupport
        supportNoCollision.Part1 = wheel
        supportNoCollision.Parent = model

        local chassisNoCollision = Instance.new("NoCollisionConstraint")
        chassisNoCollision.Name = "NoChassisTireCollision_" .. corner.name
        chassisNoCollision.Part0 = chassis
        chassisNoCollision.Part1 = wheel
        chassisNoCollision.Parent = model

        local wheelMount = carrier
        local isFrontWheel = corner.name:sub(1, 1) == "F"
        local isWheelchair = config.DisplayName == "Wheelchair"
        if isFrontWheel then
            local knuckle = Instance.new("Part")
            knuckle.Name = "SteerKnuckle_" .. corner.name
            knuckle.Size = Vector3.new(0.3, 0.3, 0.3)
            knuckle.Transparency = 1
            knuckle.Anchored = false
            knuckle.CanCollide = false
            knuckle.CanTouch = false
            knuckle.Massless = false
            knuckle.CustomPhysicalProperties = PhysicalProperties.new(0.35, 0.8, 0.02, 1, 1)
            knuckle.CFrame = carrier.CFrame
            knuckle.Parent = model

            local carrierSteer = Instance.new("Attachment")
            carrierSteer.Name = "CarrierSteer_" .. corner.name
            carrierSteer.Axis = Vector3.yAxis
            carrierSteer.SecondaryAxis = Vector3.xAxis
            carrierSteer.Parent = carrier

            local knuckleSteer = Instance.new("Attachment")
            knuckleSteer.Name = "KnuckleSteer_" .. corner.name
            knuckleSteer.Axis = Vector3.yAxis
            knuckleSteer.SecondaryAxis = Vector3.xAxis
            knuckleSteer.Parent = knuckle

            local steeringPivot = Instance.new("HingeConstraint")
            steeringPivot.Name = isWheelchair and ("CasterSwivel_" .. corner.name) or ("SteeringServo_" .. corner.name)
            steeringPivot.Attachment0 = carrierSteer
            steeringPivot.Attachment1 = knuckleSteer
            if isWheelchair then
                steeringPivot.ActuatorType = Enum.ActuatorType.None
                steeringPivot.LimitsEnabled = false
            else
                steeringPivot.ActuatorType = isPreview and Enum.ActuatorType.None or Enum.ActuatorType.Servo
                steeringPivot.LimitsEnabled = true
                steeringPivot.LowerAngle = -30
                steeringPivot.UpperAngle = 30
                steeringPivot.AngularSpeed = 4
                steeringPivot.ServoMaxTorque = math.max(config.Mass * config.TurnAcceleration, 2000)
            end
            steeringPivot.Parent = carrier
            wheelMount = knuckle
        end

        local carrierAxle = Instance.new("Attachment")
        carrierAxle.Name = "CarrierAxle_" .. corner.name
        carrierAxle.Axis = Vector3.xAxis
        carrierAxle.SecondaryAxis = Vector3.yAxis
        carrierAxle.Parent = wheelMount

        local wheelAxle = Instance.new("Attachment")
        wheelAxle.Name = "WheelAxle_" .. corner.name
        wheelAxle.Axis = Vector3.xAxis
        wheelAxle.SecondaryAxis = Vector3.yAxis
        wheelAxle.Parent = wheel

        local hinge = Instance.new("HingeConstraint")
        hinge.Name = "WheelMotor_" .. corner.name
        hinge.Attachment0 = carrierAxle
        hinge.Attachment1 = wheelAxle
        local driveWheel = not (isWheelchair and isFrontWheel)
        hinge.ActuatorType = (isPreview or not driveWheel) and Enum.ActuatorType.None or Enum.ActuatorType.Motor
        hinge.AngularVelocity = 0
        hinge:SetAttribute("WheelRadius", wheelRadius)
        local drivenWheelCount = isWheelchair and 2 or 4
        hinge.MotorMaxTorque = math.max(config.Mass * config.Acceleration * wheelRadius / drivenWheelCount * 1.1, 250)
        -- Avoid snapping a light wheel to its target angular speed in one frame.
        hinge.MotorMaxAcceleration = 45
        hinge.Parent = carrier

        local hub = Instance.new("Part")
        hub.Name = "WheelHub_" .. corner.name
        hub.Shape = Enum.PartType.Cylinder
        hub.Size = Vector3.new(wheelWidth * 1.08, wheelRadius * 0.72, wheelRadius * 0.72)
        hub.Material = Enum.Material.Metal
        hub.Color = Color3.fromRGB(130, 140, 150)
        hub.Anchored = false
        hub.CanCollide = false
        hub.CanTouch = false
        hub.Massless = true
        hub.CFrame = wheel.CFrame
        hub.Parent = model
        weldParts(wheel, hub)
    end

    local driveAttachment = Instance.new("Attachment")
    driveAttachment.Name = "DriveAttachment"
    driveAttachment.Parent = chassis

    local driveForce = Instance.new("VectorForce")
    driveForce.Name = "DriveForce"
    driveForce.Attachment0 = driveAttachment
    driveForce.RelativeTo = Enum.ActuatorRelativeTo.World
    driveForce.ApplyAtCenterOfMass = true
    driveForce.Parent = chassis

    local steeringTorque = Instance.new("Torque")
    steeringTorque.Name = "SteeringTorque"
    steeringTorque.Attachment0 = driveAttachment
    steeringTorque.RelativeTo = Enum.ActuatorRelativeTo.World
    steeringTorque.Parent = chassis

    model.Parent = workspace
    if isPreview then
        for _, item in ipairs(model:GetDescendants()) do
            if item:IsA("BasePart") then
                item.Anchored = true
                item.CanCollide = false
                item.CanTouch = false
            end
        end
    else
        -- Keep every independent tire/knuckle assembly server-authoritative too.
        for _, item in ipairs(model:GetDescendants()) do
            if item:IsA("BasePart") and not item.Anchored then
                local canSetOwnership = item:CanSetNetworkOwnership()
                if canSetOwnership then item:SetNetworkOwner(nil) end
            end
        end
    end
    return model, chassis
end

function VehicleFactory.destroy(vehicleModel)
    if vehicleModel and vehicleModel.Parent then vehicleModel:Destroy() end
end

return VehicleFactory
