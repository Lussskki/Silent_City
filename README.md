# Silent City

A 2D action platformer made with Godot, heading for Steam. You play one of three stone guardians who protect Silent City, and you fight with your fists and feet instead of magic.

The game is still in development. This page shows what works today and what I plan to build next.

![Main menu](docs/screenshots/menu.png)

## The idea

The city is guarded by three golems, the Stone Golem, the Ice Golem and the Ash Golem. You pick one and play the whole game with it. Each golem has its own strengths, and you make that golem stronger as you go instead of unlocking new powers.

The way through the city is one long path that is tangled on purpose, so you explore, grow stronger and only then face what waits at the end. You can run straight to the last boss, but you will not survive it without the upgrades.

Exploring and growing your character are the heart of the game. I like the feel of Hollow Knight, but I am not trying to copy it.

## Screenshots

| Outer Graveyard | Lamp and graves |
| --- | --- |
| ![Outer Graveyard manor](docs/screenshots/outer_graveyard_manor.png) | ![Lamp and graves](docs/screenshots/outer_graveyard_lamp.png) |

| Bridge over the waterfall | Cemetery hill |
| --- | --- |
| ![Bridge over the waterfall](docs/screenshots/outer_graveyard_bridge.png) | ![Cemetery hill and lift](docs/screenshots/cemetery_lift_hill.png) |

| Cemetery crypt | Cave lift |
| --- | --- |
| ![Cemetery crypt](docs/screenshots/cemetery_crypt.png) | ![Cave lift arrival](docs/screenshots/cave_lift_arrival.png) |

| Cave waterfall | Save place in the cave |
| --- | --- |
| ![Cave waterfall](docs/screenshots/cave_waterfall.png) | ![Save place in the cave](docs/screenshots/cave_save_place.png) |

## What is done so far

* Main menu with three save slots and a profile screen
* All three golems are playable
* Outer Graveyard, the opening area with a manor, lamps, graves and a sagging bridge over a waterfall
* Cemetery level, a long night road with hills, a lookout, a crypt, a stone gate and a lift down into the caves
* Cave network under the cemetery road with tunnels, ladders, lifts, waterfalls, crystals, moss and ice
* Lamp save places in the caves
* Optional bosses (a Skeleton Crusader and a Minotaur) and tougher enemies in the caves
* A map that fills in as you explore, with markers for enemies
* Lifts that go straight to a loading screen, with the next scene prepared while it loads so the game stays smooth
* Keyboard and controller prompts
* Steam support through GodotSteam
* An early online mode with chat

## Still to do

* The Dark Citadel and the main boss
* The final boss in the cemetery and the smaller bosses under it
* A storyteller and seller who opens the game with dialogue, and upgrades that you buy with points from bosses and crates
* Puzzles in the caves, for example lighting lamps in the right order
* More areas, more enemies, and more sound and music

## Made with

* Godot 4.7 and GDScript
* OpenGL Compatibility renderer
* GodotSteam
* A small native C++ extension called menu_optimizer

## Running the project

Install Godot 4.7, open the project folder and press play. The main scene is the main menu. Steam features need the Steam client to be running, and `steam_appid.txt` holds a test app id. Windows is the main target.

## Project notes

* `PROGRESS.md` is the running log of what changed and what was checked
* `ART_STYLE.md` describes the art direction

## Art and credits

Some of the art comes from purchased asset packs, for example Moss Map. Those files stay under their own licenses and should not be reused outside this project.