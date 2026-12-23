extends Node

signal status_changed
const CODE := 20
const VERSION := "2.5.0"
const OFFLINE := "Нет подключения к сети — игра работает офлайн"
const BAD_HASH := "Контрольная сумма неверна. Обновление отменено."
const MAX_BYTES := 150000000
const PART := "user://update.apk.part"
const READY := "user://update.apk"
var manifest_url: String = ProjectSettings.get_setting("release/manifest_url","")
var store_channel: String = ProjectSettings.get_setting("release/store_channel", "github")
var status := ""
var notes := ""
var sha := ""
var apk_url := ""
var busy := false
var fetching := false
var calls := 0
var request := HTTPRequest.new()

func _ready() -> void:
	add_child(request)
	request.timeout = 4.0
	# GitHub Releases redirects /releases/latest/download/... to its CDN (up to a few hops).
	request.max_redirects = 4
	request.request_completed.connect(completed)

func say(message: String) -> void:
	status = Loc.t(message)
	status_changed.emit()

func valid_url(url: String) -> bool:
	if not url.begins_with("https://") or url.length()>2048 or "\\" in url or "#" in url:
		return false
	var pattern := RegEx.new()
	pattern.compile("^https://([a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)(?:[.][a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+(?::([0-9]{1,5}))?(?:/[^?#]*)?$")
	var parsed := pattern.search(url)
	if not parsed or (parsed.get_string(2)!="" and (int(parsed.get_string(2))<1 or int(parsed.get_string(2))>65535)):
		return false
	for i: int in url.length():
		if url.unicode_at(i)<=32 or url.unicode_at(i)==127:
			return false
	return true

func clear_offer() -> void:
	apk_url = ""
	sha = ""
	notes = ""

func inspect(body: PackedByteArray) -> bool:
	clear_offer()
	var json := JSON.new()
	if body.size()>32768 or json.parse(body.get_string_from_utf8())!=OK or not json.data is Dictionary:
		say("Не удалось прочитать описание обновления")
		return false
	var d: Dictionary = json.data
	var semver := RegEx.new()
	semver.compile("^[0-9]{1,5}[.][0-9]{1,5}[.][0-9]{1,5}$")
	var n: Variant = d.get("version_code")
	if not (n is int or n is float) or n!=floor(n) or n<1 or n>2147483647 or not d.get("version") is String or not semver.search(d.version) or not d.get("notes") is String or not d.get("apk_url") is String or not valid_url(d.apk_url) or not d.get("sha256") is String or d.sha256.length()!=64 or not d.sha256.is_valid_hex_number(false) or d.sha256.left(1) in ["+","-"]:
		say("Описание обновления не прошло проверку")
		return false
	if int(n)<=CODE:
		say(Loc.t("У вас последняя версия ")+VERSION)
		return false
	sha = d.sha256.to_lower()
	apk_url = d.apk_url
	notes = d.notes.replace("\n"," ").left(90)
	say(Loc.t("Доступна версия ")+d.version)
	return true

func matches(digest: String) -> bool:
	if sha.is_empty() or sha!=digest:
		say(BAD_HASH)
		return false
	return true

func verify_buffer(bytes: PackedByteArray) -> bool:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	if bytes.size()>0 and bytes.size()<=MAX_BYTES:
		ctx.update(bytes)
		return matches(ctx.finish().hex_encode())
	return matches("")

func check_now() -> void:
	if busy:
		return
	clear_offer()
	if manifest_url.is_empty():
		say("Адрес обновлений не задан. Игра работает офлайн.")
	elif not valid_url(manifest_url):
		say("Укажи защищённый адрес HTTPS")
	else:
		start(manifest_url,false)

func open_download() -> bool:
	if busy or sha.length()!=64 or not valid_url(apk_url):
		return false
	if DisplayServer.get_name()=="headless":
		return false
	if OS.has_feature("android"):
		var opened := OS.shell_open(apk_url)==OK
		say("Загрузка в браузере. Открой APK в «Загрузках»." if opened else "Не удалось открыть браузер.")
		return opened
	download()
	return busy

func download() -> void:
	if not busy and not sha.is_empty() and valid_url(apk_url):
		start(apk_url,true)

func start(url: String,apk: bool) -> void:
	fetching = apk
	busy = true
	request.body_size_limit = MAX_BYTES if apk else 32768
	request.download_file = PART if apk else ""
	request.accept_gzip = false
	calls += 1
	say("Загрузка APK…" if apk else "Проверка обновлений…")
	if request.request(url)!=OK:
		completed(-1,0,PackedStringArray(),PackedByteArray())

func discard() -> void:
	if FileAccess.file_exists(PART):
		DirAccess.remove_absolute(PART)

func completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
		if fetching:
			discard()
		say(OFFLINE)
	elif not fetching:
		inspect(body)
	else:
		commit_file(PART,READY)

# Stream to a temporary file on Android. A failed transfer preserves the last verified file.
func commit_file(part: String, ready: String) -> bool:
	if not FileAccess.file_exists(part):
		say(OFFLINE)
		return false
	var handle := FileAccess.open(part,FileAccess.READ)
	if not handle:
		say("Не удалось прочитать загрузку")
		return false
	var size := handle.get_length()
	handle.close()
	if not matches(FileAccess.get_sha256(part) if size>0 and size<=MAX_BYTES else ""):
		DirAccess.remove_absolute(part)
		return false
	if DirAccess.rename_absolute(part,ready)!=OK:
		DirAccess.remove_absolute(part)
		say("Не удалось сохранить обновление")
		return false
	clear_offer()
	say("APK проверен и сохранён. Установка вручную.")
	return true
