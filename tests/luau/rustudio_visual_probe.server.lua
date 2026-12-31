local Players = game:GetService("Players")

local function watchCharacter(player, character)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return end
    print(string.format("[RUSTUDIO HEALTH] attached player=%s character=%s health=%.1f max=%.1f state=%s",
        player.Name, character.Name, humanoid.Health, humanoid.MaxHealth, tostring(humanoid:GetState())))
    humanoid.HealthChanged:Connect(function(health)
        local body = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso")
        local pos = body and body.Position or Vector3.zero
        print(string.format("[RUSTUDIO HEALTH] changed player=%s health=%.2f body=(%.2f,%.2f,%.2f)",
            player.Name, health, pos.X, pos.Y, pos.Z))
    end)
    humanoid.Died:Connect(function()
        local body = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso")
        local pos = body and body.Position or Vector3.zero
        print(string.format("[RUSTUDIO HEALTH] DIED player=%s body=(%.2f,%.2f,%.2f) radial=%.2f",
            player.Name, pos.X, pos.Y, pos.Z, Vector3.new(pos.X, 0, pos.Z).Magnitude))
    end)
end

for _, player in ipairs(Players:GetPlayers()) do
    if player.Character then watchCharacter(player, player.Character) end
    player.CharacterAdded:Connect(function(character) watchCharacter(player, character) end)
end
Players.PlayerAdded:Connect(function(player)
    player.CharacterAdded:Connect(function(character) watchCharacter(player, character) end)
end)

local function partState(character, name)
    local part = character:FindFirstChild(name)
    if not part or not part:IsA("BasePart") then return "missing" end
    local p = part.Position
    local v = part.AssemblyLinearVelocity
    return string.format("p=(%.2f,%.2f,%.2f) v=(%.2f,%.2f,%.2f)",
        p.X, p.Y, p.Z, v.X, v.Y, v.Z)
end

for _, player in ipairs(Players:GetPlayers()) do
    local character = player.Character
    if not character then
        print("[RUSTUDIO PROBE] " .. player.Name .. " has no Character")
        continue
    end

    local counts = {Motor6D = 0, BallSocketConstraint = 0, AnimationConstraint = 0,
        AlignPosition = 0, AlignOrientation = 0}
    for _, object in ipairs(character:GetDescendants()) do
        if counts[object.ClassName] ~= nil then
            counts[object.ClassName] += 1
        end
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    print(string.format(
        "[RUSTUDIO PROBE] player=%s ragdoll=%s mode=%s motors=%d sockets=%d animationJoints=%d alignPos=%d alignOri=%d footSteps=%s impulses=%s groundedFeet=%s torsoLean=%s swayPeak=%s controllerGrounded=%s humanoidState=%s platformStand=%s",
        player.Name,
        tostring(character:GetAttribute("MadWheelRagdoll")),
        tostring(character:GetAttribute("MadWheelRagdollMode")),
        counts.Motor6D, counts.BallSocketConstraint, counts.AnimationConstraint,
        counts.AlignPosition, counts.AlignOrientation,
        tostring(character:GetAttribute("MadWheelFootStepCount")),
        tostring(character:GetAttribute("MadWheelStepImpulseCount")),
        tostring(character:GetAttribute("MadWheelFootGroundedCount")),
        tostring(character:GetAttribute("MadWheelTorsoForwardLeanDegrees")),
        tostring(character:GetAttribute("MadWheelTorsoSwayPeakDegrees")),
        tostring(character:GetAttribute("MadWheelControllerGrounded")),
        humanoid and tostring(humanoid:GetState()) or "missing",
        humanoid and tostring(humanoid.PlatformStand) or "missing"
    ))
    print("[RUSTUDIO PROBE] Head " .. partState(character, "Head"))
    print("[RUSTUDIO PROBE] UpperTorso " .. partState(character, "UpperTorso"))
    print("[RUSTUDIO PROBE] LowerTorso " .. partState(character, "LowerTorso"))
    print("[RUSTUDIO PROBE] LeftFoot " .. partState(character, "LeftFoot"))
    print("[RUSTUDIO PROBE] RightFoot " .. partState(character, "RightFoot"))
end
