local LogService = game:GetService("LogService")
local deadline = os.time() + 90
while os.time() < deadline do
    for _, entry in ipairs(LogService:GetLogHistory()) do
        local message = tostring(entry.message)
        if string.find(message, "[MADWHEEL ENGINE TEST FAIL] gait", 1, true) then
            error(message)
        end
        if string.find(message, "[MADWHEEL ENGINE TEST PASS] gait", 1, true) then
            print("[GAIT PELVIS TEST PASS] " .. message)
            return true
        end
    end
    task.wait(0.5)
end
error("Timed out waiting for server-side gait/pelvis regression result")
