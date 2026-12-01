
class_name MonsterEnemy_1
extends CharacterBody2D
## Drop-in ground monster enemy (Godot 4.x).
## Instance monster.tscn, set the exports in the Inspector, done.
## Needs a node in the group "player" (change `target_group`) to chase/attack.
## To damage the monster call: monster.take_damage(amount, attacker_global_position)

signal health_changed(current: int, maximum: int)
signal damaged(amount: int)
signal died(enemy: MonsterEnemy)
signal death_animation_finished(enemy: MonsterEnemy)
signal attacked_target(target: Node, damage: int)
signal state_changed(new_state: int)

enum State { IDLE, PATROL, CHASE, ATTACK, JUMP_ATTACK, HURT, DEAD }

@export_group("Stats")
@export var max_health: int = 60
@export var attack_damage: int = 10
@export var jump_attack_damage: int = 18
@export var knockback_force: float = 450.0
@export_range(0.0, 1.0) var knockback_resistance: float = 0.0
@export var hurt_stun_time: float = 0.35
@export var invincible_time: float = 0.15

@export_group("Movement")
@export var walk_speed: float = 170.0
@export var run_speed: float = 360.0
@export var acceleration: float = 1800.0
@export var friction: float = 2400.0
@export var gravity: float = 2200.0
@export var jump_velocity: float = -900.0
@export var can_hop_obstacles: bool = true

@export_group("AI")
@export var enabled: bool = true
@export var target_group: StringName = &"player"
@export var target_path: NodePath
@export var detection_range: float = 900.0
@export var lose_target_range: float = 1400.0
@export var run_when_chasing: bool = true
@export var patrol: bool = true
@export var patrol_distance: float = 400.0
@export var patrol_wait_time: float = 1.5
@export var avoid_ledges: bool = true

@export_group("Attack")
@export var attack_range: float = 230.0
@export var attack_vertical_tolerance: float = 200.0
@export var attack_cooldown: float = 1.2
@export var attack_lunge_speed: float = 220.0
@export var attack_hit_frames: Vector2i = Vector2i(3, 4)

@export_group("Jump Attack")
@export var use_jump_attack: bool = true
@export var jump_attack_min_range: float = 350.0
@export var jump_attack_max_range: float = 750.0
@export var jump_attack_cooldown: float = 3.5
@export var jump_attack_velocity: float = -1000.0
@export var jump_attack_max_speed: float = 650.0
@export var jump_attack_hit_frames: Vector2i = Vector2i(4, 5)
@export var jump_attack_launch_frame: int = 1
@export var jump_attack_apex_frame: int = 3
@export var jump_attack_land_frame: int = 6

@export_group("Dodge")
@export var can_dodge_attacks: bool = true
@export_range(0.0, 1.0, 0.01) var dodge_chance: float = 0.30
@export var dodge_cooldown: float = 1.0
@export var dodge_jump_velocity_min: float = -1050.0
@export var dodge_jump_velocity_max: float = -480.0

@export_group("Camera Shake")
@export var chase_shake_strength: float = 1.5
@export var chase_shake_speed: float = 18.0
@export var jump_shake_strength: float = 4.0
@export var jump_shake_duration: float = 0.2

@export_group("Visuals")
@export var sprite_frames: SpriteFrames
@export var sprite_scale: float = 1.0
@export var faces_right_by_default: bool = true
@export var free_on_death: bool = true
@export var corpse_time: float = 2.0
@export var fade_time: float = 1.0
@export var show_debug: bool = false

@export_group("Level Progression")
@export_file("*.tscn") var next_room_path: String = ""
@export var completion_animation: AnimatedSprite2D

const SHIFT_COMPLETION_PATH: String = "res://shift_1_completed.cfg"
const SHIFT_COMPLETION_SECTION: String = "progress"
const SHIFT_COMPLETION_KEY: String = "shift_1_completed"

var _shift_completion_saved: bool = false
var _scene_transition_started: bool = false

@export_group("Physics Layers (bit values)")
@export_flags_2d_physics var body_layer: int = 4
@export_flags_2d_physics var body_mask: int = 1
@export_flags_2d_physics var hitbox_hits: int = 2
@export_flags_2d_physics var hurtbox_layer: int = 4
@export_flags_2d_physics var hurtbox_detects: int = 8
@export var hurt_by_group: StringName = &"player_attack"

@onready var pivot: Node2D = $Pivot
@onready var sprite: AnimatedSprite2D = $Pivot/AnimatedSprite2D
@onready var hitbox: Area2D = $Pivot/Hitbox
@onready var ledge_check: RayCast2D = $Pivot/LedgeCheck
@onready var hurtbox: Area2D = $Hurtbox
@onready var body_shape: CollisionShape2D = $CollisionShape2D

var state: State = State.IDLE
var health: int = 0
var facing: int = 1
var target: Node2D

var _spawn_x: float = 0.0
var _patrol_dir: int = 1
var _wait_timer: float = 0.0
var _attack_cd: float = 0.0
var _jump_cd: float = 0.0
var _dodge_cd: float = 0.0
var _invincible: float = 0.0
var _hurt_timer: float = 0.0
var _search_timer: float = 0.0
var _air_phase: int = 0
var _jump_t: float = 0.0
var _air_time: float = 0.0
var _landing: bool = false
var _hit_list: Array[Node] = []

# Camera shake
var _camera: Camera2D
var _camera_base_offset: Vector2 = Vector2.ZERO
var _chase_shake_time: float = 0.0
var _jump_shake_time: float = 0.0
var _jump_shake_remaining: float = 0.0

# Programmatic Health Bar variables
var _health_bar: TextureProgressBar
var _health_bar_bg: NinePatchRect


func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	_spawn_x = global_position.x
	collision_layer = body_layer
	collision_mask = body_mask
	hitbox.collision_layer = 0
	hitbox.collision_mask = hitbox_hits
	hitbox.monitoring = false
	hurtbox.collision_layer = hurtbox_layer
	hurtbox.collision_mask = hurtbox_detects
	ledge_check.collision_mask = body_mask

	if sprite_frames:
		sprite.sprite_frames = sprite_frames

	_apply_scale(sprite_scale)
	_setup_health_bar()

	# Find the active camera.
	_camera = get_viewport().get_camera_2d()
	if _camera != null:
		_camera_base_offset = _camera.offset

	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(_on_animation_finished)
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	hitbox.area_entered.connect(_on_hitbox_area_entered)
	hurtbox.area_entered.connect(_on_hurtbox_area_entered)

	_patrol_dir = 1 if randf() < 0.5 else -1
	_face(_patrol_dir)
	_wait_timer = randf_range(0.3, patrol_wait_time)
	sprite.play(&"idle")

	health_changed.emit(health, max_health)
	_update_health_bar()


# ------------------------------------------------------------------ camera shake

func _trigger_jump_camera_shake() -> void:
	_jump_shake_remaining = jump_shake_duration
	_jump_shake_time = 0.0


func _update_camera_shake(delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_2d()

		if _camera == null:
			return

		_camera_base_offset = _camera.offset

	var chase_shake := Vector2.ZERO

	if state == State.CHASE and enabled:
		_chase_shake_time += delta * chase_shake_speed

		chase_shake = Vector2(
			sin(_chase_shake_time * 1.7),
			cos(_chase_shake_time * 2.3)
		) * chase_shake_strength
	else:
		_chase_shake_time = 0.0

	var jump_shake := Vector2.ZERO

	if _jump_shake_remaining > 0.0:
		_jump_shake_remaining = maxf(
			_jump_shake_remaining - delta,
			0.0
		)

		_jump_shake_time += delta * 55.0

		var fade := 1.0
		if jump_shake_duration > 0.0:
			fade = _jump_shake_remaining / jump_shake_duration

		jump_shake = Vector2(
			sin(_jump_shake_time * 1.7),
			cos(_jump_shake_time * 2.1)
		) * jump_shake_strength * fade

	_camera.offset = _camera_base_offset + chase_shake + jump_shake


# ------------------------------------------------------------------ health bar setup

func _setup_health_bar() -> void:
	var bar_node = Node2D.new()
	bar_node.name = "HealthBarNode"
	bar_node.position = Vector2(0, -130 * sprite_scale)
	add_child(bar_node)

	_health_bar_bg = NinePatchRect.new()
	_health_bar_bg.size = Vector2(60, 8)
	_health_bar_bg.position = Vector2(-30, 0)

	var bg_img = Image.create(2, 2, false, Image.FORMAT_RGBA8)
	bg_img.fill(Color(0.1, 0.1, 0.1, 0.8))
	_health_bar_bg.texture = ImageTexture.create_from_image(bg_img)
	bar_node.add_child(_health_bar_bg)

	_health_bar = TextureProgressBar.new()
	_health_bar.size = Vector2(56, 4)
	_health_bar.position = Vector2(-28, 2)
	_health_bar.max_value = max_health
	_health_bar.value = health
	_health_bar.nine_patch_stretch = true

	var fill_img = Image.create(2, 2, false, Image.FORMAT_RGBA8)
	fill_img.fill(Color(0.9, 0.2, 0.2, 1.0))
	_health_bar.texture_progress = ImageTexture.create_from_image(fill_img)
	bar_node.add_child(_health_bar)


func _update_health_bar() -> void:
	if not _health_bar:
		return

	_health_bar.max_value = max_health
	_health_bar.value = health

	var visible_cond = (health < max_health and state != State.DEAD)
	_health_bar.visible = visible_cond

	if _health_bar_bg:
		_health_bar_bg.visible = visible_cond


# ------------------------------------------------------------------ main loop

func _physics_process(delta: float) -> void:
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_jump_cd = maxf(_jump_cd - delta, 0.0)
	_dodge_cd = maxf(_dodge_cd - delta, 0.0)
	_invincible = maxf(_invincible - delta, 0.0)

	if not is_on_floor():
		velocity.y += gravity * delta

	if state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
		move_and_slide()
		return

	_search_timer -= delta
	if _search_timer <= 0.0:
		_search_timer = 0.25
		_acquire_target()

	if enabled:
		match state:
			State.IDLE: _state_idle(delta)
			State.PATROL: _state_patrol(delta)
			State.CHASE: _state_chase(delta)
			State.ATTACK: _state_attack(delta)
			State.JUMP_ATTACK: _state_jump_attack(delta)
			State.HURT: _state_hurt(delta)
	else:
		_decelerate(delta)

	_update_camera_shake(delta)

	move_and_slide()
	_track_air(delta)
	_update_animation()

	if show_debug:
		queue_redraw()


# ------------------------------------------------------------------ states

func _state_idle(delta: float) -> void:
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

	var off := global_position.x - _spawn_x
	var too_far := absf(off) > patrol_distance and int(signf(off)) == _patrol_dir
	var ledge := avoid_ledges and is_on_floor() and not ledge_check.is_colliding()

	if is_on_wall() or ledge or too_far:
		_patrol_dir = -_patrol_dir
		_face(_patrol_dir)
		velocity.x = 0.0
		_wait_timer = patrol_wait_time
		_change_state(State.IDLE)
		return

	_face(_patrol_dir)
	_move_horizontal(_patrol_dir, walk_speed, delta)


func _state_chase(delta: float) -> void:
	if not is_instance_valid(target) or not _target_in_range(lose_target_range):
		_change_state(State.IDLE)
		return

	var dx := target.global_position.x - global_position.x
	var dy := target.global_position.y - global_position.y
	var dir := int(signf(dx)) if absf(dx) > 8.0 else facing

	_face(dir)

	if is_on_floor():
		if _attack_cd <= 0.0 and absf(dx) <= attack_range and absf(dy) <= attack_vertical_tolerance:
			_start_attack()
			return

		if use_jump_attack and _jump_cd <= 0.0 and absf(dx) >= jump_attack_min_range and absf(dx) <= jump_attack_max_range:
			_start_jump_attack()
			return

	if absf(dx) <= attack_range * 0.7:
		_decelerate(delta)
	else:
		_move_horizontal(dir, run_speed if run_when_chasing else walk_speed, delta)

	if can_hop_obstacles and is_on_floor() and is_on_wall() and absf(dx) > attack_range:
		velocity.y = jump_velocity
		_trigger_jump_camera_shake()


func _state_attack(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, friction * delta)


func _state_jump_attack(delta: float) -> void:
	match _air_phase:
		0, 2:
			velocity.x = move_toward(velocity.x, 0.0, friction * delta)

		1:
			_jump_t += delta

			if not sprite.is_playing() and sprite.frame == jump_attack_apex_frame and velocity.y >= 0.0:
				sprite.play()

			if _jump_t > 0.12 and is_on_floor():
				_air_phase = 2
				velocity.x = 0.0
				_set_hit_active(false)
				sprite.frame = jump_attack_land_frame
				sprite.play()


func _state_hurt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, friction * 0.5 * delta)
	_hurt_timer -= delta

	if _hurt_timer <= 0.0 and is_on_floor():
		_change_state(State.CHASE if is_instance_valid(target) else State.IDLE)


func _start_attack() -> void:
	_change_state(State.ATTACK)
	_hit_list.clear()
	velocity.x = 0.0
	_attack_cd = attack_cooldown
	sprite.play(&"attack")


func _start_jump_attack() -> void:
	_change_state(State.JUMP_ATTACK)
	_hit_list.clear()
	velocity.x = 0.0
	_air_phase = 0
	_jump_cd = jump_attack_cooldown
	sprite.play(&"jump_attack")


func _launch_jump_attack() -> void:
	_air_phase = 1
	_jump_t = 0.0

	var dx := 0.0

	if is_instance_valid(target):
		dx = target.global_position.x - global_position.x

	var t_air := maxf(2.0 * absf(jump_attack_velocity) / gravity, 0.1)

	velocity.x = clampf(dx / t_air, -jump_attack_max_speed, jump_attack_max_speed)
	velocity.y = jump_attack_velocity

	_trigger_jump_camera_shake()

	if absf(velocity.x) > 1.0:
		_face(int(signf(velocity.x)))


func _end_action() -> void:
	_set_hit_active(false)
	velocity.x = 0.0
	_change_state(State.CHASE if is_instance_valid(target) else State.IDLE)


func _change_state(new_state: State) -> void:
	if state == State.DEAD:
		return

	state = new_state
	_landing = false

	if new_state != State.ATTACK and new_state != State.JUMP_ATTACK:
		_set_hit_active(false)

	if new_state == State.IDLE:
		_wait_timer = randf_range(0.5, maxf(patrol_wait_time, 0.6))

	state_changed.emit(int(new_state))


# ------------------------------------------------------------------ damage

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
	_change_state(State.HURT)
	_hurt_timer = hurt_stun_time
	_invincible = invincible_time
	velocity = Vector2(dir * kb, -kb * 0.35)
	sprite.play(&"hurt")


func heal(amount: int) -> void:
	if state == State.DEAD:
		return

	health = mini(health + amount, max_health)
	health_changed.emit(health, max_health)
	_update_health_bar()


func is_dead() -> bool:
	return state == State.DEAD


func _die(dir: int, kb: float) -> void:
	_set_hit_active(false)
	hitbox.set_deferred("monitorable", false)
	state = State.DEAD
	state_changed.emit(int(state))
	collision_layer = 0
	hurtbox.set_deferred("monitorable", false)
	hurtbox.set_deferred("monitoring", false)
	velocity = Vector2(dir * kb * 0.6, -kb * 0.25)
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
		push_error("MonsterEnemy: Could not read shift completion save file.")
		return false

	save.set_value(SHIFT_COMPLETION_SECTION, SHIFT_COMPLETION_KEY, true)

	var save_error := save.save(SHIFT_COMPLETION_PATH)

	if save_error != OK:
		push_error("MonsterEnemy: Could not save shift completion. Error code: %s" % save_error)
		return false

	return true


func _on_death_finished() -> void:
	death_animation_finished.emit(self)

	if _shift_completion_saved and not _scene_transition_started:
		if next_room_path.is_empty():
			push_error("MonsterEnemy: Assign Next Room Path in the Inspector.")
			return

		if completion_animation == null:
			push_error("MonsterEnemy: Assign the Completion Animation in the Inspector.")
			return

		if completion_animation.sprite_frames == null:
			push_error("MonsterEnemy: Completion AnimatedSprite2D has no SpriteFrames.")
			return

		if not completion_animation.sprite_frames.has_animation(&"complete"):
			push_error("MonsterEnemy: Completion animation must be named 'complete'.")
			return

		_scene_transition_started = true

		completion_animation.sprite_frames.set_animation_loop(&"complete", false)
		completion_animation.play(&"complete")

		# Wait for the exported completion animation to finish.
		await completion_animation.animation_finished

		if not is_inside_tree():
			return

		var error := get_tree().change_scene_to_file(next_room_path)

		if error != OK:
			_scene_transition_started = false
			push_error("MonsterEnemy: Could not open next room. Error code: %s" % error)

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


# ------------------------------------------------------------------ hit detection

func _set_hit_active(on: bool) -> void:
	if on and not hitbox.monitoring:
		_hit_list.clear()

	hitbox.set_deferred("monitoring", on)


func _on_hitbox_body_entered(body: Node) -> void:
	_try_hit(body)


func _on_hitbox_area_entered(area: Area2D) -> void:
	var p := area.get_parent()
	_try_hit(p if p != null else area)


func _try_hit(victim: Node) -> void:
	if victim == self or _hit_list.has(victim):
		return

	if not (victim.is_in_group(target_group) or victim.has_method("take_damage")):
		return

	_hit_list.append(victim)
	var dmg := jump_attack_damage if state == State.JUMP_ATTACK else attack_damage

	if victim.has_method("take_damage"):
		var argc := 1

		for m in victim.get_method_list():
			if m["name"] == "take_damage":
				argc = (m["args"] as Array).size()
				break

		if argc >= 2:
			victim.call("take_damage", dmg, global_position)
		else:
			victim.call("take_damage", dmg)

	attacked_target.emit(victim, dmg)


func _try_dodge_incoming_attack() -> bool:
	if not can_dodge_attacks:
		return false

	if _dodge_cd > 0.0 or not is_on_floor():
		return false

	if state == State.DEAD or state == State.HURT or state == State.ATTACK or state == State.JUMP_ATTACK:
		return false

	# The enemy only attempts a dodge 30% of eligible incoming hits.
	if randf() > dodge_chance:
		return false

	_dodge_cd = dodge_cooldown

	# Random jump strength creates close calls as well as cleaner dodges.
	velocity.y = randf_range(
		minf(dodge_jump_velocity_min, dodge_jump_velocity_max),
		maxf(dodge_jump_velocity_min, dodge_jump_velocity_max)
	)

	_trigger_jump_camera_shake()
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
	var f := sprite.frame

	match sprite.animation:
		&"attack":
			if state != State.ATTACK:
				return

			_set_hit_active(f >= attack_hit_frames.x and f <= attack_hit_frames.y)

			if f == attack_hit_frames.x:
				velocity.x = facing * attack_lunge_speed

		&"jump_attack":
			if state != State.JUMP_ATTACK:
				return

			_set_hit_active(_air_phase == 1 and f >= jump_attack_hit_frames.x and f <= jump_attack_hit_frames.y)

			if f == jump_attack_launch_frame and _air_phase == 0:
				_launch_jump_attack()

			elif f == jump_attack_apex_frame and _air_phase == 1 and velocity.y < 0.0:
				sprite.pause()

			elif f >= jump_attack_land_frame and _air_phase == 1:
				sprite.frame = jump_attack_land_frame - 1
				sprite.pause()


func _on_animation_finished() -> void:
	match sprite.animation:
		&"attack":
			if state == State.ATTACK:
				_end_action()

		&"jump_attack":
			if state == State.JUMP_ATTACK:
				_end_action()

		&"land":
			_landing = false

		&"death":
			_on_death_finished()


func _update_animation() -> void:
	if state == State.DEAD or state == State.ATTACK or state == State.JUMP_ATTACK or state == State.HURT:
		return

	var anim: StringName

	if not is_on_floor():
		anim = &"jump" if velocity.y < 0.0 else &"fall"

	elif _landing:
		return

	elif absf(velocity.x) > run_speed * 0.75:
		anim = &"run"

	elif absf(velocity.x) > 10.0:
		anim = &"walk"

	else:
		anim = &"idle"

	if sprite.animation != anim:
		sprite.play(anim)


func _track_air(delta: float) -> void:
	if is_on_floor():
		if _air_time > 0.3 and (state == State.IDLE or state == State.PATROL or state == State.CHASE):
			_landing = true
			sprite.play(&"land")

		_air_time = 0.0
	else:
		_air_time += delta


# ------------------------------------------------------------------ helpers

func _face(dir: int) -> void:
	if dir == 0:
		return

	facing = dir
	var s := float(dir) if faces_right_by_default else -float(dir)
	pivot.scale.x = s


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
	sprite.position = Vector2(0.0, -80.0 * k)

	for n in [body_shape, $Pivot/Hitbox/CollisionShape2D, $Hurtbox/CollisionShape2D]:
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

	ledge_check.position *= k
	ledge_check.target_position *= k


func _draw() -> void:
	if not show_debug:
		return

	var c := Vector2(0, -100)

	draw_arc(c, detection_range, 0.0, TAU, 96, Color(1, 1, 0, 0.35), 2.0)
	draw_arc(c, attack_range, 0.0, TAU, 64, Color(1, 0, 0, 0.5), 2.0)
	draw_arc(c, jump_attack_min_range, 0.0, TAU, 64, Color(0, 0.6, 1, 0.4), 2.0)
	draw_arc(c, jump_attack_max_range, 0.0, TAU, 96, Color(0, 0.6, 1, 0.4), 2.0)

	draw_string(
		ThemeDB.fallback_font,
		Vector2(-60, -320),
		State.keys()[state],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		36
	)
