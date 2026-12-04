import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pantrypal/data/settings_repo.dart';
import 'package:pantrypal/models/reminder_settings.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a permission request remains remembered after settings changes and reload', () async {
    final settings = SettingsRepo();
    expect(await settings.loadNotificationPermissionRequested(), isFalse);
    // Both accepting and declining complete the request. Neither should prompt
    // again when the app restarts, even if onboarding has not been completed.
    await settings.saveNotificationPermissionRequested();
    await settings.save(const ReminderSettings(leadDays: 3, hour: 10));
    expect(await SettingsRepo().loadNotificationPermissionRequested(), isTrue);
    expect(await SettingsRepo().loadIntroSeen(), isFalse);
  });

  test('existing users who completed onboarding are not prompted after upgrading', () async {
    SharedPreferences.setMockInitialValues({'intro_seen': true});
    expect(await SettingsRepo().loadNotificationPermissionRequested(), isTrue);
  });
}
