#!/usr/bin/env python3
"""Stage a clean, isolated Personal Team QA source from a committed Git ref.

Never changes the source checkout; no signing, building, installation or publishing.
"""
import argparse
import hashlib
import json
import plistlib
import re
import subprocess
from pathlib import Path

LOCAL_BUNDLE = "io.github.platinumnion.kado.personalteam"
WIDGETS_BUNDLE = "io.github.platinumnion.kado.personalwidgets"
GROUP = "group." + WIDGETS_BUNDLE

QA_STRINGS = {
    "Local QA data only · iCloud sync unavailable": ("Données de test locales · synchronisation iCloud indisponible", "仅使用本地测试数据 · iCloud 同步不可用"),
    "Personal Team QA": ("Test Personal Team", "Personal Team 测试"),
    "Widget signing unavailable. Only the in-app previews work.": ("Signature du widget indisponible. Seuls les aperçus dans l’app fonctionnent.", "小组件签名不可用。仅应用内预览可用。"),
    "QA App Group is accessible to this app. Verify that placed widgets update after signing.": ("Le groupe d’apps de test est accessible à cette app. Vérifie que les widgets ajoutés s’actualisent après la signature.", "此应用可访问测试 App Group。请在签名后验证已添加的小组件能否更新。"),
    "Live widgets are not included in this standalone build.": ("Les widgets actifs ne sont pas inclus dans cette version autonome.", "此独立版本不包含实时小组件。"),
    "iCloud sync and purchases are disabled. Keep test data separate and export it before changing the signing account.": ("La synchronisation iCloud et les achats sont désactivés. Garde les données de test séparées et exporte-les avant de changer de compte de signature.", "iCloud 同步与购买已禁用。请单独保留测试数据，并在更换签名账户之前导出。"),
    "Widget previews (not live)": ("Aperçus des widgets (non actifs)", "小组件预览（非实时）"),
    "Purchases unavailable in this Personal Team QA build.": ("Les achats sont indisponibles dans cette version de test Personal Team.", "此 Personal Team 测试版本不支持购买。"),
    "Widget signing unavailable": ("Signature du widget indisponible", "小组件签名不可用"),
}


def replace_exact(source, old, new, count=1):
    if source.count(old) != count:
        raise ValueError(f"Unexpected source shape ({source.count(old)} occurrences, expected {count}): {old!r}")
    return source.replace(old, new)


def patch_strings(path):
    data = json.loads(path.read_text())
    languages = {lang for item in data["strings"].values() for lang in item.get("localizations", {})}
    for key, (fr, zh) in QA_STRINGS.items():
        localizations = {"en": {"stringUnit": {"state": "translated", "value": key}}}
        for lang, value in (("fr", fr), ("zh-Hans", zh)):
            if lang in languages:
                localizations[lang] = {"stringUnit": {"state": "needs_review", "value": value}}
        data["strings"][key] = {"comment": "Personal Team QA build only.", "extractionState": "manual", "localizations": localizations}
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")


def patch_project(path, variant, bundle, display_name):
    s = path.read_text()
    s = replace_exact(s, "PRODUCT_BUNDLE_IDENTIFIER = dev.scastiel.kado;", f"PRODUCT_BUNDLE_IDENTIFIER = {bundle};", 2)
    s = replace_exact(s, "PRODUCT_BUNDLE_IDENTIFIER = dev.scastiel.kado.KadoWidgets;", f"PRODUCT_BUNDLE_IDENTIFIER = {bundle}.KadoWidgets;", 2)
    s = replace_exact(s, "PRODUCT_BUNDLE_IDENTIFIER = dev.scastiel.kado.KadoTests;", f"PRODUCT_BUNDLE_IDENTIFIER = {bundle}.KadoTests;", 2)
    s = replace_exact(s, "PRODUCT_BUNDLE_IDENTIFIER = dev.scastiel.kado.KadoUITests;", f"PRODUCT_BUNDLE_IDENTIFIER = {bundle}.KadoUITests;", 2)
    s = replace_exact(s, 'INFOPLIST_KEY_CFBundleDisplayName = "Kadō";', f'INFOPLIST_KEY_CFBundleDisplayName = "{display_name}";', 2)
    s = replace_exact(s, 'INFOPLIST_KEY_UIBackgroundModes = "remote-notification";', '', 2)
    # Remove the maintainer's account ID from all build settings.
    s = re.sub(r"DEVELOPMENT_TEAM = [^;]*;", 'DEVELOPMENT_TEAM = "";', s)
    if variant == "local":
        # Explicitly remove the app target's extension build dependency
        # and embed phase reference. Leave the extension source/target
        # available in the staged project but not in this app product.
        s = replace_exact(s, "\t\t\t\tBE58C7702F940AB10020146E /* Embed Foundation Extensions */,\n", "")
        s = replace_exact(s, "\t\t\t\tBE58C76E2F940AB10020146E /* PBXTargetDependency */,\n", "")
    path.write_text(s)


def stage(source, ref, out, variant):
    commit = subprocess.check_output(["git", "-C", str(source), "rev-parse", f"{ref}^{{commit}}"], text=True).strip()
    tree = subprocess.check_output(["git", "-C", str(source), "rev-parse", f"{commit}^{{tree}}"], text=True).strip()
    if out.exists():
        raise FileExistsError(f"Destination must not exist: {out}")
    out.mkdir(parents=True)
    # Git-tracked content only, no untracked developer secrets.
    writer = subprocess.Popen(["git", "-C", str(source), "archive", "--format=tar", commit], stdout=subprocess.PIPE)
    assert writer.stdout is not None
    unpack = subprocess.run(["tar", "-xf", "-", "-C", str(out)], stdin=writer.stdout)
    writer.stdout.close()
    if writer.wait() or unpack.returncode:
        raise RuntimeError("Could not stage exact source archive")
    changed = {}
    def before(path):
        changed[path.relative_to(out).as_posix()] = hashlib.sha256(path.read_bytes()).hexdigest()
    widgets = variant == "widgets"
    bundle = WIDGETS_BUNDLE if widgets else LOCAL_BUNDLE
    display_name = "Kadō QA Widgets" if widgets else "Kadō QA"
    flavor = out / "Packages/KadoCore/Sources/KadoCore/BuildFlavor.swift"
    before(flavor)
    flavor.write_text(replace_exact(flavor.read_text(), "current: BuildFlavor = .production",
                                     "current: BuildFlavor = ." + ("personalWidgets" if widgets else "personalLocal")))
    project = out / "Kado.xcodeproj/project.pbxproj"
    before(project)
    patch_project(project, variant, bundle, display_name)
    for name in ("Kado/Kado.entitlements", "KadoWidgetsExtension.entitlements"):
        p = out / name
        before(p)
        with p.open("wb") as file:
            plistlib.dump({"com.apple.security.application-groups": [GROUP]} if widgets else {}, file)
    info = out / "Kado/Info.plist"
    before(info)
    with info.open("rb") as file:
        data = plistlib.load(file)
    data["CFBundleSpokenName"] = display_name.replace("ō", "o")
    data.pop("INAlternativeAppNames", None)
    if widgets:
        data["CFBundleURLTypes"] = [{"CFBundleURLName": bundle,
                                     "CFBundleURLSchemes": ["kado-qa-widgets"]}]
    with info.open("wb") as file:
        plistlib.dump(data, file)
    # Avoid a development StoreKit simulation even if opening the staged
    # project from Xcode manually. Production scheme remains unchanged.
    scheme = out / "Kado.xcodeproj/xcshareddata/xcschemes/Kado.xcscheme"
    before(scheme)
    content = scheme.read_text()
    content, replacements = re.subn(r"\s*<StoreKitConfigurationFileReference\b.*?</StoreKitConfigurationFileReference>", "", content, flags=re.S)
    if replacements != 1:
        raise ValueError("Unexpected StoreKit scheme layout")
    scheme.write_text(content)
    # Do not let the upstream run/testflight helper or export settings
    # accidentally invoke the maintainer's signing/installation identity.
    # This disposable stage is for an explicit generic iOS build only.
    for name in ("Makefile", "ExportOptions.plist", "Scripts/resign-simulator.sh"):
        path = out / name
        before(path)
        path.unlink()
    for path in (out / "Kado/Resources/Localizable.xcstrings", out / "KadoWidgets/Resources/Localizable.xcstrings"):
        before(path)
        patch_strings(path)
    if widgets:
        for path in sorted((out / "KadoWidgets").glob("*Widget.swift")):
            before(path)
            s = path.read_text()
            s = replace_exact(s, "                .containerBackground", "                .personalTeamWidgetAvailability()\n                .containerBackground")
            s = s.replace("kado://", "kado-qa-widgets://")
            path.write_text(s)
    else:
        # The source and project can still be inspected but the app
        # target has no extension dependency. Its in-app gallery shows
        # visual previews only, including compact view if integrated.
        pass
    gallery = out / "Kado/Views/Settings/PersonalTeamSettingsSection.swift"
    if (out / "Packages/KadoCore/Sources/KadoCore/Widgets/Views/CompactTodayProgressView.swift").exists():
        before(gallery)
        old = '                tile(width: 170, height: 170) { TodayGridSmallView(entry: entry) }'
        gallery.write_text(replace_exact(gallery.read_text(), old, old + '''\n                tile(width: 170, height: 170) {
                    CompactTodayProgressView(entry: SnapshotEntry(date: .now, snapshot: snapshot))
                }'''))
    manifest = {
        "sourceCommit": commit, "sourceTree": tree, "variant": variant,
        "bundleID": bundle, "displayName": display_name,
        "widgetBundleID": f"{bundle}.KadoWidgets" if widgets else None,
        "requestedAppGroup": GROUP if widgets else None,
        "storage": "app-private SwiftData, CloudKit .none",
        "signing": "not signed; stage only",
        "modified": {file: {"beforeSHA256": old, "afterSHA256": hashlib.sha256((out / file).read_bytes()).hexdigest()
                                 if (out / file).exists() else None}
                     for file, old in sorted(changed.items())}
    }
    (out / "PERSONAL_TEAM_STAGE.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(json.dumps(manifest, indent=2))
    return manifest


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=Path.cwd())
    parser.add_argument("--ref", default="HEAD")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--variant", choices=("local", "widgets"), required=True)
    args = parser.parse_args()
    stage(args.source.resolve(), args.ref, args.output.resolve(), args.variant)
