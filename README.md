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
