import argparse
from configparser import ConfigParser
from pathlib import Path
import subprocess


def main() -> None:
    parser = argparse.ArgumentParser(description="Build Drop Line for a physical iPad with Apple Development signing.")
    parser.add_argument("--debug", action="store_true", help="use the Godot debug template and Xcode Debug configuration")
    options = parser.parse_args()

    project = Path(__file__).resolve().parents[1] / "game"
    preset = ConfigParser()
    preset.read(project / "export_presets.cfg")
    team = preset["preset.0.options"]["application/app_store_team_id"].strip('"')
    configuration = "Debug" if options.debug else "Release"
    build = project.parent / "build" / f"ios-{configuration.lower()}"
    build.mkdir(parents=True, exist_ok=True)

    subprocess.run([
        "godot", "--headless", "--path", str(project), "--log-file", str(build / "godot-export.log"),
        "--export-debug" if options.debug else "--export-release", "iOS", str(build / "DropLine.ipa"),
    ], check=True)

    derived_data = build / "DerivedData"
    log_path = build / "xcodebuild.log"
    print(f"Building Drop Line for iPad. Xcode log at {log_path}", flush=True)
    with log_path.open("w") as log:
        subprocess.run([
            "xcodebuild", "-project", str(build / "DropLine.xcodeproj"), "-scheme", "DropLine",
            "-configuration", configuration, "-destination", "generic/platform=iOS",
            "-sdk", "iphoneos", "-derivedDataPath", str(derived_data), "ARCHS=arm64",
            "-allowProvisioningUpdates", f"DEVELOPMENT_TEAM={team}", "CODE_SIGN_STYLE=Automatic",
            "CODE_SIGN_IDENTITY=Apple Development", "PROVISIONING_PROFILE_SPECIFIER=", "build",
        ], check=True, stdout=log, stderr=subprocess.STDOUT)

    app = derived_data / "Build" / "Products" / f"{configuration}-iphoneos" / "DropLine.app"
    if not app.is_dir():
        raise FileNotFoundError(app)
    print(app)


if __name__ == "__main__":
    main()
