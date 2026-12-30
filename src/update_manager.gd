extends Node

signal status_changed
const CODE := 21
const VERSION := "2.6.0"
const RUSTORE_URL := "https://www.rustore.ru/catalog/app/org.dinoquantum.squad"
const OFFLINE := "Нет подключения к сети — игра работает офлайн"
const UNREACHABLE := "Сервер обновлений не отвечает. Проверь Wi-Fi или попробуй позже — игра работает офлайн."
const BAD_HASH := "Контрольная сумма неверна. Обновление отменено."
const MAX_BYTES := 150000000
const PART := "user://update.apk.part"
const READY := "user://update.apk"
const TIMEOUT := 12.0
const MAX_REDIRECTS := 4
const PARSE_INVALID := 0
const PARSE_CURRENT := 1
const PARSE_NEW := 2
# Live transport phases shown by the update dialog while busy. The values are Loc keys.
const PHASE_IDLE := ""
const PHASE_CONNECT := "Соединение..."
const PHASE_FALLBACK := "Резервный сервер..."
const PHASE_PARSING := "Разбор манифеста..."
const PHASE_DOWNLOAD := "Загрузка APK…"
const PARSE_PHASE_VISIBLE_MS := 480
var phase := PHASE_IDLE
var _phase_hold_until := 0
var manifest_url: String = ProjectSettings.get_setting("release/manifest_url","")
var fallback_manifest_url: String = ProjectSettings.get_setting("release/fallback_manifest_url","")
var store_channel: String = ProjectSettings.get_setting("release/store_channel", "github")
var status := ""
var notes := ""
var sha := ""
var apk_url := ""
var busy := false
var fetching := false
var calls := 0
var silent_checked := false
var update_available := false
var available_version := ""
var retries_left := 0
var using_fallback := false
# Optional QA seams, empty in production: opener(url) -> int replaces OS.shell_open,
# transport(url, apk) -> int replaces HTTPRequest.request so state-machine tests never touch the network.
var opener: Callable = Callable()
var transport: Callable = Callable()
var _quiet := false
var _active_url := ""
var _parse_state := PARSE_INVALID
var request := HTTPRequest.new()

func _ready() -> void:
	add_child(request)
	# Mobile networks in RF can stall on a cold DNS/TLS handshake: allow up to 12 seconds.
	request.timeout = TIMEOUT
	# GitHub Releases redirects /releases/latest/download/... to its CDN (up to a few hops).
	request.max_redirects = MAX_REDIRECTS
	request.request_completed.connect(completed)

func say(message: String) -> void:
	status = Loc.t(message)
	status_changed.emit()

func phase_text() -> String:
	return Loc.t(phase) if not phase.is_empty() else ""

# True while the dialog has something live to paint: an HTTP round trip, APK download, or the
# short visibility window of the parse phase (so even an instant local parse is readable).
func animating() -> bool:
	if busy:
		return true
	if not phase.is_empty() and Time.get_ticks_msec()>=_phase_hold_until:
		phase = PHASE_IDLE
	return not phase.is_empty()

func display_status() -> String:
	var live: String = phase_text()
	return live if not live.is_empty() else status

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

func inspect(body: PackedByteArray, quiet: bool = false) -> bool:
	clear_offer()
	update_available = false
	available_version = ""
	_parse_state = PARSE_INVALID
	var json := JSON.new()
	if body.size()>32768 or json.parse(body.get_string_from_utf8())!=OK or not json.data is Dictionary:
		if not quiet:
			say("Не удалось прочитать описание обновления")
		return false
	var d: Dictionary = json.data
	var semver := RegEx.new()
	semver.compile("^[0-9]{1,5}[.][0-9]{1,5}[.][0-9]{1,5}$")
	var n: Variant = d.get("version_code")
	if not (n is int or n is float) or n!=floor(n) or n<1 or n>2147483647 or not d.get("version") is String or not semver.search(d.version) or not d.get("notes") is String or not d.get("apk_url") is String or not valid_url(d.apk_url) or not d.get("sha256") is String or d.sha256.length()!=64 or not d.sha256.is_valid_hex_number(false) or d.sha256.left(1) in ["+","-"]:
		if not quiet:
			say("Описание обновления не прошло проверку")
		return false
	if int(n)<=CODE:
		update_available = false
		available_version = ""
		_parse_state = PARSE_CURRENT
		if not quiet:
			say(Loc.t("У вас последняя версия ")+VERSION)
		return false
	sha = d.sha256.to_lower()
	apk_url = d.apk_url
	notes = d.notes.replace("\n"," ").left(90)
	update_available = true
	available_version = str(d.version)
	_parse_state = PARSE_NEW
	say(Loc.t("Доступна версия ")+available_version)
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
	_begin_check(false)

# Quiet launch check: at most once per app session, never in headless tests/CI.
func check_silent() -> void:
	if DisplayServer.get_name()=="headless":
		return
	if silent_checked:
		return
	silent_checked = true
	if busy:
		return
	if not valid_url(manifest_url) and not valid_url(fallback_manifest_url):
		return
	_begin_check(true)

func _begin_check(quiet: bool) -> void:
	_quiet = quiet
	phase = PHASE_IDLE
	fetching = false
	using_fallback = false
	retries_left = 0
	_active_url = ""
	clear_offer()
	update_available = false
	available_version = ""
	if not manifest_url.is_empty():
		if valid_url(manifest_url):
			_send_manifest(manifest_url,false)
		else:
			# A malformed primary is a configuration error, not a reason to contact the backup.
			_config_error()
	elif valid_url(fallback_manifest_url):
		_send_manifest(fallback_manifest_url,true)
	else:
		_config_error()

func _config_error() -> void:
	if _quiet:
		return
	if manifest_url.is_empty() and fallback_manifest_url.is_empty():
		say("Адрес обновлений не задан. Игра работает офлайн.")
	else:
		say("Укажи защищённый адрес HTTPS")

func _send_manifest(url: String, is_fallback: bool) -> void:
	using_fallback = is_fallback
	_active_url = url
	retries_left = 1
	start(url,false)

func _retryable(result: int) -> bool:
	return result==-1 or result==HTTPRequest.RESULT_CANT_CONNECT or result==HTTPRequest.RESULT_CANT_RESOLVE or result==HTTPRequest.RESULT_CONNECTION_ERROR or result==HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR or result==HTTPRequest.RESULT_NO_RESPONSE or result==HTTPRequest.RESULT_TIMEOUT

# Try the backup mirror after a failed primary. Manual checks report the final failure only.
func _manifest_failed(report_network: bool) -> void:
	if not using_fallback and valid_url(fallback_manifest_url):
		_send_manifest(fallback_manifest_url,true)
		return
	phase = PHASE_IDLE
	if report_network and not _quiet:
		say(UNREACHABLE)

func action_ready() -> bool:
	if busy:
		return false
	if store_channel=="rustore":
		return update_available
	return not apk_url.is_empty() and sha.length()==64 and valid_url(apk_url)

# The only external destination the download button may use for the current channel.
func action_url() -> String:
	if store_channel=="rustore":
		return RUSTORE_URL
	return apk_url

func _can_open_external() -> bool:
	if opener.is_valid():
		return true
	return DisplayServer.get_name()!="headless"

func _external_open(url: String) -> bool:
	if opener.is_valid():
		return int(opener.call(url))==OK
	return OS.shell_open(url)==OK

# RuStore builds never open apk_url and never download or install an APK: the store delivers updates.
func open_store() -> bool:
	if not _can_open_external():
		return false
	var opened := _external_open(RUSTORE_URL)
	say("Открываем RuStore…" if opened else "Не удалось открыть браузер.")
	return opened

func open_download() -> bool:
	if busy:
		return false
	if store_channel=="rustore":
		if not update_available:
			return false
		return open_store()
	if sha.length()!=64 or not valid_url(apk_url):
		return false
	if not _can_open_external():
		return false
	if OS.has_feature("android"):
		var opened := _external_open(apk_url)
		say("Загрузка в браузере. Открой APK в «Загрузках»." if opened else "Не удалось открыть браузер.")
		return opened
	download()
	return busy

func download() -> void:
	if store_channel=="rustore":
		return
	if not busy and not sha.is_empty() and valid_url(apk_url):
		_quiet = false
		start(apk_url,true)

func start(url: String,apk: bool) -> void:
	fetching = apk
	if apk:
		_quiet = false
	_active_url = url
	busy = true
	request.body_size_limit = MAX_BYTES if apk else 32768
	request.download_file = PART if apk else ""
	request.accept_gzip = false
	calls += 1
	if apk:
		phase = PHASE_DOWNLOAD
		say(PHASE_DOWNLOAD)
	else:
		phase = PHASE_FALLBACK if using_fallback else PHASE_CONNECT
		if not _quiet:
			say(phase)
	if transport.is_valid():
		if int(transport.call(url,apk))!=OK:
			completed(-1,0,PackedStringArray(),PackedByteArray())
		return
	if request.request(url)!=OK:
		completed(-1,0,PackedStringArray(),PackedByteArray())

func discard() -> void:
	if FileAccess.file_exists(PART):
		DirAccess.remove_absolute(PART)

func completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	phase = PHASE_IDLE
	if fetching:
		if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
			discard()
			say(OFFLINE)
		else:
			commit_file(PART,READY)
		return
	if result==HTTPRequest.RESULT_SUCCESS and code==200:
		# The manifest is now in memory. Announce the parse phase before validation and publish it
		# through status_changed so the dialog paints a live phase even on a fast local response.
		phase = PHASE_PARSING
		_phase_hold_until = Time.get_ticks_msec()+PARSE_PHASE_VISIBLE_MS
		if not _quiet:
			say(PHASE_PARSING)
		inspect(body,_quiet)
		if _parse_state==PARSE_INVALID:
			_manifest_failed(false)
		return
	if _retryable(result) and retries_left>0:
		retries_left -= 1
		start(_active_url,false)
		return
	_manifest_failed(true)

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
