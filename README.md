# Rift & Sprocket

A playable Godot 4 sci-fi comedy playground with a walkable home in Oakhaven, a modular garage shipyard, eight freely selectable destinations, a complete first episode and an optional garage adventure. The project uses typed GDScript, generated geometry, articulated characters with modeled facial features, compact ImageTexture dialogue portraits, PCM audio, Forward+ cel shading and a depth-and-normal contour pass. All authored files are plain text.

## Episode 1: The Great Sprocket Caper

Otto's ship is ready for its first family trip, except its Star Sprocket has disappeared into an interplanetary parcel mix-up. Alex and Otto follow the delivery trail, with help from Toby, Maya, Claire and Greg. The adventure has one clear goal, short conversations, visible objectives and a playable flight finale.

Start at the marked **Mission 1** console in the garage. Open the shutter with **E**, then use the mission console. You can also resume an unfinished episode there. Each completed task records a separate checkpoint; old saves from the removed story are not imported. Completing the episode returns the family home and makes the new adventure replayable.

The episode follows this route:

1. **Oakhaven:** hear Otto's plan and set off after the missing part.
2. **Applaudia:** drive the news van to the hydrant, broadcast, and meet the courier for a tracking tag.
3. **Humus-9:** use the beetle truck to break the glass and recover the misplaced parcel.
4. **Therapia-Prime:** open the silent alarm gate and retrieve the Star Sprocket. A marked service lever provides an alternative to the silence activity.
5. **Home and Verdant Gorge:** install the part, launch the ship, fly through three rings in order, and return for the family payoff.

**Dialogue never advances on a timer.** Click, press **Enter** or **Space**, or press **A** on a controller for each line. Conversations pause movement and mission progress. Opening and cancelling a menu keeps the current line. Notifications such as collected items and settings changes remain brief status messages.

Press **M** or the controller's **Y / View** button to explore freely. Selecting a free destination suspends the episode; the mission console resumes the unfinished task. Free exploration remains available after completion.

## Free exploration

**The Cost of Being Someone has been replaced as the first mission.** Its sets, vehicles, characters, crowds, music and interactive activities now live in `src/playground/`. The old breakfast trigger, ordered itinerary, forced demonstrations, automatic scene chain and credits sequence have been removed. These free activities have no quest prerequisites. Old mission saves are ignored and left on disk. The separate Firmware Update adventure and its saves remain available.

Open `project.godot` in Godot 4.3 or newer and press **F5**, or run `godot --path .`. Development and headless checks use Godot 4.7.2. The game starts at home in Oakhaven. Press **M**, select a destination with the arrow keys, and press **Enter**. Every destination is available immediately, in any order. Select **Oakhaven** to return home. **M** also works during an activity, and **R** resets the current playground location.

| Destination | Retained activities and scenery |
| --- | --- |
| Applaudia | Drive the news van, broadcast near the hydrant, redirect the guards and traffic, and explore the parade square |
| Therapia-Prime | Explore the plaza and try the optional six-second silence activity |
| Humus-9 | Drive the beetle dumptruck, feed the moss-hog, break the glass dome and grow the flower garden |
| The Porch Without Mirrors | Draw on the chalk wall, play repeatable ring toss and use the jukebox |
| Twilight Driveway | Draw, play music and sit with the family by the milk crates |
| Open Road | Drive the pickup with the family, with an immediate exit and no forced ending |
| Oakwood High | Explore the school set and its characters |
| Garden Driveway | Explore the garden and its ant animation |

The garage **Launch** terminal also opens free exploration until the optional garage adventure unlocks its own flight chart. The shipyard still lets you customize all nine ship part slots.

## Controls

| Context | Controls |
| --- | --- |
| On foot | WASD moves, mouse looks, Shift runs, Space jumps, E interacts |
| Free exploration | M opens the destination list; arrows select; Enter travels; Escape or M closes the list |
| Playground activities | E starts an interaction; E or Escape leaves a vehicle or seated activity; R resets the location |
| News van and beetle dumptruck | W/S drives, A/D steers; Space broadcasts from the van |
| Chalk wall | E opens the wall; drag with the left mouse button; Enter or Escape returns |
| Ring toss | Mouse or WASD aims; Shift or right mouse focuses; Space throws; Escape returns |
| Pickup cruise | W/S drives, A/D steers; E or Escape exits immediately |
| Flight | W/S thrust and reverse, A/D steer, Space/Ctrl altitude, Shift boost |
| Combat and salvage | Left mouse fires, right mouse shields, F pulls nearby salvage |
| Optional flight chart | R opens the chart once the garage adventure unlocks it; M still opens free exploration |
| Settings | Esc pauses; V cycles VSync while paused; F3 toggles diagnostics; Q quits from pause |

## Controller and display settings

Xbox-style controllers work on foot, in vehicles, in flight, in dialogue, in menus and in the chalk activity. Keyboard and mouse remain available.

| Controller input | Action |
| --- | --- |
| Left stick | Move, steer and drive; navigate menus |
| Right stick | Look around, aim rings or move the chalk cursor |
| A | Jump or climb in flight; confirm and advance dialogue; broadcast or throw during the relevant activity |
| X | Interact, board or leave a vehicle |
| B | Back or leave the current activity |
| Y / View | Open locations |
| Start | Pause, including during an activity or conversation |
| RB | Run or boost |
| LB | Descend in flight |
| RT | Fire; accelerate a ground vehicle; draw chalk |
| LT | Shield or focus; reverse or brake a ground vehicle |
| Right-stick click | Pull nearby salvage in the optional flight adventure |
| D-pad | Navigate menus; Left / Up / Right answer during the silence activity |

**Fullscreen** is a clickable setting in the pause menu and can be selected with a controller. **Alt+Enter** also toggles it. The same menu exposes VSync, location reset, the unlocked optional flight chart and diagnostics, so these functions do not require a keyboard.

## Character and stability update

The six main characters have individual body proportions, hairstyles, eyes, noses, clothing and footwear. Alex wears a bomber jacket and backpack, Otto has a tool coat and goggles, Toby has a hoodie and high-tops, Maya wears overalls, Claire has a tailored cardigan, and Greg has a broad workshirt silhouette. Robots have articulated casings, and background crowds retain their shared mesh batches. Character meshes and facial expressions are cached and reused; each main actor uses eleven mesh surfaces. Elbows, knees, idle breathing, walking, running, jumping, speaking and seated poses share one compact procedural rig. Neutral, happy, worried and surprised expressions alter modeled eyes, brows and mouths. Staggered blinks and bounded gaze keep conversations animated; matching portraits use each character's own hairstyle, accessories and colors. Clean sewn clothing details avoid dotted intersecting contours, and support-point correction keeps shoes grounded while walking and running.

The camera stays above outdoor ground and follows the moving garage shutter. Blocked movement stops walking animation and footsteps; holding jump no longer repeatedly jumps on landing. Outfit and ship swaps remove the previous geometry immediately. Escape can pause a choice or ending screen and resume the same panel, and paused audio resumes with the game. Teleports reset inherited jumping velocity. Pickup passengers keep their seated poses and fit beneath the roof.

The retained garage adventure validates checkpoint data before restoring it, writes through a temporary file, retains the previous valid checkpoint, and recovers it if the primary save is damaged. Its existing save format remains supported.

## The optional garage adventure

The **Firmware Update** storyline starts at the covered robot inside the garage on the left. Connect Benny, go to the plaza, stop the VR goo and patch him. A neural reset station by the statue can restore the plaza once. Return to the garage and pull the cyan tools on the back-right shelf with **E**. Press **E** again to ride the lift, then follow the tunnel to Otto's log.

The first irreversible decision unlocks the flight chart. Find the resonators in Verdant Gorge, Polyp Mire and Scrap-Orbital Bazaar, then fly to the Unraveling Edge. Clear the patrol and press **E** near each anchor. **R** opens the chart at home or in flight once unlocked. Four decisions determine the house guests, local broadcasts, stability, suspicion and three possible endings. This adventure is independent of the free exploration destinations.

## Verification

Run from the project root.

```sh
godot --headless --path . --quit
godot --headless --path . --script tests/run.gd
```

The suite includes a complete new-episode journey, manual-dialogue and controller/settings checks, free destination selection, independent activity and exit/reset checks, held-key navigation, flight and vehicle routes, scene geometry counts, save corruption and recovery checks, camera and pause regressions, and character rig/cache/geometry contracts. Tests use disposable checkpoint paths and do not change player saves. The renderer is disabled in headless mode. Geometry instance counts are only a regression signal.

For visual review with a real rendering device, capture the cast from three angles and representative gameplay scenes. The output directory is optional; the default is `user://visual_review`.

```sh
godot --path . --resolution 1920x1080 --script tests/visual_review.gd -- /absolute/output-directory
```

For an on-device measurement run the following with a real display and a 1920×1080 window. The profiler leaves saves alone and reports the adapter, frame rate, 95th-percentile frame time and peak draw calls per sampled scene.

```sh
godot --path . --resolution 1920x1080 --script tests/profile.gd
```

The laptop target is a 12th-generation i5, Iris Xe and 16 GB RAM with VSync enabled, 60 FPS and fewer than 500 draws per frame. A measurement on that hardware is still required.

## Windows build

Install the Godot 4.7.2 Windows export template, create the `build` directory, then run:

```sh
godot --headless --path . --import
godot --headless --path . --export-release "Windows Desktop" build/Rift-Sprocket.exe
```

The result is a Windows x64 executable with embedded game data. It needs no separate `.pck` file. The export preset includes `*.json` and excludes the verification scripts and Markdown documentation. Generated builds stay outside version control.
