# Ghost Enemy (Godot 4.x)

A flying ghost: floats at an exported height, keeps its distance and shoots ghost projectiles.
No melee, no jump attack.

## Setup
1. Copy the `ghost_enemy/` folder into your project root (`res://ghost_enemy/ghost_enemy.tscn`).
2. Project Settings > Rendering > Textures > Default Texture Filter = Nearest.
3. Drop `ghost_enemy.tscn` into a level. The ghost's origin is its body centre.
4. Player must be in group `player` and have `take_damage(amount, from_position)`.

## Flying height
`hover_height` (Flight group) = pixels above the floor, measured from the ghost's centre. A ray looks straight
down for the floor; if there is none it holds its spawn height. `follow_target_height` hovers above the player
instead. Also `hover_bob_amount/speed`, `vertical_speed`, `vertical_acceleration`.

## Shooting
Shooting group: `shoot_range`, `preferred_distance`, `min_distance`, `strafe`, `shoot_cooldown`, `shoot_fire_frame`, `lead_target`.
Projectile group: `projectile_scene`, `projectile_damage`, `projectile_speed`, `projectile_count`, `projectile_spread_degrees`,
`projectile_lifetime`, `projectile_homing`, `projectile_hit_mask`.
Move the `Muzzle` node (inside Pivot) if you want shots to come from somewhere else.
Projectiles can be destroyed by your player's attacks (group `player_attack`); turn that off with `destructible` on `ghost_projectile.tscn`.

## Animations: idle, fly, shoot (fires on frame 4), hurt, death (dissolves)
## Also kept from the monster: health bar, camera shake, dodge (now a quick hover-dash), level progression exports.
