extends ConfirmationDialog

const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
const Backup := preload("res://PerryParry/scripts/save_backup.gd")
const Store := preload("res://PerryParry/scripts/save_store.gd")
var backup
var include_run := CheckBox.new()
var status := Label.new()
var chooser
var reader
var selected_callback
var read_callback
var failure_callback

func _ready() -> void:
	title = "Save backups"
	Style.dialog(self)
	Style.checkbox(include_run)
	backup = Backup.new(UpgradeManager,SettingsManager)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",12)
	box.custom_minimum_size.x = 430
	add_child(box)
	include_run.text = "Include active run in export"
	include_run.button_pressed = true
	box.add_child(include_run)
	for caption in ["Export backup","Import backup"]:
		var button := Button.new()
		button.text = caption
		Style.action(button,false)
		button.custom_minimum_size.y = 38
		box.add_child(button)
		button.pressed.connect(_choose.bind(caption == "Export backup"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 70
	box.add_child(status)
	get_ok_button().text = "Close"
	get_cancel_button().hide()
	if OS.has_feature("web"):
		selected_callback = JavaScriptBridge.create_callback(_selected)
		read_callback = JavaScriptBridge.create_callback(_read)
		failure_callback = JavaScriptBridge.create_callback(_failed)

func open() -> void:
	status.text = "Backups contain records, build preferences and settings."
	if OS.has_feature("web") and not OS.is_userfs_persistent():
		status.text = "Browser storage may be temporary. Download a backup before leaving."
	popup_centered()

func _choose(exporting: bool) -> void:
	var text: String = backup.export_json(include_run.button_pressed) if exporting else ""
	if exporting and text.is_empty():
		status.text = backup.error
		return
	if OS.has_feature("web"):
		if exporting:
			JavaScriptBridge.download_buffer(text.to_utf8_buffer(),"perry-parry.json","application/json")
			status.text = "Download requested. Check your browser downloads."
		else:
			chooser = JavaScriptBridge.get_interface("document").createElement("input")
			chooser.type = "file"
			chooser.accept = ".json,application/json"
			chooser.onchange = selected_callback
			chooser.click()
		return
	var picker := FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	picker.add_filter("*.json","Perry Parry backup")
	add_child(picker)
	if exporting:
		picker.current_file = "perry-parry.json"
	picker.file_selected.connect(func(path):
		if exporting:
			status.text = "Backup exported." if Store.write_file(path,text) else "Could not write backup."
		else:
			_preview(Store.read_file(path))
		picker.queue_free())
	picker.canceled.connect(picker.queue_free)
	picker.popup_centered_ratio(0.75)

func _selected(_args: Array) -> void:
	if not chooser or not chooser.files.length: return
	var file = chooser.files.item(0)
	if file.size > Store.LIMIT:
		status.text = "Backup exceeds 8 MiB."
		return
	reader = JavaScriptBridge.create_object("FileReader")
	reader.onload = read_callback
	reader.onerror = failure_callback
	reader.readAsText(file)

func _failed(_args: Array) -> void:
	status.text = "Could not read backup."

func _read(_args: Array) -> void:
	if visible:
		_preview(reader.result)

func _preview(text: String) -> void:
	var files: Dictionary = backup.prepare(text)
	if files.is_empty():
		status.text = backup.error
		return
	var prompt := ConfirmationDialog.new()
	add_child(prompt)
	prompt.title = "Replace local profile?"
	prompt.dialog_text = "Replace records, build and settings?\n" + ("Replace the current run with the imported checkpoint." if files.has("run_save.json") else "This backup has no run. The current checkpoint will be removed.")
	prompt.ok_button_text = "Restore"
	prompt.confirmed.connect(func():
		if backup.restore(text):
			get_tree().reload_current_scene()
		else:
			status.text = backup.error
		prompt.queue_free())
	prompt.canceled.connect(prompt.queue_free)
	Style.dialog(prompt,true)
	prompt.popup_centered()
