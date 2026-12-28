## Checks that the setup screen keeps the checkbox values when it builds
## again. Usage:
## godot --headless --path godot --script res://tests/setup_boxes.gd
extends SceneTree

const ENGLISH_TEXT := "English translation"
const SMALL_TEXT := "Smaller files (WebP images, lower audio quality)"

var _started := false


func _process(_delta: float) -> bool:
	if _started:
		return false
	_started = true
	var ok := _run()
	quit(0 if ok else 1)
	return true


func _find_box(node: Node, label: String) -> CheckBox:
	if node is CheckBox and node.text == label:
		return node
	for child in node.get_children():
		var found := _find_box(child, label)
		if found != null:
			return found
	return null


func _check_case(name: String, mobile: bool) -> bool:
	var main_script := load("res://src/main.gd")
	var main: Control = main_script.new()
	var app: Node = root.get_node("App")
	var old_mobile: bool = app.mobile
	app.mobile = mobile
	root.add_child(main)

	var has_patch := FileAccess.file_exists(main.PATCH)
	main.show_setup()
	var english := _find_box(main.current, ENGLISH_TEXT)
	var small := _find_box(main.current, SMALL_TEXT)
	if english == null or small == null:
		printerr(name, ": missing checkbox")
		app.mobile = old_mobile
		main.free()
		return false

	var ok := true
	print(name, " initial: patch=", has_patch, " english=", english.button_pressed,
		" disabled=", english.disabled, " small=", small.button_pressed)
	if english.button_pressed != has_patch or english.disabled != (not has_patch):
		printerr(name, ": wrong initial English checkbox state")
		ok = false
	if small.button_pressed != mobile:
		printerr(name, ": wrong initial Smaller files checkbox state")
		ok = false

	var target_english := (not english.button_pressed) if has_patch else false
	var target_small := not small.button_pressed
	if has_patch:
		english.button_pressed = target_english
	small.button_pressed = target_small
	print(name, " before: english=", english.button_pressed, " small=", small.button_pressed)

	# Press the first "Select" button and select a file, as the user does.
	for b in main.current.find_children("*", "Button", true, false):
		if b.text == "Select":
			b.pressed.emit()
			break
	var dialogs := main.find_children("*", "FileDialog", true, false)
	if dialogs.is_empty():
		printerr(name, ": missing file dialog")
		app.mobile = old_mobile
		main.free()
		return false
	var dialog: FileDialog = dialogs[-1]
	dialog.file_selected.emit("/tmp/game.nsp")
	english = _find_box(main.current, ENGLISH_TEXT)
	small = _find_box(main.current, SMALL_TEXT)
	print(name, " after file select: english=", english.button_pressed, " small=", small.button_pressed)
	if english.button_pressed != target_english or small.button_pressed != target_small:
		ok = false

	# Simulate failed import rebuild.
	main.show_setup("The import failed: test")
	english = _find_box(main.current, ENGLISH_TEXT)
	small = _find_box(main.current, SMALL_TEXT)
	print(name, " after error: english=", english.button_pressed, " small=", small.button_pressed)
	if english.button_pressed != target_english or small.button_pressed != target_small:
		ok = false

	# Simulate Android resume rebuild.
	main._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	english = _find_box(main.current, ENGLISH_TEXT)
	small = _find_box(main.current, SMALL_TEXT)
	print(name, " after resume: english=", english.button_pressed, " small=", small.button_pressed)
	if english.button_pressed != target_english or small.button_pressed != target_small:
		ok = false

	if english.disabled != (not has_patch):
		printerr(name, ": wrong English disabled state after rebuild")
		ok = false

	app.mobile = old_mobile
	main.free()
	return ok


func _run() -> bool:
	var ok_desktop := _check_case("desktop", false)
	var ok_mobile := _check_case("mobile", true)
	var ok := ok_desktop and ok_mobile
	print("result: ", "pass" if ok else "FAIL")
	return ok
