# MadWheel candidate — 2026-12-29

## Baseline and feedback
- Roblox Version 5 is the user-confirmed live baseline.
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
- Driver root mounted to chassis; Motor6D joints replaced with ball sockets and limb collisions enabled during ragdoll.
- Round reset returns players to the lobby.
- Vehicle silhouettes have more volume and unique parts; this is still an intermediate procedural art pass, not final asset quality.

## Verification
- GitHub Actions build run: https://github.com/otokolomodo/Roblox/actions/runs/52511802810
- Result: all structural tests passed, Rojo place build passed, generated place XML validation passed, artifact uploaded.
- This is source/build verification only. Roblox Android runtime behavior is not yet verified.
- Candidate is saved to Roblox as an unpublished place version; do not publish without explicit approval.
