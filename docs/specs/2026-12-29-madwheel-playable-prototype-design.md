# MadWheel Playable Prototype — Design Specification

Date: 2026-12-29
Status: Gameplay systems implemented; CI passes; Saved Version 5 uploaded unpublished; Android gameplay verification pending
Project: `otokolomodo/Roblox`
Experience: MadWheel (Universe `8742343483`, Place `131714220255648`)

## 1. Goal

Build a Roblox multiplayer free-for-all ragdoll arena in which players select one vehicle and one weapon, fight using vehicle momentum and physically reactive characters, and win by eliminating opponents or knocking them out of the arena.

The first delivery is a playable prototype intended for direct testing in the Roblox Android client. Development and upload must not publish to the live experience automatically. Use a saved/unpublished place version until the user explicitly requests publication.

## 2. MVP scope and delivery strategy

The complete prototype target contains:
- One simple, flat circular FFA arena with no obstacles, cover, walls, ramps, or other interior geometry. The circular boundary defines the lethal out-of-bounds area; safe spawn locations are spaced around the arena.
- Six selectable vehicles with distinct handling profiles and one universal physics model.
- Driver characters with separate health, seated/attached to their vehicle while their body visibly reacts to vehicle acceleration, turning, braking, impacts, and flips.
- Vehicle durability and destruction independent of driver health.
- Character damage from direct body impacts, being hit/run over, and hard body-to-ground impacts. Damage scales with impact energy/relative velocity and the body part/impact context; head impacts are more severe.
- Three melee loadouts: dual swords (one per hand), dual axes (one per hand), and one long staff held with both hands. Melee weapons are physically attached to the hands; there is no automatic attack animation/button in the initial design. Contact and relative motion determine hits.
- One ranged loadout: lasso. It binds the nearest eligible opponent within a defined range, links both vehicles, and applies equal-and-opposite rope tension. It gives the user no special pulling advantage.
- Vehicle skills and a pre-match loadout selection flow.
- Server-authoritative match/elimination rules and basic mobile controls.

Delivery is incremental to keep the first playable test achievable:
1. Vertical slice: arena, one controllable vehicle, driver attachment/sway, mobile controls, basic collisions.
2. Vehicle roster: all six vehicles and shared physics configuration.
3. Health/destruction/elimination: independent driver HP and vehicle durability, body impact damage, out-of-bounds elimination.
4. Weapons: dual swords, dual axes, two-handed staff, then lasso.
5. Vehicle skills, loadout UI, match loop, balancing and mobile UX.

A stage is not considered playable merely because its scripts compile. Each stage needs an in-game test in Roblox; where live multiplayer cannot be automated, document the manual test steps and observed limitations.

## 3. Core gameplay rules

### 3.1 Driver and vehicle state are separate

- Vehicle durability reaching zero destroys/disables the vehicle but does not automatically kill its driver.
- A driver who survives vehicle destruction can move/crawl on the arena and remains vulnerable.
- A driver dies when character HP reaches zero or the driver crosses the arena's lethal boundary.
- Being struck or run over by another vehicle can damage or kill the driver.
- A driver can be damaged when their ragdoll body hits the floor or arena geometry after a rollover, ejection, jump, or collision.
- Character damage is based on impact severity, not simply on the vehicle being destroyed.

### 3.2 Universal hybrid vehicle physics

All vehicles use the same physics and collision/damage pipeline. Per-vehicle configuration changes physical properties and handling rather than bypassing the common model.

Shared parameters:
- Mass
- Acceleration / drive force
- Maximum speed
- Torque / turning response
- Traction
- Stability / center-of-mass behavior
- Suspension response
- Vehicle durability
- Jump capability and air control where applicable

The physics core must account for mass, momentum, contact forces, friction/traction, and equal-and-opposite impulses. Arcade tuning may modify the vehicle's physical parameters and handling response, but must not arbitrarily award a win or pull advantage. For linked lasso vehicles, tension acts on both ends; actual movement emerges from mass, traction, momentum, and available forces.

### 3.3 Initial vehicle roster

Exact numeric tuning is provisional and must be calibrated through playtests.

| Vehicle | Intended profile / ability |
|---|---|
| Wheelchair | Wheelie Guard: raises front wheels to defend/block from the front. Mistiming risks tipping. Cooldown 8 s. |
| Trash Can | Heavy tank: high mass, low received knockback, high durability, slow, cannot jump; no active skill. |
| Lawnmower | Jump: can jump to evade or attack from above; front/landing impact can heavily damage an opponent. Low initial durability. Cooldown 8 s. |
| Gaming Chair | Turbo: strong straight-line speed boost for chase/escape/ram; high stability; cannot jump. Cooldown 8 s. |
| Sitting Closet | Water Spill: drops a puddle that makes opponents slide several meters in their entry direction; user is unaffected; cannot jump. Normal durability. Cooldown 8 s. |
| Shopping Cart | Drift: 6 s active; speed increases during drift; side collisions deal high damage; side durability is 2x while active; low base durability; cooldown begins after the 6 s active period and lasts 8 s. Poor steering can flip it. |

### 3.4 Weapons

- Dual swords: one sword attached to each hand.
- Dual axes: one axe attached to each hand.
- Staff: one long staff attached to both hands.
- Lasso: a ranged tether that targets the nearest eligible opponent within range. While connected, both vehicles exert and receive rope tension. No user-side force multiplier or hidden pulling bonus is allowed.

Weapon hit registration must be server-validated. Physical contact, hit cooldowns, and damage values require tuning to prevent repeated per-frame damage exploits.

### 3.5 Loadout and match flow

Before entering the arena, the player selects exactly one vehicle and one weapon loadout. A match spawns players at separated spawn points. The initial match loop is FFA; a player is eliminated on zero driver HP or lethal out-of-bounds. The last surviving player wins. If only one player is present during testing, provide a way to drive and exercise systems without falsely declaring a meaningful FFA victory.

## 4. Architecture

Keep responsibilities separated into small modules:

- **Arena / Match Controller:** creates arena, manages spawn, match state, boundaries, eliminations, and winner detection.
- **Vehicle Physics Core:** shared movement, force, collision, traction, stability, and lasso tension rules.
- **Vehicle Definitions:** data-only configuration for each vehicle's shared parameters, durability, jump availability, and skill metadata.
- **Vehicle Controller:** server-owned vehicle creation, input validation, seat/driver attachment, and destruction.
- **Ragdoll / Driver Controller:** character attachment, physical sway, body collision response, health, and recovery/crawl state.
- **Combat Controller:** weapon ownership, contact validation, impact damage, and lasso linking.
- **Loadout UI / Input Controller:** mobile-friendly vehicle/weapon selection and contextual driving/skill/weapon inputs.

Server authority owns health, durability, vehicle state, damage, lasso connections, and eliminations. Clients may send input intent and render responsive UI, but cannot decide damage or match outcomes.

## 5. Mobile controls and UX

The first playable build must be usable on Roblox Android:
- Large, touch-friendly driving controls (steering and throttle/brake).
- A contextual skill control only for vehicles with an active skill.
- A loadout screen with clear vehicle and weapon selection.
- Camera framing that keeps the driver and vehicle readable.
- Avoid relying on keyboard-only interactions.

Exact control layout can be tuned after the first device playtest. Desktop keyboard support may be included where inexpensive but must not block mobile playability. The initial arena must remain an unobstructed flat circle.

## 6. Technical constraints and safety

- Use Luau and the existing Rojo project structure.
- Keep generated place files and build outputs out of source control unless specifically needed.
- Never place the Roblox API key in source, logs, commits, or chat.
- The save workflow was corrected to `versionType=Saved`, renamed `Save Place to Roblox (unpublished)`, and verified by GitHub Actions; Roblox returned saved place version `3`. The workflow is manual-only again. Publishing requires a separate explicit user request.
- Do not alter GitHub repository visibility or Roblox experience privacy as part of this project.

## 7. Testing and acceptance criteria

A milestone passes only when:
1. Rojo successfully builds a non-empty place file.
2. GitHub Actions logs show the intended workflow and artifact/upload result.
3. The saved place is confirmed as an unpublished saved version when upload is requested.
4. The user can join the Roblox experience on Android and exercise the milestone.
5. No claim of gameplay success is made from a successful build alone.

Initial vertical-slice acceptance:
- Player spawns in the arena.
- Player can drive a vehicle using touch controls on the flat circular arena.
- Vehicle movement visibly affects the driver's ragdoll body.
- Vehicle-to-vehicle collisions work without obstacle geometry; the arena floor and circular boundary are the only environmental collision surfaces.
- Player can leave/dismount or recover from vehicle destruction according to the staged implementation.
- Out-of-bounds and damage rules are testable once the health/elimination stage lands.

## 8. Explicit non-goals for the first prototype

- Ranked matchmaking, progression, currencies, cosmetics, monetization, and persistent inventory.
- Large multi-map rotation.
- Final numerical balance or competitive anti-cheat hardening.
- Guaranteed fully realistic Roblox physics under all network conditions.

## 9. Open implementation decisions

These are implementation details to resolve in the implementation plan, not blockers to the approved gameplay direction:
- Exact vehicle chassis construction and constraint choice.
- Exact numeric stat values and damage curves.
- Lasso rope length, duration, break conditions, and re-use cooldown.
- Exact mobile button positions and camera tuning.
- Whether the first vertical slice uses a temporary placeholder vehicle model before all six models are added.


## 10. Implementation progress (2026-12-29)

The source implementation now includes all six vehicle definitions and abilities, shared mass-aware drive/braking/lateral-grip/suspension/stability physics, separate driver HP and vehicle durability, ragdoll and on-foot recovery, impact damage, physical melee props, lasso tether, pre-spawn server-validated loadout selection, mobile skill/lasso controls, HP/durability HUD, and FFA round lifecycle.

CI run [#52495045760](https://github.com/otokolomodo/Roblox/actions/runs/52495045760) passed the structural gameplay tests and Rojo place build. The pre-match loadout candidate build passed in [run #52495524009](https://github.com/otokolomodo/Roblox/actions/runs/52495524009), then Roblox accepted unpublished Saved Version 5 in [run #52495524046](https://github.com/otokolomodo/Roblox/actions/runs/52495524046). This does not establish runtime behavior. Android gameplay testing and tuning remain pending. Published Version 3 remains the live release until the user explicitly approves another publication.
