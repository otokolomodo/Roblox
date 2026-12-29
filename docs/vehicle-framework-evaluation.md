# MadWheel vehicle framework evaluation

Date: 2026-12-29
Branch: `feature/madwheel-release-candidate`

## Decision

Use **Raycer** as the single arcade vehicle physics framework for MadWheel. Do not combine it with A-Chassis or the previous custom wheel-constraint chassis.

Source: https://github.com/Ransomwave/Raycer
License: MIT (full notice in `THIRD_PARTY_NOTICES.md`).

Why Raycer fits MadWheel:
- Built as an arcade vehicle library for kart racers and party games.
- One rigid-body vehicle with four raycast-spring wheels and tire forces computed by the framework.
- Per-vehicle ModuleScript tuning for maximum/reverse speed, acceleration, braking, steering, grip, slip, suspension travel, suspension frequency, damping, and flip delay.
- Input is a single `Direction2D` action reading WASD/gamepad `Thumbstick1`; backward input brakes while moving forward and reverses after stopping.
- No gearbox/engine simulation to fight MadWheel's arcade handling.
- Four-wheel limit is compatible with the current six-vehicle roster when each vehicle uses four wheel contacts.
- The framework is compact and MIT-licensed.

Upstream limitations and explicit MadWheel adapters:
- Raycer does not implement a drift mode. MadWheel's Drift skill temporarily changes Raycer grip/slip tuning at runtime; the underlying tire and suspension solver remains Raycer.
- MadWheel's Turbo skill temporarily scales Raycer acceleration and top speed.
- Water Spill temporarily lowers Raycer grip on affected vehicles.
- Wheelie Guard adds a bounded torque while active.
- Camera Lock maps camera yaw error to Raycer steering; normal mode reads the left stick's X axis.
- The default Roblox left thumbstick is the only mobile driving control. No separate gas, brake, or steering buttons are added.
- Raycer uses a VehicleSeat to identify its driver and transfers network ownership to that driver. The persistent ragdoll is seated in the VehicleSeat before Motor6Ds are converted to BallSocketConstraints.

## Why A-Chassis was not selected

A-Chassis 1.7.2 is a mature and well-supported general-purpose car chassis:
- Official repository: https://github.com/lisphm/A-Chassis
- Stable Creator Store package: https://create.roblox.com/store/asset/13999609938
- Stable release: https://github.com/lisphm/A-Chassis/releases/tag/v1.7.2-stable

However, source inspection showed its standard Drive client is built around car-specific throttle/brake/gearbox inputs and separate mobile throttle/brake/steering controls. Its standard transmission and control assumptions do not match MadWheel's single-stick forward/reverse arcade control. Adapting those would require more changes to the framework's driving loop than Raycer's documented input/configuration model. It remains a valid conventional racing chassis, but is not the best baseline for this game's controls.

## Why Raycer was selected over the earlier candidates

- A-Chassis: rejected for control/transmission mismatch, not because its vehicle physics are poor.
- PBSE_CHASSIS: kept as a research reference only; no verified reusable package/license or in-engine compatibility proof was established.
- Raycer: selected because its documented arcade input, per-car tuning, single rigid-body design, and reverse behavior map most directly to MadWheel.

## Current implementation

- Vendored upstream Raycer module and its default configuration under `src/shared`.
- Added six individual tune modules under `src/shared/RaycerConfigs`.
- Replaced the custom four-wheel constraint chassis factory with Raycer's required `DriveSeat`, `Wheels/FL,FR,RL,RR`, `Body`, and `Config` model contract.
- Client bootstrap calls `Raycer.initClient()` once.
- The mobile control UI now only provides the optional Camera Lock toggle; Raycer reads the default left thumbstick as one 2D driving stick.
- Removed the previous custom `VehiclePhysics.lua` implementation from the runtime project.
- Persistent ragdoll mounting now uses `VehicleSeat:Sit()` before ragdoll conversion. Jump/get-up transitions are disabled.
- Skills are adapted to Raycer attributes and tune values without adding another vehicle solver.

## Required runtime acceptance

CI and Rojo only prove source structure and place-file assembly. They do not prove Roblox physics.

On Roblox runtime, verify:
1. Play spawns the player seated in the selected vehicle.
2. Left thumbstick forward, reverse, and left/right steering work; no separate driving buttons appear.
3. Camera Lock OFF uses stick steering; ON follows horizontal camera yaw while stick Y controls forward/reverse.
4. Suspension keeps all four wheel contacts stable and the hull does not scrape the arena floor.
5. Vehicle collision, driver ragdoll response, impact damage, and vehicle durability work independently.
6. Wheelie Guard, Lawnmower Jump, Turbo, Water Spill, and Shopping Cart Drift still work.
7. Vehicle destruction removes the seat/mount and releases a surviving ragdoll without restoring Motor6Ds or standing up.
8. Two-player collisions and lasso remain stable with Raycer's driver-owned network simulation.

## Release status

- Framework integrated in source. Build #52566444937 passed structural tests, Rojo place generation, and generated-place validation: https://github.com/otokolomodo/Roblox/actions/runs/52566444937.\n- The resulting place artifact is `roblox-place-rbxlx` (artifact ID 18162203719; expires 2027-01-12).\n- Not yet runtime-verified in Roblox Studio or on Android.
- Roblox accepted Saved place version 11 via run https://github.com/otokolomodo/Roblox/actions/runs/52566445090. It remains unpublished pending explicit release approval.
- Do not mark the game ready until a successful Roblox runtime test confirms the acceptance list above.
