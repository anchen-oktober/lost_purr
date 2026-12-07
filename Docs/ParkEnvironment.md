# Park environment

`Scenes/Levels/Park.tscn` references the baked `ParkLandscape.tscn` and `ParkPlanting.tscn` scenes. Terrain, water, benches, zone markers, trees, bushes, grass and leaf MultiMeshes are stored in those scenes and are not generated during play.

The terrain shader blends the project's forest floor, leaf litter and gravel textures using terrain vertex colors and the saved `ParkRoadMask.res`. The path meshes under `Paths` retain the route geometry and are hidden because the road mask paints the same network directly onto the terrain. Regenerate the mask after changing route geometry in the authoring script; simply moving a hidden path mesh does not repaint the terrain.

`Scripts/Tools/build_park_environment.gd` is the deterministic authoring script. It replaces both environment scenes and the road mask, so save custom edits before regenerating. Run `godot --headless --path . --script res://Scripts/Tools/build_park_environment.gd` from the project root and reload the scenes in the editor afterwards. MultiMesh buffers are explicitly saved so that rendering does not depend on runtime generation.

Run `godot --headless --path . --script res://Scripts/Tests/park_environment_validation.gd` to sample the ground and obstacles along path centerlines, estimate slope, and check that the path sections join. This is not a replacement for an in-game playthrough or artistic review.
