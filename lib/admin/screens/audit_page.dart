import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../admin_scope.dart';
import '../auth/admin_credentials.dart';
import '../data/admin_data_source.dart';
import '../data/admin_models.dart';
import '../data/admin_store.dart';
import '../theme/admin_theme.dart';
import '../widgets/admin_ui.dart';

class AuditPage extends StatelessWidget {
  const AuditPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    if (store.data == null) return const AdminLoading();
    if (!store.can(AdminAction.auditView)) {
      return const AdminCard(
        child: AdminEmptyState(
          icon: AdminIcons.shield,
          title: 'Audit log unavailable',
          message: 'Your account does not have permission to view the access log.',
        ),
      );
    }

    final actors = store.auditActors;
    final list = store.filteredAudit();
    final totalPages = math.max(1, (list.length / AdminStore.auditPerPage).ceil());
    final page = math.min(math.max(store.auditPage, 1), totalPages);
    final start = (page - 1) * AdminStore.auditPerPage;
    final slice = list.skip(start).take(AdminStore.auditPerPage).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AdminPageHead(
          title: 'Access & change log',
          subtitle: 'Every sign-in, edit and export recorded by this browser.',
          actions: <Widget>[
            OutlinedButton(
              onPressed: () => _exportAudit(store, list),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(AdminIcons.download, size: 16),
                  SizedBox(width: 6),
                  Text('Export CSV'),
                ],
              ),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: AdminNotice(
            tone: AdminTone.info,
            text:
                'This trail is stored in this browser only. A production deployment should also write audit events to a server-side, tamper-evident log.',
          ),
        ),
        AdminToolbar(
          search: AdminSearchBox(
            hint: 'Search actor, action or detail',
            initialText: store.auditQuery,
            ariaLabel: 'Search audit log',
            onChanged: (value) => store.update(() {
              store.auditQuery = value;
              store.auditPage = 1;
            }),
          ),
          filters: <Widget>[
            AdminSelect(
              value: store.auditActor,
              ariaLabel: 'Filter by actor',
              items: <(String, String)>[
                ('all', 'All actors'),
                for (final actor in actors) (actor, actor),
              ],
              onChanged: (value) => store.update(() {
                store.auditActor = value;
                store.auditPage = 1;
              }),
            ),
          ],
          trailing: Text(
            '${list.length} event${list.length == 1 ? '' : 's'}',
            style: const TextStyle(fontSize: 11.7, color: AdminColors.muted),
          ),
        ),
        if (list.isEmpty)
          const AdminCard(
            child: AdminEmptyState(
              icon: AdminIcons.shield,
              title: 'No audit events yet',
              message: 'Sign-ins and dataset changes will appear here.',
            ),
          )
        else
          AdminCard(
            clip: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AdminDataTable(
                  minWidth: 780,
                  columns: const <AdminColumn>[
                    AdminColumn('When', width: 132),
                    AdminColumn('Actor', width: 156),
                    AdminColumn('Action', width: 158),
                    AdminColumn('Detail', flex: 4),
                  ],
                  rows: <List<Widget?>>[
                    for (final entry in slice)
                      <Widget?>[
                        Tooltip(
                          message: AdminFormat.dateTime(entry.at),
                          child: AdminPrimaryCell(
                            AdminFormat.relative(entry.at),
                            subtitle: AdminFormat.time(entry.at),
                          ),
                        ),
                        AdminPrimaryCell(
                          entry.actorName,
                          subtitle: adminRoleShort(entry.role),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: AdminBadge(
                            auditActionLabel(entry.action),
                            tone: _toneFor(entry.action),
                          ),
                        ),
                        Text(entry.detail),
                      ],
                  ],
                ),
                AdminPagination(
                  showing:
                      'Showing ${start + 1}–${math.min(start + AdminStore.auditPerPage, list.length)} of ${list.length}',
                  page: page,
                  totalPages: totalPages,
                  onPrevious:
                      page <= 1 ? null : () => store.update(() => store.auditPage = page - 1),
                  onNext: page >= totalPages
                      ? null
                      : () => store.update(() => store.auditPage = page + 1),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static AdminTone _toneFor(String action) => switch (auditActionKind(action)) {
        'danger' => AdminTone.danger,
        'ok' => AdminTone.ok,
        'info' => AdminTone.info,
        'warn' => AdminTone.warn,
        _ => AdminTone.neutral,
      };

  static void _exportAudit(AdminStore store, List<AuditEntry> list) {
    if (list.isEmpty) {
      store.toast('There are no audit entries to export.', ToastKind.info);
      return;
    }
    final rows = <List<Object?>>[
      <Object?>['Timestamp', 'Actor', 'Role', 'Action', 'Detail'],
      for (final entry in list)
        <Object?>[
          AdminFormat.dateTime(entry.at),
          entry.actorName,
          adminRoleShort(entry.role),
          auditActionLabel(entry.action),
          entry.detail,
        ],
    ];
    final filename = 'farefair-audit-${AdminFormat.dateKey(DateTime.now())}.csv';
    AdminCsv.download(filename, rows);
    store.record('export.audit', 'Exported ${list.length} audit entries to CSV');
    store.toast('Exported ${list.length} audit entries.');
  }
}
