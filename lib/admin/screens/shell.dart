import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../admin_scope.dart';
import '../auth/admin_credentials.dart';
import '../data/admin_data_source.dart';
import '../data/admin_store.dart';
import '../theme/admin_theme.dart';
import '../widgets/admin_ui.dart';
import 'audit_page.dart';
import 'cities_page.dart';
import 'fares_page.dart';
import 'ordinances_page.dart';
import 'overview_page.dart';
import 'settings_page.dart';
import 'trips_page.dart';

class AdminShell extends StatelessWidget {
  const AdminShell({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < AdminBreakpoints.tablet;
        final drawerWidth = math.min(290.0, constraints.maxWidth - 56);
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => store.touchSession(),
          child: Scaffold(
            backgroundColor: AdminColors.bg,
            body: Stack(
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (!compact)
                      SizedBox(
                        width: AdminTheme.sidebarWidth,
                        child: _Sidebar(store: store),
                      ),
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          _Topbar(
                            store: store,
                            compact: compact,
                            width: constraints.maxWidth,
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 1500),
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      constraints.maxWidth < AdminBreakpoints.small
                                          ? 15
                                          : constraints.maxWidth < AdminBreakpoints.tablet
                                              ? 20
                                              : 28,
                                      constraints.maxWidth < AdminBreakpoints.small
                                          ? 18
                                          : constraints.maxWidth < AdminBreakpoints.tablet
                                              ? 22
                                              : 26,
                                      constraints.maxWidth < AdminBreakpoints.small
                                          ? 15
                                          : constraints.maxWidth < AdminBreakpoints.tablet
                                              ? 20
                                              : 28,
                                      constraints.maxWidth < AdminBreakpoints.small
                                          ? 44
                                          : constraints.maxWidth < AdminBreakpoints.tablet
                                              ? 48
                                              : 56,
                                    ),
                                    child: _PageHost(store: store),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (compact) ...<Widget>[
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: !store.sidebarOpen,
                      child: AnimatedOpacity(
                        opacity: store.sidebarOpen ? 1 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: GestureDetector(
                          onTap: () => store.setSidebar(false),
                          child: Container(color: const Color(0x6B09140E)),
                        ),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    left: store.sidebarOpen ? 0 : -(drawerWidth + 24),
                    top: 0,
                    bottom: 0,
                    width: drawerWidth,
                    child: Material(
                      color: Colors.transparent,
                      elevation: 0,
                      child: _Sidebar(store: store),
                    ),
                  ),
                ],
                Positioned(
                  right: constraints.maxWidth < AdminBreakpoints.small ? 12 : 20,
                  bottom: constraints.maxWidth < AdminBreakpoints.small ? 12 : 20,
                  width: math.min(352.0, constraints.maxWidth - 32),
                  child: _ToastStack(store: store),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PageHost extends StatelessWidget {
  const _PageHost({required this.store});

  final AdminStore store;

  @override
  Widget build(BuildContext context) {
    if (store.data == null) {
      if (store.dataError == null) return const AdminLoading();
      return AdminCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AdminNotice(
              tone: AdminTone.danger,
              title: 'Datasets could not be loaded.',
              text: store.dataError!,
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: store.reloadData,
                child: const Text('Try again'),
              ),
            ),
          ],
        ),
      );
    }

    return switch (store.route) {
      AdminRoute.overview => const OverviewPage(),
      AdminRoute.cities => const CitiesPage(),
      AdminRoute.fares => const FaresPage(),
      AdminRoute.ordinances => const OrdinancesPage(),
      AdminRoute.trips => const TripsPage(),
      AdminRoute.audit => const AuditPage(),
      AdminRoute.settings => const SettingsPage(),
    };
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.store});

  final AdminStore store;

  static const List<(AdminRoute route, IconData icon)> _entries = <(AdminRoute, IconData)>[
    (AdminRoute.overview, AdminIcons.grid),
    (AdminRoute.cities, AdminIcons.city),
    (AdminRoute.fares, AdminIcons.fare),
    (AdminRoute.ordinances, AdminIcons.doc),
    (AdminRoute.trips, AdminIcons.route),
    (AdminRoute.audit, AdminIcons.shield),
    (AdminRoute.settings, AdminIcons.gear),
  ];

  @override
  Widget build(BuildContext context) {
    final user = store.user;
    final cities = store.data?.cities.length ?? 0;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            AdminColors.forest900,
            Color(0xFF182D1E),
            Color(0xFF122218),
          ],
          stops: <double>[0, 0.55, 1],
        ),
      ),
      child: Stack(
        children: <Widget>[
          const Positioned(
            left: -80,
            top: -90,
            width: 420,
            height: 320,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: <Color>[Color(0x8C3A5A40), Color(0x003A5A40)],
                    stops: <double>[0, 0.7],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 4, 8, 22),
                  child: Row(
                    children: <Widget>[
                      AdminBrandMark(size: 38),
                      SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'FareFair',
                              style: TextStyle(
                                fontSize: 17.3,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.35,
                                color: Color(0xFFF4F9F3),
                              ),
                            ),
                            SizedBox(height: 1),
                            Text(
                              'ADMIN CONSOLE',
                              style: TextStyle(
                                fontSize: 9.6,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.35,
                                color: Color(0x73E9F1FF),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: Text(
                    'WORKSPACE',
                    style: TextStyle(
                      fontSize: 9.6,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                      color: Color(0x59E9F1FF),
                    ),
                  ),
                ),
                for (final entry in _entries)
                  if (store.isRouteVisible(entry.$1))
                    _NavItem(
                      icon: entry.$2,
                      label: entry.$1.title,
                      active: store.route == entry.$1,
                      count: entry.$1 == AdminRoute.cities && cities > 0 ? '$cities' : null,
                      onTap: () => store.navigate(entry.$1),
                    ),
                const Spacer(),
                if (store.provisionalCount > 0) ...<Widget>[
                  _ReviewCard(
                    count: store.provisionalCount,
                    onReview: () {
                      store.update(() {
                        store.cityStatus = CityStatusFilter.provisional;
                      });
                      store.navigate(AdminRoute.cities);
                    },
                  ),
                  const SizedBox(height: 14),
                ],
                if (user != null)
                  Container(
                    padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: Color(0x17FFFFFF))),
                    ),
                    child: Row(
                      children: <Widget>[
                        AdminAvatar(user.initials),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.6,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFF3F8F2),
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                user.role.short,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.4,
                                  color: Color(0x73E9F1FF),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () =>
                              store.logout(message: 'You have been signed out.'),
                          tooltip: 'Sign out',
                          icon: const Icon(AdminIcons.logout, size: 18),
                          color: const Color(0xADE9F1FF),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final String? count;

  @override
  Widget build(BuildContext context) {
    final foreground = active ? const Color(0xFFF6FBF5) : const Color(0xADE9F1FF);
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          hoverColor: const Color(0x0EFFFFFF),
          child: Stack(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: active ? const Color(0x24ABD0AF) : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      icon,
                      size: 18,
                      color: active ? AdminColors.sage400 : foreground,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.7,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: foreground,
                        ),
                      ),
                    ),
                    if (count != null) ...<Widget>[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0x17FFFFFF),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          count!,
                          style: const TextStyle(
                            fontSize: 10.6,
                            fontWeight: FontWeight.w600,
                            color: Color(0xB3E9F1FF),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (active)
                Positioned(
                  left: 0,
                  top: 8,
                  bottom: 8,
                  child: Container(
                    width: 3,
                    decoration: const BoxDecoration(
                      color: AdminColors.sage400,
                      borderRadius: BorderRadius.horizontal(
                        right: Radius.circular(3),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.count, required this.onReview});

  final int count;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x12FFB781),
        border: Border.all(color: const Color(0x33FFB781)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0x24FFB781),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  AdminIcons.alert,
                  size: 16,
                  color: AdminColors.amber400,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Review queue',
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFFFE9D6),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$count provisional dataset${count == 1 ? '' : 's'} need LGU verification.',
                      style: const TextStyle(
                        fontSize: 10.9,
                        height: 1.4,
                        color: Color(0x99FFE9D6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 38),
            child: InkWell(
              onTap: onReview,
              child: const Text(
                'Review',
                style: TextStyle(
                  fontSize: 11.2,
                  fontWeight: FontWeight.w600,
                  color: AdminColors.amber400,
                  decoration: TextDecoration.underline,
                  decorationColor: AdminColors.amber400,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Topbar extends StatelessWidget {
  const _Topbar({
    required this.store,
    required this.compact,
    required this.width,
  });

  final AdminStore store;
  final bool compact;
  final double width;

  @override
  Widget build(BuildContext context) {
    final user = store.user;
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 20 : 28,
        vertical: 12,
      ),
      decoration: const BoxDecoration(
        color: Color(0xF2F8F9FF),
        border: Border(bottom: BorderSide(color: AdminColors.line)),
      ),
      child: Row(
        children: <Widget>[
          if (compact) ...<Widget>[
            IconButton(
              onPressed: () => store.setSidebar(true),
              tooltip: 'Open navigation',
              icon: const Icon(AdminIcons.menu, size: 20),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  store.route.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.35,
                    color: AdminColors.ink,
                  ),
                ),
                if (width >= AdminBreakpoints.small) ...<Widget>[
                  const SizedBox(height: 1),
                  Text(
                    store.route.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.8, color: AdminColors.muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          const AdminPill('Embedded assets'),
          if (width >= AdminBreakpoints.small) ...<Widget>[
            const SizedBox(width: 8),
            Flexible(
              child: AdminPill(
                store.scopeLabel,
                // Keep the scope pill from crowding the account button.
              ),
            ),
          ],
          const SizedBox(width: 8),
          if (user != null) _AccountMenu(store: store, showName: width >= AdminBreakpoints.small),
        ],
      ),
    );
  }
}

class _AccountMenu extends StatefulWidget {
  const _AccountMenu({required this.store, required this.showName});

  final AdminStore store;
  final bool showName;

  @override
  State<_AccountMenu> createState() => _AccountMenuState();
}

class _AccountMenuState extends State<_AccountMenu> {
  final MenuController _controller = MenuController();
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final user = widget.store.user;
    if (user == null) return const SizedBox.shrink();

    return MenuAnchor(
      controller: _controller,
      alignmentOffset: const Offset(0, 8),
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll<Color>(Colors.white),
        surfaceTintColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
        elevation: const WidgetStatePropertyAll<double>(18),
        padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(EdgeInsets.all(7)),
        minimumSize: const WidgetStatePropertyAll<Size>(Size(268, 0)),
        shape: WidgetStatePropertyAll<OutlinedBorder>(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AdminColors.line),
          ),
        ),
      ),
      menuChildren: <Widget>[
        SizedBox(
          width: 268,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      user.name,
                      style: const TextStyle(
                        fontSize: 13.6,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      user.email,
                      style: const TextStyle(fontSize: 11.4, color: AdminColors.muted),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: <Widget>[
                    AdminBadge(user.role.short, tone: AdminTone.info),
                    AdminPill(widget.store.scopeLabel),
                  ],
                ),
              ),
              Container(height: 1, color: AdminColors.lineSoft),
              _MenuAction(
                icon: AdminIcons.user,
                label: 'Account & session',
                onTap: () {
                  _controller.close();
                  _showAccountDialog(context, widget.store, user);
                },
              ),
              _MenuAction(
                icon: AdminIcons.logout,
                label: 'Sign out',
                danger: true,
                onTap: () {
                  _controller.close();
                  widget.store.logout(message: 'You have been signed out.');
                },
              ),
            ],
          ),
        ),
      ],
      builder: (context, controller, child) {
        return MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: InkWell(
            onTap: () => controller.isOpen ? controller.close() : controller.open(),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.fromLTRB(4, 4, 7, 4),
              decoration: BoxDecoration(
                color: _hovered ? Colors.white : Colors.transparent,
                border: Border.all(
                  color: _hovered ? AdminColors.line : Colors.transparent,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AdminAvatar(user.initials, size: 29, fontSize: 10.4),
                  if (widget.showName) ...<Widget>[
                    const SizedBox(width: 8),
                    Text(
                      user.name,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.ink,
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                  const Icon(
                    AdminIcons.chevron,
                    size: 15,
                    color: AdminColors.muted,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MenuAction extends StatelessWidget {
  const _MenuAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AdminColors.danger : AdminColors.inkSoft;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      hoverColor: danger ? const Color(0xFFFFF0EE) : AdminColors.blueSoft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 17, color: danger ? AdminColors.danger : AdminColors.muted),
            const SizedBox(width: 9),
            Text(label, style: TextStyle(fontSize: 13, color: color)),
          ],
        ),
      ),
    );
  }
}

void _showAccountDialog(BuildContext context, AdminStore store, AdminUser user) {
  final session = store.session;
  showAdminDialog<void>(
    context,
    eyebrow: 'Account & session',
    title: user.name,
    maxWidth: 480,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AdminDetailGrid(
          items: <AdminDetailItem>[
            AdminDetailItem('Username', Text(user.username, style: AdminText.mono)),
            AdminDetailItem('Email', Text(user.email)),
            AdminDetailItem('Role', Text(user.role.label)),
            AdminDetailItem('Scope', Text(store.scopeLabel)),
            AdminDetailItem(
              'Session issued',
              Text(session == null ? '—' : AdminFormat.dateTime(session.issuedAt)),
            ),
            AdminDetailItem(
              'Expires',
              Text(session == null ? '—' : AdminFormat.dateTime(session.expiresAt)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const AdminNotice(
          tone: AdminTone.info,
          text:
              'Sessions expire after 30 minutes of inactivity, or 8 hours after sign-in.',
        ),
      ],
    ),
    actions: <Widget>[
      OutlinedButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
      if (store.can(AdminAction.settingsView))
        OutlinedButton(
          onPressed: () {
            Navigator.of(context).pop();
            store.navigate(AdminRoute.settings);
          },
          child: const Text('Open settings'),
        ),
    ],
  );
}

class _ToastStack extends StatelessWidget {
  const _ToastStack({required this.store});

  final AdminStore store;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: store.toasts.isEmpty,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final toast in store.toasts.reversed)
            _ToastCard(
              message: toast.message,
              kind: toast.kind,
              onClose: () => store.dismissToast(toast),
            ),
        ],
      ),
    );
  }
}

class _ToastCard extends StatelessWidget {
  const _ToastCard({
    required this.message,
    required this.kind,
    required this.onClose,
  });

  final String message;
  final ToastKind kind;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final (accent, icon) = switch (kind) {
      ToastKind.success => (AdminColors.sage400, AdminIcons.check),
      ToastKind.error => (const Color(0xFFF09A93), AdminIcons.alert),
      ToastKind.info => (const Color(0xFF8FB8E8), AdminIcons.info),
    };
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - value)),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: AdminColors.forest900,
          border: Border(left: BorderSide(color: accent, width: 3)),
          borderRadius: BorderRadius.circular(11),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0xB308160D),
              blurRadius: 34,
              spreadRadius: -18,
              offset: Offset(0, 16),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 17, color: accent),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 12.3,
                  height: 1.45,
                  color: Color(0xFFF1F7F0),
                ),
              ),
            ),
            InkWell(
              onTap: onClose,
              child: const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(
                  AdminIcons.close,
                  size: 14,
                  color: Color(0x80F1F7F0),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
