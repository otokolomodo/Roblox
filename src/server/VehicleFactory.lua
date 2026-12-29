-- Builds all MadWheel vehicle shells from the same physical chassis contract.
local VehicleFactory = {}

local function weldParts(root, part)
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = root
    weld.Part1 = part
    weld.Parent = root
end

local function makeVisualPart(model, root, name, size, offset, color, material, shape)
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
    part.CFrame = root.CFrame * CFrame.new(offset)
    part.Parent = model
    weldParts(root, part)
    return part
end

local function addVehicleBody(model, chassis, config)
    local name = config.DisplayName
    if name == "Trash Can" then
        makeVisualPart(model, chassis, "TrashCanBody", Vector3.new(5, 4.8, 5), Vector3.new(0, 2.5, 0), config.BodyColor, Enum.Material.Metal, Enum.PartType.Cylinder)
        makeVisualPart(model, chassis, "TrashCanLid", Vector3.new(5.3, 0.35, 5.3), Vector3.new(0, 5, 0), Color3.fromRGB(65, 70, 75), Enum.Material.Metal)
    elseif name == "Sitting Closet" then
        makeVisualPart(model, chassis, "ClosetBody", Vector3.new(5, 5, 4.5), Vector3.new(0, 3, 0), config.BodyColor, Enum.Material.Wood)
        makeVisualPart(model, chassis, "ClosetDoor", Vector3.new(0.15, 4.5, 4), Vector3.new(2.55, 3, 0), Color3.fromRGB(105, 70, 45), Enum.Material.Wood)
    elseif name == "Shopping Cart" then
        for _, x in ipairs({-2, 2}) do
            makeVisualPart(model, chassis, "CartRail", Vector3.new(0.18, 2.2, 0.18), Vector3.new(x, 2, -1.7), Color3.fromRGB(190, 200, 205), Enum.Material.Metal)
            makeVisualPart(model, chassis, "CartRail", Vector3.new(0.18, 2.2, 0.18), Vector3.new(x, 2, 2.3), Color3.fromRGB(190, 200, 205), Enum.Material.Metal)
        end
        makeVisualPart(model, chassis, "CartHandle", Vector3.new(4.2, 0.2, 0.2), Vector3.new(0, 3.1, -2.8), Color3.fromRGB(45, 48, 52), Enum.Material.Metal)
    elseif name == "Gaming Chair" then
        makeVisualPart(model, chassis, "ChairBack", Vector3.new(3.4, 4, 0.55), Vector3.new(0, 2.6, 2), config.BodyColor)
        makeVisualPart(model, chassis, "ChairHeadrest", Vector3.new(2.3, 1, 0.7), Vector3.new(0, 4.9, 2), Color3.fromRGB(35, 30, 45))
    elseif name == "Wheelchair" then
        makeVisualPart(model, chassis, "WheelchairSeat", Vector3.new(4.2, 0.35, 4), Vector3.new(0, 1, 0), config.BodyColor)
        makeVisualPart(model, chassis, "WheelchairBack", Vector3.new(4, 2.6, 0.35), Vector3.new(0, 2.3, 1.8), config.BodyColor)
        for _, x in ipairs({-2.6, 2.6}) do
            makeVisualPart(model, chassis, "LargeWheel", Vector3.new(0.3, 3.5, 3.5), Vector3.new(x, 0, 0.2), Color3.fromRGB(25, 25, 28), Enum.Material.Rubber, Enum.PartType.Cylinder)
        end
    else
        makeVisualPart(model, chassis, "MowerDeck", Vector3.new(6.2, 0.6, 4.5), Vector3.new(0, 0.9, 0.5), config.BodyColor, Enum.Material.Metal)
        makeVisualPart(model, chassis, "MowerHandle", Vector3.new(0.2, 2.2, 0.2), Vector3.new(0, 2.2, 2.7), Color3.fromRGB(35, 40, 35), Enum.Material.Metal)
    end
end

function VehicleFactory.create(player, spawnCFrame, config)
    local model = Instance.new("Model")
    model.Name = "MadWheelVehicle_" .. player.UserId
    model:SetAttribute("DriverUserId", player.UserId)
    model:SetAttribute("VehicleName", config.DisplayName)
    model:SetAttribute("Durability", config.Durability)
    model:SetAttribute("MaxDurability", config.Durability)
    model:SetAttribute("CanJump", config.CanJump)
    player:SetAttribute("VehicleDurability", config.Durability)
    player:SetAttribute("VehicleDurabilityMax", config.Durability)
    player:SetAttribute("VehicleDestroyed", false)

    local chassis = Instance.new("Part")
    chassis.Name = "Chassis"
    chassis.Size = config.ChassisSize
    chassis.Color = config.BodyColor
    chassis.Material = Enum.Material.Metal
    chassis.Anchored = false
    chassis.CanCollide = true
    chassis.CanTouch = true
    local chassisVolume = config.ChassisSize.X * config.ChassisSize.Y * config.ChassisSize.Z
    local physicalDensity = math.clamp(config.Mass / chassisVolume, 0.1, 100)
    chassis.CustomPhysicalProperties = PhysicalProperties.new(physicalDensity, config.Traction, 0.15, 1, 1)
    chassis.CFrame = spawnCFrame
    chassis.Parent = model
    model.PrimaryPart = chassis

    local seat = Instance.new("VehicleSeat")
    seat.Name = "DriverSeat"
    seat.Size = Vector3.new(2.5, 1, 2.5)
    seat.Color = Color3.fromRGB(35, 38, 45)
    seat.Material = Enum.Material.SmoothPlastic
    seat.Anchored = false
    seat.CanCollide = true
    seat.Massless = true
    seat.CFrame = chassis.CFrame * CFrame.new(0, config.SeatOffsetY or (config.ChassisSize.Y / 2 + 1.1), 0)
    seat.Parent = model
    weldParts(chassis, seat)

    addVehicleBody(model, chassis, config)

    local halfWidth = config.ChassisSize.X / 2
    local halfLength = config.ChassisSize.Z / 2
    for _, x in ipairs({-halfWidth, halfWidth}) do
        for _, z in ipairs({-halfLength * 0.7, halfLength * 0.7}) do
            makeVisualPart(
                model, chassis, "Wheel",
                Vector3.new(0.75, 1.4, 1.4),
                Vector3.new(x, -config.ChassisSize.Y / 2, z),
                Color3.fromRGB(18, 18, 20),
                Enum.Material.Rubber,
                Enum.PartType.Cylinder
            )
        end
    end

    local forceAttachment = Instance.new("Attachment")
    forceAttachment.Name = "PhysicsAttachment"
    forceAttachment.Parent = chassis

    local driveForce = Instance.new("VectorForce")
    driveForce.Name = "DriveForce"
    driveForce.Attachment0 = forceAttachment
    driveForce.RelativeTo = Enum.ActuatorRelativeTo.World
    driveForce.ApplyAtCenterOfMass = true
    driveForce.Parent = chassis

    local steeringTorque = Instance.new("Torque")
    steeringTorque.Name = "SteeringTorque"
    steeringTorque.Attachment0 = forceAttachment
    steeringTorque.RelativeTo = Enum.ActuatorRelativeTo.World
    steeringTorque.Parent = chassis

    model.Parent = workspace
    chassis:SetNetworkOwner(nil)
    return model, seat
end

function VehicleFactory.destroy(vehicleModel)
    if vehicleModel and vehicleModel.Parent then
        vehicleModel:Destroy()
    end
end

return VehicleFactory
