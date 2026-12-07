# Android device smoke test

Build with Flutter 3.44.0, Java 21, Android SDK 36, build-tools 35.0.0,
NDK 28.2.13676358, and CMake 3.22.1. Native plugins also use SDK platforms
34 and 35. Use a full JDK (including `javac`), not only a Java runtime:

```sh
flutter pub get --enforce-lockfile
flutter build apk --debug --no-pub
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -n app.pantrypal/.MainActivity
```

Use a test device or emulator with Android 7.0/API 24 or newer. Include a
current Android version for notification permissions, plus a physical device
for camera tests. A debug APK is for testing, not store distribution.
Record the commit, device, Android version, language, and pass/fail notes.

- **First launch and manual entry:** complete or skip the intro; add Milk (1 L)
  with tomorrow's expiry. Try an empty name and zero quantity; correct them
  without losing entered data. Verify saving without a date is allowed.
- **Scanning:** scan a known barcode, an unknown barcode, and a date label.
  Compare the product and date to the packaging and correct them. Deny camera
  access and verify manual entry remains usable. Repeat using a gallery photo.
  Receipt import additionally needs a configured, reachable AI proxy; record it
  as untested when no proxy is configured. Never put API credentials in the APK.
- **Notifications:** allow notifications on Android 13+, then choose the reminder
  lead time and hour in Settings. Add an expiry date whose reminder falls in the
  future. Check delivery with the app in the
  background and that tapping opens Recipes. Repeat after reboot; also deny
  permission and verify the app still works. Inexact scheduling may be delayed
  by Android battery management; record actual delivery times.
- **Persistence and recipes:** add a shopping item, save a recipe, then force
  stop and reopen. Check quantities, dates, preferences, and shopping state.
  Cook a recipe and confirm only the selected amounts are deducted. Restart
  again and verify the deductions persist.
- **Backup/restore:** export to the system file picker/share sheet. Change the
  pantry, then import with Merge and Replace, including an item with the same
  name/date already present. Verify pantry amounts, shopping items, and remembered
  products. Cancel import and try invalid JSON; neither should change data.
- **Accessibility:** use TalkBack to navigate Pantry → Recipes → Shopping,
  activate labelled controls, add an item, and remove/Undo a shopping item.
  Repeat at the largest font/display size, in landscape, and in light/dark mode.
  Verify controls remain reachable, focus order is logical, and labels are read
  once. Ask users of different ages to add a grocery and choose a ready recipe
  without coaching; record where they hesitate.
- **Home-screen widget:** add it, confirm pantry changes appear, and use its
  “used one” action with the app closed. Reopen and verify the quantity changed
  exactly once.

Capture failures with reproduction steps and a screenshot or filtered device
log; avoid sharing receipt images, pantry backups, or credentials in public logs.
These checks require device execution; a successful APK build does not mark them
as passed. iOS equivalents require macOS/Xcode and a physical iPhone for scanning
and VoiceOver testing.

## Automated emulator checks

The `android-smoke` GitHub Actions job runs against the debug APK on an
accelerated Android 14/API 34 emulator. It checks first launch with notifications
denied, manual entry, tab navigation, SQLite persistence after an app process
restart, native backup sharing and file selection, Merge/Replace restoration,
notification permission grant and alarm registration, and 320dp layouts at
200% text size. Screenshots, UI hierarchy, logs, and passed checks are uploaded
as `pantrypal-android-smoke` for seven days.

To reproduce on a **disposable** emulator with an English system language:

```sh
python3 tools/android_smoke.py --serial emulator-5554 \
  --apk build/app/outputs/flutter-apk/app-debug.apk
```

This command clears PantryPal data and changes display/font settings on that
emulator. It refuses physical devices. Use an emulator with hardware acceleration;
software CPU emulation can suffer Android service crashes and installation
stalls. The script uses `adb install --no-streaming` to avoid slow streamed APK
installation on emulators.

Alarm registration does not prove eventual notification delivery. The manual
checks above still cover delivery timing, reboot behavior, physical cameras,
TalkBack interaction, and sharing a backup to an external destination.

For harness-only changes, manually dispatch **Flutter checks** with `apk_run_id`
set to a run containing a successful `android-debug` artifact built from the
same application code. This skips rebuilding that APK. Leave the input empty
for application changes; regular pushes always build a fresh APK.

Notification permission is requested once during startup. Declining it must
not cause another prompt on each restart. To change the choice later, use
Android's system notification settings for PantryPal, then reopen the app.

## iOS simulator validation

The **iOS simulator checks** GitHub workflow builds the app and widget on a macOS
Intel runner, then runs native XCUITest flows on a new iPhone SE simulator. It
covers first launch, declining notification permission, manual pantry entry,
Pantry/Recipes/Shopping navigation, persistence after terminating and relaunching
the app, and navigation/Settings at the largest accessibility text size. The
simulator is deleted after the job. Screenshots, build/test logs, and the Xcode
result bundle are retained for seven days in `pantrypal-ios-simulator`.

On a Mac with Xcode and CocoaPods, run `flutter pub get`, then
`flutter build ios --simulator --debug`. Run `ruby tools/prepare_ios_ui_tests.rb`
to attach the checked-in native tests to the Runner scheme. This modifies the
local Xcode project and scheme; these generated test-target changes are not
needed in production. Use a **new disposable simulator** when running the
`RunnerUITests` tests: they expect fresh onboarding and leave a Milk pantry item.
The CI workflow shows the exact `xcodebuild test` command. Use Intel simulators
for the currently pinned ML Kit native libraries.

The camera permission message explains what scanning does and offers manual
entry as an alternative. The photo permission message describes reading only a
photo the user chooses. iOS supplies the notification permission dialog text;
there is no custom notification usage-description key. The onboarding reminder
page explains the purpose of expiry reminders. To change a declined permission,
use iOS Settings → Notifications → PantryPal.

Before an iOS release, also test on a physical iPhone: camera scanning and photo
selection (allow and deny), actual reminder delivery, VoiceOver reading/focus
order, backup share/import, and widget updates. Simulator builds do not validate
App Store signing, provisioning, or physical camera behavior.

CI uses `build-for-testing` followed by `test-without-building`, so the app,
widget and UI test bundle are compiled together once. The interaction step has
a separate timeout and reports its own failures. To summarize retained evidence
from an earlier run without building again, dispatch **iOS simulator checks**
with `diagnostic_run_id` set to that run's ID. This reads only that run's artifact;
it does not count as a simulator validation pass.
