-- One mass-aware hybrid physics path shared by the entire MadWheel roster.
local Workspace = game:GetService("Workspace")

local VehiclePhysics = {}

function VehiclePhysics.applyDrive(vehicleModel, seat, config)
    local chassis = vehicleModel.PrimaryPart
    if not chassis or not chassis.Parent then return end

    local driveForce = chassis:FindFirstChild("DriveForce")
    local steeringTorque = chassis:FindFirstChild("SteeringTorque")
    if not driveForce or not steeringTorque then return end

    local mass = math.max(chassis.AssemblyMass, 1)
    local forward = chassis.CFrame.LookVector
    local velocity = chassis.AssemblyLinearVelocity
    local forwardSpeed = velocity:Dot(forward)
    local throttle = seat.ThrottleFloat
    local steer = seat.SteerFloat
    local now = os.clock()

    local driftUntil = vehicleModel:GetAttribute("DriftUntil") or 0
    local drifting = now < driftUntil
    local traction = config.Traction * (drifting and 0.62 or 1)
    local tractionLimit = mass * Workspace.Gravity * traction

    local acceleration = config.Acceleration
    local maxSpeed = config.MaxSpeed
    if drifting then
        acceleration *= 1.25
        maxSpeed *= 1.15
    end

    local turboUntil = vehicleModel:GetAttribute("TurboUntil") or 0
    if now < turboUntil then acceleration *= 2.1 end

    local requestedForce = mass * acceleration * throttle
    local longitudinalForce = math.clamp(requestedForce, -tractionLimit, tractionLimit)
    if math.abs(forwardSpeed) > maxSpeed and throttle * forwardSpeed > 0 then
        longitudinalForce = -math.sign(forwardSpeed) * math.min(
            tractionLimit,
            mass * config.BrakingAcceleration
        )
    end

    -- Lateral grip makes the same traction model affect cornering and drifting.
    local lateralVelocity = velocity - forward * forwardSpeed
    local lateralGrip = drifting and 0.35 or 2.2
    local lateralForce = -lateralVelocity * mass * lateralGrip
    if lateralForce.Magnitude > tractionLimit then
        lateralForce = lateralForce.Unit * tractionLimit
    end

    -- Raycast spring/damper acts as a shared simplified suspension while grounded.
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = {vehicleModel}
    local halfHeight = chassis.Size.Y / 2
    local rayLength = halfHeight + 2.5
    local groundHit = Workspace:Raycast(chassis.Position, Vector3.new(0, -rayLength, 0), rayParams)
    local suspensionForce = Vector3.zero
    if groundHit and groundHit.Instance.Name == "ArenaFloor" then
        local targetDistance = halfHeight + 0.8
        local compression = math.clamp(targetDistance - groundHit.Distance, 0, 0.7)
        local springAcceleration = compression * 50 - velocity.Y * 8
        if springAcceleration > 0 then
            suspensionForce = Vector3.new(0, mass * springAcceleration, 0)
        end
    end

    driveForce.Force = forward * longitudinalForce + lateralForce + suspensionForce

    local speedFactor = math.clamp(math.abs(forwardSpeed) / 12, 0.15, 1)
    local yawTorque = -steer * mass * config.TurnAcceleration * config.Stability * speedFactor
    local uprightAxis = chassis.CFrame.UpVector:Cross(Vector3.yAxis)
    local stabilityTorque = uprightAxis * mass * config.Stability * 12
        - chassis.AssemblyAngularVelocity * mass * config.Stability * 0.8
    steeringTorque.Torque = Vector3.new(0, yawTorque, 0) + stabilityTorque

    local wheelieUntil = vehicleModel:GetAttribute("WheelieGuardUntil") or 0
    if now < wheelieUntil then
        steeringTorque.Torque += chassis.CFrame.RightVector * mass * 22
    end
end

return VehiclePhysics
