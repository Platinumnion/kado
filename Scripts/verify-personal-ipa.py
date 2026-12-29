#!/usr/bin/env python3
"""Fail-closed staging and device IPA verification for isolated Kadō QA.

Does not sign, install, upload, publish, mutate source or access credentials.
The package check requires macOS Xcode command-line tooling.
"""
import argparse
import hashlib
import json
import plistlib
import re
import stat
import subprocess
import zipfile
from pathlib import Path, PurePosixPath

VARIANTS = {
    "local": ("io.github.platinumnion.kado.personalteam", "Kadō QA", None),
    "widgets": ("io.github.platinumnion.kado.personalwidgets", "Kadō QA Widgets",
                "group.io.github.platinumnion.kado.personalwidgets"),
}
GROUP_KEY = "com.apple.security.application-groups"
FLAVORS = {"local": "personalLocal", "widgets": "personalWidgets"}
FORBIDDEN_PATH_SUFFIX = (".mobileprovision", ".p12", ".p8", ".pem", ".key", ".cer")
SCRIPT = "Scripts/stage-personal-team.py"


def require(predicate, message):
    if not predicate:
        raise ValueError(message)


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def filehash(path):
    return sha256(path.read_bytes())


def run(*args, check=True):
    return subprocess.run(list(map(str, args)), capture_output=True, check=check)


def plist(path):
    with path.open("rb") as stream:
        return plistlib.load(stream)


def stage_check(source, stage, variant, commit):
    bundle, display, group = VARIANTS[variant]
    manifest = json.loads((stage / "PERSONAL_TEAM_STAGE.json").read_text())
    actual_commit = run("git", "-C", source, "rev-parse", f"{commit}^{{commit}}").stdout.decode().strip()
    actual_tree = run("git", "-C", source, "rev-parse", f"{actual_commit}^{{tree}}").stdout.decode().strip()
    require(manifest["sourceCommit"] == actual_commit == commit, "stage commit differs from run SHA")
    require(manifest["sourceTree"] == actual_tree, "stage tree differs from commit")
    require(manifest["variant"] == variant and manifest["bundleID"] == bundle, "wrong variant or bundle ID")
    require(manifest["displayName"] == display, "wrong QA display name")
    require(manifest["requestedAppGroup"] == group, "wrong group in stage manifest")
    require(manifest["widgetBundleID"] == (bundle + ".KadoWidgets" if group else None), "wrong child bundle ID")
    require(manifest["storage"] == "app-private SwiftData, CloudKit .none", "wrong storage declaration")

    # Verify not merely the manifest values: independently compare every
    # tracked staged file to the exact commit, allowing modifications only
    # where the manifest explicitly records both source and output hashes.
    tracked = run("git", "-C", source, "ls-tree", "-r", "-z", "--name-only", commit).stdout
    tracked_paths = {x.decode() for x in tracked.split(b"\0") if x}
    changed = manifest["modified"]
    deleted = {"Makefile", "ExportOptions.plist", "Scripts/resign-simulator.sh"}
    required = deleted | {
        "Packages/KadoCore/Sources/KadoCore/BuildFlavor.swift",
        "Kado.xcodeproj/project.pbxproj", "Kado/Kado.entitlements",
        "KadoWidgetsExtension.entitlements", "Kado/Info.plist",
        "Kado.xcodeproj/xcshareddata/xcschemes/Kado.xcscheme",
        "Kado/Resources/Localizable.xcstrings", "KadoWidgets/Resources/Localizable.xcstrings",
    }
    allowed = required | {"Kado/Views/Settings/PersonalTeamSettingsSection.swift"}
    if group:
        allowed |= {x for x in tracked_paths if re.fullmatch(r"KadoWidgets/[^/]+Widget\.swift", x)}
    require(required <= changed.keys() <= allowed, "unexpected staging manifest file set")
    # git archive is generated again independently once, avoiding one
    # expensive git process for each font/image in the marketing tree.
    import io
    import tarfile
    with tarfile.open(fileobj=io.BytesIO(run("git", "-C", source, "archive", "--format=tar", commit).stdout)) as tar:
        seen = set()
        for member in tar:
            if member.isdir():
                continue
            require(member.isfile(), f"unexpected non-file tracked entry: {member.name}")
            path = PurePosixPath(member.name)
            require(not path.is_absolute() and ".." not in path.parts, "unsafe tracked archive path")
            target = stage / member.name
            content = tar.extractfile(member).read()
            before = sha256(content)
            seen.add(member.name)
            if member.name in deleted:
                require(not target.exists(), f"upstream helper was not removed: {member.name}")
                after = None
            else:
                require(target.is_file() and not target.is_symlink(), f"staged file missing: {member.name}")
                after = filehash(target)
            if member.name in changed:
                require(changed[member.name] == {"beforeSHA256": before, "afterSHA256": after},
                        f"stage hash mismatch: {member.name}")
            else:
                require(before == after, f"unrecorded stage modification: {member.name}")
        require(set(changed) <= seen, "manifest records a non-archived file")
    actual_paths = {p.relative_to(stage).as_posix() for p in stage.rglob("*") if p.is_file()}
    require(actual_paths == (seen - deleted) | {"PERSONAL_TEAM_STAGE.json"}, "unexpected extra/missing stage file")

    flavor = (stage / "Packages/KadoCore/Sources/KadoCore/BuildFlavor.swift").read_text()
    require(f"current: BuildFlavor = .{FLAVORS[variant]}" in flavor, "QA compile flavor not selected")
    group_entitlements = {GROUP_KEY: [group]} if group else {}
    for path in ["Kado/Kado.entitlements", "KadoWidgetsExtension.entitlements"]:
        require(plist(stage / path) == group_entitlements, "unsafe staged entitlement: " + path)
    project = (stage / "Kado.xcodeproj/project.pbxproj").read_text()
    require("DEVELOPMENT_TEAM = VKY5EKKU47;" not in project, "production developer team remains")
    require('INFOPLIST_KEY_UIBackgroundModes = "remote-notification"' not in project, "remote notification background remains")
    require(f"PRODUCT_BUNDLE_IDENTIFIER = {bundle};" in project, "wrong app build settings")
    require(f"PRODUCT_BUNDLE_IDENTIFIER = {bundle}.KadoWidgets;" in project, "wrong child build settings")
    require("StoreKitConfigurationFileReference" not in (stage/"Kado.xcodeproj/xcshareddata/xcschemes/Kado.xcscheme").read_text(),
            "StoreKit simulation scheme was not removed")
    print(json.dumps({"stageVerified": variant, "commit": actual_commit, "tree": actual_tree,
                      "manifestSHA256": filehash(stage/"PERSONAL_TEAM_STAGE.json")}, ensure_ascii=False))
    return manifest


def entitlements(bundle, expected_group):
    details = run("codesign", "-dvv", bundle, check=False)
    signed = details.returncode == 0
    detail_text = (details.stdout + details.stderr).decode(errors="replace")
    if signed:
        require("Signature=adhoc" in detail_text, f"unexpected non-ad-hoc signature: {bundle}")
        require("Authority=" not in detail_text, f"developer signing identity present: {bundle}")
        for team in re.findall(r"^TeamIdentifier=(.*)$", detail_text, re.M):
            require(team.strip() in {"not set", ""}, f"team found: {bundle}")
    result = run("codesign", "-d", "--entitlements", ":-", bundle, check=False)
    raw = result.stdout + result.stderr
    entries = {}
    if b"<?xml" in raw and b"</plist>" in raw:
        xml = raw[raw.index(b"<?xml"):raw.index(b"</plist>") + len(b"</plist>")]
        entries = plistlib.loads(xml)
    elif b"bplist00" in result.stdout:
        entries = plistlib.loads(result.stdout)
    elif result.stdout.strip():
        raise ValueError(f"unrecognized entitlement output: {bundle}")
    expected = {GROUP_KEY: [expected_group]} if expected_group else {}
    require(entries == expected, f"wrong signed entitlements for {bundle.name}: {entries}")
    if expected_group:
        require(signed, "widget variant lacks placeholder ad-hoc signature")
        run("codesign", "--verify", "--strict", bundle)
    return entries


def inspect_bundle(bundle, bundle_id, group, display=None, version=None):
    info = plist(bundle / "Info.plist")
    require(info.get("CFBundleIdentifier") == bundle_id, f"wrong bundle ID: {bundle.name}")
    if display:
        require(info.get("CFBundleDisplayName") == display, "not visibly a QA app")
    require(info.get("DTPlatformName") == "iphoneos", f"wrong platform: {bundle.name}")
    require(info.get("CFBundleSupportedPlatforms") == ["iPhoneOS"], "not an iPhoneOS device package")
    require(info.get("MinimumOSVersion") == "18.0", "deployment target must remain iOS 18.0")
    require("remote-notification" not in info.get("UIBackgroundModes", []), "remote notifications present")
    require(info.get("CFBundlePackageType") == ("APPL" if bundle.suffix == ".app" else "XPC!"), "unexpected bundle type")
    require(sorted(info.get("UIDeviceFamily", [])) == [1, 2], "expected iPhone/iPad support")
    this_version = (info.get("CFBundleShortVersionString"), info.get("CFBundleVersion"))
    require(all(this_version), "missing version/build")
    if version:
        require(this_version == version, "app/extension version/build mismatch")
    executable_name = info.get("CFBundleExecutable")
    require(isinstance(executable_name, str) and executable_name == Path(executable_name).name, "invalid executable name")
    executable = bundle / executable_name
    require(executable.is_file() and not executable.is_symlink() and executable.stat().st_mode & stat.S_IXUSR,
            f"missing/executable permission invalid: {bundle.name}")
    architectures = run("lipo", "-archs", executable).stdout.decode().split()
    require(architectures == ["arm64"], f"expected arm64 device binary, got {architectures}")
    build = run("xcrun", "vtool", "-show-build", executable).stdout.decode()
    platforms = re.findall(r"^\s*platform\s+(\S+)", build, re.M)
    require(platforms and set(platforms) == {"IOS"}, f"not device Mach-O: {platforms}")
    require(re.search(r"^\s*minos\s+18\.0(?:\.0)?\s*$", build, re.M), "wrong Mach-O deployment target")
    require(re.search(r"^\s*sdk\s+26\.5(?:\.0)?\s*$", build, re.M), "wrong Mach-O SDK")
    return {"id": bundle_id, "version": this_version, "architectures": architectures,
            "executable": executable_name, "executableSHA256": filehash(executable),
            "infoSHA256": filehash(bundle/"Info.plist"), "entitlements": entitlements(bundle, group)}


def verify_zip(ipa, app, manifests):
    app_prefix = "Payload/" + app.name + "/"
    with zipfile.ZipFile(ipa) as archive:
        require(archive.testzip() is None, "corrupt ZIP")
        entries = archive.infolist()
        names = [e.filename for e in entries]
        require(len(names) == len(set(names)), "duplicate archive member")
        for entry in entries:
            path = PurePosixPath(entry.filename)
            require(not path.is_absolute() and ".." not in path.parts, "unsafe ZIP filepath")
            require(entry.filename in {"Payload/", app_prefix} or entry.filename.startswith(app_prefix),
                    "archive contains data outside the expected Payload app")
            mode = entry.external_attr >> 16
            require(not stat.S_ISLNK(mode), "unexpected ZIP symlink")
            require(not str(path).lower().endswith(FORBIDDEN_PATH_SUFFIX), "forbidden signing material in archive")
        for name in ("LICENSE", "OFL-Fraunces.txt", "THIRD_PARTY_NOTICES.md"):
            require(archive.read(app_prefix + name) == (app / name).read_bytes(), "missing or changed license notice")
        for relative_path, manifest in manifests.items():
            base = app_prefix + relative_path
            require(sha256(archive.read(base + "Info.plist")) == manifest["infoSHA256"], "plist changed during package")
            executable_path = base + manifest["executable"]
            require(sha256(archive.read(executable_path)) == manifest["executableSHA256"], "binary changed during package")
            require((archive.getinfo(executable_path).external_attr >> 16) & stat.S_IXUSR, "ZIP lost executable permission")
    require(0 < ipa.stat().st_size < 2 * 1024**3, "IPA empty or exceeds GitHub release asset limit")


def package_check(app, ipa, variant, output):
    bundle, display, group = VARIANTS[variant]
    require(app.suffix == ".app" and app.is_dir(), "expected app bundle directory")
    for path in app.rglob("*"):
        require(not path.is_symlink(), "unexpected symlink in device app: " + str(path.relative_to(app)))
        require(not path.name.lower().endswith(FORBIDDEN_PATH_SUFFIX), "embedded signing material: " + str(path.relative_to(app)))
    host = inspect_bundle(app, bundle, group, display)
    extensions = list(app.rglob("*.appex"))
    manifests = {"": host}
    if group:
        require(len(extensions) == 1 and extensions[0].parent == app/"PlugIns", "expected exactly one embedded widget extension")
        child = extensions[0]
        child_info = plist(child/"Info.plist")
        require(child_info.get("NSExtension", {}).get("NSExtensionPointIdentifier") == "com.apple.widgetkit-extension",
                "unexpected extension kind")
        manifests[f"PlugIns/{child.name}/"] = inspect_bundle(child, bundle + ".KadoWidgets", group, version=host["version"])
    else:
        require(not extensions, "standalone IPA has an embedded extension")
    verify_zip(ipa, app, manifests)
    report = {"variant": variant, "ipa": ipa.name, "ipaBytes": ipa.stat().st_size, "ipaSHA256": filehash(ipa),
              "deviceBundles": manifests, "userReSigningRequired": True, "physicalInstallTested": False}
    output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    stage = sub.add_parser("stage")
    stage.add_argument("--source", type=Path, required=True)
    stage.add_argument("--stage", type=Path, required=True)
    stage.add_argument("--variant", choices=VARIANTS, required=True)
    stage.add_argument("--commit", required=True)
    package = sub.add_parser("package")
    package.add_argument("--app", type=Path, required=True)
    package.add_argument("--ipa", type=Path, required=True)
    package.add_argument("--variant", choices=VARIANTS, required=True)
    package.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.command == "stage":
        stage_check(args.source, args.stage, args.variant, args.commit)
    else:
        package_check(args.app, args.ipa, args.variant, args.output)
