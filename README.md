# That'll Hold!

A chaotic multiplayer delivery game about keeping a terrible vehicle alive with absurd improvised repairs.

## M0 — Garage sandbox
Godot 4.3+ / GDScript / procedural low-poly placeholder geometry. Open project.godot and run F6/F5 (main scene). No external assets.

- Select exactly 3 supplies with 1–5, Enter to start.
- WASD / mouse to walk, E near the driver's side to enter or exit.
- WASD drives; mouse looks around. F creates a test fault while driving.
- On foot, approach the hood, rear or a wheel; select a packed supply with 1–5 and press R to apply it. Hood inspection/repair is simplified in M0.
- Space brakes; Esc toggles mouse capture; Backspace resets the sandbox.

Repairs are deliberately fictional arcade rules, not real-world repair advice.
No multiplayer, orders, physical loose parts, or production art yet.
See docs/DESIGN.md for the scope and networking plan.

## M1 interaction controls
H opens hood, G toggles nearby door. Selected kit spawns beside car. Aim at a supply and press Q to pick up/drop, T to throw, R near a fault to use the held object. Engine faults require open hood. Supplies are finite physical objects; no multiplayer yet.

Cargo: supplies start secured in the rear bed; Q retrieves a nearby supply (aim or rear-bed fallback), C stores a held supply near the rear. A second fault on an unrepaired wheel/bumper detaches it; B retrieves it when both car and loose part are nearby, then R patches it. These are arcade abstractions.

## LAN lobby prototype
Open lobby.tscn in Godot and press F6. Host LAN or join the host IP (UDP 24560); toggle ready and claim/release your squad's driver seat. Offline garage remains the default F5 scene. This is a lobby only, not replicated gameplay. Two-peer transport loopback passed CI at checkpoint d9f1bbe.

## LAN driving test (experimental)
Host/join in lobby.tscn, claim your squad's driver seat, then press Enter driving test. WASD drives the assigned car, Esc returns to the lobby. Non-drivers ride as passengers. Both car transforms are host-authoritative; collisions, walking and repairs are not yet networked. The offline garage is still the default scene. CI on main attempts a Windows x64 artifact after checks pass; download ThatllHold-Windows-x64 from a successful Actions run, extract it and launch Start-LAN.bat for LAN mode or ThatllHold.exe for offline mode. Windows export/runtime not yet verified.

## Windows diagnostics (experimental)
Download the separate ThatllHold-Diagnostics-Windows-x64 artifact. Extract and double-click ThatllHold-Diagnostics.exe; do not touch controls during the scripted run. The program drives, brakes, reverses, tests supplies, hood, repairs and wheel recovery, records only the game viewport as 960x540 MJPEG AVI (8 FPS, no audio), and writes a local diagnostics/<timestamp>.zip beside the executable (fallback user data directory). It opens the containing folder when done. Send the ZIP manually if you want us to inspect it. No uploads, desktop recording, credentials or machine identifiers. Logs include CPU thread count, GPU model, OS, FPS, transforms, inventory, and assertions. Some interactions use fixture positioning and simulated faults, not natural pathfinding. In development: run Godot --path . -- --diagnostic. The normal game remains manual.

## CC0 visual test course and one-click LAN diagnostics
Run bash tools/fetch-assets.sh in a Git-capable shell to fetch selected Kenney GLBs from the CC0 mirror; CI downloads/imports these before exporting. Buildings, road tiles, parked vehicle, cones and barrier are provisional visuals with independent collisions. The east-side course (x=29) has two speed bumps and a barrier. The full car model is used as an intact exterior proxy; modular visuals remain for the cabin, open panels and damaged parts. Press V while driving for a chase camera. Bumps are not a wheel/suspension simulation yet.
Download the separate ThatllHold-LAN-Test-Windows-x64 artifact, extract and double-click ThatllHold-LAN-Test.exe. It launches two actual local processes, binds ENet to 127.0.0.1, runs driver/snapshot/disconnect checks, and outputs a local lan-diagnostics/<timestamp>.zip with reports and screenshots (when graphical). No external server or upload. CI passed separate-process headless test at fdf6672; Windows graphical runtime pending. LAN gameplay still does not replicate collisions/repairs.

## LAN avatars and seats (experimental)
Open the driving test from the lobby. WASD moves an on-foot avatar, Shift runs, mouse looks around. E enters the own team's driver seat when nearby and vacant, or exits any occupied seat. Keys 1–4 select an explicit seat while on foot (1 driver, 2–4 passengers). V toggles chase camera while seated; Esc returns to lobby. The server validates team, seat availability, distance and vehicle speed; walking intents expire. Passengers follow the car and exited players remain on the ground. On-foot characters are simple provisional avatars; no obstacle collision, animation or networked repair yet.
The one-click LAN test now exercises two independent processes with walking, driving, exit and passenger boarding, records timestamped position samples and takes screenshots. CI also has a four-ENet-peer integration test with separate MultiplayerAPI roots in one process, not four independent executables.

## Full one-click diagnostic suite
The Windows Full Diagnostics export produces ThatllHold-Full-Test.exe. Double-click it once; it runs the recorded garage diagnostic, the two-process localhost LAN diagnostic, then a four-independent-process LAN diagnostic. Four-player windows record their own viewport video at 640x360/8 FPS, with 30 FPS render cap. The four-player scenario checks shared seats, movement, stopping, passenger exit/abandonment, remote reboarding rejection and disconnect/rejoin. The garage includes all 20 recipe combinations plus inventory edge cases, isolated braking, door animation, barrier impact and a 20-second driving endurance sequence. The combined local ZIP in full-diagnostics includes reports, gameplay capture, LAN screenshots/videos and time-series samples (including FPS and static memory); it never uploads anything. No external network service or admin rights required. CI graphical suite and Windows export newly added; verify the latest run before claiming a pass. Four-process localhost testing does not prove internet latency tolerance, network collision physics or repair replication.

### Eight-player network stress diagnostics
The full diagnostic now includes a fourth scenario: eight independent headless ENet processes (two squads, all four seats per car), a loopback UDP relay on one driver connection, 60/125 ms configured one-way delay (120/250 ms nominal added RTT), deterministic loss of every tenth datagram in both directions, a 24-second movement stress phase, command blackout and recovery, passenger exit, reconnection and coordinated shutdown. The relay measures real packet residence times and counts received/forwarded/dropped packets. It requires no network reconfiguration or external servers. Four-player graphical recording remains in the previous stage; eight-player mode is headless to limit load. Reports are combined into the same local ZIP. This is a controlled localhost test, not proof of WAN performance or networked collision/repair gameplay.
