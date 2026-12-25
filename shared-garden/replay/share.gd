class_name Share
## The phone's share sheet. Replay block implements it; the daily card uses it too.
## Both return false when sharing is not possible.


static func text(_message: String) -> bool:
	return false


static func file(_path: String, _mime_type: String, _message: String = "") -> bool:
	return false
