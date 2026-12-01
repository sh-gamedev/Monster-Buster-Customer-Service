class_name GhostEnemy
extends CharacterBody2D
## Flying ghost enemy (Godot 4.x). Hovers at an exported height and shoots ghost projectiles.
## Instance ghost_enemy.tscn, tweak the exports in the Inspector, done.
## Needs a node in the group "player" (change `target_group`) to hunt.
## To damage the ghost call: ghost.take_damage(amount, attacker_global_position)

signal health_changed(current: int, maximum: int)
signal damaged(amount: int)
signal died(enemy: GhostEnemy)
signal death_animation_finished(enemy: GhostEnemy)
signal attacked_target(target: Node, damage: int)    ## emitted when one of its projectiles hits something
signal projectile_fired(projectile: Node)
signal state_changed(new_state: int)

enum State { IDLE, PATROL, CHASE, ATTACK, HURT, DEAD }

@export_group("Stats")
@export var max_health: int = 80
@export var knockback_force: float = 450.0
@export_range(0.0, 1.0) var knockback_resistance: float = 0.0
@export var hurt_stun_time: float = 0.3
@export var invincible_time: float = 0.15

@export_group("Flight")
@export var hover_height: float = 350.0            ## pixels above the floor (measured from the ghost's centre)
@export var hover_bob_amount: float = 18.0
@export var hover_bob_speed: float = 2.0
@export var vertical_speed: float = 350.0
@export var vertical_acceleration: float = 900.0
@export var fly_speed: float = 220.0               ## idle / patrol drift speed
@export var chase_speed: float = 380.0
@export var acceleration: float = 1200.0
@export var friction: float = 900.0
@export var ground_search_distance: float = 4000.0 ## how far down to look for the floor
@export var follow_target_height: bool = false     ## true: hover_height is measured from the target instead of the floor

@export_group("AI")
@export var enabled: bool = true
@export var target_group: StringName = &"player"
@export var target_path: NodePath
@export var detection_range: float = 1400.0
@export var lose_target_range: float = 2200.0
@export var patrol: bool = true
@export var patrol_distance: float = 500.0
@export var patrol_wait_time: float = 1.5

@export_group("Shooting")
@export var shoot_range: float = 1100.0            ## starts shooting inside this distance
@export var preferred_distance: float = 650.0      ## keeps roughly this far away (horizontally)
@export var min_distance: float = 350.0            ## backs off if you get closer than this
@export var strafe: bool = true
@export var strafe_speed: float = 140.0
@export var shoot_cooldown: float = 2.0
@export var shoot_fire_frame: int = 4              ## frame of the "shoot" animation that fires
@export var lead_target: bool = false              ## aim where the target is going

@export_group("Projectile")
@export var projectile_scene: PackedScene          ## leave empty to use ghost_projectile.tscn
@export var projectile_damage: int = 13
@export var projectile_speed: float = 650.0
@export var projectile_count: int = 3
@export var projectile_spread_degrees: float = 14.0
@export var projectile_lifetime: float = 4.0
@export var projectile_homing: float = 0.8         ## turn rate in radians/sec, 0 = straight shots
@export_flags_2d_physics var projectile_hit_mask: int = 3   ## layer 1 world + layer 2 player

@export_group("Dodge")
@export var can_dodge_attacks: bool = true
@export_range(0.0, 1.0, 0.01) var dodge_chance: float = 0.30
@export var dodge_cooldown: float = 1.0
@export var dodge_speed: float = 900.0

@export_group("Camera Shake")
@export var chase_shake_strength: float = 0.0
@export var chase_shake_speed: float = 18.0
@export var shot_shake_strength: float = 3.0
@export var shot_shake_duration: float = 0.15

@export_group("Visuals")
@export var sprite_frames: SpriteFrames
@export var sprite_scale: float = 1.0              ## scales sprite AND collision shapes
@export var faces_right_by_default: bool = true
@export var free_on_death: bool = true
@export var corpse_time: float = 0.3
@export var fade_time: float = 0.5
@export var show_debug: bool = false

@export_group("Level Progression")
@export_file("*.tscn") var next_room_path: String = ""
@export var completion_animation: AnimatedSprite2D

const SHIFT_COMPLETION_PATH: String = "res://shift_3_completed.cfg"
const SHIFT_COMPLETION_SECTION: String = "progress"
const SHIFT_COMPLETION_KEY: String = "shift_3_completed"

var _shift_completion_saved: bool = false
var _scene_transition_started: bool = false

@export_group("Physics Layers (bit values)")
@export_flags_2d_physics var body_layer: int = 4
@export_flags_2d_physics var body_mask: int = 1
@export_flags_2d_physics var hurtbox_layer: int = 4
@export_flags_2d_physics var hurtbox_detects: int = 8
@export var hurt_by_group: StringName = &"player_attack"

@onready var pivot: Node2D = $Pivot
@onready var sprite: AnimatedSprite2D = $Pivot/AnimatedSprite2D
@onready var muzzle: Marker2D = $Pivot/Muzzle
@onready var ground_check: RayCast2D = $GroundCheck
@onready var hurtbox: Area2D = $Hurtbox
@onready var body_shape: CollisionShape2D = $CollisionShape2D

var state: State = State.IDLE
var health: int = 0
var facing: int = 1
var target: Node2D

var _spawn_pos: Vector2 = Vector2.ZERO
var _patrol_dir: int = 1
var _wait_timer: float = 0.0
var _attack_cd: float = 1.0
var _dodge_cd: float = 0.0
var _dodge_t: float = 0.0
var _invincible: float = 0.0
var _hurt_timer: float = 0.0
var _search_timer: float = 0.0
var _strafe_dir: int = 1
var _strafe_timer: float = 0.0
var _fired: bool = false
var _t: float = 0.0

# Camera shake
var _camera: Camera2D
var _camera_base_offset: Vector2 = Vector2.ZERO
var _chase_shake_time: float = 0.0
var _shot_shake_time: float = 0.0
var _shot_shake_remaining: float = 0.0

# Programmatic health bar
var _health_bar: TextureProgressBar
var _health_bar_bg: NinePatchRect


func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	_spawn_pos = global_position
	_t = randf() * TAU
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = body_layer
	collision_mask = body_mask
	hurtbox.collision_layer = hurtbox_layer
	hurtbox.collision_mask = hurtbox_detects
	ground_check.collision_mask = body_mask
	ground_check.target_position = Vector2(0.0, ground_search_distance)
	if sprite_frames:
		sprite.sprite_frames = sprite_frames
	if projectile_scene == null and ResourceLoader.exists("res://ghost_enemy/ghost_projectile.tscn"):
		projectile_scene = load("res://ghost_enemy/ghost_projectile.tscn")
	_apply_scale(sprite_scale)
	_setup_health_bar()

	_camera = get_viewport().get_camera_2d()
	if _camera != null:
		_camera_base_offset = _camera.offset

	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(_on_animation_finished)
	hurtbox.area_entered.connect(_on_hurtbox_area_entered)

	_patrol_dir = 1 if randf() < 0.5 else -1
	_strafe_dir = _patrol_dir
	_face(_patrol_dir)
	_wait_timer = randf_range(0.3, patrol_wait_time)
	_play(&"idle")

	health_changed.emit(health, max_health)
	_update_health_bar()


# ------------------------------------------------------------------ camera shake
func _trigger_shot_camera_shake() -> void:
	_shot_shake_remaining = shot_shake_duration
	_shot_shake_time = 0.0


func _update_camera_shake(delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_2d()
		if _camera == null:
			return
		_camera_base_offset = _camera.offset

	var chase_shake := Vector2.ZERO
	if state == State.CHASE and enabled and chase_shake_strength > 0.0:
		_chase_shake_time += delta * chase_shake_speed
		chase_shake = Vector2(sin(_chase_shake_time * 1.7), cos(_chase_shake_time * 2.3)) * chase_shake_strength
	else:
		_chase_shake_time = 0.0

	var shot_shake := Vector2.ZERO
	if _shot_shake_remaining > 0.0:
		_shot_shake_remaining = maxf(_shot_shake_remaining - delta, 0.0)
		_shot_shake_time += delta * 55.0
		var fade := 1.0
		if shot_shake_duration > 0.0:
			fade = _shot_shake_remaining / shot_shake_duration
		shot_shake = Vector2(sin(_shot_shake_time * 1.7), cos(_shot_shake_time * 2.1)) * shot_shake_strength * fade

	_camera.offset = _camera_base_offset + chase_shake + shot_shake


# ------------------------------------------------------------------ health bar
func _setup_health_bar() -> void:
	var bar_node := Node2D.new()
	bar_node.name = "HealthBarNode"
	bar_node.position = Vector2(0, -150 * sprite_scale)
	add_child(bar_node)

	_health_bar_bg = NinePatchRect.new()
	_health_bar_bg.size = Vector2(60, 8)
	_health_bar_bg.position = Vector2(-30, 0)
	var bg_img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	bg_img.fill(Color(0.1, 0.1, 0.1, 0.8))
	_health_bar_bg.texture = ImageTexture.create_from_image(bg_img)
	bar_node.add_child(_health_bar_bg)

	_health_bar = TextureProgressBar.new()
	_health_bar.size = Vector2(56, 4)
	_health_bar.position = Vector2(-28, 2)
	_health_bar.max_value = max_health
	_health_bar.value = health
	_health_bar.nine_patch_stretch = true
	var fill_img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	fill_img.fill(Color(0.9, 0.2, 0.2, 1.0))
	_health_bar.texture_progress = ImageTexture.create_from_image(fill_img)
	bar_node.add_child(_health_bar)


func _update_health_bar() -> void:
	if not _health_bar:
		return
	_health_bar.max_value = max_health
	_health_bar.value = health
	var show_bar := health < max_health and state != State.DEAD
	_health_bar.visible = show_bar
	if _health_bar_bg:
		_health_bar_bg.visible = show_bar


# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	_t += delta
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_dodge_cd = maxf(_dodge_cd - delta, 0.0)
	_invincible = maxf(_invincible - delta, 0.0)

	if state == State.DEAD:
		velocity = velocity.move_toward(Vector2(0.0, -40.0), 600.0 * delta)
		move_and_slide()
		return

	_search_timer -= delta
	if _search_timer <= 0.0:
		_search_timer = 0.25
		_acquire_target()

	if enabled:
		if _dodge_t > 0.0:
			_dodge_t -= delta
			velocity = velocity.move_toward(Vector2.ZERO, 1800.0 * delta)
		else:
			match state:
				State.IDLE: _state_idle(delta)
				State.PATROL: _state_patrol(delta)
				State.CHASE: _state_chase(delta)
				State.ATTACK: _state_attack(delta)
				State.HURT: _state_hurt(delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	_update_camera_shake(delta)
	move_and_slide()
	_update_animation()
	if show_debug:
		queue_redraw()


# ------------------------------------------------------------------ flight
func _desired_y() -> float:
	if follow_target_height and is_instance_valid(target):
		return target.global_position.y - hover_height
	ground_check.force_raycast_update()
	if ground_check.is_colliding():
		return ground_check.get_collision_point().y - hover_height
	return _spawn_pos.y


func _hover(delta: float) -> void:
	var want := _desired_y() + sin(_t * hover_bob_speed) * hover_bob_amount
	var err := want - global_position.y
	var target_vy := clampf(err * 4.0, -vertical_speed, vertical_speed)
	velocity.y = move_toward(velocity.y, target_vy, vertical_acceleration * delta)


# ------------------------------------------------------------------ states
func _state_idle(delta: float) -> void:
	_hover(delta)
	_decelerate(delta)
	if _target_in_range(detection_range):
		_change_state(State.CHASE)
		return
	_wait_timer -= delta
	if patrol and _wait_timer <= 0.0:
		_change_state(State.PATROL)


func _state_patrol(delta: float) -> void:
	if _target_in_range(detection_range):
		_change_state(State.CHASE)
		return
	_hover(delta)
	var off := global_position.x - _spawn_pos.x
	var too_far := absf(off) > patrol_distance and int(signf(off)) == _patrol_dir
	if is_on_wall() or too_far:
		_patrol_dir = -_patrol_dir
		_face(_patrol_dir)
		velocity.x = 0.0
		_wait_timer = patrol_wait_time
		_change_state(State.IDLE)
		return
	_face(_patrol_dir)
	_move_horizontal(_patrol_dir, fly_speed, delta)


func _state_chase(delta: float) -> void:
	if not is_instance_valid(target) or not _target_in_range(lose_target_range):
		_change_state(State.IDLE)
		return
	var to := target.global_position - global_position
	var dir := int(signf(to.x)) if absf(to.x) > 8.0 else facing
	_face(dir)
	_hover(delta)

	if _attack_cd <= 0.0 and to.length() <= shoot_range:
		_start_attack()
		return

	var hd := absf(to.x)
	if hd > preferred_distance:
		_move_horizontal(dir, chase_speed, delta)
	elif hd < min_distance:
		_move_horizontal(-dir, chase_speed * 0.8, delta)
	elif strafe:
		_strafe_timer -= delta
		if _strafe_timer <= 0.0:
			_strafe_timer = randf_range(1.5, 3.5)
			_strafe_dir = -_strafe_dir
		_move_horizontal(_strafe_dir, strafe_speed, delta)
	else:
		_decelerate(delta)


func _state_attack(delta: float) -> void:
	_hover(delta)
	_decelerate(delta)
	if not _fired and is_instance_valid(target):
		_face(int(signf(target.global_position.x - global_position.x)))   # keep tracking until it fires


func _state_hurt(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, friction * 1.5 * delta)
	_hurt_timer -= delta
	if _hurt_timer <= 0.0:
		_change_state(State.CHASE if is_instance_valid(target) else State.IDLE)


func _start_attack() -> void:
	_change_state(State.ATTACK)
	_fired = false
	_attack_cd = shoot_cooldown
	_restart(&"shoot")


func _end_action() -> void:
	_change_state(State.CHASE if is_instance_valid(target) else State.IDLE)


func _change_state(new_state: State) -> void:
	if state == State.DEAD:
		return
	state = new_state
	if new_state == State.IDLE:
		_wait_timer = randf_range(0.5, maxf(patrol_wait_time, 0.6))
	state_changed.emit(int(new_state))


# ------------------------------------------------------------------ shooting
func _fire() -> void:
	if projectile_scene == null:
		return
	var origin := muzzle.global_position
	var aim := Vector2(facing, 0.0)
	if is_instance_valid(target):
		var tp := target.global_position
		if lead_target and target is CharacterBody2D:
			var t_hit := origin.distance_to(tp) / maxf(projectile_speed, 1.0)
			tp += (target as CharacterBody2D).velocity * t_hit
		aim = (tp - origin).normalized()
	var base := aim.angle()
	var n := maxi(projectile_count, 1)
	for i in n:
		var off := 0.0
		if n > 1:
			off = deg_to_rad(projectile_spread_degrees) * (float(i) / float(n - 1) - 0.5)
		var p := projectile_scene.instantiate()
		p.set("direction", Vector2.from_angle(base + off))
		p.set("speed", projectile_speed)
		p.set("damage", projectile_damage)
		p.set("lifetime", projectile_lifetime)
		p.set("homing_turn_rate", projectile_homing)
		p.set("hits_mask", projectile_hit_mask)
		p.set("target", target)
		p.set("shooter", self)
		get_tree().current_scene.add_child(p)
		p.global_position = origin
		projectile_fired.emit(p)
	_trigger_shot_camera_shake()


# ------------------------------------------------------------------ damage
## amount: damage taken. from_position: global position of the attacker (knockback direction).
func take_damage(amount: int = 1, from_position: Vector2 = Vector2.ZERO, knockback: float = -1.0) -> void:
	if state == State.DEAD or _invincible > 0.0:
		return
	health = maxi(health - amount, 0)
	damaged.emit(amount)
	health_changed.emit(health, max_health)
	_update_health_bar()

	var dir := -facing
	if from_position != Vector2.ZERO:
		dir = int(signf(global_position.x - from_position.x))
		if dir == 0:
			dir = -facing
	var kb := (knockback_force if knockback < 0.0 else knockback) * (1.0 - knockback_resistance)

	if health <= 0:
		_die(dir, kb)
		return
	_face(-dir)
	_dodge_t = 0.0
	_change_state(State.HURT)
	_hurt_timer = hurt_stun_time
	_invincible = invincible_time
	velocity = Vector2(dir * kb, -kb * 0.15)
	_restart(&"hurt")


func heal(amount: int) -> void:
	if state == State.DEAD:
		return
	health = mini(health + amount, max_health)
	health_changed.emit(health, max_health)
	_update_health_bar()


func is_dead() -> bool:
	return state == State.DEAD


func _die(dir: int, kb: float) -> void:
	state = State.DEAD
	state_changed.emit(int(state))
	collision_layer = 0
	hurtbox.set_deferred("monitorable", false)
	hurtbox.set_deferred("monitoring", false)
	velocity = Vector2(dir * kb * 0.4, -kb * 0.1)
	_face(-dir)
	died.emit(self)

	_shift_completion_saved = _save_shift_completion()
	_update_health_bar()

	if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"death"):
		sprite.sprite_frames.set_animation_loop(&"death", false)
		sprite.play(&"death")
	else:
		_on_death_finished()


func _save_shift_completion() -> bool:
	var save := ConfigFile.new()
	var load_error := save.load(SHIFT_COMPLETION_PATH)
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		push_error("GhostEnemy: Could not read shift completion save file.")
		return false
	save.set_value(SHIFT_COMPLETION_SECTION, SHIFT_COMPLETION_KEY, true)
	var save_error := save.save(SHIFT_COMPLETION_PATH)
	if save_error != OK:
		push_error("GhostEnemy: Could not save shift completion. Error code: %s" % save_error)
		return false
	return true


func _on_death_finished() -> void:
	death_animation_finished.emit(self)

	if _shift_completion_saved and not _scene_transition_started:
		if next_room_path.is_empty():
			push_error("GhostEnemy: Assign Next Room Path in the Inspector.")
			return
		if completion_animation == null:
			push_error("GhostEnemy: Assign the Completion Animation in the Inspector.")
			return
		if completion_animation.sprite_frames == null:
			push_error("GhostEnemy: Completion AnimatedSprite2D has no SpriteFrames.")
			return
		if not completion_animation.sprite_frames.has_animation(&"complete"):
			push_error("GhostEnemy: Completion animation must be named 'complete'.")
			return

		_scene_transition_started = true
		completion_animation.sprite_frames.set_animation_loop(&"complete", false)
		completion_animation.play(&"complete")
		await completion_animation.animation_finished
		if not is_inside_tree():
			return
		var error := get_tree().change_scene_to_file(next_room_path)
		if error != OK:
			_scene_transition_started = false
			push_error("GhostEnemy: Could not open next room. Error code: %s" % error)
		return

	if not free_on_death:
		return
	await get_tree().create_timer(corpse_time).timeout
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(sprite, "modulate:a", 0.0, fade_time)
	await tw.finished
	queue_free()


func _try_dodge_incoming_attack() -> bool:
	if not can_dodge_attacks or _dodge_cd > 0.0:
		return false
	if state == State.DEAD or state == State.HURT or state == State.ATTACK:
		return false
	if randf() > dodge_chance:
		return false
	_dodge_cd = dodge_cooldown
	_dodge_t = 0.22
	var up_or_down := -1.0 if randf() < 0.5 else 1.0
	velocity = Vector2(-facing * 0.35, up_or_down).normalized() * dodge_speed
	return true


func _on_hurtbox_area_entered(area: Area2D) -> void:
	if not area.is_in_group(hurt_by_group):
		return
	if _try_dodge_incoming_attack():
		return
	var dmg := 1
	if area.get("damage") != null:
		dmg = int(area.get("damage"))
	elif area.has_meta("damage"):
		dmg = int(area.get_meta("damage"))
	take_damage(dmg, area.global_position)


# ------------------------------------------------------------------ animation
func _on_frame_changed() -> void:
	if sprite.animation == &"shoot" and state == State.ATTACK and not _fired and sprite.frame >= shoot_fire_frame:
		_fired = true
		_fire()


func _on_animation_finished() -> void:
	match sprite.animation:
		&"shoot":
			if state == State.ATTACK:
				if not _fired:
					_fired = true
					_fire()
				_end_action()
		&"death":
			_on_death_finished()


func _update_animation() -> void:
	if state == State.DEAD or state == State.ATTACK or state == State.HURT:
		return
	var anim: StringName = &"fly" if velocity.length() > 60.0 else &"idle"
	_play(anim)


func _play(anim: StringName) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim):
		return
	if sprite.animation != anim:
		sprite.play(anim)


func _restart(anim: StringName) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim):
		return
	sprite.play(anim)
	sprite.set_frame_and_progress(0, 0.0)


# ------------------------------------------------------------------ helpers
func _face(dir: int) -> void:
	if dir == 0:
		return
	facing = dir
	pivot.scale.x = float(dir) if faces_right_by_default else -float(dir)


func _move_horizontal(dir: int, speed: float, delta: float) -> void:
	velocity.x = move_toward(velocity.x, dir * speed, acceleration * delta)


func _decelerate(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, friction * delta)


func _acquire_target() -> void:
	if is_instance_valid(target):
		return
	target = null
	if not target_path.is_empty():
		target = get_node_or_null(target_path) as Node2D
	if target == null:
		target = get_tree().get_first_node_in_group(target_group) as Node2D


func _target_in_range(r: float) -> bool:
	return is_instance_valid(target) and global_position.distance_to(target.global_position) <= r


func _apply_scale(k: float) -> void:
	sprite.scale = Vector2.ONE * k
	sprite.position = Vector2.ZERO
	for n in [body_shape, $Hurtbox/CollisionShape2D]:
		var cs := n as CollisionShape2D
		var sh: Shape2D = cs.shape.duplicate()
		if sh is RectangleShape2D:
			(sh as RectangleShape2D).size *= k
		elif sh is CapsuleShape2D:
			(sh as CapsuleShape2D).radius *= k
			(sh as CapsuleShape2D).height *= k
		elif sh is CircleShape2D:
			(sh as CircleShape2D).radius *= k
		cs.shape = sh
		cs.position *= k
	muzzle.position *= k


func _draw() -> void:
	if not show_debug:
		return
	draw_arc(Vector2.ZERO, detection_range, 0.0, TAU, 96, Color(1, 1, 0, 0.35), 2.0)
	draw_arc(Vector2.ZERO, shoot_range, 0.0, TAU, 96, Color(1, 0, 0, 0.5), 2.0)
	draw_arc(Vector2.ZERO, preferred_distance, 0.0, TAU, 64, Color(0, 0.8, 1, 0.4), 2.0)
	draw_arc(Vector2.ZERO, min_distance, 0.0, TAU, 64, Color(0, 0.4, 1, 0.4), 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(-60, -200), State.keys()[state], HORIZONTAL_ALIGNMENT_LEFT, -1, 36)
