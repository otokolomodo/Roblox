-- Server-authoritative vehicle abilities with per-player cooldowns.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ArenaBowl = require(script.Parent.ArenaBowl)
local CombatController = require(script.Parent.CombatController)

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

local function countGroundedWheels(model, character, wheelNames)
    local arena = Workspace:FindFirstChild("GeneratedArena")
    if not arena then return 0 end
    local wheelFolder = model:FindFirstChild("Wheels")
    if not wheelFolder then return 0 end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {model, character}
    params.RespectCanCollide = true

    local grounded = 0
    for _, wheelName in ipairs(wheelNames) do
        local wheel = wheelFolder:FindFirstChild(wheelName)
        if wheel and wheel:IsA("BasePart") then
            local normal = ArenaBowl.SurfaceNormalAt(wheel.Position.X, wheel.Position.Z)
            local radius = wheel.Size.Y * 0.5
            local hit = Workspace:Raycast(wheel.Position + normal * 0.05,
                -normal * (radius + 0.45), params)
            if hit and hit.Instance:IsDescendantOf(arena) then
                grounded += 1
            end
        end
    end
    return grounded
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
        -- The existing mobile SKILL action activates the selected lasso as well
        -- as vehicle abilities; no separate attack button is required.
        if player:GetAttribute("SelectedWeapon") == "Lasso" then
            CombatController.TryLasso(player, vehicles)
            return
        end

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
            local groundedRearWheels = countGroundedWheels(model, player.Character, {"RL", "RR"})
            if groundedRearWheels < 2 then return end
            model:SetAttribute("WheelieGuardUntil", now + 1.0)
            cooldownUntil[player] = now + 8
        elseif name == "Jump" then
            if not config.CanJump then return end
            -- Jump is grounded-only and bounded; do not launch the mower at 72 studs/s.
            if chassis.CFrame.UpVector:Dot(Vector3.yAxis) < 0.6 then return end
            local groundedWheels = countGroundedWheels(model, player.Character, {"FL", "FR", "RL", "RR"})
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
