import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the Quicksand SIL Open Font License to the app's licence page.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Quicksand'], text);
  });
}
