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

## Optimization

I build and test on an old GeForce GT 730, a weak card with very little video memory, and also on a laptop. I want the game to run smoothly on weak hardware, so I measured first and only then changed things. This is what I did and why.

* **OpenGL Compatibility renderer.** The project used Forward+ and kept freezing on my card. Compatibility is lighter and works on more hardware, so I switched to it.
* **Smaller texture memory.** Character and plant animations are packed into large atlases, and the big ones now use VRAM compression (S3TC). At in game size the picture looks the same, but the card keeps them at about a quarter of the size. On the video memory monitor the cemetery road now sits around 640 MB, and without compression my estimate for it was about 1.6 GB. The price is a bigger build, about 834 MB instead of 424 MB. I chose that on purpose, because a bigger download is better than a game that stutters.
* **Loading screen warm up.** After a scene change the loading screen stays up while every texture and material of the new scene is drawn once off screen. That makes the card upload textures and compile shaders behind the loader instead of when you walk into an area. After loading, 300 frames ran at 59 to 60 FPS with a worst frame of 20 ms.
* **Enemy frames prepared behind the loader.** Bosses and cave enemies have big animation sets, and preparing them on the first approach froze the game for about two seconds. Now it happens during loading on every path, also when you start from the main menu. The first frames near them went from 1.6 to 2.5 seconds down to about 170 ms. The price is a loader that is around six seconds longer on that path.
* **Baked lift art.** Each wooden lift built its layers while loading, about 650 ms per lift. The result is now saved as images and loads in a fraction of a millisecond.
* **Baked cave stone background.** The rock behind the whole cave was drawn by a shader every frame and took about half of the GPU time. It is now pre rendered into tiles. GPU time per frame went from 7.9 to 2.7 ms in the mossy cave and from 6.3 to 1.6 ms in the deep cave.
* **A baked glow instead of two big lights at the road elevator.** The two lights cost over 5 ms there. One pre rendered glow sprite looks almost the same, and GPU time went from 12.7 to about 7.4 ms.

All numbers come from my own measurements on the GT 730 at 1366 by 768. I have not checked every change by hand on the laptop yet. One problem is still open. Entering the cemetery road blocks the main thread for about two seconds behind the loader, so the loading animation freezes for a moment.
## Still to do

* The Dark Citadel and the main boss
* The final boss in the cemetery and the smaller bosses under it
* A storyteller and seller who opens the game with dialogue, and upgrades that you buy with points from bosses and crates
* Puzzles in the caves, for example lighting lamps in the right order
* More areas, more enemies, and more sound and music

## Plan

I work through one plan at a time, one day after another, and update this list as I go.

* **Day 1, gameplay bugs.** Fix the bugs on the stairs. Connect the black outline pieces into one continuous shape, because right now the character gets stopped while moving along it.
* **Day 2, other tasks.** To be decided and added here once day 1 is done.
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