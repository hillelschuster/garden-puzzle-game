class_name Share
## The phone's share sheet. Replay block implements it; the daily card uses it too.
## Both return false when sharing is not possible.
##
## Android, without a plugin: an ACTION_SEND intent made through JavaClassWrapper. A file
## is handed over through the FileProvider that Godot's Android build already declares
## ("<app id>.fileprovider", which covers the app's own files, so user://).
## iPhone: the GardenNative class that the iOS build adds (ios/native/garden_native.m).


static func text(message: String) -> bool:
	return _send("", "text/plain", message)


static func file(path: String, mime_type: String, message: String = "") -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	return _send(path, mime_type, message)


## A web page without leaving the game: Apple's in-app Safari sheet on iPhone, the phone's
## browser elsewhere.
static func web_page(url: String) -> void:
	if ClassDB.class_exists(&"GardenNative") and ClassDB.class_call_static(&"GardenNative", &"open_url", url):
		return
	OS.shell_open(url)


static func _send(path: String, mime_type: String, message: String) -> bool:
	if OS.get_name() == "iOS":
		return _send_ios(path, message)
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return false
	var activity = Engine.get_singleton("AndroidRuntime").getActivity()
	var intent_class = JavaClassWrapper.wrap("android.content.Intent")
	if activity == null or intent_class == null:
		return false
	var intent = intent_class.Intent()
	intent.setAction(intent_class.ACTION_SEND)
	intent.setType(mime_type)
	if not message.is_empty():
		intent.putExtra(intent_class.EXTRA_TEXT, message)
	if not path.is_empty():
		var file_class = JavaClassWrapper.wrap("java.io.File")
		var provider = JavaClassWrapper.wrap("androidx.core.content.FileProvider")
		if file_class == null or provider == null:
			return false
		var java_file = file_class.File(ProjectSettings.globalize_path(path))
		var authority := str(activity.getPackageName()) + ".fileprovider"
		var uri = provider.getUriForFile(activity, authority, java_file)
		if _failed() or uri == null:
			return false
		intent.putExtra(intent_class.EXTRA_STREAM, uri)
		# The clip data lets the share sheet itself read the file, for its preview.
		var clip_class = JavaClassWrapper.wrap("android.content.ClipData")
		intent.setClipData(clip_class.newRawUri("", uri))
		intent.addFlags(intent_class.FLAG_GRANT_READ_URI_PERMISSION)
	var chooser = intent_class.createChooser(intent, "")
	chooser.addFlags(intent_class.FLAG_GRANT_READ_URI_PERMISSION)
	activity.startActivity(chooser)
	return not _failed()


## The class is looked up by name, so that every other platform can read this script.
static func _send_ios(path: String, message: String) -> bool:
	if not ClassDB.class_exists(&"GardenNative"):
		return false
	var file_path := "" if path.is_empty() else ProjectSettings.globalize_path(path)
	return ClassDB.class_call_static(&"GardenNative", &"share", message, file_path)


## True if the last Java call threw.
static func _failed() -> bool:
	var error = JavaClassWrapper.get_exception()
	if error == null:
		return false
	push_warning("share: " + str(error))
	return true
