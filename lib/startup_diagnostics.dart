import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const _startupDiagnosticChannel = MethodChannel(
  'com.follow.clash/startup_diagnostics',
);

PageRoute<T> _diagnosticPageRouteBuilder<T>(
  RouteSettings settings,
  WidgetBuilder builder,
) => PageRouteBuilder<T>(
  settings: settings,
  pageBuilder: (context, animation, secondaryAnimation) => builder(context),
  transitionDuration: Duration.zero,
  reverseTransitionDuration: Duration.zero,
);

class StartupDiagnosticFailure {
  const StartupDiagnosticFailure({
    required this.kind,
    required this.stage,
    required this.error,
    required this.stack,
    required this.elapsed,
  });

  final String kind;
  final String stage;
  final Object error;
  final StackTrace stack;
  final Duration elapsed;
}

class StartupDiagnostics extends ChangeNotifier {
  String _stage = '准备启动诊断界面…';
  Widget? _application;
  StartupDiagnosticFailure? _failure;
  final DateTime _startedAt = DateTime.now();

  /// 主界面首帧画完一段时间后视为启动完成：隐藏诊断角标和原生状态条，
  /// 之后的普通异常只记日志，不再整屏接管。
  bool _settled = false;
  bool get settled => _settled;

  String get stage => _stage;
  Widget? get application => _application;
  StartupDiagnosticFailure? get failure => _failure;
  Duration get elapsed => DateTime.now().difference(_startedAt);

  void setStage(String value) {
    if (_failure != null || _stage == value) return;
    _stage = value;
    notifyListeners();
    unawaited(_publishNativeStatus());
  }

  void installApplication(Widget application) {
    if (_failure != null) return;
    _application = application;
    _stage = '主界面开始构建，等待 Flutter 首帧…';
    notifyListeners();
    unawaited(_publishNativeStatus());
  }

  void markFirstFrameRendered() {
    setStage('Flutter 首帧回调已完成');
    Timer(const Duration(seconds: 3), _settle);
  }

  void _settle() {
    if (_failure != null || _settled) return;
    _settled = true;
    notifyListeners();
    if (defaultTargetPlatform != TargetPlatform.android) return;
    unawaited(
      _startupDiagnosticChannel
          .invokeMethod<void>('hide')
          .catchError((Object _) {}),
    );
  }

  void reportInitializationFailure(Object error, StackTrace stack) {
    _report(kind: '启动初始化失败', error: error, stack: stack);
  }

  void reportZoneFailure(Object error, StackTrace stack) {
    _report(kind: 'Flutter 运行时未捕获异常', error: error, stack: stack);
  }

  Future<void> _publishNativeStatus() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final failure = _failure;
    final status = failure == null
        ? _stage
        : '${failure.kind}: ${failure.error}';
    try {
      await _startupDiagnosticChannel.invokeMethod<void>('setStatus', status);
    } catch (_) {
      // The native overlay is diagnostic-only; channel failures must not alter startup.
    }
  }

  void reportFrameworkFailure(FlutterErrorDetails details) {
    _report(
      kind: 'Flutter 构建、布局或绘制异常',
      error: details.exception,
      stack: details.stack ?? StackTrace.current,
    );
  }

  Widget buildErrorWidget(FlutterErrorDetails details) {
    reportFrameworkFailure(details);
    final stage = _failure?.stage ?? _stage;
    final error = _failure?.error ?? details.exception;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFF321F20),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Flutter 页面构建异常\n阶段：$stage\n'
              '$error',
              maxLines: 8,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFFFE8E8),
                fontSize: 16,
                height: 1.45,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _report({
    required String kind,
    required Object error,
    required StackTrace stack,
  }) {
    if (_failure != null) return;
    if (_settled) {
      // 启动已完成：异常已由 FlutterError.presentError / 日志记录，
      // 不再用诊断页替换整个应用。
      return;
    }
    _failure = StartupDiagnosticFailure(
      kind: kind,
      stage: _stage,
      error: error,
      stack: stack,
      elapsed: elapsed,
    );
    _stage = kind;
    _application = null;
    unawaited(_publishNativeStatus());
    // Framework errors can arrive during build; notify after the current frame
    // callback so the diagnostic host does not dirty an ancestor mid-build.
    scheduleMicrotask(notifyListeners);
  }
}

final startupDiagnostics = StartupDiagnostics();

class StartupDiagnosticsHost extends StatelessWidget {
  const StartupDiagnosticsHost({super.key, required this.diagnostics});

  final StartupDiagnostics diagnostics;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: diagnostics,
      builder: (context, _) {
        final failure = diagnostics.failure;
        if (failure != null) {
          return _StartupFailureApp(failure: failure);
        }
        final application = diagnostics.application;
        if (application == null) {
          return _StartupProgressApp(diagnostics: diagnostics);
        }
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _FirstFrameProbe(diagnostics: diagnostics, child: application),
              if (!diagnostics.settled)
                Positioned(
                  top: 44,
                  left: 10,
                  right: 10,
                  child: _StartupStatusBadge(diagnostics: diagnostics),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FirstFrameProbe extends StatefulWidget {
  const _FirstFrameProbe({required this.diagnostics, required this.child});

  final StartupDiagnostics diagnostics;
  final Widget child;

  @override
  State<_FirstFrameProbe> createState() => _FirstFrameProbeState();
}

class _FirstFrameProbeState extends State<_FirstFrameProbe> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.diagnostics.markFirstFrameRendered();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _StartupProgressApp extends StatelessWidget {
  const _StartupProgressApp({required this.diagnostics});

  final StartupDiagnostics diagnostics;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: const Color(0xFF20242B),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: _diagnosticPageRouteBuilder,
      home: _StartupProgressPage(diagnostics: diagnostics),
    );
  }
}

class _StartupProgressPage extends StatefulWidget {
  const _StartupProgressPage({required this.diagnostics});

  final StartupDiagnostics diagnostics;

  @override
  State<_StartupProgressPage> createState() => _StartupProgressPageState();
}

class _StartupProgressPageState extends State<_StartupProgressPage> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = widget.diagnostics.elapsed.inSeconds;
    return ColoredBox(
      color: const Color(0xFF20242B),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                '星明启动诊断',
                style: TextStyle(
                  color: Color(0xFFF5F5F5),
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                '当前初始化步骤',
                style: TextStyle(color: Color(0xFFB9C1CC), fontSize: 14),
              ),
              const SizedBox(height: 8),
              AnimatedBuilder(
                animation: widget.diagnostics,
                builder: (context, _) => Text(
                  widget.diagnostics.stage,
                  style: const TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 19,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '已运行 $elapsed 秒',
                style: const TextStyle(color: Color(0xFFB9C1CC), fontSize: 14),
              ),
              const SizedBox(height: 30),
              const Text(
                '如果步骤长时间不变，启动停在该初始化阶段；如果 Flutter 页面构建失败，会切换到显示异常与堆栈的诊断页。',
                style: TextStyle(
                  color: Color(0xFFD1D6DE),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StartupStatusBadge extends StatefulWidget {
  const _StartupStatusBadge({required this.diagnostics});

  final StartupDiagnostics diagnostics;

  @override
  State<_StartupStatusBadge> createState() => _StartupStatusBadgeState();
}

class _StartupStatusBadgeState extends State<_StartupStatusBadge> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = widget.diagnostics.elapsed.inSeconds;
    return IgnorePointer(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xE820242B),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: AnimatedBuilder(
              animation: widget.diagnostics,
              builder: (context, _) => Text(
                '诊断 · $elapsed 秒 · ${widget.diagnostics.stage}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFF5F5F5),
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StartupFailureApp extends StatelessWidget {
  const _StartupFailureApp({required this.failure});

  final StartupDiagnosticFailure failure;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: const Color(0xFF321F20),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: _diagnosticPageRouteBuilder,
      home: SafeArea(child: _StartupFailurePage(failure: failure)),
    );
  }
}

class _StartupFailurePage extends StatelessWidget {
  const _StartupFailurePage({required this.failure});

  final StartupDiagnosticFailure failure;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF321F20),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              failure.kind,
              style: const TextStyle(
                color: Color(0xFFFFE8E8),
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '停留阶段：${failure.stage}\n'
              '运行时长：${failure.elapsed.inSeconds} 秒',
              style: const TextStyle(
                color: Color(0xFFFFD7D7),
                fontSize: 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  '异常：\n${failure.error}\n\n堆栈：\n${failure.stack}',
                  style: const TextStyle(
                    color: Color(0xFFFFF2F2),
                    fontSize: 13,
                    height: 1.4,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
