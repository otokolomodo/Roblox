# MadWheel

Target experience:
- Universe ID: `8742343483`
- Place ID: `131714220255648`

## Release state

- **Live baseline:** Roblox Version 5, confirmed by the user as published and tested on Android.
- **Latest candidate:** Roblox Version 6, accepted by Roblox as an unpublished Saved version in [save run #52512019831](https://github.com/otokolomodo/Roblox/actions/runs/52512019831).
- Candidate source: [PR #5 — lobby showcase + vehicle physics rework](https://github.com/otokolomodo/Roblox/pull/5).
- Candidate build and structural tests passed in [run #52511948205](https://github.com/otokolomodo/Roblox/actions/runs/52511948205).
- Version 6 remains an older unpublished snapshot. The persistent-ragdoll correction is the next release candidate and will be published only after the candidate build workflow succeeds.

## Candidate implementation

- Full-screen lobby stage with the player's avatar and selected 3D vehicle showcased in the scene.
- Compact Loadout / Setting / Store tabs overlay the top edge; a large Play button sits in the lower corner.
- Loadout is a two-column screen with vehicle and weapon choices on the left, a 3D avatar + vehicle preview on the right, Back, and Save Loadout.
- Setting and Store open centered overlays with Close controls.
- Players start in the lobby. The server spawns an arena vehicle only after an explicit Play request.
- VehicleSeat has been removed from the drive path. Server-validated touch/keyboard throttle, steering, and independent brake input drive the shared physics system.
- Four-corner raycast suspension replaces the old single center raycast; the raycasts exclude the driver's ragdoll character.
- The driver is mounted to the chassis immediately on Play; Motor6D joints are replaced by physical ball-socket joints without a standing transition.
- Ragdoll is persistent: vehicle destruction releases the chassis mount only. BallSocketConstraints remain active, Humanoid stays in Physics/PlatformStand, and GettingUp is disabled. A surviving driver does not snap upright or recover Motor6D animation.
- Round reset returns players to the lobby.
- Vehicle models now have more volume and distinct components, but this is still an intermediate procedural art pass.

## Vehicle art direction

Final vehicles must have coherent 3D volume, recognizable silhouettes, layered mechanical details, materials, and correct proportions. Do not approve thin panels arranged to resemble a vehicle as final art. The roster is Wheelchair, Trash Can, Lawnmower, Gaming Chair, Sitting Closet, and Shopping Cart.

## Verification boundary

- CI proves the structural test suite passes and Rojo assembles a valid place file. It does **not** prove live Roblox physics, ragdoll, UI, or mobile behavior.
- Android live testing of lobby navigation, vehicle ground contact/steering/braking, ragdoll stability, damage, abilities, and round reset is still required.
- The current Save Place workflow is manual-only and saves as `versionType=Saved`; publishing is not automated and requires separate explicit approval.

## Project workflow

- Luau source: `src/server/` and `src/client/`.
- Rojo project: `default.project.json`.
- **Build Roblox Place** runs Python structural tests, builds with Rojo 7.8.1, validates the generated place file, and uploads an artifact.
- **Save Place to Roblox (unpublished)** is manual-only.

## Required GitHub secret

Repository Settings → Secrets and variables → Actions:
- Name: `ROBLOX_API`
- Value: Roblox Open Cloud API key scoped to this experience with `universe-places:write`.

Do not put the API key in source files, commits, logs, or chat.
