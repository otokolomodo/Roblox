-- Shared mass-aware vehicle movement model for every MadWheel vehicle.
local Workspace = game:GetService("Workspace")

local VehiclePhysics = {}

function VehiclePhysics.applyDrive(vehicleModel, seat, config)
    local chassis = vehicleModel.PrimaryPart
    if not chassis or not chassis.Parent then
        return
    end

    local driveForce = chassis:FindFirstChild("DriveForce")
    local steeringTorque = chassis:FindFirstChild("SteeringTorque")
    if not driveForce or not steeringTorque then
        return
    end

    local mass = math.max(chassis.AssemblyMass, 1)
    local forward = chassis.CFrame.LookVector
    local velocity = chassis.AssemblyLinearVelocity
    local forwardSpeed = velocity:Dot(forward)
    local throttle = seat.ThrottleFloat
    local steer = seat.SteerFloat

    local tractionLimit = mass * Workspace.Gravity * config.Traction
    local requestedForce = mass * config.Acceleration * throttle
    local longitudinalForce = math.clamp(requestedForce, -tractionLimit, tractionLimit)

    if math.abs(forwardSpeed) > config.MaxSpeed and throttle * forwardSpeed > 0 then
        longitudinalForce = -math.sign(forwardSpeed) * math.min(
            tractionLimit,
            mass * config.BrakingAcceleration
        )
    end

    driveForce.Force = forward * longitudinalForce

    local speedFactor = math.clamp(math.abs(forwardSpeed) / 12, 0.15, 1)
    local yawTorque = -steer * mass * config.TurnAcceleration * speedFactor
    steeringTorque.Torque = Vector3.new(0, yawTorque, 0)
end

return VehiclePhysics
