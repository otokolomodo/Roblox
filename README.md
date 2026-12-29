# MadWheel

Target experience:
- Universe ID: `8742343483`
- Place ID: `131714220255648`

## Release state

- **Previous live baseline:** Roblox Version 5, previously confirmed by the user as published and tested on Android.
- **Current published version:** Roblox Version 7, published successfully in [run #52513262638](https://github.com/otokolomodo/Roblox/actions/runs/52513262638).
- **Source:** [PR #5 — lobby showcase + vehicle physics rework](https://github.com/otokolomodo/Roblox/pull/5), branch `feature/madwheel-release-candidate`.
- Structural tests and Rojo build passed on the final candidate in [run #52513344222](https://github.com/otokolomodo/Roblox/actions/runs/52513344222).
- Roblox Version 6 remains an older unpublished snapshot; Version 7 contains the persistent-ragdoll correction.

## Candidate implementation

- Full-screen lobby stage with the player's avatar and selected 3D vehicle showcased in the scene.
- Compact Loadout / Setting / Store tabs overlay the top edge; a large Play button sits in the lower corner.
- Loadout is a two-column screen with vehicle and weapon choices on the left, a 3D avatar + vehicle preview on the right, Back, and Save Loadout.
- Setting and Store open centered overlays with Close controls.
- Players start in the lobby. The server spawns an arena vehicle only after an explicit Play request.
- All vehicles now use the Raycer arcade vehicle framework as the single chassis/physics system. Raycer provides one rigid-body vehicle, four raycast-spring wheel contacts, tire forces, and per-vehicle tune modules.
- Raycer owns suspension, tire forces, steering, acceleration, braking, reverse, and wheel animation. MadWheel does not run a second custom vehicle solver.
- Each vehicle has a dedicated Raycer tune for speed, reverse, acceleration, braking, steering, grip, slip, and suspension response. MadWheel Drift, Turbo, Water Spill, and Wheelie Guard modify Raycer runtime parameters/forces without introducing another chassis solver.
- Raycer assigns the vehicle assembly to its seated driver for responsive client-side physics; multiplayer collision and lasso stability require live two-player validation.
- Roll/pitch stabilization no longer damps yaw rotation, fully inverted chassis receive a recovery torque, and coasting has light rolling resistance.
- Wheelie Guard requires grounded rear wheels and uses bounded lift torque; Lawnmower Jump requires an upright chassis and at least three grounded tires.
- Water Spill drops behind the vehicle at floor level and temporarily reduces an opponent's tire grip. Turbo uses the drivetrain instead of a destabilizing chassis impulse.
- Driver ragdoll limbs are excluded from chassis self-collision; accessories are massless/non-collidable. Own-vehicle contact does not self-damage the driver, while vehicle collision damage is detected from tires as well as the chassis.
- All six vehicles use Raycer’s four-wheel model contract. Wheel geometry and handling are configured per vehicle; the chassis solver remains the same.
- Raycer reads one 2D left-thumbstick input for forward/reverse and steering, with WASD on desktop. Camera Lock is a separate optional toggle; no separate mobile gas/brake/steering buttons are shown.
- Spawn height is derived from chassis and wheel geometry. Driver mount offsets were lowered to reduce the combined vehicle/ragdoll center of mass.
- Trash Can gameplay placeholder is a rectangular dumpster silhouette; final Creator Store/model art remains deferred.
- The driver is mounted to the chassis immediately on Play; Motor6D joints are replaced by physical ball-socket joints without a standing transition.
- Ragdoll is persistent: vehicle destruction releases the chassis mount only. BallSocketConstraints remain active, Humanoid stays in Physics/PlatformStand, and GettingUp is disabled. A surviving driver does not snap upright or recover Motor6D animation.
- Round reset returns players to the lobby.
- Vehicle models now have more volume and distinct components, but this is still an intermediate procedural art pass.

## Vehicle art direction

Final vehicles must have coherent 3D volume, recognizable silhouettes, layered mechanical details, materials, and correct proportions. Do not approve thin panels arranged to resemble a vehicle as final art. The roster is Wheelchair, Trash Can, Lawnmower, Gaming Chair, Sitting Closet, and Shopping Cart.

## Current vehicle engineering checkpoint

- Vehicle foundation rework is in progress on `feature/madwheel-release-candidate`; it has not been published.
- The wheel system is now modeled as four powered tire assemblies with independent vertical travel, spring preload/damping, front steering pivots, per-vehicle wheel radii, tire friction, coasting, braking, and speed limiting.
- The latest candidate build passed all 23 structural tests and Rojo place validation in [run #52521688628](https://github.com/otokolomodo/Roblox/actions/runs/52521688628).
- This remains structural/build evidence only; it cannot validate live Roblox constraint solving, traction, braking, steering, or ragdoll stability.

## External gameplay and physics references

These are design references, not systems to copy wholesale:
- [Ragdoll Alley: Physics Mayhem](https://www.roblox.com/games/75918354176989/Ragdoll-Alley-Physics-Mayhem) — active ragdoll reactions, vehicle collision damage, and parts detaching after crashes.
- [Ragdoll Crash Test](https://www.roblox.com/games/112885305588073/Ragdoll-Crash-Test) — passenger ragdoll response and crash-test feedback.
- [Ragdoll Roadkill](https://www.roblox.com/games/140217428224273/RAGDOLL-ROADKILL) — asymmetric driver-versus-runner round structure.
- [Real Car Damage](https://www.roblox.com/games/111625764635472/Real-Car-Damage) — crash deformation and physical vehicle damage.
- [Car Suspension Test](https://www.roblox.com/games/7237211637/Car-Suspension-Test) — suspension behavior and driving feel.
- [Raycer (open-source)](https://github.com/Ransomwave/Raycer) — selected as the complete arcade vehicle physics framework. Its MIT notice is preserved in `THIRD_PARTY_NOTICES.md`.\n- [A-Chassis (open-source)](https://github.com/lisphm/A-Chassis) — evaluated but not selected because its standard gearbox/mobile control model does not match MadWheel’s single-stick arcade driving.

Roblox implementation references:
- [HingeConstraint](https://create.roblox.com/docs/reference/engine/classes/HingeConstraint) — powered wheel axles and steering pivots.
- [PrismaticConstraint](https://create.roblox.com/docs/reference/engine/classes/PrismaticConstraint) — constrained vertical suspension travel.
- [SpringConstraint](https://create.roblox.com/docs/reference/engine/classes/SpringConstraint) — spring preload and damping.

## Verification boundary

- CI proves the structural test suite passes and Rojo assembles a valid place file. It does **not** prove live Roblox physics, ragdoll, UI, or mobile behavior.
- Android live testing of lobby navigation, vehicle ground contact/steering/braking, ragdoll stability, damage, abilities, and round reset is still required.
- The current Save Place workflow is manual-only and saves as `versionType=Saved`; publishing is not automated and requires separate explicit approval.

## Project workflow

- Luau source: `src/server/`, `src/client/`, and shared Raycer library/tunes in `src/shared/`.
- Rojo project: `default.project.json`.
- **Build Roblox Place** runs Python structural tests, builds with Rojo 7.8.1, validates the generated place file, and uploads an artifact.
- **Save Place to Roblox (unpublished)** is manual-only.

## Required GitHub secret

Repository Settings → Secrets and variables → Actions:
- Name: `ROBLOX_API`
- Value: Roblox Open Cloud API key scoped to this experience with `universe-places:write`.

Do not put the API key in source files, commits, logs, or chat.
