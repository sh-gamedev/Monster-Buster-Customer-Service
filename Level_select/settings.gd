
extends Button

var popup: PopupPanel
var font := SystemFont.new()

const BLACK := Color.BLACK
const WHITE := Color.WHITE
const POPUP_SIZE := Vector2i(760, 820)


func _ready():
	font.font_names = PackedStringArray(["Consolas"])
	
	pressed.connect(open_settings)
	create_popup()


func create_popup():
	popup = PopupPanel.new()
	popup.size = POPUP_SIZE
	popup.transparent_bg = true

	var background := PanelContainer.new()
	background.custom_minimum_size = Vector2(720, 790)
	background.add_theme_stylebox_override(
		"panel", make_style(BLACK, WHITE, 1)
	)
	popup.add_child(background)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	background.add_child(layout)

	# HEADER
	add_text(layout, "NEXUS CUSTOMER TERMINAL", 30, true)
	add_text(layout, "SYSTEM CONFIGURATION  /  V. 1998.04", 15)
	add_text(layout, "--------------------------------------------", 18)

	# AUDIO
	add_text(layout, "[ 01 ] AUDIO CONFIGURATION", 22, true)
	add_volume(layout, "MASTER OUTPUT", "Master")
	add_volume(layout, "MUSIC CHANNEL", "Music")
	add_volume(layout, "SFX CHANNEL", "SFX")

	add_text(layout, "--------------------------------------------", 18)

	# DISPLAY
	add_text(layout, "[ 02 ] DISPLAY CONFIGURATION", 22, true)

	add_toggle(layout, "FULLSCREEN MODE", func(value):
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if value
			else DisplayServer.WINDOW_MODE_WINDOWED
		)
	)

	add_toggle(layout, "VERTICAL SYNC", func(value):
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if value
			else DisplayServer.VSYNC_DISABLED
		)
	)

	add_text(layout, "--------------------------------------------", 18)

	# FOOTER
	add_text(layout, "TERMINAL STATUS: READY", 16)
	add_text(layout, "PLEASE SELECT AN OPERATION", 14)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)

	var close := Button.new()
	close.text = "[ EXIT CONFIGURATION ]"
	close.custom_minimum_size = Vector2(0, 65)
	close.add_theme_font_override("font", font)
	close.add_theme_font_size_override("font_size", 21)
	style_button(close)
	close.pressed.connect(popup.hide)
	layout.add_child(close)

	get_viewport().add_child.call_deferred(popup)


func add_text(parent: Control, value: String, size: int, centered := false):
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", WHITE)

	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	parent.add_child(label)


func add_volume(parent: Control, label_text: String, bus_name: String):
	add_text(parent, label_text, 18)

	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(0, 42)
	slider.min_value = 0
	slider.max_value = 1
	slider.step = 0.01

	var bus := AudioServer.get_bus_index(bus_name)

	if bus >= 0:
		slider.value = AudioServer.get_bus_volume_linear(bus)
		slider.value_changed.connect(func(value):
			AudioServer.set_bus_volume_linear(bus, value)
		)

	parent.add_child(slider)


func add_toggle(parent: Control, label_text: String, callback: Callable):
	var toggle := CheckButton.new()
	toggle.text = "[ ] " + label_text
	toggle.custom_minimum_size = Vector2(0, 48)
	toggle.add_theme_font_override("font", font)
	toggle.add_theme_font_size_override("font_size", 19)
	toggle.add_theme_color_override("font_color", WHITE)
	toggle.toggled.connect(func(value):
		toggle.text = ("[X] " if value else "[ ] ") + label_text
		callback.call(value)
	)
	parent.add_child(toggle)


func make_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(0)
	style.set_content_margin_all(28)
	return style


func style_button(button: Button):
	var normal := make_style(BLACK, WHITE, 1)
	button.add_theme_stylebox_override("normal", normal)

	var hover := make_style(WHITE, WHITE, 1)
	button.add_theme_stylebox_override("hover", hover)

	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_color_override("font_hover_color", BLACK)


func open_settings():
	popup.popup_centered()
