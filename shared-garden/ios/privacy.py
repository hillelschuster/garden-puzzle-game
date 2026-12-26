"""The export preset's privacy lines: what the app collects, for Apple's privacy manifest.

Keep in step with ios/store/privacy-answers.md. Each entry: Godot's name for the data type,
and whether it is tied to the player. Nothing is used for tracking; the only purpose is
making the app work (Apple's "App Functionality").
"""
COLLECTED = [
    ("gameplay_content", True),  # moves of an internet match
    ("user_id", True),  # a match key, and with sign-in an account and the chosen gardener name
]
APP_FUNCTIONALITY = 1 << 1  # the second of Godot's purpose flags

for name, linked in COLLECTED:
    head = "privacy/collected_data/%s/" % name
    print(head + "collected=true")
    print(head + "linked_to_user=" + str(linked).lower())
    print(head + "used_for_tracking=false")
    print(head + "collection_purposes=%d" % APP_FUNCTIONALITY)
