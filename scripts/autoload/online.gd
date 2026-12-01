extends Node
## Online accounts and cloud saves.
##
## A username + password account on the Inkbound account server
## (server/worker.js). While logged in, the meta profile (unlocks, Lumens,
## levels, achievements, stats) syncs automatically: changes upload a few
## seconds after they happen, and the cloud copy is pulled on launch and when
## the app returns to the foreground. Saves carry a revision number, so two
## devices never silently overwrite each other; when both changed, the player
## chooses which copy to keep. Runs in progress stay on their device.

signal status_changed

const CONFIG_PATH := "res://data/online.json"
const UPLOAD_DELAY := 4.0
const RESUME_SYNC_GAP_MS := 60000

var account_path := "user://account.cfg"
var server_url := ""
var username := ""
var token := ""
var sync_rev := 0          # cloud revision the local profile is based on
var dirty := false         # local profile changed since the last upload
var last_sync := 0         # unix time of the last successful sync
var busy := false
var status := ""
var error := ""
## Pending choice when both copies changed: {rev, updated, device, data}.
var conflict := {}
## Tests swap in a fake server: func(method, path, body, token) -> Dictionary.
var transport: Callable

var _applying := false
var _upload_timer: Timer
var _last_resume_sync := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_config()
	_load_account()
	_upload_timer = Timer.new()
	_upload_timer.one_shot = true
	_upload_timer.timeout.connect(func() -> void: sync())
	add_child(_upload_timer)
	Game.profile_changed.connect(_on_profile_changed)
	if logged_in():
		sync.call_deferred()


func configured() -> bool:
	return not server_url.is_empty() or transport.is_valid()


func logged_in() -> bool:
	return not token.is_empty() and not username.is_empty()


func _load_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if d is Dictionary:
		server_url = str((d as Dictionary).get("server_url", "")).strip_edges().trim_suffix("/")


func _load_account() -> void:
	var cf := ConfigFile.new()
	if cf.load(account_path) != OK:
		return
	username = str(cf.get_value("account", "username", ""))
	token = str(cf.get_value("account", "token", ""))
	sync_rev = int(cf.get_value("account", "sync_rev", 0))
	dirty = bool(cf.get_value("account", "dirty", false))
	last_sync = int(cf.get_value("account", "last_sync", 0))


func _save_account() -> void:
	var cf := ConfigFile.new()
	cf.set_value("account", "username", username)
	cf.set_value("account", "token", token)
	cf.set_value("account", "sync_rev", sync_rev)
	cf.set_value("account", "dirty", dirty)
	cf.set_value("account", "last_sync", last_sync)
	cf.save(account_path)


func _set_status(s: String, err: String = "") -> void:
	status = s
	error = err
	status_changed.emit()


func device_name() -> String:
	var m := OS.get_model_name()
	return OS.get_name() if m.is_empty() or m == "GenericDevice" else "%s (%s)" % [OS.get_name(), m]


# --- Transport -------------------------------------------------------------------

func request(method: String, path: String, body: Dictionary = {}) -> Dictionary:
	if transport.is_valid():
		var fr: Variant = transport.call(method, path, body, token)
		return fr if fr is Dictionary else {"ok": false, "status": 0, "error": "No response."}
	if server_url.is_empty():
		return {"ok": false, "status": 0, "error": "Online accounts aren't set up for this build."}
	var http := HTTPRequest.new()
	http.timeout = 20.0
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if not token.is_empty():
		headers.append("Authorization: Bearer " + token)
	var m := HTTPClient.METHOD_GET
	match method:
		"POST":
			m = HTTPClient.METHOD_POST
		"PUT":
			m = HTTPClient.METHOD_PUT
		"DELETE":
			m = HTTPClient.METHOD_DELETE
	var payload := "" if method == "GET" else JSON.stringify(body)
	if http.request(server_url + path, headers, m, payload) != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "error": "Couldn't reach the server."}
	var res: Array = await http.request_completed
	http.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": 0, "error": "Couldn't reach the server. Check your connection."}
	var code := int(res[1])
	var raw: PackedByteArray = res[3]
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	var d: Dictionary = parsed if parsed is Dictionary else {}
	d["status"] = code
	if not d.has("ok"):
		d["ok"] = code >= 200 and code < 300
	if not bool(d["ok"]) and not d.has("error"):
		d["error"] = "Server error (%d)." % code
	return d


# --- Sync decision ---------------------------------------------------------------

## What to do given local and cloud state: "none", "upload", "download",
## "conflict" or "force_upload" (cloud was reset).
static func decide_sync(local_dirty: bool, base_rev: int, cloud_rev: int) -> String:
	if cloud_rev == base_rev:
		return "upload" if local_dirty else "none"
	if cloud_rev > base_rev:
		return "conflict" if local_dirty else "download"
	return "force_upload"


## A profile with no real progress can be replaced without asking.
static func is_fresh(p: MetaProfile) -> bool:
	return int(p.stats.get("runs_started", 0)) == 0 and p.lifetime_lumens <= 0 and p.unlocked.is_empty()


static func summarize(d: Dictionary) -> String:
	var p := MetaProfile.from_dict(d)
	var levels := 0
	for cid in DB.class_order:
		levels = maxi(levels, p.class_level(str(cid)))
	return "%d runs · %d wins · %d Lumens · %d achievements · best level %d" % [
		int(p.stats.get("runs_started", 0)), int(p.stats.get("runs_won", 0)), p.lumens, p.achievements.size(), levels]


# --- Account actions -------------------------------------------------------------

func register(user: String, password: String) -> Dictionary:
	return await _sign_in("/v1/register", user, password)


func login(user: String, password: String) -> Dictionary:
	return await _sign_in("/v1/login", user, password)


func _sign_in(path: String, user: String, password: String) -> Dictionary:
	if busy:
		return {"ok": false, "error": "Please wait…"}
	busy = true
	_set_status("Connecting…")
	var r: Dictionary = await request("POST", path, {"username": user.strip_edges(), "password": password})
	busy = false
	if not bool(r.get("ok", false)):
		_set_status("", str(r.get("error", "Something went wrong.")))
		return r
	username = str(r.get("username", user))
	token = str(r.get("token", ""))
	sync_rev = 0
	dirty = true
	conflict = {}
	_save_account()
	var cloud_rev := int(r.get("rev", 0))
	if cloud_rev == 0:
		await _upload(true)
	elif is_fresh(Game.profile):
		await _download()
	else:
		await _fetch_conflict()
	return r


func logout() -> void:
	if logged_in():
		if dirty and conflict.is_empty():
			await sync()
		await request("POST", "/v1/logout")
	username = ""
	token = ""
	sync_rev = 0
	dirty = false
	conflict = {}
	_save_account()
	_set_status("Logged out.")


func change_password(old_pw: String, new_pw: String) -> Dictionary:
	var r: Dictionary = await request("POST", "/v1/password", {"old_password": old_pw, "new_password": new_pw})
	_set_status("Password changed." if bool(r.get("ok", false)) else "", "" if bool(r.get("ok", false)) else str(r.get("error", "")))
	return r


func delete_account(password: String) -> Dictionary:
	var r: Dictionary = await request("DELETE", "/v1/account", {"password": password})
	if bool(r.get("ok", false)):
		username = ""
		token = ""
		sync_rev = 0
		dirty = false
		conflict = {}
		_save_account()
		_set_status("Account deleted. Your progress stays on this device.")
	else:
		_set_status("", str(r.get("error", "")))
	return r


# --- Syncing ---------------------------------------------------------------------

func _on_profile_changed() -> void:
	if _applying or not logged_in():
		return
	dirty = true
	_save_account()
	if conflict.is_empty() and _upload_timer != null and is_inside_tree():
		_upload_timer.start(UPLOAD_DELAY)


## Brings local and cloud in line (or records a conflict for the player).
func sync() -> void:
	if not logged_in() or busy or not conflict.is_empty():
		return
	busy = true
	_set_status("Syncing…")
	var r: Dictionary = await request("GET", "/v1/save/meta")
	busy = false
	if not bool(r.get("ok", false)):
		_handle_error(r)
		return
	match decide_sync(dirty, sync_rev, int(r.get("rev", 0))):
		"none":
			last_sync = int(Time.get_unix_time_from_system())
			_save_account()
			_set_status("Up to date.")
		"upload":
			await _upload(false)
		"force_upload":
			await _upload(true)
		"download":
			await _download()
		"conflict":
			await _fetch_conflict()


func _handle_error(r: Dictionary) -> void:
	if int(r.get("status", 0)) == 401:
		token = ""
		_save_account()
		_set_status("", "Your session expired. Please log in again.")
	else:
		_set_status("", str(r.get("error", "Sync failed.")))


func _upload(force: bool) -> void:
	busy = true
	_set_status("Uploading…")
	var r: Dictionary = await request("PUT", "/v1/save", {"base_rev": sync_rev, "force": force,
		"device": device_name(), "data": Game.profile.to_dict()})
	busy = false
	if bool(r.get("ok", false)):
		sync_rev = int(r.get("rev", sync_rev + 1))
		dirty = false
		last_sync = int(Time.get_unix_time_from_system())
		_save_account()
		_set_status("Saved to the cloud.")
	elif int(r.get("status", 0)) == 409:
		await _fetch_conflict()
	else:
		_handle_error(r)


func _download() -> void:
	busy = true
	_set_status("Downloading…")
	var r: Dictionary = await request("GET", "/v1/save")
	busy = false
	if not bool(r.get("ok", false)):
		_handle_error(r)
		return
	var data: Variant = r.get("data", null)
	if data is Dictionary:
		_apply_profile(data as Dictionary)
	sync_rev = int(r.get("rev", 0))
	dirty = false
	last_sync = int(Time.get_unix_time_from_system())
	_save_account()
	_set_status("Loaded your cloud save.")


func _fetch_conflict() -> void:
	busy = true
	var r: Dictionary = await request("GET", "/v1/save")
	busy = false
	if not bool(r.get("ok", false)):
		_handle_error(r)
		return
	if not (r.get("data", null) is Dictionary):
		await _upload(true)
		return
	conflict = {"rev": int(r.get("rev", 0)), "updated": int(r.get("updated", 0)),
		"device": str(r.get("device", "")), "data": r["data"]}
	_set_status("Choose which progress to keep.")


## Resolves a conflict: keep the cloud copy (replacing this device's) or keep
## this device's copy (replacing the cloud).
func resolve_conflict(keep_cloud: bool) -> void:
	if conflict.is_empty():
		return
	var c := conflict
	conflict = {}
	if keep_cloud:
		_apply_profile(c["data"])
		sync_rev = int(c["rev"])
		dirty = false
		last_sync = int(Time.get_unix_time_from_system())
		_save_account()
		_set_status("Loaded your cloud save.")
	else:
		sync_rev = int(c["rev"])
		dirty = true
		await _upload(true)


func _apply_profile(d: Dictionary) -> void:
	_applying = true
	Game.profile = MetaProfile.from_dict(d)
	Game.save_profile()
	_applying = false


func _notification(what: int) -> void:
	if not logged_in():
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			if Time.get_ticks_msec() - _last_resume_sync > RESUME_SYNC_GAP_MS:
				_last_resume_sync = Time.get_ticks_msec()
				sync()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if dirty and conflict.is_empty():
				sync()
