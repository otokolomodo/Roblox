-- Builds Raycer-compatible vehicle models and attaches MadWheel visual shells.
local VehicleFactory = {}

local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ArenaBowl = require(script.Parent.ArenaBowl)
local raycerFolder = ReplicatedStorage:WaitForChild("MadWheelShared"):WaitForChild("Raycer")
local Raycer = require(raycerFolder:WaitForChild("initModule"))

local CREATOR_STORE_ASSETS = {
    Wheelchair = 136484762793914,
    Dumpster = 5445733952,
    Lawnmower = 72706756,
    ["Gaming Chair"] = 9435226454,
    ["Sitting Closet"] = 961375507,
    ["Shopping Cart"] = 14425133205,
}

local VISUAL_TARGET_SIZE = {
    Wheelchair = Vector3.new(5.8, 4.6, 6.2),
    Dumpster = Vector3.new(7.2, 4.4, 7.0),
    Lawnmower = Vector3.new(6.8, 3.4, 7.2),
    ["Gaming Chair"] = Vector3.new(5.4, 7.6, 6.4),
    ["Sitting Closet"] = Vector3.new(6.2, 6.4, 6.2),
    ["Shopping Cart"] = Vector3.new(5.4, 5.8, 7.4),
}

local assetTemplates = {}
local unavailableAssetTemplates = {}

local function loadCreatorStoreTemplate(vehicleName)
    local assetId = CREATOR_STORE_ASSETS[vehicleName]
    if not assetId then return nil end
    if assetTemplates[vehicleName] and assetTemplates[vehicleName].Parent then
        return assetTemplates[vehicleName]
    end
    -- Failed third-party access is stable for the lifetime of this server.
    -- Do not retry slow Creator Store requests on every lobby preview or spawn.
    if unavailableAssetTemplates[vehicleName] then return nil end

    local loaded
    -- Do not read AssetService.AllowInsertFreeAssets from game code: its access is
    -- restricted. Attempt the load inside pcall and handle disabled permissions.
    local ok, result = pcall(function()
        return AssetService:LoadAssetAsync(assetId)
    end)
    if ok then loaded = result end

    -- If third-party loading is disabled, InsertService can still load models
    -- the experience creator has already added to their Roblox inventory.
    if not loaded then
        local ok, result = pcall(function()
            return InsertService:LoadAsset(assetId)
        end)
        if ok then loaded = result end
    end
    if not loaded then
        unavailableAssetTemplates[vehicleName] = true
        warn("[MadWheel] Cannot load Creator Store asset " .. tostring(assetId)
            .. " for " .. vehicleName .. ". Add it to the experience creator inventory or enable Allow Loading Third Party Assets.")
        return nil
    end

    for _, item in ipairs(loaded:GetDescendants()) do
        if item:IsA("LuaSourceContainer") or item:IsA("Sound") or item:IsA("Animation")
            or item:IsA("Tool") or item:IsA("Humanoid") or item:IsA("Seat")
            or item:IsA("VehicleSeat") or item:IsA("Constraint") or item:IsA("JointInstance") then
            item:Destroy()
        elseif item:IsA("BasePart") then
            item.Anchored = true
            item.CanCollide = false
            item.CanTouch = false
            item.CanQuery = false
            item.Massless = true
        end
    end

    loaded.Name = "MadWheelAsset_" .. vehicleName:gsub("%s+", "")
    loaded.Parent = ServerStorage
    assetTemplates[vehicleName] = loaded
    return loaded
end

local function attachCreatorStoreVisual(model, visualRoot, config)
    local template = loadCreatorStoreTemplate(config.DisplayName)
    if not template then return false end

    local visual = template:Clone()
    visual.Name = config.DisplayName:gsub("%s+", "") .. "Visual"
    local targetSize = VISUAL_TARGET_SIZE[config.DisplayName] or (config.ChassisSize + Vector3.new(1, 3, 1))
    local _, currentSize = visual:GetBoundingBox()
    if currentSize.X > 0 and currentSize.Y > 0 and currentSize.Z > 0 then
        local scale = math.min(targetSize.X / currentSize.X, targetSize.Y / currentSize.Y, targetSize.Z / currentSize.Z)
        visual:ScaleTo(math.clamp(scale, 0.05, 8))
    end

    local pivot = visual:GetPivot()
    local boundsCFrame = visual:GetBoundingBox()
    local pivotToBounds = pivot:ToObjectSpace(boundsCFrame)
    -- The visual root is on the ground plane, so centre the asset at half its
    -- target height instead of offsetting it upward from the driver's seat.
    local targetBounds = visualRoot.CFrame * CFrame.new(0, targetSize.Y * 0.5, 0)
    visual:PivotTo(targetBounds * pivotToBounds:Inverse())
    visual.Parent = model:FindFirstChild("Body") or model

    local partCount = 0
    for _, item in ipairs(visual:GetDescendants()) do
        if item:IsA("BasePart") then
            item.Anchored = false
            item.CanCollide = false
            item.CanTouch = false
            item.CanQuery = false
            item.Massless = true
            partCount += 1
        end
    end
    if partCount == 0 then
        visual:Destroy()
        warn("[MadWheel] Creator Store asset has no BaseParts: " .. config.DisplayName)
        return false
    end
    return true
end


local function makeVisualPart(model, root, name, size, offset, color, material, shape, rotation)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Color = color
    part.Material = material or Enum.Material.SmoothPlastic
    part.Shape = shape or Enum.PartType.Block
    part.Anchored = false
    part.CanCollide = false
    part.CanTouch = true
    part.Massless = true
    part.CFrame = root.CFrame * CFrame.new(offset) * (rotation or CFrame.identity)
    part.Parent = model:FindFirstChild("Body") or model
    local weld = Instance.new("WeldConstraint")
    weld.Name = "MW_VisualWeld"
    weld.Part0 = root
    weld.Part1 = part
    weld.Parent = part
    return part
end

local function makeBeam(model, root, name, startOffset, endOffset, diameter, color, material)
    local delta = endOffset - startOffset
    if delta.Magnitude < 0.01 then return nil end
    local axis = delta.Unit
    local reference = math.abs(axis.Y) < 0.95 and Vector3.yAxis or Vector3.zAxis
    local up = (reference - axis * reference:Dot(axis)).Unit
    local back = axis:Cross(up)
    local part = Instance.new("Part")
    part.Name = name
    part.Shape = Enum.PartType.Cylinder
    part.Size = Vector3.new(delta.Magnitude, diameter, diameter)
    part.Color = color
    part.Material = material or Enum.Material.Metal
    part.Anchored = false
    part.CanCollide = false
    part.CanTouch = true
    part.CanQuery = false
    part.Massless = true
    part.CFrame = root.CFrame * CFrame.fromMatrix((startOffset + endOffset) * 0.5, axis, up, back)
    part.Parent = model:FindFirstChild("Body") or model
    local weld = Instance.new("WeldConstraint")
    weld.Name = "MW_VisualWeld"
    weld.Part0 = root
    weld.Part1 = part
    weld.Parent = part
    return part
end

local function addWheelDetail(model, root, name, x, y, z, diameter, width, accent)
    local offset = Vector3.new(x, y, z)
    makeVisualPart(model, root, name .. "Tire", Vector3.new(width, diameter, diameter), offset,
        Color3.fromRGB(22, 23, 26), Enum.Material.Rubber, Enum.PartType.Cylinder)
    makeVisualPart(model, root, name .. "Rim", Vector3.new(width * 1.04, diameter * 0.68, diameter * 0.68), offset,
        accent or Color3.fromRGB(145, 153, 162), Enum.Material.Metal, Enum.PartType.Cylinder)
    makeVisualPart(model, root, name .. "Hub", Vector3.new(width * 1.12, diameter * 0.25, diameter * 0.25), offset,
        Color3.fromRGB(65, 72, 82), Enum.Material.Metal, Enum.PartType.Cylinder)
end

local function attachBowlSurfaceAlignment(model, driveSeat, config)
    local attachment = Instance.new("Attachment")
    attachment.Name = "BowlSurfaceAttachment"
    attachment.Parent = driveSeat

    local align = Instance.new("AlignOrientation")
    align.Name = "BowlSurfaceAlign"
    align.Mode = Enum.OrientationAlignmentMode.OneAttachment
    align.Attachment0 = attachment
    align.RigidityEnabled = false
    align.Responsiveness = 6
    align.MaxTorque = math.max(config.Mass * 1200, 30000)
    align.MaxAngularVelocity = math.rad(90)
    align.ReactionTorqueEnabled = false
    align.Enabled = false
    align.Parent = driveSeat

    -- Supplemental vertical spring: Raycer's wheel springs handle normal tire
    -- loads, while this prevents the chassis lagging below a rising bowl ramp.
    local support = Instance.new("VectorForce")
    support.Name = "BowlSurfaceSupport"
    support.Attachment0 = attachment
    support.RelativeTo = Enum.ActuatorRelativeTo.World
    support.ApplyAtCenterOfMass = true
    support.Force = Vector3.zero
    support.Enabled = false
    support.Parent = driveSeat

    local connection
    connection = RunService.Heartbeat:Connect(function()
        if not model.Parent or not driveSeat.Parent then
            if connection then connection:Disconnect() end
            return
        end

        local position = driveSeat.Position
        local normal = ArenaBowl.SurfaceNormalAt(position.X, position.Z)
        local now = os.clock()
        local skillDisabledUntil = model:GetAttribute("SurfaceAlignDisabledUntil") or 0
        local wheelieUntil = model:GetAttribute("WheelieGuardUntil") or 0
        local heightTarget = ArenaBowl.SurfaceHeight(Vector3.new(position.X, 0, position.Z).Magnitude)
            + config.SeatOffsetY
        local heightError = heightTarget - position.Y
        local verticalSpeed = driveSeat.AssemblyLinearVelocity.Y
        local upright = driveSeat.CFrame.UpVector:Dot(normal) >= 0.2
        local airborne = heightError < -1.25 or (heightError <= 0 and verticalSpeed > 14)

        -- Preserve jumps, wheelies and deliberate rollovers. The support spring
        -- resumes when the vehicle returns near the surface in an upright pose.
        if now < skillDisabledUntil or now < wheelieUntil or not upright or airborne then
            align.Enabled = false
            support.Enabled = false
            support.Force = Vector3.zero
            return
        end

        align.Enabled = true
        support.Enabled = true

        local forward = driveSeat.CFrame.LookVector
        forward = forward - normal * forward:Dot(normal)
        if forward.Magnitude > 0.01 then
            align.CFrame = CFrame.lookAt(position, position + forward.Unit, normal)
        end

        local mass = driveSeat.AssemblyMass
        local correction = math.clamp(
            heightError * 14 - verticalSpeed * 7,
            -workspace.Gravity,
            workspace.Gravity * 1.5
        )
        support.Force = Vector3.new(0, mass * correction, 0)
    end)

    model.Destroying:Connect(function()
        if connection then connection:Disconnect() end
    end)
end

local function bindVisibleWheelParts(model)
    local wheels = model:FindFirstChild("Wheels")
    local body = model:FindFirstChild("Body")
    if not wheels or not body then return end

    for _, visualPart in ipairs(body:GetDescendants()) do
        if not visualPart:IsA("BasePart") then continue end
        local isWheelDetail = visualPart.Name:match("Tire$")
            or visualPart.Name:match("Rim$")
            or visualPart.Name:match("Hub$")
            or visualPart.Name == "WheelchairSpoke"
        if not isWheelDetail then continue end

        local nearestWheel, nearestDistance
        for _, wheel in ipairs(wheels:GetChildren()) do
            if wheel:IsA("BasePart") then
                local distance = (visualPart.Position - wheel.Position).Magnitude
                if not nearestDistance or distance < nearestDistance then
                    nearestWheel, nearestDistance = wheel, distance
                end
            end
        end

        -- Visual tire/rim pieces must follow the actual Raycer suspension
        -- Motor6D, not the static chassis root, or the wheels appear frozen.
        if nearestWheel and nearestDistance <= 3.5 then
            for _, joint in ipairs(visualPart:GetChildren()) do
                if joint:IsA("WeldConstraint") then joint:Destroy() end
            end
            local weld = Instance.new("WeldConstraint")
            weld.Name = "MW_SpinningWheelVisual"
            weld.Part0 = nearestWheel
            weld.Part1 = visualPart
            weld.Parent = visualPart
        end
    end
end

local function addVehicleBody(model, visualRoot, config, isPreview)
    local name = config.DisplayName
    -- Use the same deterministic procedural vehicle shell in lobby and live
    -- gameplay. Creator Store assets may require private inventory permissions,
    -- which otherwise make vehicle appearance vary between test and production.
    -- Final art can replace these shells without changing the Raycer chassis.
    local steel = Color3.fromRGB(75, 83, 91)
    local darkSteel = Color3.fromRGB(38, 43, 50)
    local rubber = Color3.fromRGB(24, 25, 29)

    if name == "Dumpster" then
        -- Open-top commercial steel dumpster with folded lips, reinforced corners and caster assemblies.
        makeVisualPart(model, visualRoot, "DumpsterBase", Vector3.new(5.6, 0.32, 5.1), Vector3.new(0, 0.55, 0),
            config.BodyColor, Enum.Material.Metal)
        makeVisualPart(model, visualRoot, "DumpsterFrontWall", Vector3.new(5.55, 2.65, 0.22), Vector3.new(0, 1.95, -2.48),
            config.BodyColor, Enum.Material.DiamondPlate)
        makeVisualPart(model, visualRoot, "DumpsterBackWall", Vector3.new(5.55, 2.65, 0.22), Vector3.new(0, 1.95, 2.48),
            config.BodyColor, Enum.Material.DiamondPlate)
        makeVisualPart(model, visualRoot, "DumpsterLeftWall", Vector3.new(0.22, 2.65, 4.75), Vector3.new(-2.68, 1.95, 0),
            config.BodyColor, Enum.Material.DiamondPlate)
        makeVisualPart(model, visualRoot, "DumpsterRightWall", Vector3.new(0.22, 2.65, 4.75), Vector3.new(2.68, 1.95, 0),
            config.BodyColor, Enum.Material.DiamondPlate)
        for _, x in ipairs({-2.62, 2.62}) do
            for _, z in ipairs({-2.38, 2.38}) do
                makeVisualPart(model, visualRoot, "DumpsterCornerPost", Vector3.new(0.28, 2.9, 0.28),
                    Vector3.new(x, 1.95, z), darkSteel, Enum.Material.Metal, Enum.PartType.Cylinder)
            end
        end
        for _, y in ipairs({0.72, 3.28}) do
            makeVisualPart(model, visualRoot, "DumpsterFoldedLip", Vector3.new(5.95, 0.2, 0.2),
                Vector3.new(0, y, -2.53), steel, Enum.Material.Metal, Enum.PartType.Cylinder)
            makeVisualPart(model, visualRoot, "DumpsterFoldedLip", Vector3.new(5.95, 0.2, 0.2),
                Vector3.new(0, y, 2.53), steel, Enum.Material.Metal, Enum.PartType.Cylinder)
        end
        for _, x in ipairs({-2.85, 2.85}) do
            for _, z in ipairs({-2.15, 2.15}) do
                addWheelDetail(model, visualRoot, "DumpsterCaster", x, 0.35, z, 0.9, 0.3, steel)
            end
        end
        makeVisualPart(model, visualRoot, "DumpsterLidLeft", Vector3.new(2.8, 0.14, 5.0),
            Vector3.new(-1.42, 3.4, 0), darkSteel, Enum.Material.Metal)
        makeVisualPart(model, visualRoot, "DumpsterLidRight", Vector3.new(2.8, 0.14, 5.0),
            Vector3.new(1.42, 3.4, 0), darkSteel, Enum.Material.Metal)

    elseif name == "Sitting Closet" then
        -- Portable toilet silhouette: moulded rounded cabin, domed roof and recognizable door hardware.
        makeVisualPart(model, visualRoot, "PortaPottyCabin", Vector3.new(4.7, 4.2, 4.5),
            Vector3.new(0, 1.35, 0), Color3.fromRGB(35, 115, 175), Enum.Material.SmoothPlastic)
        for _, x in ipairs({-2.25, 2.25}) do
            for _, z in ipairs({-2.15, 2.15}) do
                makeVisualPart(model, visualRoot, "PortaPottyRoundedCorner", Vector3.new(0.38, 4.35, 0.38),
                    Vector3.new(x, 1.35, z), Color3.fromRGB(28, 99, 154), Enum.Material.SmoothPlastic,
                    Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
            end
        end
        makeVisualPart(model, visualRoot, "PortaPottyRoofDome", Vector3.new(5.05, 1.05, 4.85),
            Vector3.new(0, 3.35, 0), Color3.fromRGB(22, 82, 132), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
        makeVisualPart(model, visualRoot, "PortaPottyDoor", Vector3.new(0.14, 3.45, 2.2),
            Vector3.new(0, 1.25, -2.27), Color3.fromRGB(22, 91, 150), Enum.Material.SmoothPlastic)
        makeBeam(model, visualRoot, "PortaPottyDoorFrame", Vector3.new(-1.18, 3.0, -2.32), Vector3.new(1.18, 3.0, -2.32), 0.12, steel)
        makeVisualPart(model, visualRoot, "PortaPottyVent", Vector3.new(1.4, 0.45, 0.16),
            Vector3.new(0, 2.35, -2.36), darkSteel, Enum.Material.Metal)
        makeVisualPart(model, visualRoot, "PortaPottyHandle", Vector3.new(0.16, 0.75, 0.16),
            Vector3.new(1.65, 1.25, -2.34), steel, Enum.Material.Metal, Enum.PartType.Cylinder)
        makeVisualPart(model, visualRoot, "PortaPottyDoorLatch", Vector3.new(0.22, 0.22, 0.22),
            Vector3.new(1.5, 1.45, -2.42), Color3.fromRGB(205, 178, 90), Enum.Material.Metal, Enum.PartType.Ball)
        makeVisualPart(model, visualRoot, "ToiletBowl", Vector3.new(1.8, 0.9, 1.8),
            Vector3.new(0, 0.45, 0.35), Color3.fromRGB(235, 238, 240), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
        makeVisualPart(model, visualRoot, "ToiletSeat", Vector3.new(2.0, 0.18, 2.0),
            Vector3.new(0, 0.95, 0.35), Color3.fromRGB(248, 248, 246), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
        makeVisualPart(model, visualRoot, "ToiletTank", Vector3.new(1.8, 1.35, 0.6),
            Vector3.new(0, 1.0, 1.45), Color3.fromRGB(235, 238, 240), Enum.Material.SmoothPlastic)

    elseif name == "Shopping Cart" then
        -- Tubular steel basket with a deep wire grid, angled nose and four swivelling casters.
        local silver = Color3.fromRGB(178, 190, 198)
        for _, x in ipairs({-2.0, 2.0}) do
            makeBeam(model, visualRoot, "CartUpperSideRail", Vector3.new(x, 3.05, -2.2), Vector3.new(x, 2.1, 2.05), 0.16, silver)
            makeBeam(model, visualRoot, "CartLowerSideRail", Vector3.new(x, 1.0, -1.75), Vector3.new(x, 1.25, 2.05), 0.13, silver)
            makeBeam(model, visualRoot, "CartHandleUpright", Vector3.new(x, 1.2, 2.0), Vector3.new(x, 3.8, 2.65), 0.14, darkSteel)
        end
        for _, y in ipairs({1.2, 1.65, 2.1, 2.55, 3.0}) do
            makeBeam(model, visualRoot, "CartWireFront", Vector3.new(-2, y, -2.15), Vector3.new(2, y, -2.15), 0.1, silver)
            makeBeam(model, visualRoot, "CartWireBack", Vector3.new(-2, y, 2.05), Vector3.new(2, y, 2.05), 0.1, silver)
        end
        for _, z in ipairs({-1.7, -0.8, 0.1, 1.0, 1.9}) do
            makeBeam(model, visualRoot, "CartBasketFloor", Vector3.new(-1.95, 1.0, z), Vector3.new(1.95, 1.0, z), 0.1, silver)
        end
        for _, x in ipairs({-1.8, 1.8}) do
            makeBeam(model, visualRoot, "CartHandleGrip", Vector3.new(x, 3.8, 2.65), Vector3.new(-x, 3.8, 2.65), 0.18, darkSteel)
        end
        for _, x in ipairs({-1.9, 1.9}) do
            for _, z in ipairs({-2.0, 2.0}) do
                makeBeam(model, visualRoot, "CartCasterFork", Vector3.new(x, 0.7, z), Vector3.new(x, 1.0, z), 0.16, steel)
                addWheelDetail(model, visualRoot, "CartCaster", x, 0.45, z, 0.62, 0.24, steel)
            end
        end

    elseif name == "Lawnmower" then
        -- Walk-behind push mower: low cutting deck, compact engine, rear grass catcher, four small wheels and a long U-shaped push handle. No riding seat, steering wheel or tractor chassis.
        makeVisualPart(model, visualRoot, "MowerDeck", Vector3.new(0.85, 5.7, 4.6),
            Vector3.new(0, 0.9, -0.15), config.BodyColor, Enum.Material.Metal,
            Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
        makeVisualPart(model, visualRoot, "MowerEngine", Vector3.new(2.5, 1.55, 2.25),
            Vector3.new(0, 1.8, -0.15), Color3.fromRGB(38, 54, 39), Enum.Material.Metal, Enum.PartType.Ball)
        makeVisualPart(model, visualRoot, "MowerEngineCover", Vector3.new(1.9, 0.5, 1.8),
            Vector3.new(0, 2.55, -0.15), Color3.fromRGB(27, 37, 29), Enum.Material.Metal, Enum.PartType.Ball)
        makeVisualPart(model, visualRoot, "MowerExhaust", Vector3.new(0.7, 0.35, 0.35),
            Vector3.new(1.25, 1.95, -0.55), steel, Enum.Material.Metal, Enum.PartType.Cylinder)
        makeVisualPart(model, visualRoot, "GrassCatcher", Vector3.new(2.9, 1.5, 1.4),
            Vector3.new(0, 1.35, 1.8), Color3.fromRGB(35, 65, 38), Enum.Material.Fabric, Enum.PartType.Ball)
        for _, x in ipairs({-1.45, 1.45}) do
            makeBeam(model, visualRoot, "MowerHandleLeg", Vector3.new(x, 1.3, 1.7), Vector3.new(x, 3.45, 2.7), 0.17, darkSteel)
        end
        makeBeam(model, visualRoot, "MowerHandleGrip", Vector3.new(-1.5, 3.45, 2.7), Vector3.new(1.5, 3.45, 2.7), 0.24, rubber, Enum.Material.Rubber)
        for _, x in ipairs({-2.15, 2.15}) do
            for _, z in ipairs({-1.55, 1.55}) do
                addWheelDetail(model, visualRoot, "MowerWheel", x, 0.65, z, 1.35, 0.42, steel)
            end
        end

    elseif name == "Gaming Chair" then
        -- Upholstered cushions, side bolsters, adjustable gas lift and five-star caster base.
        makeVisualPart(model, visualRoot, "ChairSeatCushion", Vector3.new(3.8, 0.85, 3.4),
            Vector3.new(0, 1.55, 0), config.BodyColor, Enum.Material.Fabric, Enum.PartType.Ball)
        makeVisualPart(model, visualRoot, "ChairBackCushion", Vector3.new(3.5, 4.2, 0.9),
            Vector3.new(0, 3.7, 1.45), config.BodyColor, Enum.Material.Fabric, Enum.PartType.Ball)
        makeVisualPart(model, visualRoot, "ChairLumbar", Vector3.new(2.2, 1.0, 0.55),
            Vector3.new(0, 2.8, 0.95), Color3.fromRGB(35, 30, 45), Enum.Material.Fabric, Enum.PartType.Ball)
        makeVisualPart(model, visualRoot, "ChairHeadrest", Vector3.new(2.35, 0.95, 0.7),
            Vector3.new(0, 5.6, 1.45), Color3.fromRGB(35, 30, 45), Enum.Material.Fabric, Enum.PartType.Ball)
        for _, x in ipairs({-1.9, 1.9}) do
            makeVisualPart(model, visualRoot, "ChairSideBolster", Vector3.new(0.55, 2.8, 0.75),
                Vector3.new(x, 3.7, 1.35), Color3.fromRGB(35, 30, 45), Enum.Material.Fabric, Enum.PartType.Ball)
            makeBeam(model, visualRoot, "ChairArmSupport", Vector3.new(x, 1.8, -0.4), Vector3.new(x, 2.35, 0.7), 0.2, darkSteel)
            makeVisualPart(model, visualRoot, "ChairArmPad", Vector3.new(0.6, 0.28, 1.8),
                Vector3.new(x, 2.4, 0.15), darkSteel, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
            makeBeam(model, visualRoot, "ChairBaseLeg", Vector3.new(0, 0.45, 0), Vector3.new(x * 1.05, 0.2, 0.75), 0.2, steel)
            makeBeam(model, visualRoot, "ChairBaseLeg", Vector3.new(0, 0.45, 0), Vector3.new(x * 1.05, 0.2, -0.75), 0.2, steel)
        end
        makeVisualPart(model, visualRoot, "ChairGasLift", Vector3.new(0.38, 1.25, 0.38),
            Vector3.new(0, 0.55, 0), steel, Enum.Material.Metal, Enum.PartType.Cylinder)
        for angle = 0, 4 do
            local a = angle * math.pi * 2 / 5
            local x, z = math.cos(a) * 1.5, math.sin(a) * 1.5
            addWheelDetail(model, visualRoot, "ChairCaster", x, 0.15, z, 0.55, 0.2, steel)
        end

    elseif name == "Wheelchair" then
        -- Pipe-frame wheelchair with large rear wheels, hand rims, spokes, front casters and footrests.
        local frame = Color3.fromRGB(78, 88, 101)
        makeVisualPart(model, visualRoot, "WheelchairSeat", Vector3.new(3.3, 0.55, 3.0),
            Vector3.new(0, 1.55, 0), config.BodyColor, Enum.Material.Fabric, Enum.PartType.Ball)
        makeVisualPart(model, visualRoot, "WheelchairBackCushion", Vector3.new(3.25, 2.5, 0.65),
            Vector3.new(0, 2.85, 1.45), config.BodyColor, Enum.Material.Fabric, Enum.PartType.Ball)
        for _, x in ipairs({-1.55, 1.55}) do
            makeBeam(model, visualRoot, "WheelchairBackPost", Vector3.new(x, 0.65, 1.35), Vector3.new(x, 3.8, 1.55), 0.18, frame)
            makeBeam(model, visualRoot, "WheelchairSeatRail", Vector3.new(x, 1.3, -1.4), Vector3.new(x, 1.55, 1.35), 0.16, frame)
            makeBeam(model, visualRoot, "WheelchairFootRestStem", Vector3.new(x, 1.0, -1.1), Vector3.new(x, 0.25, -2.15), 0.14, frame)
            makeVisualPart(model, visualRoot, "WheelchairFootPlate", Vector3.new(0.9, 0.16, 1.0),
                Vector3.new(x, 0.2, -2.05), steel, Enum.Material.Metal, Enum.PartType.Ball)
            addWheelDetail(model, visualRoot, "WheelchairRearWheel", x * 1.35, 1.55, 0.55, 3.25, 0.32, frame)
            addWheelDetail(model, visualRoot, "WheelchairHandRim", x * 1.35, 1.55, 0.55, 2.55, 0.1, steel)
            makeVisualPart(model, visualRoot, "WheelchairArmPad", Vector3.new(0.55, 0.28, 2.1),
                Vector3.new(x, 2.3, 0.25), darkSteel, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
            for spoke = 0, 5 do
                local a = spoke * math.pi / 3
                makeBeam(model, visualRoot, "WheelchairSpoke",
                    Vector3.new(x * 1.35, 1.55 + math.sin(a) * 0.22, 0.55 + math.cos(a) * 0.22),
                    Vector3.new(x * 1.35, 1.55 + math.sin(a) * 1.25, 0.55 + math.cos(a) * 1.25),
                    0.07, steel)
            end
        end
        for _, x in ipairs({-1.65, 1.65}) do
            makeBeam(model, visualRoot, "WheelchairCasterFork", Vector3.new(x, 0.9, -1.6), Vector3.new(x, 0.45, -1.9), 0.12, frame)
            addWheelDetail(model, visualRoot, "WheelchairCaster", x, 0.38, -1.95, 0.72, 0.24, steel)
        end
    end
end

function VehicleFactory.create(player, spawnCFrame, config, isPreview)
    local model = Instance.new("Model")
    model.Name = (isPreview and "MadWheelShowcase_" or "MadWheelVehicle_") .. player.UserId
    model:SetAttribute("VehicleName", config.DisplayName)
    model:SetAttribute("VehicleMass", config.Mass)
    model:SetAttribute("VehicleTopSpeed", config.TopSpeed)
    model:SetAttribute("VehicleAcceleration", config.Acceleration)
    model:SetAttribute("VehicleBraking", config.Braking)
    model:SetAttribute("VehicleSteering", config.Steering)
    model:SetAttribute("VehicleGrip", config.Grip)
    model:SetAttribute("VehicleStability", config.Stability)
    model:SetAttribute("VehicleImpactResistance", config.ImpactResistance)
    player:SetAttribute("VehicleMass", config.Mass)
    player:SetAttribute("VehicleTopSpeed", config.TopSpeed)
    player:SetAttribute("VehicleAcceleration", config.Acceleration)
    player:SetAttribute("VehicleBraking", config.Braking)
    player:SetAttribute("VehicleSteering", config.Steering)
    player:SetAttribute("VehicleGrip", config.Grip)
    player:SetAttribute("VehicleStability", config.Stability)
    player:SetAttribute("VehicleImpactResistance", config.ImpactResistance)
    if not isPreview then
        model:SetAttribute("DriverUserId", player.UserId)
        model:SetAttribute("Durability", config.Durability)
        model:SetAttribute("MaxDurability", config.Durability)
        model:SetAttribute("CanJump", config.CanJump)
        player:SetAttribute("VehicleDurability", config.Durability)
        player:SetAttribute("VehicleDurabilityMax", config.Durability)
        player:SetAttribute("VehicleDestroyed", false)
    end

    -- Raycer is the single vehicle physics system for every MadWheel vehicle.
    -- Its required model contract is DriveSeat + Wheels/FL,FR,RL,RR + optional Body.
    local driveSeat = Instance.new("VehicleSeat")
    driveSeat.Name = "DriveSeat"
    driveSeat.Size = Vector3.new(2, 0.5, 2)
    driveSeat.CFrame = spawnCFrame
    driveSeat.Transparency = 1
    driveSeat.Anchored = false
    driveSeat.CanCollide = false
    driveSeat.CanTouch = true
    driveSeat.CanQuery = false
    driveSeat.Massless = false
    driveSeat.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0.2, 1, 1)
    driveSeat.MaxSpeed = 0
    driveSeat.Torque = 0
    driveSeat.TurnSpeed = 0
    driveSeat.Parent = model
    model.PrimaryPart = driveSeat

    local body = Instance.new("Folder")
    body.Name = "Body"
    body.Parent = model

    local footprint = Instance.new("Part")
    footprint.Name = "BodyFootprint"
    footprint.Size = config.ChassisSize
    footprint.CFrame = driveSeat.CFrame
    footprint.Transparency = 1
    footprint.Anchored = false
    footprint.CanCollide = false
    footprint.CanTouch = false
    footprint.CanQuery = false
    footprint.Massless = true
    footprint.Parent = body

    local wheels = Instance.new("Folder")
    wheels.Name = "Wheels"
    wheels.Parent = model
    local wheelRadius = config.WheelRadius or 0.85
    local wheelWidth = config.WheelWidth or 0.42
    local halfX = math.max(config.ChassisSize.X * 0.5 - wheelWidth * 0.5, 1.1)
    local halfZ = math.max(config.ChassisSize.Z * 0.5 - wheelRadius * 0.45, 1.1)
    local wheelGroundParams = RaycastParams.new()
    wheelGroundParams.FilterType = Enum.RaycastFilterType.Include
    local generatedArena = workspace:FindFirstChild("GeneratedArena")
    local bowlSurface = generatedArena and generatedArena:FindFirstChild("BowlSurface")
    wheelGroundParams.FilterDescendantsInstances = bowlSurface and {bowlSurface} or {}
    wheelGroundParams.RespectCanCollide = true

    for _, corner in ipairs({
        {name = "FL", x = -halfX, z = -halfZ},
        {name = "FR", x = halfX, z = -halfZ},
        {name = "RL", x = -halfX, z = halfZ},
        {name = "RR", x = halfX, z = halfZ},
    }) do
        local wheel = Instance.new("Part")
        wheel.Name = corner.name
        wheel.Shape = Enum.PartType.Cylinder
        wheel.Size = Vector3.new(wheelWidth, wheelRadius * 2, wheelRadius * 2)
        wheel.Material = Enum.Material.Rubber
        wheel.Color = Color3.fromRGB(24, 25, 29)
        wheel.Anchored = false
        -- Raycer wheel parts are suspension/physics proxies. The visible tire,
        -- rim and hub set is welded to each proxy below; hiding the proxy avoids
        -- the doubled front-wheel appearance while retaining contact geometry.
        wheel.Transparency = 1
        wheel.CanCollide = false
        wheel.CanTouch = false
        wheel.CanQuery = false
        wheel.Massless = true
        local wheelLocalPosition = Vector3.new(corner.x, wheelRadius - config.SeatOffsetY, corner.z)
        if bowlSurface and not isPreview then
            local wheelXZ = driveSeat.CFrame:PointToWorldSpace(Vector3.new(corner.x, 0, corner.z))
            local wheelNormal = ArenaBowl.SurfaceNormalAt(wheelXZ.X, wheelXZ.Z)
            local ground = workspace:Raycast(
                Vector3.new(wheelXZ.X, wheelXZ.Y, wheelXZ.Z) + wheelNormal * 120,
                -wheelNormal * 240,
                wheelGroundParams
            )
            if ground then
                -- Wheel centres must be offset along the ramp normal, not world Y.
                -- On the steep upper bowl, a vertical radius offset collapses to
                -- almost zero support distance and starts Raycer's suspension buried.
                wheelLocalPosition = driveSeat.CFrame:PointToObjectSpace(
                    ground.Position + ground.Normal * wheelRadius
                )
            else
                warn("[MadWheel] No bowl ground under wheel " .. corner.name .. " for " .. config.DisplayName)
            end
        end
        wheel.CFrame = driveSeat.CFrame * CFrame.new(wheelLocalPosition)
        wheel.Parent = wheels
    end

    local configObject = Instance.new("ObjectValue")
    configObject.Name = "Config"
    local configFolder = ReplicatedStorage:WaitForChild("MadWheelShared"):WaitForChild("RaycerConfigs")
    local configModuleName = config.DisplayName == "Trash Can" and "Dumpster" or config.DisplayName:gsub("%s+", "")
    configObject.Value = configFolder:FindFirstChild(configModuleName)
    assert(configObject.Value and configObject.Value:IsA("ModuleScript"),
        "Missing Raycer tune for " .. config.DisplayName)
    configObject.Parent = model

    local visualRoot = Instance.new("Part")
    visualRoot.Name = "VisualRoot"
    visualRoot.Size = Vector3.new(0.2, 0.2, 0.2)
    visualRoot.CFrame = driveSeat.CFrame * CFrame.new(0, -config.SeatOffsetY, 0)
    visualRoot.Transparency = 1
    visualRoot.Anchored = false
    visualRoot.CanCollide = false
    visualRoot.CanTouch = false
    visualRoot.CanQuery = false
    visualRoot.Massless = true
    visualRoot.Parent = body

    addVehicleBody(model, visualRoot, config, isPreview)

    if isPreview then
        model.Parent = workspace
        for _, item in ipairs(model:GetDescendants()) do
            if item:IsA("BasePart") then
                item.Anchored = true
                item.CanCollide = false
                item.CanTouch = false
                item.CanQuery = false
            end
        end
    else
        Raycer.new(model):Init()
        bindVisibleWheelParts(model)
        local hull = body:FindFirstChild("#Hull")
        if hull and hull:IsA("BasePart") then
            local volume = math.max(hull.Size.X * hull.Size.Y * hull.Size.Z, 0.01)
            local targetHullDensity = math.clamp((config.Mass - driveSeat:GetMass()) / volume, 0.01, 100)
            hull.CustomPhysicalProperties = PhysicalProperties.new(targetHullDensity, 0, 0.2, 100, 1)
        end
        model.Parent = workspace
        attachBowlSurfaceAlignment(model, driveSeat, config)
    end
    return model, driveSeat
end

function VehicleFactory.ApplyDamageVisual(vehicleModel, damageFraction)
    if not vehicleModel or not vehicleModel.Parent then return end
    local fraction = math.clamp(tonumber(damageFraction) or 0, 0, 1)
    local stage = math.clamp(math.floor(fraction * 4), 0, 4)
    local previousStage = vehicleModel:GetAttribute("MW_DamageVisualStage") or 0
    if stage <= previousStage then return end
    vehicleModel:SetAttribute("MW_DamageVisualStage", stage)

    -- Progressive dents are lightweight mesh-part deformations, not extra physics bodies.
    for _, part in ipairs(vehicleModel:GetDescendants()) do
        if not part:IsA("BasePart") or part:GetAttribute("MW_Dentable") == false then
            continue
        end
        local name = string.lower(part.Name)
        local structural = string.find(name, "wall") or string.find(name, "door")
            or string.find(name, "deck") or string.find(name, "lid")
            or string.find(name, "body") or string.find(name, "cabin")
            or string.find(name, "base") or string.find(name, "cushion")
        if not structural or string.find(name, "wheel") or string.find(name, "caster") then
            continue
        end
        local original = part:GetAttribute("MW_OriginalSize")
        if typeof(original) ~= "Vector3" then
            original = part.Size
            part:SetAttribute("MW_OriginalSize", original)
        end
        local dent = 1 - stage * 0.035
        part.Size = Vector3.new(original.X * dent, original.Y * (1 - stage * 0.065), original.Z * dent)
        if part.Material == Enum.Material.Metal or part.Material == Enum.Material.DiamondPlate then
            part.Color = part.Color:Lerp(Color3.fromRGB(55, 58, 62), stage * 0.045)
        end
    end
end

function VehicleFactory.destroy(vehicleModel)
    if vehicleModel and vehicleModel.Parent then vehicleModel:Destroy() end
end

return VehicleFactory
