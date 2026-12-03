import 'package:flutter/material.dart';

import '../admin_scope.dart';
import '../auth/admin_credentials.dart';
import '../auth/admin_session.dart';
import '../data/admin_data_source.dart';
import '../data/admin_store.dart';
import '../theme/admin_theme.dart';
import '../widgets/admin_ui.dart';
import '../../services/sync_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? _activeCityChoice;
  late final TextEditingController _serverController =
      TextEditingController(text: SyncService.instance.serverUrl);
  bool _serverBusy = false;
  String? _serverNote;

  @override
  void dispose() {
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _saveServer() async {
    setState(() {
      _serverBusy = true;
      _serverNote = null;
    });
    try {
      final String url = await SyncService.instance.setServer(_serverController.text);
      if (!mounted) return;
      setState(() {
        _serverController.text = url;
        _serverNote = 'Saved. The next sync will use $url.';
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _serverNote = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _serverNote = 'Could not save: $error');
    } finally {
      if (mounted) setState(() => _serverBusy = false);
    }
  }

  Future<void> _resetServer() async {
    setState(() {
      _serverBusy = true;
      _serverNote = null;
    });
    try {
      final String url = await SyncService.instance.resetServer();
      if (!mounted) return;
      setState(() {
        _serverController.text = url;
        _serverNote = 'Back to the address compiled into this build.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _serverNote = 'Could not reset: $error');
    } finally {
      if (mounted) setState(() => _serverBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    final data = store.data;
    if (data == null) return const AdminLoading();
    if (!store.can(AdminAction.settingsView)) {
      return const AdminCard(
        child: AdminEmptyState(
          icon: AdminIcons.gear,
          title: 'Settings unavailable',
          message: 'Only administrators can open workspace configuration.',
        ),
      );
    }

    final user = store.user;
    if (user == null) return const SizedBox.shrink();

    final cities = data.cities.values.toList(growable: false);
    final vehicles = cities.fold<int>(0, (sum, city) => sum + city.vehicles.length);
    final ordinances = data.ordinanceViews.length;
    final session = store.session;
    final active = store.activeCity;
    final activeId = store.activeCityId;
    final choice = _activeCityChoice ?? activeId ?? '';
    final overrides = store.overrideCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const AdminPageHead(
          title: 'Workspace configuration',
          subtitle:
              'Dataset source, seeded accounts and the browser-local working state.',
          actions: <Widget>[
            AdminPill('Admin only', icon: AdminIcons.gear),
          ],
        ),
        AdminTwoColumn(
          first: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AdminCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AdminCardHead(
                      title: 'Dataset source',
                      subtitle: 'Where the console reads city data',
                      trailing: OutlinedButton(
                        onPressed: store.loading ? null : store.reloadData,
                        style: adminSmallButtonStyle,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(AdminIcons.refresh, size: 14),
                            const SizedBox(width: 5),
                            Text(store.loading ? 'Loading…' : 'Reload'),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20).copyWith(top: 18, bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                            decoration: BoxDecoration(
                              color: AdminColors.surface2,
                              border: Border.all(color: AdminColors.line),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                AdminPill(
                                  data.source.isLive ? 'Live datasets' : 'Bundled data',
                                  kind: data.source.isLive
                                      ? AdminPillKind.live
                                      : AdminPillKind.snapshot,
                                  dot: true,
                                ),
                                Text.rich(
                                  TextSpan(
                                    children: <InlineSpan>[
                                      const TextSpan(text: 'Reading '),
                                      TextSpan(
                                        text: data.source.base,
                                        style: AdminText.mono,
                                      ),
                                      const TextSpan(
                                        text: ' from the bundled app assets.',
                                      ),
                                    ],
                                  ),
                                  style: const TextStyle(
                                    fontSize: 11.9,
                                    color: AdminColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (data.source.error != null) ...<Widget>[
                            const SizedBox(height: 12),
                            AdminNotice(
                              tone: AdminTone.info,
                              text: 'Fetch note: ${data.source.error}',
                            ),
                          ],
                          const SizedBox(height: 14),
                          AdminDetailGrid(
                            items: <AdminDetailItem>[
                              AdminDetailItem('City datasets', Text('${cities.length}')),
                              AdminDetailItem('Vehicles', Text('$vehicles')),
                              AdminDetailItem('Ordinance records', Text('$ordinances')),
                              AdminDetailItem('Trip records', Text('${store.trips.length}')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AdminCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text(
                      'Server connection',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Where saved trips go up and fare seeds come down. Changing this '
                      'takes effect on the next sync — no reinstall.',
                      style: TextStyle(fontSize: 12.3, color: AdminColors.muted),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _serverController,
                      enabled: !_serverBusy,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      style: AdminText.mono.copyWith(fontSize: 12.5),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'API base URL',
                        hintText: 'https://api.example.com',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        FilledButton(
                          onPressed: _serverBusy ? null : _saveServer,
                          child: Text(_serverBusy ? 'Checking…' : 'Save and test'),
                        ),
                        OutlinedButton(
                          onPressed: _serverBusy ? null : _resetServer,
                          child: const Text('Use build default'),
                        ),
                        AdminPill(
                          SyncService.instance.pendingCount == 0
                              ? 'Queue empty'
                              : '${SyncService.instance.pendingCount} trip(s) queued',
                          dot: true,
                          kind: SyncService.instance.pendingCount == 0
                              ? AdminPillKind.live
                              : AdminPillKind.snapshot,
                        ),
                      ],
                    ),
                    if (_serverNote != null) ...<Widget>[
                      const SizedBox(height: 12),
                      AdminNotice(tone: AdminTone.info, text: _serverNote!),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AdminCard(
                clip: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AdminCardHead(
                      title: 'Seeded accounts',
                      subtitle:
                          '${AdminAuth.users.length} people · SHA-256 · 25,000 rounds · per-user salt',
                      trailing: const AdminBadge('Embedded'),
                    ),
                    AdminDataTable(
                      minWidth: 720,
                      columns: const <AdminColumn>[
                        AdminColumn('Person', flex: 3),
                        AdminColumn('Username', width: 152),
                        AdminColumn('Role', width: 132),
                        AdminColumn('Scope', width: 172),
                      ],
                      rows: <List<Widget?>>[
                        for (final account in AdminAuth.users)
                          <Widget?>[
                            AdminPrimaryCell(account.name, subtitle: account.email),
                            Text(
                              account.username,
                              style: AdminText.mono.copyWith(fontSize: 12),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: AdminBadge(
                                account.role.short,
                                tone: account.role == AdminRole.superAdmin
                                    ? AdminTone.ok
                                    : account.role == AdminRole.cityAdmin
                                        ? AdminTone.info
                                        : AdminTone.neutral,
                              ),
                            ),
                            Text(
                              account.role == AdminRole.superAdmin
                                  ? 'All cities'
                                  : account.role == AdminRole.analyst
                                      ? 'Read-only · all cities'
                                      : '${account.scope.length} cities',
                            ),
                          ],
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      child: Text(
                        'Passwords are only stored as salted, iterated SHA-256 digests. This static prototype verifies them in the browser; production must verify on a server with Argon2id or bcrypt.',
                        style: const TextStyle(
                          fontSize: 10.7,
                          height: 1.5,
                          color: AdminColors.muted2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AdminCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text(
                      'Local workspace',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$overrides fare override${overrides == 1 ? '' : 's'} · '
                      '${store.audit.length} audit event${store.audit.length == 1 ? '' : 's'} stored in this browser.',
                      style: const TextStyle(fontSize: 12.3, color: AdminColors.muted),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: () => _resetFares(context, store, overrides),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(AdminIcons.refresh, size: 16),
                          SizedBox(width: 6),
                          Text('Reset fare overrides'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => _clearAudit(context, store),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(AdminIcons.trash, size: 16),
                          SizedBox(width: 6),
                          Text('Clear audit log'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => _resetWorkspace(context, store),
                      style: adminDangerButtonStyle(),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(AdminIcons.alert, size: 16),
                          SizedBox(width: 6),
                          Text('Reset workspace'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          second: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AdminCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text(
                      'Live dataset',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'The city the passenger app opens by default. This rewrites the local active-city setting.',
                      style: TextStyle(
                        fontSize: 12.3,
                        height: 1.5,
                        color: AdminColors.muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: AdminSelect(
                            value: choice,
                            ariaLabel: 'Active city dataset',
                            items: <(String, String)>[
                              for (final city in store.sortedCities)
                                (city.id, city.displayName),
                            ],
                            onChanged: (value) =>
                                setState(() => _activeCityChoice = value),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: choice.isEmpty
                              ? null
                              : () => store.setActiveCity(choice),
                          style: adminSmallButtonStyle,
                          child: const Text('Apply'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Current: ${active?.displayName ?? '—'}',
                      style: const TextStyle(fontSize: 10.7, color: AdminColors.muted2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AdminCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        AdminAvatar(user.initials, size: 46, fontSize: 13.1),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                user.name,
                                style: const TextStyle(
                                  fontSize: 14.7,
                                  fontWeight: FontWeight.w600,
                                  color: AdminColors.ink,
                                ),
                              ),
                              Text(
                                '${user.title} · ${user.role.short}',
                                style: const TextStyle(
                                  fontSize: 11.8,
                                  color: AdminColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AdminDetailGrid(
                      items: <AdminDetailItem>[
                        AdminDetailItem(
                          'Username',
                          Text(user.username, style: AdminText.mono),
                        ),
                        AdminDetailItem('Email', Text(user.email)),
                        AdminDetailItem('Scope', Text(store.scopeLabel)),
                        AdminDetailItem(
                          'Session issued',
                          Text(session == null ? '—' : AdminFormat.dateTime(session.issuedAt)),
                        ),
                        AdminDetailItem(
                          'Expires',
                          Text(session == null ? '—' : AdminFormat.dateTime(session.expiresAt)),
                        ),
                        AdminDetailItem('Role', Text(user.role.label)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                        onPressed: () => store.logout(
                          message: 'You have been signed out.',
                        ),
                        style: adminSmallButtonStyle,
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(AdminIcons.logout, size: 14),
                            SizedBox(width: 5),
                            Text('Sign out'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AdminCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text(
                      'Demo authentication',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          const TextSpan(text: 'Three people are seeded in '),
                          TextSpan(
                            text: 'admin_credentials.dart',
                            style: AdminText.mono,
                          ),
                          const TextSpan(
                            text:
                                '. Each password record stores a random salt, an iteration count and a digest — never plain text.',
                          ),
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 12.3,
                        height: 1.5,
                        color: AdminColors.muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const AdminNotice(
                      tone: AdminTone.warn,
                      text:
                          'Client-side auth is not a security boundary. Swap in a server-issued session before deploying.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _resetFares(BuildContext context, AdminStore store, int overrides) async {
    if (overrides == 0) {
      store.toast('There are no fare overrides to reset.', ToastKind.info);
      return;
    }
    final confirmed = await showAdminConfirm(
      context,
      title: 'Reset every fare override?',
      message:
          'All locally edited tariffs will revert to the bundled city datasets. This cannot be undone.',
      confirmLabel: 'Reset fares',
      danger: true,
    );
    if (!confirmed) return;
    store.resetAllOverrides();
    store.record('fare.reset', 'Reverted all fare overrides to the bundled datasets');
    store.toast('Fare overrides cleared.');
  }

  Future<void> _clearAudit(BuildContext context, AdminStore store) async {
    if (store.audit.isEmpty) {
      store.toast('The audit log is already empty.', ToastKind.info);
      return;
    }
    final confirmed = await showAdminConfirm(
      context,
      title: 'Clear the local audit log?',
      message:
          'Every event stored in this browser will be deleted. New events will still be recorded.',
      confirmLabel: 'Clear log',
      danger: true,
    );
    if (!confirmed) return;
    store.clearAudit();
    store.record('settings.reset', 'Cleared the browser-local audit log');
    store.toast('Audit log cleared.');
  }

  Future<void> _resetWorkspace(BuildContext context, AdminStore store) async {
    final confirmed = await showAdminConfirm(
      context,
      title: 'Reset the local workspace?',
      message:
          'Fare overrides, audit events and sign-in lockout state will be removed. The seeded accounts and datasets stay intact.',
      confirmLabel: 'Reset workspace',
      danger: true,
    );
    if (!confirmed) return;
    store.resetAllOverrides();
    store.clearAudit();
    AdminLockout.clear();
    store.record(
      'settings.reset',
      'Reset local workspace: fare overrides, lockout state and audit log',
    );
    store.toast('Local workspace reset.');
  }
}
