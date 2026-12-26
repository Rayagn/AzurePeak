class_name UpdateChecker
extends Node

# 轻量级无侵扰 GitHub Releases 版本检查器（仅在用户主动点击「检查更新」且已配置 GITHUB_REPO 时发起一次只读 HTTPS 查询）
signal check_finished(status: String, latest_version: String, release_url: String, release_notes: String)

var _http: HTTPRequest = null
var _busy: bool = false

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)

static func get_current_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "1.0.0")).strip_edges()

static func parse_semver(ver: String) -> Array[int]:
	var clean := ver.strip_edges()
	if clean.begins_with("v") or clean.begins_with("V"):
		clean = clean.substr(1)
	var dash_idx := clean.find("-")
	if dash_idx >= 0:
		clean = clean.substr(0, dash_idx)
	var parts := clean.split(".")
	var nums: Array[int] = [0, 0, 0]
	for i in range(mini(3, parts.size())):
		nums[i] = int(parts[i])
	return nums

static func is_newer(latest_ver: String, current_ver: String) -> bool:
	var a := parse_semver(latest_ver)
	var b := parse_semver(current_ver)
	for i in range(3):
		if a[i] != b[i]:
			return a[i] > b[i]
	return false

func check_github_release(repo_slug: String) -> void:
	var slug := repo_slug.strip_edges()
	if slug == "":
		check_finished.emit("unconfigured", get_current_version(), "", "尚未绑定 GitHub 仓库地址（在 scripts/constants.gd 中填写 GITHUB_REPO 后生效）")
		return
	if _busy:
		return
	_busy = true
	var url := "https://api.github.com/repos/%s/releases/latest" % slug
	var headers := PackedStringArray([
		"User-Agent: AzurePeak-Updater/" + get_current_version(),
		"Accept: application/vnd.github+json"
	])
	var err := _http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_busy = false
		check_finished.emit("error", get_current_version(), "", "网络请求初始化失败")

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		check_finished.emit("error", get_current_version(), "", "无法连接 GitHub Releases (HTTP %d)" % response_code)
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		check_finished.emit("error", get_current_version(), "", "版本数据解析失败")
		return
	var tag := String(parsed.get("tag_name", "")).strip_edges()
	var html_url := String(parsed.get("html_url", "")).strip_edges()
	var notes := String(parsed.get("name", tag)).strip_edges()
	if tag == "":
		check_finished.emit("up_to_date", get_current_version(), html_url, "当前已是最新版本")
		return
	var cur := get_current_version()
	if is_newer(tag, cur):
		check_finished.emit("update_available", tag, html_url, notes)
	else:
		check_finished.emit("up_to_date", tag, html_url, "当前 v%s 已是最新版本" % cur)
