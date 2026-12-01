extends CharacterBody2D
## Player: double jump + monster-buster gun, built to work with MonsterEnemy.

signal health_changed(current: int, maximum: int)
signal died
signal shot_fired
signal double_jumped

@export_group("Movement")
@export var speed: float = 250.0
@export var sprint_speed: float = 400.0
@export var gravity: float = 1000.0

@export_group("Jump")
@export var jump_velocity: float = -400.0
@export var double_jump_velocity: float = -380.0
@export var max_jumps: int = 2
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.1

@export_group("Gun")
@export var gun_enabled: bool = true
@export var bolt_scene: PackedScene
@export var gun_damage: int = 12
@export var fire_rate: float = 4.0
@export var hold_to_fire: bool = true
@export var bolt_speed: float = 1400.0
@export var bolt_lifetime: float = 1.0
@export var bolt_pierce: int = 0
@export var recoil_kick: float = 8.0
@export var muzzle_flash_time: float = 0.05
@export var default_muzzle: Vector2 = Vector2(60.0, -10.0)

@export_group("Health")
@export var max_health: int = 100
@export var invincible_time: float = 0.8
@export var hurt_stun_time: float = 0.25
@export var knockback: Vector2 = Vector2(300.0, -250.0)
@export var reload_on_death: bool = false
@export var reload_delay: float = 1.5

@export_group("Death Settings")
@export var death_animation: AnimatedSprite2D
@export_file("*.tscn") var death_scene_path: String = ""

@export_group("Melee")
@export var attack_damage: int = 15
@export var attack_windup: float = 0.10
@export var attack_active_time: float = 0.20
@export var attack_duration: float = 0.40
@export var attack_move_multiplier: float = 0.3
@export var attack_size: Vector2 = Vector2(70.0, 60.0)
@export var attack_offset: Vector2 = Vector2(50.0, -30.0)

@export_group("Physics Layers (bit values)")
@export_flags_2d_physics var body_layer: int = 2
@export_flags_2d_physics var body_mask: int = 1
@export_flags_2d_physics var attack_layer: int = 8


const MUZZLES := {
	"Idle": [Vector2(18, 14), Vector2(14, 14), Vector2(10, 14), Vector2(14, 14), Vector2(14, 18), Vector2(14, 18), Vector2(18, 18), Vector2(22, 18), Vector2(22, 18), Vector2(22, 18)],
	"Walk": [Vector2(82, 10), Vector2(62, 10), Vector2(38, 6), Vector2(30, 2), Vector2(26, 6), Vector2(30, 14), Vector2(46, 10), Vector2(62, 6), Vector2(74, -2), Vector2(86, -6)],
	"Sprint": [Vector2(106, -10), Vector2(82, 14), Vector2(46, 14), Vector2(30, -10), Vector2(30, -18), Vector2(30, -6), Vector2(46, 10), Vector2(86, 6), Vector2(106, -18), Vector2(90, -22)],
	"Jump": [Vector2(6, -2), Vector2(22, -6), Vector2(-2, -26), Vector2(2, -42), Vector2(30, -46), Vector2(30, -46)],
}

## Set to false once the death bug is solved.
const DEBUG_DEATH := true


@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var health: int = 0
var facing: int = 1
var dead: bool = false

var _invincible: float = 0.0
var _stun: float = 0.0
var _attack_t: float = -1.0
var _attack_area: Area2D
var _jumps_left: int = 0
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _fire_cd: float = 0.0
var _kick_tween: Tween
var _death_start_ms: int = 0

# Shared firing lock: prevents two player instances from
# spawning bolts during the same physics frame.
static var _last_shot_physics_frame: int = -1


func _ready() -> void:
	add_to_group("player")

	health = max_health
	collision_layer = body_layer
	collision_mask = body_mask
	_jumps_left = max_jumps

	_ensure_actions()
	_resolve_bolt_scene()
	_build_attack_area()

	if death_animation:
		if DEBUG_DEATH:
			print("[DEATH] _ready on %s (instance id %d) is hiding+stopping death_animation %s" % [get_path(), get_instance_id(), death_animation.get_path()])
		death_animation.visible = false
		death_animation.stop()

	health_changed.emit(health, max_health)


func _resolve_bolt_scene() -> void:
	if bolt_scene != null:
		return

	var script_dir: String = (get_script() as Script).resource_path.get_base_dir()
	var local_bolt := script_dir.path_join("bolt.tscn")

	if ResourceLoader.exists(local_bolt):
		bolt_scene = load(local_bolt)
	elif ResourceLoader.exists("res://player2d/bolt.tscn"):
		bolt_scene = load("res://player2d/bolt.tscn")
	else:
		push_warning("Player2D: bolt.tscn not found! Assign Bolt Scene in Inspector.")


# PHYSICS
func _physics_process(delta: float) -> void:
	if dead:
		return

	_invincible = maxf(_invincible - delta, 0.0)
	_stun = maxf(_stun - delta, 0.0)
	_fire_cd = maxf(_fire_cd - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	if not is_on_floor():
		velocity.y += gravity * delta

	# Blink while invincible.
	sprite.modulate.a = 0.4 if (_invincible > 0.0 and Engine.get_physics_frames() % 6 < 3) else 1.0

	# Ground / coyote / jump bookkeeping.
	if is_on_floor():
		_coyote = coyote_time
		_jumps_left = max_jumps
	else:
		_coyote = maxf(_coyote - delta, 0.0)

		if _coyote <= 0.0 and _jumps_left == max_jumps:
			_jumps_left = max_jumps - 1

	var direction := 0.0
	var is_sprinting := false

	if _stun > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
	else:
		direction = Input.get_axis("move_left", "move_right")

		# Sprint.
		is_sprinting = Input.is_action_pressed("sprint") and direction != 0.0
		var current_speed := sprint_speed if is_sprinting else speed

		if _attack_t >= 0.0:
			current_speed *= attack_move_multiplier

		velocity.x = direction * current_speed

		# Jump + double jump.
		if Input.is_action_just_pressed("jump"):
			_jump_buffer = jump_buffer_time

		if _jump_buffer > 0.0 and _try_jump():
			_jump_buffer = 0.0

		# Facing direction.
		if _attack_t < 0.0:
			if direction < 0.0:
				_set_facing(-1)
			elif direction > 0.0:
				_set_facing(1)

		# Melee.
		if Input.is_action_just_pressed("attack") and _attack_t < 0.0:
			_attack_t = 0.0

		# Gun.
		if gun_enabled:
			var wants_fire := Input.is_action_pressed("shoot") if hold_to_fire else Input.is_action_just_pressed("shoot")

			if wants_fire and _fire_cd <= 0.0:
				_shoot()

	_update_attack(delta)

	# Animation priority.
	if _stun > 0.0:
		play_animation("Hurt")
	elif _attack_t >= 0.0:
		play_animation("Attack")
	elif not is_on_floor():
		play_animation("Jump")
	elif direction == 0.0:
		play_animation("Idle")
	elif is_sprinting:
		play_animation("Sprint")
	else:
		play_animation("Walk")

	move_and_slide()


# JUMPING
func _try_jump() -> bool:
	if _coyote > 0.0:
		velocity.y = jump_velocity
		_coyote = 0.0
		_jumps_left = max_jumps - 1
		return true

	if _jumps_left > 0:
		velocity.y = double_jump_velocity
		_jumps_left -= 1
		_on_air_jump()
		return true

	return false


func _on_air_jump() -> void:
	double_jumped.emit()

	if sprite.sprite_frames.has_animation("Jump"):
		sprite.play("Jump")
		sprite.set_frame_and_progress(0, 0.0)


# GUN
func _muzzle_local() -> Vector2:
	var m := default_muzzle
	var frames: Array = MUZZLES.get(String(sprite.animation), [])

	if frames.size() > 0:
		m = frames[mini(sprite.frame, frames.size() - 1)]

	return Vector2(m.x * facing, m.y)


func _shoot() -> void:
	# Prevent duplicate shots in the same physics frame.
	var current_frame := Engine.get_physics_frames()

	if current_frame == _last_shot_physics_frame:
		return

	if dead or not gun_enabled:
		return

	_last_shot_physics_frame = current_frame
	_fire_cd = 1.0 / maxf(fire_rate, 0.01)

	var m := _muzzle_local()

	if bolt_scene:
		var bolt := bolt_scene.instantiate()

		bolt.set("direction", Vector2(facing, 0.0))
		bolt.set("damage", gun_damage)
		bolt.set("speed", bolt_speed)
		bolt.set("lifetime", bolt_lifetime)
		bolt.set("pierce", bolt_pierce)

		get_tree().current_scene.add_child(bolt)
		bolt.global_position = to_global(m)

		_ignore_player_collision(bolt)

	_muzzle_flash(m)
	_recoil()
	shot_fired.emit()


func _ignore_player_collision(node: Node) -> void:
	if node is PhysicsBody2D:
		node.add_collision_exception_with(self)

	if node is CollisionObject2D:
		node.collision_mask &= ~body_layer

	for child in node.get_children():
		_ignore_player_collision(child)


func _muzzle_flash(m: Vector2) -> void:
	var flash := Polygon2D.new()

	flash.polygon = PackedVector2Array([
		Vector2(-8, 0), Vector2(0, -12), Vector2(16, -5),
		Vector2(44, 0), Vector2(16, 5), Vector2(0, 12)
	])

	flash.color = Color(0.75, 0.98, 1.0, 0.95)
	flash.position = m
	flash.scale.x = facing
	flash.z_index = 10

	add_child(flash)
	get_tree().create_timer(muzzle_flash_time).timeout.connect(flash.queue_free)


func _recoil() -> void:
	if _kick_tween and _kick_tween.is_valid():
		_kick_tween.kill()

	sprite.position.x = -facing * recoil_kick

	_kick_tween = create_tween()
	_kick_tween.tween_property(sprite, "position:x", 0.0, 0.08)


# DAMAGE
func take_damage(amount: int, from_position: Vector2 = Vector2.ZERO) -> void:
	if dead or _invincible > 0.0:
		return

	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)

	if health <= 0:
		_die()
		return

	_invincible = invincible_time
	_stun = hurt_stun_time

	_attack_t = -1.0
	_set_attack_active(false)

	var dir := -facing

	if from_position != Vector2.ZERO:
		dir = int(signf(global_position.x - from_position.x))

		if dir == 0:
			dir = -facing

	velocity = Vector2(dir * knockback.x, knockback.y)


func heal(amount: int) -> void:
	if dead:
		return

	health = mini(health + amount, max_health)
	health_changed.emit(health, max_health)


# DEATH DEBUG HELPERS
func _dlog(msg: String) -> void:
	if DEBUG_DEATH:
		print("[DEATH %.3fs | engine frame %d] %s" % [
			(Time.get_ticks_msec() - _death_start_ms) / 1000.0,
			Engine.get_process_frames(),
			msg
		])


## Real-time length of the selected animation, computed from the SpriteFrames
## (relative frame durations / FPS) and the node's speed_scale. Not a guess.
func _death_anim_duration(anim: StringName) -> float:
	var frames := death_animation.sprite_frames
	var fps: float = frames.get_animation_speed(anim)
	var speed_scale_abs: float = absf(death_animation.speed_scale)

	if fps <= 0.0 or speed_scale_abs <= 0.0:
		return 0.0

	var total := 0.0

	for i in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)

	return total / (fps * speed_scale_abs)


func _attach_death_probes(anim: StringName) -> void:
	var last_frame: int = death_animation.sprite_frames.get_frame_count(anim) - 1
	var anim_node := death_animation
	var scene := get_tree().current_scene

	anim_node.visibility_changed.connect(func() -> void:
		_dlog("death_animation visibility_changed -> visible=%s visible_in_tree=%s" % [anim_node.visible, anim_node.is_visible_in_tree()])
		print_stack() # shows which script/line changed it, if it was GDScript
	)

	anim_node.frame_changed.connect(func() -> void:
		_dlog("frame %d/%d playing=%s paused=%s time_scale=%.2f" % [anim_node.frame, last_frame, anim_node.is_playing(), anim_node.get_tree().paused, Engine.time_scale])
	)

	anim_node.animation_changed.connect(func() -> void:
		_dlog("death_animation animation_changed -> %s (SOMETHING ELSE CALLED play/set animation)" % anim_node.animation)
	)

	anim_node.animation_looped.connect(func() -> void:
		_dlog("death_animation animation_looped (loop is ON somewhere)")
	)

	anim_node.tree_exiting.connect(func() -> void:
		_dlog("death_animation LEAVING TREE at frame %d/%d" % [anim_node.frame, last_frame])
	)

	if scene:
		scene.tree_exiting.connect(func() -> void:
			_dlog("CURRENT SCENE LEAVING TREE (reload/scene change) while death_animation at frame %d/%d, playing=%s" % [anim_node.frame, last_frame, anim_node.is_playing()])
		)

	tree_exiting.connect(func() -> void:
		_dlog("PLAYER LEAVING TREE")
	)


# DEATH
func _die() -> void:
	if dead:
		return

	# Lock death immediately.
	dead = true
	_death_start_ms = Time.get_ticks_msec()

	_attack_t = -1.0
	_set_attack_active(false)
	velocity = Vector2.ZERO

	died.emit()

	# Hide the normal player sprite.
	sprite.stop()
	sprite.visible = false

	if _kick_tween and _kick_tween.is_valid():
		_kick_tween.kill()

	# Validate the separate death animation.
	if not is_instance_valid(death_animation):
		push_error("Death Animation is not assigned or is invalid!")
		return

	if death_animation.sprite_frames == null:
		push_error("Death Animation has no SpriteFrames!")
		return

	var selected_animation: StringName = death_animation.animation

	if not death_animation.sprite_frames.has_animation(selected_animation):
		push_error("Selected death animation does not exist!")
		return

	var frame_count: int = death_animation.sprite_frames.get_frame_count(selected_animation)

	if frame_count <= 0:
		push_error("Death animation has no frames!")
		return

	var expected_duration: float = _death_anim_duration(selected_animation)

	if DEBUG_DEATH:
		_attach_death_probes(selected_animation)
		_dlog("died emitted. anim='%s' frames=%d fps=%.2f speed_scale=%.2f loop=%s expected_duration=%.3fs time_scale=%.2f paused=%s process_mode=%d parent=%s" % [
			selected_animation, frame_count,
			death_animation.sprite_frames.get_animation_speed(selected_animation),
			death_animation.speed_scale,
			death_animation.sprite_frames.get_animation_loop(selected_animation),
			expected_duration, Engine.time_scale, get_tree().paused,
			death_animation.process_mode, death_animation.get_parent().get_path()
		])

	# Let the current physics operation finish.
	await get_tree().process_frame

	if not is_instance_valid(death_animation):
		push_error("Death Animation was freed before playback!")
		return

	# Show the separate animation.
	# IMPORTANT: Do not change its position or playback speed.
	death_animation.visible = true
	death_animation.flip_h = facing < 0

	# Make sure the animation plays only once.
	death_animation.sprite_frames.set_animation_loop(selected_animation, false)

	# Start from the first frame.
	death_animation.stop()
	death_animation.set_frame_and_progress(0, 0.0)

	# Play the death animation.
	death_animation.play(selected_animation)

	# Wait for the entire animation to finish.
	await death_animation.animation_finished

	_dlog("animation_finished received. frame=%d/%d (should be last frame)" % [death_animation.frame, frame_count - 1])

	# Make sure the player still exists.
	if not is_inside_tree():
		return

	# Reload the room only after the animation finishes.
	if death_scene_path != "":
		_dlog("changing scene to %s" % death_scene_path)
		get_tree().change_scene_to_file(death_scene_path)

	elif reload_on_death:
		await get_tree().create_timer(reload_delay).timeout

		if is_inside_tree():
			get_tree().reload_current_scene()


# MELEE
func _build_attack_area() -> void:
	_attack_area = Area2D.new()
	_attack_area.name = "AttackArea"
	_attack_area.collision_layer = attack_layer
	_attack_area.collision_mask = 0
	_attack_area.monitoring = false
	_attack_area.monitorable = false
	_attack_area.add_to_group("player_attack")
	_attack_area.set_meta("damage", attack_damage)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()

	rect.size = attack_size
	shape.shape = rect

	_attack_area.add_child(shape)
	add_child(_attack_area)

	_attack_area.position = Vector2(
		attack_offset.x * facing,
		attack_offset.y
	)


func _update_attack(delta: float) -> void:
	if _attack_t < 0.0:
		return

	_attack_t += delta

	_set_attack_active(
		_attack_t >= attack_windup
		and _attack_t <= attack_windup + attack_active_time
	)

	if _attack_t >= attack_duration:
		_attack_t = -1.0
		_set_attack_active(false)


func _set_attack_active(on: bool) -> void:
	_attack_area.set_deferred("monitorable", on)


func _set_facing(dir: int) -> void:
	facing = dir
	sprite.flip_h = dir < 0

	if _attack_area:
		_attack_area.position.x = attack_offset.x * facing


func play_animation(animation_name: String) -> void:
	if not sprite.sprite_frames.has_animation(animation_name):
		return

	if sprite.animation != animation_name:
		sprite.play(animation_name)


# INPUT SETUP
func _ensure_actions() -> void:
	if not InputMap.has_action("shoot"):
		InputMap.add_action("shoot")

		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("shoot", mb)

		var k := InputEventKey.new()
		k.physical_keycode = KEY_K
		InputMap.action_add_event("shoot", k)

	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")

		var j := InputEventKey.new()
		j.physical_keycode = KEY_J
		InputMap.action_add_event("attack", j)
