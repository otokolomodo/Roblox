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

    local motorThrottle = brake > 0 and 0 or throttle
    if math.abs(forwardSpeed) >= maxSpeed and throttle * forwardSpeed > 0 then
        motorThrottle = 0
    end
    local lateralVelocity = velocity - forward * forwardSpeed
    local lateralGrip = drifting and 0.35 or 2.2
    local lateralForce = -lateralVelocity * mass * lateralGrip
    if lateralForce.Magnitude > tractionLimit then lateralForce = lateralForce.Unit * tractionLimit end

    -- Propulsion comes from powered tire contact; chassis force only controls lateral grip.
    driveForce.Force = lateralForce
    local wheelRadius = config.DisplayName == "Trash Can" and 1.15 or 0.95
    local targetWheelSpeed = motorThrottle * maxSpeed / wheelRadius
    local wheelTorque = mass * (brake > 0 and config.BrakingAcceleration or acceleration) * wheelRadius / 4 * 2
    for _, suffix in ipairs({"FL", "FR", "RL", "RR"}) do
        local carrier = vehicleModel:FindFirstChild("WheelCarrier_" .. suffix)
        local hinge = carrier and carrier:FindFirstChild("WheelMotor_" .. suffix)
        if hinge then
            hinge.AngularVelocity = targetWheelSpeed
            hinge.MotorMaxTorque = math.max(wheelTorque, 1500)
        end
    end

    local speedFactor = math.clamp(math.abs(forwardSpeed) / 12, 0.15, 1)
    local yawTorque = -steer * mass * config.TurnAcceleration * config.Stability * speedFactor
    -- Up cross world-up produces the restoring roll/pitch torque axis.
    local uprightAxis = chassis.CFrame.UpVector:Cross(Vector3.yAxis)
    local stabilityTorque = uprightAxis * mass * config.Stability * 16
        - chassis.AssemblyAngularVelocity * mass * config.Stability * 1.5
    steeringTorque.Torque = Vector3.new(0, yawTorque, 0) + stabilityTorque
    if now < (vehicleModel:GetAttribute("WheelieGuardUntil") or 0) then
        steeringTorque.Torque += chassis.CFrame.RightVector * mass * 22
    end
end

return VehiclePhysics
