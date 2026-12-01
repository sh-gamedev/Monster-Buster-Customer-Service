# Monster-Buster Customer Service

A Godot game project that mixes monster hunting with a customer-service themed setting. The project includes a 3D environment with shift-based levels, 2D service levels, a level selection flow, and animated enemy encounters.

> This is a work in progress. Features, levels, and controls may change as development continues.

## Project highlights

- **3D shift levels** with first-person movement and sprinting.
- **2D service levels** with a player character, health system, and monster-buster weapon.
- **Enemy encounters** featuring ground monsters and flying ghosts with projectiles.
- **Menus and interface scenes** for starting the game, selecting levels, settings, and incoming calls.
- **Animation and environment assets** organized into reusable project folders.

## Controls

| Action | Key |
| --- | --- |
| Move left | A |
| Move right | D |
| Jump | Space |
| Sprint | Shift |

Other controls may be configured by individual scenes or added during development.

## Getting started

1. Install [Godot Engine](https://godotengine.org/) 4.7 or a compatible Godot 4 release.
2. Clone or download this repository.
3. In Godot, import the project by opening the repository's `project.godot` file.
4. Run the project from the editor.

Godot will create its local `.godot/` editor cache the first time the project is opened. That cache is excluded from version control.

## Repository layout

| Folder or file | Contents |
| --- | --- |
| `project.godot` | Godot project settings and input mappings |
| `customer service interface/` | Main menu and customer-service interface scenes |
| `Level_select/` | Level selection interface and related scripts |
| `levels/` | 3D shift levels |
| `levels2D/` | 2D service levels |
| `player/`, `player2d/` | 3D and 2D player scenes and scripts |
| `monster_enemy/`, `monster_enemy_2/`, `ghost_enemy/` | Enemy scenes, behavior, and animation resources |
| `incoming call/`, `incoming call_2/`, `incoming call_3/`, `call(1)/`, `call(2)/`, `call(3)/` | Call and shift interface scenes |
| `animations/`, `textures/`, `models/` | Visual assets and animation frames |
| `Game_Info/` | Game information interface scenes |

## Development notes

- Keep source scenes, scripts, and imported source assets in the repository so the project can be edited in Godot.
- Godot's generated cache, temporary editor files, and exported builds are ignored by Git.
- The Windows export preset is configured in `export_presets.cfg`; create a build from Godot's export tools when needed.

## Credits and asset licenses

**Game creator:** `sh_gamedev`.

- **Code assistance:** ChatGPT.
- **Asset assistance:** Claude was used for some assets.

Some assets may also come from external sources. Add their original creators, source links, and license details here as they are verified. Confirm each asset's license before redistributing a game build.

## License

No repository license has been added yet. Unless a license file is added, reuse and redistribution are not granted by this repository.
