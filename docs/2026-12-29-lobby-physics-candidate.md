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


## Reference audit: reusable chassis, Creator Store vehicle geometry, and game examples (2026-12-29)

### Chassis systems reviewed
- **A-Chassis 1.7.2** — official repository https://github.com/lisphm/A-Chassis ; stable car model https://create.roblox.com/store/asset/13999609938 . Reviewed Drive.luau, Plugins/Controls.luau, suspension tuning docs, and MPL-2.0 license. It has a mature wheel/steering/suspension rig and its mobile mode disables Roblox touch controls in favor of its own Mobile UI. Its drive loop runs on LocalPlayer, so do not transplant it unchanged into MadWheel's server-authoritative PvP/lasso collisions. Reuse its rig and tuning patterns; replace its input with MadWheel's single left joystick.
- **K-Chassis** — https://github.com/Kyariko/KChassis-for-Roblox . Raycast chassis with a detailed setup guide; README explicitly says the actual Seat may need to be lower than the visible car seat. This is a valuable mount-position lesson. GPL-3.0 means do not copy its source into MadWheel without accepting copyleft obligations.
- **OpenChassis** — https://github.com/OpenChassis/OpenChassis . MIT licensed but its own README says early development; research only, not a ready dependency.

### Creator Store geometry candidates (not imported yet)
- Wheelchair: https://create.roblox.com/store/asset/136484762793914/wheelchair (11 MeshParts, ~19.2k triangles); low-poly fallback https://create.roblox.com/store/asset/1286945147/Wheelchair (~420 triangles).
- Lawn mower: https://create.roblox.com/store/asset/4855391219/MEME-LAWNMOWER-CAR-AHHHHHHHHHH (~1.5k triangles).
- Shopping cart: https://create.roblox.com/store/asset/14425133205/Rusted-Shopping-Cart (98% with 40+ votes, 1 MeshPart, ~9.8k triangles).
- Rectangular dumpster: https://create.roblox.com/store/asset/5018305314/Blue-Dumpster (~4.8k triangles); this matches the requested rectangular dumpster, not a round barrel.
- Gaming chair: https://create.roblox.com/store/asset/9435226454/gaming-chair (3 MeshParts, ~21.8k triangles).
- Closet: no suitable exact asset found yet; still needs a full-height rectangular wardrobe shell and a rolling base.
- Do not import embedded scripts from public models blindly. Roblox Creator Store docs https://create.roblox.com/docs/production/creator-store explain that models may contain scripts. Import geometry only after auditing descendants and stripping unrelated scripts, sounds, welds, seats, and controllers.

### Game references reviewed
- Car DUELS https://www.roblox.com/games/128589112094372/Car-DUELS : clear loop of entering an arena, ramming opponents off the edge, last team standing.
- Ragdoll Crash Test https://www.roblox.com/games/112885305588073/Ragdoll-Crash-Test : ragdoll crash reactions, vehicle destruction, explicit mobile/tablet support.
- Ragdoll Restaurant https://www.roblox.com/games/124358004911846 : vehicles integrated with ragdoll characters, slips, throwable props and multiplayer.
- Lamented's Ragdoll Combat https://www.roblox.com/games/18261777066/Lamenteds-Ragdoll-Combat : physics-based arena combat and loadout/ability pacing.

### Implementation direction
1. Treat each Creator Store model as a visual shell only. Remove embedded scripts/controllers; MadWheel owns one movement, durability, weapon and ability layer.
2. Do not force every vehicle into a car's four-wheel suspension. Use the appropriate wheel count/placement for wheelchair, mower, cart and gaming chair; use a low-center rolling platform for dumpster/closet if needed.
3. Use a documented chassis baseline rather than extending the current unproven Prismatic + Spring + Hinge stack. Evaluate A-Chassis rig patterns for the wheeled vehicles, but keep server-side hit/durability and lasso resolution authoritative.
4. Mount the ragdoll at a real Seat/mount transform inside the model, as K-Chassis' documented setup illustrates; never weld a standing avatar above the vehicle.
5. Keep only the custom left joystick on mobile. No separate left/right controls, no default Roblox movement thumbstick while mounted.
6. Asset binaries have not been downloaded/imported yet. This audit identifies candidates and constraints; it is not a completed asset integration or proof of runtime behavior.

### Wheel rotation sign correction
The recent experimental motor sign flip was reverted. With the axle along +X and the contact point below it (-Y), positive angular velocity produces -Z tangential velocity at the tire's bottom point. Since forward travel is -Z, the rolling contact-point velocity must oppose the chassis velocity (+Z), so the original negative motor target is consistent. Do not change it without checking the actual hinge/attachment coordinate frame.


### Creator Store visual integration pass
- VehicleFactory now maps each of the six roster entries to a Creator Store asset ID and loads the model through AssetService:LoadAssetAsync.
- The returned model is cloned as a visual shell, scaled to a per-vehicle target bounding box, centered over the chassis, and welded to the shared physics chassis.
- Imported descendants that are scripts, sounds, animations, seats, tools, humanoids, constraints, or joints are removed. All visual BaseParts are massless and non-collidable. Roblox documents that LoadAssetAsync returns sandboxed models with no script capabilities by default.
- Procedural block placeholders are intentionally bypassed for all six roster entries. If an asset cannot load, the server logs a warning instead of silently substituting the old primitive vehicle.
- **Required experience setting:** Experience Settings > Security > **Allow Loading Third Party Assets** must be enabled for public Creator Store assets. Roblox documents this as disabled by default; without it, AssetService.LoadAssetAsync will not load third-party models. This setting cannot be toggled by a normal runtime Script.
- Closet visual candidate: https://create.roblox.com/store/asset/18321570807/wardrobe (single MeshPart) is used as the initial wardrobe shell.
- This is source integration only. Model orientation, scale, wheel overlap, texture delivery, and mount alignment still require engine-side validation after the setting is enabled. No publish has been made.


### Mobile touch-control correction based on A-Chassis source
- A-Chassis Drive.luau explicitly uses GuiService.TouchControlsEnabled = false in mobile mode before presenting its own mobile interface.
- MadWheel now uses the same Roblox CoreGui switch only while mounted: GuiService.TouchControlsEnabled = not active. This removes the default CoreGui movement thumbstick/buttons; the only vehicle movement UI is the custom left joystick. It is restored in the lobby.
- The previous PlayerModule Controls:Disable approach was removed because it was not the strongest evidence-based way to hide the CoreGui controls.


### Asset loading fallback
- Loader now tries AssetService:LoadAssetAsync when third-party loading is enabled, then falls back to InsertService:LoadAsset for assets already added to the experience creator's inventory.
- If the assets are not in inventory and third-party loading remains disabled, the loader reports the exact asset ID and does not restore primitive placeholder bodies. The creator can use the Creator Store links above and select Get Model / Get MeshPart to add the assets to inventory.

- Higher-detail asset selection: the lawnmower shell was upgraded from the 2012 low-poly candidate to the 2020 single-MeshPart 8.8k-triangle mower-car model (asset 4855391219); its 4 embedded scripts are stripped. The dumpster shell was upgraded to the 4.8k-triangle Blue Dumpster model (asset 5018305314), preserving the rectangular dumpster silhouette.
