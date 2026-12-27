#!/usr/bin/env python3
"""Set up the ChalkinWidget extension, App Group entitlements, and chalkin:// URL scheme.

    python3 scripts/patch_ios_widget.py

- Adds target ChalkinWidget (com.omergruia.chalkin.widget, iOS 17.0, iPhone and iPad).
- Embeds ChalkinWidget.appex in Chalkin.app (PlugIns folder).
- Adds App Group `group.com.omergruia.chalkin` to both entitlements files without dropping
  any existing entitlement.
- Adds URL scheme `chalkin` to Chalkin-Info.plist without dropping existing keys.
- Keeps ChalkinWidget's MARKETING_VERSION and CURRENT_PROJECT_VERSION equal to Chalkin's
  (literal values so scripts/set_version.py keeps both in sync).
- References Swift sources and launch_logo.png directly from client-godot/.
- Refuses to write a project.pbxproj that `plutil -lint` rejects.

Running it again changes nothing. build-ios/ is not in git: run this after a new export
(after scripts/patch_ios_downloads.py).
"""

from __future__ import annotations

import os
import plistlib
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILD_IOS = Path(os.environ.get("CHALKIN_BUILD_IOS", ROOT / "build-ios"))
PBXPROJ = BUILD_IOS / "Chalkin.xcodeproj" / "project.pbxproj"
APP_PLIST = BUILD_IOS / "Chalkin" / "Chalkin-Info.plist"
APP_ENTITLEMENTS = BUILD_IOS / "Chalkin" / "Chalkin.entitlements"
WIDGET_ENTITLEMENTS = ROOT / "client-godot" / "ios" / "widget" / "ChalkinWidget.entitlements"

APP_GROUP = "group.com.omergruia.chalkin"
APP_GROUP_KEY = "com.apple.security.application-groups"
URL_SCHEME = "chalkin"
URL_NAME = "com.omergruia.chalkin"
WIDGET_BUNDLE_ID = "com.omergruia.chalkin.widget"
MIN_IOS = "17.0"

# Deterministic 24-hex IDs in the 58938403... range (downloads uses 58938402..., plugin uses 58938401...).
IDS = {
    "build_widget_swift": "589384030000000000000001",
    "build_shared_view": "589384030000000000000002",
    "build_empty_art": "589384030000000000000003",
    "build_embed_appex": "589384030000000000000004",
    "ref_widget_swift": "589384030000000000000011",
    "ref_shared_view": "589384030000000000000012",
    "ref_widget_plist": "589384030000000000000013",
    "ref_widget_entitlements": "589384030000000000000014",
    "ref_empty_art": "589384030000000000000015",
    "ref_appex": "589384030000000000000016",
    "group_widget": "589384030000000000000021",
    "target_widget": "589384030000000000000031",
    "phase_sources": "589384030000000000000041",
    "phase_frameworks": "589384030000000000000042",
    "phase_resources": "589384030000000000000043",
    "phase_embed": "589384030000000000000044",
    "proxy_widget": "589384030000000000000051",
    "dep_widget": "589384030000000000000052",
    "cfg_list_widget": "589384030000000000000061",
    "cfg_debug_widget": "589384030000000000000062",
    "cfg_release_widget": "589384030000000000000063",
}


def find_app_setting(text: str, key: str, default: str) -> str:
    m = re.search(rf"^\t+{re.escape(key)} = ([^;]+);", text, flags=re.M)
    return m.group(1).strip().strip('"') if m else default


def find_app_versions(text: str) -> tuple[str, str]:
    app_target_m = re.search(
        r"(\w{24}) /\* Chalkin \*/ = \{\s*isa = PBXNativeTarget;.*?buildConfigurationList = (\w{24})",
        text,
        flags=re.S,
    )
    if not app_target_m:
        sys.exit("The Xcode project looks different: Chalkin target not found")
    cfg_list_id = app_target_m.group(2)
    cfg_list_m = re.search(
        rf"{cfg_list_id} /\*[^*]*\*/ = \{{.*?buildConfigurations = \((.*?)\);",
        text,
        flags=re.S,
    )
    if not cfg_list_m:
        sys.exit("The Xcode project looks different: Chalkin buildConfigurationList not found")
    cfg_ids = re.findall(r"(\w{24})", cfg_list_m.group(1))
    for cid in cfg_ids:
        block_m = re.search(rf"{cid} /\*[^*]*\*/ = \{{.*?buildSettings = \{{(.*?)\}};", text, flags=re.S)
        if block_m:
            block = block_m.group(1)
            mv = re.search(r"MARKETING_VERSION = ([^;]+);", block)
            bv = re.search(r"CURRENT_PROJECT_VERSION = ([^;]+);", block)
            if mv and bv:
                return mv.group(1).strip(), bv.group(1).strip()
    return "1.0.0", "1"


def find_app_team(text: str) -> str:
    m = re.search(r"DEVELOPMENT_TEAM = ([^;]+);", text)
    return m.group(1).strip() if m else "V8K325A2N2"


def sync_widget_versions(text: str, marketing: str, build: str) -> str:
    """Keep ChalkinWidget's MARKETING_VERSION and CURRENT_PROJECT_VERSION equal to Chalkin's."""
    for cfg_key in ("cfg_debug_widget", "cfg_release_widget"):
        cid = IDS[cfg_key]
        pattern = re.compile(rf"({cid} /\*[^*]*\*/ = \{{.*?buildSettings = \{{)(.*?)(\t\t\t\}};)", re.S)

        def repl(match: re.Match[str]) -> str:
            head, body, tail = match.group(1), match.group(2), match.group(3)
            body = re.sub(r"MARKETING_VERSION = [^;]+;", f"MARKETING_VERSION = {marketing};", body)
            body = re.sub(r"CURRENT_PROJECT_VERSION = [^;]+;", f"CURRENT_PROJECT_VERSION = {build};", body)
            return head + body + tail

        text = pattern.sub(repl, text, count=1)
    return text


def insert_before(text: str, marker: str, addition: str) -> str:
    if text.count(marker) != 1:
        sys.exit(f"The Xcode project looks different: expected one {marker!r}")
    return text.replace(marker, addition + marker, 1)


def patch_pbxproj(text: str) -> str:
    marketing, build_no = find_app_versions(text)
    if IDS["target_widget"] in text:
        return sync_widget_versions(text, marketing, build_no)

    team = find_app_team(text)

    proj_m = re.search(r"(\w{24}) /\* Project object \*/ = \{", text)
    app_target_m = re.search(r"(\w{24}) /\* Chalkin \*/ = \{\s*isa = PBXNativeTarget;", text)
    if not proj_m or not app_target_m:
        sys.exit("The Xcode project looks different: Project object or Chalkin target not found")
    proj_id = proj_m.group(1)
    app_target_id = app_target_m.group(1)

    # 1. PBXBuildFile entries
    build_files = (
        f"\t\t{IDS['build_widget_swift']} /* ChalkinWidget.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {IDS['ref_widget_swift']} /* ChalkinWidget.swift */; }};\n"
        f"\t\t{IDS['build_shared_view']} /* WidgetSharedView.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {IDS['ref_shared_view']} /* WidgetSharedView.swift */; }};\n"
        f"\t\t{IDS['build_empty_art']} /* launch_logo.png in Resources */ = {{isa = PBXBuildFile; fileRef = {IDS['ref_empty_art']} /* launch_logo.png */; }};\n"
        f"\t\t{IDS['build_embed_appex']} /* ChalkinWidget.appex in Embed Foundation Extensions */ = {{isa = PBXBuildFile; fileRef = {IDS['ref_appex']} /* ChalkinWidget.appex */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};\n"
    )
    text = insert_before(text, "/* End PBXBuildFile section */", build_files)

    # 2. PBXContainerItemProxy section
    container_proxy_section = (
        "/* Begin PBXContainerItemProxy section */\n"
        f"\t\t{IDS['proxy_widget']} /* PBXContainerItemProxy */ = {{\n"
        "\t\t\tisa = PBXContainerItemProxy;\n"
        f"\t\t\tcontainerPortal = {proj_id} /* Project object */;\n"
        "\t\t\tproxyType = 1;\n"
        f"\t\t\tremoteGlobalIDString = {IDS['target_widget']};\n"
        "\t\t\tremoteInfo = ChalkinWidget;\n"
        "\t\t};\n"
        "/* End PBXContainerItemProxy section */\n\n"
    )
    if "/* Begin PBXContainerItemProxy section */" in text:
        body = container_proxy_section.split("\n", 1)[1].rsplit("/* End PBXContainerItemProxy section */", 1)[0]
        text = insert_before(text, "/* End PBXContainerItemProxy section */", body)
    else:
        text = insert_before(text, "/* Begin PBXCopyFilesBuildPhase section */", container_proxy_section)

    # 3. PBXCopyFilesBuildPhase for Embed Foundation Extensions
    embed_phase = (
        f"\t\t{IDS['phase_embed']} /* Embed Foundation Extensions */ = {{\n"
        "\t\t\tisa = PBXCopyFilesBuildPhase;\n"
        "\t\t\tbuildActionMask = 2147483647;\n"
        '\t\t\tdstPath = "";\n'
        "\t\t\tdstSubfolderSpec = 13;\n"
        "\t\t\tfiles = (\n"
        f"\t\t\t\t{IDS['build_embed_appex']} /* ChalkinWidget.appex in Embed Foundation Extensions */,\n"
        "\t\t\t);\n"
        '\t\t\tname = "Embed Foundation Extensions";\n'
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
        "\t\t};\n"
    )
    text = insert_before(text, "/* End PBXCopyFilesBuildPhase section */", embed_phase)

    # 4. PBXFileReference entries
    file_refs = (
        f'\t\t{IDS["ref_widget_swift"]} /* ChalkinWidget.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; name = ChalkinWidget.swift; path = "../client-godot/ios/widget/ChalkinWidget.swift"; sourceTree = SOURCE_ROOT; }};\n'
        f'\t\t{IDS["ref_shared_view"]} /* WidgetSharedView.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; name = WidgetSharedView.swift; path = "../client-godot/ios/widget/WidgetSharedView.swift"; sourceTree = SOURCE_ROOT; }};\n'
        f'\t\t{IDS["ref_widget_plist"]} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; name = Info.plist; path = "../client-godot/ios/widget/Info.plist"; sourceTree = SOURCE_ROOT; }};\n'
        f'\t\t{IDS["ref_widget_entitlements"]} /* ChalkinWidget.entitlements */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.entitlements; name = ChalkinWidget.entitlements; path = "../client-godot/ios/widget/ChalkinWidget.entitlements"; sourceTree = SOURCE_ROOT; }};\n'
        f'\t\t{IDS["ref_empty_art"]} /* launch_logo.png */ = {{isa = PBXFileReference; lastKnownFileType = image.png; name = launch_logo.png; path = "../client-godot/assets/splash/launch_logo.png"; sourceTree = SOURCE_ROOT; }};\n'
        f'\t\t{IDS["ref_appex"]} /* ChalkinWidget.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = ChalkinWidget.appex; sourceTree = BUILT_PRODUCTS_DIR; }};\n'
    )
    text = insert_before(text, "/* End PBXFileReference section */", file_refs)

    # 5. PBXFrameworksBuildPhase for ChalkinWidget
    fw_phase = (
        f"\t\t{IDS['phase_frameworks']} /* Frameworks */ = {{\n"
        "\t\t\tisa = PBXFrameworksBuildPhase;\n"
        "\t\t\tbuildActionMask = 2147483647;\n"
        "\t\t\tfiles = (\n"
        "\t\t\t);\n"
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
        "\t\t};\n"
    )
    text = insert_before(text, "/* End PBXFrameworksBuildPhase section */", fw_phase)

    # 6. PBXGroup: add ChalkinWidget group, attach to mainGroup and add .appex to Products
    widget_group = (
        f"\t\t{IDS['group_widget']} /* ChalkinWidget */ = {{\n"
        "\t\t\tisa = PBXGroup;\n"
        "\t\t\tchildren = (\n"
        f"\t\t\t\t{IDS['ref_widget_swift']} /* ChalkinWidget.swift */,\n"
        f"\t\t\t\t{IDS['ref_shared_view']} /* WidgetSharedView.swift */,\n"
        f"\t\t\t\t{IDS['ref_widget_plist']} /* Info.plist */,\n"
        f"\t\t\t\t{IDS['ref_widget_entitlements']} /* ChalkinWidget.entitlements */,\n"
        f"\t\t\t\t{IDS['ref_empty_art']} /* launch_logo.png */,\n"
        "\t\t\t);\n"
        "\t\t\tname = ChalkinWidget;\n"
        '\t\t\tsourceTree = "<group>";\n'
        "\t\t};\n"
    )
    text = insert_before(text, "/* End PBXGroup section */", widget_group)

    main_group_m = re.search(r"mainGroup = (\w{24})", text)
    if not main_group_m:
        sys.exit("The Xcode project looks different: mainGroup not found")
    main_group_id = main_group_m.group(1)
    text, count = re.subn(
        rf"({main_group_id} = \{{\s*isa = PBXGroup;\s*children = \(\n)",
        rf"\g<1>\t\t\t\t{IDS['group_widget']} /* ChalkinWidget */,\n",
        text,
        count=1,
    )
    if count != 1:
        sys.exit("The Xcode project looks different: could not add ChalkinWidget group to mainGroup")

    prod_group_m = re.search(r"productRefGroup = (\w{24})", text)
    if not prod_group_m:
        sys.exit("The Xcode project looks different: productRefGroup not found")
    prod_group_id = prod_group_m.group(1)
    text, count = re.subn(
        rf"({prod_group_id} /\* Products \*/ = \{{\s*isa = PBXGroup;\s*children = \(\n)",
        rf"\g<1>\t\t\t\t{IDS['ref_appex']} /* ChalkinWidget.appex */,\n",
        text,
        count=1,
    )
    if count != 1:
        sys.exit("The Xcode project looks different: could not add ChalkinWidget.appex to Products")

    # 7. PBXNativeTarget: add ChalkinWidget, embed phase & dependency on Chalkin
    widget_target = (
        f"\t\t{IDS['target_widget']} /* ChalkinWidget */ = {{\n"
        "\t\t\tisa = PBXNativeTarget;\n"
        f'\t\t\tbuildConfigurationList = {IDS["cfg_list_widget"]} /* Build configuration list for PBXNativeTarget "ChalkinWidget" */;\n'
        "\t\t\tbuildPhases = (\n"
        f"\t\t\t\t{IDS['phase_sources']} /* Sources */,\n"
        f"\t\t\t\t{IDS['phase_frameworks']} /* Frameworks */,\n"
        f"\t\t\t\t{IDS['phase_resources']} /* Resources */,\n"
        "\t\t\t);\n"
        "\t\t\tbuildRules = (\n"
        "\t\t\t);\n"
        "\t\t\tdependencies = (\n"
        "\t\t\t);\n"
        "\t\t\tname = ChalkinWidget;\n"
        "\t\t\tproductName = ChalkinWidget;\n"
        f"\t\t\tproductReference = {IDS['ref_appex']} /* ChalkinWidget.appex */;\n"
        '\t\t\tproductType = "com.apple.product-type.app-extension";\n'
        "\t\t};\n"
    )
    text = insert_before(text, "/* End PBXNativeTarget section */", widget_target)

    # Wire Embed Foundation Extensions + dependency into Chalkin target block.
    app_target_block = re.search(
        rf"({app_target_id} /\* Chalkin \*/ = \{{.*?\t\t\}};)",
        text,
        flags=re.S,
    )
    if not app_target_block:
        sys.exit("The Xcode project looks different: Chalkin target block missing")
    orig_block = app_target_block.group(1)
    new_block = re.sub(
        r"(buildPhases = \(.*?)(\t\t\t\);)",
        rf"\g<1>\t\t\t\t{IDS['phase_embed']} /* Embed Foundation Extensions */,\n\g<2>",
        orig_block,
        count=1,
        flags=re.S,
    )
    new_block = re.sub(
        r"(dependencies = \(.*?)(\t\t\t\);)",
        rf"\g<1>\t\t\t\t{IDS['dep_widget']} /* PBXTargetDependency */,\n\g<2>",
        new_block,
        count=1,
        flags=re.S,
    )
    if new_block == orig_block or IDS["phase_embed"] not in new_block or IDS["dep_widget"] not in new_block:
        sys.exit("The Xcode project looks different: could not wire ChalkinWidget into Chalkin target")
    text = text.replace(orig_block, new_block, 1)

    # 8. PBXProject: TargetAttributes and targets list
    target_attr = (
        f"\t\t\t\t\t{IDS['target_widget']} = {{\n"
        f"\t\t\t\t\t\tDevelopmentTeam = {team};\n"
        "\t\t\t\t\t\tProvisioningStyle = Automatic;\n"
        "\t\t\t\t\t};\n"
    )
    text, count = re.subn(
        r"(TargetAttributes = \{\n)",
        rf"\g<1>{target_attr}",
        text,
        count=1,
    )
    if count != 1:
        sys.exit("The Xcode project looks different: TargetAttributes not found")

    text, count = re.subn(
        rf"({app_target_id} /\* Chalkin \*/,)",
        rf"\g<1>\n\t\t\t\t{IDS['target_widget']} /* ChalkinWidget */,",
        text,
        count=1,
    )
    if count != 1:
        sys.exit("The Xcode project looks different: Chalkin not found in PBXProject.targets")

    # 9. PBXResourcesBuildPhase for ChalkinWidget
    res_phase = (
        f"\t\t{IDS['phase_resources']} /* Resources */ = {{\n"
        "\t\t\tisa = PBXResourcesBuildPhase;\n"
        "\t\t\tbuildActionMask = 2147483647;\n"
        "\t\t\tfiles = (\n"
        f"\t\t\t\t{IDS['build_empty_art']} /* launch_logo.png in Resources */,\n"
        "\t\t\t);\n"
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
        "\t\t};\n"
    )
    text = insert_before(text, "/* End PBXResourcesBuildPhase section */", res_phase)

    # 10. PBXSourcesBuildPhase for ChalkinWidget
    src_phase = (
        f"\t\t{IDS['phase_sources']} /* Sources */ = {{\n"
        "\t\t\tisa = PBXSourcesBuildPhase;\n"
        "\t\t\tbuildActionMask = 2147483647;\n"
        "\t\t\tfiles = (\n"
        f"\t\t\t\t{IDS['build_widget_swift']} /* ChalkinWidget.swift in Sources */,\n"
        f"\t\t\t\t{IDS['build_shared_view']} /* WidgetSharedView.swift in Sources */,\n"
        "\t\t\t);\n"
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;\n"
        "\t\t};\n"
    )
    text = insert_before(text, "/* End PBXSourcesBuildPhase section */", src_phase)

    # 11. PBXTargetDependency section
    dep_section = (
        "/* Begin PBXTargetDependency section */\n"
        f"\t\t{IDS['dep_widget']} /* PBXTargetDependency */ = {{\n"
        "\t\t\tisa = PBXTargetDependency;\n"
        f"\t\t\ttarget = {IDS['target_widget']} /* ChalkinWidget */;\n"
        f"\t\t\ttargetProxy = {IDS['proxy_widget']} /* PBXContainerItemProxy */;\n"
        "\t\t};\n"
        "/* End PBXTargetDependency section */\n\n"
    )
    if "/* Begin PBXTargetDependency section */" in text:
        body = dep_section.split("\n", 1)[1].rsplit("/* End PBXTargetDependency section */", 1)[0]
        text = insert_before(text, "/* End PBXTargetDependency section */", body)
    else:
        text = insert_before(text, "/* Begin PBXVariantGroup section */", dep_section)

    # 12. XCBuildConfiguration for ChalkinWidget (Debug + Release)
    def cfg_block(cid: str, name: str) -> str:
        extra = ""
        if name == "Debug":
            extra = (
                "\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;\n"
                "\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-Onone\";\n"
            )
        else:
            extra = "\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-O\";\n"
        return (
            f"\t\t{cid} /* {name} */ = {{\n"
            "\t\t\tisa = XCBuildConfiguration;\n"
            "\t\t\tbuildSettings = {\n"
            "\t\t\t\tAPPLICATION_EXTENSION_API_ONLY = YES;\n"
            "\t\t\t\tARCHS = arm64;\n"
            "\t\t\t\tCLANG_ENABLE_MODULES = YES;\n"
            '\t\t\t\tCODE_SIGN_ENTITLEMENTS = "../client-godot/ios/widget/ChalkinWidget.entitlements";\n'
            '\t\t\t\tCODE_SIGN_IDENTITY = "Apple Development";\n'
            "\t\t\t\tCODE_SIGN_STYLE = Automatic;\n"
            '\t\t\t\tCONFIGURATION_BUILD_DIR = "$(BUILD_DIR)/$(CONFIGURATION)$(EFFECTIVE_PLATFORM_NAME)";\n'
            f"\t\t\t\tCURRENT_PROJECT_VERSION = {build_no};\n"
            f"\t\t\t\tDEVELOPMENT_TEAM = {team};\n"
            '\t\t\t\t"FRAMEWORK_SEARCH_PATHS[arch=*]" = "";\n'
            "\t\t\t\tGENERATE_INFOPLIST_FILE = NO;\n"
            '\t\t\t\tINFOPLIST_FILE = "../client-godot/ios/widget/Info.plist";\n'
            f"\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = {MIN_IOS};\n"
            "\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (\n"
            '\t\t\t\t\t"$(inherited)",\n'
            '\t\t\t\t\t"@executable_path/Frameworks",\n'
            '\t\t\t\t\t"@executable_path/../../Frameworks",\n'
            "\t\t\t\t);\n"
            '\t\t\t\tLIBRARY_SEARCH_PATHS = "";\n'
            f"\t\t\t\tMARKETING_VERSION = {marketing};\n"
            '\t\t\t\tOTHER_LDFLAGS = "";\n'
            f"\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = {WIDGET_BUNDLE_ID};\n"
            "\t\t\t\tPRODUCT_NAME = ChalkinWidget;\n"
            "\t\t\t\tSKIP_INSTALL = YES;\n"
            f"{extra}"
            "\t\t\t\tSWIFT_EMIT_LOC_STRINGS = NO;\n"
            "\t\t\t\tSWIFT_VERSION = 5.0;\n"
            '\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";\n'
            "\t\t\t\tWRAPPER_EXTENSION = appex;\n"
            "\t\t\t};\n"
            f"\t\t\tname = {name};\n"
            "\t\t};\n"
        )

    text = insert_before(
        text,
        "/* End XCBuildConfiguration section */",
        cfg_block(IDS["cfg_debug_widget"], "Debug") + cfg_block(IDS["cfg_release_widget"], "Release"),
    )

    # 13. XCConfigurationList for ChalkinWidget
    cfg_list = (
        f'\t\t{IDS["cfg_list_widget"]} /* Build configuration list for PBXNativeTarget "ChalkinWidget" */ = {{\n'
        "\t\t\tisa = XCConfigurationList;\n"
        "\t\t\tbuildConfigurations = (\n"
        f"\t\t\t\t{IDS['cfg_debug_widget']} /* Debug */,\n"
        f"\t\t\t\t{IDS['cfg_release_widget']} /* Release */,\n"
        "\t\t\t);\n"
        "\t\t\tdefaultConfigurationIsVisible = 0;\n"
        "\t\t\tdefaultConfigurationName = Release;\n"
        "\t\t};\n"
    )
    text = insert_before(text, "/* End XCConfigurationList section */", cfg_list)

    return text


def lint_pbxproj(text: str) -> None:
    with tempfile.NamedTemporaryFile("w", suffix=".pbxproj", encoding="utf-8", delete=False) as tf:
        tf.write(text)
        tmp = Path(tf.name)
    try:
        done = subprocess.run(["plutil", "-lint", str(tmp)], capture_output=True, text=True)
        if done.returncode != 0:
            raise SystemExit(f"Refusing to write invalid project.pbxproj:\n{done.stdout}{done.stderr}")
    finally:
        tmp.unlink(missing_ok=True)


def patch_entitlements(path: Path) -> bool:
    if path.is_file():
        with path.open("rb") as f:
            data = plistlib.load(f)
    else:
        data = {}
    groups = list(data.get(APP_GROUP_KEY, []))
    if APP_GROUP in groups:
        return False
    groups.append(APP_GROUP)
    data[APP_GROUP_KEY] = groups
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as f:
        plistlib.dump(data, f, fmt=plistlib.FMT_XML, sort_keys=False)
    return True


def patch_info_plist(path: Path) -> bool:
    if not path.is_file():
        raise SystemExit(f"{path} not found")
    with path.open("rb") as f:
        data = plistlib.load(f)
    url_types = list(data.get("CFBundleURLTypes", []))
    for entry in url_types:
        if isinstance(entry, dict) and URL_SCHEME in entry.get("CFBundleURLSchemes", []):
            return False
    url_types.append({
        "CFBundleTypeRole": "Viewer",
        "CFBundleURLName": URL_NAME,
        "CFBundleURLSchemes": [URL_SCHEME],
    })
    data["CFBundleURLTypes"] = url_types
    with path.open("wb") as f:
        plistlib.dump(data, f, fmt=plistlib.FMT_XML, sort_keys=False)
    return True


def main(
    pbxproj_path: Path = PBXPROJ,
    app_plist_path: Path = APP_PLIST,
    app_entitlements_path: Path = APP_ENTITLEMENTS,
    widget_entitlements_path: Path = WIDGET_ENTITLEMENTS,
) -> bool:
    if not pbxproj_path.is_file():
        raise SystemExit(f"{pbxproj_path} not found: the Xcode project was not updated")
    changed = False
    old_pbx = pbxproj_path.read_text(encoding="utf-8")
    new_pbx = patch_pbxproj(old_pbx)
    if new_pbx != old_pbx:
        lint_pbxproj(new_pbx)
        pbxproj_path.write_text(new_pbx, encoding="utf-8")
        changed = True
    print(f"{pbxproj_path}: {'patched' if new_pbx != old_pbx else 'already set up'}")

    if patch_entitlements(app_entitlements_path):
        changed = True
        print(f"{app_entitlements_path}: added {APP_GROUP}")
    else:
        print(f"{app_entitlements_path}: already set up")

    if patch_entitlements(widget_entitlements_path):
        changed = True
        print(f"{widget_entitlements_path}: added {APP_GROUP}")
    else:
        print(f"{widget_entitlements_path}: already set up")

    if patch_info_plist(app_plist_path):
        changed = True
        print(f"{app_plist_path}: added URL scheme {URL_SCHEME}")
    else:
        print(f"{app_plist_path}: already set up")

    return changed


if __name__ == "__main__":
    main()
