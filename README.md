# MadWheel

Target experience:
- Universe ID: `8742343483`
- Place ID: `131714220255648`

## Release state

- **Current live baseline:** Roblox Version 5; the user confirmed it was published and tested on Android.
- Version 5 gameplay test exposed three blockers: no lobby-first flow, vehicles failed to drive/maintain ground contact, and the driver did not remain ragdolled.
- **Next candidate:** [PR #1 — lobby-first flow and vehicle physics foundation](https://github.com/otokolomodo/Roblox/pull/1), branch `feature/madwheel-lobby-physics`.
- The PR is a source candidate only. It has not been merged, saved to Roblox, or published.

## Current candidate changes

- Full-screen lobby stage with a camera framing the player avatar and their selected, anchored 3D vehicle showcase; compact Loadout / Setting / Store tabs overlay the top edge and a large Play button sits in the lower corner.
- Loadout opens a two-column selection and a 3D avatar + selected-vehicle preview with Back and Save Loadout actions.
- Setting and Store open centered overlays with Close controls. Combat HUD and in-match action buttons are hidden in the lobby.
- Players spawn in the lobby first; the server starts their arena entry only after an explicit Play request.
- VehicleSeat is removed from the driving path. Server-validated throttle, steering, and independent braking inputs are driven by touch controls and keyboard fallback.
- Four-corner raycast suspension forces replace the previous single center raycast.
- Driver root is mounted to the chassis while Motor6D joints are replaced with physical ragdoll constraints; the default Seat/Sit state is no longer used.
- Vehicle silhouettes have more volume and recognizable components, with wheel/hub assemblies for the roster.
- Arena remains a flat circular platform, radius 100 studs, with no obstacles or cover.

## Vehicle art direction

The current procedural models are still an **intermediate art pass**, not final production assets. Final vehicles must have coherent 3D volume, recognizable silhouettes, layered mechanical details, materials, and correct proportions. Do not approve thin panels arranged to resemble a vehicle as final art. The six distinct designs are Wheelchair, Trash Can, Lawnmower, Gaming Chair, Sitting Closet, and Shopping Cart.

## Verification boundary

- Structural tests and Rojo place assembly must pass on the PR before a candidate is considered buildable.
- Structural tests do not simulate Roblox physics or prove mobile gameplay.
- Android live testing is still required for lobby navigation, vehicle ground contact/steering, ragdoll stability, damage, abilities, and round reset.
- No Roblox place save or publish is triggered by PR #1. Publishing requires a separate explicit approval.

## Project workflow

- Luau source: `src/server/` and `src/client/`.
- Rojo project: `default.project.json`.
- **Build Roblox Place** runs Python structural tests, builds with Rojo 7.8.1, validates the generated place file, and uploads an artifact.
- **Save Place to Roblox (unpublished)** is manual-only and uses `versionType=Saved`.
- Publishing is not automated.

## Required GitHub secret

Repository Settings → Secrets and variables → Actions:
- Name: `ROBLOX_API`
- Value: Roblox Open Cloud API key scoped to this experience with `universe-places:write`.

Do not put the API key in source files, commits, logs, or chat.
