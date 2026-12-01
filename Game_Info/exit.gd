
extends Button

func _ready():
		pressed.connect(exit_game)

func exit_game():
	get_tree().quit()
