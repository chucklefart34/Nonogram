extends BaseScreen
## Account: create a username + password, log in on any device, and keep
## progress (unlocks, Lumens, levels, achievements, stats) synced.

var _mode := "login"   # login | create
var _status: Label
var _user: LineEdit
var _pass: LineEdit
var _pass2: LineEdit
var _submit: Button
var _state := ""


func build() -> void:
	_state = _state_key()
	var v := page(900.0, 14)
	v.add_child(header("Account", on_back))
	var content := UIKit.vbox(14)
	if not Online.configured():
		content.add_child(_note_panel("Online accounts aren't switched on in this build yet.",
			"Your progress is saved on this device. Once the account server is connected, you'll be able to sign in here and carry your progress between your PC and phone."))
	elif not Online.conflict.is_empty():
		_build_conflict(content)
	elif Online.logged_in():
		_build_signed_in(content)
	else:
		_build_sign_in(content)
	_status = UIKit.label("", UIKit.FS_SMALL + 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, true)
	content.add_child(_status)
	v.add_child(UIKit.scroll(content))
	_refresh_status()
	if not Online.status_changed.is_connected(_on_status):
		Online.status_changed.connect(_on_status)


func _state_key() -> String:
	return "%s|%s|%s" % [Online.logged_in(), not Online.conflict.is_empty(), Online.configured()]


func _on_status() -> void:
	if _state_key() != _state:
		rebuild(false)
	else:
		_refresh_status()


func _refresh_status() -> void:
	if _status == null:
		return
	if not Online.error.is_empty():
		_status.text = Online.error
		_status.add_theme_color_override("font_color", UIKit.RED.darkened(0.15))
	else:
		_status.text = Online.status
		_status.add_theme_color_override("font_color", UIKit.TEXT_DIM)
	if _submit != null:
		_submit.disabled = Online.busy


func _note_panel(title: String, body: String) -> Control:
	var p := UIKit.panel(UIKit.PANEL, 22, 20)
	var v := UIKit.vbox(10)
	p.add_child(v)
	var h := UIKit.hbox(12)
	h.add_child(RelicIcon.for_icon("key", UIKit.GOLD, 52))
	var t := UIKit.label(title, UIKit.FS_LARGE, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIKit.expand(t)
	h.add_child(t)
	v.add_child(h)
	v.add_child(UIKit.label(body, UIKit.FS_BODY - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	return p


# --- Signed out ------------------------------------------------------------------

func _build_sign_in(content: VBoxContainer) -> void:
	var tabs := UIKit.hbox(10)
	for m in [["login", "Log in"], ["create", "Create account"]]:
		var b := UIKit.button(str(m[1]), _set_mode.bind(str(m[0])), "PrimaryButton" if _mode == m[0] else "Button", 76)
		UIKit.expand(b)
		tabs.add_child(b)
	content.add_child(tabs)
	var p := UIKit.panel(UIKit.PANEL, 22, 20)
	var v := UIKit.vbox(12)
	p.add_child(v)
	v.add_child(UIKit.label("Log in to load your progress on this device." if _mode == "login"
		else "Pick a username and password. Your progress on this device becomes your account's progress.",
		UIKit.FS_BODY - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	_user = UIKit.input("Username")
	_user.max_length = 20
	v.add_child(_user)
	_pass = UIKit.input("Password", true)
	_pass.max_length = 128
	v.add_child(_pass)
	_pass2 = null
	if _mode == "create":
		_pass2 = UIKit.input("Repeat password", true)
		_pass2.max_length = 128
		v.add_child(_pass2)
		v.add_child(UIKit.label("Usernames: 3-20 letters, numbers or _.  Passwords: at least 6 characters. Your password is never stored, only a secure hash of it.",
			UIKit.FS_SMALL - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	_submit = UIKit.button("Log in" if _mode == "login" else "Create account", _on_submit, "GoldButton", 88)
	v.add_child(_submit)
	_user.text_submitted.connect(func(_t: String) -> void: _pass.grab_focus())
	_pass.text_submitted.connect(func(_t: String) -> void:
		if _pass2 != null:
			_pass2.grab_focus()
		else:
			_on_submit())
	if _pass2 != null:
		_pass2.text_submitted.connect(func(_t: String) -> void: _on_submit())
	content.add_child(p)
	content.add_child(UIKit.label("Runs in progress stay on the device they were started on; everything else syncs.",
		UIKit.FS_SMALL - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, true))


func _set_mode(m: String) -> void:
	_mode = m
	Online.error = ""
	Online.status = ""
	rebuild(false)


func _local_error() -> String:
	var u := _user.text.strip_edges().to_lower()
	if u.length() < 3 or u.length() > 20:
		return "Usernames are 3-20 characters."
	for ch in u:
		if not ("abcdefghijklmnopqrstuvwxyz0123456789_".contains(ch)):
			return "Usernames can only use letters, numbers and _."
	if _pass.text.length() < 6:
		return "Passwords need at least 6 characters."
	if _pass2 != null and _pass2.text != _pass.text:
		return "The passwords don't match."
	return ""


func _on_submit() -> void:
	if Online.busy:
		return
	var err := _local_error()
	if not err.is_empty():
		Online.error = err
		_refresh_status()
		return
	_submit.disabled = true
	var r: Dictionary
	if _mode == "create":
		r = await Online.register(_user.text, _pass.text)
	else:
		r = await Online.login(_user.text, _pass.text)
	if not is_inside_tree():
		return
	if bool(r.get("ok", false)):
		toast("Welcome, %s!" % Online.username, "gold")
	rebuild(false)


# --- Signed in -------------------------------------------------------------------

func _build_signed_in(content: VBoxContainer) -> void:
	var p := UIKit.panel(UIKit.PANEL, 22, 20)
	var v := UIKit.vbox(10)
	p.add_child(v)
	var h := UIKit.hbox(12)
	h.add_child(RelicIcon.for_icon("feather", UIKit.PURPLE, 56))
	var hv := UIKit.vbox(2)
	hv.add_child(UIKit.label(Online.username, UIKit.FS_LARGE, UIKit.TEXT))
	hv.add_child(UIKit.label(_sync_text(), UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	UIKit.expand(hv)
	h.add_child(hv)
	v.add_child(h)
	v.add_child(UIKit.label("This device: " + Online.summarize(Game.profile.to_dict()), UIKit.FS_SMALL - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	var row := UIKit.hbox(10)
	_submit = UIKit.button("Sync now", _on_sync_now, "GoldButton", 80)
	UIKit.expand(_submit)
	row.add_child(_submit)
	var out := UIKit.button("Log out", func() -> void:
		Dialogs.confirm("Log out?", "Your progress stays on this device. Log in again any time to keep syncing.", "Log out", _do_logout), "Button", 80)
	UIKit.expand(out)
	row.add_child(out)
	v.add_child(row)
	content.add_child(p)

	# Change password.
	var cp := UIKit.panel(UIKit.PANEL, 22, 18)
	var cv := UIKit.vbox(10)
	cp.add_child(cv)
	cv.add_child(UIKit.label("Change password", UIKit.FS_BODY, UIKit.GOLD))
	var old_pw := UIKit.input("Current password", true)
	var new_pw := UIKit.input("New password", true)
	cv.add_child(old_pw)
	cv.add_child(new_pw)
	cv.add_child(UIKit.button("Change password", _do_change_password.bind(old_pw, new_pw), "Button", 76))
	content.add_child(cp)

	# Delete account.
	var dp := UIKit.panel(UIKit.PANEL, 22, 18)
	var dv := UIKit.vbox(10)
	dp.add_child(dv)
	dv.add_child(UIKit.label("Delete account", UIKit.FS_BODY, UIKit.RED.darkened(0.15)))
	dv.add_child(UIKit.label("Removes your account and cloud save from the server. Progress on this device is kept.", UIKit.FS_SMALL - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	var del_pw := UIKit.input("Password", true)
	dv.add_child(del_pw)
	dv.add_child(UIKit.button("Delete account", func() -> void:
		Dialogs.confirm("Delete your account?", "This can't be undone. Your cloud save is erased; this device keeps its progress.", "Delete", _do_delete.bind(del_pw)), "GhostButton", 76))
	content.add_child(dp)


func _on_sync_now() -> void:
	await Online.sync()
	if is_inside_tree():
		rebuild()


func _do_logout() -> void:
	await Online.logout()
	if is_inside_tree():
		rebuild(false)


func _do_change_password(old_pw: LineEdit, new_pw: LineEdit) -> void:
	if new_pw.text.length() < 6:
		Online.error = "Passwords need at least 6 characters."
		_refresh_status()
		return
	var r: Dictionary = await Online.change_password(old_pw.text, new_pw.text)
	if bool(r.get("ok", false)) and is_inside_tree():
		old_pw.text = ""
		new_pw.text = ""
		toast("Password changed.", "gold")


func _do_delete(pw: LineEdit) -> void:
	await Online.delete_account(pw.text)
	if is_inside_tree():
		rebuild(false)


func _sync_text() -> String:
	if Online.busy:
		return "Syncing…"
	var t := "Changes waiting to upload" if Online.dirty else "Synced"
	if Online.last_sync > 0:
		var d := int(Time.get_unix_time_from_system()) - Online.last_sync
		var ago := "just now" if d < 60 else ("%d min ago" % int(d / 60.0) if d < 3600 else ("%d h ago" % int(d / 3600.0) if d < 86400 else "%d d ago" % int(d / 86400.0)))
		t += "  ·  last sync " + ago
	return t


# --- Conflict --------------------------------------------------------------------

func _build_conflict(content: VBoxContainer) -> void:
	var c := Online.conflict
	content.add_child(_note_panel("Two different saves found",
		"This device and your account (last saved from %s) both have progress. Choose which one to keep; the other is replaced." % (str(c.get("device", "")) if not str(c.get("device", "")).is_empty() else "another device")))
	content.add_child(_choice_card("Use account save", Online.summarize(c["data"]), "GoldButton", _keep_cloud))
	content.add_child(_choice_card("Keep this device's progress", Online.summarize(Game.profile.to_dict()), "Button", func() -> void:
		Dialogs.confirm("Replace your account save?", "The account's save will be overwritten with this device's progress.", "Replace", _keep_local)))


func _keep_cloud() -> void:
	await Online.resolve_conflict(true)
	if is_inside_tree():
		rebuild(false)


func _keep_local() -> void:
	await Online.resolve_conflict(false)
	if is_inside_tree():
		rebuild(false)


func _choice_card(title: String, summary: String, variant: String, cb: Callable) -> Control:
	var p := UIKit.panel(UIKit.PANEL, 22, 18)
	var v := UIKit.vbox(10)
	p.add_child(v)
	v.add_child(UIKit.label(summary, UIKit.FS_BODY - 2, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	v.add_child(UIKit.button(title, cb, variant, 84))
	return p


func on_back() -> void:
	Game.goto("menu")
