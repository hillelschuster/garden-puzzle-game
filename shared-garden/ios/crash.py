"""Prints, on one line each, why the simulator's crash reports say the app died."""
import glob, json, os, sys

reports = sorted(glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/SharedGarden*.ips")), key=os.path.getmtime)
if not reports:
    print("no crash report")
    sys.exit()
with open(reports[-1]) as file:
    body = json.loads(file.read().split("\n", 1)[1])
print("exception", body.get("exception"), "termination", body.get("termination"))
if body.get("asi"):
    print("says", body["asi"])
images = body.get("usedImages", [])
thread = body.get("threads", [{}])[body.get("faultingThread", 0)]
for frame in (body.get("lastExceptionBacktrace") or thread.get("frames", []))[:18]:
    index = frame.get("imageIndex", -1)
    image = images[index].get("name", "?") if 0 <= index < len(images) else "?"
    print(image, frame.get("symbol", hex(frame.get("imageOffset", 0))))
