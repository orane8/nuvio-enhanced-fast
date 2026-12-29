# Agent Pinto — asset attribution

## Original work (made for this project, procedurally modeled in Blender 4.2 via Python scripts in `scripts/`)
- Agent Pinto hero: body, face, eyes, brows, bandana, vest, pouches, bandolier and rounds, belt, holsters, gloves, boots, armature/IK rig (`scripts/build_hero.py`, `scripts/hero_pose.py`).
- All weapons: Kernel-9 pistol (x2), Sprout SMG, Pod-7 "Harvester" rifle, Legume-12 pump shotgun, Longpod sniper, PodRocket launcher, BeanBomb grenade (`scripts/build_guns.py`). No real-world manufacturer names or markings.
- All materials (skin, painted/blued metal, polymer, wood, fabric, leather, brass) are procedural Blender node materials written for this project.
- Warehouse shell (floor, walls, beams), haze volume, muzzle flashes, shell casings, lighting and camera setups.

## Third-party assets — all from Poly Haven (https://polyhaven.com), license CC0 1.0 (public domain, no attribution required; credited anyway)
Models (used as warehouse dressing):
- Barrel 01 — https://polyhaven.com/a/Barrel_01
- Cardboard Box 01 — https://polyhaven.com/a/cardboard_box_01
- Old Tyre — https://polyhaven.com/a/old_tyre
- Concrete Road Barrier — https://polyhaven.com/a/concrete_road_barrier
- Barrel Stove — https://polyhaven.com/a/barrel_stove
- Metal Trash Can — https://polyhaven.com/a/metal_trash_can
- Security Light — https://polyhaven.com/a/security_light
- Propane Tank — https://polyhaven.com/a/propane_tank
- Rollershutter Door — https://polyhaven.com/a/rollershutter_door
- Wooden Crate 01 — https://polyhaven.com/a/wooden_crate_01
- Plastic Crate 01 — https://polyhaven.com/a/plastic_crate_01

Textures (2K PBR sets):
- Metal Plate — https://polyhaven.com/a/metal_plate
- Rusty Corrugated Iron — https://polyhaven.com/a/rusty_corrugated_iron
- Cracked Concrete — https://polyhaven.com/a/cracked_concrete
- Rough Concrete — https://polyhaven.com/a/rough_concrete

HDRI (downloaded; not used in the final preview renders):
- Industrial Sunset 02 (Pure Sky) — https://polyhaven.com/a/industrial_sunset_02_puresky

Local copies: `assets/thirdparty/polyhaven/`.

## Fonts used for labels on the preview sheets
- Inter (SIL Open Font License 1.1) — label text composited onto preview images.

## Not used
- No AI image generation, no concept art, no assets from the Killer Bean films or any trademark of Jeff Lew / Killer Bean.


---


# Game build (Godot 4.4.1 project in `game/`)

## Original work made for this game (no third-party licence)
- Agent Pinto hero model, rig and outfits (bandanas, vests, plate carrier, agent suit, sunglasses, beret, cap, helmet, fedora): `game/assets/characters/agent_pinto.glb`, built in Blender by `scripts/build_hero.py` and `scripts/game_export_hero.py`.
- All 7 weapons — Kernel-9 (x2), Sprout SMG, POD-7 Harvester, Legume-12, Longpod, Podrocket, Beanbomb — and the attachments (4x scope, red-dot, suppressor, laser, extended mag): `game/assets/weapons/arsenal.glb`, built by `scripts/build_guns.py` and `scripts/game_export_guns.py`. Gun paints are applied in code.
- Effects textures: muzzle flashes, sparks, smoke, bullet hole and scorch (`scripts/make_fx_textures.py`), plus the blood splats, wall streaks, blood pool and blood mist (`scripts/make_blood_textures.py`). All are drawn procedurally with Python and PIL.
- The app icon is cropped from a Blender Cycles render of the approved hero (`scripts/render_icon.py`, `scripts/make_icons.py`).
- All gameplay code, levels, UI, the developer panel and the water shader are in `game/scripts/`.
- Henchmen are the same original bean rig, wearing different outfits.
- Nothing comes from the Killer Bean films or any other Jeff Lew / Killer Bean property. The game is only inspired by that style.

## Sounds and music: Freesound.org, all 41 files CC0 1.0 (public domain)
I opened each sound's Freesound page again on Dec 29, 2026, and every one shows "Creative Commons 0". No file needed to be dropped or replaced. `scripts/fs_search.py` searched with Freesound's CC0 licence filter, and `scripts/fs_fetch.py` downloaded the files and recorded each page's licence in `audio_src/freesound_meta.json`. `scripts/process_audio.py` then trimmed and normalised the files and converted them to Ogg Vorbis in `game/assets/audio/`. The untouched downloads are in `audio_src/raw/`. CC0 requires no credit, but every author is credited anyway.

| Game sound | Used for | Original title | Author (Freesound user) | Source URL | Licence |
|---|---|---|---|---|---|
| `pistol_shot` | Kernel-9 x2 shot | Single Pistol Gunshot 2.wav | morganpurkis | https://freesound.org/people/morganpurkis/sounds/371440/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `smg_shot` | Sprout SMG shot | Thompson SMG Shot | wadaltmon | https://freesound.org/people/wadaltmon/sounds/258198/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `rifle_shot` | POD-7 Harvester shot | An M16 Assault Rifle being shot once with crackly tail // one take | serøutōnin--deprivəd | https://freesound.org/people/ser%C3%B8ut%C5%8Dnin--depriv%C9%99d/sounds/882374/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `shotgun_shot` | Legume-12 shot | Shotgun - Fire.wav | AbuNijmeh | https://freesound.org/people/AbuNijmeh/sounds/318973/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `sniper_shot` | Longpod shot | Sniper Shot in Field 3 (M2010 Enhanced Sniper Rifle ESR) | qubodup | https://freesound.org/people/qubodup/sounds/855608/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `rocket_launch` | Podrocket launch | Rocket Launch | Jarusca | https://freesound.org/people/Jarusca/sounds/521377/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `explosion_big` | Rocket / barrel explosion | Explosion, Medium Blast | Kinoton | https://freesound.org/people/Kinoton/sounds/516914/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `explosion` | Explosion layer | explosion.wav | IdkMrGarcia | https://freesound.org/people/IdkMrGarcia/sounds/446625/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `grenade_expl` | Beanbomb grenade blast | Grenade | geoken1222 | https://freesound.org/people/geoken1222/sounds/554807/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `reload_pistol` | Pistol reload / weapon swap | pistol reload sound.mp3 | GFL7 | https://freesound.org/people/GFL7/sounds/276959/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `reload_rifle` | Rifle, SMG, rocket reload | Mag reload | SamsterBirdies | https://freesound.org/people/SamsterBirdies/sounds/363167/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `shotgun_pump` | Legume-12 pump | shotgun_racking.wav | mtadder | https://freesound.org/people/mtadder/sounds/99217/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `bolt_cycle` | Longpod bolt | 22 bolt action rifle cycle | Metrolynn | https://freesound.org/people/Metrolynn/sounds/620928/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `casing1` | Shell casing bounce | Shell Casing 5.wav | NicJonesAudio | https://freesound.org/people/NicJonesAudio/sounds/347604/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `casing2` | Shell casing bounce | Bullet Shell Thrown On Table.wav | LilMati | https://freesound.org/people/LilMati/sounds/370805/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `footsteps_src` | Footsteps (cut into footstep_0-5) | Footsteps - Stone, Rock, Concrete, Cement | SecureSubset | https://freesound.org/people/SecureSubset/sounds/813622/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `splat_cartoon` | Enemy blood burst | Cartoon Splat | Breviceps | https://freesound.org/people/Breviceps/sounds/445117/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `splat3` | Blood splat | Splat 3 | sebastientate | https://freesound.org/people/sebastientate/sounds/719131/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `squish` | Blood squish | Splat/Squish 4 | mrickey13 | https://freesound.org/people/mrickey13/sounds/515621/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `flesh_hit` | Bullet hitting enemy | Bullet Blood 3 | JustInvoke | https://freesound.org/people/JustInvoke/sounds/138480/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `rip_flesh` | Enemy exploding | rip_tear FLESH!.wav | aust_paul | https://freesound.org/people/aust_paul/sounds/30931/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `ricochet` | Ricochet | bullet ricochet.wav | aust_paul | https://freesound.org/people/aust_paul/sounds/30932/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `metal_hit` | Bullet on metal | MetalImpactAgainstRock07 | falcospizaetus | https://freesound.org/people/falcospizaetus/sounds/489924/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `ground_hit` | Bullet on ground | Bullet impact ground (subsonic) SFX | modusmogulus | https://freesound.org/people/modusmogulus/sounds/789388/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `amb_warehouse` | Warehouse ambience | Warehouse Ambience (Wind and such).mp3 | matth3wc04 | https://freesound.org/people/matth3wc04/sounds/690009/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `amb_city_night` | Rooftop city ambience | 180912 Night city rumble quiet distant traffic roof urban residential TORONTO.flac | TRP | https://freesound.org/people/TRP/sounds/572530/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `amb_harbor` | Docks ambience | Harbor Ambience 2 | clif_creates | https://freesound.org/people/clif_creates/sounds/254130/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `ui_click` | Menu click | SFX UI Button Click | suntemple | https://freesound.org/people/suntemple/sounds/253168/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `ui_select` | Menu select | Videogame Menu Select | Fupicat | https://freesound.org/people/Fupicat/sounds/471937/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `coins` | Money / purchases | Coin_C_07 | cabled_mess | https://freesound.org/people/cabled_mess/sounds/350875/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `dry_fire` | Empty gun click | Empty Weapon Dry Fire | Qvantor | https://freesound.org/people/Qvantor/sounds/881271/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `slowmo_in` | Slow-motion in / boss sting | Quick Zoom / Slow Down | bevibeldesign | https://freesound.org/people/bevibeldesign/sounds/366092/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `slowmo2` | Slow-motion | Slow motion sound.wav | karolist | https://freesound.org/people/karolist/sounds/370632/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `jump_grunt` | Jump grunt | jump_grunt_03 | arther1974 | https://freesound.org/people/arther1974/sounds/808216/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `body_fall` | Body fall | Body Fall Over.wav | raubana | https://freesound.org/people/raubana/sounds/82027/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `glass_break` | Glass break | Breaking Glass #1.wav | abstraktgeneriert | https://freesound.org/people/abstraktgeneriert/sounds/233607/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `throw_whoosh` | Grenade throw | Whoosh Fast Pass-By | Qvantor | https://freesound.org/people/Qvantor/sounds/877978/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `music_action` | In-game music | Cop Action - Action Cinematic Music.wav | szegvari | https://freesound.org/people/szegvari/sounds/595467/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `music_menu` | Menu music | Follow the Sun - Action Movie Drums Beat Synth Drone Drum Ethno World Drama Cinematic Music Surround.wav | szegvari | https://freesound.org/people/szegvari/sounds/608882/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `smg_burst_alt` | Enemy SMG burst | Machine Gun Burst | qubodup | https://freesound.org/people/qubodup/sounds/482121/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |
| `pistol_alt` | Enemy pistol shot | Single Pistol Gunshot 3.wav | morganpurkis | https://freesound.org/people/morganpurkis/sounds/385811/ | CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/) |

## Poly Haven (https://polyhaven.com): CC0 1.0, used in the game levels and menus
Models:
- Barrel_01 by Jorge Camacho — https://polyhaven.com/a/Barrel_01
- Ammo Box by DanKit — https://polyhaven.com/a/ammo_box
- Barrel Stove by MP — https://polyhaven.com/a/barrel_stove
- Cardboard Box 01 by Rahul Chaudhary — https://polyhaven.com/a/cardboard_box_01
- Concrete Road Barrier by Amal Kumar — https://polyhaven.com/a/concrete_road_barrier
- Exterior Aircon Unit by Monsta3D — https://polyhaven.com/a/exterior_aircon_unit
- Flood Lights by James Ray Cock — https://polyhaven.com/a/flood_lights
- Hanging Industrial Lamp by Kuutti Siitonen — https://polyhaven.com/a/hanging_industrial_lamp
- Industrial Plastic Container by Galo Benivegna — https://polyhaven.com/a/industrial_pastic_container
- Lifebuoy by Hank Kaamura — https://polyhaven.com/a/lifebuoy
- Medical Box by Ulan Cabanilla — https://polyhaven.com/a/medical_box
- Metal Trash Can by GurJas Studios — https://polyhaven.com/a/metal_trash_can
- Modular Airduct Rectangular 01 by James Ray Cock — https://polyhaven.com/a/modular_airduct_rectangular_01
- Modular Industrial Pipes 01 by Jorge Camacho — https://polyhaven.com/a/modular_industrial_pipes_01
- Ocean Buoy by Mateusz Sadek — https://polyhaven.com/a/ocean_buoy
- Old Military Crate by Jack Mavar — https://polyhaven.com/a/old_military_crate
- Old Tyre by MP — https://polyhaven.com/a/old_tyre
- Plastic Crate 01 by PierreB3D — https://polyhaven.com/a/plastic_crate_01
- Plastic Crate 02 by Fabi_G — https://polyhaven.com/a/plastic_crate_02
- Power Box 01 by Rico Cilliers, Yann Kervran — https://polyhaven.com/a/power_box_01
- Propane Tank by Slinc — https://polyhaven.com/a/propane_tank
- Rollershutter Door by MP — https://polyhaven.com/a/rollershutter_door
- Security Light by Maximilian Schuster — https://polyhaven.com/a/security_light
- Street Lamp 01 by Josh Dean — https://polyhaven.com/a/street_lamp_01
- Utility Box 01 by James Ray Cock — https://polyhaven.com/a/utility_box_01
- Wooden Crate 01 by James Ray Cock — https://polyhaven.com/a/wooden_crate_01
- Wooden Military Crate by Prabhjinder Singh — https://polyhaven.com/a/wooden_military_crate
- Worn Metal Rack by Luca B — https://polyhaven.com/a/worn_metal_rack

Textures (1K PBR sets, packed ARM used as ORM):
- Asphalt 02 by Rob Tuytel — https://polyhaven.com/a/asphalt_02
- Box Profile Metal Sheet by Amal Kumar — https://polyhaven.com/a/box_profile_metal_sheet
- Brick Wall 02 by Dimitrios Savva — https://polyhaven.com/a/brick_wall_02
- Brown Planks 05 by Rob Tuytel — https://polyhaven.com/a/brown_planks_05
- Concrete Floor Worn 001 by Dimitrios Savva, Rico Cilliers — https://polyhaven.com/a/concrete_floor_worn_001
- Concrete Pavement by Charlotte Baglioni — https://polyhaven.com/a/concrete_pavement
- Cracked Concrete by Dimitrios Savva — https://polyhaven.com/a/cracked_concrete
- Metal Plate by Rob Tuytel — https://polyhaven.com/a/metal_plate
- Rough Concrete by Dimitrios Savva — https://polyhaven.com/a/rough_concrete
- Rusty Corrugated Iron by Charlotte Baglioni — https://polyhaven.com/a/rusty_corrugated_iron

HDRI skies (1K):
- Docklands 02 by Savva Zakharov — https://polyhaven.com/a/docklands_02
- Industrial Sunset 02 (Pure Sky) by Jarod Guest, Sergej Majboroda — https://polyhaven.com/a/industrial_sunset_02_puresky
- Modern Buildings Night by Greg Zaal — https://polyhaven.com/a/modern_buildings_night

## Fonts: SIL Open Font License 1.1 (licence texts are in `game/assets/fonts/OFL-Anton.txt` and `OFL-Inter.txt`)
- Anton by Vernon Adams — https://fonts.google.com/specimen/Anton
- Inter by Rasmus Andersson — https://rsms.me/inter/

## Engine
- Godot Engine 4.4.1, MIT licence: https://godotengine.org/license. Exported apps must ship Godot's licence and third-party notices, which Godot makes available in the app through `Engine.get_license_text()`.

## Upgrade pass (December 2026): animation fix, new textures, Kingston skyline

### Mesh2Motion animations (CC0 1.0)
- Source: Mesh2Motion, https://mesh2motion.org/ (assets: https://github.com/Mesh2Motion/mesh2motion-assets)
- Licence: the 3D models, rigs and animations are dedicated to the public domain under CC0 1.0 Universal (https://creativecommons.org/publicdomain/zero/1.0/); the Mesh2Motion app code is MIT.
- Use: the human locomotion, aim, fire, reload, jump, hit and death clips (walk, pistol-walk, rifle-walk, rifle-run, sprint, jog, strafe, pistol/rifle idle and aim, pistol/rifle fire and shoot, reload, jump-air, roll, hit-chest, hit-head, hit-knockback, death-a..d) were retargeted in Blender onto Agent Pinto's and the bean enemies' rigs to replace the broken poses. No Mesh2Motion meshes ship in the game, only the retargeted animation curves.

### Material Maker textures (MIT)
- Tool: Material Maker by Rodolphe Suescun and contributors, https://github.com/RodZill4/material-maker, MIT licence.
- Use: procedural PBR texture sets in `assets/textures/mm/` (bricks, gravel_roof, old_wood, peeling_paint, peeling_wood, plaster_blue, rust, rust_concrete, rust_streak, stained_concrete), exported with the "Godot 4 ORM" preset (albedo, normal, ORM) and applied to the warehouse, rooftop and docks surfaces. The exported textures are original procedural output made for this project.

### Kingston skyline: OpenStreetMap data (ODbL)
- Data: © OpenStreetMap contributors, https://www.openstreetmap.org/copyright, available under the Open Database License (ODbL) 1.0, https://opendatacommons.org/licenses/odbl/1-0/. Building footprints, building heights/levels, names and the coastline of downtown Kingston's waterfront (around 17.9640 N, 76.7925 W).
- Method: the Blosm add-on for Blender (https://prochitecture.gumroad.com/l/blender-osm, GPL) was evaluated, but the shipped skyline was built with a custom headless Blender Python script that does the same kind of job: it extrudes the OSM footprints (using OSM `building:levels`/`height` where tagged, estimated otherwise), adds flat roofs with water tanks and AC units or zinc hip roofs, roads, street lights and the land/harbour plane, and UV-maps the facades into one procedural facade atlas (`assets/city/city_atlas_albedo.png`, `city_atlas_emission.png`, made for this project). Output: `assets/city/kingston_rooftop.glb` and `assets/city/kingston_docks.glb`, drawn with `scripts/city.gdshader`.
- The skyline style is switchable in `scripts/game_config.gd`: `GameConfig.skyline_mode = "kingston3d"` (default) or `"photo"` (the original Poly Haven HDRI photo-sky backdrops).
