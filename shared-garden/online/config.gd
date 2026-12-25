class_name OnlineConfig
## Where the friend-match server lives. Empty = friend matches are off in this build.
## After the server is deployed (server/README.md), put its https:// address here.
## Test copies can point elsewhere with the environment variable SHARED_GARDEN_SERVER.

const SERVER_URL := ""


static func server_url() -> String:
	var url := OS.get_environment("SHARED_GARDEN_SERVER")
	if url.is_empty():
		url = SERVER_URL
	return url.trim_suffix("/")
