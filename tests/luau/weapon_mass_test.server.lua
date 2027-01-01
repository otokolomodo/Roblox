-- Open Cloud task is sandboxed; production-module tests run in the unsandboxed
-- server runner. Keep this task alive long enough for the suite to finish.
task.wait(25)
print("[WEAPON MASS TEST TASK] Server-side suite collection window completed.")
