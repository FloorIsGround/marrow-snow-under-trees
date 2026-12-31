# Snow Under Trees for Marrow

An unofficial server-side port inspired by [bl4ckscor3’s Snow Under Trees](https://www.curseforge.com/minecraft/mc-mods/snow-under-trees). Snowy forests get a single layer of vanilla snow in the gaps beneath their leaves. New terrain gets snow during generation. On existing terrain, the next snowfall can fill bare ground, including a spot someone just shoveled.

Built for **Minecraft Java 26.4.1**, [Marrow 0.3.25](https://github.com/MarrowMC/marrow/releases/tag/v0.3.25) and [Blood 0.0.26](https://github.com/anomalyco/blood/releases/tag/v0.0.26). The mod ID is `snow-under-trees`. It runs on dedicated and integrated servers. It adds no blocks, textures, menus or runtime dependencies beyond Marrow.

<!-- release-gallery -->
![Snow covers the ground directly beneath both spruce canopies.](docs/media/canopy.png)

[Download 0.1.2](https://github.com/FloorIsGround/marrow-snow-under-trees/releases/tag/v0.1.2) · Server or single-player host · [Release checks](release/README.md)

<details>
<summary>More gameplay screenshots</summary>

![Snowfall in a spruce grove with low branches.](docs/media/snowing.png)

Snowfall in a spruce grove with low branches.

![The same grove before the storm.](docs/media/bare.png)

The same grove before the storm.

</details>

<!-- /release-gallery -->

## Multiplayer

Install the mod on the server for multiplayer. It can also stay in a client pack used for both single-player and multiplayer. Version 0.1.1 skips server watch registration and configuration changes on remote connections. Marrow 0.3.25 can send the world-load callback to clients that carry a server-only package.

## Build and use

With the matching Marrow SDK and Blood toolchain active, run these commands at the root of a clean checkout.

```sh
export MARROW_SDK="$(marrow sdk path)"
marrow check . --sandbox --strict-wiring --blood
marrow test . --sdk "$MARROW_SDK"
marrow fuse . --compile --release --sandbox --sdk "$MARROW_SDK" -o ../snow-under-trees.clot
marrow inspect ../snow-under-trees.clot
```

Use the compiled pack in the [Marrow server setup](https://github.com/MarrowMC/marrow/blob/v0.3.25/site/content/docs/quickstart.md#dedicated-server). For a pack with multiple mods, put the unpacked checkout beside your other source mods and fuse the parent directory. Compile for the host platform. To make a separate source archive, run `marrow pack . -o ../packages`.

## Configuration

The server writes missing defaults to `config/snow-under-trees.bcfg` at world load.

```ini
enable_biome_feature = true
enable_when_snowing = true
filtered_biomes = []
```

| Setting | Effect |
| --- | --- |
| `enable_biome_feature` | Places snow once when a newly generated chunk becomes available. Reopening a saved chunk leaves it alone. |
| `enable_when_snowing` | Allows new snow beneath leaves during storms in loaded, ticking chunks. |
| `filtered_biomes` | Excludes the listed biome IDs from both paths. Vanilla weather continues normally. |

For example, `filtered_biomes = [minecraft:snowy_taiga, example:frosted_grove]` excludes two biomes. Quoted IDs and plain comma-separated lists also work. Use full lowercase IDs. An invalid list pauses both placement paths and logs a warning. Restart the world after editing. The mod also listens for Marrow’s config reload event.

## Placement rules

- The top motion-blocking surface must be in the `minecraft:leaves` block tag. A second heightmap that ignores leaves finds the first support below the canopy. A solid roof blocks the path to the floor. Player-placed leaves count, and a roof below leaves can itself support snow.
- The target must be air, have block light below 10, and have a local biome climate that produces snow. Plants, water, carpet, builds and existing snow layers stay in place. Breaking leaves or changing a setting does not remove existing snow.
- Generation uses the support’s upward sturdiness and Minecraft’s snow support and denial tags. It sets the vanilla `snowy` property on grass blocks, podzol and mycelium. During weather the live host checks whether the snow block can survive.
- When vanilla places snow above a canopy, the mod checks the same column underneath. Once the canopy reaches the snow accumulation limit, a random tick on its snow can trigger another check during snowfall. This lets cleared ground fill back in. Setting `minecraft:max_snow_accumulation_height` to zero stops weather accumulation.

There is no per-tick world scan, delayed work, forced chunk load or catch-up after a freeze. A step can produce only the events from that step. The mod subscribes to existing generation, precipitation and snow random-tick events, so it needs no simulation scheduler.

## Scope and differences

This is an independent behavioral implementation of the Forge edition. It targets the documented generation and weather behavior and the three configuration keys above. It has no dependency on Forge or the separate Fabric fork.

The ground receives at most one layer. The mod leaves deeper snow unchanged. [Stitched Snow](https://github.com/G9Pedro/marrow-stitchedsnow) handles snow depth and drifts near walls. Compatibility with other mods that change snow, heightmaps or block tags depends on their rules.

The random-tick path samples about one in three eligible snow ticks. This approximates the default weather opportunity rate under already covered canopies. Exact timing depends on random tick speed and the host’s events. Custom supports with dynamic collision shapes may differ at generation because that path uses static registry facts. See [verification and limits](https://github.com/FloorIsGround/marrow-snow-under-trees/blob/main/VERIFICATION.md) for the tested cases.

## Provenance and license

Behavioral reference — [Snow Under Trees 1.4.12 for Forge 1.20.1](https://www.curseforge.com/minecraft/mc-mods/snow-under-trees/files/6751711), CurseForge project 353942, file 6751711. The supplied reference SHA-256 is `5c310b07efe17072d4bd87b85a4d11b086af6d4c30217936033954e6087c4f09`.

The Blood implementation was written independently from public behavior descriptions, configuration values, Marrow’s SDK, declarative game tags and observations in Minecraft 26.4.1. All game resources resolve by runtime ID. This repository contains no upstream implementation, JARs, artwork or game files.

The port is available under the [MIT License](LICENSE). The [upstream MIT notice](LICENSE-UPSTREAM) credits © 2022 bl4ckscor3 and is retained from the [1.20 license](https://github.com/bl4ckscor3/SnowUnderTrees/blob/1.20/LICENSE). This project is unofficial and independent of the original author, MarrowMC, Mojang and Microsoft.
