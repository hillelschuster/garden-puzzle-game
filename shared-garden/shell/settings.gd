extends Control
## Sound, vibration and reduced motion, and how to read the bed without colour.

const Ui := preload("res://shell/ui.gd")

## Save key in section "settings" -> its value before anyone changes it.
const TOGGLES := {"sound": true, "vibration": true, "reduced_motion": false}
const MARKS := {"sound": "bell", "vibration": "shake", "reduced_motion": "snail"}

var toggles: Dictionary = {}  ## key -> CheckButton


func _ready() -> void:
	var column := Ui.page(self, Strings.t("shell.settings"))
	var switches := Ui.list_card(column)
	for key in TOGGLES:
		toggles[key] = _toggle(switches, key, not toggles.is_empty())

	Ui.gap(column, 6)
	var reading := Ui.painted_card(column, 10, 16)
	Ui.label(reading, Strings.t("shell.no_colour"), &"Heading")
	Ui.label(reading, Strings.t("shell.no_colour_note"), &"Caption")
	Ui.gap(reading, 2)
	_sample(reading, "shell.key_pots", func(on: Control):
		_plot(on, Rect2(4, 4, 38, 38), 3)
		_plot(on, Rect2(48, 4, 38, 38), 6)
		_pot(on, Rect2(4, 4, 38, 38), 0, Garden.ROSE)
		_pot(on, Rect2(48, 4, 38, 38), 1, Garden.ROSE))
	_sample(reading, "shell.key_shade", func(on: Control):
		_plot(on, Rect2(4, 4, 38, 38), 1)
		_plot(on, Rect2(48, 4, 38, 38), 2)
		PlantArt.draw_shade(on, Rect2(48, 4, 38, 38)))
	_sample(reading, "shell.key_warning", func(on: Control):
		var plot := Rect2(4, 4, 38, 38)
		_plot(on, plot, 4)
		_pot(on, plot, 1, Garden.LETTUCE)
		on.draw_arc(plot.get_center(), plot.size.x * 0.43, 0.0, TAU, 48, Color8(255, 196, 52, 230), 1.6, true)
		var at := plot.position + plot.size * Vector2(0.84, 0.16)
		BedArt.draw_glow(on, at, plot.size.x * 0.36, Color(1.0, 0.78, 0.2, 0.55))
		PlantArt.draw_warning(on, at, plot.size.x * 0.17))
	Ui.gap(reading, 2)
	Ui.soft_rule(reading)
	Ui.label(reading, Strings.t("shell.key_shapes"))
	var plants := GridContainer.new()
	plants.columns = 3
	plants.add_theme_constant_override("v_separation", 8)
	reading.add_child(plants)
	for plant in Garden.PLANTS:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 0)
		plants.add_child(cell)
		Ui.drawing(cell, Vector2(52, 50), func(on: Control):
			BedArt.draw_contact_shadow(on, on.size * 0.5, 19.0, 0.35)
			PlantArt.draw_plant(on, plant, on.size * 0.5, 21.0, 1))
		Ui.label(cell, Strings.t("board.plant_" + Garden.NAMES[plant]), &"Caption", true)

	Ui.gap(column, 4)
	_about(column)
	Ui.label(column, Strings.t("shell.version",
		{"version": ProjectSettings.get_setting("application/config/version", "")}), &"Caption", true)


## The app stores ask for the privacy policy to be reachable from inside the app.
const PRIVACY_URL := "https://github.com/hillelschuster/garden-puzzle-game/blob/shared-garden/shared-garden/store/privacy-policy.md"


## Where players write for help. The store texts and the privacy policy give the same address.
const SUPPORT_EMAIL := "support@playroundel.com"


## The privacy policy, where to get help, and the licences of what the game is made with.
func _about(parent: Control) -> void:
	Ui.button(parent, Strings.t("shell.privacy_policy"), func(): Share.web_page(PRIVACY_URL))
	Ui.label(parent, Strings.t("shell.help_email", {"email": SUPPORT_EMAIL}), &"Caption", true)
	var credits := VBoxContainer.new()
	credits.visible = false
	Ui.button(parent, Strings.t("shell.licences"), func(): credits.visible = not credits.visible)
	parent.add_child(credits)
	Ui.label(credits, Strings.t("shell.credits"), &"Caption")
	Ui.label(credits, Engine.get_license_text(), &"Caption")


## The whole row is the switch; its note sits under the words. Rows after the first have a
## hairline above them.
func _toggle(parent: Control, key: String, rule_above: bool) -> CheckButton:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -8)  # the note hugs its switch
	parent.add_child(box)
	if rule_above:
		box.draw.connect(func():
			box.draw_line(Vector2(58, 0.5), Vector2(box.size.x - 14, 0.5), Color(Palette.LINE, 0.9), 1.0))
	var out := CheckButton.new()
	out.text = Strings.t("shell." + key)
	out.custom_minimum_size.y = 54
	Icons.on_button(out, MARKS[key], 30)
	out.add_theme_constant_override("h_separation", 14)
	out.add_theme_font_override("font", Type.serif(600))
	out.add_theme_font_size_override("font_size", 19)
	var room := StyleBoxEmpty.new()
	room.content_margin_left = 14
	room.content_margin_right = 12
	room.content_margin_top = 10
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		out.add_theme_stylebox_override(state, room)
	out.mouse_filter = Control.MOUSE_FILTER_PASS
	out.button_pressed = bool(Save.get_value("settings", key, TOGGLES[key]))
	out.toggled.connect(_on_toggled.bind(key))
	box.add_child(out)
	var inset := MarginContainer.new()  # in line with the switch's own words
	inset.add_theme_constant_override("margin_left", 58)
	inset.add_theme_constant_override("margin_right", 16)
	inset.add_theme_constant_override("margin_bottom", 14)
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
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	Ui.drawing(row, Vector2(90, 48), paint)
	var words := Ui.label(row, Strings.t(key))
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A plot of the bed as the game paints it: raised soil with its soft shadow.
func _plot(on: Control, rect: Rect2, cell: int) -> void:
	BedArt.draw_plot_shadow(on, rect)
	PlantArt.draw_soil(on, rect, cell)


## A pot planted on a plot, as on the bed.
func _pot(on: Control, rect: Rect2, player: int, plant: int) -> void:
	BedArt.draw_contact_shadow(on, rect.get_center(), rect.size.x * 0.41)
	PlantArt.draw_pot(on, rect.get_center(), rect.size.x * 0.41, player)
	PlantArt.draw_plant(on, plant, rect.get_center(), rect.size.x * 0.275, player)
