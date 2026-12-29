-- Server-authoritative drive using powered tires and four independent spring suspensions.
local Workspace = game:GetService("Workspace")
local VehiclePhysics = {}


function VehiclePhysics.applyDrive(vehicleModel, player, config)
    local chassis = vehicleModel.PrimaryPart
    if not chassis or not chassis.Parent then return end
    local driveForce = chassis:FindFirstChild("DriveForce")
    local steeringTorque = chassis:FindFirstChild("SteeringTorque")
    if not driveForce or not steeringTorque then return end

    local mass = math.max(chassis.AssemblyMass, 1)
    local look = chassis.CFrame.LookVector
    local forward = Vector3.new(look.X, 0, look.Z)
    if forward.Magnitude < 0.05 then
        forward = Vector3.new(0, 0, -1)
    else
        forward = forward.Unit
    end
    local velocity = chassis.AssemblyLinearVelocity
    local planarVelocity = Vector3.new(velocity.X, 0, velocity.Z)
    local forwardSpeed = planarVelocity:Dot(forward)
    local throttle = math.clamp(player:GetAttribute("DriveThrottle") or 0, -1, 1)
    local steer = math.clamp(player:GetAttribute("DriveSteer") or 0, -1, 1)
    local brake = math.clamp(player:GetAttribute("DriveBrake") or 0, 0, 1)
    if player:GetAttribute("DriveCameraLock") == true then
        local cameraYaw = player:GetAttribute("DriveCameraYaw") or 0
        local targetForward = Vector3.new(-math.sin(cameraYaw), 0, -math.cos(cameraYaw))
        local headingError = math.atan2(forward:Cross(targetForward).Y, forward:Dot(targetForward))
        steer = math.clamp(headingError / math.rad(32), -1, 1)
    end
    local now = os.clock()

    local driftUntil = vehicleModel:GetAttribute("DriftUntil") or 0
    local drifting = now < driftUntil
    local slippery = now < (vehicleModel:GetAttribute("SlipperyUntil") or 0)
    local tireGrip = config.Traction * (drifting and 0.62 or 1) * (slippery and 0.2 or 1)
    local traction = tireGrip
    local tractionLimit = mass * Workspace.Gravity * traction
    local acceleration = config.Acceleration
    local maxSpeed = config.MaxSpeed
    if drifting then acceleration *= 1.25; maxSpeed *= 1.15 end
    if now < (vehicleModel:GetAttribute("TurboUntil") or 0) then acceleration *= 2.1; maxSpeed *= 1.35 end

    local motorThrottle = brake > 0 and 0 or throttle
    local speedLimited = math.abs(forwardSpeed) >= maxSpeed and throttle * forwardSpeed > 0
    if speedLimited then motorThrottle = 0 end
    local lateralVelocity = planarVelocity - forward * forwardSpeed
    local lateralGrip = slippery and 0.12 or (drifting and 0.35 or 2.2)
    local lateralForce = -lateralVelocity * mass * lateralGrip
    if lateralForce.Magnitude > tractionLimit then lateralForce = lateralForce.Unit * tractionLimit end

    -- Propulsion comes from powered tire contact; chassis forces only provide
    -- lateral grip and a small rolling-resistance term while coasting.
    local rollingDrag = -forward * forwardSpeed * mass * (slippery and 0.002 or 0.012)
    driveForce.Force = lateralForce + rollingDrag
    for _, suffix in ipairs({"FL", "FR", "RL", "RR"}) do
        local carrier = vehicleModel:FindFirstChild("WheelCarrier_" .. suffix)
        local hinge = carrier and carrier:FindFirstChild("WheelMotor_" .. suffix)
        if hinge then
            local wheelRadius = hinge:GetAttribute("WheelRadius") or 0.95
            local wheel = vehicleModel:FindFirstChild("RoadWheel_" .. suffix)
            if wheel and wheel:GetAttribute("GripValue") ~= tireGrip then
                wheel:SetAttribute("GripValue", tireGrip)
                wheel.CustomPhysicalProperties = PhysicalProperties.new(
                    0.7, math.clamp(tireGrip, 0.1, 2.0), 0.02, 1, 1
                )
            end
            local isWheelchair = config.DisplayName == "Wheelchair"
            local isFrontWheel = suffix:sub(1, 1) == "F"
            local steeringServo = carrier:FindFirstChild("SteeringServo_" .. suffix)
            if steeringServo then
                steeringServo.TargetAngle = steer * 30 * math.clamp(1 - math.abs(forwardSpeed) / maxSpeed * 0.6, 0.35, 1)
            end
            local driveWheel = not (isWheelchair and isFrontWheel)
            local shouldMotor = driveWheel and (math.abs(motorThrottle) > 0.01 or brake > 0 or speedLimited)
            hinge.ActuatorType = shouldMotor and Enum.ActuatorType.Motor or Enum.ActuatorType.None
            if shouldMotor then
                local differential = 1
                local drivenWheelCount = 4
                if isWheelchair then
                    drivenWheelCount = 2
                    local side = suffix == "RL" and -1 or 1
                    local travelDirection = motorThrottle < 0 and -1 or 1
                    local differentialAmount = math.clamp(config.TurnAcceleration / 90, 0.2, 0.4)
                    differential = 1 + steer * side * differentialAmount * travelDirection
                end
                local targetSpeed = (brake > 0 or speedLimited) and 0 or -motorThrottle * maxSpeed / wheelRadius * differential
                hinge.AngularVelocity = targetSpeed
                local braking = brake > 0 or speedLimited
                local wheelTorque = mass * (braking and config.BrakingAcceleration or acceleration) * wheelRadius / drivenWheelCount * 1.1
                hinge.MotorMaxTorque = math.max(wheelTorque, 250)
            end
        end
    end

    -- Up cross world-up produces the restoring roll/pitch torque axis.
    local uprightDot = chassis.CFrame.UpVector:Dot(Vector3.yAxis)
    local uprightAxis = chassis.CFrame.UpVector:Cross(Vector3.yAxis)
    if uprightDot < -0.95 then
        -- The cross product is zero at exactly 180 degrees; choose a roll axis
        -- so a fully inverted vehicle can still right itself.
        uprightAxis = chassis.CFrame.RightVector
    end
    local angularVelocity = chassis.AssemblyAngularVelocity
    local yawVelocity = Vector3.yAxis * angularVelocity:Dot(Vector3.yAxis)
    local tiltAngularVelocity = angularVelocity - yawVelocity
    local stabilityTorque = uprightAxis * mass * config.Stability * 16
        - tiltAngularVelocity * mass * config.Stability * 1.5
    steeringTorque.Torque = stabilityTorque
    if now < (vehicleModel:GetAttribute("WheelieGuardUntil") or 0) then
        steeringTorque.Torque += chassis.CFrame.RightVector * mass * 8
    end
end

return VehiclePhysics
