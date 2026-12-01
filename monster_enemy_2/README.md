# Monster Enemy (Godot 4.x)

A ready-to-use ground monster: `CharacterBody2D` + AI + 10 animations (512x512 frames).

## Setup (2 minutes)
1. Copy the whole `monster_enemy/` folder into your project root, so you have `res://monster_enemy/monster.tscn`.
2. **Project Settings > Rendering > Textures > Default Texture Filter = Nearest** (keeps the pixel art sharp).
3. Drag `monster.tscn` into a level. Select the node and tweak the **Inspector exports**.
4. Put your player in the group **`player`** (or set `target_path` / `target_group` on the monster).

The monster's origin is at its **feet**, so place it on the floor. Sprite faces right; the script flips it.

## Make it hurt the player
The monster calls `take_damage(damage, from_position)` on whatever its Hitbox touches
(works with `take_damage(damage)` too). Your player needs that method, and its body (or hurtbox Area2D)
must be on physics layer 2 (or change `hitbox_hits`).

```gdscript
# player.gd
func take_damage(amount: int, from_position: Vector2 = Vector2.ZERO) -> void:
    health -= amount
```

## Let the player hurt the monster
Either call it directly:
```gdscript
enemy.take_damage(10, global_position)   # damage, attacker position (used for knockback direction)
```
or give your player's attack `Area2D`: group **`player_attack`**, a `damage` property (or meta `damage`),
and put it on a physics layer the monster's hurtbox listens to (layer 4 by default, see `hurtbox_detects`).

## Animations (SpriteFrames: `monster_frames.tres`)
| name | frames | loop | notes |
|---|---|---|---|
| idle | 6 | yes | |
| walk | 8 | yes | patrol |
| run | 6 | yes | chase |
| jump | 3 | no | rising (hopping obstacles) |
| fall | 2 | yes | |
| land | 3 | no | |
| attack | 8 | no | hit frames 3-4 (`attack_hit_frames`) |
| jump_attack | 8 | no | launch 1, apex 3, hit 4-5, land 6 |
| hurt | 3 | no | first frame is a white flash |
| death | 8 | no | holds last frame |

## Exports (Inspector)
- **Stats**: `max_health`, `attack_damage`, `jump_attack_damage`, `knockback_force`, `knockback_resistance`, `hurt_stun_time`, `invincible_time`
- **Movement**: `walk_speed`, `run_speed`, `acceleration`, `friction`, `gravity`, `jump_velocity`, `can_hop_obstacles`
- **AI**: `enabled`, `target_group`, `target_path`, `detection_range`, `lose_target_range`, `run_when_chasing`, `patrol`, `patrol_distance`, `patrol_wait_time`, `avoid_ledges`
- **Attack**: `attack_range`, `attack_vertical_tolerance`, `attack_cooldown`, `attack_lunge_speed`, `attack_hit_frames`
- **Jump Attack**: `use_jump_attack`, `jump_attack_min_range`, `jump_attack_max_range`, `jump_attack_cooldown`, `jump_attack_velocity`, `jump_attack_max_speed`, `jump_attack_hit_frames`, launch/apex/land frames
- **Visuals**: `sprite_frames` (swap in a different skin), `sprite_scale` (scales sprite AND collision), `faces_right_by_default`, `free_on_death`, `corpse_time`, `fade_time`, `show_debug` (draws ranges + state)
- **Physics Layers**: `body_layer`, `body_mask`, `hitbox_hits`, `hurtbox_layer`, `hurtbox_detects`, `hurt_by_group`

Distances/speeds are in pixels for **512px frames at scale 1**. If your hero is smaller, lower `sprite_scale`
(e.g. 0.5) and scale ranges/speeds to match.

## Signals
`health_changed(current, maximum)`, `damaged(amount)`, `died(enemy)`, `death_animation_finished(enemy)`,
`attacked_target(target, damage)`, `state_changed(new_state)`

## Functions
`take_damage(amount, from_position, knockback)`, `heal(amount)`, `is_dead()`

## AI behaviour
IDLE <-> PATROL (turns at walls, ledges, patrol limits) -> CHASE when the player is in `detection_range`
-> ATTACK when close, or JUMP_ATTACK (leaps at the player) in the mid-range band -> HURT (stagger) -> DEAD.

`preview_all_animations.png` shows every frame.
