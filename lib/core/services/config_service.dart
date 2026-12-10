import 'package:gutgood/core/constants/api_constants.dart';

abstract class ConfigService {
  String get appName;
  String get aboutUsUrl;
  String get privacyPolicyUrl;
  String get termsConditionUrl;
  String get email;
  String get iosAppId;
  String get magicLinkUrl;
  String get googleServerClientId;
}

class ConfigServiceImpl implements ConfigService {
  @override
  String get appName => 'GutGood';
  // TODO(release): Update these URLs and email on production release.
  @override
  String get aboutUsUrl => 'https://macymind.com';
  @override
  String get privacyPolicyUrl => 'https://macymind.com';
  @override
  String get termsConditionUrl => 'https://macymind.com';
  @override
  String get email => 'info@macymind.com';
  @override
  String get iosAppId => '6791954813';
  @override
  String get magicLinkUrl => ApiConstants.magicLinkUrl;
  @override
  String get googleServerClientId => ApiConstants.googleServerClientId;
}
