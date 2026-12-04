# Silent City: WIP art reference

## Evidence and capture status

Retry on 2026-11-13 at the user's request: Computer Use found the existing builds/SilentCity.exe window (Silent-City-steam (DEBUG)) and attempted activation/capture. The first capture returned `FrameArrived timed out: timed out waiting on channel`; after refreshing window selection, the single retry returned `window capture timed out: timed out waiting on channel`. No movement input was sent in this retry, no gameplay frame was visible, and character movement remains unverified. The game and Godot editor were left open.

This reference records inspected project artwork and user-supplied screenshots. It is not a report of playing the Windows build. On 2026-11-13, desktop control connected successfully and launched `builds/SilentCity.exe`, exposing a `Silent-City-steam (DEBUG)` window. Capturing that window repeatedly failed with `FrameArrived timed out` / `window capture timed out`; accessibility exposed only a `Godot Engine` window with no menu controls. The process reported responding, and the runtime log recorded Godot 4.7.1 and OpenGL Compatibility on NVIDIA GeForce GT 730. Those facts do not establish that startup completed. No gameplay was observed and no new gameplay screenshots were captured. The launched process was left running; the existing editor was preserved.

The source project and exported build may differ: recent PROGRESS.md entries explicitly record cave artwork changes without rebuilding the EXE. Check the running build before treating source artwork as its current appearance.

## Outdoor gameplay: user-supplied running-game capture

![Outdoor gameplay with Ash, village buildings, HUD, and exploration map](output/art_style_reference/outdoor_gameplay_user_capture.png)

This is the user's actual gameplay screenshot supplied on 2026-11-13, not an assistant-captured frame. It confirms that the game reaches outdoor gameplay. In a later desktop-control attempt, the active DEBUG window was found and a Right-arrow input was sent, but every live screenshot request timed out. Movement, jumping, and travel to other areas could not be verified.

Visual observations from this capture:

- **Overall look:** a side-view fantasy platformer combining outlined, pixel-textured village scenery with a more smoothly shaded, large-headed golem character. Match the relevant asset family rather than calling the entire image uniform pixel art.
- **Palette and mood:** muted blue-grey/purple sky and clouds, dark teal tree canopies, deep blue roofs, grey walls, brown timber and soil. Yellow window panes and Ash's orange eye/body accents provide small warm focal points. Preserve readability within the subdued lighting.
- **Architecture:** strong near-black contours, simple pitched roofs, visible timber framing and balconies, stone stairs, chimney forms, and pointed fence posts. Houses and fences overlap behind the player, establishing a consistent side-on village scale.
- **Terrain:** a readable horizontal grass/stone rim above a substantial dirt cross-section with sparse embedded stones. Keep surface edges aligned with the playable floor and preserve the established texture proportions.
- **Vegetation:** trees use rounded, clustered leaf masses with restrained highlights; shrubs form a lower border against fences and buildings. Avoid adding foliage detail that competes with the character silhouette.
- **Character:** Ash has a rounded charcoal head, orange eyes, angular dark limbs and warm glowing details, with a strong dark outline. Preserve its proportions and separation from the similarly dark scenery.
- **HUD:** two slim framed bars and bright red pixel hearts sit at the upper left. A large torn-edge parchment exploration map occupies the lower right, with an `Explored` heading and sparse ink route marks. Maintain the contrast between parchment, ink, and the dark world.

These are references for matching the current WIP, not authorization to redesign it. This single image does not establish animation quality, parallax behavior, traversal, combat, or the appearance of unvisited areas.

## User-supplied cave editor screenshot

![User-supplied cemetery_road editor overview](output/art_style_reference/cave_editor_user_reference.png)

The screenshot shows `cemetery_road.tscn` in Godot at 5.73% editor zoom. Its side-view layout has an upper passage, a lower passage, vertical ladder connections, and a predominantly deep-blue cave composition with small cyan accents. This overview establishes broad composition; it cannot establish detail quality or readability at gameplay zoom. Selection outlines and editor gizmos are not game art.

## Inspected visual references

### Outdoor architecture

![Existing village house source artwork](Resources/Second_prompt/background_assets/house_01_2d_roof_redrawn.png)

The inspected house has a strong dark silhouette, blue pitched roofing, brown timber, pale masonry/plaster, stepped shading, green shrubs, and warm yellow windows. Keep outlines clean and consistent, preserve transparent edges, and match the neighboring assets' scale and filtering when extending this family of artwork.

### Cave depth and palette

![Existing Crystal Caves background source artwork](Sprites/Crystal%20Caves/PNG/Background/Crystal_Caves_Forest_2D_Platformer_Tileset_Background%20-%20Layer%2000.png)

This source layer uses navy and blue-violet silhouettes, simplified angular rocks, upright tree forms, and broad diagonal light shafts. The current source scene references the Crystal Caves family with cyan crystals and layered depth. Keep decorative depth subordinate to playable surfaces and character silhouettes. Inspect the current scene when matching a particular prop; this background layer alone does not define every asset's rendering style.

### Characters and UI: source references pending live review

- Active Ash, Stone, and Ice Golem resources define character appearance. Ash's polished frames live under `Characters/Active_Players/Ash_Golem/Polished`; preserve proportions, contour consistency, animation alignment, transparency, and timing during requested edits.
- The current source UI uses purchased brown frames/buttons and cream labels through `Scripts/Menus/purchased_ui_theme.gd`, with sheets in `Resources/UI/RetroPaid` and `Resources/UI/Freebuttons`. Confirm their appearance in the EXE before adding live screenshots here.

## Direction to preserve

- Match each affected asset family rather than forcing the entire game into a newly invented style.
- Preserve separation between the player, walkable surfaces, hazards, decorative scenery, and interaction prompts.
- Keep the starting area less dark than the rejected gothic village draft, as directed in AGENTS.md.
- Keep the existing Godot scene enabled while working on artwork. Artwork changes do not authorize collision, route, movement, camera, or story changes.
- The lift routes and cemetery destination remain a partial story outline; do not invent the remaining story from this reference.

## Export supplied for future play session

![User-supplied Windows build folder](output/art_style_reference/build_folder_user_reference.png)

The screenshot identifies `builds/SilentCity.exe` alongside its PCK and DLLs. It documents the intended launch target, not a successful launch.

Once desktop control connects, launch that EXE, explore the available route visibly, and add actual captures of the main menu, selected character, outdoor gameplay, lift, and cave where reachable. Record only locations actually visited and distinguish the exported build from the source scene.
