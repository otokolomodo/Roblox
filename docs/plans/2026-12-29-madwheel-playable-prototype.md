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

### Task 3: Initial vertical slice release and Android test handoff

**Files:**
- Modify: `README.md`
- Modify: `.github/workflows/save-place.yml` only if needed after safety verification.

- [x] **Step 1: Document the exact milestone and touch-input behavior**

README states the current implemented scope and explicitly lists unimplemented features.

- [x] **Step 2: Build and inspect Actions**

Expected: structural tests and Rojo build pass; artifact `roblox-place-rbxlx` is present.

- [x] **Step 3: Save unpublished place only after build passes**

The initial vertical slice was saved as Roblox Version 3 and then explicitly published after the user's approval. The save workflow was restored to manual-only with `versionType=Saved`; future candidate uploads must remain unpublished.

Expected: Roblox responds with a saved version number; no Published endpoint is called.

- [ ] **Step 4: Manual Android acceptance**

User joins the experience and verifies the arena is circular and unobstructed, spawns in the correct area, and can drive the prototype vehicle. Record any control/physics defects before expanding the roster.

---

### Task 4: Complete the first gameplay systems pass

**Files:**
- Create: `src/server/VehicleDefinitions.lua`, `DamageController.lua`, `RagdollController.lua`, `CombatController.lua`, `LoadoutController.lua`, `SkillController.lua`, `MatchController.lua`
- Create: `src/client/Loadout.client.lua`, `CombatControls.client.lua`, `HUD.client.lua`
- Modify: `src/server/main.server.lua`, `VehicleFactory.lua`, `VehiclePhysics.lua`, `default.project.json`, `tests/test_madwheel_gameplay_contract.py`

- [x] Define the six vehicle configs and shared physics fields, including mass, braking, traction, stability, durability, skill, and seat height.
- [x] Add separate driver HP and vehicle durability, velocity-based impact damage, destruction, and on-foot recovery.
- [x] Add physical ragdoll joints and physical-contact melee weapon props.
- [x] Add symmetric lasso rope, server cooldowns, and server-side loadout validation.
- [x] Add all five vehicle skills, contextual mobile controls, mobile loadout UI, and separate HP/durability HUD.
- [x] Add FFA elimination, last-survivor detection, solo-safe behavior, and round reset.
- [x] Observe expected red for missing gameplay modules, then green after implementation. Latest CI run #52495045760 passed all structural tests and Rojo build.
- [x] Upload this gameplay candidate as Saved/unpublished Roblox Version 5; Roblox returned `versionNumber: 5` in run #52495524046, with build success in #52495524009.
- [ ] Verify live behavior on Roblox Android and tune from observed results.

## Unresolved implementation seams

- Whether native VehicleSeat touch controls are sufficient on the user's Android device; the contextual skill/lasso controls and loadout UI exist, but driving still requires live device validation.
- Tune the 100-stud circular arena and spawn spacing after live device playtesting.
- Exact vehicle dimensions and physics values; use conservative provisional values and tune from in-game observations.
- Final physics, impact damage, and ability balance remain provisional until live multiplayer testing.
