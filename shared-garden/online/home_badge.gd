class_name OnlineBadge
extends Label
## Under "Play a friend" on the home screen: how many matches and invites wait for this
## gardener. Creating it also gets plantings made without a connection sent.


func _ready() -> void:
	theme_type_variation = &"Caption"
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_update()
	if OnlineConfig.server_url().is_empty():
		return
	var client := OnlineClient.shared()
	client.match_changed.connect(_on_match_changed)
	client.refresh_active.call_deferred()
	if OnlineAccount.signed_in():
		client.run(OnlineAccount.refresh, _on_profile)


func _on_match_changed(_code: String) -> void:
	_update()


func _on_profile(_answer: Dictionary) -> void:
	_update()


func _update() -> void:
	var count := 0
	if not OnlineConfig.server_url().is_empty():
		count = OnlineClient.waiting_for_you() + OnlineAccount.invites().size()
	visible = count > 0
	text = Strings.t("online.badge_one" if count == 1 else "online.badge_many", {"count": count})
