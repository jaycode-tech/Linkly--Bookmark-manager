import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void initPlatformDatabase() {
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}
