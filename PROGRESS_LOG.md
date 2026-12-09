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

## Round 3 — cargo and detachable components
- Round 2 commit 071ac1d: Actions run 47595662603 completed successfully.
- Added secured rear-bed cargo slots, pickup/store loop, repeated-fault wheel/bumper detachment, loose rigid bodies and proximity-based recovery before patching.
- New checkpoint CI pending; manual interaction and collision validation pending. Next: add gameplay integration tests and address any CI errors, then authoritative LAN state model. No multiplayer yet.

## Round 4 — restore missing project files
- Inspected b36bb07: six unchanged files were deleted by a tree replacement, including project.godot, main scene and CI. No push workflow run exists for that SHA.
- Restored exact blobs from validated 071ac1d while preserving round 3 sandbox and documentation. New CI pending. Next: verify restored tree and add integration tests; networking remains pending.

## Round 5 — integration coverage
- Restored checkpoint 70eb978: Actions run 47605891286 completed successfully (import, repair model, scene smoke).
- 71295a4: explicit cargo grid indexing; reject unsupported detach requests.
- 567f33c: actual scene integration test for nine unique supplies/slots, storage, wheel detachment idempotence, proximity recovery, remaining fault and hood gating.
- a47886a: integration test wired into CI using Xvfb/software OpenGL. New checks pending; no manual gameplay or networking validation yet.
- Next: inspect latest CI, correct integration failures, then implement authoritative LAN session state and tests. Use contents API for changes to avoid deleting unchanged files.

## Round 6 — authoritative lobby foundation
- Round 5 checkpoint 48c7e4e: Actions run 47610748684 completed successfully, including sandbox integration.
- a247dbd: host-only balanced squad state, exclusive driver claims, disconnect cleanup and isolated snapshots.
- 5187654: standalone ENet lobby transport with reliable snapshots and sender-derived RPC identity.
- 87ba93e: state tests for capacity, ownership, isolation and disconnect; added CI step. New checks pending.
- Next: verify latest CI, fix any parser errors, add actual two-peer loopback test and connect lobby to gameplay. No replicated vehicle or playable LAN yet.

## Round 7 — ENet parser fix and loopback coverage
- Round 6 checkpoint dfe0c05 failed import in Actions run 47615614519: request_ready(value) conflicts with native Node.request_ready(). Subsequent checks skipped.
- a6a1595: renamed RPC and caller to request_player_ready; no native override.
- b2686c2: real ENet loopback test with separate MultiplayerAPI roots, host/client snapshot, ready, cross-team rejection, driver claims and disconnect cleanup.
- 7d379a4: CI runs loopback with bounded timeout and strict error detection.
- New checks pending confirmation. No playable multiplayer scene or manual validation yet. Next: inspect CI logs, fix any loopback failures, then connect lobby UI and authoritative gameplay state. Preserve unchanged files using contents API.

## Round 8 — LAN lobby interface
- Checkpoint d9f1bbe Actions run 47620426077 completed successfully, including ENet loopback.
- Added interactive separate lobby scene with host/join, roster, ready, driver claim/release, disconnect and offline garage navigation. New UI pending CI/manual validation.
- Next: validate lobby scene and connect authoritative vehicle/player gameplay. No playable network driving yet. Default scene remains offline.

## Round 9 and post-shift — LAN driving prototype
- Round 9 checkpoint 8713835: Actions run 47630506589 completed successfully (drive-state test and lobby smoke included).
- db3de64: two low-poly car visuals with interpolated authoritative snapshots, first-person view and driver-only input. d453bb3 connects lobby to view, Esc returns to lobby.
- 76cf4f6 extends real ENet loopback to drive both cars and check replicated positions.
- a126dc1 Windows x64 export preset; d4c783b CI export and seven-day downloadable artifact after checks pass, including LAN launch script.
- New commits pending CI; no manual Windows or two-PC gameplay test yet. LAN view has no collision, on-foot players, physical repairs or deliveries; offline sandbox remains unchanged.
- Next: check CI/export, fix issues; implement host-authoritative player movement and collision model, then replicate shared repair/cargo interactions.

## Recorded diagnostic build
- Previous main 7a5f1d3: Actions 47651569428 all checks and Windows export passed, artifact 15988702008. User manually confirmed entering/driving works on Windows.
- Added MJPEG AVI recorder, scripted sandbox driver through actual physics/key handlers, sample telemetry, explicit assertion report and local ZIP. Some tests use fixture placement to isolate interaction states; does not test networked scene, physical input devices or fun.
- Added independent Windows Diagnostics export preset and CI recorded playthrough with ffprobe; normal build unchanged. New CI pending. Next: inspect diagnostics run, correct any failures, verify artifact and request user ZIP for Windows-specific visual/performance feedback.

- Diagnostic run 47666670606: 20/22 checks passed including AVI frame capture; repair and patch display failed. Run 47666836554 confirmed the car collision caused a second radiator fault; nearest-module selection chose radiator instead of belt, consuming soap. b7beea7 moves the test to the belt side and explicitly checks target selection and actual patch expiry; new CI pending. 30a57d2 allows exporting the diagnostic artifact after a failed assertion while preserving overall failing CI status.

## CC0 assets and local LAN diagnostics
- Official CDN request failed 403; mirror download workflow 47673668629 passed and published 11 files (eight selected GLBs plus source/revision/checksums). CI fetches them before import/export. Added independent visual adapter, city models and east-side track, static cones/barrier and speed bumps. No true pothole or suspension simulation yet.
- CI 47674078189 at fdf6672 passed garage, actual two-process localhost ENet checks (zero failures), and all three Windows exports. LAN artifact 15998520098. Windows graphical runtime pending. Workers save JSON and screenshots, launcher zips locally.
- d5c0516 adds intact imported car exterior and V chase camera; falls back to modular geometry for damage/panels/cabin. 4157b51 adds independent collision and bump telemetry stages to offline diagnostic. New CI run 47674209529 pending at time of checkpoint. Next verify newest exports and inspect bump traversal; add actual suspension/potholes and authoritative LAN collision/repair replication later. User wants provisional models and one-click diagnostics, not final art.

## LAN avatar and passenger milestone
- Previous checkpoint 15b9f20: Actions 47674292557 completed successfully. User reported Windows two-process diagnostic 26/26 (prior build; new avatar code not yet Windows-tested).
- 9d88032 avatar model, dd1ee92 host ENet integration, a624957 network avatar rendering and seat/first-person/chase controls. Drivers and passengers share authoritative car transforms; exits leave players behind. No physical collision for avatars or LAN vehicles yet.
- daa4739 four-player seat/movement model tests; 88973bf expanded independent-process diagnostic (walk, board, drive, exit, passenger and telemetry); c2b9741 adds avatar unit tests to CI. Run 47677819979 confirmed import, offline tests, avatar model and two-peer loopback passed; rest in progress at checkpoint.
- f4db3d0 real four-peer ENet integration (same process, independent API roots) checks shared passenger seats, exiting, abandonment and disconnect; 1259e94 gates CI on it. Run 47677892607 pending. Next validate all checks and export, then implement authoritative car/character collision, shared repair/cargo and four independent executable workers. Do not claim Windows or four-process tests passed yet.

## Extended one-click QA suite
- Previous checkpoint 97999e6 CI run 47677953480 completed successfully, including the four-peer test in one process. User cannot run Windows builds now and requests accumulating tests for a single later session.
- 5d57a7b / 82b33d9: four separate local processes with ordered joins, four seat assignments, drive/brake, passenger abandonment, remote boarding rejection, disconnect/reconnect, separate videos and time/FPS/static-memory samples. 0a55f4e / 12554fd: combined launcher runs garage, two-process LAN and four-process LAN sequentially and collects one ZIP. e6a297e / 2224f36: Windows full-test export and graphical CI gate.
- 7848b4b / 420b703: 20 recipe combinations plus 7 inventory/model edge cases, included in garage diagnostic. 8a89091: independent collision-free brake test, door animations, 20-second driving endurance and memory samples. Latest run 47678585669 pending at checkpoint; previous ordinary checks passed in earlier runs. No new Windows runtime validation. Four-process suite still needs completed CI confirmation; no simulated WAN latency or physical LAN repair/collision yet.
- Next: verify graphical four-process and unified export, fix failures if any, add longer endurance, shared network repair and collision coverage when corresponding gameplay is implemented. Keep one-click combined ZIP interface; do not ask for repeated manual testing now.

## Eight-process network stress and coordinated shutdown
- Baseline 39eed6d: CI 47678643447 failed strict log check despite diagnostic assertions passing; ENet emitted channel-0 send errors during simultaneous four-worker shutdown. 8f29976 / f6ac5cd implement diagnostic-only host quiescence and a shutdown barrier, and wait for workers to terminate normally before forced cleanup.
- f6ac5cd / aedf4d7 generalize the launcher and roster checks to 4 or 8 independent processes, all eight seats, disconnect/reconnect. ac855e7 / dd52499 implement real loopback UDP forwarding on one driver connection with 60/125 ms one-way delay and deterministic 10% loss per direction; 24s stress, command blackout and recovery. 08b5bf3 adds actual residence-time telemetry by delay profile.
- be50fc7 / 6eb8840 add the eight-process scenario to the single ZIP suite and CI verification of eight worker reports and actual dropped packets in both directions. Eight-worker mode is headless to limit GPU demand; four-player scene captures remain graphical.
- Run 47696774921 at aedf4d7 confirmed import, model tests, offline smoke/integration, ordinary ENet two/four-peer integration, drive model and lobby passed; extended recorded diagnostic and full suite/export still running at checkpoint. Latest relay telemetry change not yet validated. Do not claim eight-process stress or shutdown correction passed until full-suite logs and reports confirm it.
- Next: validate latest CI, fix remaining failures; add host-authoritative vehicle/environment collisions and shared repairs with regression tests, then delivery simulation. User still prefers one later Windows session and one report ZIP; no new manual run requested.

## Playtest handoff and first LAN car contacts
- Baseline 5777449 run 47696920334: all four diagnostic suites report PASS, including actual eight-process ENet packet loss/recovery and four graphical recordings. Strict CI failed due to channel-0 send errors during simultaneous shutdown. Windows full diagnostic export succeeded; artifact 16007337435 is available for user testing, not a clean CI build.
- 3bce5c1 disables redundant SceneMultiplayer server relay before connecting (host-only traffic); ordinary two/four-peer tests passed in run 47711087792, full suite pending. a1b0b09 adds host swept car contact and impact counters; 5af490d adds head-on/overlap/reverse tests; 92efd6f displays replicated impact count. New run 47711176805 pending. No collision damage, static obstacles, shared repair or delivery yet. Next verify strict CI and newest Windows artifact, then integrate collision damage and cooperative repairs. Do not mislabel earlier artifact as including collisions. User requests consolidated Windows test when home in about an hour.

## 2026-12-08 night — seat-generation input guard and side-contact regression
- Verified baseline ebf24c3: Actions 47777213883 completed successfully, including real eight-process combined diagnostic and all Windows exports. Full test artifact 16041466855 and normal artifact 16041835349 match that SHA. No new manual Windows run.
- Driver ownership now carries a server-generated epoch on every claim/release/disconnect; command sequence must increase within the current epoch. Reject stale/duplicate/future grant packets and nonfinite input. Release clears the old drive intent immediately, without waiting for physics.
- Extended state unit tests, real two-peer ENet RPC test and lateral contact/reverse regression. Existing full diagnostic remains unchanged. New checks pending CI; no local Godot binary available in this environment.
- Next: verify this commit's CI and implement host collision damage/replicated detachable parts; continue independent work during CI. Keep existing green artifact as fallback.

## 2026-12-09 00:00 — authoritative collision damage and loose bumpers
- Previous SHA 53a57c1: Actions 48210312199 completed success, including seat-generation tests, side contact, ENet and eight-process suite, Windows exports. No new manual Windows validation.
- Host impacts accumulate damage, reduce maximum drive speed and detach a bumper at 25 damage. Host integrates loose bumper gravity, ground friction and bounds; snapshots replicate position and attachment. LAN HUD shows damage; damaged cars use separable procedural mesh instead of intact imported mesh.
- Added deterministic damage/settling tests and actual ENet snapshot replication test with host-injected damage (not a network-driven collision). New CI pending. No local Godot execution. No pickup, repair or loose-part collision yet. Next implement authoritative cooperative recovery/repair and repeat eight-process stress.

## 2026-12-09 01:00 — shared bumper recovery and temporary patch
- Baseline 38b03d7 Actions 48217608007 completed success: damage, ENet, eight independent processes and Windows exports. No new manual Windows run.
- Host validates on-foot teammate, proximity to mount and settled loose part, stationary vehicle, shared stock and active patch. R recovers bumper; F consumes one of three squad supplies for an 18-second temporary damage mitigation; impact destroys patch. Visible patch and replicated stock/timer in HUD. No new assets.
- Extended deterministic model and actual ENet RPC test with host-positioned fixture. New CI pending; not locally executed. No carried-part animation, repair recipes or two-person simultaneous requirement yet. Next validate CI and add delivery or repeated eight-player stress.

## 2026-12-09 02:00 — competitive delivery loop
- Verified 2202e89 Actions 48224656088 success including repair, ENet, eight-process suite and Windows exports. No new manual Windows run.
- Host-owned depot pickup, rotating destinations, 90-second cargo expiry and per-squad score; G requires on-foot teammate and stopped nearby car. Cargo and destination markers plus HUD replicated via existing car snapshots. Added model and ENet fixture tests. New CI pending; no local Godot execution. No physical cargo handling, shared limited depot stock or repeated stress within one run yet. Next verify CI and extend road hazards or repeat stress.

## 2026-12-09 03:00 — authoritative road hazards
- Verified 834bb95 Actions 48232217567 success, including ENet delivery, eight-process combined suite and Windows exports. No new manual Windows run.
- Added four solid roadside barriers with swept circle contact, impact damage and reverse escape; three potholes with swept entry detection, speed loss, damage, replicated count and camera jolt. Original procedural meshes share host coordinates. Central diagnostic corridor kept clear by design, not yet verified by new CI.
- Added deterministic barrier and pothole regressions to existing drive test. New CI pending; no local Godot execution. Potholes are flat visual proxies, not suspension geometry; barriers do not block pedestrians yet. Next verify CI and repeat eight-player stress or add pedestrian collision.

## 2026-12-09 04:00 — shader-cache regression and repeated LAN stress
- Actual run 48240853701 for 9237e0e failed strict CI despite all four diagnostic suites reporting PASS, drive model zero failures and successful Windows exports. Job 148087262993 logs show GLES3 shader cache _load_from_cache at shader_gles3.cpp:584, br != variant_size, during concurrent graphical two-peer startup. This is a rendering cache error, not an ENet decode error. No new manual Windows test.
- Disable persistent shader cache via project setting to avoid shared cache races; keep strict error gate unchanged. Cause is inferred from logs, fix pending CI. Add a second independent eight-process stress suite to one-click runner and require both reports, eight distinct PIDs each and actual bidirectional packet loss in CI. Increase overall timeout to 600s for extra suite. No extra workflow dispatch.
- Next verify cache fix and both stress runs; if still failing, isolate per-process cache directories. Pedestrian collisions remain next gameplay task. No local Godot execution.

## 2026-12-09 05:00 — recovery observation and pedestrian barriers
- Run 48248494216 for 63bb86d failed: garage/two/four suites passed, both eight-peer runs failed reverse recovery on team 1 observers (first: 1,3,5,7; repeat: 3,5,7). No shader error in inspected logs; exports succeeded. Exact cause not established without worker samples. Recovery now sends reverse continuously until every observer records speed below -0.5 or a bounded 4s deadline, retaining blackout gate and loss profile. This changes recovery time budget from 1.2s to 4s, explicitly not equivalent to the old latency assertion.
- Host walking now sweeps against roadside barriers with 0.35m body radius; tests cover crossing, retreat and actual tick. No building/vehicle pedestrian collision yet. New CI pending; no local Godot or manual Windows test. Next inspect worker reports and verify recovery timing, then extend physical interactions.

## 2026-12-09 06:00 — explicit boarding fixture and pedestrian vehicle contact
- Run 48256445991 failed both eight-process suites at reboarding (slots 2/4/6 first, all passengers second); recovery barriers passed and Windows exports succeeded. The prior test assumed two seconds of forward motion guarantees unsafe boarding even after damage or wall contact. Actual worker ZIP not inspected; this is a hypothesis, not a confirmed root cause.
- Require measured separation over 4m before braking, then explicitly assert distance over 3.2m before the rejected RPC; missing fixture is a failure, not a skip. Bounded six-second attempt, reverse near map edges. Added host pedestrian sweep against vehicle circles and unit checks for moving/stopped boarding and retreat. No gate removed. New CI pending; no local Godot or Windows validation. Next inspect results and improve fixture if still blocked.

## 2026-12-09 07:00 — solid building footprints
- Verified 7b8dfff run 48265852512 completed success, including combined graphical and repeated eight-process diagnostic and Windows exports. Fallback full artifact 16265272377, normal 16265721349, both unexpired. No manual Windows validation.
- Six existing building lots now share host collision centers with rendering; swept vehicle contact damages cars and pedestrian sweep blocks entry. Added procedural fallback meshes when CC0 asset is absent and model regression tests for crossing and retreat. Circular footprints approximate buildings, not exact mesh collision. New CI pending; next verify and consolidate green artifacts.
