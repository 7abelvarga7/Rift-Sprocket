# Rift & Sprocket

A playable Godot 4 sci-fi comedy adventure with a walkable home in Oakhaven, a garage shipyard and two independent stories. The project uses typed GDScript, generated geometry, ImageTexture faces, PCM audio, Forward+ cel shading and a depth-and-normal contour pass. All authored files are plain text.

## Start Episode 1

Open `project.godot` in Godot 4.3 or newer and press **F5**, or run `godot --path .`. Development and headless checks use Godot 4.7.2. If exporting, include `*.json` in the non-resource file filter.

1. **Enter** skips the 60-second canyon prologue. In Oakhaven, follow the gold breakfast marker through the front doorway. Walk towards the rear of the house and turn left to the yellow table by the curtained window.
2. Press **E** by a cereal bowl to start **The Cost of Being Someone**. Dialogue advances automatically. Press **Enter** to advance one line.
3. Go back outside and turn toward the garage marked **KEEP OUT**. Press **E** to raise the shutter. At the yellow **Shipyard** console, press **E**, choose a slot with **↑ / ↓**, fit parts with **← / →**, then press **Enter**. Customization is optional.
4. Press **E** at the cyan **Launch** terminal to board with Maya, Toby and Otto. The lift moves the ship onto the driveway. Hold **W** toward the jagged fracture. Use **A / D** to turn and **Space / Ctrl** to climb or descend.

Each new stop sets a checkpoint. Return to the kitchen table after restarting to resume at the beginning of that stop. Finishing the post-credits scenes returns you to Oakhaven and makes breakfast replayable. The episode keeps its progress separate from the garage adventure.

## Controls

| Context | Controls |
| --- | --- |
| On foot | WASD moves, mouse looks, Shift runs, Space jumps, E interacts |
| Flight | W/S thrust and reverse, A/D steer, Space/Ctrl altitude, Shift boost |
| Combat and salvage | Left mouse fires, right mouse shields, F pulls nearby salvage |
| News van and beetle dumptruck | E boards, W/S drives, A/D steers. Space broadcasts from the van |
| Chalk wall | E opens the wall, drag with the left mouse button, Enter returns |
| Axiom 20 | Mouse or WASD aims, Shift or right mouse focuses, Space throws |
| The Empty Cruise | W/S drives, A/D steers. Press E after the receipt fades to roll credits, or keep driving |
| Settings | Esc pauses, V cycles VSync while paused, F3 toggles diagnostics, Q quits from pause |

<details>
<summary>Episode 1 puzzle hints</summary>

- **Applaudia** — Bring the news van within five meters of the bare hydrant. Broadcast once to draw the 20 guards and 50 drivers away from the Phase Capacitor.
- **Therapia-Prime** — Release the movement keys and wait through six seconds of silence. Pressing 4 counts as input. Take the Dampening Coil after the barrier goes dark.
- **Humus-9** — Talk to the group by the moss-hog. Wait 20 seconds, board the truck and hit the glass at 6 m/s or faster. Follow the fracture after flowers replace the tiles.
- **The Porch Without Mirrors** — Draw with Maya. For the ring toss, release focus to steady the aim or see what happens after ten misses. Follow Greg’s demonstration, cross to the driveway and sit by the milk crates.

</details>

## The garage adventure

The **Firmware Update** storyline starts separately at the covered robot inside the garage on the left. Connect Benny, go to the plaza, stop the VR goo and patch him. A neural reset station by the statue can restore the plaza once. Return to the garage and pull the cyan tools on the back-right shelf with **E**. Press **E** again to ride the lift, then follow the tunnel to Otto’s log.

The first irreversible decision unlocks the launch chart. Find the resonators in Verdant Gorge, Polyp Mire and Scrap-Orbital Bazaar, then fly to the Unraveling Edge. Clear the patrol and press **E** near each anchor. **M** opens the chart in flight. Four decisions determine the house guests, local broadcasts, stability, suspicion and three possible endings. Home saves keep the previous valid checkpoint as a backup.

## Verification

Run from the project root.

```sh
godot --headless --path . --quit
godot --headless --path . --script tests/run.gd
```

The suite includes rule checks, a scripted journey, held-key navigation, flight and vehicle routes, scene geometry counts, dialogue flags and save validation. The renderer is disabled in headless mode. Geometry instance counts are only a regression signal.

For an on-device measurement run the following with a real display and a 1920×1080 window. The profiler leaves saves alone and reports the adapter, frame rate, 95th-percentile frame time and peak draw calls per sampled scene.

```sh
godot --path . --resolution 1920x1080 --script tests/profile.gd
```

The laptop target is a 12th-generation i5, Iris Xe and 16 GB RAM with VSync enabled, 60 FPS and fewer than 500 draws per frame. A measurement on that hardware is still required.
