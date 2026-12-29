# MadWheel Playable Prototype Implementation Plan

> **For agentic workers:** Use the host's available task-by-task implementation workflow. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the placeholder obstacle arena with a flat circular arena and deliver a first mobile-drivable vehicle vertical slice that can be saved to Roblox for hands-on testing.

**Architecture:** Keep the existing Rojo project and server bootstrap. Add a server-authoritative vehicle assembly driven by validated seat input, with client-side touch controls only if Roblox's native VehicleSeat controls prove insufficient. Keep vehicle definitions data-driven so the vertical slice can expand to six vehicles without separate physics implementations.

**Tech Stack:** Luau, Roblox Instances/Constraints/VehicleSeat, Rojo 7.8.1, GitHub Actions, Python standard-library structural tests.

## Global Constraints

- Arena is a flat circle with no obstacles, cover, walls, ramps, or center objects. Only the floor and lethal circular boundary define the play space.
- Use one shared hybrid physics model; vehicle-specific configuration changes mass, acceleration, maximum speed, turning, traction, stability, and durability.
- Character health and vehicle durability remain separate in the full design.
- Version 3 was explicitly published on 2026-12-29 (Roblox response `versionNumber: 3`). Future development uploads must use `versionType=Saved`; further publication requires a separate explicit request.
- Never expose `ROBLOX_API` in source, logs, commits, or chat.
- Do not change GitHub repository visibility or Roblox experience privacy.
- A successful Rojo build is not proof of in-game playability; require Android playtesting before claiming the milestone is gameplay-verified.

---

### Task 1: Release safety and arena acceptance tests

**Files:**
- Modify: `.github/workflows/save-place.yml`
- Modify: `.github/workflows/build-place.yml`
- Create: `tests/test_madwheel_structure.py`

**Interfaces:**
- Tests inspect the Luau source and assert the circular arena contract, absence of old obstacle geometry, and saved/unpublished upload endpoint.
- Build workflow runs the structural tests before Rojo build.

- [x] **Step 1: Add failing structural tests**

Assert that the arena uses a circular floor primitive, contains no perimeter walls/core/cover blocks, and that the upload workflow uses `versionType=Saved` and is named as a save-only workflow.

- [x] **Step 2: Verify red**

Run: `python3 -m unittest discover -s tests -v`

Expected: failures against the current square floor, walls, core, cover, and Published upload workflow.

- [x] **Step 3: Implement the minimum changes**

Replace the old arena construction with a single flat circular floor and evenly distributed spawn positions. Update save workflow naming, step text, endpoint query, and success text to say saved/unpublished. Add structural test execution to the build workflow.

- [x] **Step 4: Verify green and build**

Run: `python3 -m unittest discover -s tests -v`

Expected: all structural tests pass.

Run: `rojo build default.project.json --output build/roblox-game.rbxlx`

Expected: non-empty valid Roblox place XML.

- [x] **Step 5: Commit the passing deliverable**

```bash
git add tests .github/workflows src/server/main.server.lua
git commit -m "feat: create flat circular MadWheel arena"
```

### Task 2: First drivable vehicle vertical slice

**Files:**
- Create: `src/server/VehiclePhysics.lua`
- Create: `src/server/VehicleFactory.lua`
- Modify: `src/server/main.server.lua`
- Modify: `tests/test_madwheel_structure.py`

**Interfaces:**
- `VehiclePhysics.applyDrive(vehicleModel, seat, config)` applies shared force/turn behavior from seat throttle and steering.
- `VehicleFactory.create(player, spawnCFrame, config)` returns a physical vehicle model containing a chassis, VehicleSeat, wheels, and driver weld/seat relationship.
- `VehicleFactory.destroy(vehicleModel)` safely removes the assembly.
- Initial placeholder vehicle config is data-only and uses the same shared physics core intended for the full six-vehicle roster.

- [x] **Step 1: Add failing tests**

Assert that the shared physics module reads throttle/steer input, uses mass-aware force and a common configuration table, and that the vehicle factory creates an unanchored chassis with a VehicleSeat and four wheel visuals.

- [x] **Step 2: Verify red**

Run: `python3 -m unittest discover -s tests -v`

Expected: missing-module and missing-vehicle assertions fail.

- [x] **Step 3: Implement the minimum vertical slice**

Create a stable placeholder four-wheel vehicle with a VehicleSeat. Use a shared force/torque pipeline driven by VehicleSeat input. Keep network ownership server-side for this prototype; the server reads seat input and applies movement forces. Place one vehicle per player at separated points on the circular arena.

- [x] **Step 4: Verify green and build**

Run: `python3 -m unittest discover -s tests -v`

Expected: structural and vehicle contract tests pass.

Run: `rojo build default.project.json --output build/roblox-game.rbxlx`

Expected: valid non-empty place file.

### Task 3: Android test handoff and saved-place delivery

**Files:**
- Modify: `README.md`
- Modify: `.github/workflows/save-place.yml` only if needed after safety verification.

- [x] **Step 1: Document the exact milestone and touch-input behavior**

README states the current implemented scope and explicitly lists unimplemented features.

- [x] **Step 2: Build and inspect Actions**

Expected: structural tests and Rojo build pass; artifact `roblox-place-rbxlx` is present.

- [x] **Step 3: Save unpublished place only after build passes**

A one-time push trigger ran the `Save Place to Roblox (unpublished)` workflow after verifying the endpoint contains `versionType=Saved`; the workflow was then restored to manual-only.

Expected: Roblox responds with a saved version number; no Published endpoint is called.

- [ ] **Step 4: Manual Android acceptance**

User joins the experience and verifies the arena is circular and unobstructed, spawns in the correct area, and can drive the prototype vehicle. Record any control/physics defects before expanding the roster.

---

## Unresolved implementation seams

- Whether native VehicleSeat touch controls are sufficient on the user's Android device; if not, add an explicit mobile input GUI and RemoteEvent without moving authoritative physics or damage decisions to the client.
- Exact circular arena radius and spawn spacing; initial recommended radius is 100 studs, subject to Android visibility and vehicle handling tests.
- Exact vehicle dimensions and physics values; use conservative provisional values and tune from in-game observations.
- Ragdoll sway, health/durability, destruction, weapons, lasso, six vehicle abilities, and loadout selection are subsequent milestones, not acceptance criteria for this first vertical slice.
