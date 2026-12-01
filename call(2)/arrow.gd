extends TextureButton

@export var label: Label
@export var label2: Label
@export var label3: Label
@export var label4: Label

@export var show_button: Button


func _ready():
	label.show()
	label2.hide()
	label3.hide()
	label4.hide()

	show_button.hide()

	pressed.connect(extend)


func extend():
	if label.visible:
		label.hide()
		label2.show()

	elif label2.visible:
		label2.hide()
		label3.show()

	elif label3.visible:
		label3.hide()
		label4.show()

	elif label4.visible:
		label4.hide()
		hide()
		show_button.show()
