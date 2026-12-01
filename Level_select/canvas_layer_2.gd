
extends CanvasLayer

var settings_panel: PanelContainer
var settings_button: Button

func _ready():
	create_settings_button()
	create_settings_menu()

func create_settings_button():
	settings_button = Button.new()
	settings_button.text = "⚙ SETTINGS"
	settings_button.position = Vector2(30, 30)
	settings_button.size = Vector2(150, 45)
	settings_button.pressed.connect(toggle_menu)
	add_child(settings_button)

func create_settings_menu():
	settings_panel = PanelContainer.new()
	settings_panel.position = Vector2(350, 100)
	settings_panel.size = Vector2(500, 650)
	settings_panel.custom_minimum_size = Vector2(500, 650)
	settings_panel.visible = false
	add_child(settings_panel)

	var main = VBoxContainer.new()
	main.add_theme_constant_override("separation", 12)
	settings_panel.add_child(main)

	var title = Label.new()
	title.text = "GAME SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	main.add_child(title)

	add_separator(main)
	add_label(main, "AUDIO")

	add_slider(main, "Master Volume", "Master")
	add_slider(main, "Music Volume", "Music")
	add_slider(main, "SFX Volume", "SFX")

	add_separator(main)
	add_label(main, "GRAPHICS")

	add_option(main, "VoxelGI", ["Enabled", "Disabled"], change_voxel_gi)
	add_option(main, "Shadow Quality", ["Low", "Medium", "High"], change_shadows)
	add_option(main, "Anti-Aliasing", ["Disabled", "2x", "4x", "8x"], change_aa)

	add_separator(main)
	add_label(main, "DISPLAY")

	add_option(main, "Screen Mode", ["Windowed", "Fullscreen"], change_screen)
	add_option(main, "VSync", ["Enabled", "Disabled"], change_vsync)

	add_separator(main)
	add_label(main, "CONTROLS")

	add_slider(main, "Mouse Sensitivity", "Sensitivity", 0.1, 3.0, 1.0)

	var close = Button.new()
	close.text = "CLOSE"
	close.pressed.connect(toggle_menu)
	main.add_child(close)

func add_label(parent, value):
	var label = Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", 19)
	parent.add_child(label)

func add_separator(parent):
	var sep = HSeparator.new()
	parent.add_child(sep)

func add_slider(parent, label_text, setting, min_val = 0.0, max_val = 1.0, default_val = 1.0):
	var row = VBoxContainer.new()
	parent.add_child(row)

	var label = Label.new()
	label.text = label_text
	row.add_child(label)

	var slider = HSlider.new()
	slider.min_value = min_val
	slider.max_value = max_val
	slider.value = default_val
	slider.step = 0.01
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)

	var value_label = Label.new()
	value_label.text = str(default_val)
	row.add_child(value_label)

	slider.value_changed.connect(func(value):
		value_label.text = str(snappedf(value, 0.01))
		if setting == "Sensitivity":
			Engine.set_meta("mouse_sensitivity", value)
		else:
			var bus = AudioServer.get_bus_index(setting)
			if bus >= 0:
				AudioServer.set_bus_volume_linear(bus, value)
	)

func add_option(parent, label_text, options, callback):
	var row = VBoxContainer.new()
	parent.add_child(row)

	var label = Label.new()
	label.text = label_text
	row.add_child(label)

	var option = OptionButton.new()
	for item in options:
		option.add_item(item)

	option.item_selected.connect(callback)
	row.add_child(option)

func change_voxel_gi(index):
	get_tree().call_group("voxel_gi", "set_enabled", index == 0)

func change_shadows(index):
	var quality = [
		RenderingServer.SHADOW_QUALITY_HARD,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH
	]
	RenderingServer.positional_soft_shadow_filter_set_quality(quality[index])
	RenderingServer.directional_soft_shadow_filter_set_quality(quality[index])

func change_aa(index):
	var modes = [
		Viewport.MSAA_DISABLED,
		Viewport.MSAA_2X,
		Viewport.MSAA_4X,
		Viewport.MSAA_8X
	]
	get_viewport().msaa_3d = modes[index]

func change_screen(index):
	if index == 0:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

func change_vsync(index):
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if index == 0 else DisplayServer.VSYNC_DISABLED
	)

func toggle_menu():
	settings_panel.visible = not settings_panel.visible
