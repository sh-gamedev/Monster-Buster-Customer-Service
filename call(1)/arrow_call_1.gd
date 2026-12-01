extends Button

@export var label_path: NodePath
@export var shift_button_path: NodePath
@export var typing_speed: float = 0.04

# DIALOGUE
@export_multiline var text0: String = "Press to begin."
@export_multiline var text1: String = "Hello there!\nWelcome."
@export_multiline var text2: String = "Second dialogue."
@export_multiline var text3: String = "Third dialogue."
@export_multiline var text4: String = "Final dialogue."

# BUTTON TEXT
@export var button_text0: String = "START"
@export var button_text1: String = "NEXT"
@export var button_text2: String = "NEXT"
@export var button_text3: String = "NEXT"

var label: Label
var shift_button: Button

var current_message: int = 0
var is_typing: bool = false


func _ready() -> void:
	label = get_node_or_null(label_path) as Label
	shift_button = get_node_or_null(shift_button_path) as Button

	if label == null:
		push_error("Label not found! Check Label Path.")
		return

	if shift_button == null:
		push_error("SHIFT button not found! Check Shift Button Path.")
		return

	label.text = text0
	text = button_text0

	shift_button.hide()

	pressed.connect(start_dialogue)


func start_dialogue() -> void:
	if is_typing:
		return

	if current_message >= 4:
		return

	var messages: Array[String] = [
		text0,
		text1,
		text2,
		text3,
		text4
	]

	var buttons: Array[String] = [
		button_text0,
		button_text1,
		button_text2,
		button_text3
	]

	current_message += 1

	if current_message <= 3:
		text = buttons[current_message]

	await type_message(messages[current_message])

	if current_message == 4:
		hide()
		shift_button.show()


func type_message(message: String) -> void:
	is_typing = true
	label.text = ""

	for character in message:
		label.text += character
		await get_tree().create_timer(typing_speed).timeout

	is_typing = false
