-- Unsandboxed server-side Roblox Engine regression runner.
-- Tests execute sequentially to keep physics load isolated and predictable.
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules")
local gaitResult = ReplicatedStorage:WaitForChild("MadWheelGaitResult")
local weaponResult = ReplicatedStorage:WaitForChild("MadWheelWeaponResult")

local function ensureTestArena()
    local arena = Workspace:FindFirstChild("GeneratedArena")
    if not arena then
        arena = Instance.new("Folder")
        arena.Name = "GeneratedArena"
        arena.Parent = Workspace
    end
    if not arena:FindFirstChild("ArenaCollisionFloor") then
        local floor = Instance.new("Part")
        floor.Name = "ArenaCollisionFloor"
        floor.Size = Vector3.new(200, 4, 200)
        floor.Position = Vector3.new(0, -2, 0)
        floor.Anchored = true
        floor.CanCollide = true
        floor.Parent = arena
    end
    if not arena:FindFirstChild("BowlSurface") then
        local server = ServerScriptService:WaitForChild("MadWheelServer")
        local ArenaBowl = require(server:WaitForChild("ArenaBowl"))
        ArenaBowl.Create(arena)
    end
    -- The bowl is the only physical ground. Keep the legacy named floor as a
    -- non-colliding marker so engine tests cannot accidentally run on a flat deck.
    local legacyFloor = arena:FindFirstChild("ArenaCollisionFloor")
    if legacyFloor and legacyFloor:IsA("BasePart") then
        legacyFloor.CanCollide = false
        legacyFloor.CanQuery = false
    end
end

local tests = {
    {name = "weapon", moduleName = "weapon_mass_test", output = weaponResult},
    {name = "gait", moduleName = "gait_pelvis_test", output = gaitResult},
}

task.spawn(function()
    task.wait(3)
    ensureTestArena()
    for _, entry in ipairs(tests) do
        entry.output.Value = "RUNNING"
        print("[MADWHEEL ENGINE TEST START] " .. entry.name)
        local module = modules:WaitForChild(entry.moduleName)
        local loadOk, runTest = pcall(require, module)
        if not loadOk then
            entry.output.Value = "FAIL|module load: " .. tostring(runTest)
            warn("[MADWHEEL ENGINE TEST FAIL] " .. entry.name .. " module load: " .. tostring(runTest))
            continue
        end
        local testOk, result = pcall(runTest)
        if testOk and type(result) == "table" and result.passed == true then
            local detail = tostring(result.moveDistance or result.swordMass or "ok")
            entry.output.Value = "PASS|" .. detail
            print("[MADWHEEL ENGINE TEST PASS] " .. entry.name .. " " .. detail)
        else
            entry.output.Value = "FAIL|" .. tostring(result)
            warn("[MADWHEEL ENGINE TEST FAIL] " .. entry.name .. ": " .. tostring(result))
        end
    end
    print("[MADWHEEL ENGINE TEST SUITE FINISHED]")
end)

print("[PHYSICS TEST] Unsandboxed server regression suite scheduled.")
