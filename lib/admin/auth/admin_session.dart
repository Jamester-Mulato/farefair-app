import '../platform/admin_storage.dart';
import 'admin_credentials.dart';

class AdminSession {
  AdminSession({
    required this.userId,
    required this.issuedAt,
    required this.lastActiveAt,
    required this.expiresAt,
  });

  final String userId;
  final DateTime issuedAt;
  DateTime lastActiveAt;
  DateTime expiresAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'userId': userId,
        'issuedAt': issuedAt.millisecondsSinceEpoch,
        'lastActiveAt': lastActiveAt.millisecondsSinceEpoch,
        'expiresAt': expiresAt.millisecondsSinceEpoch,
      };

  static AdminSession? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final userId = json['userId'];
    final issued = _epoch(json['issuedAt']);
    final last = _epoch(json['lastActiveAt']);
    final expires = _epoch(json['expiresAt']);
    if (userId is! String || issued == null || last == null || expires == null) return null;
    return AdminSession(
      userId: userId,
      issuedAt: issued,
      lastActiveAt: last,
      expiresAt: expires,
    );
  }

  static DateTime? _epoch(Object? value) {
    final ms = value is num ? value.toInt() : int.tryParse('$value');
    if (ms == null || ms <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }
}

class AdminSessionManager {
  const AdminSessionManager._();

  static const Duration idleTimeout = Duration(minutes: 30);
  static const Duration maxSession = Duration(hours: 8);

  static AdminSession issue(AdminUser user, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final session = AdminSession(
      userId: user.id,
      issuedAt: at,
      lastActiveAt: at,
      expiresAt: at.add(idleTimeout),
    );
    AdminStorage.writeJson(AdminKeys.session, session.toJson(), session: true);
    return session;
  }

  static AdminSession? restore({DateTime? now}) {
    final saved = AdminSession.fromJson(
      AdminStorage.readMap(AdminKeys.session, session: true),
    );
    if (saved == null) return null;
    final at = now ?? DateTime.now();
    final known = AdminAuth.users.any((user) => user.id == saved.userId);
    if (!known || isExpired(saved, now: at)) {
      clear();
      return null;
    }
    return saved;
  }

  static bool isExpired(AdminSession session, {DateTime? now}) {
    final at = now ?? DateTime.now();
    return !at.isBefore(session.expiresAt) ||
        at.difference(session.lastActiveAt) >= idleTimeout ||
        at.difference(session.issuedAt) >= maxSession;
  }

  /// Extends the idle window, at most once every 30 seconds.
  static void touch(AdminSession session, {DateTime? now}) {
    final at = now ?? DateTime.now();
    if (at.difference(session.lastActiveAt) < const Duration(seconds: 30)) return;
    session.lastActiveAt = at;
    final byIdle = at.add(idleTimeout);
    final byMax = session.issuedAt.add(maxSession);
    session.expiresAt = byIdle.isBefore(byMax) ? byIdle : byMax;
    AdminStorage.writeJson(AdminKeys.session, session.toJson(), session: true);
  }

  static void clear() {
    AdminStorage.remove(AdminKeys.session, session: true);
  }
}

class AdminLockout {
  const AdminLockout({this.count = 0, this.until});

  final int count;
  final DateTime? until;

  static const int maxAttempts = 5;
  static const Duration duration = Duration(seconds: 60);

  bool get isActive => until != null && DateTime.now().isBefore(until!);

  int get remainingSeconds {
    if (until == null) return 0;
    final ms = until!.difference(DateTime.now()).inMilliseconds;
    if (ms <= 0) return 0;
    return (ms / 1000).ceil();
  }

  static AdminLockout read() {
    final json = AdminStorage.readMap(AdminKeys.lockout);
    if (json == null) return const AdminLockout();
    final count = json['count'] is num ? (json['count'] as num).toInt() : 0;
    final untilMs = json['until'] is num ? (json['until'] as num).toInt() : 0;
    return AdminLockout(
      count: count,
      until: untilMs > 0 ? DateTime.fromMillisecondsSinceEpoch(untilMs) : null,
    );
  }

  static void write(AdminLockout lockout) {
    if (lockout.count == 0 && lockout.until == null) {
      AdminStorage.remove(AdminKeys.lockout);
      return;
    }
    AdminStorage.writeJson(AdminKeys.lockout, <String, Object?>{
      'count': lockout.count,
      'until': lockout.until?.millisecondsSinceEpoch ?? 0,
    });
  }

  static void clear() => AdminStorage.remove(AdminKeys.lockout);
}
