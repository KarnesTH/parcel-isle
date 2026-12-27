<!--suppress HtmlDeprecatedAttribute -->
<p align="center">
    <img src="icon.svg" alt="Parcel Isle" width="128" />
</p>

<h1 align="center">Parcel Isle</h1>

<p align="center">A small conveyor belt puzzle game for the browser.</p>

<p align="center">
    <img src="https://img.shields.io/badge/version-1.0.0-b210f2" alt="Version 1.0.0" />
    <img src="https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white" alt="Godot 4.8" />
    <img src="https://img.shields.io/badge/platform-web%20%7C%20linux-0c0a11" alt="Platform web and Linux" />
</p>

<p align="center">
    <img src="docs/screenshot.png" alt="Level 10 with sorter, crossing and splitter" width="720" />
</p>

- 10 levels with belts, sorters, crossings and splitters
- Plays with mouse or touch, in landscape and portrait
- Saves the progress in the browser
- The game texts are in German

## Controls

| Input                 | Action                                   |
|-----------------------|------------------------------------------|
| Drag                  | Lay a belt, drag back to take it away    |
| Tap a belt            | Remove it                                |
| Select a part, tap    | Place it on a free tile or on a belt     |
| Tap a sorter          | Switch its side, the next tap removes it |
| `Esc` or pause button | Pause                                    |

## Web export

Needs Godot 4.8 with the export templates.

```sh
mkdir -p Build/Web
godot --headless --path . --export-release Web
(cd Build/Web && zip -r ../parcel-isle-web.zip .)
```

`index.html` has to be at the top level of the ZIP.

## Licenses

The fonts [Geist](Assets/Fonts/OFL_geist.txt) and [Metal Mania](Assets/Fonts/OFL_metal_mania.txt) are licensed under the
SIL Open Font License 1.1.

The Godot logo by Andrea Calabró is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
