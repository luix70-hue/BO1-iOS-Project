# Kino external assets

The linked folder can contain:

```
NightShiftImport/
  maps/       # OBJ, DAE or USDZ models
  textures/   # PNG, JPG, JPEG, TIF or TIFF images
  placements.json  # optional model transforms
```

`placements.json` is optional. Model names must match the imported filename, including extension. Positions are clamped to the prototype theater bounds; rotations are radians; scale is clamped to a safe range.

```json
{
  "placements": [
    {
      "model": "theater_prop.obj",
      "position": [-2.0, 0.0, -4.0],
      "rotation": [0.0, 1.5708, 0.0],
      "scale": 1.0
    }
  ]
}
```

Without a matching entry, imported models are arranged in a simple grid. Textures are associated by material name. Supported suffixes are `_albedo`, `_diffuse`, `_color`, `_basecolor`, `_base_color` (diffuse); `_normal` / `_normalmap`; `_roughness` / `_rough`; and `_metallic` / `_metalness` / `_metal`.

Call of Duty `.ff` and `.ipak` files are only inventoried by the current app; this loader does not decode their proprietary contents.

## Mobile loading limits

The current importer applies conservative source-file budgets: up to 12 models (64 MiB each, 192 MiB combined), 20,000 scene nodes per imported model, and up to 48 textures (12 MiB each, 48 MiB combined). Files outside these limits are skipped and included in the skipped counters. These limits reduce input pressure but do not guarantee peak decoded-memory usage, since image and geometry decoding can expand data in memory.
