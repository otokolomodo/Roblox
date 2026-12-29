# MadWheel

Target experience:
- Universe ID: `8742343483`
- Place ID: `131714220255648`

## Current playable milestone

The current vertical slice contains:
- One flat circular arena (100-stud radius), with no walls, cover, ramps, or interior obstacles.
- Eight evenly spaced spawn locations.
- One placeholder four-wheel vehicle per player, driven through Roblox VehicleSeat controls.
- A shared mass-aware force/torque movement module with traction and speed limits.
- A lethal out-of-bounds check.

Published Roblox place version: `3`, accepted by run [#52493186494](https://github.com/otokolomodo/Roblox/actions/runs/52493186494). A duplicate trigger also succeeded in [run #52493192450](https://github.com/otokolomodo/Roblox/actions/runs/52493192450); both uploaded the same source version. The save workflow has been restored to manual-only and `versionType=Saved` for future development uploads.

Not implemented yet: six distinct vehicle models/skills, physical ragdoll sway, separate character HP and vehicle durability, vehicle destruction, weapons, lasso, loadout selection, and full FFA match flow. A successful build is not proof of gameplay behavior; Android playtesting is required. The saved version is unpublished and does not replace the live game.

## Project workflow

- Luau source is maintained under `src/`.
- Rojo assembles the source into `build/roblox-game.rbxlx`.
- **Build Roblox Place** runs structural tests, builds the place, and stores the place file as a GitHub Actions artifact.
- **Save Place to Roblox (unpublished)** uploads a new saved version through Roblox Open Cloud using the repository secret `ROBLOX_API`.
- The save workflow uses `versionType=Saved`. It does not publish the place to players. Publishing remains a separate, user-controlled step.

## Required GitHub secret

Repository Settings → Secrets and variables → Actions:
- Name: `ROBLOX_API`
- Value: Roblox Open Cloud API key scoped to this experience with `universe-places:write`.

Do not put the API key in source files, commits, logs, or chat.
