# MadWheel

Target experience:
- Universe ID: `8742343483`
- Place ID: `131714220255648`

## Release state

- **Current published version:** Roblox Version 31, published successfully in [publish run #52591628320](https://github.com/otokolomodo/Roblox/actions/runs/52591628320).
- **Active source:** [PR #5](https://github.com/otokolomodo/Roblox/pull/5), branch `feature/madwheel-release-candidate`.
- **Current tested candidate:** per-player avatar ragdoll model factory + physical ragdoll conversion + spawn-collapse impulse, source commit `82db876da6bec56f4c1803ffcbd72852a8430d52`.
- **Roblox saved test version:** Version 33, created as `Saved` (not published) and exercised on a real `TEAM_TEST` GameServer in [physics run #52596159032](https://github.com/otokolomodo/Roblox/actions/runs/52596159032).
- **Build and structural tests:** Rojo build succeeded in [run #52596146599](https://github.com/otokolomodo/Roblox/actions/runs/52596146599); 28 structural tests passed.
- The current candidate is **not published**. Roblox Version 31 remains live pending the next release decision.


## Current active scope — ragdoll-only vertical slice

The active work is deliberately limited to the physical ragdoll arena. The older lobby, vehicle, weapon, and round-flow plan below is deferred until the ragdoll is validated in a live Roblox session.

- Player spawning no longer calls the default `Player:LoadCharacter()` path. `AvatarRagdollFactory` fetches each player's own `HumanoidDescription`, creates a fresh R15 character model with `CreateHumanoidModelFromDescriptionAsync`, and assigns that generated avatar model to `Player.Character`; the player's own body package, clothing, colors, face, and accessories come from their description.
- Every generated player avatar is converted to a persistent physical ragdoll at spawn: AJU BallSocketConstraints remain active, AnimationConstraints are force-free/non-kinematic, animation tracks are stopped, `PlatformStand` is enabled, `EvaluateStateMachine` and `GettingUp` are disabled, and the Humanoid enters `Physics`.
- A deterministic per-player spawn-collapse impulse applies linear and angular momentum to the pelvis so the avatar does not simply remain in its upright idle pose.
- Legacy Motor6D rigs receive BallSocketConstraints with loose anatomical limits.
- Body parts are unanchored, collidable, non-massless except the non-colliding HumanoidRootPart, and server-owned. Two welded, massless foot contact proxies supplement the thin R15 foot colliders.
- Movement force and jump impulse are distributed across the unique physical body assemblies, not only the torso or massless HumanoidRootPart. `DRIVE_RESPONSE = 12` is tuned to overcome measured floor friction.
- Mobile jump uses an explicit ContextActionService touch button because Humanoid jump is disabled.
- Spawn checks that a downward raycast actually hits ArenaFloor. Ragdoll readiness is signalled only after physical joints, collisions, and Physics state are configured.
- Ragdoll activation occurs on the first physics frame after spawn.
- Live GameServer verification (unpublished version 33): the production avatar factory successfully generated an R15 model from a real Roblox user HumanoidDescription (test UserId 1; AJU=15). Ragdoll test metrics: AJU=15, Motor6D=0, active BallSocket=17, collidable body parts=15; impulse response arm=39.95°, leg=7.43°, head=71.37°; lowest collidable point=-0.156 studs; distributed drive displacement=7.28 studs/0.8s; jump rise=0.63 studs/0.25s; spawn-collapse angular speed=7.221 rad/s. This proves server-side avatar-model creation, physical articulation, floor contact, translation, jump response, and initial tumble. It does not prove live Android thumbstick/camera behavior, player Character assignment in a connected client, multiplayer replication, natural walking gait, or Half Sword parity.

## Deferred gameplay plan (not current active slice)

- Full-screen lobby stage with the player's avatar and selected 3D vehicle showcased in the scene.
- Compact Loadout / Setting / Store tabs overlay the top edge; a large Play button sits in the lower corner.
- Loadout is a two-column screen with vehicle and weapon choices on the left, a 3D avatar + vehicle preview on the right, Back, and Save Loadout.
- Setting and Store open centered overlays with Close controls.
- Players start in the lobby. The server spawns an arena vehicle only after an explicit Play request.
- All vehicles now use the Raycer arcade vehicle framework as the single chassis/physics system. Raycer provides one rigid-body vehicle, four raycast-spring wheel contacts, tire forces, and per-vehicle tune modules.
- Raycer owns suspension, tire forces, steering, acceleration, braking, reverse, and wheel animation. MadWheel does not run a second custom vehicle solver.
- Each vehicle has a dedicated Raycer tune for speed, reverse, acceleration, braking, steering, grip, slip, and suspension response. MadWheel Drift, Turbo, Water Spill, and Wheelie Guard modify Raycer runtime parameters/forces without introducing another chassis solver.
- Raycer assigns the vehicle assembly to its seated driver for responsive client-side physics; multiplayer collision and lasso stability require live two-player validation.
- Raycer owns the complete arcade tire/suspension solver. Automatic flip recovery is disabled in the six tune modules so rollover remains part of the combat physics.
- Wheelie Guard requires grounded rear wheels and uses bounded lift torque; Lawnmower Jump requires an upright chassis and at least three grounded tires.
- Water Spill drops behind the vehicle at floor level and temporarily reduces an opponent's tire grip. Turbo uses the drivetrain instead of a destabilizing chassis impulse.
- Driver ragdoll limbs are excluded from the Raycer collision hull; accessories are massless/non-collidable. Own-vehicle contact does not self-damage the driver, and vehicle-to-vehicle damage is detected from the Raycer hull.
- All six vehicles use Raycer’s four-wheel model contract. Wheel geometry and handling are configured per vehicle; the chassis solver remains the same.
- Raycer reads one 2D left-thumbstick input for forward/reverse and steering, with WASD on desktop. Camera Lock is a separate optional toggle; no separate mobile gas/brake/steering buttons are shown.
- Wheel centers are placed at their configured tire radius above the arena floor. The Raycer collision hull is built from the body footprint and visual shell.
- Trash Can gameplay placeholder is a rectangular dumpster silhouette; final Creator Store/model art remains deferred.
- The driver is seated in Raycer's VehicleSeat immediately on Play; the seat weld remains while Motor6D joints are replaced by physical ball-socket joints.
- Ragdoll is persistent: vehicle destruction releases the chassis mount only. BallSocketConstraints remain active, Humanoid stays in Physics/PlatformStand, and GettingUp is disabled. A surviving driver does not snap upright or recover Motor6D animation.
- Round reset returns players to the lobby.
- Creator Store visual models are loaded as sanitized body shells, with procedural fallbacks. Their exact in-game scale/placement still requires runtime review.

## Vehicle art direction

Final vehicles must have coherent 3D volume, recognizable silhouettes, layered mechanical details, materials, and correct proportions. Do not approve thin panels arranged to resemble a vehicle as final art. The roster is Wheelchair, Trash Can, Lawnmower, Gaming Chair, Sitting Closet, and Shopping Cart.

## Current vehicle engineering checkpoint

- Raycer is the single vehicle physics framework on `feature/madwheel-release-candidate`; the custom `VehiclePhysics.lua` solver was removed.
- Six Raycer tune modules define vehicle-specific speed, acceleration, steering, grip, and suspension.
- Final source build and structural tests passed in [run #52566444937](https://github.com/otokolomodo/Roblox/actions/runs/52566444937).
- Roblox accepted unpublished Saved place version 11 in [run #52566445090](https://github.com/otokolomodo/Roblox/actions/runs/52566445090). The candidate has not been published.
- The source/build checks do not prove live Roblox physics. VehicleSeat occupancy after ragdoll conversion, mobile joystick feel, suspension contact, collisions, and lasso still require live testing.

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

- Structural tests and Rojo build pass, and a Roblox `TEAM_TEST` GameServer has executed the ragdoll test with real physics steps on unpublished Saved version 30.
- Verified server-side: independent AJU limb articulation under impulses, foot/floor contact, horizontal drive across all body assemblies, and jump impulse response.
- Not yet verified: actual Android thumbstick-to-server input, camera tracking, touch jump button behavior, multiplayer replication, or a natural active-ragdoll walking gait. No claim of Half Sword parity is made.
- Android live testing of the current candidate is still needed before a publish decision.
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
