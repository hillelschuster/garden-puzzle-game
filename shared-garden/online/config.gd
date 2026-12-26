class_name OnlineConfig
## Where the friend-match server lives. Empty = friend matches are off in this build.
## The live server (server/DEPLOY.md) runs on the owner's Cloudflare account.
## Test copies can point elsewhere with the environment variable SHARED_GARDEN_SERVER;
## "off" there switches friend matches off, as the tests and screen pictures do.

const SERVER_URL := "https://shared-garden.playroundel.workers.dev"


static func server_url() -> String:
	var url := OS.get_environment("SHARED_GARDEN_SERVER")
	if url == "off":
		return ""
	if url.is_empty():
		url = SERVER_URL
	return url.trim_suffix("/")
