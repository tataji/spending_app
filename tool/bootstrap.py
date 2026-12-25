#!/usr/bin/env python3
"""Generate native Flutter wrappers without overwriting the application source."""
from pathlib import Path
import re, shutil, subprocess, tempfile

root = Path(__file__).resolve().parents[1]
flutter = shutil.which("flutter")
if not flutter:
    raise SystemExit("Flutter SDK is not on PATH. Install Flutter 3.50+ first.")
with tempfile.TemporaryDirectory() as td:
    scaffold = Path(td) / "spendmind_ai"
    subprocess.run([flutter, "create", "--no-pub", "--platforms=android,ios",
                    "--org", "com.spendmind", "--project-name", "spendmind_ai", str(scaffold)], check=True)
    for folder in ("android", "ios"):
        dst = root / folder
        if not dst.exists():
            shutil.copytree(scaffold / folder, dst)
        else:
            print(f"Keeping existing {folder} wrapper")
manifest = root/"android/app/src/main/AndroidManifest.xml"
s=manifest.read_text()
for permission in ("INTERNET","USE_BIOMETRIC"):
    if f"android.permission.{permission}" not in s:
        s=s.replace("<application",f'<uses-permission android:name="android.permission.{permission}" />\n    <application',1)
s=re.sub(r'android:label="[^"]+"','android:label="SpendMind AI"',s,count=1)
if "android:allowBackup" not in s:
    s=s.replace("<application","<application\n        android:allowBackup=\"false\"\n        android:usesCleartextTraffic=\"false\"",1)
manifest.write_text(s)
gradle = root/"android/app/build.gradle.kts"
if gradle.exists():
    s=gradle.read_text()
    s=re.sub(r'minSdk\s*=\s*(?:flutter.minSdkVersion|\d+)',"minSdk = 30",s)
    gradle.write_text(s)
else:
    gradle=root/"android/app/build.gradle"
    s=gradle.read_text()
    s=re.sub(r'minSdkVersion\s+(?:flutter.minSdkVersion|\d+)',"minSdkVersion 30",s)
    gradle.write_text(s)
for activity in (root/"android/app/src/main").rglob("MainActivity.kt"):
    activity.write_text(activity.read_text().replace("io.flutter.embedding.android.FlutterActivity","io.flutter.embedding.android.FlutterFragmentActivity").replace(" : FlutterActivity()", " : FlutterFragmentActivity()"))
rules=root/"android/app/proguard-rules.pro"
if not rules.exists(): rules.write_text("-keep class net.sqlcipher.** { *; }\n")
for project in (root/"ios").rglob("project.pbxproj"):
    s=re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;', "IPHONEOS_DEPLOYMENT_TARGET = 15.0;", project.read_text())
    project.write_text(s)
# Add Face ID permission text; OAuth callback URL is developer-specific.
import plistlib
info=root/"ios/Runner/Info.plist"
with info.open("rb") as f: plist=plistlib.load(f)
plist["NSFaceIDUsageDescription"]="Unlock your private SpendMind financial ledger."
plist["CFBundleDisplayName"]="SpendMind AI"
with info.open("wb") as f: plistlib.dump(plist,f,sort_keys=False)
podfile=root/"ios/Podfile"
if not podfile.exists():
    podfile.write_text("""platform :ios, '15.0'
ENV['COCOAPODS_DISABLE_STATS'] = 'true'
project 'Runner', {'Debug' => :debug, 'Profile' => :release, 'Release' => :release}
def flutter_root
  generated_xcode_build_settings_path = File.expand_path(File.join('..', 'Flutter', 'Generated.xcconfig'), __FILE__)
  File.foreach(generated_xcode_build_settings_path) do |line|
    matches = line.match(/FLUTTER_ROOT=(.*)/)
    return matches[1].strip if matches
  end
  raise "FLUTTER_ROOT not set; run flutter pub get"
end
require File.expand_path(File.join('packages', 'flutter_tools', 'bin', 'podhelper'), flutter_root)
flutter_ios_podfile_setup
target 'Runner' do
  use_frameworks! :linkage => :static
  flutter_install_all_ios_pods File.dirname(File.realpath(__FILE__))
end
post_install do |installer|
  installer.pods_project.targets.each do |target|
    flutter_additional_ios_build_settings(target)
  end
end
""")
else:
    s=podfile.read_text()
    s=re.sub(r"(?m)^\s*#?\s*platform :ios, '[^']+'","platform :ios, '15.0'",s)
    if "use_frameworks!" in s: s=re.sub(r"use_frameworks![^\n]*","use_frameworks! :linkage => :static",s)
    else: s=s.replace("target 'Runner' do","target 'Runner' do\n  use_frameworks! :linkage => :static",1)
    podfile.write_text(s)
print("Native wrappers ready. Run flutter pub get, flutter analyze, flutter test, then flutter run on an ARM64 device.")
