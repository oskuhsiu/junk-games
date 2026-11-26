---
name: procedural-game-models
description: Build and revise procedural 3D game assets from a design brief with Three.js. Use for a reusable model recipe, engine-ready mesh export, multi-view PNG, or interactive inspection of a generated asset.
---

# Procedural game models

## Shape the asset for play

Set the dimensions, placement or mounting point, gameplay camera, and parts that need independent motion. Derive missing dimensions from the game when possible. A puzzle socket must fit its piece, a parkour platform needs a readable landing edge, and a vehicle accessory needs a mounting face and clearance.

Block out the silhouette at play distance. Put detail where it explains use or construction. An extruded profile gives a hook a continuous outline, a lathed section suits a wheel, and a swept tube follows a bent pipe. Use indexed triangles when the outline needs direct control. Share repeated geometry and materials, and spend the triangle budget where it changes the outline.

## Write the recipe

Put the editable `.mjs` recipe with the project's asset sources. The CLI imports it as ordinary Node.js code, so run trusted local recipes. Define `export default function ({ THREE, random, params })` and return a Three.js `Object3D` such as a `Group` or `Mesh`.

- Use the supplied `THREE` namespace. The same recipe can live outside the skill directory.
- Work in meters with +Y up. Place the root at the placement or attachment point. Give moving parts and sockets unique, stable node names. Position each pivot at its joint and offset its child geometry in local coordinates.
- Read design controls from `params`, the JSON object supplied on the command line. Define defaults and valid ranges in the recipe. Route variation through the supplied `random()`, which returns a seeded value in `[0, 1)`. Keep dimensions and attachment points fixed where play depends on them.
- For GLB or glTF, build triangle meshes with untextured `MeshStandardMaterial`, `MeshPhysicalMaterial`, or `MeshBasicMaterial`. Material and vertex colors carry through export. Keep cameras and lights in the scene that uses the model.
- For moving parts, add native `AnimationClip` objects to `root.animations`. Bind linear or stepped position, quaternion, or scale tracks to their pivot, such as `ScreenHinge.quaternion`. Use matching end poses for a loop.

[The ore sorter recipe](assets/ore-sorter.mjs) is a complete example. Its `width` sets the outside width of the screen tray in meters, from 1.4 to 2.4 inclusive, with a default of 1.8. The seed varies the ore. The `SiftCycle` clip rocks `ScreenHinge`, turns the eccentric wheel, and compresses the front dampers.

## Export and inspect

Run the tools from the directory containing this skill. This example installs the pinned dependencies, copies the recipe into a temporary asset directory, and writes all outputs there.

```sh
npm ci
out_dir="$(mktemp -d)"
cp assets/ore-sorter.mjs "$out_dir/ore-sorter.mjs"
node scripts/model.mjs "$out_dir/ore-sorter.mjs" "$out_dir/ore-sorter.glb" --seed quarry-12 --params '{"width":2}' --max-triangles 2500
node scripts/preview.mjs "$out_dir/ore-sorter.glb" "$out_dir/ore-sorter.png" --views iso,front,side,top --size 256
```

Choose the output extension for the consumer. GLB packages the hierarchy, materials, and animation clips for Godot or a web loader. glTF exposes those data as JSON. OBJ writes static world-space geometry without a material library. STL writes a static triangle surface and leaves the unit convention to the importer.

Inspect the PNG made from the exported file. By default it shows the rest pose in four 256-pixel views. Front looks from +Z, side from +X, and top from +Y. Check the footprint, gaps between parts, and silhouette at the intended size. For moving or mountable assets, open the URL printed by the local viewer and check the joint or socket from another angle. Add `--port N` when a particular port is needed.

```sh
node scripts/view.mjs "$out_dir/ore-sorter.glb"
```

Verify a requested budget with `--max-triangles`. If the asset must work in a specific game, import the export there and exercise its placement or clip at game scale. Deliver the requested file paths and the recipe, seed, and parameters needed to reproduce them. Report which artifact or engine you inspected.

## Enable the skill in a fresh checkout

From the repository root, link the versioned skill into the local Codex skills directory.

```sh
mkdir -p .agents/skills
test -e .agents/skills/procedural-game-models || ln -s ../../skills/procedural-game-models .agents/skills/procedural-game-models
```
