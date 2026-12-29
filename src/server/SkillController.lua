-- Server-authoritative vehicle abilities with per-player cooldowns.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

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
    puddle.CFrame = chassis.CFrame * CFrame.new(0, -chassis.Size.Y / 2 + 0.1, -5)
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
        local velocity = root.AssemblyLinearVelocity
        local direction = Vector3.new(velocity.X, 0, velocity.Z)
        if direction.Magnitude < 1 then
            direction = root.CFrame.LookVector
        end
        root:ApplyImpulse(direction.Unit * root.AssemblyMass * 24)
    end)

    task.delay(7, function()
        if puddle.Parent then puddle:Destroy() end
    end)
end

function SkillController.Init(vehicles)
    local event = createEvent()
    event.OnServerEvent:Connect(function(player)
        local record = vehicles[player]
        local model = record and record.model
        local config = record and record.config
        local chassis = model and model.PrimaryPart
        local skill = config and config.Skill
        if not model or not chassis or not skill then
            return
        end

        local now = os.clock()
        if now < (cooldownUntil[player] or 0) then
            return
        end

        local mass = math.max(chassis.AssemblyMass, 1)
        local name = skill.Name
        if name == "WheelieGuard" then
            model:SetAttribute("WheelieGuardUntil", now + 1.25)
            chassis:ApplyAngularImpulse(chassis.CFrame.RightVector * mass * 35)
            cooldownUntil[player] = now + 8
        elseif name == "Jump" then
            if not config.CanJump then return end
            -- Jump is grounded-only and bounded; do not launch the mower at 72 studs/s.
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = {model, player.Character}
            local ground = Workspace:Raycast(chassis.Position, Vector3.new(0, -4, 0), params)
            if not ground or ground.Instance.Name ~= "ArenaFloor" then return end
            chassis:ApplyImpulse(Vector3.new(0, mass * 22, 0))
            cooldownUntil[player] = now + 8
        elseif name == "Turbo" then
            model:SetAttribute("TurboUntil", now + 2.5)
            chassis:ApplyImpulse(chassis.CFrame.LookVector * mass * 42)
            cooldownUntil[player] = now + 8
        elseif name == "WaterSpill" then
            useWaterSpill(player, chassis)
            cooldownUntil[player] = now + 8
        elseif name == "Drift" then
            model:SetAttribute("DriftUntil", now + 6)
            cooldownUntil[player] = now + 14
        end
    end)
end

return SkillController
