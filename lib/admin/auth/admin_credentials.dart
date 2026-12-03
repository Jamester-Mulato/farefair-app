/// Embedded administrator accounts for the prototype.
///
/// Passwords are stored only as salted, iterated SHA-256 digests; the plain
/// text exists in README.md and in the opt-in demo panel. Verification runs
/// in-process (see admin_sha256.dart).
///
/// DEMO ONLY. Client-side credentials are a convenience for this prototype,
/// not a security boundary. Production must verify on a server with Argon2id
/// or bcrypt and mint a real session.
library;

class PasswordRecord {
  const PasswordRecord({
    required this.salt,
    required this.hash,
    this.iterations = 25000,
  });

  final String salt;
  final String hash;
  final int iterations;
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.name,
    required this.username,
    required this.email,
    required this.role,
    required this.title,
    required this.scope,
    required this.password,
  });

  final String id;
  final String name;
  final String username;
  final String email;
  final AdminRole role;
  final String title;
  final List<String> scope;
  final PasswordRecord password;

  String get initials {
    final parts = name.split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return '??';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  /// Public projection used by the UI (never exposes the password record).
  Map<String, Object?> toPublicJson() => <String, Object?>{
        'id': id,
        'name': name,
        'username': username,
        'email': email,
        'role': role.name,
        'title': title,
        'scope': scope,
      };
}

enum AdminRole {
  superAdmin,
  cityAdmin,
  analyst;

  String get label => switch (this) {
        AdminRole.superAdmin => 'Administrator',
        AdminRole.cityAdmin => 'City administrator',
        AdminRole.analyst => 'Data analyst',
      };

  String get short => switch (this) {
        AdminRole.superAdmin => 'Admin',
        AdminRole.cityAdmin => 'City admin',
        AdminRole.analyst => 'Analyst',
      };

  String get description => switch (this) {
        AdminRole.superAdmin =>
          'Full access to every city dataset, fare matrix, audit trail and console setting.',
        AdminRole.cityAdmin =>
          'Edits fare matrices and dataset details for assigned cities only.',
        AdminRole.analyst => 'Read-only access to datasets and trip records, with CSV exports.',
      };
}

enum AdminAction {
  cityEdit,
  fareEdit,
  cityActivate,
  settingsView,
  settingsReset,
  accountsView,
  auditView,
  export,
  view,
}

class AdminAuth {
  const AdminAuth._();

  static const List<AdminUser> users = <AdminUser>[
    AdminUser(
      id: 'usr_jamester',
      name: 'Jamester Mulato',
      username: 'jamester.mulato',
      email: 'jamester.mulato@farefair.gov.ph',
      role: AdminRole.superAdmin,
      title: 'Transport Administrator',
      scope: <String>[
        'cabadbaran',
        'davao',
        'cagayan_de_oro',
        'general_santos',
        'zamboanga',
        'butuan',
        'iligan',
        'tagum',
      ],
      password: PasswordRecord(
        salt: '4d34df687338ade1ac70c5f5b0326521',
        hash: '1953f377fb88ff4bfbe347be4e4105a9bc054abcd1672b3934c381aa01a4f12e',
      ),
    ),
    AdminUser(
      id: 'usr_sam',
      name: 'Sam Yangao',
      username: 'sam.yangao',
      email: 'sam.yangao@farefair.gov.ph',
      role: AdminRole.cityAdmin,
      title: 'City Data Steward',
      scope: <String>['cabadbaran', 'butuan'],
      password: PasswordRecord(
        salt: '13276e83980334b607b993f454639624',
        hash: 'cd9c9fd45e9e40491d4f9fdd007554ce92762b1ccab01bb7ec979c6be6ec2b81',
      ),
    ),
    AdminUser(
      id: 'usr_aira',
      name: 'Aira Sandigan',
      username: 'aira.sandigan',
      email: 'aira.sandigan@farefair.gov.ph',
      role: AdminRole.analyst,
      title: 'Fare Data Analyst',
      scope: <String>[
        'cabadbaran',
        'davao',
        'cagayan_de_oro',
        'general_santos',
        'zamboanga',
        'butuan',
        'iligan',
        'tagum',
      ],
      password: PasswordRecord(
        salt: '2a3ae3f3649f0e46f8e8ce4758f0b01a',
        hash: '7e72fa6685dbc829b72731643b18ba65e276a885a5b39abacdf57668602a3a18',
      ),
    ),
  ];

  /// Used to keep failed-login timing roughly constant for unknown usernames.
  static const PasswordRecord dummyPassword = PasswordRecord(
    salt: '0000000000000000f00dfeedc0ffee00',
    hash: '0000000000000000000000000000000000000000000000000000000000000000',
  );

  static AdminUser? findUser(String login) {
    final needle = login.trim().toLowerCase();
    if (needle.isEmpty) return null;
    for (final user in users) {
      if (user.username == needle || user.email.toLowerCase() == needle) return user;
    }
    return null;
  }

  static bool can(AdminUser? user, AdminAction action, {String? cityId}) {
    if (user == null) return false;
    switch (action) {
      case AdminAction.cityEdit:
      case AdminAction.fareEdit:
        if (user.role == AdminRole.superAdmin) return true;
        if (user.role != AdminRole.cityAdmin) return false;
        return cityId != null && user.scope.contains(cityId);
      case AdminAction.cityActivate:
      case AdminAction.settingsView:
      case AdminAction.settingsReset:
      case AdminAction.accountsView:
        return user.role == AdminRole.superAdmin;
      case AdminAction.auditView:
        return user.role == AdminRole.superAdmin || user.role == AdminRole.cityAdmin;
      case AdminAction.export:
      case AdminAction.view:
        return true;
    }
  }

  static bool inScope(AdminUser? user, String cityId) {
    if (user == null) return false;
    return user.role == AdminRole.superAdmin || user.scope.contains(cityId);
  }

  static String scopeLabel(AdminUser user, int totalCities) {
    switch (user.role) {
      case AdminRole.superAdmin:
        return 'All $totalCities cities';
      case AdminRole.analyst:
        return 'Read-only · network-wide';
      case AdminRole.cityAdmin:
        return '${user.scope.length} cities in scope';
    }
  }
}
