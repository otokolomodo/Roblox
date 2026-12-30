# MadWheel

## Current state — 2026-12-30

- Active branch: `feature/madwheel-release-candidate`.
- **Current published Roblox version: 75** (workflow run [#52703811755](https://github.com/otokolomodo/Roblox/actions/runs/52703811755)).
- The current ragdoll candidate is **not published**. Roblox Engine physics verification saved it as unpublished version **99** in run [#52712592515](https://github.com/otokolomodo/Roblox/actions/runs/52712592515).
- Current development scope: the R15 ragdoll and on-foot movement slice only. Vehicles, weapons, lobby, store, and other combat systems remain deferred.
- Do not publish a new live version without explicit user approval.

## Implemented ragdoll

The production avatar factory creates a per-user R15 character through Roblox's HumanoidDescription pipeline and uses Avatar Joint Upgrade (AJU).

Passive mounted/death ragdoll configuration:

- AJU BallSocketConstraints provide the physical joint graph; no Motor6Ds remain after activation.
- AnimationConstraints are made non-kinematic, force-free, and disabled. BallSocket friction torque is set to zero.
- Humanoid state-machine forces are disabled after entering the ragdoll state. `PlatformStand` is not used, `GettingUp` is disabled, and `RequiresNeck` is false because the neck is retained by its physical BallSocket rather than a Motor6D.
- All physical body segments collide with the world. The root and accessories do not.
- Additional cross-leg NoCollisionConstraints prevent the feet and opposite lower legs from pushing through each other.
- No custom foot collider proxies are added.

## Arena collision

- The visible arena remains a flat circular cylinder with radius 100 studs.
- The cylinder is visual-only because the Roblox cylinder collider caused articulated R15 limbs to tunnel through it.
- An invisible flat `ArenaCollisionFloor` (200 × 4 × 200 studs) provides stable physical contact.
- A radial bounds check eliminates a character when its lower torso leaves the circular safe radius (98.5 studs), or falls below Y = -8. This keeps the playable boundary circular despite the square hidden collision deck.
- Spawn height is 4 studs, and spawn validation raycasts against `ArenaCollisionFloor`.

## Active ragdoll movement

When the character is on foot:

- Active physical drive is distributed across the independent collidable body assemblies rather than applied only to the pelvis.
- Current drive parameters: walk speed 10 studs/s, drive response 12, total drive-force cap 2,500.
- Only hips, knees, ankles, and waist AnimationConstraints are enabled for gait control. Shoulders, elbows, wrists, and neck remain passive so the arms and head continue to swing physically.
- Leg springs provide contact and step response; no world-space foot pins are used.
- Jump grounding accepts either foot or any collidable body segment near the floor. The jump impulse is distributed across all physical body assemblies.

## Roblox Engine verification

Latest successful dedicated-server physics run: [#52712928991](https://github.com/otokolomodo/Roblox/actions/runs/52712928991). The cleaned-up test script passed again and saved unpublished version **99**.

Verified on an unpublished Roblox place version using the production avatar factory and production ragdoll/active-ragdoll modules:

| Check | Result |
|---|---:|
| AJU AnimationConstraints generated | 15 |
| Motor6Ds remaining after ragdoll activation | 0 |
| Active BallSocketConstraints | 14 |
| Collidable physical body parts | 15 |
| Lowest body point after natural landing | -0.04 studs |
| Relative arm / knee / ankle / head articulation | 8.30° / 76.87° / 9.71° / 11.62° |
| Distributed passive-body drive | 12.87 studs |
| Passive physical jump rise | 3.89 studs |
| Active on-foot movement | 7.90 studs |
| Active jump rise | 3.86 studs |
| Passive arm response while active gait runs | 29.06° |

The structural test suite passed in the engine run, and the Rojo place build passed in [#52712929143](https://github.com/otokolomodo/Roblox/actions/runs/52712929143).

## Verification boundary

This proves that the production server modules and generated R15 rig can execute the tested physics behaviors in Roblox Engine. It does **not** prove:

- Half Sword visual/handling parity.
- Actual Android thumbstick, camera, or jump-button behavior.
- Multiplayer latency and client/server ownership behavior.
- Final player experience quality on the live published place.

Those require a playable mobile session. The candidate has not been published for that test.

## Deferred roadmap

After the ragdoll slice is accepted on mobile:

1. Restore the full-screen lobby and loadout flow.
2. Add vehicle chassis and handling.
3. Add weapon holding, melee, and lasso mechanics.
4. Finish vehicle models and art polish.

Vehicle concepts remain wheelchair, dumpster, walk-behind lawnmower, gaming chair, sitting closet, and shopping cart. They are not part of the current verified build.
