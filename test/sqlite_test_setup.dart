import 'dart:ffi';
import 'dart:io';

import 'package:sqlite3/open.dart';

/// Host-side sqlite for unit tests.
///
/// `sqlite3_flutter_libs` bundles the native library into Android/iOS app
/// builds, but plain `flutter test` on a Linux host or CI runner has no
/// bundled library, so tests point the sqlite3 package at the system
/// libsqlite3. App builds are unaffected.
void overrideSqliteForHostTests() {
  if (Platform.isLinux) {
    open.overrideFor(
      OperatingSystem.linux,
      () => DynamicLibrary.open('libsqlite3.so.0'),
    );
  }
}
