import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../data/database/app_database.dart';

enum DbStatus { loading, ready, error }

class DbController extends ChangeNotifier {
  DbStatus _status = DbStatus.loading;
  String? _errorMessage;
  int _version = 0;
  int _tableCount = 0;

  DbStatus get status => _status;
  String? get errorMessage => _errorMessage;
  int get version => _version;
  int get tableCount => _tableCount;

  Future<void> init() async {
    try {
      final Database db = await AppDatabase.instance.database;
      final List<Map<String, Object?>> rows = await db.rawQuery(
        "SELECT COUNT(*) FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata'",
      );
      _tableCount = Sqflite.firstIntValue(rows) ?? 0;
      _version = await db.getVersion();
      _status = DbStatus.ready;
    } catch (e) {
      _status = DbStatus.error;
      _errorMessage = e.toString();
    }
    notifyListeners();
  }
}
