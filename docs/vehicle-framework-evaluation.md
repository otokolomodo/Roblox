# MadWheel vehicle framework evaluation

Date: 2026-12-29
Branch: `feature/madwheel-release-candidate`

## Objective

Replace the hand-built vehicle drivetrain/suspension implementation with one existing, complete Roblox vehicle framework wherever possible. Preserve the existing MadWheel gameplay rules; do not combine unrelated chassis libraries or rewrite a chassis before its original behavior has been evaluated.

## Candidate review

### A-Chassis 1.7.2 (stable) — primary candidate

- Official project: https://github.com/lisphm/A-Chassis
- Stable Creator Store model: https://create.roblox.com/store/asset/13999609938
- Official project says it is open source, used by thousands of experiences, and provides an extensible plugin system.
- Official tuning manual exposes configuration for total mass, weight distribution, center-of-gravity height, front/rear suspension stiffness and damping, sway bars, spring length, preload, travel limits, and steering-related vehicle tuning.
- License in the official repository: MPL-2.0. Preserve license notices and review source-file obligations before copying source into this repository.
- A-Chassis 1.7.3 Beta 1 was published 2026-12-29. It is not selected as the baseline yet; use the stable 1.7.2 package for the first controlled evaluation rather than introducing a just-released beta.
- Known integration boundary: standard A-Chassis cars are seat-driven and use client-side driving/network ownership. MadWheel currently mounts a persistent ragdoll without a VehicleSeat and has server-authoritative vehicle physics. This is a compatibility question to test, not permission to fork or rewrite A-Chassis pre-emptively.

Official references:
- https://github.com/lisphm/A-Chassis
- https://github.com/lisphm/A-Chassis/blob/main/Tuning-Manual/Weight-and-CG.md
- https://github.com/lisphm/A-Chassis/blob/main/Tuning-Manual/Suspension.md
- https://create.roblox.com/store/asset/13999609938

### Raycer — evaluated and rejected for current MadWheel baseline

- Source: https://github.com/Ransomwave/Raycer
- License: MIT.
- It is an arcade raycast vehicle library with per-car config values for speed, acceleration, grip, slip, suspension frequency/travel/damping, and flip delay.
- It requires a VehicleSeat, exactly four visual wheels, and a local-player Input Action System. It explicitly does not support drifting/handbrake.
- Its single-rigid-body model and client-side seat control do not match MadWheel's current persistent-ragdoll mount, server-authoritative combat physics, and required drift ability without substantial behavioral changes.
- Therefore do not import Raycer or mix it with A-Chassis.

### PBSE_CHASSIS — not selected

- Developer Forum demonstration: https://devforum.roblox.com/t/physics-based-vehicle-simulation-game/2685401
- It is a complete physics-based chassis reference, but no verified package/repository/license and no controlled compatibility test has been completed. Keep it as a research reference, not a second system to combine.

## Current MadWheel source findings

The current branch still uses a custom implementation:
- `src/server/VehicleFactory.lua` creates its own four-wheel assemblies and suspension.
- `src/server/VehiclePhysics.lua` calculates drive, grip, braking, steering, and stability.
- `src/server/VehicleDefinitions.lua` stores per-vehicle stats.

This is the area to replace only after the chosen existing framework passes a minimal in-engine integration test. Do not tune the current custom physics further as a substitute for evaluating the framework.

## Required compatibility gate before adoption

1. Insert the unmodified stable A-Chassis 1.7.2 package into an isolated test place.
2. Use one stock A-Chassis-compatible vehicle model; verify it drives before making any changes.
3. Verify the stock mobile input and camera behavior.
4. Only then test whether a persistent ragdoll can remain mounted and whether dismount can be blocked until vehicle destruction.
5. Test two-player vehicle collisions and lasso/network ownership implications.
6. If the framework cannot satisfy the mount/combat requirements without rewriting its core, stop and evaluate another complete framework instead of mixing chassis systems.

## Current status

- Research completed for A-Chassis 1.7.2, Raycer, and PBSE_CHASSIS.
- Primary candidate: A-Chassis 1.7.2 stable, pending in-engine proof.
- No vehicle source files changed in this evaluation.
- No package has been imported into the live MadWheel place.
- No publish performed.
- CI or source inspection alone is not accepted as proof of vehicle runtime behavior.
