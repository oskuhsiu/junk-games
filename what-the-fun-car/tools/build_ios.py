import argparse
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile


parser = argparse.ArgumentParser()
parser.add_argument("--simulator", action="store_true", help="build an unsigned iPad Simulator app for the current host")
parser.add_argument("--release", action="store_true", help="use the Godot release template and Xcode Release configuration")
parser.add_argument("--sign", action="store_true")
parser.add_argument("--team-id")
options = parser.parse_args()
if options.sign and not options.team_id:
    parser.error("--sign requires --team-id")
if options.simulator and options.sign:
    parser.error("--simulator cannot be combined with --sign")
project = Path(__file__).resolve().parents[1]
preset = project / "export_presets.cfg"
if not preset.exists():
    shutil.copyfile(project / "export_presets.example.cfg", preset)
text = preset.read_text()
lines = text.splitlines()
team = next(i for i, line in enumerate(lines) if line.startswith("application/app_store_team_id="))
if options.team_id:
    lines[team] = f'application/app_store_team_id="{options.team_id}"'
plugin_setting = "plugins/WtfcBleHost="
if not any(line.startswith(plugin_setting) for line in lines):
    lines.insert(team + 1, plugin_setting + "true")
if lines != text.splitlines():
    preset.write_text("\n".join(lines) + "\n")
configuration = "Release" if options.release else "Debug"
build_name = "ios-simulator" if options.simulator else "ios"
if options.release:
    build_name += "-release"
build = project / "build" / build_name
build.mkdir(parents=True, exist_ok=True)
(project / "build/.gdignore").touch()
sdk = "iphonesimulator" if options.simulator else "iphoneos"
plugin = project / "ios-plugins/wtfc-ble-host"
plugins = project / "ios/plugins"
plugins.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(prefix="wtfc-ble-", dir=plugins) as output:
    subprocess.run(["sh", plugin / "build.sh", sdk, configuration, output], check=True)
    shutil.copy(plugin / "WtfcBleHost.gdip", output)
    subprocess.run([
        "godot", "--headless", "--path", str(project),
        "--log-file", str(build.parent / f"{build_name}-export.log"),
        "--export-release" if options.release else "--export-debug", "iOS", str(build / "WhatTheFunCar.ipa"),
    ], check=True)
info = build / "WhatTheFunCar/WhatTheFunCar-Info.plist"
if "NSBluetoothAlwaysUsageDescription" not in info.read_text():
    raise SystemExit("Enable plugins/WtfcBleHost in the iOS export preset.")
command = [
    "xcodebuild", "-project", str(build / "WhatTheFunCar.xcodeproj"),
    "-scheme", "WhatTheFunCar", "-configuration", configuration,
    "-destination", "generic/platform=iOS Simulator" if options.simulator else "generic/platform=iOS",
    "-derivedDataPath", str(build / "DerivedData"),
]
if options.simulator:
    command.extend(["-sdk", "iphonesimulator", f"ARCHS={platform.machine()}", "ONLY_ACTIVE_ARCH=YES"])
if options.sign:
    command.extend([
        "-allowProvisioningUpdates", f"DEVELOPMENT_TEAM={options.team_id}",
        "CODE_SIGN_STYLE=Automatic", "CODE_SIGN_IDENTITY=Apple Development",
        "PROVISIONING_PROFILE_SPECIFIER=",
    ])
else:
    command.append("CODE_SIGNING_ALLOWED=NO")
command.append("build")
build_log = build / "xcodebuild.log"
print(f"Building {'Simulator' if options.simulator else 'physical iPad'} app; Xcode log: {build_log}", flush=True)
with build_log.open("w") as log:
    subprocess.run(command, check=True, stdout=log, stderr=subprocess.STDOUT)
product = f"{configuration}-{sdk}"
print(build / f"DerivedData/Build/Products/{product}/WhatTheFunCar.app")
