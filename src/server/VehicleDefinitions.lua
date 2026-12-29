-- Data-only roster. All vehicles use VehiclePhysics; only physical parameters and skill behavior differ.
local VehicleDefinitions = {
    Wheelchair = {
        WheelRadius = 1.05, WheelWidth = 0.28,
        DisplayName = "Wheelchair",
        Mass = 70, Density = 0.75, Acceleration = 42, BrakingAcceleration = 58, MaxSpeed = 68,
        TurnAcceleration = 31, Traction = 1.05, Stability = 0.75,
        Durability = 115, BodyColor = Color3.fromRGB(65, 155, 235),
        CanJump = false, Skill = {Name = "WheelieGuard", Cooldown = 8},
        ChassisSize = Vector3.new(4.5, 1.35, 5), SeatOffsetY = 1.8,
    },
    TrashCan = {
        WheelRadius = 1.2, WheelWidth = 0.62,
        DisplayName = "Trash Can",
        Mass = 240, Density = 2.6, Acceleration = 17, BrakingAcceleration = 30, MaxSpeed = 37,
        TurnAcceleration = 13, Traction = 1.35, Stability = 1.7,
        Durability = 260, BodyColor = Color3.fromRGB(105, 112, 120),
        CanJump = false, Skill = nil,
        ChassisSize = Vector3.new(6.5, 1.8, 6.5), SeatOffsetY = 2.0,
    },
    Lawnmower = {
        WheelRadius = 0.85, WheelWidth = 0.42,
        DisplayName = "Lawnmower",
        Mass = 95, Density = 1.05, Acceleration = 39, BrakingAcceleration = 52, MaxSpeed = 58,
        TurnAcceleration = 25, Traction = 1.1, Stability = 0.9,
        Durability = 75, BodyColor = Color3.fromRGB(65, 175, 75),
        CanJump = true, Skill = {Name = "Jump", Cooldown = 8},
        ChassisSize = Vector3.new(6, 1.25, 6), SeatOffsetY = 1.65,
    },
    GamingChair = {
        WheelRadius = 0.58, WheelWidth = 0.38,
        DisplayName = "Gaming Chair",
        Mass = 85, Density = 0.9, Acceleration = 31, BrakingAcceleration = 44, MaxSpeed = 76,
        TurnAcceleration = 23, Traction = 1.0, Stability = 1.8,
        Durability = 125, BodyColor = Color3.fromRGB(165, 70, 220),
        CanJump = false, Skill = {Name = "Turbo", Cooldown = 8},
        ChassisSize = Vector3.new(4.5, 1.25, 5.5), SeatOffsetY = 2.0,
    },
    SittingCloset = {
        WheelRadius = 0.82, WheelWidth = 0.44,
        DisplayName = "Sitting Closet",
        Mass = 155, Density = 1.6, Acceleration = 23, BrakingAcceleration = 36, MaxSpeed = 43,
        TurnAcceleration = 18, Traction = 1.15, Stability = 1.35,
        Durability = 150, BodyColor = Color3.fromRGB(35, 115, 175),
        CanJump = false, Skill = {Name = "WaterSpill", Cooldown = 8},
        ChassisSize = Vector3.new(5.5, 1.6, 5), SeatOffsetY = 2.2,
    },
    ShoppingCart = {
        WheelRadius = 0.48, WheelWidth = 0.22,
        DisplayName = "Shopping Cart",
        Mass = 55, Density = 0.55, Acceleration = 46, BrakingAcceleration = 60, MaxSpeed = 64,
        TurnAcceleration = 38, Traction = 0.8, Stability = 0.55,
        Durability = 65, BodyColor = Color3.fromRGB(185, 195, 200),
        CanJump = false, Skill = {Name = "Drift", Cooldown = 8, ActiveDuration = 6},
        ChassisSize = Vector3.new(4.5, 1.5, 6), SeatOffsetY = 2.0,
    },
}

VehicleDefinitions.DefaultVehicle = "Lawnmower"
VehicleDefinitions.Names = {"Wheelchair", "TrashCan", "Lawnmower", "GamingChair", "SittingCloset", "ShoppingCart"}

function VehicleDefinitions.get(name)
    return VehicleDefinitions[name] or VehicleDefinitions[VehicleDefinitions.DefaultVehicle]
end

function VehicleDefinitions.isValid(name)
    return type(name) == "string" and VehicleDefinitions[name] ~= nil
end

return VehicleDefinitions
