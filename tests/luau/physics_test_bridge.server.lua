-- Unsandboxed server-side test runner. Open Cloud task scripts only read
-- dedicated StringValue results; no cross-sandbox calls or requires are used.
local ServerScriptService = game:GetService("ServerScriptService")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules")
local gaitResult = ServerScriptService:WaitForChild("MadWheelGaitResult")
local weaponResult = ServerScriptService:WaitForChild("MadWheelWeaponResult")
local tests = {
    {name = "gait", run = require(modules:WaitForChild("gait_pelvis_test")), output = gaitResult},
    {name = "weapon", run = require(modules:WaitForChild("weapon_mass_test")), output = weaponResult},
}

task.spawn(function()
    task.wait(2)
    for _, entry in ipairs(tests) do
        entry.output.Value = "RUNNING"
        local ok, result = pcall(entry.run)
        if ok and type(result) == "table" and result.passed == true then
            entry.output.Value = "PASS|" .. tostring(result.moveDistance or result.swordMass or "ok")
            print("[MADWHEEL ENGINE TEST PASS] " .. entry.name)
        else
            entry.output.Value = "FAIL|" .. tostring(result)
            warn("[MADWHEEL ENGINE TEST FAIL] " .. entry.name .. ": " .. tostring(result))
        end
    end
end)
print("[PHYSICS TEST] Unsandboxed server-side result runner ready.")
