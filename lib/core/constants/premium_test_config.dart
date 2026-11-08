/// Controls the subscription-free Premium override used during testing.
///
/// This remains enabled for internal release builds. Disable it and clean up
/// test-granted profile entitlements before publishing builds to users.
class PremiumTestConfig {
  const PremiumTestConfig._();

  // TODO(release): Disable this and clear test-granted Firestore Premium flags.
  static const bool isEnabled = true;
}
