IRON — ENEMY SALVAGE ASSET PACK

164 individual static GLB assets from all 30 current enemies.
{'equipment': 37, 'limbs': 102, 'armed_arms': 19, 'salvage': 6}

Each numbered folder corresponds to the original enemy roster.
equipment/ = separate weapons, defense panels and special cores
limbs/ = original head, arm and leg assemblies (where present)
armed_arms/ = selected original weapon + arm assembly, not a newly designed replacement
salvage/ = flying wing assemblies with unassigned mount slots

Import a GLB using Blender File > Import > glTF 2.0. Original donor scale, materials and geometry are retained. Pivots are at the donor attachment point (grip, shoulder, hip, neck, or assembly center). Axes: +Y up, +Z donor forward. No rescaling or arbitrary recentering. Original idle pose is retained; fit/alignment to the player is not automatic.

The models are static item meshes, not new animated enemy characters. These do not contain animation tracks, collision, loot logic, joint constraints, or equip/attack code. The latest combat lab already defines how enemy attacks behave; player-compatible adaptations, mount conflicts, animation and stats must be set in your game. The whip retains the donor's relaxed chain geometry, tripod laser is folded, and the Eye Beacon's eyes are closed. Flying wings are salvage assemblies only; they do not grant flight or substitute for player legs.

The list is a proposed visual drop catalog, since exact drop assignments and rates for this 30-enemy roster were not finalized. No duplicate identical twin weapons within a donor are exported. Donor limb variants are intentionally preserved even where silhouettes are very similar. See manifest.json for per-asset original source, provisional slot, pivot, bounds and geometry counts.
