class_name MonsterBolt
extends Area2D
## Energy bolt from the monster-buster gun. Spawned by player_2d.gd.
## The monster's Hurtbox picks it up (group "player_attack" + a "damage" property).

@export var speed: float = 1400.0
@export var damage: int = 12
@export var lifetime: float = 1.0
@export var pierce: int = 0            ## how many extra monsters it can pass through
@export_flags_2d_physics var bolt_layer: int = 8      ## layer 4: monster Hurtbox looks for this
@export_flags_2d_physics var hits_mask: int = 5       ## monster Hurtbox (layer 3) + world (layer 1)

var direction: Vector2 = Vector2.RIGHT
var _hits: int = 0
var _done: bool = false


func _ready() -> void:
	add_to_group("player_attack")
	collision_layer = bolt_layer
	collision_mask = hits_mask
	rotation = direction.angle()
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime).timeout.connect(_expire)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta


func _on_area_entered(_area: Area2D) -> void:
	_hits += 1
	if _hits > pierce:
		_impact()


func _on_body_entered(_body: Node) -> void:
	_impact()


func _expire() -> void:
	if not _done:
		queue_free()


func _impact() -> void:
	if _done:
		return
	_done = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	speed = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.8, 1.8), 0.08)
	tw.tween_property(self, "modulate:a", 0.0, 0.08)
	tw.chain().tween_callback(queue_free)
