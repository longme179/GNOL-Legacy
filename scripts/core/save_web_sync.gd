class_name SaveWebSync
extends RefCounted
## SaveWebSync — atomic user:// text writes & HTML5 IDBFS flush helper (P4-T5).

const SYNC_JS: String = "(function(){try{var fs=(typeof FS!=='undefined')?FS:((typeof Module!=='undefined'&&Module&&Module.FS)?Module.FS:null);if(fs&&typeof fs.syncfs==='function'){fs.syncfs(false,function(e){if(e&&typeof console!=='undefined'&&console.warn)console.warn('[GNOL] IDBFS syncfs:',e);});return true;}}catch(err){if(typeof console!=='undefined'&&console.warn)console.warn('[GNOL] IDBFS syncfs err:',err);}return false;})();"


static func build_sync_js() -> String:
	return SYNC_JS


static func sync_to_idbfs() -> bool:
	if not OS.has_feature("web"):
		return false
	if not Engine.has_singleton("JavaScriptBridge"):
		return false
	var res: Variant = JavaScriptBridge.eval(SYNC_JS, true)
	return bool(res) if res is bool else true


static func write_atomic_text(tmp_path: String, final_path: String, text: String) -> bool:
	if not _write_text(tmp_path, text):
		return false
	var err: Error = DirAccess.rename_absolute(tmp_path, final_path)
	if err != OK:
		if not _write_text(final_path, text):
			return false
		DirAccess.remove_absolute(tmp_path)
	sync_to_idbfs()
	return true


static func _write_text(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("SaveWebSync: cannot open %s (error %d)." % [path, FileAccess.get_open_error()])
		return false
	file.store_string(text)
	file.flush()
	file.close()
	return true
