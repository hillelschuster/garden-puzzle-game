extends Control
## Sound, vibration and reduced motion, and how to read the bed without colour.

const Ui := preload("res://shell/ui.gd")

## Save key in section "settings" -> its value before anyone changes it.
const TOGGLES := {"sound": true, "vibration": true, "reduced_motion": false}
const MARKS := {"sound": "bell", "vibration": "shake", "reduced_motion": "snail"}

var toggles: Dictionary = {}  ## key -> CheckButton


func _ready() -> void:
	var column := Ui.page(self, Strings.t("shell.settings"))
	var switches := VBoxContainer.new()
	switches.add_theme_constant_override("separation", 10)
	column.add_child(switches)
	for key in TOGGLES:
		if not toggles.is_empty():
			switches.add_child(HSeparator.new())
		toggles[key] = _toggle(switches, key)

	Ui.gap(column, 8)
	Ui.rule(column, true)
	var reading := VBoxContainer.new()
	reading.add_theme_constant_override("separation", 12)
	column.add_child(reading)
	Ui.label(reading, Strings.t("shell.no_colour"), &"Heading")
	Ui.label(reading, Strings.t("shell.no_colour_note"), &"Caption")
	_sample(reading, "shell.key_pots", func(on: Control):
		PlantArt.draw_pot(on, Vector2(18, 20), 17.0, 0)
		PlantArt.draw_pot(on, Vector2(58, 20), 17.0, 1))
	_sample(reading, "shell.key_shade", func(on: Control):
		var plot := Rect2(20, 2, 36, 36)
		PlantArt.draw_soil(on, plot)
		PlantArt.draw_shade(on, plot))
	_sample(reading, "shell.key_warning", func(on: Control):
		PlantArt.draw_warning(on, Vector2(38, 20), 14.0))
	Ui.label(reading, Strings.t("shell.key_shapes"))
	var plants := GridContainer.new()
	plants.columns = 3
	plants.add_theme_constant_override("v_separation", 10)
	reading.add_child(plants)
	for plant in Garden.PLANTS:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 0)
		plants.add_child(cell)
		Ui.drawing(cell, Vector2(52, 52), func(on: Control):
			PlantArt.draw_plant(on, plant, on.size * 0.5, 22.0, 1))
		Ui.label(cell, Strings.t("board.plant_" + Garden.NAMES[plant]), &"Caption", true)

	_about(column)
	Ui.label(column, Strings.t("shell.version",
		{"version": ProjectSettings.get_setting("application/config/version", "")}), &"Caption", true)


## The app stores ask for the privacy policy to be reachable from inside the app.
const PRIVACY_URL := "https://github.com/hillelschuster/garden-puzzle-game/blob/shared-garden/shared-garden/store/privacy-policy.md"


## The privacy policy, and the licences of what the game is made with.
func _about(parent: Control) -> void:
	Ui.button(parent, Strings.t("shell.privacy_policy"), func(): Share.web_page(PRIVACY_URL))
	var credits := VBoxContainer.new()
	credits.visible = false
	Ui.button(parent, Strings.t("shell.licences"), func(): credits.visible = not credits.visible)
	parent.add_child(credits)
	Ui.label(credits, Strings.t("shell.credits"), &"Caption")
	Ui.label(credits, Engine.get_license_text(), &"Caption")


## The whole row is the switch.
func _toggle(parent: Control, key: String) -> CheckButton:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -6)  # the note hugs its switch
	parent.add_child(box)
	var out := CheckButton.new()
	out.text = Strings.t("shell." + key)
	out.custom_minimum_size.y = 44
	Icons.on_button(out, MARKS[key], 32)
	out.mouse_filter = Control.MOUSE_FILTER_PASS
	out.button_pressed = bool(Save.get_value("settings", key, TOGGLES[key]))
	out.toggled.connect(_on_toggled.bind(key))
	box.add_child(out)
	var inset := MarginContainer.new()  # in line with the switch's own words
	for side in ["left", "right"]:
		inset.add_theme_constant_override("margin_" + side, 8)
	inset.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(inset)
	Ui.label(inset, Strings.t("shell.%s_note" % key), &"Caption")
	return out


## Saved at once. Turning sound or vibration on answers with one, so it can be felt.
func _on_toggled(on: bool, key: String) -> void:
	Save.set_value("settings", key, on)
	if on and key != "reduced_motion":
		Feedback.play(&"plant")
	else:
		Feedback.play(&"tap")


func _sample(parent: Control, key: String, paint: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	Ui.drawing(row, Vector2(76, 40), paint)
	var words := Ui.label(row, Strings.t(key))
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
