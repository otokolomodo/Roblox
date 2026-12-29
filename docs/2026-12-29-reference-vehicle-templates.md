# MadWheel — reference audit: vehicle chassis, models, and game examples
Date: 2026-12-29

## Decision
Stop extending the custom four-wheel constraint stack as if it were a proven chassis. The current vehicle movement is not playable according to the Android report. Reuse established chassis patterns and Creator Store geometry, but separate visual vehicle models from the universal MadWheel handling/weapon/durability layer.

## Chassis references reviewed

### A-Chassis (preferred reference for conventional wheeled chassis)
- Official repository: https://github.com/lisphm/A-Chassis
- Official stable Roblox car model: https://create.roblox.com/store/asset/13999609938
- Current README advertises stable 1.7.2 car/bike and says it is used by thousands of experiences.
- Source reviewed: Scripts/Drive.luau, Scripts/Plugins/Controls.luau, Tuning-Manual/Suspension.md, LICENSE.
- Useful patterns: established wheel/arm/steering rig, suspension tuning manual, mobile-specific path. The drive script disables GuiService.TouchControlsEnabled when mobile mode is active and uses its own Mobile UI. This must be replaced/adapted to MadWheel's one-left-joystick requirement.
- Important caveat: Drive.luau is a LocalPlayer script and the architecture is client-driven. Do not drop it wholesale into server-authoritative PvP collisions/lasso physics. Reuse rig/geometry/tuning concepts or isolate it behind a server-validated ownership/impact layer.
- License: Mozilla Public License 2.0. Preserve notices and comply with file-level copyleft requirements if source files are modified/distributed.

### K-Chassis (secondary reference; not selected for direct adoption)
- Repository: https://github.com/Kyariko/KChassis-for-Roblox
- Uses a raycast chassis; repo includes Sprinter.rbxm.
- README requires a specific Engine/Seat/Wheel rig and says the Seat is often much lower than the visible car seat. This is a concrete reference for mounting the avatar at the actual seated position, not standing on top of the vehicle.
- License: GPL-3.0. Do not copy source into MadWheel without deliberately accepting GPL obligations.
- More conventional-car-specific than MadWheel's wheelchair, shopping cart, mower, closet and dumpster roster.

### OpenChassis (research only)
- Repository: https://github.com/OpenChassis/OpenChassis
- MIT license, but its README explicitly describes it as early development and its demo/architecture is not a ready replacement. Not a production dependency.

## Creator Store visual model candidates
These are candidate geometry assets, not approved runtime scripts. Import only the model geometry after checking the downloaded model's descendants and removing unneeded scripts, sounds, welds, seats, and embedded control systems. Keep MadWheel's own single vehicle controller and server-side damage system.

| MadWheel vehicle | Creator Store candidate | Asset ID | Review |
|---|---|---:|---|
| Wheelchair | https://create.roblox.com/store/asset/136484762793914/wheelchair | 136484762793914 | Newer model, 11 MeshParts, ~19k triangles. Inspect scale, seat and wheel geometry before adoption. |
| Wheelchair fallback | https://create.roblox.com/store/asset/1286945147/Wheelchair | 1286945147 | Older low-poly model (~420 triangles); fallback only. |
| Lawn mower | https://create.roblox.com/store/asset/72706756/Lawn-Mower-D | 72706756 | Low-poly candidate (~1.5k triangles); inspect whether silhouette/detail meets art target. |
| Shopping cart | https://create.roblox.com/store/asset/14425133205/Rusted-Shopping-Cart | 14425133205 | Strong candidate: 98% (40+ votes), single MeshPart, ~9.8k triangles. |
| Dumpster | https://create.roblox.com/store/asset/5445733952/Metal-Dumpster | 5445733952 | Rectangular metal dumpster, ~1.2k triangles; closer to requested vehicle than a round barrel. |
| Gaming chair | https://create.roblox.com/store/asset/9435226454/gaming-chair | 9435226454 | 3 MeshParts, ~21.8k triangles; inspect wheels/base and seat proportions. |
| Closet | Search pending | — | Need a full-height rectangular wardrobe model; mount seat/base/wheels separately. |

Creator Store docs: https://create.roblox.com/docs/production/creator-store
Roblox says Creator Store models can contain scripts; every imported model must be audited before use. Prefer geometry-only import, then rebuild constraints and gameplay scripts locally.

## Game references reviewed (mechanics, not code/assets to copy)
- Car DUELS: https://www.roblox.com/games/128589112094372/Car-DUELS
  - Clear loop: select team, drive into arena, ram opponents off the edge, last team wins. Relevant to MadWheel's readable FFA objective and perimeter danger.
- Ragdoll Crash Test: https://www.roblox.com/games/112885305588073/Ragdoll-Crash-Test
  - Explicit mobile/tablet support, ragdoll crash reactions, vehicle destruction progression. Relevant to readable impact feedback and mobile-first control expectations.
- Ragdoll Restaurant: https://www.roblox.com/games/124358004911846
  - Combines vehicles with persistent ragdoll reactions, slips, throwable props, multiplayer. Relevant to the separation between physical character state and vehicle control.
- Lamented's Ragdoll Combat: https://www.roblox.com/games/18261777066/Lamenteds-Ragdoll-Combat
  - Physics-based arena combat with emergent knockback and distinct ability/loadout loop. Relevant to arena pacing and readable combat.

## Architecture direction for next implementation pass
1. Vehicle body = imported geometry asset (wheelchair, mower, cart, rectangular dumpster, gaming chair, closet); visual mesh does not own hidden scripts or its own seat/controller.
2. Chassis = reuse a documented wheel/suspension rig pattern rather than adding another custom stack of Prismatic + Spring + Hinge constraints without a validated baseline. Evaluate A-Chassis rig for conventional four-wheel vehicles, but do not ship its LocalPlayer drive loop as-is because MadWheel needs server-consistent collisions and a single custom joystick.
3. For unusual forms (wheelchair, cart, gaming chair, mower), adapt wheel count and placement to silhouette; dumpster/closet can use stable low-center rolling platforms, not four-car suspension copied blindly.
4. Seat/mount = explicit SeatAttachment / mount transform inside the model at the actual sitting surface. Pose avatar seated before ragdoll joints are converted; no vertical weld of a standing avatar above the vehicle.
5. Mobile input = one custom left joystick only. No left/right buttons and no default Roblox movement thumbstick while mounted. Skill/lasso controls remain on the right.
6. Keep per-vehicle handling stats and skill behavior in MadWheel's layer; chassis package supplies motion only.
7. Do not claim ready-to-test until the model imports/builds and the full input/mount/chassis path is integrated. Roblox Android runtime remains the final acceptance environment.

## Coordinate correction note
The attempted sign flip of wheel motor angular velocity was reverted. With axle +X and contact point below axle (-Y), positive angular velocity gives the bottom contact point a -Z tangential velocity. Since forward chassis travel is -Z, rolling without slip requires the wheel bottom point's relative velocity to be +Z; the original negative motor target is consistent. Do not change it without checking the actual attachment/hinge coordinate frame.

## Current blockers
- Candidate Creator Store models have not yet been downloaded/imported into the repo; store pages expose metadata but not the model's internal tree here.
- Need a safe asset acquisition/import path (Studio Toolbox or Creator Store Get Model, then export audited geometry as .rbxm/.rbxmx).
- The current custom vehicle controller is still not proven playable. This research is a change of implementation direction, not a runtime fix.
