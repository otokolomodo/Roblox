-- Server-authoritative hybrid drive and four-corner raycast suspension.
local Workspace = game:GetService("Workspace")
local VehiclePhysics = {}

local function applySuspension(chassis, vehicleModel, mass, driverCharacter, config)
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = {vehicleModel, driverCharacter}
    local restLength = 1.6
    local maxLength = 2.35
    local springK = mass * Workspace.Gravity / (4 * 0.55)
    local damping = mass * 4.8
    for _, suffix in ipairs({"FL", "FR", "RL", "RR"}) do
        local attachment = chassis:FindFirstChild("Suspension" .. suffix)
        local force = chassis:FindFirstChild("SuspensionForce" .. suffix)
        if attachment and force then
            local origin = attachment.WorldPosition
            local result = Workspace:Raycast(origin, -chassis.CFrame.UpVector * (maxLength), rayParams)
            local applied = Vector3.zero
            if result and result.Instance.Name == "ArenaFloor" then
                local distance = (origin - result.Position).Magnitude
                local compression = math.clamp(restLength - distance, 0, restLength)
                local pointVelocity = chassis:GetVelocityAtPosition(origin)
                local spring = compression * springK
                local damper = -pointVelocity:Dot(chassis.CFrame.UpVector) * damping
                local magnitude = math.max(0, spring + damper)
                applied = chassis.CFrame.UpVector * magnitude
            end
            force.Force = applied
        end
    end
end

function VehiclePhysics.applyDrive(vehicleModel, player, config)
    local chassis = vehicleModel.PrimaryPart
    if not chassis or not chassis.Parent then return end
    local driveForce = chassis:FindFirstChild("DriveForce")
    local steeringTorque = chassis:FindFirstChild("SteeringTorque")
    if not driveForce or not steeringTorque then return end

    local mass = math.max(chassis.AssemblyMass, 1)
    local forward = chassis.CFrame.LookVector
    local velocity = chassis.AssemblyLinearVelocity
    local forwardSpeed = velocity:Dot(forward)
    local throttle = math.clamp(player:GetAttribute("DriveThrottle") or 0, -1, 1)
    local steer = math.clamp(player:GetAttribute("DriveSteer") or 0, -1, 1)
    local brake = math.clamp(player:GetAttribute("DriveBrake") or 0, 0, 1)
    local now = os.clock()

    local driftUntil = vehicleModel:GetAttribute("DriftUntil") or 0
    local drifting = now < driftUntil
    local traction = config.Traction * (drifting and 0.62 or 1)
    local tractionLimit = mass * Workspace.Gravity * traction
    local acceleration = config.Acceleration
    local maxSpeed = config.MaxSpeed
    if drifting then acceleration *= 1.25; maxSpeed *= 1.15 end
    if now < (vehicleModel:GetAttribute("TurboUntil") or 0) then acceleration *= 2.1 end

    local requestedLongitudinal = mass * acceleration * throttle
    if brake > 0 then
        if math.abs(forwardSpeed) > 0.35 then
            requestedLongitudinal = -math.sign(forwardSpeed) * mass * config.BrakingAcceleration * brake
        else
            requestedLongitudinal = 0
        end
    elseif math.abs(forwardSpeed) > maxSpeed and throttle * forwardSpeed > 0 then
        requestedLongitudinal = -math.sign(forwardSpeed) * mass * config.BrakingAcceleration
    end
    local longitudinal = math.clamp(requestedLongitudinal, -tractionLimit, tractionLimit)
    longitudinal -= forwardSpeed * mass * 0.08
    local lateralVelocity = velocity - forward * forwardSpeed
    local lateralGrip = drifting and 0.35 or 2.2
    local lateralForce = -lateralVelocity * mass * lateralGrip
    if lateralForce.Magnitude > tractionLimit then lateralForce = lateralForce.Unit * tractionLimit end

    applySuspension(chassis, vehicleModel, mass, player.Character, config)
    driveForce.Force = forward * longitudinal + lateralForce

    local speedFactor = math.clamp(math.abs(forwardSpeed) / 12, 0.15, 1)
    local yawTorque = -steer * mass * config.TurnAcceleration * config.Stability * speedFactor
    -- Cross-product order matters: this torque must rotate a tilted chassis back
    -- toward world-up, not amplify its roll/pitch.
    local uprightAxis = Vector3.yAxis:Cross(chassis.CFrame.UpVector)
    local stabilityTorque = uprightAxis * mass * config.Stability * 16
        - chassis.AssemblyAngularVelocity * mass * config.Stability * 1.5
    local wheelRadius = config.DisplayName == "Trash Can" and 1.15 or 0.95
    for _, suffix in ipairs({"FL", "FR", "RL", "RR"}) do
        local motor = chassis:FindFirstChild("WheelMotor_" .. suffix)
        if motor then
            motor.AngularVelocity = -forwardSpeed / wheelRadius
        end
    end
    steeringTorque.Torque = Vector3.new(0, yawTorque, 0) + stabilityTorque
    if now < (vehicleModel:GetAttribute("WheelieGuardUntil") or 0) then
        steeringTorque.Torque += chassis.CFrame.RightVector * mass * 22
    end
end

return VehiclePhysics
