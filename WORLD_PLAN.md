# GENESIS | World plan and transition audit

## What stays

The 13 scenes, GD scripts, model and texture inventories, shaders, build tools and tests form one offline Godot project. MainGame displays a retro SubViewport with a separate HUD. Keep the menu, input, player, vitals, weapons, enemy FSM, chapter quest IDs, NPC conversations, world flags, audio, Sculta and character pipelines. Extend the existing Interactable ray, ItemDatabase stacks and journal. Keep the original Tab recipes and stores usable in old saves. Science progression has its own evidence checks so purchased goods alone cannot complete it.

OvergrowthWorld currently builds a 210 m square at startup, then scatters MultiMeshes, spawns the chapter and bakes navigation. Its local cliff formula grows without bound and the facility check uses only Z. Neither can be extrapolated across a continent. Retain this authored tile and its navmesh. Feather its perimeter into a seeded regional height field and bound interior detection. SaveSystem already writes temporary files, backups and JSON, but only knows authored flags, player data and NPC relationships. Extend with a versioned sparse world section. Never save render nodes or regenerate collected resources by reloading a chunk.

## Geography contract

Use metres, +X east, -Z north. Logical origin is the containment exit area. A 47 by 47 lattice of 210 m cells centred on (0,-95) spans 9.87 km per side. The centre is the permanent authored cell. Store signed integer cell coordinates, a world seed and generator version. Surface tiles share global samples. The atlas is a set of coarse elevations and land-use reservations. Named locations below outside the chapter are proposals.

| Region | Catchment and landmark | Expedition purpose |
|---|---|---|
| Overgrowth | Central forest valley, west tributaries, Halo, Vault 04, Haven and a northern saddle | Floodplain clay, fibres and seed, research shelter, first farm |
| Rustlands | East plateau and eroded freight cut, proposed foundry town | Exposed seams, salvage, rail access and contaminated basins |
| Drowned City | Southern estuary and offshore shelves, proposed tide station | Marine deposits, electrical archives, flooding and boat access |
| Silent Peaks | Northern divide and western spurs, proposed cable village | Headwaters, caves, cold exposure, crystals and precision tools |
| Origin | Northeast caldera beyond the divide, proposed archive enclave | Isolated research core, unusual materials and restoration choices |

Drain the northern highlands through converging valleys toward the southern shelf. Use elevation and distance to the main channel to reserve wetland and fertile terraces. Reserve the industrial high ground for rail and ore, keep settlements outside inundation and mark authored exclusion polygons before scatter. Before adding rivers to a catchment, solve fill and flow accumulation on the coarse lattice, enforce decreasing water levels and validate bank cross sections. Route roads along contours, place bridges only at surveyed crossings and connect large cave interiors through paired entrances. Keep central stream and ruins handcrafted.

## Runtime and persistence boundaries

Use bounded rings. Workers own only numeric arrays, seeded noise and local random state. The main thread accepts current requests, installs terrain, collision and vegetation and retires stale cells. Keep collision ahead of the player and prepare the destination before restoring remote saves. Use the same samples for geometry, ecological tests and surface contacts. Measure precision before considering rebasing. Keep AI on the authored navigation island until an expansion needs cross-cell travel. Future corridors need edge-matched walkable borders, blocker updates and asynchronous local bakes before admitting agents.

Author stable IDs for unique story encounters. Generated IDs combine cell, system and stable slot, independent of load order. Store only mutations, with elapsed game time for regrowth and crop maturity. Time stops in pause. Later worker assignments, inventories and jobs belong to the settlement, not individual animated NPCs. Nearby actors can animate, medium range can tick coarsely, remote production should reconcile elapsed time against finite stocks. Future power islands carry capacity, demand and priorities. Never update every conveyor item as a physics body.

## Evidence and inventions

Resource records describe collection, source, storage and renewal. Discovery records link observed evidence, experiment outcomes, explanations and prerequisites to recipes. Validate dependencies before consuming inputs. Keep research, placement and presentation separate. Derive availability at use time, including proximity to deployed equipment. Persist outcomes and placement transforms. Extend replayable Echo observations and specialist handoffs rather than branching on player level. Keep the first demonstration small enough to audit from a fresh save.
