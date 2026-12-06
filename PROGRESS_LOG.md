# Progress

## M0 initial implementation
- Project initialized in Godot 4.3 compatibility mode.
- Offline procedural sandbox, arcade movement, draft and fault/repair model authored.
- Added headless repair-model test: godot --headless --path . --script res://tests/repair_model_test.gd
- Pending: actual Godot import/run, test execution, human controls and camera validation.
- No multiplayer or physical grab/attachment implemented.

## Round 1 — CI diagnosis and first interactive body panels
- Initial Actions run 47580259480: Godot 4.3 import PASS; repair model PASS (0 failures); scene smoke FAIL with dummy renderer mesh_get_surface_count null errors during shutdown.
- Switched scene smoke to Xvfb + software OpenGL, retaining strict error detection; not yet verified.
- Added animated hood and doors (H/G), hood-gated engine repairs, visible temporary patch markers, lower in-car camera and open cabin placeholder.
- Next: inspect new CI run, fix any regression; implement physical grabbable supplies and attachment states. No multiplayer yet. Manual visual validation pending.

## Round 2 — physical supplies
- Previous checkpoint b7c1cc7 Actions run 47590709578 completed successfully (Godot checks).
- Spawn nine finite rigid-body supplies from the three selected types; stable IDs, aim ray pickup, hold/drop/throw, held-item repair consumption; driving blocked while holding.
- New changes pending CI and manual interaction test. Supplies spawn beside car, not in cargo; no multiplayer yet. Next: verify CI, improve cargo storage and detachable parts.
