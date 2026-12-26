#!/usr/bin/env python3
"""Generate a valid ChillDog.xcodeproj (project.pbxproj + shared scheme) from
the on-disk layout, so the build can archive directly like Swiss Knife does
with its checked-in Swiss Knife.xcodeproj (no XcodeGen required on CI)."""
import hashlib
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "ChillDog-1.6"))
XCPROJ = os.path.join(ROOT, "ChillDog.xcodeproj")

BUNDLE_ID = "com.chilldog.tweaks"
PRODUCT_NAME = "ChillDog"
DEPLOY_TARGET = "16.0"
SWIFT_VERSION = "5.0"
BRIDGING = "Supporting/ChillDog-Bridging-Header.h"
ENTITLEMENTS = "Supporting/ChillDog.entitlements"

# Source roots relative to the .xcodeproj parent (the project dir).
SOURCE_ROOTS = ["ChillDog", "Hotd0g", "WorseQuery"]
IGNORE_BASENAMES = {"LICENSE", "NOTICE", "NOTICE.txt", "README.md", ".gitignore"}

def uid(name):
    h = hashlib.sha1(name.encode("utf-8")).hexdigest().upper()
    return h[:24]

def q(s):
    return '"%s"' % s

def find_sources():
    files = []  # (relpath, is_m) relative to project root
    for r in SOURCE_ROOTS:
        base = os.path.join(ROOT, r)
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = [d for d in dirnames if d not in (".git", "node_modules")]
            for fn in filenames:
                if fn in IGNORE_BASENAMES:
                    continue
                ext = fn.rsplit(".", 1)[-1].lower() if "." in fn else ""
                if ext not in ("swift", "m", "mm", "h", "png", "jpg", "jpeg",
                               "plist", "json", "xcassets", "strings", "txt",
                               "storyboard", "xib", "md"):
                    continue
                full = os.path.join(dirpath, fn)
                rel = os.path.relpath(full, ROOT).replace(os.sep, "/")
                files.append((rel, ext))
    # assets.xcassets is a directory: model it as a single reference.
    assets = "ChillDog/Assets.xcassets"
    if os.path.isdir(os.path.join(ROOT, assets)):
        files = [(rel, ext if rel != assets else "assetcat") for rel, ext in files]
        files.append((assets, "assetcat"))
    files.sort(key=lambda x: x[0])
    return files

FILES = find_sources()

def is_swift_ref(p):
    return p.endswith(".swift")

def is_mm_ref(p):
    return p.endswith((".m", ".mm"))

def is_header_ref(p):
    return p.endswith((".h", ".hpp"))

def is_resource_ref(p):
    return p.endswith((".xcassets", ".plist", ".json", ".strings", ".txt", ".png", ".jpg", ".jpeg", ".md", ".storyboard", ".xib"))

# ---- collect file refs and build files ----
file_refs = []   # uid -> (path, lastKnownFileType)
for rel, _ext in FILES:
    if is_swift_ref(rel):
        ftype = "sourcecode.swift"
    elif is_mm_ref(rel):
        ftype = "sourcecode.c.objc"
    elif is_header_ref(rel):
        ftype = "sourcecode.c.h"
    elif rel.endswith(".xcassets"):
        ftype = "folder.assetcatalog"
    elif rel.endswith(".plist"):
        ftype = "text.plist.xml"
    elif rel.endswith(".json"):
        ftype = "text.json"
    elif rel.endswith(".png"):
        ftype = "image.png"
    elif rel.endswith((".jpg", ".jpeg")):
        ftype = "image.jpeg"
    elif rel.endswith(".strings"):
        ftype = "text.plist.strings"
    elif rel.endswith(".storyboard"):
        ftype = "file.storyboard"
    elif rel.endswith(".xib"):
        ftype = "file.xib"
    else:
        ftype = "text"
    file_refs.append((uid("fr:" + rel), rel, ftype))

build_refs = []  # uid -> fileRef uid, for sources phase
source_build = []
resource_build = []
for fr_uid, rel, ftype in file_refs:
    if is_swift_ref(rel) or is_mm_ref(rel):
        buid = uid("bf:" + rel)
        source_build.append((buid, fr_uid))
    elif is_resource_ref(rel):
        buid = uid("br:" + rel)
        resource_build.append((buid, fr_uid))

# product ref
APP_REL = "%s.app" % PRODUCT_NAME
product_ref_uid = uid("prod:" + APP_REL)

# ---- groups ----
def group_children():
    # Build a tree from file_refs, excluding the top SOURCE_ROOTS grouping.
    group_uids = {}

    def path_uid(p):
        return uid("grp:" + p)

    # main group
    main = uid("grp:root")
    source_root_children = []
    for rel, _, _ft in file_refs:
        parts = rel.split("/")
        # top-level dir (source root) group
        top = parts[0]
        top_key = uid("grp:" + top)
        if top_key not in group_uids:
            group_uids[top_key] = {"name": top, "children": []}
        if len(parts) == 1:
            group_uids[top_key]["children"].append(("ref", uid("fr:" + rel)))
        else:
            # nested dirs
            cur = group_uids[top_key]
            for i in range(1, len(parts) - 1):
                sub = "/".join(parts[: i + 1])
                skey = uid("grp:" + sub)
                if skey not in group_uids:
                    group_uids[skey] = {"name": parts[i], "children": []}
                    cur["children"].append(("group", skey))
                cur = group_uids[skey]
            cur["children"].append(("ref", uid("fr:" + rel)))
    main_children = []
    for key, g in group_uids.items():
        # dedup top groups
        if key in main_children:
            continue
        main_children.append(("group", key))
    return main, main_children, group_uids

MAIN, MAIN_CHILDREN, GROUP_UIDS = group_children()

# ---- configs ----
def build_settings(conf):
    s = {
        "ALWAYS_SEARCH_USER_PATHS": "NO",
        "CLANG_ANALYZER_NONNULL": "YES",
        "CLANG_ENABLE_MODULES": "YES",
        "CLANG_ENABLE_OBJC_ARC": "YES",
        "CLANG_WARN_DOCUMENTATION_COMMENTS": "YES",
        "COPY_PHASE_STRIP": "NO",
        "IPHONEOS_DEPLOYMENT_TARGET": q(DEPLOY_TARGET),
        "MTL_ENABLE_DEBUG_INFO": "INCLUDE_SOURCE",
        "ONLY_ACTIVE_ARCH": "YES" if conf == "Debug" else "NO",
        "SDKROOT": "iphoneos",
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG" if conf == "Debug" else "",
        "SWIFT_OPTIMIZATION_LEVEL": "-Onone" if conf == "Debug" else "-O",
        "SWIFT_VERSION": q(SWIFT_VERSION),
        "TARGETED_DEVICE_FAMILY": "1,2",
        "GCC_PREPROCESSOR_DEFINITIONS": "$(inherited) " + ("DEBUG=1 " if conf == "Debug" else "") + f'$(inherited) "DEBUG=1"' if False else "$(inherited)",
        "ENABLE_STRICT_OBJC_MSGSEND": "YES",
        "GCC_OPTIMIZATION_LEVEL": "0" if conf == "Debug" else "",
    }
    if conf == "Debug":
        s["GCC_PREPROCESSOR_DEFINITIONS"] = '$(inherited) "DEBUG=1"'
    else:
        s.pop("GCC_PREPROCESSOR_DEFINITIONS", None)
        s["ENABLE_NS_ASSERTIONS"] = "NO"
    return s

proj_settings = {
    "CODE_SIGN_ENTITLEMENTS": q(ENTITLEMENTS),
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "SWIFT_OBJC_BRIDGING_HEADER": q(BRIDGING),
    "PRODUCT_BUNDLE_IDENTIFIER": q(BUNDLE_ID),
    "PRODUCT_NAME": q(PRODUCT_NAME),
    "INFOPLIST_KEY_CFBundleDisplayName": q("ChillDog"),
    "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_KEY_UILaunchScreen_Generation": "YES",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone": "UIInterfaceOrientationPortrait",
    "INFOPLIST_KEY_UIFileSharingEnabled": "YES",
    "INFOPLIST_KEY_LSSupportsOpeningDocumentsInPlace": "YES",
    "HEADER_SEARCH_PATHS": '$(inherited) "$(SRCROOT)/Hotd0g" "$(SRCROOT)/WorseQuery"',
    "CODE_SIGN_IDENTITY": '""',
    "CODE_SIGNING_ALLOWED": "NO",
    "CODE_SIGNING_REQUIRED": "NO",
    "MARKETING_VERSION": "1.6",
    "CURRENT_PROJECT_VERSION": "6",
    "INFOPLIST_KEY_CFBundleShortVersionString": "1.6",
    "INFOPLIST_KEY_CFBundleVersion": "6",
}

def all_settings(conf):
    d = dict(build_settings(conf))
    d.update(proj_settings)
    return d

def fmt_dict(d, indent=1):
    lines = ["{"]
    for k in sorted(d.keys()):
        lines.append("\t" * indent + q(k) + " = " + str(d[k]) + ";")
    lines.append("\t" * (indent - 1) + "}")
    return "\n".join(lines)

def fmt_array(arr, indent=1, comment_by_uid=None):
    out = []
    for item in arr:
        if isinstance(item, tuple):
            kind, val = item
            if kind == "ref":
                line = "\t" * indent + val + (" /* file */" if False else "") + ","
            elif kind == "group":
                line = "\t" * indent + val + (" /* group */" if False else "") + ","
            else:
                line = "\t" * indent + val + ","
        else:
            line = "\t" * indent + item + ","
        out.append(line)
    if not arr:
        return "(" + " " + ")"
    return "( \n" + "\n".join(out) + "\n" + "\t" * (indent - 1) + ")"

# ---- objects dict ----
objects = {}  # uid -> block string (bf/fr etc without trailing ;)

# PBXBuildFile
for buid, fr_uid in source_build:
    objects[buid] = "/* PBXBuildFile */ {isa = PBXBuildFile; fileRef = %s /* file */; }" % fr_uid
for buid, fr_uid in resource_build:
    objects[buid] = "/* PBXBuildFile */ {isa = PBXBuildFile; fileRef = %s /* file */; }" % fr_uid

# PBXFileReference
for fr_uid, rel, ftype in file_refs:
    # lastKnownFileType omitted for sourcecode; keep for resources
    if ftype.startswith(("sourcecode", "file.", "image.", "folder.", "text.")):
        t = ftype
    else:
        t = ftype
    objects[fr_uid] = ("/* PBXFileReference */ {isa = PBXFileReference; "
                       + ("lastKnownFileType = %s; " % q(t)) + "name = %s; " % q(os.path.basename(rel))
                       + "path = %s; " % q(rel) + "sourceTree = \"<group>\"; }")
objects[product_ref_uid] = ("/* PBXFileReference */ {isa = PBXFileReference; "
                            "explicitFileType = wrapper.application; "
                            "includeInIndex = 0; path = %s; sourceTree = BUILT_PRODUCTS_DIR; }" % q(APP_REL))

# PBXGroup main
objects[MAIN] = "/* PBXGroup */ {isa = PBXGroup; children = %s; sourceTree = \"<group>\"; }" % fmt_array(MAIN_CHILDREN)
for key, g in GROUP_UIDS.items():
    children = []
    for kind, val in g["children"]:
        if kind == "group":
            # only include nested groups that are real dirs under this group
            children.append(("group", val))
        else:
            children.append(("ref", val))
    name = g["name"]
    objects[key] = "/* PBXGroup */ {isa = PBXGroup; children = %s; name = %s; sourceTree = \"<group>\"; }" % (fmt_array(children), q(name))

products_group_uid = uid("grp:Products")
objects[products_group_uid] = "/* PBXGroup */ {isa = PBXGroup; children = (%s); name = Products; sourceTree = \"<group>\"; }" % (product_ref_uid + ("" if False else ""))
main_children_ref = MAIN_CHILDREN
# Add Products group to main children
objects[MAIN] = ("/* PBXGroup */ {isa = PBXGroup; children = %s; sourceTree = \"<group>\"; }"
                 % fmt_array(MAIN_CHILDREN + [("group", "/**/Products/*")] and MAIN_CHILDREN + [("group", products_group_uid)]))

# PBXSourcesBuildPhase
src_phase_uid = uid("phase:sources")
src_children = [("ref", buid) for buid, _fr in source_build]
objects[src_phase_uid] = "/* PBXSourcesBuildPhase */ {isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = %s; runOnlyForDeploymentPostprocessing = 0; }" % fmt_array(src_children)

# PBXResourcesBuildPhase
res_phase_uid = uid("phase:resources")
res_children = [("ref", buid) for buid, _fr in resource_build]
objects[res_phase_uid] = "/* PBXResourcesBuildPhase */ {isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = %s; runOnlyForDeploymentPostprocessing = 0; }" % fmt_array(res_children)

# PBXFrameworksBuildPhase (empty)
fw_phase_uid = uid("phase:frameworks")
objects[fw_phase_uid] = "/* PBXFrameworksBuildPhase */ {isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = ( ); runOnlyForDeploymentPostprocessing = 0; }"

# target
target_uid = uid("target:ChillDog")
objects[target_uid] = ("/* PBXNativeTarget */ {isa = PBXNativeTarget; "
                       "buildConfigurationList = %s /* Build configuration list for PBXNativeTarget */; "
                       "buildPhases = (%s, %s, %s); "
                       "buildRules = ( ); dependencies = ( ); "
                       "name = %s; productName = %s; "
                       "productReference = %s; productType = \"com.apple.product-type.application\"; }"
                       % (uid("cfglist:target"), src_phase_uid, res_phase_uid, fw_phase_uid, q(PRODUCT_NAME), q(PRODUCT_NAME), product_ref_uid))

# config lists
def cfglist(name_u, d_u, r_u):
    objects[d_u] = "/* XCBuildConfiguration */ {isa = XCBuildConfiguration; buildSettings = %s; name = Debug; }" % fmt_dict(all_settings("Debug"))
    objects[r_u] = "/* XCBuildConfiguration */ {isa = XCBuildConfiguration; buildSettings = %s; name = Release; }" % fmt_dict(all_settings("Release"))
    objects[name_u] = "/* XCConfigurationList */ {isa = XCConfigurationList; buildConfigurations = (%s, %s); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }" % (d_u, r_u)

proj_cfg = uid("projcfg:Debug")
proj_cfg_r = uid("projcfg:Release")
proj_cfg_list = uid("cfglist:project")
# Project-level settings (minimal)
objects[proj_cfg] = "/* XCBuildConfiguration */ {isa = XCBuildConfiguration; buildSettings = { %s } ; name = Debug; }" % fmt_dict(build_settings("Debug"), indent=2).replace("\n", "\n")
objects[proj_cfg_r] = "/* XCBuildConfiguration */ {isa = XCBuildConfiguration; buildSettings = { %s } ; name = Release; }" % fmt_dict(build_settings("Release"), indent=2).replace("\n", "\n")
objects[proj_cfg_list] = "/* XCConfigurationList */ {isa = XCConfigurationList; buildConfigurations = (%s, %s); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }" % (proj_cfg, proj_cfg_r)

# target config list
tgt_cfg_d = uid("tgtcfg:Debug")
tgt_cfg_r = uid("tgtcfg:Release")
tgt_cfg_list = uid("cfglist:target")
cfglist(tgt_cfg_list, tgt_cfg_d, tgt_cfg_r)

# PBXProject
project_uid = uid("obj:project")
main_group_uid = MAIN
objects[project_uid] = ("/* PBXProject */ {isa = PBXProject; "
                        "attributes = { BuildIndependentTargetsInParallel = 1; LastSwiftUpdateCheck = 1600; LastUpgradeCheck = 1600; TargetAttributes = { %s = { CreatedOnToolsVersion = 16.0; }; }; }; "
                        "buildConfigurationList = %s; "
                        "compatibilityVersion = \"Xcode 14.0\"; developmentRegion = en; hasScannedForEncodings = 0; "
                        "knownRegions = (en, Base); mainGroup = %s; "
                        "productRefGroup = %s; projectDirPath = \"\"; projectRoot = \"\"; "
                        "targets = (%s); }"
                        % (target_uid, proj_cfg_list, MAIN, products_group_uid, target_uid))

root_object_uid = project_uid

# ---- serialize ----
lines = []
lines.append("// !$*UTF8*$!")
lines.append("{")
lines.append("\tarchiveVersion = 1;")
lines.append("\tclasses = {")
lines.append("\t};")
lines.append("\tobjectVersion = 54;")
lines.append("\tobjects = {")
# write sections in stable order grouped by kind
for key in sorted(objects.keys()):
    lines.append("\n\t\t%s /* id */ = %s;" % (key, objects[key]))
lines.append("\t};")
lines.append("\trootObject = %s /* Project object */;" % root_object_uid)
lines.append("}")
content = "\n".join(lines) + "\n"

pbxproj_dir = os.path.join(XCPROJ)
os.makedirs(os.path.join(pbxproj_dir, "xcshareddata", "xcschemes"), exist_ok=True)
with open(os.path.join(pbxproj_dir, "project.pbxproj"), "w", encoding="utf-8") as f:
    f.write(content)

# ---- shared scheme ----
scheme = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "%s"
               BuildableName = "%s"
               BlueprintName = "%s"
               ReferencedContainer = "container:ChillDog.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "%s"
            BuildableName = "%s"
            BlueprintName = "%s"
            ReferencedContainer = "container:ChillDog.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "%s"
            BuildableName = "%s"
            BlueprintName = "%s"
            ReferencedContainer = "container:ChillDog.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
""" % (target_uid, q(APP_REL), q(PRODUCT_NAME), target_uid, q(APP_REL), q(PRODUCT_NAME), target_uid, q(APP_REL), q(PRODUCT_NAME))

with open(os.path.join(pbxproj_dir, "xcshareddata", "xcschemes", "ChillDog.xcscheme"), "w", encoding="utf-8") as f:
    f.write(scheme)

print("Wrote project.pbxproj:", os.path.join(pbxproj_dir, "project.pbxproj"))
print("Shared scheme: ChillDog.xcscheme")
print("Buildable references:", len(source_build), "sources,", len(resource_build), "resources")
