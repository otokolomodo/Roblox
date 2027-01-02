-- Server-authoritative vehicle abilities with per-player cooldowns.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ArenaBowl = require(script.Parent.ArenaBowl)

local SkillController = {}
local cooldownUntil = {}

local function createEvent()
    local event = ReplicatedStorage:FindFirstChild("UseVehicleSkill")
    if not event then
        event = Instance.new("RemoteEvent")
        event.Name = "UseVehicleSkill"
        event.Parent = ReplicatedStorage
    end
    return event
end

local function useWaterSpill(player, chassis)
    local puddle = Instance.new("Part")
    puddle.Name = "MadWheelWaterSpill"
    puddle.Size = Vector3.new(8, 0.12, 8)
    local spillOffset = chassis.CFrame:VectorToWorldSpace(Vector3.new(0, 0, 5))
    local spillPosition = chassis.Position + spillOffset
    local surfaceNormal = ArenaBowl.SurfaceNormalAt(spillPosition.X, spillPosition.Z)
    local surfaceY = ArenaBowl.SurfaceHeight(Vector3.new(spillPosition.X, 0, spillPosition.Z).Magnitude)
    local surfacePoint = Vector3.new(spillPosition.X, surfaceY + 0.08, spillPosition.Z)
    local forward = chassis.CFrame.LookVector
    forward = forward - surfaceNormal * forward:Dot(surfaceNormal)
    if forward.Magnitude < 0.01 then
        local fallbackAxis = if math.abs(surfaceNormal:Dot(Vector3.xAxis)) < 0.9
            then Vector3.xAxis else Vector3.zAxis
        forward = fallbackAxis - surfaceNormal * fallbackAxis:Dot(surfaceNormal)
    end
    puddle.CFrame = CFrame.lookAt(surfacePoint, surfacePoint + forward.Unit, surfaceNormal)
    puddle.Anchored = true
    puddle.CanCollide = false
    puddle.CanTouch = true
    puddle.Material = Enum.Material.Glass
    puddle.Color = Color3.fromRGB(65, 175, 235)
    puddle.Transparency = 0.35
    puddle.Parent = Workspace

    local hitAt = {}
    puddle.Touched:Connect(function(part)
        local vehicle = part and part:FindFirstAncestorOfClass("Model")
        if not vehicle or vehicle:GetAttribute("DriverUserId") == player.UserId or not vehicle.PrimaryPart then
            return
        end
        if hitAt[vehicle] then
            return
        end
        hitAt[vehicle] = true
        local root = vehicle.PrimaryPart
        local now = os.clock()
        vehicle:SetAttribute("SlipperyUntil", now + 2)
        local velocity = root.AssemblyLinearVelocity
        local direction = Vector3.new(velocity.X, 0, velocity.Z)
        if direction.Magnitude < 1 then
            local look = root.CFrame.LookVector
            direction = Vector3.new(look.X, 0, look.Z)
        end
        if direction.Magnitude < 0.1 then direction = Vector3.new(0, 0, -1) end
        root:ApplyImpulse(direction.Unit * root.AssemblyMass * 8)
    end)

    task.delay(7, function()
        if puddle.Parent then puddle:Destroy() end
    end)
end

local function isActiveDriver(player, record)
    if not player or player.Parent ~= Players
        or player:GetAttribute("InLobby") == true
        or player:GetAttribute("VehicleDestroyed") == true
        or (player:GetAttribute("DriverHP") or 100) <= 0 then
        return false
    end
    local model = record and record.model
    local chassis = model and model.Parent and model.PrimaryPart
    if not chassis or model:GetAttribute("DriverUserId") ~= player.UserId then
        return false
    end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    return humanoid ~= nil and humanoid.Health > 0
end

function SkillController.Init(vehicles)
    local event = createEvent()
    event.OnServerEvent:Connect(function(player)
        local record = vehicles[player]
        if not isActiveDriver(player, record) then return end
        local model = record.model
        local config = record.config
        local chassis = model.PrimaryPart
        local skill = config and config.Skill
        if not skill then return end

        local now = os.clock()
        if now < (cooldownUntil[player] or 0) then
            return
        end

        local mass = math.max(chassis.AssemblyMass, 1)
        local name = skill.Name
        if name == "WheelieGuard" then
            if chassis.CFrame.UpVector:Dot(Vector3.yAxis) < 0.6 then return end
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = {model, player.Character}
            local arena = Workspace:FindFirstChild("GeneratedArena")
            local groundedRearWheels = 0
            for _, suffix in ipairs({"RL", "RR"}) do
                local wheelFolder = model:FindFirstChild("Wheels")
                local wheel = wheelFolder and wheelFolder:FindFirstChild(suffix)
                if wheel then
                    local radius = wheel.Size.Y / 2
                    local ground = Workspace:Raycast(wheel.Position, Vector3.new(0, -(radius + 0.35), 0), params)
                    if ground and arena and ground.Instance:IsDescendantOf(arena) then
                        groundedRearWheels += 1
                    end
                end
            end
            if groundedRearWheels < 2 then return end
            model:SetAttribute("WheelieGuardUntil", now + 1.0)
            cooldownUntil[player] = now + 8
        elseif name == "Jump" then
            if not config.CanJump then return end
            -- Jump is grounded-only and bounded; do not launch the mower at 72 studs/s.
            if chassis.CFrame.UpVector:Dot(Vector3.yAxis) < 0.6 then return end
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = {model, player.Character}
            local arena = Workspace:FindFirstChild("GeneratedArena")
            local groundedWheels = 0
            for _, suffix in ipairs({"FL", "FR", "RL", "RR"}) do
                local wheelFolder = model:FindFirstChild("Wheels")
                local wheel = wheelFolder and wheelFolder:FindFirstChild(suffix)
                if wheel then
                    local radius = wheel.Size.Y / 2
                    local ground = Workspace:Raycast(wheel.Position, Vector3.new(0, -(radius + 0.35), 0), params)
                    if ground and arena and ground.Instance:IsDescendantOf(arena) then
                        groundedWheels += 1
                    end
                end
            end
            if groundedWheels < 3 then return end
            model:SetAttribute("SurfaceAlignDisabledUntil", now + 1.25)
            chassis:ApplyImpulse(Vector3.new(0, mass * 22, 0))
            cooldownUntil[player] = now + 8
        elseif name == "Turbo" then
            model:SetAttribute("TurboUntil", now + 2.5)
            cooldownUntil[player] = now + 8
        elseif name == "WaterSpill" then
            useWaterSpill(player, chassis)
            cooldownUntil[player] = now + 8
        elseif name == "Drift" then
            model:SetAttribute("DriftUntil", now + 6)
            cooldownUntil[player] = now + 14
        end
    end)
    Players.PlayerRemoving:Connect(function(player)
        cooldownUntil[player] = nil
    end)
end

return SkillController
