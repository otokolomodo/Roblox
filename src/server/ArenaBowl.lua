-- Faceted concave bowl arena. Wedge surfaces form a continuous radial descent to a flat centre.
local ArenaBowl = {}

-- Dense tessellation keeps the radial slope visually continuous on mobile.
-- Each ring is a shallow ramp segment, not a horizontal terrace.
local SEGMENTS = 96
local RINGS = 16
local INNER_RADIUS = 18
local OUTER_RADIUS = 100
local RIM_HEIGHT = 24
local SURFACE_THICKNESS = 2

local function surfaceHeight(radius)
    local t = math.clamp((radius - INNER_RADIUS) / (OUTER_RADIUS - INNER_RADIUS), 0, 1)
    return RIM_HEIGHT * t * t
end

function ArenaBowl.Create(parent)
    local folder = Instance.new("Folder")
    folder.Name = "BowlSurface"
    folder.Parent = parent

    local centre = Instance.new("Part")
    centre.Name = "BowlCentre"
    centre.Shape = Enum.PartType.Cylinder
    centre.Size = Vector3.new(SURFACE_THICKNESS, INNER_RADIUS * 2, INNER_RADIUS * 2)
    centre.CFrame = CFrame.new(0, -SURFACE_THICKNESS / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
    centre.Anchored = true
    centre.CanCollide = true
    centre.CanTouch = false
    centre.CanQuery = true
    centre.CollisionGroup = "Default"
    centre.Material = Enum.Material.Concrete
    centre.Color = Color3.fromRGB(82, 88, 100)
    centre.TopSurface = Enum.SurfaceType.Smooth
    centre.BottomSurface = Enum.SurfaceType.Smooth
    centre.Parent = folder

    for ring = 1, RINGS do
        local r0 = INNER_RADIUS + (OUTER_RADIUS - INNER_RADIUS) * (ring - 1) / RINGS
        local r1 = INNER_RADIUS + (OUTER_RADIUS - INNER_RADIUS) * ring / RINGS
        local y0 = surfaceHeight(r0)
        local y1 = surfaceHeight(r1)
        local radialDepth = r1 - r0
        local rise = math.max(y1 - y0, 0.05)
        local middleRadius = (r0 + r1) * 0.5
        local arcWidth = 2 * r1 * math.tan(math.pi / SEGMENTS) * 1.08

        for segment = 1, SEGMENTS do
            local angle = (segment - 0.5) * (2 * math.pi / SEGMENTS)
            local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
            local midpoint = radial * middleRadius
            local wedge = Instance.new("WedgePart")
            wedge.Name = string.format("BowlRamp_%02d_%02d", ring, segment)
            wedge.Size = Vector3.new(arcWidth, rise + SURFACE_THICKNESS, radialDepth + 0.12)
            wedge.Anchored = true
            wedge.CanCollide = true
            wedge.CanTouch = false
            wedge.CanQuery = true
            wedge.CollisionGroup = "Default"
            wedge.Material = Enum.Material.Concrete
            wedge.Color = Color3.fromRGB(78 + ring, 84 + ring, 96 + ring)
            wedge.TopSurface = Enum.SurfaceType.Smooth
            wedge.BottomSurface = Enum.SurfaceType.Smooth
            -- Keep the wedge's local +Z edge at the outer, higher radius.
            -- The extra 180-degree roll inverted its vertical face and caused
            -- raycasts to hit the wrong side of the ramp.
            local position = Vector3.new(midpoint.X, (y0 + y1) * 0.5 - SURFACE_THICKNESS * 0.5, midpoint.Z)
            wedge.CFrame = CFrame.lookAt(position, position - radial)
            wedge.Parent = folder
        end
    end

    -- A segmented perimeter guard, not a solid cylinder: the bowl stays open.
    local rimWidth = 2 * OUTER_RADIUS * math.tan(math.pi / SEGMENTS) * 1.04
    for segment = 1, SEGMENTS do
        local angle = (segment - 0.5) * (2 * math.pi / SEGMENTS)
        local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
        local position = radial * (OUTER_RADIUS - 0.2) + Vector3.new(0, RIM_HEIGHT + 2.5, 0)
        local rim = Instance.new("Part")
        rim.Name = string.format("BowlRim_%02d", segment)
        rim.Size = Vector3.new(rimWidth, 5, 2)
        rim.CFrame = CFrame.lookAt(position, position - radial)
        rim.Anchored = true
        rim.Material = Enum.Material.Metal
        rim.Color = Color3.fromRGB(35, 39, 48)
        rim.Parent = folder
    end

    return folder
end

function ArenaBowl.SurfaceHeight(radius)
    return surfaceHeight(radius)
end

function ArenaBowl.SurfaceNormalAt(x, z)
    local radius = math.sqrt(x * x + z * z)
    if radius < 0.001 then return Vector3.yAxis end
    local t = math.clamp((radius - INNER_RADIUS) / (OUTER_RADIUS - INNER_RADIUS), 0, 1)
    local slope = (2 * RIM_HEIGHT * t) / (OUTER_RADIUS - INNER_RADIUS)
    local radial = Vector3.new(x / radius, 0, z / radius)
    return Vector3.new(-radial.X * slope, 1, -radial.Z * slope).Unit
end

return ArenaBowl
