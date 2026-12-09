# Design / technical milestones

## Core loop
Draft a limited kit of absurd supplies; collect deliveries; drive a deteriorating shared car; diagnose, improvise, cooperate or negotiate with rival squads; earn profit. No realistic repair simulation.

## M0: Offline sandbox
Procedural test town; arcade chassis; on-foot/driver switching; four fault modules; finite supply draft; temporary repairs and failed combinations. Physical pieces and real interactions are next, not represented as completed.

## M1: Physical interaction
Grabbable objects, hood latch, wheel and bumper attachment states, visible patch props, cargo, tool belt. Interaction requests carry stable object IDs. Use arcade forces rather than requiring exact real-world procedures.

## M2: Networking
Host authoritative simulation (initial LAN/ENet prototype); server owns vehicle, inventory, cargo, repairs, timers and scores. Clients send intentions; replicate snapshots and discrete attachment events. Use stable entity IDs and avoid independent rigid-body simulation as an authoritative source. Validate 2 peers before 8. Steam lobby/relay is a separate later integration.

## M3: Competitive loop
Two squads, shared map, delivery pickup/dropoff, limited shared resources, profit scoreboard, playtest. Target 2–4 players per squad; no claim that 8-player networking is validated yet.

## Art direction
Low-poly stylized, readable damaged modules, exaggerated sound and visible improvised fixes. Placeholder geometry until the interaction loop works.

M1 first implementation: rigid-body supplies with stable numeric IDs, single held item, ray pickup and consumption tied to repair inventory. Cargo attachment and networking remain pending.

M1 cargo/parts checkpoint: nine fixed cargo slots follow the chassis; loose wheel/bumper rigid bodies spawn on repeated active faults. Recovery requires proximity to both part and mount, then a separate repair. Cargo is secured rather than freely simulated while driving; no networking yet.

M2 first checkpoint: standalone ENet transport and host-only lobby state, balanced squads, ready flags, exclusive driver claims and disconnect cleanup. RPC sender identity comes from Godot, not client payload. No sandbox integration, movement replication or real two-peer test yet.

M2 round 8: ENet loopback CI passed at d9f1bbe. Separate lobby scene exposes host/join, roster, ready, driver and disconnect. Default offline scene unchanged until gameplay replication is ready.

M2 round 9/post-shift: host-only arcade drive state, sender-validated commands expiring after 350 ms and 10 Hz car snapshots. Lobby can enter a first-person visual driving test with two team cars and interpolation; Esc returns to lobby. Cars currently have map bounds only, no vehicle collisions, walking avatars, networked repairs or orders. Extended ENet loopback and Windows x64 export pending validation.

M2 avatar checkpoint: host-owned movement state with clamped finite input, 350 ms intent expiry, independent positions and four exclusive seats per team. Reliable seat requests use sender identity; boarding requires own team, proximity and low vehicle speed. Driver ownership stays in lobby state; disconnect cleans both driver and avatar. Avatar snapshots at 10 Hz; interpolated on-foot meshes and seat-specific cameras. Exiting leaves avatar at a bounded ground position, allowing a driver to leave them behind. Geometry collision, vehicle collision, physical objects/repairs, orders, avatar animations and internet play remain out of scope. Four-peer integration test and two-process diagnostic are distinct.

M2 collision checkpoint: host DriveState now performs conservative swept circle contacts between cars (radius 1.8m), stops both on contact and records relative closing speed and impact counts above 2 m/s. These counters are included in existing car snapshots and HUD. No damage/repair coupling, static obstacle collisions, suspension or avatar collision yet. SceneMultiplayer server_relay is disabled because all gameplay RPC traffic is host/client and roster is host-owned. Pending full regression validation.

M2 seat-grant checkpoint: reliable lobby snapshots include a server-owned generation per driver seat. Unreliable ordered drive RPCs carry that generation and an increasing sequence; host verifies sender, ownership, generation and sequence before renewing the 350 ms intent. Release clears old intent immediately. This rejects duplicates and old grants, not arbitrary network latency within a still-current grant. Added side-contact regression; damage and detachable parts remain pending.

M2 damage: impact closing speed accumulates bounded damage; maximum drive speed decreases up to 65%. At 25 damage the bumper detaches, with host-only ballistic motion and ground friction. Snapshot includes attachment, position, velocity and damage; clients render a separate bumper and modular car. Loose parts are not solid obstacles yet; recovery and repairs are next.

M2 cooperative repair checkpoint: any on-foot squad member can recover a settled bumper near its mount (R) and apply a shared temporary patch (F) while stopped. Three supplies per squad, 18 seconds, 35 damage points mitigated, no stacking; impact cancels patch. Host validates proximity and ownership; clients display replicated stock, timer and patch geometry. Recovery is direct near mount, not a carry mechanic.

M3 delivery checkpoint: shared depot at (0,12), three rotating destinations, G on foot near stopped own car to load/deliver, 90s deadline, 100 points plus remaining seconds. Independent squad scores and cargo visual replicated in car snapshots. Cargo is secured, not a rigid body; depot stock unlimited. Host validates positions and ownership.

M3 road hazards: host sweeps car motion against fixed circular barriers and pothole zones. Barriers stop cars and apply existing impact damage; potholes reduce speed, damage and trigger a replicated camera jolt once per crossing. Procedural visual geometry shares coordinates. Pedestrian collision and physical suspension remain pending.

QA checkpoint: combined diagnostic now launches two independent eight-peer impaired-network suites sequentially, with separate report directories and strict CI checks for each. Persistent shader cache disabled to address concurrent GLES3 cache read failure; no error filtering relaxed. Pending CI.

Pedestrian barrier checkpoint: host sweeps on-foot movement against shared roadside barrier circles; seated avatars unchanged. Recovery diagnostic now requires each observer to record reverse speed below -0.5 within a bounded four-second window while drivers continue sending, rather than a single 1.2-second sample. This is a revised latency budget, not proof of the original timing target.

Pedestrian movement now also sweeps against vehicle circles; no pedestrian impact damage or moving-car push yet. Boarding diagnostic requires measured distance before testing rejection, rather than assuming a fixed drive duration produces distance.

Building checkpoint: six visible lots share conservative 3m circular host collision footprints for vehicles and pedestrians; vehicle impacts use existing damage rules. Procedural fallback buildings preserve visible obstacles if imported assets are absent. Exact mesh collision is not implemented.
