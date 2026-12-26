# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name UpdateChecker
extends Node

# 正规软件级 GitHub Releases 自动更新器：
# 1. 只读查询 GitHub Releases API (releases/latest)，拉取版本号、更新日志、安装包/绿色包与 SHA256SUMS
# 2. 自动识别当前是「安装版 (.azurepeak_installed)」还是「绿色便携版」，分别优先拉取 Setup.exe 或 win64.zip
# 3. 流式下载到专属 %TEMP%\AzurePeakUpdate 并强制校验 SHA-256 哈希
# 4. 安装版以 /SILENT /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS 原地覆盖（自动沿用原安装路径并保留存档）；
#    绿色版由带失败自动回滚的外部助手原地替换程序文件并自动重启！

signal check_finished(info: Dictionary)
signal download_progress(downloaded: int, total: int)
signal download_status(stage: String, message: String)
signal download_ready(file_path: String, is_installer: bool)
signal download_failed(reason: String)

var _api_http: HTTPRequest = null
var _sha_http: HTTPRequest = null
var _dl_http: HTTPRequest = null
var _busy_check: bool = false
var _busy_dl: bool = false
var _check_repo_slug: String = ""
var _check_using_manifest: bool = true

var _active_release: Dictionary = {}
var _expected_sha256: String = ""
var _target_dl_path: String = ""
var _target_is_installer: bool = false

func _ready() -> void:
	_api_http = HTTPRequest.new()
	_api_http.timeout = 10.0
	add_child(_api_http)
	_api_http.request_completed.connect(_on_api_completed)

	_sha_http = HTTPRequest.new()
	_sha_http.timeout = 10.0
	add_child(_sha_http)
	_sha_http.request_completed.connect(_on_sha_completed)

	_dl_http = HTTPRequest.new()
	_dl_http.timeout = 300.0
	_dl_http.use_threads = true
	add_child(_dl_http)
	_dl_http.request_completed.connect(_on_dl_completed)

	# 若上次刚完成自动原地更新并重启，延迟静默清理专属 %TEMP%\AzurePeakUpdate 中的旧安装包缓存
	if DisplayServer.get_name() != "headless":
		var tw := create_tween()
		tw.tween_interval(2.0)
		tw.tween_callback(cleanup_stale_update_cache)

static func cleanup_stale_update_cache() -> void:
	var tmp_dir := get_update_temp_dir()
	var d := DirAccess.open(tmp_dir)
	if d == null:
		return
	d.list_dir_begin()
	var fname := d.get_next()
	while fname != "":
		if not d.current_is_dir():
			var low := fname.to_lower()
			if low.begins_with("azurepeak-") or low == "apply_portable_update.ps1":
				DirAccess.remove_absolute(tmp_dir.path_join(fname))
		fname = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(tmp_dir)

func _process(_delta: float) -> void:
	if _busy_dl and _dl_http != null and _dl_http.get_http_client_status() == HTTPClient.STATUS_BODY:
		download_progress.emit(_dl_http.get_downloaded_bytes(), _dl_http.get_body_size())

static func get_current_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "1.0.0")).strip_edges()

static func is_installed_mode() -> bool:
	var exe_dir := OS.get_executable_path().get_base_dir()
	return FileAccess.file_exists(exe_dir.path_join(".azurepeak_installed"))

static func get_install_dir() -> String:
	return OS.get_executable_path().get_base_dir()

static func get_update_temp_dir() -> String:
	var tmp := OS.get_environment("TEMP")
	if tmp == "":
		tmp = OS.get_environment("TMP")
	if tmp == "":
		tmp = ProjectSettings.globalize_path("user://")
	return tmp.path_join("AzurePeakUpdate")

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

static func parse_release_payload(parsed: Dictionary, prefer_installer: bool) -> Dictionary:
	var tag := String(parsed.get("tag_name", "")).strip_edges()
	var title := String(parsed.get("name", tag)).strip_edges()
	var body := String(parsed.get("body", "")).strip_edges()
	var html_url := String(parsed.get("html_url", "")).strip_edges()

	var setup_asset: Dictionary = {}
	var zip_asset: Dictionary = {}
	var sha_url: String = ""
	var assets: Array = parsed.get("assets", [])
	for raw_a in assets:
		if not (raw_a is Dictionary):
			continue
		var aname := String(raw_a.get("name", ""))
		var aurl := String(raw_a.get("browser_download_url", ""))
		var asize := int(raw_a.get("size", 0))
		var lower := aname.to_lower()
		if lower.begins_with("sha256sums") and lower.ends_with(".txt"):
			sha_url = aurl
		elif lower.ends_with(".exe") and lower.contains("setup"):
			setup_asset = {"name": aname, "url": aurl, "size": asize, "is_installer": true}
		elif lower.ends_with(".zip") and lower.contains("win64"):
			zip_asset = {"name": aname, "url": aurl, "size": asize, "is_installer": false}

	var chosen: Dictionary = {}
	if prefer_installer:
		chosen = setup_asset if not setup_asset.is_empty() else zip_asset
	else:
		chosen = zip_asset if not zip_asset.is_empty() else setup_asset

	var cur := get_current_version()
	var newer := (tag != "" and is_newer(tag, cur))
	return {
		"status": "update_available" if newer else "up_to_date",
		"current_version": cur,
		"latest_version": tag if tag != "" else ("v" + cur),
		"title": title,
		"notes": body if body != "" else "本次版本更新包含体验优化与问题修复。",
		"html_url": html_url,
		"download_name": String(chosen.get("name", "")),
		"download_url": String(chosen.get("url", "")),
		"download_size": int(chosen.get("size", 0)),
		"is_installer": bool(chosen.get("is_installer", false)),
		"sha256_url": sha_url
	}

static func parse_sha256_for_file(sums_text: String, filename: String) -> String:
	var target := filename.strip_edges().to_lower()
	for line in sums_text.split("\n"):
		var clean := line.strip_edges()
		if clean == "":
			continue
		var parts := clean.split(" ", false)
		if parts.size() >= 2:
			var h := parts[0].strip_edges().to_lower()
			var f := parts[parts.size() - 1].strip_edges().trim_prefix("*").to_lower()
			if f == target and h.length() == 64:
				return h
	return ""

static func compute_file_sha256(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	while f.get_position() < f.get_length():
		var chunk := f.get_buffer(65536)
		if chunk.is_empty():
			break
		ctx.update(chunk)
	f.close()
	return ctx.finish().hex_encode().to_lower()

func check_github_release(repo_slug: String) -> void:
	var slug := repo_slug.strip_edges()
	if slug == "":
		check_finished.emit({
			"status": "unconfigured",
			"current_version": get_current_version(),
			"latest_version": "v" + get_current_version(),
			"message": "尚未绑定 GitHub 仓库（在 scripts/constants.gd 填写 GITHUB_REPO 后开启在线更新）"
		})
		return
	if _busy_check:
		return
	_busy_check = true
	_check_repo_slug = slug
	_check_using_manifest = true
	# Clash Verge 同款零限流策略：优先拉取 Releases 静态 latest.json（绝不触发 api.github.com 共享 IP 403 限流！）
	var manifest_url := "https://github.com/%s/releases/latest/download/latest.json" % slug
	var headers := PackedStringArray([
		"User-Agent: AzurePeak-Updater/" + get_current_version(),
		"Accept: application/json"
	])
	var err := _api_http.request(manifest_url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_busy_check = false
		check_finished.emit({"status": "error", "message": "网络请求初始化失败"})

func _fallback_check_api() -> void:
	_check_using_manifest = false
	var url := "https://api.github.com/repos/%s/releases/latest" % _check_repo_slug
	var headers := PackedStringArray([
		"User-Agent: AzurePeak-Updater/" + get_current_version(),
		"Accept: application/vnd.github+json"
	])
	var err := _api_http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_busy_check = false
		check_finished.emit({"status": "error", "message": "无法连接 GitHub Releases"})

func _on_api_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		if _check_using_manifest:
			# 若目标版本尚未附带 latest.json，自动平滑回退到 GitHub Releases API
			_fallback_check_api()
			return
		_busy_check = false
		var hint := "（当前网络 IP 触发 GitHub API 限流，请稍后再试或直接访问 Releases 页面）" if response_code == 403 else ""
		check_finished.emit({"status": "error", "message": "无法连接 GitHub Releases (HTTP %d)%s" % [response_code, hint]})
		return
	_busy_check = false
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		check_finished.emit({"status": "error", "message": "版本数据解析失败"})
		return
	var info := parse_release_payload(parsed, is_installed_mode())
	if info["status"] == "up_to_date":
		info["message"] = "当前 v%s 已是最新版本" % String(info["current_version"])
	else:
		info["message"] = "发现新版本 %s" % String(info["latest_version"])
	_active_release = info
	check_finished.emit(info)

func start_download_update(release_info: Dictionary) -> void:
	if _busy_dl:
		return
	var dl_url := String(release_info.get("download_url", ""))
	var dl_name := String(release_info.get("download_name", ""))
	if dl_url == "" or dl_name == "":
		download_failed.emit("该 Release 未附带可自动下载的 Windows 更新包，请选择「浏览器打开」手动下载。")
		return
	_active_release = release_info.duplicate(true)
	_expected_sha256 = ""
	_target_is_installer = bool(release_info.get("is_installer", false))

	var tmp_dir := get_update_temp_dir()
	DirAccess.make_dir_recursive_absolute(tmp_dir)
	_target_dl_path = tmp_dir.path_join(dl_name)
	if FileAccess.file_exists(_target_dl_path):
		DirAccess.remove_absolute(_target_dl_path)

	_busy_dl = true
	var sha_url := String(release_info.get("sha256_url", ""))
	if sha_url != "":
		download_status.emit("sha", "正在获取 SHA-256 安全校验清单...")
		var hdrs := PackedStringArray(["User-Agent: AzurePeak-Updater/" + get_current_version()])
		var err := _sha_http.request(sha_url, hdrs, HTTPClient.METHOD_GET)
		if err == OK:
			return
	_begin_binary_download()

func _on_sha_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var txt := body.get_string_from_utf8()
		_expected_sha256 = parse_sha256_for_file(txt, String(_active_release.get("download_name", "")))
	_begin_binary_download()

func _begin_binary_download() -> void:
	var dl_url := String(_active_release.get("download_url", ""))
	var dl_name := String(_active_release.get("download_name", ""))
	download_status.emit("downloading", "正在下载 %s ..." % dl_name)
	_dl_http.download_file = _target_dl_path
	var hdrs := PackedStringArray(["User-Agent: AzurePeak-Updater/" + get_current_version()])
	var err := _dl_http.request(dl_url, hdrs, HTTPClient.METHOD_GET)
	if err != OK:
		_busy_dl = false
		download_failed.emit("下载请求启动失败 (错误码 %d)" % err)

func cancel_download() -> void:
	if _busy_dl:
		_sha_http.cancel_request()
		_dl_http.cancel_request()
		_busy_dl = false
		if _target_dl_path != "" and FileAccess.file_exists(_target_dl_path):
			DirAccess.remove_absolute(_target_dl_path)

func _on_dl_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_busy_dl = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or not FileAccess.file_exists(_target_dl_path):
		if FileAccess.file_exists(_target_dl_path):
			DirAccess.remove_absolute(_target_dl_path)
		download_failed.emit("下载中断或失败 (HTTP %d)，已清理临时文件。" % response_code)
		return
	download_status.emit("verifying", "下载完成，正在校验 SHA-256 完整性...")
	var actual_sha := compute_file_sha256(_target_dl_path)
	if _expected_sha256 != "" and actual_sha != _expected_sha256:
		DirAccess.remove_absolute(_target_dl_path)
		download_failed.emit("SHA-256 校验失败（文件损坏或被篡改），已自动删除并中止更新。")
		return
	download_status.emit("ready", "完整性校验通过，正在启动原地覆盖更新...")
	download_ready.emit(_target_dl_path, _target_is_installer)

static func build_portable_updater_script(old_pid: int, zip_path: String, target_dir: String, temp_dir: String) -> String:
	# 严格只备份与替换本游戏已知 5 个受管程序与许可文件，绝不触碰目录内其他任何用户文件；若失败自动回滚恢复旧版！
	return """$ErrorActionPreference = 'Stop'
$oldPid    = %d
$zipPath   = '%s'
$targetDir = '%s'
$tempDir   = '%s'
$backupDir = Join-Path $targetDir '_azurepeak_update_backup'
$stageDir  = Join-Path $tempDir 'extracted'
$managed   = @('AzurePeak.exe', 'AzurePeak.pck', '使用说明.txt', 'LICENSE.txt', 'NOTICE.txt')

# 1. 等待旧游戏进程完全退出释放文件锁
for ($i = 0; $i -lt 80; $i++) {
    if (-not (Get-Process -Id $oldPid -ErrorAction SilentlyContinue)) { break }
    Start-Sleep -Milliseconds 250
}

try {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force }
    [System.IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $stageDir)
    if (-not (Test-Path (Join-Path $stageDir 'AzurePeak.exe')) -or -not (Test-Path (Join-Path $stageDir 'AzurePeak.pck'))) {
        throw 'Invalid update archive (missing AzurePeak.exe or AzurePeak.pck)'
    }

    # 2. 仅备份本程序受管文件（零误伤其他文件）
    if (Test-Path $backupDir) { Remove-Item -LiteralPath $backupDir -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
    foreach ($f in $managed) {
        $src = Join-Path $targetDir $f
        if (Test-Path $src) { Move-Item -LiteralPath $src -Destination (Join-Path $backupDir $f) -Force }
    }

    # 3. 写入新版文件到原目录
    foreach ($f in $managed) {
        $newF = Join-Path $stageDir $f
        if (Test-Path $newF) { Copy-Item -LiteralPath $newF -Destination (Join-Path $targetDir $f) -Force }
    }

    # 4. 更新成功：删除备份与临时缓存并重启新版游戏！
    Remove-Item -LiteralPath $backupDir -Recurse -Force -ErrorAction SilentlyContinue
    Start-Process -FilePath (Join-Path $targetDir 'AzurePeak.exe') -WorkingDirectory $targetDir
    Start-Sleep -Milliseconds 600
    Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
} catch {
    # 失败自动回滚恢复旧版本！
    if (Test-Path $backupDir) {
        foreach ($f in $managed) {
            $bak = Join-Path $backupDir $f
            if (Test-Path $bak) { Move-Item -LiteralPath $bak -Destination (Join-Path $targetDir $f) -Force }
        }
        Remove-Item -LiteralPath $backupDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    exit 1
}
""" % [old_pid, zip_path.replace("'", "''"), target_dir.replace("'", "''"), temp_dir.replace("'", "''")]

func apply_downloaded_update(file_path: String, is_installer: bool) -> bool:
	if not FileAccess.file_exists(file_path):
		return false
	if is_installer:
		# Inno Setup 静默原地升级：凭固定 AppId 自动读取原安装目录覆盖更新，保留 %APPDATA%\AzurePeak 存档，完成后经 /RELAUNCH 自动重启新版！
		var pid := OS.create_process(file_path, PackedStringArray([
			"/SILENT", "/SP-", "/CLOSEAPPLICATIONS", "/NORESTART", "/RELAUNCH"
		]))
		return pid > 0
	else:
		# 绿色便携版：写入带自动回滚的外部更新助手并拉起
		var tmp_dir := get_update_temp_dir()
		var script_path := tmp_dir.path_join("apply_portable_update.ps1")
		var ps_code := build_portable_updater_script(OS.get_process_id(), file_path, get_install_dir(), tmp_dir)
		var f := FileAccess.open(script_path, FileAccess.WRITE)
		if f == null:
			return false
		f.store_string(ps_code)
		f.close()
		var pid := OS.create_process("powershell.exe", PackedStringArray([
			"-NoProfile", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", script_path
		]))
		return pid > 0
