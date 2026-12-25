extends RefCounted
## The "remote" seat: a friend whose plantings arrive from the server.
## A seat is {"type": "remote", "code": "ABC234", "game": 0}; the match itself (this phone's
## key, the moves so far) is kept by OnlineClient.


static func create(_seat: Dictionary) -> Gardener:
	return RemoteGardener.new()
