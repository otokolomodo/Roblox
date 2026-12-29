# MadWheel candidate — 2026-12-29

## Baseline and feedback
- Roblox Version 7 is the current live baseline; this branch is an unpublished release candidate.
- Android feedback: game must start in a lobby; vehicles did not drive or maintain floor contact; driver ragdoll did not work.
- The arena contract remains a flat circular platform with no obstacles.

## Candidate changes
- Full-screen lobby stage, avatar camera framing, selected 3D vehicle showcase.
- Top-edge Loadout / Setting / Store tabs; large Play button in the lower corner.
- Loadout selection screen with Back, Save Loadout, and a 3D avatar + vehicle preview.
- Setting and Store centered overlays with Close.
- Explicit Play-to-enter flow; no automatic arena spawn on CharacterAdded.
- Server-validated touch/keyboard throttle, steering, and independent brake input.
- Four-corner raycast suspension; suspension rays exclude the driver's ragdoll character.
- Driver root mounted to chassis; Motor6D joints are disabled and replaced with loose, joint-specific BallSocketConstraints. Default Animate is disabled, friction torque/restitution are zero, and directly connected body segments receive NoCollisionConstraints to reduce joint snagging. Ragdoll remains permanent after vehicle destruction.
- Ragdoll joint classification now normalizes whitespace and recognizes RootJoint, covering both common R6 names (for example, “Left Shoulder”) and R15 names (for example, “LeftShoulder”).
- Round reset returns players to the lobby and clears the previous round's participant/alive tables before loading lobby characters.
- Melee weapons now damage enemy drivers or enemy vehicle durability on qualifying physical contact; owner vehicle hits and inactive/dead attackers are rejected.
- Lasso requests validate active driver state, nearest active target, and selected weapon on the server; the rope tether remains temporary and applies symmetric impulse.
- Vehicle skill requests now share active-driver authorization: reject lobby players, dead players, destroyed vehicles, and records whose vehicle owner does not match the requesting player. Per-player skill cooldown state is cleared on PlayerRemoving.
- Vehicle silhouettes have more volume and unique parts; this is still an intermediate procedural art pass, not final asset quality.

## Verification
- Latest completed GitHub Actions build run: https://github.com/otokolomodo/Roblox/actions/runs/52534376377 (run #260).
- Result: build job completed successfully; structural tests, Rojo place build, generated place validation, and artifact upload passed.
- New regression coverage includes enemy-vehicle melee damage/owner-vehicle immunity, clearing stale round participants on reset, floppy ragdoll constraints, and disabled default animation.
- R6/R15 naming compatibility was added in commit 786ddad5980cd53d9f043c7dc678e1ba22e0abc1 with test coverage; Actions run #261 completed successfully: https://github.com/otokolomodo/Roblox/actions/runs/52537083483. Structural tests, Rojo build, place validation, and artifact upload all passed.
- Skill authorization regression coverage was added in commits `66729d9dbac018b07608bcbcac086bb628843860` (server guard) and `b8fc92ba0a44c4f5d725baf87df2ee871f7636be` (regression test). The subsequent documentation commits passed Actions runs #267 and #268: https://github.com/otokolomodo/Roblox/actions/runs/52540070144 and https://github.com/otokolomodo/Roblox/actions/runs/52540155675. Both completed all seven build steps successfully: structural tests, Rojo installation/build, generated place validation, and artifact upload.
- This is source/build verification only. Roblox Android runtime behavior is not yet verified.
- Candidate branch is not published. The Save Place workflow remains manual-only and uses Saved (unpublished) mode. Do not publish without explicit approval.


## Mobile driving control pass
- Replaced the five separate touch driving buttons with one left-side virtual joystick. Forward/backward and steering are derived from the same stick vector; keyboard WASD/arrows remain as desktop fallback.
- Added an optional Camera Lock toggle. When enabled, camera horizontal yaw becomes the vehicle's heading target; joystick left/right is reserved and steering follows the camera heading. When disabled, joystick left/right directly steers.
- Drive remote payload now includes camera yaw and lock state; server validates their types and clamps yaw before exposing attributes to the physics controller.
- VehiclePhysics converts heading error to steering demand while Camera Lock is enabled. This is source-level implementation only; actual handling, camera follow behavior, and touch feel still require Roblox Android runtime validation.
- Commit: `2e34eb4fb39689a49dfe1c472a72199da9b7f830`, with test expectation cleanup in the follow-up commit.


## Follow-up mobile UX and driver mounting pass
- Loadout screen now reflows into a portrait-first stacked layout on narrow/tall viewports and retains a two-column layout on landscape screens. Vehicle and weapon choices show an explicit selected state; the vehicle preview refreshes after a vehicle selection.
- VehicleFactory now creates a separate, invisible, massless collidable DriverSeatSupport welded to the chassis. This provides a physical support surface for the mounted ragdoll while keeping the main chassis excluded from direct limb collisions. This is a targeted source-level correction for the reported body clipping; actual pose/contact quality still needs Android runtime observation.
- The joystick/camera-lock implementation and the responsive loadout layout have passing GitHub Actions runs #274–#276. The seat-support change is pending run #277.


## Individual elimination UX
- Added `MadWheelDeathScreen` with a 10-second server-synchronized countdown and two actions: Respawn Now and Return to Lobby.
- The server owns the timeout and auto-respawns after 10 seconds. If the round is already Finished, the respawn action routes the player to the lobby rather than creating a new participant in a finished round.
- Death actions are server-validated against the player's eliminated state, accepted action values, and a per-player debounce. The first action is explicitly allowed.
- Match reset clears stale eliminated state before returning players to the lobby.
- GitHub Actions run #281 verified the seat-support and death-flow implementation; run #282 verified the first-action debounce correction. Both passed structural tests, Rojo build, place validation, and artifact upload.
- This remains source/build verification. Vehicle handling, ragdoll seating/contact, and the UI feel still require an Android in-game test.


## HUD and touch-control spacing pass
- Combat HUD now has a clear status header, separate driver HP and vehicle durability bars, responsive width, and low-health/low-durability warning colors.
- Camera Lock toggle was moved above the skill and lasso action buttons to avoid overlap on short mobile screens.
- A regression test initially caught that the layout offset had been changed in the wrong source file. The control script was corrected and the test now passes in Actions run #285.


## Suspension stability pass
- Added a NoCollisionConstraint between each road tire and the invisible DriverSeatSupport platform. This prevents tire/support overlap from creating an unintended collision impulse, especially on vehicles with larger wheels.
- Increased suspension damping from 0.85 to 1.1 of the estimated critical damping coefficient to reduce repeated bounce after landing/impact.
- Reduced wheel hinge MotorMaxAcceleration from 120 to 45 so wheel angular velocity ramps less abruptly instead of snapping toward target speed.
- Added structural regression coverage for all three changes.
- These are controlled tuning changes based on the current constraint geometry. They are not a claim that handling is fixed: the next Android runtime test must check straight-line acceleration, reverse, steering, braking, suspension settling, and rollover recovery for at least the Wheelchair and Lawnmower.


## Mobile control and seated-driver correction

- Disable Roblox default PlayerModule movement controls while mounted so the only movement surface is MadWheel's custom left joystick; restore default controls in the lobby.
- Track touch movement with `UserInputService.TouchMoved` and touch release with `TouchEnded`, rather than relying only on generic `InputChanged` identity.
- Apply the seated driver pose before ragdoll conversion: waist recline, forward-folded hips, and bent knees. Explicitly position each downstream limb before Motor6Ds are disabled so the pose is not merely a joint-angle setting.
- Added structural regression assertions for the single-stick control path and seated pose ordering. This does not prove runtime mobile touch behavior or avatar pose quality; both still need Roblox Android validation.
- Vehicle propulsion/physics remains a separate unresolved runtime defect reported by the player; no claim that this pass fixes inability to drive.

## Wheel propulsion direction correction

- Audited the wheel hinge coordinate frame: the wheel axle is +X, and the contact point is -Y from the axle. Positive angular velocity about +X produces a contact-point tangential velocity toward chassis forward (-Z). The previous negative motor target commanded the opposite rolling direction.
- Corrected the motor target sign so positive joystick throttle drives forward and negative throttle drives reverse. Structural regression expectations were updated.
- This is a source-level coordinate derivation, not proof of actual traction or handling on Roblox physics. Runtime test remains required.
