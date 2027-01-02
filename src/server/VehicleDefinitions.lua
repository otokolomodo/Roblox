-- Vehicle roster and gameplay traits. Raycer tune modules own all driving/suspension parameters.
local VehicleDefinitions = {
    Wheelchair = {
        WheelRadius = 1.05, WheelWidth = 0.28,
        DisplayName = "Wheelchair",
        Mass = 70,
        Durability = 115, BodyColor = Color3.fromRGB(65, 155, 235),
        CanJump = false, Skill = {Name = "WheelieGuard", Cooldown = 8},
        ChassisSize = Vector3.new(4.5, 1.35, 5), SeatOffsetY = 1.8,
    },
    TrashCan = {
        WheelRadius = 1.2, WheelWidth = 0.62,
        DisplayName = "Dumpster",
        Mass = 240,
        Durability = 260, BodyColor = Color3.fromRGB(105, 112, 120),
        CanJump = false, Skill = nil,
        ChassisSize = Vector3.new(6.5, 1.8, 6.5), SeatOffsetY = 2.0,
    },
    Lawnmower = {
        WheelRadius = 0.85, WheelWidth = 0.42,
        DisplayName = "Lawnmower",
        Mass = 95,
        Durability = 75, BodyColor = Color3.fromRGB(65, 175, 75),
        CanJump = true, Skill = {Name = "Jump", Cooldown = 8},
        ChassisSize = Vector3.new(4.8, 1.25, 4.0), SeatOffsetY = 1.25,
    },
    GamingChair = {
        WheelRadius = 0.58, WheelWidth = 0.38,
        DisplayName = "Gaming Chair",
        Mass = 85,
        Durability = 125, BodyColor = Color3.fromRGB(165, 70, 220),
        CanJump = false, Skill = {Name = "Turbo", Cooldown = 8},
        ChassisSize = Vector3.new(4.5, 1.25, 5.5), SeatOffsetY = 2.0,
    },
    SittingCloset = {
        WheelRadius = 0.82, WheelWidth = 0.44,
        DisplayName = "Sitting Closet",
        Mass = 155,
        Durability = 150, BodyColor = Color3.fromRGB(35, 115, 175),
        CanJump = false, Skill = {Name = "WaterSpill", Cooldown = 8},
        ChassisSize = Vector3.new(5.5, 1.6, 5), SeatOffsetY = 2.2,
    },
    ShoppingCart = {
        WheelRadius = 0.48, WheelWidth = 0.22,
        DisplayName = "Shopping Cart",
        Mass = 55,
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
