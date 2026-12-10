extends CanvasLayer

## Lentera Jalur — the night-layer interface over the forest.
## Mission dashboard, kaidah question sheet, word cards and the end screens.

signal answer_requested(index: int)
signal continue_requested
signal retry_requested
signal interact_requested

const Stick := preload("res://scripts/touch_stick.gd")
const ARABIC := preload("res://assets/fonts/Amiri-Regular.ttf")

# ---------------------------------------------------------------- design tokens
const BG := Color("0F1A26")
const PANEL := Color(0.059, 0.102, 0.149, 0.93)
const PANEL_SOFT := Color(0.078, 0.125, 0.176, 0.94)
const TEXT := Color("E6EEF2")
const MUTED := Color("A8BCC7")
const ACCENT := Color("4FD1B5")
const DANGER := Color("F2685E")
const BORDER := Color(0.902, 0.933, 0.949, 0.18)
const RADIUS := 10

var player: Node3D
var state: RefCounted

var _root: Control
var _mission: PanelContainer
var _eyebrow: Label
var _title: Label
var _brief: Label
var _words_stat: Label
var _kaidah_stat: Label
var _pips: Label
var _score: Label
var _rows_box: VBoxContainer
var _rows: Array = []
var _list_box: VBoxContainer
var _list_toggle: Button
var _list_open := false

var _prompt: PanelContainer
var _prompt_label: Label

var _toast: PanelContainer
var _toast_ar: Label
var _toast_latin: Label
var _toast_meaning: Label
var _toast_tw: Tween

var _sheet: Control
var _sheet_panel: PanelContainer
var _sheet_eyebrow: Label
var _sheet_arabic: Label
var _sheet_question: Label
var _sheet_options: VBoxContainer
var _sheet_feedback: Label
var _option_buttons: Array = []

var _end: Control
var _end_panel: PanelContainer
var _end_eyebrow: Label
var _end_title: Label
var _end_body: Label
var _end_list: VBoxContainer
var _end_button: Button
var _end_scroll: ScrollContainer

var _touch_layer: Control
var _stick: Control
var _jump_btn: Button
var _sprint_btn: Button
var _ambil_btn: Button

var _touch_mode := false
var _k := 1.0
var _font_targets: Array = []
var _question: Dictionary = {}
var _busy_feedback := false


func _ready() -> void:
	layer = 10
	_build_root()
	_build_mission()
	_build_prompt()
	_build_toast()
	_build_sheet()
	_build_end()
	_build_touch()
	_layout()
	get_viewport().size_changed.connect(_layout)


# ---------------------------------------------------------------------- build

func _build_root() -> void:
	_root = Control.new()
	_root.name = "LenteraJalur"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


func _font(ctrl: Control, base: int) -> void:
	_font_targets.append([ctrl, base])
	ctrl.add_theme_font_size_override("font_size", base)


func _panel_style(bg: Color, radius: int = RADIUS) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = BORDER
	return sb


func _label(text: String, color: Color, base: int, arabic := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	if arabic:
		l.add_theme_font_override("font", ARABIC)
		l.add_theme_font_size_override("font_size", base)
		l.text_direction = Control.TEXT_DIRECTION_RTL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_font_targets.append([l, base])
	else:
		_font(l, base)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Pulls the Arabic of a mixed sentence out so it can be set on its own RTL
## line: the Latin half keeps its word order, the Arabic half keeps its shaping.
func _split_arabic(text: String) -> Array:
	var start := -1
	var end := -1
	for i in text.length():
		var code := text.unicode_at(i)
		var arabic := (code >= 0x0600 and code <= 0x06FF) or (code >= 0x0750 and code <= 0x077F) \
			or (code >= 0xFB50 and code <= 0xFDFF) or (code >= 0xFE70 and code <= 0xFEFF)
		if arabic:
			if start < 0:
				start = i
			end = i + 1
		elif start >= 0 and code != 0xAB and code != 0xBB and not (code >= 0x064B and code <= 0x0652):
			break
	if start < 0:
		return [text, ""]
	var arabic_part := text.substr(start, end - start)
	var latin_part := (text.substr(0, start) + "«…»" + text.substr(end))
	latin_part = latin_part.replace("««", "«").replace("»»", "»").replace("  ", " ").strip_edges()
	return [latin_part, arabic_part]


func _build_mission() -> void:
	_mission = PanelContainer.new()
	_mission.name = "MissionPanel"
	var sb := _panel_style(PANEL)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_mission.add_theme_stylebox_override("panel", sb)
	_mission.mouse_filter = Control.MOUSE_FILTER_STOP
	_mission.minimum_size_changed.connect(func() -> void: _mission.call_deferred("reset_size"))
	_root.add_child(_mission)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)

	_eyebrow = _label("LEVEL 1 · HUTAN AWAL", ACCENT, 11)
	_eyebrow.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_eyebrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_eyebrow)

	_list_toggle = Button.new()
	_list_toggle.name = "WordListToggle"
	_list_toggle.text = "Daftar kata"
	_list_toggle.focus_mode = Control.FOCUS_NONE
	_list_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_list_toggle.add_theme_color_override("font_color", MUTED)
	_list_toggle.add_theme_color_override("font_hover_color", ACCENT)
	_list_toggle.add_theme_color_override("font_pressed_color", ACCENT)
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0.902, 0.933, 0.949, 0.08)
	flat.border_color = BORDER
	flat.set_border_width_all(1)
	flat.set_corner_radius_all(7)
	flat.content_margin_left = 9
	flat.content_margin_right = 9
	flat.content_margin_top = 3
	flat.content_margin_bottom = 3
	_list_toggle.add_theme_stylebox_override("normal", flat)
	var hot := flat.duplicate() as StyleBoxFlat
	hot.bg_color = Color(0.902, 0.933, 0.949, 0.16)
	hot.border_color = ACCENT
	_list_toggle.add_theme_stylebox_override("hover", hot)
	_list_toggle.add_theme_stylebox_override("pressed", hot)
	_list_toggle.pressed.connect(_toggle_list)
	_font(_list_toggle, 11)
	head.add_child(_list_toggle)

	_words_stat = _label("Kata 0/6", TEXT, 13)
	head.add_child(_words_stat)
	_kaidah_stat = _label("Kaidah 0/3", MUTED, 13)
	head.add_child(_kaidah_stat)
	_pips = _label("●●●", ACCENT, 13)
	head.add_child(_pips)

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 6)
	_list_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_box.visible = false
	v.add_child(_list_box)

	_title = _label("Enam kata hilang.", TEXT, 20)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list_box.add_child(_title)

	_brief = _label("", MUTED, 12)
	_brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list_box.add_child(_brief)

	var line := ColorRect.new()
	line.color = BORDER
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_box.add_child(line)

	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 3)
	_rows_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_box.add_child(_rows_box)

	_score = _label("0 poin", MUTED, 12)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_list_box.add_child(_score)


func _toggle_list() -> void:
	_list_open = not _list_open
	_list_box.visible = _list_open
	_list_toggle.text = "Tutup" if _list_open else "Daftar kata"
	if _mission:
		_mission.reset_size()
	_layout()



func _build_prompt() -> void:
	_prompt = PanelContainer.new()
	_prompt.name = "Prompt"
	var sb := _panel_style(Color(0.059, 0.102, 0.149, 0.78))
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_prompt.add_theme_stylebox_override("panel", sb)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_prompt)
	_prompt_label = _label("", TEXT, 12)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_child(_prompt_label)


func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.name = "WordCard"
	var sb := _panel_style(PANEL_SOFT)
	sb.border_color = Color(0.31, 0.82, 0.71, 0.55)
	sb.border_width_left = 3
	sb.content_margin_left = 18
	sb.content_margin_right = 20
	sb.content_margin_top = 12
	sb.content_margin_bottom = 13
	_toast.add_theme_stylebox_override("panel", sb)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.modulate.a = 0.0
	_root.add_child(_toast)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_child(h)

	_toast_ar = _label("", TEXT, 26, true)
	_toast_ar.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_toast_ar)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	_toast_latin = _label("", ACCENT, 12)
	v.add_child(_toast_latin)
	_toast_meaning = _label("", TEXT, 15)
	v.add_child(_toast_meaning)


func _build_sheet() -> void:
	_sheet = Control.new()
	_sheet.name = "KaidahSheet"
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.visible = false
	_root.add_child(_sheet)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.045, 0.07, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "SheetPanel"
	var sb := _panel_style(PANEL)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	_sheet_panel = panel

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	_sheet_eyebrow = _label("KAIDAH · SOAL 1", ACCENT, 11)
	_sheet_eyebrow.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_sheet_eyebrow)

	_sheet_question = _label("", TEXT, 16)
	_sheet_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_sheet_question)

	_sheet_arabic = _label("", ACCENT, 30, true)
	_sheet_arabic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sheet_arabic.visible = false
	v.add_child(_sheet_arabic)

	_sheet_options = VBoxContainer.new()
	_sheet_options.add_theme_constant_override("separation", 8)
	v.add_child(_sheet_options)

	_sheet_feedback = _label("", MUTED, 12)
	_sheet_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_sheet_feedback)


func _build_end() -> void:
	_end = Control.new()
	_end.name = "EndScreen"
	_end.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end.mouse_filter = Control.MOUSE_FILTER_STOP
	_end.visible = false
	_root.add_child(_end)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.045, 0.07, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_end.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "EndPanel"
	var sb := _panel_style(PANEL)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	_end_panel = panel

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	_end_eyebrow = _label("", ACCENT, 11)
	_end_eyebrow.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_end_eyebrow)

	_end_title = _label("", TEXT, 24)
	_end_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_end_title)

	_end_body = _label("", MUTED, 13)
	_end_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_end_body)

	_end_scroll = ScrollContainer.new()
	_end_scroll.custom_minimum_size = Vector2(0, 140)
	_end_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_end_scroll)
	_end_list = VBoxContainer.new()
	_end_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_end_list.add_theme_constant_override("separation", 4)
	_end_scroll.add_child(_end_list)

	_end_button = _button("Lanjutkan perjalanan", false)
	_end_button.pressed.connect(_on_end_pressed)
	v.add_child(_end_button)


func _button(text: String, accent: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_color_override("font_color", BG if accent else TEXT)
	b.add_theme_color_override("font_hover_color", BG if accent else TEXT)
	b.add_theme_color_override("font_pressed_color", BG if accent else TEXT)
	b.add_theme_color_override("font_focus_color", BG if accent else TEXT)
	b.add_theme_color_override("font_disabled_color", MUTED)
	var normal := _panel_style(ACCENT if accent else Color(0.902, 0.933, 0.949, 0.07))
	if accent:
		normal.border_color = ACCENT
	b.add_theme_stylebox_override("normal", normal)
	var hover := _panel_style(ACCENT.lightened(0.12) if accent else Color(0.902, 0.933, 0.949, 0.14))
	hover.border_color = ACCENT
	b.add_theme_stylebox_override("hover", hover)
	var pressed := _panel_style(ACCENT.darkened(0.2) if accent else Color(0.902, 0.933, 0.949, 0.20))
	b.add_theme_stylebox_override("pressed", pressed)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = ACCENT
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(RADIUS + 1)
	focus.set_expand_margin_all(2)
	b.add_theme_stylebox_override("focus", focus)
	var disabled := _panel_style(Color(0.902, 0.933, 0.949, 0.04))
	b.add_theme_stylebox_override("disabled", disabled)
	_font(b, 15)
	return b


func _build_touch() -> void:
	_touch_layer = Control.new()
	_touch_layer.name = "TouchControls"
	_touch_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_layer.visible = false
	_root.add_child(_touch_layer)

	_stick = Stick.new()
	_stick.name = "Stick"
	_touch_layer.add_child(_stick)
	_stick.moved.connect(_on_stick_moved)

	_jump_btn = _action_button("Lompat", 92)
	_touch_layer.add_child(_jump_btn)
	_jump_btn.pressed.connect(_on_jump)

	_sprint_btn = _action_button("Lari", 78)
	_touch_layer.add_child(_sprint_btn)
	_sprint_btn.button_pressed = false
	_sprint_btn.toggle_mode = true
	_sprint_btn.toggled.connect(_on_sprint)

	_ambil_btn = _action_button("Ambil", 92, true)
	_touch_layer.add_child(_ambil_btn)
	_ambil_btn.disabled = true
	_ambil_btn.pressed.connect(func() -> void: interact_requested.emit())


func _action_button(text: String, diameter: int, accent := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", BG if accent else TEXT)
	b.add_theme_color_override("font_hover_color", BG if accent else TEXT)
	b.add_theme_color_override("font_pressed_color", BG if accent else TEXT)
	b.add_theme_color_override("font_disabled_color", MUTED)
	var round_c := int(diameter * 0.5)
	b.add_theme_stylebox_override("normal", _panel_style(ACCENT if accent else Color(0.059, 0.102, 0.149, 0.62), round_c))
	b.add_theme_stylebox_override("hover", _panel_style(ACCENT.lightened(0.1) if accent else Color(0.078, 0.14, 0.19, 0.8), round_c))
	b.add_theme_stylebox_override("pressed", _panel_style(ACCENT.darkened(0.15) if accent else Color(0.31, 0.82, 0.71, 0.55), round_c))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", _panel_style(Color(0.059, 0.102, 0.149, 0.35), round_c))
	_font(b, 14)
	return b


# ------------------------------------------------------------------- binding

func bind(s: RefCounted) -> void:
	state = s
	state.level_started.connect(_on_level_started)
	state.words_changed.connect(_on_words_changed)
	state.word_found.connect(_on_word_found)
	state.lives_changed.connect(_on_lives_changed)
	state.kaidah_changed.connect(_on_kaidah_changed)
	state.question_asked.connect(_on_question_asked)
	state.answered.connect(_on_answered)
	state.level_cleared.connect(_on_level_cleared)
	state.run_lost.connect(_on_run_lost)
	state.run_won.connect(_on_run_won)


func set_interact_available(available: bool, text: String) -> void:
	_ambil_btn.disabled = not available
	set_prompt(text)


func set_prompt(text: String) -> void:
	_prompt_label.text = text
	_prompt.visible = text != ""
	_prompt.reset_size()


func show_hint(visible_again: bool) -> void:
	_root.visible = visible_again


# ------------------------------------------------------------------ reactions

func _on_level_started(index: int, level: Dictionary) -> void:
	_eyebrow.text = str(level.get("eyebrow", "LEVEL %d" % (index + 1)))
	_title.text = str(level.get("title", ""))
	_brief.text = str(level.get("mission", ""))
	_score.text = "0 poin"
	if _list_open:
		_toggle_list()
	_rebuild_rows(level.get("words", []))
	_sheet.visible = false
	_end.visible = false
	set_prompt("")
	_on_words_changed(0, level.get("words", []).size())
	_on_lives_changed(int(state.get("lives")), 3)
	_on_kaidah_changed(0, int(level.get("guardians", 3)))


func _rebuild_rows(words: Array) -> void:
	for row in _rows:
		row["box"].queue_free()
	_rows.clear()
	for w in words:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot := ColorRect.new()
		dot.color = MUTED
		dot.custom_minimum_size = Vector2(4, 4)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		var ar := _label("", TEXT, 17, true)
		ar.custom_minimum_size.x = 78
		h.add_child(ar)
		var meaning := _label("", MUTED, 12)
		meaning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(meaning)
		_rows_box.add_child(h)
		_rows.append({"box": h, "dot": dot, "ar": ar, "meaning": meaning,
			"word": w, "found": false})


func _on_words_changed(found: int, total: int) -> void:
	if not state:
		return
	_words_stat.text = "Kata %d/%d" % [found, total]
	var flags: Array = state.call("found_flags")
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var got: bool = i < flags.size() and bool(flags[i])
		row["found"] = got
		var w: Dictionary = row["word"]
		if got:
			row["ar"].text = str(w.get("ar", ""))
			row["ar"].add_theme_color_override("font_color", TEXT)
			row["meaning"].text = "%s · %s" % [str(w.get("latin", "")), str(w.get("id", ""))]
			row["meaning"].add_theme_color_override("font_color", MUTED)
			row["dot"].color = ACCENT
		else:
			row["ar"].text = "· · ·"
			row["ar"].add_theme_color_override("font_color", Color(MUTED, 0.45))
			row["meaning"].text = "kata hilang"
			row["meaning"].add_theme_color_override("font_color", Color(MUTED, 0.5))
			row["dot"].color = Color(MUTED, 0.35)
	_score.text = "%d poin" % int(state.get("score"))


func _on_word_found(entry: Dictionary, found: int, total: int) -> void:
	_toast_ar.text = str(entry.get("ar", ""))
	_toast_latin.text = str(entry.get("latin", ""))
	_toast_meaning.text = str(entry.get("id", ""))
	_toast.reset_size()
	if _toast_tw and _toast_tw.is_valid():
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_property(_toast, "modulate:a", 1.0, 0.18)
	_toast_tw.tween_interval(2.6)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.4)


func _on_lives_changed(lives: int, max_lives: int) -> void:
	var filled := "●".repeat(clampi(lives, 0, max_lives))
	var empty := "○".repeat(clampi(max_lives - lives, 0, max_lives))
	_pips.text = filled + empty
	_pips.add_theme_color_override("font_color", ACCENT if lives > 1 else DANGER)


func _on_kaidah_changed(correct: int, required: int) -> void:
	_kaidah_stat.text = "Kaidah %d/%d" % [correct, required]
	if state:
		_score.text = "%d poin" % int(state.get("score"))


func _on_question_asked(question: Dictionary, number: int) -> void:
	_question = question
	_busy_feedback = false
	_sheet_eyebrow.text = "KAIDAH · SOAL %d" % number
	var parts := _split_arabic(str(question.get("q", "")))
	_sheet_question.text = str(parts[0])
	_sheet_arabic.text = str(parts[1])
	_sheet_arabic.visible = str(parts[1]) != ""
	_sheet_feedback.text = ""
	if _list_open:
		_toggle_list()
	for b in _option_buttons:
		b.queue_free()
	_option_buttons.clear()
	var options: Array = question.get("options", [])
	for i in options.size():
		var b := _button("%d.  %s" % [i + 1, str(options[i])], false)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_on_option.bind(i))
		_sheet_options.add_child(b)
		_option_buttons.append(b)
	_sheet.visible = true
	_sheet.reset_size()
	_apply_metrics()
	if not _option_buttons.is_empty() and not _touch_mode:
		_option_buttons[0].grab_focus()


func _on_option(index: int) -> void:
	if _busy_feedback:
		return
	_busy_feedback = true
	for b in _option_buttons:
		b.disabled = true
	answer_requested.emit(index)


func _on_answered(correct: bool, chosen: int, question: Dictionary) -> void:
	var answer := int(question.get("answer", 0))
	for i in _option_buttons.size():
		var b: Button = _option_buttons[i]
		b.disabled = true
		if i == answer:
			b.add_theme_stylebox_override("normal", _panel_style(Color(0.31, 0.82, 0.71, 0.22)))
			b.add_theme_color_override("font_color", ACCENT)
		elif i == chosen:
			b.add_theme_stylebox_override("normal", _panel_style(Color(0.949, 0.408, 0.369, 0.18)))
			b.add_theme_color_override("font_color", DANGER)
	_sheet_feedback.text = ("Benar. " if correct else "Belum tepat. ") + str(question.get("note", ""))
	_sheet_feedback.add_theme_color_override("font_color", ACCENT if correct else DANGER)
	_sheet.reset_size()
	_apply_metrics()
	await get_tree().create_timer(2.2).timeout
	_sheet.visible = false
	_busy_feedback = false


func _on_level_cleared(index: int, level: Dictionary) -> void:
	var words: Array = state.get("collection")
	_end_eyebrow.text = "GERBANG TERBUKA"
	_end_title.text = "Jalur berikutnya terbuka"
	_end_body.text = "Semua kata dan kaidah level ini terkumpul. %d kata di tas, %d poin." % [words.size(), int(state.get("score"))]
	_fill_end_list(words)
	_end_button.text = "Selesai" if state.call("is_last_level") else "Lanjutkan perjalanan"
	_end_button.add_theme_color_override("font_color", BG)
	_end_button.add_theme_color_override("font_hover_color", BG)
	_end_button.add_theme_color_override("font_focus_color", BG)
	_end_button.remove_theme_stylebox_override("normal")
	_end_button.add_theme_stylebox_override("normal", _accent_style())
	_end_button.set_meta("mode", "continue")
	_end.visible = true
	_end.reset_size()
	_apply_metrics()
	_end_button.grab_focus()


func _on_run_lost() -> void:
	_end_eyebrow.text = "CAHAYA PADAM"
	_end_title.text = "Lentera habis"
	_end_body.text = "Tiga nyawa terpakai. Kata yang sudah kamu kumpulkan tetap di tas."
	_fill_end_list(state.get("collection"))
	_end_button.text = "Coba lagi"
	_end_button.remove_theme_stylebox_override("normal")
	_end_button.add_theme_stylebox_override("normal", _accent_style())
	_end_button.set_meta("mode", "retry")
	_end.visible = true
	_end.reset_size()
	_apply_metrics()
	_end_button.grab_focus()


func _on_run_won() -> void:
	_end_eyebrow.text = "SEMUA KAIDAH KEMBALI"
	_end_title.text = "Bahasa Arab pulih"
	_end_body.text = "Empat penjaga kalah, %d kata kembali ke hutan. Skor akhir %d." % [state.get("collection").size(), int(state.get("score"))]
	_fill_end_list(state.get("collection"))
	_end_button.text = "Mulai lagi"
	_end_button.set_meta("mode", "retry")
	_end.visible = true
	_end.reset_size()
	_apply_metrics()
	_end_button.grab_focus()


func _accent_style() -> StyleBoxFlat:
	var sb := _panel_style(ACCENT)
	sb.border_color = ACCENT
	return sb


func _fill_end_list(words: Array) -> void:
	for child in _end_list.get_children():
		child.queue_free()
	if words.is_empty():
		var none := _label("Belum ada kata yang terkumpul.", MUTED, 12)
		_end_list.add_child(none)
		return
	for w in words:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var ar := _label(str(w.get("ar", "")), TEXT, 17, true)
		ar.custom_minimum_size.x = 84
		h.add_child(ar)
		var rest := _label("%s · %s" % [str(w.get("latin", "")), str(w.get("id", ""))], MUTED, 12)
		rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(rest)
		_end_list.add_child(h)


func _on_end_pressed() -> void:
	var mode := str(_end_button.get_meta("mode", "continue"))
	_end.visible = false
	if mode == "retry":
		retry_requested.emit()
	else:
		continue_requested.emit()


# ------------------------------------------------------------------- controls

func _on_stick_moved(v: Vector2) -> void:
	if player:
		player.call("set_touch_move", v)


func _on_jump() -> void:
	if player:
		player.call("request_jump")


func _on_sprint(on: bool) -> void:
	if player:
		player.call("set_touch_sprint", on)


func _unhandled_input(event: InputEvent) -> void:
	if _sheet.visible and event is InputEventKey and event.pressed and not event.echo:
		var key: int = (event as InputEventKey).keycode
		if key >= KEY_1 and key <= KEY_4:
			_on_option(key - KEY_1)
			get_viewport().set_input_as_handled()


# -------------------------------------------------------------------- layout

func _layout() -> void:
	var cs := _root.size
	if cs.x < 1.0:
		cs = Vector2(1280, 720)
	var win := DisplayServer.window_get_size()
	var c2c := cs.x / maxf(float(win.x), 1.0)
	_touch_mode = DisplayServer.is_touchscreen_available() or win.x < 900.0 or cs.y > cs.x
	_touch_layer.visible = _touch_mode

	_k = clampf(c2c * 0.78, 1.0, 3.4)
	_apply_metrics()

	_mission.position = Vector2(16, 14) * _k
	_mission.custom_minimum_size.x = minf(300.0 * _k, cs.x - 32.0 * _k)
	_mission.reset_size()
	_mission.size.x = minf(_mission.size.x, cs.x - 32.0 * _k)
	_list_toggle.custom_minimum_size.y = 24.0 * _k

	var bottom_gap := 215.0 * _k if _touch_mode else 26.0 * _k
	_prompt.custom_minimum_size.x = minf(430.0 * _k, cs.x - 48.0 * _k)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(bottom_gap))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(bottom_gap + 46.0 * _k))
	if _touch_mode:
		_toast.position.y -= 34.0 * _k

	var m := 16.0 * c2c
	var stick_s := clampf(126.0 * c2c / 150.0, 0.9, 3.4)
	_stick.scale = Vector2(stick_s, stick_s)
	_stick.position = Vector2(m, cs.y - m - 150.0 * stick_s)

	var jump_s := clampf(72.0 * c2c / 92.0, 0.8, 3.2)
	_jump_btn.scale = Vector2(jump_s, jump_s)
	_jump_btn.position = Vector2(cs.x - m - 92.0 * jump_s, cs.y - m - 92.0 * jump_s)

	var sprint_s := clampf(58.0 * c2c / 78.0, 0.8, 3.2)
	_sprint_btn.scale = Vector2(sprint_s, sprint_s)
	_sprint_btn.position = Vector2(
		_jump_btn.position.x - 78.0 * sprint_s - 10.0 * c2c,
		_jump_btn.position.y + (92.0 - 78.0) * jump_s)

	var ambil_s := clampf(72.0 * c2c / 92.0, 0.8, 3.2)
	_ambil_btn.scale = Vector2(ambil_s, ambil_s)
	_ambil_btn.position = Vector2(
		_jump_btn.position.x,
		_jump_btn.position.y - 92.0 * ambil_s - 10.0 * c2c)


func _apply_metrics() -> void:
	var alive: Array = []
	for pair in _font_targets:
		var obj = pair[0]
		if is_instance_valid(obj):
			alive.append(pair)
			obj.add_theme_font_size_override("font_size", maxi(int(round(float(pair[1]) * _k)), 10))
	_font_targets = alive
	var mb := 44.0 * _k
	for b in _option_buttons:
		if is_instance_valid(b):
			b.custom_minimum_size.y = mb
	_end_button.custom_minimum_size.y = 46.0 * _k
	_end_scroll.custom_minimum_size.y = 140.0 * _k
	var sheet_w := minf(520.0 * _k, _root.size.x - 28.0 * _k)
	if _sheet_panel:
		_sheet_panel.custom_minimum_size.x = sheet_w
	if _end_panel:
		_end_panel.custom_minimum_size.x = sheet_w
