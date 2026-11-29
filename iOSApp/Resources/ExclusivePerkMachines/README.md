# Exclusive perk machine prefabs

This folder's Swift source provides reusable SceneKit props for:
- Stamin-Up (amber/orange)
- PhD Flopper (blue/purple)
- Deadshot Daiquiri (charcoal/black)
- Mule Kick (green with red/ivory accents)

Use `ExclusivePerkMachineAssets.make(_:) ` for a single cabinet or
`install(_:in:positions:)` to place selected cabinets in a map scene.
These are procedural original props, not extracted game textures. The prefab
library does not by itself add these perks to Kino; map-specific spawn placement
should only be enabled on maps where each perk is available.
