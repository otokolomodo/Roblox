-- One mass-aware hybrid physics path shared by the entire MadWheel roster.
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
    local now = os.clock()

    local traction = config.Traction
    local driftUntil = vehicleModel:GetAttribute("DriftUntil") or 0
    if now < driftUntil then
        traction = traction * 0.62
    end

    local tractionLimit = mass * Workspace.Gravity * traction
    local acceleration = config.Acceleration
    local maxSpeed = config.MaxSpeed
    if now < driftUntil then
        acceleration = acceleration * 1.25
        maxSpeed = maxSpeed * 1.15
    end
    local turboUntil = vehicleModel:GetAttribute("TurboUntil") or 0
    if now < turboUntil then
        acceleration = acceleration * 2.1
    end

    local requestedForce = mass * acceleration * throttle
    local longitudinalForce = math.clamp(requestedForce, -tractionLimit, tractionLimit)

    if math.abs(forwardSpeed) > maxSpeed and throttle * forwardSpeed > 0 then
        longitudinalForce = -math.sign(forwardSpeed) * math.min(
            tractionLimit,
            mass * config.BrakingAcceleration
        )
    end

    driveForce.Force = forward * longitudinalForce

    local speedFactor = math.clamp(math.abs(forwardSpeed) / 12, 0.15, 1)
    local turnScale = config.TurnAcceleration * config.Stability
    local yawTorque = -steer * mass * turnScale * speedFactor
    steeringTorque.Torque = Vector3.new(0, yawTorque, 0)

    local wheelieUntil = vehicleModel:GetAttribute("WheelieGuardUntil") or 0
    if now < wheelieUntil then
        steeringTorque.Torque += chassis.CFrame.RightVector * mass * 22
    end
end

return VehiclePhysics
