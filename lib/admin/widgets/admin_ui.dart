import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/admin_theme.dart';

/// Icons chosen to match the stroke sprite used by the HTML console.
class AdminIcons {
  const AdminIcons._();

  static const IconData grid = Icons.grid_view_rounded;
  static const IconData city = Icons.location_city_outlined;
  static const IconData fare = Icons.payments_outlined;
  static const IconData doc = Icons.description_outlined;
  static const IconData route = Icons.route_outlined;
  static const IconData shield = Icons.shield_outlined;
  static const IconData gear = Icons.settings_outlined;
  static const IconData logout = Icons.logout_rounded;
  static const IconData search = Icons.search_rounded;
  static const IconData eye = Icons.visibility_outlined;
  static const IconData eyeOff = Icons.visibility_off_outlined;
  static const IconData lock = Icons.lock_outline_rounded;
  static const IconData user = Icons.person_outline_rounded;
  static const IconData check = Icons.check_circle_outline_rounded;
  static const IconData alert = Icons.warning_amber_rounded;
  static const IconData close = Icons.close_rounded;
  static const IconData menu = Icons.menu_rounded;
  static const IconData download = Icons.download_rounded;
  static const IconData edit = Icons.edit_outlined;
  static const IconData pin = Icons.place_outlined;
  static const IconData chevron = Icons.expand_more_rounded;
  static const IconData refresh = Icons.refresh_rounded;
  static const IconData trash = Icons.delete_outline_rounded;
  static const IconData info = Icons.info_outline_rounded;
  static const IconData calendar = Icons.calendar_today_outlined;
  static const IconData trend = Icons.trending_up_rounded;
  static const IconData spark = Icons.auto_awesome_outlined;
}

class AdminBreakpoints {
  const AdminBreakpoints._();

  static const double wide = 1240;
  static const double tablet = 1024;
  static const double login = 980;
  static const double small = 680;
  static const double tiny = 430;
}

enum AdminTone { ok, warn, danger, info, neutral }

extension AdminToneStyle on AdminTone {
  Color get foreground => switch (this) {
        AdminTone.ok => AdminColors.ok,
        AdminTone.warn => AdminColors.warn,
        AdminTone.danger => AdminColors.danger,
        AdminTone.info => AdminColors.info,
        AdminTone.neutral => AdminColors.muted,
      };

  Color get background => switch (this) {
        AdminTone.ok => AdminColors.okBg,
        AdminTone.warn => AdminColors.warnBg,
        AdminTone.danger => const Color(0xFFFFF0EE),
        AdminTone.info => AdminColors.infoBg,
        AdminTone.neutral => const Color(0xFFF5F7FA),
      };

  Color get border => switch (this) {
        AdminTone.ok => AdminColors.okLine,
        AdminTone.warn => AdminColors.warnLine,
        AdminTone.danger => AdminColors.dangerLine,
        AdminTone.info => AdminColors.infoLine,
        AdminTone.neutral => AdminColors.line,
      };

  /// Darker text used by notices.
  Color get noticeText => switch (this) {
        AdminTone.ok => const Color(0xFF1C5429),
        AdminTone.warn => const Color(0xFF6B4100),
        AdminTone.danger => const Color(0xFF7D1712),
        AdminTone.info => const Color(0xFF17496F),
        AdminTone.neutral => AdminColors.inkSoft,
      };

  IconData get icon => switch (this) {
        AdminTone.ok => AdminIcons.check,
        AdminTone.warn => AdminIcons.alert,
        AdminTone.danger => Icons.error_outline_rounded,
        AdminTone.info => AdminIcons.info,
        AdminTone.neutral => AdminIcons.info,
      };
}

/// Small circular brand mark drawn with the same geometry as the SVG sprite.
class AdminBrandMark extends StatelessWidget {
  const AdminBrandMark({super.key, this.size = 38, this.light = false});

  final double size;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _BrandMarkPainter(light: light)),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter({required this.light});

  final bool light;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 40;
    canvas.save();
    canvas.scale(scale);

    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 40, 40),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = light ? const Color(0xFFDCEBDE) : AdminColors.sage400,
    );

    final ink = light ? AdminColors.forest700 : AdminColors.forest900;
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(11, 29)
      ..cubicTo(11, 23.5, 16.5, 24, 16.5, 19)
      ..cubicTo(16.5, 14.5, 12, 15.5, 12, 9);
    canvas.drawPath(path, stroke);
    canvas.drawCircle(const Offset(27, 12), 3.4, Paint()..color = ink);
    canvas.drawLine(const Offset(27, 15.5), const Offset(27, 29), stroke);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_BrandMarkPainter oldDelegate) => oldDelegate.light != light;
}

class AdminAvatar extends StatelessWidget {
  const AdminAvatar(this.initials, {super.key, this.size = 34, this.fontSize});

  final String initials;
  final double size;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AdminColors.sage300, AdminColors.sage500],
        ),
      ),
      child: Text(
        initials,
        style: TextStyle(
          fontSize: fontSize ?? (size >= 44 ? 13 : 11.2),
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: const Color(0xFF102314),
        ),
      ),
    );
  }
}

class AdminEyebrow extends StatelessWidget {
  const AdminEyebrow(this.text, {super.key, this.light = false});

  final String text;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: light ? AdminText.eyebrowLight : AdminText.eyebrow,
    );
  }
}

class AdminBadge extends StatelessWidget {
  const AdminBadge(
    this.label, {
    super.key,
    this.tone = AdminTone.neutral,
    this.plain = false,
  });

  final String label;
  final AdminTone tone;
  final bool plain;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tone.background,
        border: Border.all(color: tone.border),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!plain) ...<Widget>[
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: tone.foreground,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.7,
                fontWeight: FontWeight.w600,
                color: tone.foreground,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum AdminPillKind { quiet, live, snapshot }

class AdminPill extends StatelessWidget {
  const AdminPill(
    this.label, {
    super.key,
    this.kind = AdminPillKind.quiet,
    this.dot = false,
    this.icon,
  });

  final String label;
  final AdminPillKind kind;
  final bool dot;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (fg, bg, border) = switch (kind) {
      AdminPillKind.quiet => (AdminColors.inkSoft, Colors.white, AdminColors.line),
      AdminPillKind.live => (AdminColors.ok, AdminColors.okBg, AdminColors.okLine),
      AdminPillKind.snapshot => (AdminColors.warn, AdminColors.warnBg, AdminColors.warnLine),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (dot) ...<Widget>[
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ] else if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.w600,
                color: fg,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AdminNotice extends StatelessWidget {
  const AdminNotice({
    super.key,
    required this.tone,
    this.title,
    required this.text,
  });

  final AdminTone tone;
  final String? title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: tone.background,
        border: Border.all(color: tone.border),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(tone.icon, size: 17, color: tone.noticeText),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  if (title != null)
                    TextSpan(
                      text: '$title ',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  TextSpan(text: text),
                ],
              ),
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: tone.noticeText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AdminCard extends StatelessWidget {
  const AdminCard({
    super.key,
    required this.child,
    this.padding,
    this.clip = false,
    this.color = AdminColors.surface,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool clip;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);
    return Container(
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: AdminColors.line),
        borderRadius: BorderRadius.circular(AdminTheme.radius),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D0E1C2C),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      child: content,
    );
  }
}

class AdminCardHead extends StatelessWidget {
  const AdminCardHead({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20).copyWith(top: 17, bottom: 17),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AdminColors.lineSoft)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.15,
                    color: AdminColors.ink,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(fontSize: 11.9, color: AdminColors.muted),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 14),
            Flexible(child: Align(alignment: Alignment.topRight, child: trailing)),
          ],
        ],
      ),
    );
  }
}

class AdminDivider extends StatelessWidget {
  const AdminDivider({super.key, this.height = 16});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: EdgeInsets.symmetric(vertical: height),
      color: AdminColors.lineSoft,
    );
  }
}

class AdminPageHead extends StatelessWidget {
  const AdminPageHead({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const <Widget>[],
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final titles = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(
                fontSize: 22.7,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.57,
                height: 1.2,
                color: AdminColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 13.1, color: AdminColors.muted),
            ),
          ],
        );

        if (constraints.maxWidth < 640) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                titles,
                if (actions.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: actions),
                ],
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(child: titles),
              if (actions.isNotEmpty) ...<Widget>[
                const SizedBox(width: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: actions,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class AdminStatStrip extends StatelessWidget {
  const AdminStatStrip({super.key, required this.items});

  final List<(String label, String value)> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= AdminBreakpoints.small
            ? items.length
            : 2;
        final rows = <List<int>>[
          for (var start = 0; start < items.length; start += columns)
            <int>[
              for (var i = start; i < math.min(start + columns, items.length); i += 1)
                i,
            ],
        ];

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AdminColors.surface,
            border: Border.all(color: AdminColors.line),
            borderRadius: BorderRadius.circular(13),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x0D0E1C2C),
                blurRadius: 2,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            children: <Widget>[
              for (var rowIndex = 0; rowIndex < rows.length; rowIndex += 1)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    for (var slot = 0; slot < columns; slot += 1)
                      Expanded(
                        child: slot < rows[rowIndex].length
                            ? _StatCell(
                                item: items[rows[rowIndex][slot]],
                                showRightBorder: slot < columns - 1 &&
                                    slot < rows[rowIndex].length - 1,
                                showBottomBorder: rowIndex < rows.length - 1,
                              )
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.item,
    required this.showRightBorder,
    required this.showBottomBorder,
  });

  final (String label, String value) item;
  final bool showRightBorder;
  final bool showBottomBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          right: showRightBorder
              ? const BorderSide(color: AdminColors.lineSoft)
              : BorderSide.none,
          bottom: showBottomBorder
              ? const BorderSide(color: AdminColors.lineSoft)
              : BorderSide.none,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            item.$1.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AdminColors.muted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            item.$2,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 17.9,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.35,
              color: AdminColors.ink,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class AdminToolbar extends StatelessWidget {
  const AdminToolbar({
    super.key,
    this.search,
    this.filters = const <Widget>[],
    this.trailing,
  });

  final Widget? search;
  final List<Widget> filters;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AdminColors.surface,
        border: Border.all(color: AdminColors.line),
        borderRadius: BorderRadius.circular(13),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D0E1C2C),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 760) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ?search,
                if (search != null && (filters.isNotEmpty || trailing != null))
                  const SizedBox(height: 9),
                if (filters.isNotEmpty)
                  Wrap(spacing: 9, runSpacing: 9, children: filters),
                if (trailing != null && filters.isNotEmpty) const SizedBox(height: 9),
                ?trailing,
              ],
            );
          }
          return Row(
            children: <Widget>[
              if (search != null)
                Flexible(
                  flex: 3,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: search!,
                  ),
                ),
              if (search != null && filters.isNotEmpty) const SizedBox(width: 10),
              ...filters.expand((filter) => <Widget>[filter, const SizedBox(width: 10)]),
              const Spacer(),
              if (trailing != null) trailing!,
            ],
          );
        },
      ),
    );
  }
}

class AdminSearchBox extends StatefulWidget {
  const AdminSearchBox({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
    this.initialText,
    this.ariaLabel,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final String? initialText;
  final String? ariaLabel;

  @override
  State<AdminSearchBox> createState() => _AdminSearchBoxState();
}

class _AdminSearchBoxState extends State<AdminSearchBox> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController(text: widget.initialText);
  final FocusNode _focus = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!mounted) return;
      setState(() => _focused = _focus.hasFocus);
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.ariaLabel ?? widget.hint,
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: _focused ? Colors.white : AdminColors.surface2,
          border: Border.all(
            color: _focused ? AdminColors.forest500 : AdminColors.line,
          ),
          borderRadius: BorderRadius.circular(9),
          boxShadow: _focused
              ? const <BoxShadow>[
                  BoxShadow(color: Color(0x1723422A), blurRadius: 0, spreadRadius: 3),
                ]
              : null,
        ),
        child: Row(
          children: <Widget>[
            const SizedBox(width: 11),
            const Icon(AdminIcons.search, size: 16, color: AdminColors.muted2),
            const SizedBox(width: 7),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                onChanged: widget.onChanged,
                style: const TextStyle(fontSize: 12.9, color: AdminColors.ink),
                cursorColor: AdminColors.forest600,
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  hintText: widget.hint,
                  hintStyle: const TextStyle(
                    fontSize: 12.9,
                    color: Color(0xFFA3ADA7),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }
}

class AdminSelect extends StatelessWidget {
  const AdminSelect({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.label,
    this.width,
    this.ariaLabel,
  });

  final String value;
  final List<(String value, String label)> items;
  final ValueChanged<String> onChanged;
  final String? label;
  final double? width;
  final String? ariaLabel;

  @override
  Widget build(BuildContext context) {
    final safeValue = items.any((item) => item.$1 == value)
        ? value
        : (items.isEmpty ? null : items.first.$1);

    // Match the HTML select: content-sized, but never wider than the column it
    // sits in. The width is measured from the longest option.
    final style = const TextStyle(fontSize: 12.8, color: AdminColors.inkSoft);
    var measured = 0.0;
    for (final item in items) {
      final painter = TextPainter(
        text: TextSpan(text: item.$2, style: style),
        maxLines: 1,
        textDirection: Directionality.of(context),
      )..layout();
      measured = math.max(measured, painter.width);
      painter.dispose();
    }
    final effectiveWidth = width ?? (measured + 52).clamp(96.0, 340.0);

    final dropdown = Semantics(
      label: ariaLabel ?? label,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: effectiveWidth),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: AdminColors.surface2,
            border: Border.all(color: AdminColors.line),
            borderRadius: BorderRadius.circular(9),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: safeValue,
              isDense: true,
              isExpanded: true,
              borderRadius: BorderRadius.circular(12),
              dropdownColor: Colors.white,
              icon: const Icon(AdminIcons.chevron, size: 17, color: AdminColors.muted),
              style: style,
              onChanged: (next) {
                if (next != null) onChanged(next);
              },
              items: <DropdownMenuItem<String>>[
                for (final item in items)
                  DropdownMenuItem<String>(
                    value: item.$1,
                    child: Text(item.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (label == null) return dropdown;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: effectiveWidth),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label!,
            style: const TextStyle(
              fontSize: 11.4,
              fontWeight: FontWeight.w600,
              color: AdminColors.inkSoft,
            ),
          ),
          const SizedBox(height: 5),
          dropdown,
        ],
      ),
    );
  }
}

class AdminColumn {
  const AdminColumn(
    this.label, {
    this.flex = 1,
    this.width,
    this.numeric = false,
  });

  final String label;
  final int flex;
  final double? width;
  final bool numeric;
}

class AdminDataTable extends StatelessWidget {
  const AdminDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.minWidth = 720,
    this.endPadding = 0,
  });

  final List<AdminColumn> columns;
  final List<List<Widget?>> rows;
  final double minWidth;
  final double endPadding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(minWidth, constraints.maxWidth);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Padding(
              padding: EdgeInsets.only(right: endPadding),
              child: Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: <int, TableColumnWidth>{
                  for (var i = 0; i < columns.length; i += 1)
                    i: columns[i].width == null
                        ? FlexColumnWidth(columns[i].flex.toDouble())
                        : FixedColumnWidth(columns[i].width!),
                },
                children: <TableRow>[
                  TableRow(
                    children: <Widget>[
                      for (final column in columns)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                          decoration: const BoxDecoration(
                            color: Color(0xFFFAFCFE),
                            border: Border(
                              bottom: BorderSide(color: AdminColors.line),
                            ),
                          ),
                          alignment: column.numeric
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Text(
                            column.label.toUpperCase(),
                            style: AdminText.tableHead,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                  for (var rowIndex = 0; rowIndex < rows.length; rowIndex += 1)
                    TableRow(
                      children: <Widget>[
                        for (var columnIndex = 0;
                            columnIndex < columns.length;
                            columnIndex += 1)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              border: rowIndex == rows.length - 1
                                  ? null
                                  : const Border(
                                      bottom: BorderSide(color: AdminColors.lineSoft),
                                    ),
                            ),
                            alignment: columns[columnIndex].numeric
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: DefaultTextStyle.merge(
                              style: const TextStyle(
                                fontSize: 12.9,
                                color: AdminColors.inkSoft,
                              ),
                              child: columnIndex < rows[rowIndex].length
                                  ? rows[rowIndex][columnIndex] ?? const SizedBox.shrink()
                                  : const SizedBox.shrink(),
                            ),
                          ),
                      ],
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

class AdminPrimaryCell extends StatelessWidget {
  const AdminPrimaryCell(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AdminColors.ink,
            height: 1.35,
          ),
        ),
        if (subtitle != null) ...<Widget>[
          const SizedBox(height: 1),
          Text(
            subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.9, color: AdminColors.muted),
          ),
        ],
      ],
    );
  }
}

class AdminEmptyState extends StatelessWidget {
  const AdminEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 46),
      child: Column(
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AdminColors.sage100,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 21, color: AdminColors.forest600),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AdminColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: AdminColors.muted),
          ),
        ],
      ),
    );
  }
}

class AdminDetailItem {
  const AdminDetailItem(this.label, this.value);

  final String label;
  final Widget value;
}

class AdminDetailGrid extends StatelessWidget {
  const AdminDetailGrid({super.key, required this.items, this.gap = 12});

  final List<AdminDetailItem> items;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 460 ? 2 : 1;
        final width = columns == 1
            ? constraints.maxWidth
            // Half a pixel of slack so the second column never wraps.
            : (constraints.maxWidth - 23) / 2;
        return Wrap(
          spacing: 22,
          runSpacing: gap,
          children: <Widget>[
            for (final item in items)
              SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.label.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10.1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AdminColors.muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    DefaultTextStyle.merge(
                      style: const TextStyle(fontSize: 13.1, color: AdminColors.ink),
                      child: item.value,
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class AdminToggle extends StatelessWidget {
  const AdminToggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled && onChanged != null ? () => onChanged!(!value) : null,
      borderRadius: BorderRadius.circular(999),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 34,
              height: 20,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? AdminColors.forest600 : const Color(0xFFCBD5CF),
                borderRadius: BorderRadius.circular(999),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 160),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 2,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.3,
                color: enabled ? AdminColors.inkSoft : AdminColors.muted2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminChip extends StatelessWidget {
  const AdminChip({
    super.key,
    required this.label,
    required this.onTap,
    this.count,
    this.selected = false,
    this.patched = false,
  });

  final String label;
  final String? count;
  final bool selected;
  final bool patched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : AdminColors.inkSoft;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? AdminColors.forest700 : Colors.white,
            border: Border.all(
              color: selected ? AdminColors.forest700 : AdminColors.line,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: selected ? AdminColors.sage300 : foreground.withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: foreground,
                ),
              ),
              if (count != null) ...<Widget>[
                const SizedBox(width: 5),
                Text(
                  count!,
                  style: TextStyle(
                    fontSize: 10.6,
                    color: selected ? Colors.white70 : AdminColors.muted2,
                  ),
                ),
              ],
              if (patched) ...<Widget>[
                const SizedBox(width: 5),
                Icon(
                  Icons.circle,
                  size: 5,
                  color: selected ? AdminColors.sage300 : AdminColors.info,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AdminBarRow extends StatelessWidget {
  const AdminBarRow({
    super.key,
    required this.label,
    required this.value,
    required this.fraction,
  });

  final String label;
  final String value;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SizedBox(
          width: 108,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.2,
              fontWeight: FontWeight.w500,
              color: AdminColors.inkSoft,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 8,
              color: const Color(0xFFEEF3F8),
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: fraction.clamp(0, 1)),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                builder: (context, value, child) {
                  return FractionallySizedBox(
                    widthFactor: value,
                    heightFactor: 1,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[AdminColors.sage400, AdminColors.forest600],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 64,
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.8,
              fontWeight: FontWeight.w600,
              color: AdminColors.ink,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class AdminPagination extends StatelessWidget {
  const AdminPagination({
    super.key,
    required this.showing,
    required this.page,
    required this.totalPages,
    required this.onPrevious,
    required this.onNext,
  });

  final String showing;
  final int page;
  final int totalPages;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AdminColors.lineSoft)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: <Widget>[
          Text(
            showing,
            style: const TextStyle(fontSize: 11.8, color: AdminColors.muted),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              OutlinedButton(
                onPressed: onPrevious,
                style: adminSmallButtonStyle,
                child: const Text('Previous'),
              ),
              const SizedBox(width: 6),
              AdminPill('Page $page of $totalPages'),
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: onNext,
                style: adminSmallButtonStyle,
                child: const Text('Next'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AdminStatusDot extends StatelessWidget {
  const AdminStatusDot({super.key, this.ok = true});

  final bool ok;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: ok ? const Color(0xFF4C9A5C) : const Color(0xFFD99A45),
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: ok ? AdminColors.okBg : AdminColors.warnBg,
            spreadRadius: 3,
          ),
        ],
      ),
    );
  }
}

class AdminLoading extends StatelessWidget {
  const AdminLoading({super.key, this.label = 'Loading workspace…'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 80),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AdminColors.forest600,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(fontSize: 13.3, color: AdminColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

final ButtonStyle adminSmallButtonStyle = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 28)),
  padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
    EdgeInsets.symmetric(horizontal: 9, vertical: 4),
  ),
  textStyle: const WidgetStatePropertyAll<TextStyle>(
    TextStyle(fontSize: 11.7, fontWeight: FontWeight.w600),
  ),
  shape: WidgetStatePropertyAll<RoundedRectangleBorder>(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
  ),
);

ButtonStyle adminDangerButtonStyle() => OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: AdminColors.danger,
      side: const BorderSide(color: AdminColors.dangerLine),
      minimumSize: const Size(0, 38),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    ).copyWith(
      overlayColor: const WidgetStatePropertyAll<Color>(Color(0xFFFFF0EE)),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.hovered)) {
          return const BorderSide(color: Color(0xFFE6ACA5));
        }
        return const BorderSide(color: AdminColors.dangerLine);
      }),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.hovered)) return const Color(0xFFFFF0EE);
        return Colors.white;
      }),
    );

class AdminDataColumn {
  const AdminDataColumn(this.label, {this.width, this.flex = 1});

  final String label;
  final double? width;
  final int flex;

  AdminColumn get column => AdminColumn(
        label,
        width: width,
        flex: flex,
        numeric: true,
      );
}

/// Responsive two-column layout mirroring `.grid-2` / `.grid-2-even`.
class AdminTwoColumn extends StatelessWidget {
  const AdminTwoColumn({
    super.key,
    required this.first,
    required this.second,
    this.even = false,
    this.gap = 16,
    this.stackGap = 16,
  });

  final Widget first;
  final Widget second;
  final bool even;
  final double gap;
  final double stackGap;

  @override
  Widget build(BuildContext context) {
    // Mirrors the `@media (min-width: 1240px)` rule in the HTML console, so the
    // split happens on the window width rather than on the content width.
    final wide = MediaQuery.sizeOf(context).width >= AdminBreakpoints.wide;
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          first,
          SizedBox(height: stackGap),
          second,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(flex: even ? 1 : 3, child: first),
        SizedBox(width: gap),
        Expanded(flex: even ? 1 : 2, child: second),
      ],
    );
  }
}

class AdminWrapGrid extends StatelessWidget {
  const AdminWrapGrid({
    super.key,
    required this.children,
    required this.columns,
    this.spacing = 14,
    this.runSpacing = 14,
  });

  final List<Widget> children;
  final int columns;
  final double spacing;
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = math.max(1, columns);
        final width = (constraints.maxWidth - spacing * (count - 1)) / count;
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: <Widget>[
            for (final child in children)
              SizedBox(width: math.max(0, width), child: child),
          ],
        );
      },
    );
  }
}

Future<T?> showAdminDialog<T>(
  BuildContext context, {
  required String eyebrow,
  required String title,
  required Widget body,
  List<Widget> actions = const <Widget>[],
  double maxWidth = 620,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: const Color(0x7509140E),
    builder: (dialogContext) {
      final height = MediaQuery.sizeOf(dialogContext).height;
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: math.max(240, height - 48),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 14, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          AdminEyebrow(eyebrow),
                          const SizedBox(height: 5),
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18.9,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.32,
                              height: 1.3,
                              color: AdminColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      tooltip: 'Close dialog',
                      icon: const Icon(AdminIcons.close, size: 18),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(
                      fontSize: 13.3,
                      height: 1.55,
                      color: AdminColors.inkSoft,
                    ),
                    child: body,
                  ),
                ),
              ),
              if (actions.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFCFDFF),
                    border: Border(top: BorderSide(color: AdminColors.lineSoft)),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: actions,
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

Future<bool> showAdminConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final result = await showAdminDialog<bool>(
    context,
    eyebrow: 'Please confirm',
    title: title,
    maxWidth: 460,
    body: Text(message),
    actions: <Widget>[
      OutlinedButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(true),
        style: danger
            ? FilledButton.styleFrom(
                backgroundColor: AdminColors.danger,
                foregroundColor: Colors.white,
              )
            : null,
        child: Text(confirmLabel),
      ),
    ],
  );
  return result ?? false;
}

String adminRoleShort(String role) => switch (role) {
      'superAdmin' || 'super_admin' => 'Admin',
      'cityAdmin' || 'city_admin' => 'City admin',
      'analyst' => 'Analyst',
      _ => 'Guest',
    };
