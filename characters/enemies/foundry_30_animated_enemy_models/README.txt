FOUNDRY ENEMIES — ANIMATED MODEL PACK

30 GLB files, 240 named animation clips. 20 ground enemies, 10 flying enemies. Every enemy has an individual stagger reaction; only the 20 ground enemies include Grapple_Drag. Flying units have aerial recovery poses instead.

IMPORT
Blender: File > Import > glTF 2.0 (.glb/.gltf), choose an enemy. Inspect the imported object animations in the Dope Sheet / Action Editor or NLA Editor. The files use baked object/component TRS animation tracks, plus morph targets for a few deforming plates, not a single skeletal armature. Engine importers must support animated scene nodes and morph targets. Use named glTF animation clips in a game engine. Forward is +Z, Y up, dimensions in meters (0.024 m per lab unit).

ANIMATION
Idle, walk/run or slow/fast flight, primary, optional secondary, dash, stagger and shutdown. Ground units have a grapple drag clip. Beam Surveyor also has a retrieval clip. Blade Halo has passive rotation. Attack names reflect the current combat lab. Ground drag is a non-stepping braced reaction; gameplay code must supply external pull displacement. The assets are in-place: code supplies travel, facing changes, bomb release/projectiles, weapon effects, damage, collision, shield destruction and the Tesla link behavior. The GLB contains the physical model and baked poses only; the HTML contains combat logic and effects. Chain Lash link poses and grappling cable motion are baked; the exported grapple uses a simple continuous cable rather than the HTML segmented cable, and temporary whip glow is omitted. Idle/locomotion and reaction clips are adapted with enemy-specific poses and cadence, using shared interpolation and IK. These are the existing low-poly prototype designs, not new hand-painted assets.

manifest.json lists the model files, animations, durations, reaction descriptions, group and ground-drag permission. No flying unit should enter a ground grapple-drag state.
