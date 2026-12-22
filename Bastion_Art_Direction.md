# Bastion's Last Stand
## Art Direction & Faction Design Document v1.0

---

## 1. Visual Style Overview

### 1.1 3D Pixel Art Aesthetic

The game uses **3D pixel art rendering** - 3D models rendered at low resolution with specific post-processing to achieve a handcrafted pixel art look while maintaining the benefits of 3D (dynamic lighting, camera angles, depth).

**Target Resolution**: 384×216 internal → upscaled to device resolution
**Aspect Ratio**: 16:9
**Camera**: Orthographic, top-down at 45-60° angle

### 1.2 Core Visual Pillars

| Pillar | Description |
|--------|-------------|
| **Readability** | Enemies, towers, and paths must be instantly distinguishable |
| **Weight** | Chunky pixels, bold outlines, heavy machines. Grim and imposing, never cute, no gore |
| **Atmosphere** | Steam, embers and lamplight sell a war of angels against demons |
| **Faction Identity** | Light and Dark themes are visually distinct at a glance |

### 1.3 Angels, Demons and Steam

- Angels against demons, with steam-age machinery on both sides
- Boilers, cogs, organ pipes, chains, rivets, cathedrals and foundries
- Steampunk, not cyberpunk: no neon, holograms, circuitry or chrome
- A third army, the corruption, attacks both

---

## 2. 3D Pixel Art Technical Implementation

Based on techniques from David Holland and t3ssel8r, adapted for Godot 4.6.

### 2.1 Render Pipeline Overview

```
┌─────────────────────────────────────────────────────────┐
│  1. Render 3D scene at LOW RESOLUTION (384×216)         │
│     - Orthographic camera                               │
│     - Toon shading on all materials                     │
│     - Depth + Normal buffers captured                   │
├─────────────────────────────────────────────────────────┤
│  2. Post-Processing (at low res)                        │
│     - Outline shader (depth + normal edge detection)    │
│     - Edge highlights on convex edges                   │
│     - Color quantization (optional)                     │
├─────────────────────────────────────────────────────────┤
│  3. Upscale to device resolution                        │
│     - Nearest-neighbor sampling (crisp pixels)          │
│     - Sub-pixel camera offset for smooth movement       │
└─────────────────────────────────────────────────────────┘
```

### 2.2 Camera System

**Pixel-Perfect Camera Snapping**

The camera must snap to texel-aligned positions to prevent "pixel creep" (swimming/jittering pixels during movement).

```gdscript
# camera_3d_pixel_perfect.gd
extends Camera3D

@export var pixels_per_unit: float = 16.0
var snap_offset: Vector2 = Vector2.ZERO

func _process(_delta):
    # Snap camera to pixel grid
    var texel_size = 1.0 / pixels_per_unit
    var snapped_pos = Vector3(
        snappedf(global_position.x, texel_size),
        global_position.y,
        snappedf(global_position.z, texel_size)
    )

    # Calculate sub-pixel offset for smooth scrolling
    snap_offset = Vector2(
        (global_position.x - snapped_pos.x) * pixels_per_unit,
        (global_position.z - snapped_pos.z) * pixels_per_unit
    )

    global_position = snapped_pos

# Apply snap_offset in post-processing to shift final image
```

### 2.3 Outline Shader

```glsl
// outline_post_process.gdshader
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture;
uniform sampler2D depth_texture : hint_depth_texture;
uniform sampler2D normal_texture : hint_normal_roughness_texture;

uniform vec4 outline_color : source_color = vec4(0.1, 0.08, 0.12, 1.0);
uniform float depth_threshold = 0.001;
uniform float normal_threshold = 0.5;

void fragment() {
    vec2 pixel_size = 1.0 / vec2(textureSize(screen_texture, 0));

    // Sample depth in cardinal directions
    float depth_c = texture(depth_texture, UV).r;
    float depth_u = texture(depth_texture, UV + vec2(0, -pixel_size.y)).r;
    float depth_d = texture(depth_texture, UV + vec2(0, pixel_size.y)).r;
    float depth_l = texture(depth_texture, UV + vec2(-pixel_size.x, 0)).r;
    float depth_r = texture(depth_texture, UV + vec2(pixel_size.x, 0)).r;

    // Depth edge detection
    float depth_diff = abs(depth_u - depth_c) + abs(depth_d - depth_c)
                     + abs(depth_l - depth_c) + abs(depth_r - depth_c);
    float depth_edge = step(depth_threshold, depth_diff);

    // Normal edge detection
    vec3 normal_c = texture(normal_texture, UV).rgb * 2.0 - 1.0;
    vec3 normal_u = texture(normal_texture, UV + vec2(0, -pixel_size.y)).rgb * 2.0 - 1.0;
    vec3 normal_d = texture(normal_texture, UV + vec2(0, pixel_size.y)).rgb * 2.0 - 1.0;
    vec3 normal_l = texture(normal_texture, UV + vec2(-pixel_size.x, 0)).rgb * 2.0 - 1.0;
    vec3 normal_r = texture(normal_texture, UV + vec2(pixel_size.x, 0)).rgb * 2.0 - 1.0;

    float normal_diff = (1.0 - dot(normal_c, normal_u)) + (1.0 - dot(normal_c, normal_d))
                      + (1.0 - dot(normal_c, normal_l)) + (1.0 - dot(normal_c, normal_r));
    float normal_edge = step(normal_threshold, normal_diff);

    // Combine edges
    float edge = max(depth_edge, normal_edge);

    // Output
    vec4 scene_color = texture(screen_texture, UV);
    COLOR = mix(scene_color, outline_color, edge);
}
```

### 2.4 Toon Shader for Models

```glsl
// toon_material.gdshader
shader_type spatial;
render_mode ambient_light_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color;
uniform float shadow_threshold = 0.5;
uniform float shadow_softness = 0.02;
uniform vec4 shadow_color : source_color = vec4(0.2, 0.15, 0.25, 1.0);

void fragment() {
    ALBEDO = albedo.rgb * texture(albedo_texture, UV).rgb;
}

void light() {
    // Calculate light intensity
    float NdotL = dot(NORMAL, LIGHT);

    // Sharp toon shading with slight softness
    float light_intensity = smoothstep(
        shadow_threshold - shadow_softness,
        shadow_threshold + shadow_softness,
        NdotL
    );

    // Apply shadow color in dark areas
    vec3 shaded_color = mix(shadow_color.rgb * ALBEDO, ALBEDO, light_intensity);

    DIFFUSE_LIGHT += shaded_color * LIGHT_COLOR * ATTENUATION;
}
```

### 2.5 Low-Poly Model Guidelines

| Element | Poly Budget | Notes |
|---------|-------------|-------|
| Tower (base) | 50-100 tris | Simple geometric shapes |
| Tower (upgraded) | 100-200 tris | Added detail for progression feel |
| Enemy (standard) | 30-80 tris | Silhouette must be readable |
| Enemy (boss) | 150-300 tris | More detail justified |
| Wall block | 20-40 tris | Very simple |
| Shrine | 200-400 tris | Centerpiece, more detail |
| Props | 10-50 tris | Rocks, trees, decorations |

**Modeling Rules**:
- Hard edges preferred over smoothing (shows better in outlines)
- Avoid very thin geometry (disappears at low res)
- Exaggerate proportions for readability
- Keep UV islands simple for clean texturing

### 2.6 Color Palette Approach

Use **limited, curated palettes** per faction to maintain cohesion.

**Palette Size**: 16-32 colors per faction (including shades)

```
Light Faction Base Palette:
┌─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┐
│ #F8 │ #E8 │ #C8 │ #90 │ #60 │ #40 │ #28 │ #18 │  Neutrals
│ F8F8│ E0D8│ B8A8│ 8078│ 5048│ 3830│ 2018│ 1010│
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤
│ #FF │ #E8 │ #C0 │ #80 │     │     │     │     │  Gold/Holy
│ F0A0│ D080│ A060│ 6840│     │     │     │     │
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤
│ #80 │ #60 │ #40 │ #30 │     │     │     │     │  Blue/Ice
│ C8FF│ A0E0│ 80C0│ 6090│     │     │     │     │
└─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┘

Dark Faction Base Palette:
┌─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┐
│ #D8 │ #A8 │ #78 │ #50 │ #38 │ #28 │ #18 │ #10 │  Neutrals
│ D0D0│ 9898│ 6868│ 4040│ 2828│ 1818│ 1010│ 0808│
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤
│ #FF │ #E0 │ #C0 │ #80 │     │     │     │     │  Fire/Lava
│ 4020│ 3010│ 2000│ 1000│     │     │     │     │
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤
│ #80 │ #60 │ #40 │ #30 │     │     │     │     │  Purple/Void
│ 40A0│ 3080│ 2060│ 1840│     │     │     │     │
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤
│ #40 │ #30 │ #20 │ #18 │     │     │     │     │  Poison/Acid
│ FF40│ C030│ 9020│ 6818│     │     │     │     │
└─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┘
```

---

## 3. Faction System

### 3.1 Overview

Players choose their faction at the start of a campaign. This affects:
- Tower and wall names, lore and sprites
- Shot, blast and aura colors
- Castle design
- UI theme colors

**Tower stats, costs and rules are identical** on both sides. `ui/components/defense_skin.gd` holds the names and lore, and `scripts/unit_art.py` draws the sprites. Quick play uses the saved side’s towers and castle. A save without a side uses the Light skins.

Each side also names its own 42 upgrades (see 3.4). Their ids keep the old names (`cannon_railgun`, `support_emp_field`), since saves store them, and both sides share one plain description.

### 3.2 The Radiant Order (Light Faction)

**Theme**: Angelic clockwork
**Color Scheme**: Ivory, polished brass and gold, sky-blue glass
**Architecture**: Cathedral shapes: lancet windows, pointed arches, buttresses, cornices
**Machinery**: Mechanical feathered wings, gear halos, organ pipes, clean white steam
**Silhouette**: Tall, pointed and symmetrical

#### Defenses

| Id | Name | Sprite | Idle motion |
|----|------|--------|-------------|
| archer | **Seraph Ballista** | A bow made of two brass wings, with a blue-tipped bolt | Wings flex, cog turns |
| cannon | **Judgment Cannon** | A long ivory gun banded in brass on a cog carriage | Cogs turn, steam vents |
| frost | **Frost Censer** | A cold glass orb hanging in a pointed arch | Orb sways, frost pours |
| flame | **Sunforge** | A forge mouth ringed by sun rays | Rays turn, fire licks |
| lightning | **Halo Coil** | A wound column under a floating halo | Halo bobs, bolts jump |
| support | **Choir Engine** | A steam organ with stepped pipes | Pipes puff in turn |
| wall | **Brass Bulwark** | Ivory blocks strapped in brass, pointed battlements | Central cog turns |

#### Effects

Pale gold bolts, golden blasts and auras, warm fire, cyan frost and yellow-white lightning.

#### Castle: the Lightwell

A winged clockwork cathedral. A clock turns in the nave, a cog halo circles the spire and the Lightwell glows behind the gate.

---

### 3.3 The Shadow Covenant (Dark Faction)

**Theme**: Infernal industry
**Color Scheme**: Black iron, dark red, furnace orange, purple
**Architecture**: Foundries, smokestacks, riveted plate, claw feet
**Machinery**: Boilers, spiked gears, horns, chains, soot and embers
**Silhouette**: Squat, horned and spiked

#### Defenses

| Id | Name | Sprite | Idle motion |
|----|------|--------|-------------|
| archer | **Hex Crossbow** | A crossbow strung between two iron horns, aimed by a hexed lens | String draws, lens pulses |
| cannon | **Doom Mortar** | A squat spiked mortar that fires straight up | Muzzle glows, embers rise |
| frost | **Soul Condenser** | A trapped blue ghost in a rimed iron still | Ghost bobs, rime drips |
| flame | **Hellfire Boiler** | A riveted red boiler with a barred firebox and a burning stack | Firebox and stack flicker |
| lightning | **Void Dynamo** | A spiked flywheel round a purple void | Wheel turns, arcs jump |
| support | **Dread Engine** | A louvred iron throat between two trumpets | Trumpets pulse |
| wall | **Blackiron Wall** | Riveted plate and spikes on the towers' lit foot | Runelight runs along the foot |

#### Effects

Violet bolts and lightning, orange blasts, ember auras, red fire and pale blue frost.

#### Castle: the Soul Crucible

A foundry with a horned crown. The gate is a spiked furnace mouth, a cog with a violet core turns above it and three stacks smoke.

---

### 3.4 Upgrade Names

The names live beside the tower names in `defense_skin.gd`. No name is used twice, or shared with a tower, talent or enemy.

| Id | What it adds | Light | Dark |
|----|--------------|-------|------|
| archer_marksman | Reach, critical hits | Seraph's Eye | Evil Eye |
| archer_rapid_fire | Faster shots | Quick Wings | Frenzy Crank |
| archer_sniper | Finishes the weak | Last Rites | Executioner |
| archer_hunter | Beats fast enemies | Swift Justice | Bloodhound |
| archer_machine_bow | Nonstop light bolts | Clockwork Volley | Chain Repeater |
| archer_splinter_shot | Pierces several | Dawn Piercer | Impaler |
| cannon_mortar | Bigger blasts | Cathedral Gun | Grand Bombard |
| cannon_artillery | Longer reach | Long Barrel | Long Maw |
| cannon_siege | Beats wall smashers | Siegebreaker | Wrecker's Doom |
| cannon_cluster | Extra blasts | Starburst Shell | Bone Shrapnel |
| cannon_railgun | Hits a whole line | Steam Lance | Iron Skewer |
| cannon_howitzer | Rains shells | Organ Gun | Iron Rain |
| frost_blizzard | Slows a group | Blizzard Veil | Howling Cold |
| frost_ice_shard | Harder hits | Glass Icicle | Ice Fang |
| frost_permafrost | Can freeze enemies | Frozen Vigil | Frozen Chains |
| frost_frostbite | Hurts the slowed | Bitter Frost | Frostbite |
| frost_cryo_cannon | Strong on one enemy | Glacial Spear | Black Icicle |
| frost_shatter | Kills burst | Shattered Glass | Soulshatter |
| flame_inferno | Hotter burn | Noonday Fire | Inferno |
| flame_focused | Stronger direct fire | Focused Sun | Searing Jet |
| flame_hellfire | Burning ground | Blazing Ground | Scorched Earth |
| flame_napalm | Burns stack up | Sacred Oil | Clinging Pitch |
| flame_plasma | Melts armor | Gilded Smelter | Iron Melter |
| flame_dragon | Longer reach | Solar Flare | Dragon Breath |
| lightning_tesla | Hits more enemies | Linked Halos | Storm Chains |
| lightning_arc_pylon | Steady beam | Arc Lantern | Endless Arc |
| lightning_storm_spire | Stuns many | Storm Spire | Thunder Crown |
| lightning_overload | Huge single zaps | Heaven's Bolt | Overload |
| lightning_disruptor | Blocks powers | Silencing Light | Hex of Silence |
| lightning_capacitor | Slow, wide burst | Thunder Jar | Storm Cauldron |
| support_war_banner | Damage and speed | War Hymn | War Howl |
| support_tech_relay | Marks enemies | Marking Bell | Death Mark |
| support_command_post | Bigger boost | Grand Chorus | Taskmaster |
| support_rally_point | Repairs towers | Mending Chorus | Black Smithy |
| support_scanner | Marks for double hits | All-Seeing Eye | Thousand Eyes |
| support_emp_field | Slows, strips shields | Crushing Toll | Wardbreaker |
| wall_reinforced | Tougher, self-repair | Brass Bracing | Riveted Plate |
| wall_reactive | Stuns attackers | Stunning Chime | Jolt Plates |
| wall_fortress | Toughest, self-repair | Cathedral Wall | Black Fortress |
| wall_thorned | Returns damage | Mirrored Brass | Spiked Wall |
| wall_shock | Longer stuns | Thunder Gate | Shock Wall |
| wall_tar | Slows enemies | Sticky Amber | Tar Wall |

### 3.5 Telling Sides Apart at a Glance

- Both sides' defenses and castles stand in one pixel of soft light outside the ink: gold for Light, violet for Dark. Enemies have none.
- Every Dark defense stands on the same wide iron slab with a band of violet runelight along its foot. Its iron has pale violet lit edges, so it reads on the volcanic ground.
- Dark defenses have no skulls, bone or faces. Those belong to the corruption, along with rust and yellow-green eyes.
- Violet means "Dark and mine". Enemies avoid it: the Phase Phantom and Shadow are grey-green. The Dark support aura is ember orange. Affinity is shown in words, not color.

---

## 4. Shared Elements

### 4.1 Enemies: the Corruption

Enemies are not faction-specific. They are one army of demons, fallen angels and rusted war engines that attacks both sides, so none of them carries a sun or a crescent. Rust, bone, ash and dull iron set them apart from ivory and from black and red. Every one has the same sick yellow-green light behind its eyes (`ROT` in `scripts/unit_art.py`).

| Id | Name | Sprite | What shows its role |
|----|------|--------|---------------------|
| grunt | Grunt | Hunched horned soldier | Cleaver |
| runner | Runner | Starved hound with a piston haunch | Low, stretched gallop |
| tank | Tank | Tall knight of bright steel | Wide bull horns, furnace grille for a jaw |
| flyer | Flyer | Fallen angel, cracked halo | Wide wings, floats |
| swarm | Swarm | Clockwork scarab | Tiny |
| stealth | Shadow | Empty cloak with two knives | Hood, translucent until revealed |
| breaker | Breaker | Bull-horned brute | Steam maul bigger than its head |
| siege_golem | Siege Golem | Hunched sandstone blocks | Low and wide, drags a wrecking ball |
| battering_ram | Battering Ram | Steam ram on wheels | Ram's head and curled horns |
| healer | Healer | Fallen priest | White cross and green lamp |
| shielded | Shielded | Hell knight | Blue ward as tall as itself |
| splitter | Splitter | Three imps on one chain | Three faces |
| regen | Regenerator | Stitched hulk | Swelling green growths |
| mini | Shard Imp | One loose imp | One of the Splitter's faces |
| boss_golem | Stone Golem | Broken stone angel | Glowing cracks |
| swarm_queen | Swarm Queen | Iron wasp | Lit hatchery cells |
| frost_wyrm | Frost Wyrm | Frozen skeletal wyrm | Ice spines |
| phase_phantom | Phase Phantom | Masked, bodiless seraph | Cracked mask, smoke wings |
| necromancer | Necromancer | Crowned skull in a shroud | Green soul lantern |
| iron_colossus | Iron Colossus | Walking foundry | Barred furnace chest |

### 4.2 Map Terrain (Universal)

Maps are neutral ground - both factions can be placed on any map.

**Terrain Types**:
- Grass/dirt paths
- Stone/cobblestone
- Water (impassable)
- Rocks (impassable)
- Trees (decoration, maybe impassable)
- Ruins (pre-placed walls, decoration)

### 4.3 UI Theme Variants

| Element | Light Faction | Dark Faction |
|---------|---------------|--------------|
| Primary BG | Cream/off-white | Dark gray/charcoal |
| Secondary BG | Light gold | Dark purple |
| Accent | Bright gold | Deep red |
| Text | Dark brown | Off-white |
| Buttons | Gold with white text | Purple with gold text |
| Icons | Gold outlines | Purple outlines |
| Health bar | Gold fill | Red fill |

---

## 5. Animation Guidelines

### 5.1 Frame Counts (at 60 FPS)

| Animation | Frames | Notes |
|-----------|--------|-------|
| Tower idle | 4-8 | Subtle breathing/glow |
| Tower attack | 6-12 | Snappy, impactful |
| Enemy walk | 6-8 | Loop, matches speed |
| Enemy death | 8-12 | Satisfying pop |
| Projectile travel | Continuous | Particle trail |
| Impact effect | 6-10 | Burst, fade |

### 5.2 Animation Principles

- **Snappy attacks**: Anticipation frame → fast action → slight settle
- **Readable silhouettes**: Key poses must be distinct even at low res
- **Satisfying feedback**: Enemies flash white on hit, pop on death
- **Looping subtlety**: Idle animations should be nearly invisible but add life

### 5.3 Particle Effects

Use **screen-space particles** for certain effects (rain, ambient dust) and **world-space billboards** for gameplay effects (projectiles, impacts).

| Effect | Type | Faction Variants |
|--------|------|------------------|
| Projectile trail | World billboard | Gold sparkles / Purple smoke |
| Impact burst | World billboard | Light flash / Dark explosion |
| AOE indicator | Ground decal | Gold circle / Purple runes |
| Slow effect | Enemy overlay | Blue tint / Green tint (poison theme) |
| Buff aura | World billboard | Golden rays / Purple energy |

---

## 6. Technical Art Checklist

### 6.1 Godot 4.6 Setup

```
Project Settings:
├── Display
│   ├── Window Size: 384 × 216 (test) or device native
│   ├── Stretch Mode: canvas_items
│   └── Stretch Aspect: keep
├── Rendering
│   ├── Textures → Default Texture Filter: Nearest
│   ├── Anti-Aliasing → MSAA: Disabled
│   └── Anti-Aliasing → TAA: Disabled
└── Quality
    └── Adjust for mobile performance
```

### 6.2 Asset Checklist Per Tower

- [ ] Base model (low-poly, hard edges)
- [ ] Tier 2A model variant
- [ ] Tier 2B model variant
- [ ] Tier 3A1 model variant
- [ ] Tier 3A2 model variant
- [ ] Tier 3B1 model variant
- [ ] Tier 3B2 model variant
- [ ] Texture atlas (palette-based)
- [ ] Idle animation
- [ ] Attack animation
- [ ] Projectile model/sprite
- [ ] Impact effect
- [ ] Placement preview ghost
- [ ] UI icon (each tier)

**× 2 for both factions = 14 model variants per tower type**

### 6.3 Faction Asset Matrix

| Asset | Light | Dark | Shared |
|-------|-------|------|--------|
| 7 Tower types × 7 tiers | 49 models | 49 models | - |
| Shrine | 1 model | 1 model | - |
| Walls × 4 tiers | 4 models | 4 models | - |
| UI theme | 1 set | 1 set | - |
| Enemies | - | - | ~15 models |
| Maps/terrain | - | - | ~10 sets |
| Projectiles | 7 types | 7 types | - |
| Effects | ~20 | ~20 | ~10 |

**Total unique models**: ~100 Light + ~100 Dark + ~30 Shared = **~230 models**

---

## 7. Reference & Inspiration

### 7.1 3D Pixel Art References

- **t3ssel8r** (YouTube) - Original 3D pixel art techniques
- **David Holland** - Godot-specific implementation
- **Octopath Traveler** - 2D-3D hybrid aesthetic
- **Minecraft** - Voxel pixel art (different but related)

### 7.2 Tower Defense Visual References

- **Kingdom Rush** series - Readable, charming, clear upgrade progression
- **Bloons TD 6** - Excellent tower variety and upgrade visuals
- **Dungeon Defenders** - 3D tower defense with strong themes

### 7.3 Medieval Fantasy References

- **Dark Souls** (dark faction mood)
- **Diablo** series (both factions)
- **Warcraft 3** (readable RTS units)
- **Heroes of Might and Magic** (faction theming)

---

## 8. Production Pipeline

### 8.1 Recommended Workflow

```
1. Blockout (Blender)
   └── Simple shapes, correct scale, test in engine

2. Low-poly Model (Blender)
   └── Final geo, hard edges, clean topology

3. UV Mapping (Blender)
   └── Efficient islands, palette-based texturing

4. Texturing (Aseprite or similar)
   └── Pixel art texture on atlas, limited palette

5. Rigging/Animation (Blender)
   └── Simple bones, keyframe animation

6. Export to Godot
   └── GLTF format, test with shaders

7. VFX (Godot)
   └── Particle systems, shader effects

8. Polish
   └── Iterate based on in-game appearance
```

### 8.2 Tools

| Task | Tool |
|------|------|
| 3D Modeling | Blender (free) |
| Pixel Textures | Aseprite, Pixelorama, GIMP |
| Animated Sprites | Aseprite, Pixel Composer |
| Particle Effects | Godot built-in, Pixel Composer for sprites |
| UI Design | Figma (mockups), Godot (implementation) |

---

## 9. Asset Loading System (Implemented)

### 9.1 Directory Structure

```
/assets/
└── models/
    ├── towers/
    │   ├── archer_t1.glb          # Base archer tower
    │   ├── archer_t1_light.tscn   # Light faction variant (optional)
    │   └── archer_t1_dark.tscn    # Dark faction variant (optional)
    ├── enemies/
    │   ├── grunt.glb
    │   ├── runner.glb
    │   └── [future enemy models]
    └── shrines/
        └── shrine_base.glb
```

**Naming conventions:**
- Towers: `{tower_id}_t{tier}{branch}.glb` (e.g., `archer_t1.glb`, `cannon_t2a.glb`)
- Enemies: `{enemy_id}.glb` (e.g., `grunt.glb`, `boss_golem.glb`)
- Shrines: `shrine_base.glb` (faction color applied dynamically)

### 9.2 ModelLoader Singleton

The `ModelLoader` autoload (`/visuals/core/model_loader.gd`) handles all 3D model loading:

```gdscript
# Load tower model with faction color
var model := ModelLoader.load_tower_model("archer", 1, "", "light")

# Load enemy model (bosses auto-scaled 2x)
var model := ModelLoader.load_enemy_model("grunt", is_boss)

# Load shrine with faction glow
var model := ModelLoader.load_shrine_model("dark")

# Find animation target in model tree
var mesh := ModelLoader.find_mesh_instance(model)
```

**Features:**
- Caches loaded PackedScenes for performance
- Falls back to colored placeholder cubes when models missing
- Applies faction colors via `StandardMaterial3D.albedo_color`
- Console warnings for missing models (debug builds)

### 9.3 Fallback System

When a model file is missing, the system creates placeholder geometry:

| Entity Type | Placeholder | Color |
|-------------|-------------|-------|
| Tower | 1.8×1.5×1.8 cube | Faction (gold/purple) |
| Enemy | 0.6×0.6×0.6 cube | Enemy type color |
| Shrine | 1.5×2.0×1.5 cube | Faction + emission |

This enables incremental asset development - game runs with placeholders until models are added.

### 9.4 Adding New Models

**Step 1: Acquire model**
- Download GLTF/GLB from asset store (Kenney, Quaternius, itch.io)
- Target: <500 tris, medieval fantasy style

**Step 2: Import to Godot**
1. Copy `.glb` to `/assets/models/{type}/`
2. Godot auto-imports on project focus
3. Test in isolation with DirectionalLight3D

**Step 3: Verify integration**
- Run game - model should appear automatically
- Check faction colors apply correctly
- Verify animations work (attack pulse, damage flash)

**Optional: Create .tscn variant**
If model needs material tweaks beyond faction tinting:
1. Open imported `.glb` in Godot
2. Override materials, apply toon shader
3. Save as `.tscn` in same directory
4. ModelLoader prefers `.tscn` over `.glb`

### 9.5 Faction Color Application

Models use neutral gray/white base textures. Faction colors applied at runtime:

| Faction | Albedo Color |
|---------|--------------|
| Light | `#FFD700` (Gold) |
| Dark | `#8B00FF` (Purple) |

The system recursively applies colors to all `MeshInstance3D` nodes with `StandardMaterial3D`.

### 9.6 Visual Entity Integration

Visual entities (`VisualTower`, `VisualEnemy`, `VisualShrine`) use ModelLoader:

- `_create_model()` - Loads model via ModelLoader, adds as child
- `cube` var - Cached `MeshInstance3D` for animation tweens
- `_base_material` - Cached material for runtime effects (stealth, damage flash)

All existing animations (attack pulse, stealth transparency, damage flash) work with both real models and placeholders.

---

## Appendix: Quick Faction Reference Card

```
╔════════════════════════════════════════════════════════════════════╗
║  THE RADIANT ORDER               THE SHADOW COVENANT               ║
╠════════════════════════════════════════════════════════════════════╣
║  Colors: Ivory, Brass, Sky blue  Colors: Black, Red, Purple        ║
║  Stone: Ivory cathedral          Stone: Riveted black iron         ║
║  Machines: Wings, halos, organs  Machines: Boilers, horns, spikes  ║
║  Smoke: Clean white steam        Smoke: Soot and embers            ║
╠════════════════════════════════════════════════════════════════════╣
║  Archer → Seraph Ballista        Archer → Hex Crossbow             ║
║  Cannon → Judgment Cannon        Cannon → Doom Mortar              ║
║  Frost → Frost Censer            Frost → Soul Condenser            ║
║  Lightning → Halo Coil           Lightning → Void Dynamo           ║
║  Flame → Sunforge                Flame → Hellfire Boiler           ║
║  Support → Choir Engine          Support → Dread Engine            ║
║  Wall → Brass Bulwark            Wall → Blackiron Wall             ║
╠════════════════════════════════════════════════════════════════════╣
║  Castle: Clockwork cathedral     Castle: Horned foundry            ║
╚════════════════════════════════════════════════════════════════════╝
```

---

*Art Direction Document v1.2 - December 2026*
*For use with Bastion's Last Stand GDD*
