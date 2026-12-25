"""Lays out Godot's Android build template in android/build and adds the "your turn" job.

Run from shared-garden/ before an export. With --cleartext (the emulator test only) the app may
also speak plain http, to reach a test server on the build machine.
"""
import pathlib
import shutil
import sys
import zipfile

VERSION = "4.7.2.stable"
template = pathlib.Path.home() / ".local/share/godot/export_templates" / VERSION / "android_source.zip"
build = pathlib.Path("android/build")

shutil.rmtree(build, ignore_errors=True)
build.mkdir(parents=True)
with zipfile.ZipFile(template) as archive:
    archive.extractall(build)
(build / "gradlew").chmod(0o755)
(build / ".gdignore").write_text("\n")
pathlib.Path("android/.build_version").write_text(VERSION + "\n")

shutil.copytree("notice/android/java", build / "src/main/java", dirs_exist_ok=True)
shutil.copytree("notice/android/res", build / "res", dirs_exist_ok=True)

manifest = build / "src/main/AndroidManifest.xml"
text = manifest.read_text()
service = ('    <service android:name="app.sharedgarden.turns.TurnCheck" android:exported="false"\n'
           '            android:permission="android.permission.BIND_JOB_SERVICE" />\n\n    </application>')
assert text.count("</application>") == 1
text = text.replace("</application>", service)
if "--cleartext" in sys.argv:
    text = text.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)
manifest.write_text(text)
