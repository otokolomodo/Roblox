# MadWheel

Target experience:
- Universe ID: `8742343483`
- Place ID: `131714220255648`

## Release state

- Live Roblox place: **Published Version 3** (the original arena/vehicle prototype), confirmed by Roblox in [GitHub Actions run #52493186494](https://github.com/otokolomodo/Roblox/actions/runs/52493186494).
- Current gameplay implementation: integrated in source and verified by CI in [Build run #52495045760](https://github.com/otokolomodo/Roblox/actions/runs/52495045760).
- The current gameplay candidate is saved as **Roblox Version 5 (unpublished)**, confirmed by [Save run #52495524046](https://github.com/otokolomodo/Roblox/actions/runs/52495524046). Its build passed in [run #52495524009](https://github.com/otokolomodo/Roblox/actions/runs/52495524009). It does not replace live Version 3.

## Implemented gameplay systems

- Flat circular arena, radius 100 studs, with no obstacles or cover.
- Six vehicle definitions: Wheelchair, Trash Can, Lawnmower, Gaming Chair, Sitting Closet, and Shopping Cart.
- One shared hybrid physics path: mass-aware drive force, speed limit, braking, lateral grip, simplified spring/damper suspension, stability torque, drift, and air/jump force.
- Separate driver HP and vehicle durability, with an on-screen mobile HUD.
- Physical ragdoll joints; vehicle destruction releases and restores a surviving driver to on-foot movement.
- Velocity-based body impact damage, vehicle collision damage, head-impact multiplier, and lethal out-of-bounds elimination.
- Vehicle skills: Wheelie Guard, Jump, Turbo, Water Spill, and six-second Drift with cooldown handling.
- Physical melee loadouts: Dual Swords, Dual Axes, and two-handed Staff. No automatic swing action; contact and relative motion drive hits.
- Lasso loadout: nearest opponent within range, symmetric rope tension and equal/opposite initial impulse.
- Pre-match loadout screen (player selects before spawning), one-time loadout choice for late joiners, server-validated skill button, and lasso button.
- FFA elimination, last-survivor state, solo testing without a false winner, and automatic next-round reset.

## Verification boundary

CI structural tests and Rojo build pass. This proves source contracts and place-file assembly, **not live gameplay correctness**. Still required on Roblox Android:
- Confirm the driver remains seated while ragdoll joints are active and the vehicle responds to touch controls.
- Test each vehicle's handling, ability, and collision profile.
- Verify head/floor impacts, vehicle destruction recovery, lasso behavior, and round reset in a live session.
- Tune physics, damage thresholds, and mobile UI from observed gameplay.

## Project workflow

- Luau source: `src/server/` and `src/client/`.
- Rojo project: `default.project.json`.
- **Build Roblox Place** runs Python structural tests, builds the place with Rojo 7.8.1, validates the generated XML, and stores a GitHub Actions artifact.
- **Save Place to Roblox (unpublished)** uses the repository secret `ROBLOX_API` and the `versionType=Saved` endpoint. It is manual-only.
- Publishing is not automated. A separate explicit user request is required.

## Required GitHub secret

Repository Settings → Secrets and variables → Actions:
- Name: `ROBLOX_API`
- Value: Roblox Open Cloud API key scoped to this experience with `universe-places:write`.

Do not put the API key in source files, commits, logs, or chat.
