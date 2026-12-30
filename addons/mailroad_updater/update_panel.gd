extends VBoxContainer
## Compact settings control. All update operations require an explicit tap.
const RELEASE_PAGE := "https://github.com/borizzzru-dot/MailRoad-2D/releases/latest"
@onready var version_label: Label = $Version
@onready var status_label: Label = $Status
@onready var progress_bar: ProgressBar = $Progress
@onready var main_button: Button = $Actions/Main
@onready var secondary_button: Button = $Actions/Secondary
@onready var note_label: Label = $Note
var android_updater: Object
var _phase: String = ""
var _elapsed := 0.0

func _ready() -> void:
	version_label.text = "Версия: " + str(ProjectSettings.get_setting("application/config/version", "17.0"))
	main_button.pressed.connect(_main)
	secondary_button.pressed.connect(_secondary)
	if Engine.has_singleton("MailRoadUpdater"):
		android_updater = Engine.get_singleton("MailRoadUpdater")
		_refresh()
		set_process(true)
	else:
		set_process(false)
		if OS.get_name() == "Android":
			status_label.text = "В этой сборке модуль обновлений недоступен. Установите официальный APK Mail Road."
			main_button.text = "Страница релизов"
			note_label.text = "Откроется официальный репозиторий GitHub."
		else:
			status_label.text = "Встроенная установка обновлений доступна в Android-версии игры."
			main_button.text = "Страница релизов"
			note_label.text = "На компьютере можно проверить новые версии в официальном репозитории."

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.25 and is_visible_in_tree():
		_elapsed = 0.0
		_refresh()

func _refresh() -> void:
	if android_updater == null:
		return
	var state: Variant = JSON.parse_string(str(android_updater.call("getUpdateState")))
	if not state is Dictionary:
		status_label.text = "Модуль обновлений не ответил."
		main_button.disabled = true
		return
	_phase = str(state.get("phase", "idle"))
	var busy: bool = bool(state.get("busy", false))
	status_label.text = str(state.get("message", "Проверяем обновление…"))
	progress_bar.visible = _phase in ["downloading", "cancelling", "verifying"]
	progress_bar.value = int(state.get("progress", 0))
	main_button.disabled = busy
	secondary_button.visible = _phase in ["available", "downloading", "verified", "installer", "permission"]
	secondary_button.disabled = busy and _phase != "downloading"
	secondary_button.text = "Отмена" if _phase == "downloading" else "Проверить снова"
	match _phase:
		"available":
			main_button.text = "Скачать"
		"verified", "installer":
			main_button.text = "Установить"
		"permission":
			main_button.text = "Разрешение Android"
		"checking":
			main_button.text = "Проверяем…"
		"downloading", "cancelling":
			main_button.text = "Скачиваем…"
		"verifying":
			main_button.text = "Проверяем APK…"
		_:
			main_button.text = "Проверить"

func _main() -> void:
	if android_updater == null:
		OS.shell_open(RELEASE_PAGE)
		return
	match _phase:
		"available":
			android_updater.call("downloadUpdate")
		"verified", "installer":
			android_updater.call("installUpdate")
		"permission":
			android_updater.call("openInstallPermissionSettings")
		"checking", "downloading", "verifying", "cancelling":
			return
		_:
			android_updater.call("checkForUpdate")
	_refresh()

func _secondary() -> void:
	if android_updater == null:
		return
	if _phase == "downloading":
		android_updater.call("cancelUpdate")
	else:
		android_updater.call("checkForUpdate")
	_refresh()
