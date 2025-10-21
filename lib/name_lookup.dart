import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

const String _kDatabaseUrl =
    "https://telerhu-default-rtdb.asia-southeast1.firebasedatabase.app";

class NameLookup {
  NameLookup._private();
  static final NameLookup instance = NameLookup._private();

  final Map<String, String> _cache = {};

  Future<String> getName(String id) async {
    if (id.isEmpty) return id;
    if (_cache.containsKey(id)) return _cache[id]!;

    // If Firebase hasn't been initialized (e.g. during unit tests),
    // avoid calling Firebase.app() which would throw. Return id fallback.
    try {
      // This will throw if no app initialized.
      Firebase.app();
    } catch (_) {
      _cache[id] = id;
      return id;
    }

    final db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: _kDatabaseUrl,
    );

    try {
      // 1) /users/{id}
      try {
        final uSnap = await db.ref().child('users').child(id).get();
        if (uSnap.exists && uSnap.value is Map) {
          final uMap = Map<String, dynamic>.from(uSnap.value as Map);
          final fullname = (uMap['fullname'] ?? '').toString().trim();
          if (fullname.isNotEmpty) {
            _cache[id] = fullname;
            return fullname;
          }
          final fn = (uMap['firstname'] ?? '').toString().trim();
          final ln = (uMap['lastname'] ?? '').toString().trim();
          if (fn.isNotEmpty || ln.isNotEmpty) {
            final name = [fn, ln].where((s) => s.isNotEmpty).join(' ');
            _cache[id] = name;
            return name;
          }
        }
      } catch (_) {}

      // 2) /submissions/{id}
      try {
        final sSnap = await db.ref().child('submissions').child(id).get();
        if (sSnap.exists && sSnap.value is Map) {
          final sMap = Map<String, dynamic>.from(sSnap.value as Map);
          final fullname = (sMap['fullname'] ?? '').toString().trim();
          if (fullname.isNotEmpty) {
            _cache[id] = fullname;
            return fullname;
          }
          final fn = (sMap['firstname'] ?? '').toString().trim();
          final ln = (sMap['lastname'] ?? '').toString().trim();
          if (fn.isNotEmpty || ln.isNotEmpty) {
            final name = [fn, ln].where((s) => s.isNotEmpty).join(' ');
            _cache[id] = name;
            return name;
          }
        }
      } catch (_) {}
    } catch (e) {
      // ignore
    }

    _cache[id] = id;
    return id;
  }

  /// Test helper: set a cached name for an id.
  /// Use in tests to avoid needing Firebase.
  void setName(String id, String name) {
    if (id.isEmpty) return;
    _cache[id] = name;
  }

  /// Clear the internal cache (useful for tests).
  void clearCache() {
    _cache.clear();
  }
}
