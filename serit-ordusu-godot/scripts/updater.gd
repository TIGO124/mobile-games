extends Node
## The Güncelle button: asks GitHub Releases for a newer serit-ordusu-v1.0.N APK,
## downloads it into the app's own folder and opens Android's install screen.
## If the phone will not open the file, the APK link opens in the browser instead.

signal changed(st: Dictionary)

const API := "https://api.github.com/repos/TIGO124/mobile-games/releases?per_page=30"
const PREFIX := "serit-ordusu-v"
const RELEASES := "https://github.com/TIGO124/mobile-games/releases"
const DL_PREFIX := "https://github.com/TIGO124/mobile-games/releases/download/"
const APK := "user://update.apk"

var st := {"state": "idle"}
var http_check: HTTPRequest
var http_dl: HTTPRequest
var my_name := "1.0.0"
var my_code := 0
var silent := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	my_name = str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	my_code = code_of(PREFIX + my_name)
	http_check = HTTPRequest.new()
	http_check.timeout = 15.0
	add_child(http_check)
	http_check.request_completed.connect(_on_check)
	http_dl = HTTPRequest.new()
	http_dl.timeout = 600.0
	http_dl.download_file = APK
	http_dl.use_threads = true
	add_child(http_dl)
	http_dl.request_completed.connect(_on_download)
	_drop_old_apk()


## a downloaded APK is only needed until it is installed: one left from an earlier day takes ~55 MB for nothing
func _drop_old_apk() -> void:
	if not FileAccess.file_exists(APK):
		return
	var age := Time.get_unix_time_from_system() - FileAccess.get_modified_time(APK)
	if age > 600.0:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(APK))


## "serit-ordusu-v1.0.12" -> 12 (the build number is the APK's version code), or -1
static func code_of(tag: String) -> int:
	if not tag.begins_with(PREFIX):
		return -1
	var v := tag.substr(PREFIX.length())
	var dot := v.rfind(".")
	var tail := v.substr(dot + 1) if dot >= 0 else v
	if not tail.is_valid_int():
		return -1
	return tail.to_int()


func on_phone() -> bool:
	return OS.get_name() == "Android"


func _put_state(s: Dictionary) -> void:
	st = s
	changed.emit(st)


func press() -> void:
	if not on_phone():
		OS.shell_open(RELEASES)
		return
	var s: String = st["state"]
	if s == "checking" or s == "downloading":
		return
	if s == "available":
		download()
	elif s == "ready":
		install()
	elif s == "installing":
		# the install screen did not open the first time: hand the download to the browser
		OS.shell_open(str(st.get("url", RELEASES)))
		_put_state({"state": "browser", "version": st.get("version", ""), "url": st.get("url", RELEASES)})
	elif s == "browser":
		OS.shell_open(str(st.get("url", RELEASES)))
	else:
		check(false)


func check(quiet: bool) -> void:
	silent = quiet
	if not quiet:
		_put_state({"state": "checking"})
	var err := http_check.request(API, PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: SeritOrdusu-Godot"]))
	if err != OK:
		_fail("Bağlantı kurulamadı")


func _fail(msg: String) -> void:
	if silent:
		_put_state({"state": "idle"})
	else:
		_put_state({"state": "error", "message": msg})


func _on_check(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_fail("Bağlantı kurulamadı")
		return
	if code != 200:
		_fail("GitHub şu an çok yoğun, biraz sonra" if code == 403 or code == 429 else "GitHub'a ulaşılamadı")
		return
	var list = JSON.parse_string(body.get_string_from_utf8())
	if typeof(list) != TYPE_ARRAY:
		_fail("GitHub'a ulaşılamadı")
		return
	var best := -1
	var best_name := ""
	var best_url := ""
	for r in list:
		if typeof(r) != TYPE_DICTIONARY:
			continue
		if r.get("draft", false) or r.get("prerelease", false):
			continue
		var tag := str(r.get("tag_name", ""))
		var vc := code_of(tag)
		if vc <= best:
			continue
		var assets = r.get("assets", [])
		if typeof(assets) != TYPE_ARRAY:
			continue
		for a in assets:
			if typeof(a) == TYPE_DICTIONARY and str(a.get("name", "")).ends_with(".apk"):
				best = vc
				best_name = tag.substr(PREFIX.length())
				best_url = str(a.get("browser_download_url", ""))
				break
	silent = false
	if best > my_code and best_url.begins_with(DL_PREFIX):
		_put_state({"state": "available", "version": best_name, "url": best_url})
	else:
		_put_state({"state": "latest"})


func download() -> void:
	var url: String = st.get("url", "")
	if not url.begins_with(DL_PREFIX):
		check(false)
		return
	http_dl.cancel_request()
	_put_state({"state": "downloading", "version": st.get("version", ""), "url": url, "progress": 0.0})
	var err := http_dl.request(url, PackedStringArray(["User-Agent: SeritOrdusu-Godot"]))
	if err != OK:
		_put_state({"state": "error", "message": "İndirme başlamadı", "url": url})


func _process(_dt: float) -> void:
	if st.get("state", "") == "downloading":
		var total := http_dl.get_body_size()
		if total > 0:
			var p := float(http_dl.get_downloaded_bytes()) / float(total)
			if absf(p - float(st.get("progress", 0.0))) > 0.01:
				st["progress"] = p
				changed.emit(st)


func _on_download(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var url: String = st.get("url", "")
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_put_state({"state": "available", "version": st.get("version", ""), "url": url, "message": "İndirme yarıda kaldı"})
		return
	_put_state({"state": "ready", "version": st.get("version", ""), "url": url})
	install()


func install() -> void:
	var url: String = st.get("url", "")
	var path := ProjectSettings.globalize_path(APK)
	var err := OS.shell_open(path)
	if err == OK:
		_put_state({"state": "installing", "version": st.get("version", ""), "url": url})
	else:
		# the phone would not hand the file to its installer: let the browser download it instead
		OS.shell_open(url)
		_put_state({"state": "browser", "version": st.get("version", ""), "url": url})


## what the menu shows for the current state: [button text, message, button style, enabled]
func view() -> Array:
	var v := "Sürüm " + my_name
	var s: String = st.get("state", "idle")
	if not on_phone():
		return ["Güncelle", "Telefon uygulaması GitHub sayfasında", "ghost", true]
	match s:
		"checking":
			return ["Güncelle", "Yeni sürüm aranıyor…", "ghost", false]
		"latest":
			return ["Güncelle", v + ", en yeni sürüm bu", "ghost", true]
		"available":
			var extra := str(st.get("message", ""))
			return ["Yeni sürümü kur", (extra + ". " if extra != "" else "") + "Yeni sürüm hazır: " + str(st.get("version", "")), "green", true]
		"downloading":
			return ["Güncelle", "İndiriliyor… %" + str(int(float(st.get("progress", 0.0)) * 100.0)), "ghost", false]
		"ready":
			return ["Kur", "İndirildi, kurmak için dokun", "green", true]
		"installing":
			return ["Kur", "Kurulum ekranında Güncelle'ye dokun. Açılmadıysa buraya tekrar dokun.", "green", true]
		"browser":
			return ["Kur", "Tarayıcıda indiriliyor; inince dosyaya dokun", "green", true]
		"error":
			return ["Güncelle", str(st.get("message", "Bağlantı kurulamadı")) + ". Tekrar dene.", "ghost", true]
	return ["Güncelle", v, "ghost", true]
