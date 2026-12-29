-- Creates a simple four-wheel placeholder chassis for the first playable slice.
local VehicleFactory = {}

local function weldParts(root, part)
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = root
    weld.Part1 = part
    weld.Parent = root
end

local function makeVisualPart(model, root, name, size, localOffset, color, material, shape)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Color = color
    part.Material = material or Enum.Material.SmoothPlastic
    part.Shape = shape or Enum.PartType.Block
    part.Anchored = false
    part.CanCollide = false
    part.Massless = true
    part.CFrame = root.CFrame * CFrame.new(localOffset)
    part.Parent = model
    weldParts(root, part)
    return part
end

function VehicleFactory.create(player, spawnCFrame, config)
    local model = Instance.new("Model")
    model.Name = "MadWheelVehicle_" .. player.UserId
    model:SetAttribute("DriverUserId", player.UserId)
    model:SetAttribute("Durability", config.Durability)

    local chassis = Instance.new("Part")
    chassis.Name = "Chassis"
    chassis.Size = Vector3.new(6, 1, 8)
    chassis.Color = config.BodyColor
    chassis.Material = Enum.Material.Metal
    chassis.Anchored = false
    chassis.CanCollide = true
    chassis.CustomPhysicalProperties = PhysicalProperties.new(
        config.Density,
        config.Traction,
        0.15,
        1,
        1
    )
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
    seat.CFrame = chassis.CFrame * CFrame.new(0, 1.1, 0.4)
    seat.Parent = model
    weldParts(chassis, seat)

    makeVisualPart(
        model,
        chassis,
        "SeatBack",
        Vector3.new(2.5, 2, 0.45),
        Vector3.new(0, 2.1, 1.35),
        Color3.fromRGB(24, 27, 33)
    )

    for _, x in ipairs({-3.05, 3.05}) do
        for _, z in ipairs({-2.6, 2.6}) do
            makeVisualPart(
                model,
                chassis,
                "Wheel",
                Vector3.new(0.75, 1.5, 1.5),
                Vector3.new(x, -0.2, z),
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
