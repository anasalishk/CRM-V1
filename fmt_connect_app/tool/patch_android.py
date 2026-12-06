"""Patch the `flutter create`-generated Android project for FMT Connect.

Run from fmt_connect_app/ after `flutter create --platforms android .`:
  - INTERNET permission (release builds don't get it by default)
  - app label "FMT Connect"
  - <queries> so url_launcher can open https / tel / mailto / maps on
    Android 11+, and image_picker can find a camera app
"""
import pathlib
import re
import sys

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
if not manifest.exists():
    sys.exit("AndroidManifest.xml not found - run `flutter create` first")

xml = manifest.read_text()

if "android.permission.INTERNET" not in xml:
    xml = re.sub(
        r"(<manifest[^>]*>)",
        r'\1\n    <uses-permission android:name="android.permission.INTERNET"/>',
        xml,
        count=1,
    )

xml = re.sub(r'android:label="[^"]*"', 'android:label="FMT Connect"', xml, count=1)

queries = """
    <queries>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="http" />
        </intent>
        <intent>
            <action android:name="android.intent.action.DIAL" />
            <data android:scheme="tel" />
        </intent>
        <intent>
            <action android:name="android.intent.action.SENDTO" />
            <data android:scheme="mailto" />
        </intent>
        <intent>
            <action android:name="android.media.action.IMAGE_CAPTURE" />
        </intent>
        <intent>
            <action android:name="android.intent.action.PROCESS_TEXT" />
            <data android:mimeType="text/plain" />
        </intent>
    </queries>
"""
if "<queries>" not in xml:
    xml = xml.replace("</manifest>", queries + "</manifest>")
else:
    # Flutter's template already has a <queries> block — add ours inside it.
    inner = queries.strip()[len("<queries>"):-len("</queries>")]
    xml = xml.replace("<queries>", "<queries>" + inner, 1)

manifest.write_text(xml)
print("Patched", manifest)

# Android lint (lintVital*) crashes on some plugin sources with recent AGP
# ("Unexpected failure during lint analysis"). It's only a release-time
# lint check, so switch those tasks off for every module.
LINT_SNIPPET = """
// Added by tool/patch_android.py — skip crashing release lint checks.
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) {
            enabled = false
        }
    }
}
"""
for root_gradle in (pathlib.Path("android/build.gradle.kts"), pathlib.Path("android/build.gradle")):
    if root_gradle.exists():
        text = root_gradle.read_text()
        if "lintVital" not in text:
            root_gradle.write_text(text + LINT_SNIPPET)
            print("Patched", root_gradle)
        break
