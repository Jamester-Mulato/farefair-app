import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../admin_scope.dart';
import '../auth/admin_credentials.dart';
import '../auth/admin_session.dart';
import '../data/admin_store.dart';
import '../theme/admin_theme.dart';
import '../widgets/admin_ui.dart';

/// Plain-text demo credentials, mirroring the panel in the HTML console.
const Map<String, String> _demoPasswords = <String, String>{
  'jamester.mulato': 'mulato.jamester',
  'sam.yangao': 'yangao.sam',
  'aira.sandigan': 'sandigran.aira',
};

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  late final TextEditingController _username;
  final TextEditingController _password = TextEditingController();
  final FocusNode _passwordFocus = FocusNode();
  bool _obscure = true;
  bool _demoOpen = false;
  String? _error;
  AdminLockout _lockout = const AdminLockout();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _username = TextEditingController(text: AdminScope.read(context).lastUsername);
    _lockout = AdminLockout.read();
    if (_lockout.isActive) _startTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _username.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      final current = AdminLockout.read();
      setState(() => _lockout = current);
      if (!current.isActive) timer.cancel();
    });
  }

  Future<void> _submit() async {
    final store = AdminScope.read(context);
    if (store.verifying) return;

    final currentLock = AdminLockout.read();
    if (currentLock.isActive) {
      setState(() {
        _lockout = currentLock;
        _error = 'Too many failed attempts. Try again in ${currentLock.remainingSeconds}s.';
      });
      _startTicker();
      return;
    }

    setState(() => _error = null);
    final result = await store.login(_username.text, _password.text);
    if (!mounted) return;
    final lock = AdminLockout.read();
    setState(() {
      _lockout = lock;
      _error = result.ok ? null : result.error;
    });
    if (lock.isActive) _startTicker();
    if (result.ok) _password.clear();
  }

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFFEEF3F9),
      body: CustomPaint(
        painter: const _LoginBackdropPainter(),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= AdminBreakpoints.login;
            if (!wide) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 436),
                    child: _buildCard(context, store, compact: true),
                  ),
                ),
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  flex: 106,
                  child: _LoginBrandPanel(height: constraints.maxHeight),
                ),
                Expanded(
                  flex: 94,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: math.max(24, constraints.maxWidth * 0.04),
                      vertical: 40,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 436),
                        child: _buildCard(context, store, compact: false),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, AdminStore store, {required bool compact}) {
    final busy = store.verifying;
    final locked = _lockout.isActive;
    final errorText = locked
        ? 'Too many failed attempts. Try again in ${_lockout.remainingSeconds}s.'
        : _error;

    return Container(
      padding: EdgeInsets.all(compact ? 28 : 40),
      decoration: BoxDecoration(
        color: const Color(0xEBFFFFFF),
        border: Border.all(color: const Color(0xE6FFFFFF)),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x590E1C2C),
            blurRadius: 70,
            spreadRadius: -30,
            offset: Offset(0, 30),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (compact) ...<Widget>[
            const Row(
              children: <Widget>[
                AdminBrandMark(size: 38, light: true),
                SizedBox(width: 10),
                Text(
                  'FareFair',
                  style: TextStyle(
                    fontSize: 16.8,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.32,
                    color: AdminColors.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
          ],
          const AdminEyebrow('Administrator access'),
          const SizedBox(height: 10),
          const Text(
            'Sign in to the console',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.8,
              height: 1.15,
              color: AdminColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Use your FareFair staff credentials. Sessions expire after 30 minutes of inactivity.',
            style: TextStyle(fontSize: 13.4, height: 1.55, color: AdminColors.muted),
          ),
          const SizedBox(height: 26),
          _FieldLabel('Username or email'),
          const SizedBox(height: 6),
          _LoginField(
            controller: _username,
            hint: 'e.g. jamester.mulato',
            icon: AdminIcons.user,
            autofillHints: const <String>[AutofillHints.username],
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          const SizedBox(height: 16),
          _FieldLabel('Password'),
          const SizedBox(height: 6),
          _LoginField(
            controller: _password,
            focusNode: _passwordFocus,
            hint: 'Enter your password',
            icon: AdminIcons.lock,
            obscure: _obscure,
            autofillHints: const <String>[AutofillHints.password],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            suffix: IconButton(
              onPressed: () => setState(() => _obscure = !_obscure),
              tooltip: _obscure ? 'Show password' : 'Hide password',
              icon: Icon(
                _obscure ? AdminIcons.eye : AdminIcons.eyeOff,
                size: 18,
                color: AdminColors.muted,
              ),
            ),
          ),
          if (errorText != null) ...<Widget>[
            const SizedBox(height: 16),
            _ErrorBox(errorText),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton(
              onPressed: busy || locked ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: AdminColors.forest700,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFF8FA595),
                disabledForegroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
                textStyle: const TextStyle(
                  fontSize: 13.1,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(locked ? 'Locked for ${_lockout.remainingSeconds}s' : 'Sign in'),
                        if (locked) ...<Widget>[
                          const SizedBox(width: 6),
                          const Icon(AdminIcons.lock, size: 15, color: Colors.white70),
                        ],
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 26),
          Container(height: 1, color: AdminColors.lineSoft),
          const SizedBox(height: 18),
          _DemoPanel(
            expanded: _demoOpen,
            onToggle: () => setState(() => _demoOpen = !_demoOpen),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'FareFair · fair fare estimates for Mindanao informal transit',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10.9, color: AdminColors.muted2),
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12.2,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: AdminColors.inkSoft,
      ),
    );
  }
}

class _LoginField extends StatefulWidget {
  const _LoginField({
    required this.controller,
    required this.hint,
    required this.icon,
    this.focusNode,
    this.obscure = false,
    this.suffix,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final FocusNode? focusNode;
  final bool obscure;
  final Widget? suffix;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_LoginField> createState() => _LoginFieldState();
}

class _LoginFieldState extends State<_LoginField> {
  final FocusNode _ownFocus = FocusNode();
  bool _focused = false;

  FocusNode get _focus => widget.focusNode ?? _ownFocus;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) setState(() => _focused = _focus.hasFocus);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _ownFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: _focused ? Colors.white : AdminColors.surface2,
        border: Border.all(
          color: _focused ? AdminColors.forest500 : AdminColors.line,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: _focused
            ? const <BoxShadow>[
                BoxShadow(color: Color(0x1A23422A), blurRadius: 0, spreadRadius: 4),
              ]
            : null,
      ),
      child: TextField(
        controller: widget.controller,
        focusNode: _focus,
        obscureText: widget.obscure,
        autofillHints: widget.autofillHints,
        textInputAction: widget.textInputAction,
        onSubmitted: widget.onSubmitted,
        style: const TextStyle(fontSize: 14.4, color: AdminColors.ink),
        cursorColor: AdminColors.forest600,
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          prefixIcon: Icon(widget.icon, size: 18, color: AdminColors.muted2),
          prefixIconConstraints: const BoxConstraints(minWidth: 42),
          suffixIcon: widget.suffix,
          suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 0),
          hintText: widget.hint,
          hintStyle: const TextStyle(fontSize: 14.1, color: Color(0xFFA3ADA7)),
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AdminColors.dangerBg,
        border: Border.all(color: AdminColors.dangerLine),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 17,
            height: 17,
            margin: const EdgeInsets.only(top: 1),
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AdminColors.danger,
              shape: BoxShape.circle,
            ),
            child: const Text(
              '!',
              style: TextStyle(
                fontSize: 10.9,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.6,
                height: 1.45,
                color: Color(0xFF7D1712),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoPanel extends StatelessWidget {
  const _DemoPanel({required this.expanded, required this.onToggle});

  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'Demo accounts',
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w600,
                    color: AdminColors.forest600,
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: const Icon(
                    AdminIcons.chevron,
                    size: 15,
                    color: AdminColors.forest600,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (expanded) ...<Widget>[
          const SizedBox(height: 12),
          for (final account in AdminAuth.users) ...<Widget>[
            _DemoRow(account: account),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 2),
          const Text(
            'Prototype only. Credentials are verified against salted, iterated SHA-256 hashes compiled into the app. Replace with server-side authentication before any real deployment.',
            style: TextStyle(fontSize: 11, height: 1.5, color: AdminColors.muted2),
          ),
        ],
      ],
    );
  }
}

class _DemoRow extends StatelessWidget {
  const _DemoRow({required this.account});

  final AdminUser account;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final password = _demoPasswords[account.username] ?? '';
        final identity = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              account.name,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AdminColors.ink,
              ),
            ),
            Text(
              account.username,
              style: const TextStyle(fontSize: 11.2, color: AdminColors.muted),
            ),
          ],
        );
        final code = Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AdminColors.line),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            password,
            style: AdminText.mono.copyWith(fontSize: 11.4),
          ),
        );

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: AdminColors.surface2,
            border: Border.all(color: AdminColors.lineSoft),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (constraints.maxWidth < 330)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    identity,
                    const SizedBox(height: 6),
                    code,
                  ],
                )
              else
                Row(
                  children: <Widget>[
                    Expanded(child: identity),
                    const SizedBox(width: 10),
                    code,
                  ],
                ),
              const SizedBox(height: 5),
              Text(
                account.role.short.toUpperCase(),
                style: const TextStyle(
                  fontSize: 9.9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: AdminColors.muted,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LoginBrandPanel extends StatelessWidget {
  const _LoginBrandPanel({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    AdminColors.forest900,
                    Color(0xFF1B3523),
                    Color(0xFF14251A),
                  ],
                  stops: <double>[0, 0.52, 1],
                ),
              ),
            ),
            const IgnorePointer(child: CustomPaint(painter: _GridPainter())),
            const Positioned(
              right: -40,
              bottom: 52,
              width: 420,
              height: 180,
              child: IgnorePointer(
                child: CustomPaint(painter: _RoutePainter()),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: math.max(30, height * 0.055),
                vertical: math.max(30, height * 0.055),
              ),
              child: LayoutBuilder(
                builder: (context, content) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Row(
                    children: <Widget>[
                      AdminBrandMark(size: 44),
                      SizedBox(width: 12),
                      Text(
                        'FareFair',
                        style: TextStyle(
                          fontSize: 21.1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.42,
                          color: Color(0xFFF2F8F1),
                        ),
                      ),
                      SizedBox(width: 2),
                      Padding(
                        padding: EdgeInsets.only(left: 12),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(color: Color(0x38E9F1FF)),
                            ),
                          ),
                          child: Padding(
                            padding: EdgeInsets.only(left: 12),
                            child: Text(
                              'ADMIN CONSOLE',
                              style: TextStyle(
                                fontSize: 10.9,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.4,
                                color: Color(0x99E9F1FF),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 34),
                  const AdminEyebrow('Mindanao informal transit', light: true),
                  const SizedBox(height: 14),
                  Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        const TextSpan(text: 'Fare data that\nstays '),
                        TextSpan(
                          text: 'fair.',
                          style: TextStyle(
                            fontFamily: 'Georgia',
                            fontFamilyFallback: const <String>[
                              'Times New Roman',
                              'serif',
                            ],
                            fontWeight: FontWeight.w400,
                            fontStyle: FontStyle.italic,
                            color: AdminColors.sage400,
                            letterSpacing: -0.16,
                          ),
                        ),
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 52,
                      height: 0.98,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -1.8,
                      color: Color(0xFFF2F8F1),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 440),
                    child: Text(
                      'One console for city fare matrices, LGU ordinances, vehicle coverage and recorded trips — built to keep commuters and drivers on the same page.',
                      style: TextStyle(
                        fontSize: 15.2,
                        height: 1.65,
                        color: Color(0xB8E2EEE4),
                      ),
                    ),
                  ),
                  const Spacer(),
                  const _BrandStats(),
                  const SizedBox(height: 26),
                  _FarePreview(width: math.min(420, content.maxWidth)),
                  const SizedBox(height: 26),
                  Text(
                    'PROTOTYPE BUILD · LGU-REPLACEABLE DATASETS',
                    style: TextStyle(
                      fontSize: 10.9,
                      letterSpacing: 0.9,
                      color: const Color(0xFFE2EEE4).withValues(alpha: 0.34),
                    ),
                  ),
                ],
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandStats extends StatelessWidget {
  const _BrandStats();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      children: <Widget>[
        _stat('8', 'city datasets'),
        _stat('9', 'vehicle classes'),
        _stat('20%', 'statutory discount', last: true),
      ],
    );
  }

  Widget _stat(String value, String label, {bool last = false}) {
    return Container(
      padding: EdgeInsets.only(right: last ? 0 : 24),
      margin: EdgeInsets.only(right: last ? 0 : 24),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(right: BorderSide(color: Color(0x21E9F1FF))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            value,
            style: const TextStyle(
              fontSize: 24.8,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
              color: Color(0xFFF6FBF5),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 10.6,
              letterSpacing: 1,
              color: Color(0x7AE2EEE4),
            ),
          ),
        ],
      ),
    );
  }
}

class _FarePreview extends StatelessWidget {
  const _FarePreview({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        border: Border.all(color: const Color(0x24FFFFFF)),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 50,
            spreadRadius: -30,
            offset: Offset(0, 24),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: AdminColors.sage300,
                  shape: BoxShape.circle,
                  boxShadow: const <BoxShadow>[
                    BoxShadow(color: Color(0x24C7ECCA), spreadRadius: 4),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'SAMPLE ESTIMATE',
                style: TextStyle(
                  fontSize: 10.4,
                  letterSpacing: 0.9,
                  color: Color(0x8CE2EEE4),
                ),
              ),
              const Spacer(),
              const Text(
                'Cabadbaran',
                style: TextStyle(fontSize: 10.4, color: Color(0xBFE2EEE4)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'City Hall → Public Market',
                      style: TextStyle(
                        fontSize: 15.2,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.15,
                        color: Color(0xFFF2F8F1),
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Tricycle · 2.4 km · 1 passenger',
                      style: TextStyle(fontSize: 12, color: Color(0x8CE2EEE4)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Text.rich(
                TextSpan(
                  children: const <InlineSpan>[
                    TextSpan(text: '₱18'),
                    TextSpan(
                      text: '– ₱22',
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w500,
                        color: Color(0x8CE2EEE4),
                      ),
                    ),
                  ],
                ),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.48,
                  color: AdminColors.sage300,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoginBackdropPainter extends CustomPainter {
  const _LoginBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFFEEF3F9), BlendMode.src);
    final sage = Rect.fromCircle(
      center: Offset(size.width * 0.82, size.height * 0.08),
      radius: math.max(size.width, size.height) * 0.55,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[Color(0x38ABD0AF), Color(0x00ABD0AF)],
          stops: <double>[0, 0.65],
        ).createShader(sage),
    );
    final amber = Rect.fromCircle(
      center: Offset(size.width * 0.08, size.height * 0.92),
      radius: math.max(size.width, size.height) * 0.4,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[Color(0x1FFFB781), Color(0x00FFB781)],
          stops: <double>[0, 0.6],
        ).createShader(amber),
    );
  }

  @override
  bool shouldRepaint(_LoginBackdropPainter oldDelegate) => false;
}

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x08FFFFFF)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 56) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += 56) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(-10, 150)
      ..cubicTo(90, 150, 90, 60, 200, 60)
      ..cubicTo(310, 60, 330, 150, 420, 120)
      ..cubicTo(480, 100, 500, 40, 540, 40);
    final paint = Paint()
      ..color = const Color(0x59ABD0AF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(_dashPath(path, 4, 7), paint);
    canvas.drawCircle(const Offset(200, 60), 5, Paint()..color = AdminColors.sage400);
    canvas.drawCircle(const Offset(420, 120), 5, Paint()..color = AdminColors.amber400);
  }

  Path _dashPath(Path source, double dash, double gap) {
    final result = Path();
    for (final metric in source.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        result.addPath(metric.extractPath(distance, end), Offset.zero);
        distance = end + gap;
      }
    }
    return result;
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) => false;
}
