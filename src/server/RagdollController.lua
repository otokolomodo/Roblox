-- Full-body, persistent physics ragdoll for R6 and R15.
-- Every Motor6D is replaced by a freely rotating BallSocketConstraint.
local RagdollController = {}

local function jointLimits(name)
    local n = name:gsub("%s+", "")
    if n == "Neck" then return 65, -80, 80 end
    if n == "Waist" or n == "RootJoint" or n == "Root" then return 75, -80, 80 end
    if n:find("Shoulder") or n:find("Hip") then return 140, -120, 120 end
    if n:find("Elbow") or n:find("Knee") then return 145, -10, 145 end
    return 150, -140, 140
end

function RagdollController.EnableRagdoll(character)
    if not character or not character.Parent or character:GetAttribute("MadWheelRagdoll") then
        return false
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root or humanoid.Health <= 0 then
        return false
    end

    local motors = {}
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("Motor6D") and object.Part0 and object.Part1 then
            table.insert(motors, object)
        end
    end
    if #motors == 0 then
        warn("[MadWheel] Ragdoll aborted: no Motor6D joints in " .. character.Name)
        return false
    end

    character:SetAttribute("MadWheelRagdoll", true)

    -- Stop the Humanoid controller from trying to stand, walk, or animate the rig.
    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = false
    humanoid.AutoRotate = false
    humanoid.PlatformStand = true
    humanoid.JumpPower = 0
    humanoid.JumpHeight = 0
    humanoid.EvaluateStateMachine = false

    local animate = character:FindFirstChild("Animate")
    if animate then animate:Destroy() end

    -- Give the limbs physical mass and collision; keep only the invisible root non-collidable.
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("BasePart") then
            local accessory = object:FindFirstAncestorOfClass("Accessory")
            if accessory then
                object.CanCollide = false
                object.CanTouch = false
                object.Massless = true
            else
                object.Anchored = false
                object.CanCollide = object ~= root
                object.CanTouch = true
                object.Massless = object == root
                object.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.55, 0.05, 1, 1)
            end
        end
    end

    -- Create all physical joints before removing the animation-driven Motor6Ds.
    for _, motor in ipairs(motors) do
        local part0, part1 = motor.Part0, motor.Part1
        local a0 = Instance.new("Attachment")
        a0.Name = "MW_RagdollA0_" .. motor.Name
        a0.CFrame = motor.C0
        a0.Parent = part0

        local a1 = Instance.new("Attachment")
        a1.Name = "MW_RagdollA1_" .. motor.Name
        a1.CFrame = motor.C1
        a1.Parent = part1

        local noCollision = Instance.new("NoCollisionConstraint")
        noCollision.Name = "MW_RagdollNoCollision_" .. motor.Name
        noCollision.Part0 = part0
        noCollision.Part1 = part1
        noCollision.Parent = character

        local upper, lowerTwist, upperTwist = jointLimits(motor.Name)
        local socket = Instance.new("BallSocketConstraint")
        socket.Name = "MW_RagdollSocket_" .. motor.Name
        socket.Attachment0 = a0
        socket.Attachment1 = a1
        socket.LimitsEnabled = true
        socket.UpperAngle = upper
        socket.TwistLimitsEnabled = true
        socket.TwistLowerAngle = lowerTwist
        socket.TwistUpperAngle = upperTwist
        socket.MaxFrictionTorque = 0
        socket.Restitution = 0
        socket.RigidityEnabled = false
        socket.Parent = character

        motor:Destroy()
    end

    -- Server owns the ragdoll assembly so client-side Humanoid control cannot hold it upright.
    pcall(function()
        root:SetNetworkOwner(nil)
    end)
    humanoid:ChangeState(Enum.HumanoidStateType.Physics)

    print("[MadWheel] Full-body ragdoll enabled for " .. character.Name .. " (" .. #motors .. " joints).")
    return true
end

return RagdollController
