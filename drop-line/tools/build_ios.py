import argparse
from configparser import ConfigParser
from contextlib import contextmanager
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory


@contextmanager
def export_project(project: Path, build: Path, portrait: bool):
    if not portrait:
        yield project
        return

    with TemporaryDirectory(prefix="portrait-project-", dir=build) as temporary:
        staged_project = Path(temporary) / "game"
        shutil.copytree(project, staged_project, ignore=shutil.ignore_patterns(".godot", ".DS_Store"))
        settings_path = staged_project / "project.godot"
        settings = settings_path.read_text()
        values = {
            "config/name": '"Drop Line V"',
            "window/size/viewport_width": "960",
            "window/size/viewport_height": "1280",
            "window/handheld/orientation": "1",
        }
        for key, value in values.items():
            settings, count = re.subn(rf"(?m)^{re.escape(key)}=.*$", f"{key}={value}", settings)
            if count != 1:
                raise ValueError(f"Expected one project setting for {key}, found {count}")
        settings_path.write_text(settings)
        presets_path = staged_project / "export_presets.cfg"
        presets = ConfigParser()
        presets.read(presets_path)
        presets["preset.0.options"]["application/bundle_identifier"] = '"com.changyow.dropline.portrait"'
        with presets_path.open("w") as output:
            presets.write(output, space_around_delimiters=False)
        subprocess.run([
            "godot", "--headless", "--editor", "--path", str(staged_project),
            "--log-file", str(build / "godot-import.log"), "--import", "--quit",
        ], check=True)
        yield staged_project


def main() -> None:
    parser = argparse.ArgumentParser(description="Build Drop Line for a physical iPad with Apple Development signing.")
    parser.add_argument("--debug", action="store_true", help="use the Godot debug template and Xcode Debug configuration")
    parser.add_argument("--portrait", action="store_true", help="build the separate portrait-only Drop Line V iPad app")
    options = parser.parse_args()

    project = Path(__file__).resolve().parents[1] / "game"
    preset = ConfigParser()
    preset.read(project / "export_presets.cfg")
    team = preset["preset.0.options"]["application/app_store_team_id"].strip('"')
    configuration = "Debug" if options.debug else "Release"
    variant = "portrait-" if options.portrait else ""
    product = "DropLineV" if options.portrait else "DropLine"
    build = project.parent / "build" / f"ios-{variant}{configuration.lower()}"
    build.mkdir(parents=True, exist_ok=True)

    with export_project(project, build, options.portrait) as staged_project:
        subprocess.run([
            "godot", "--headless", "--path", str(staged_project), "--log-file", str(build / "godot-export.log"),
            "--export-debug" if options.debug else "--export-release", "iOS", str(build / f"{product}.ipa"),
        ], check=True)

    derived_data = build / "DerivedData"
    log_path = build / "xcodebuild.log"
    display_name = "Drop Line V" if options.portrait else "Drop Line"
    print(f"Building {display_name} for iPad. Xcode log at {log_path}", flush=True)
    with log_path.open("w") as log:
        subprocess.run([
            "xcodebuild", "-project", str(build / f"{product}.xcodeproj"), "-scheme", product,
            "-configuration", configuration, "-destination", "generic/platform=iOS",
            "-sdk", "iphoneos", "-derivedDataPath", str(derived_data), "ARCHS=arm64",
            "-allowProvisioningUpdates", f"DEVELOPMENT_TEAM={team}", "CODE_SIGN_STYLE=Automatic",
            "CODE_SIGN_IDENTITY=Apple Development", "PROVISIONING_PROFILE_SPECIFIER=", "build",
        ], check=True, stdout=log, stderr=subprocess.STDOUT)

    app = derived_data / "Build" / "Products" / f"{configuration}-iphoneos" / f"{product}.app"
    if not app.is_dir():
        raise FileNotFoundError(app)
    print(app)


if __name__ == "__main__":
    main()
