# MoonTextures

Place the contents of the generated `MoonTexturePack_1K_PBR.zip` here.
The folder is registered as an app-bundle resource by `project.yml`.

Each material uses three 1024x1024 PNG maps: albedo, normal approximation, and roughness.
The loader is `iOSApp/MoonTextureLibrary.swift`. Call
`MoonTextureLibrary.apply(to: geometry, named: "moon_aluminum_wall")`
from Moon scene construction after its geometry has been created.

Note: the repository currently has no dedicated playable Moon scene, so this commit adds
the PBR loader and resource target only; it does not claim that a Moon level is playable.
