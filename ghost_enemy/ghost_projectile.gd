class_name GhostProjectile
extends Area2D
## Ghost projectile fired by GhostEnemy. Flies straight (or curves toward the target) and hurts what it touches.

@export var speed: float = 650.0
@export var damage: int = 13
@export var lifetime: float = 4.0
@export var homing_turn_rate: float = 0.8          ## radians/sec, 0 = straight
@export var homing_duration: float = 1.5           ## seconds of homing, then it flies straight
@export var destructible: bool = true              ## player attacks destroy it
@export var destroy_group: StringName = &"player_attack"
@export_flags_2d_physics var hits_mask: int = 3            ## layer 1 world + layer 2 player
@export_flags_2d_physics var player_attack_mask: int = 8   ## layer 4: player bolts / melee areas
@export_flags_2d_physics var projectile_layer: int = 0

var direction: Vector2 = Vector2.RIGHT
var target: Node2D
var shooter: Node
var _age: float = 0.0
var _done: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	collision_layer = projectile_layer
	collision_mask = hits_mask | (player_attack_mask if destructible else 0)
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_point()
	get_tree().create_timer(lifetime).timeout.connect(_expire)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	if homing_turn_rate > 0.0 and _age < homing_duration and is_instance_valid(target):
		var want := (target.global_position - global_position).angle()
		var diff := angle_difference(direction.angle(), want)
		var step := clampf(diff, -homing_turn_rate * delta, homing_turn_rate * delta)
		direction = Vector2.from_angle(direction.angle() + step)
		_point()
	global_position += direction * speed * delta


func _point() -> void:
	rotation = direction.angle()
	if sprite:
		sprite.flip_v = direction.x < 0.0


func _on_body_entered(body: Node) -> void:
	if _done:
		return
	if body.has_method("take_damage"):
		_hit(body)
	else:
		_impact()      # hit the world


func _on_area_entered(area: Area2D) -> void:
	if _done:
		return
	if destructible and area.is_in_group(destroy_group):
		_impact()
		return
	var p := area.get_parent()
	if p != null and p.has_method("take_damage") and p != shooter:
		_hit(p)


func _hit(victim: Node) -> void:
	var argc := 1
	for m in victim.get_method_list():
		if m["name"] == "take_damage":
			argc = (m["args"] as Array).size()
			break
	if argc >= 2:
		victim.call("take_damage", damage, global_position)
	else:
		victim.call("take_damage", damage)
	if is_instance_valid(shooter) and shooter.has_signal("attacked_target"):
		shooter.emit_signal("attacked_target", victim, damage)
	_impact()


func _expire() -> void:
	if not _done:
		_impact()


func _impact() -> void:
	if _done:
		return
	_done = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.6, 1.6), 0.12)
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.chain().tween_callback(queue_free)
