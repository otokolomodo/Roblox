# Roblox 3D Game

Target experience:
- Universe ID: `8742343483`
- Place ID: `131714220255648`

## Project workflow

- Luau source is maintained under `src/`.
- Rojo assembles the source into `build/roblox-game.rbxlx`.
- **Build Roblox Place** validates the project and stores the place file as a GitHub Actions artifact.
- **Save Place to Roblox (unpublished)** uploads a new saved version through Roblox Open Cloud using the repository secret `ROBLOX_API`.

The save workflow uses `versionType=Saved`. It does not publish the place to players. Publishing remains a separate, user-controlled step.

## Required GitHub secret

Repository Settings → Secrets and variables → Actions:
- Name: `ROBLOX_API`
- Value: Roblox Open Cloud API key scoped to this experience with `universe-places:write`.

Do not put the API key in source files, commits, logs, or chat.
