---
name: silent-city
description: Make requested Godot gameplay, scene, UI, and artwork changes in the Silent City project while preserving its established art direction and project constraints. Use only for Silent City work.
---

# Silent City project skill

## Start with the canonical project

- Work only in `D:\Godot Games\silent-city-steam`. Verify the current directory and `git rev-parse --show-toplevel` resolve to that exact directory before project operations. Never use a `.codex\worktrees` copy.
- Read [AGENTS.md](../../../AGENTS.md) and the relevant recent entries in [PROGRESS.md](../../../PROGRESS.md). The project has `PROGRESS.md`, not `process.md`.
- Check Git status before editing and preserve pre-existing changes. Read only the files needed for the request, using targeted searches.
- Complete only the requested task. Ask one concise clarification when scope is ambiguous. Do not add features, redesign systems, fix unrelated issues, install dependencies, delete files, or run destructive commands without the required user approval.

## Navigate the Godot project

- Treat [project.godot](../../../project.godot) and the current scene/script contents as the authority for runtime configuration; progress notes contain historical and superseded settings.
- Verified baseline when this skill was created: Godot 4.7, GDScript, OpenGL Compatibility, physics interpolation, and GodotSteam. The entry scene is `Scenes/MainMenu.tscn`. Do not switch rendering backends as an incidental fix.
- The outdoor story area is `Scenes/OuterGraveyardMoonlit.tscn`; the underground cave is `Scenes/cemetery_road.tscn`. Trace their referenced scripts/resources before changing shared behavior.
- Shared water lives in `Scenes/Environment/SeaWater.tscn` and `Scripts/Environment/sea_water.gd`. UI styling is centralized in `Scripts/Menus/purchased_ui_theme.gd`; runtime HUD behavior is in `Scripts/runtime_hud.gd`. Reuse the existing implementation when relevant.
- Keep art-only changes independent of collision, routes, movement, camera, water behavior, and interaction logic unless those changes are explicitly requested. Preserve node ownership/editability and resource references when editing scenes or TileSets.

## Match the established art

Inspect the affected scene's currently referenced artwork and a current gameplay-camera view before deciding how to match it. The project combines different asset families; do not force every family into one rendering style.

- **Outdoor village:** stylized side-view 2D artwork with strong dark contours, stepped shading, blue roofs, stone/plaster walls, brown timber, vegetation, and warm yellow windows/lamps. Use `Resources/Second_prompt/background_assets/house_01_2d_roof_redrawn.png` and the outdoor scene's other active textures as concrete references. Preserve contour weight and clean transparent silhouettes; avoid doubled black halos.
- **Cave:** the current Crystal Caves artwork uses navy/blue-violet depths, layered upright rock/tree silhouettes, native blue-violet terrain/props, and bright cyan crystal accents. References are `Sprites/Crystal Caves/PNG/Background`, its `Environment` assets, and `Resources/Levels/crystal_cave_tileset.tres`. Older warm-stone and Moss Map entries describe earlier revisions, not a request to restore them.
- Cave background PNG layers currently span the cave once in world space and clamp at their edges. Preserve that composition when making local changes; inspect existing texture/shader settings before adjusting scale or repetition.
- **Characters:** use the active Ash, Stone, and Ice Golem resources. Ash's polished animations are under `Characters/Active_Players/Ash_Golem/Polished`. For requested animation edits, retain design, proportions, consistent single contours, transparency, frame alignment, clip durations, loops, and existing animation events unless asked otherwise.
- **UI:** reuse purchased `Resources/UI/RetroPaid` and `Resources/UI/Freebuttons` assets and the shared theme. The current direction is brown framed panels/buttons with cream text, matching character cards and HUD elements, blue power accents, and a parchment exploration map. Historical Hollow Knight-inspired menu notes do not override the current purchased UI.
- Match the affected asset's pixel density, filtering, proportions, outline treatment, and shading. Maintain readable separation between scenery, characters, walkable surfaces, hazards, and interaction prompts.
- Prefer existing approved textures and materials. Preserve original source artwork and purchased sheets when producing requested variants; use existing atlas/nine-slice conventions where applicable.
- Never turn off or disable the existing Godot scene while working on artwork. Review changes in the game's actual camera framing; old screenshots under `tmp` may show superseded content.

## Respect the partial story direction

- The starting area should be less dark than the gothic village draft while retaining the established art style.
- Lifts provide upper and lower routes toward the cemetery; the routes eventually reconnect and lead to the cemetery and its final boss.
- This is a partial outline. Do not invent the remaining story, encounters, rooms, or bosses. Planning documents and diagrams are references, not implementation authorization.
- Weather remains fixed to Tbilisi during development. Player-local weather is deferred until Steam release preparation; do not implement it incidentally.

## Verify and finish the requested work

- Follow local GDScript and scene conventions and make the smallest relevant edits. Keep shared-resource changes scoped to their intended consumers.
- Choose checks that demonstrate the requested behavior. For gameplay, exercise the affected interaction or route; for visuals, render with the existing Godot setup and inspect the affected view. Use OpenGL Compatibility as configured. Do not run broad suites for a documentation-only edit.
- Avoid overwriting save slots during checks. Distinguish scene/resource loading, actual gameplay checks, rendered visual review, and exported-build testing in reports; one does not establish the others.
- Existing notes mention shutdown resource leaks and intermittent GodotSteam/editor import warnings. Report observed failures accurately; do not fix unrelated warnings or assume all new errors are pre-existing.
- Check the diff for unintended changes. Update `PROGRESS.md` concisely after a meaningful completed task with verified results, material decisions, and unresolved limits. Do not repeat obsolete history as current status.
- Export builds, commit, push, or publish only when requested. A source change does not mean the Windows executable was rebuilt.
- Report completion in 1–3 concise sentences and wait for the user's next task.
