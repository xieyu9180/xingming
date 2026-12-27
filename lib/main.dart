import 'dart:async';
import 'dart:io';

import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/pages/error.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, visibleForTesting;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:native/native.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'application.dart';
import 'bootstrap.dart';
import 'common/common.dart';
import 'common/preferences_store.dart';
import 'common/window.dart';
import 'manager/held_escape_guard.dart';
import 'plugins/app.dart';
import 'providers/app_data.dart';
import 'providers/http.dart';
import 'startup_diagnostics.dart';
import 'state.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      startupDiagnostics.setStage('Dart main 已进入，正在设置错误诊断…');
      FlutterError.onError = (details) {
        FlutterError.presentError(details);
        startupDiagnostics.reportFrameworkFailure(details);
        Future.microtask(() {
          commonPrint.log(
            'exception: ${details.exception} stack: ${details.stack}',
            logLevel: LogLevel.warning,
          );
        });
      };
      ErrorWidget.builder = startupDiagnostics.buildErrorWidget;
      startupDiagnostics.setStage('Dart 错误处理已就绪，正在启动诊断界面…');
      runApp(StartupDiagnosticsHost(diagnostics: startupDiagnostics));

      try {
        startupDiagnostics.setStage('诊断界面已提交，等待 Flutter 首帧绘制…');
        await WidgetsBinding.instance.endOfFrame;
        startupDiagnostics.setStage('诊断界面首帧已绘制，开始启动核心…');

        if (Platform.isWindows || Platform.isLinux) {
          startupDiagnostics.setStage('准备桌面偏好设置存储…');
          SharedPreferencesStorePlatform.instance = AtomicFilePreferencesStore(
            appPath.sharedPreferencesPath,
          );
        }

        startupDiagnostics.setStage('初始化 Rust Native 核心…');
        await RustLib.init();

        startupDiagnostics.setStage('读取 Android 设备信息…');
        final version = await system.init(() => app!.getDeviceInfo());

        startupDiagnostics.setStage('读取配置、迁移数据库并准备主题…');
        final container = await bootstrap.init(version);

        startupDiagnostics.setStage('准备网络证书与请求配置…');
        await FlClashHttpOverrides.trustCoreRoots();
        HttpOverrides.global = FlClashHttpOverrides(container);
        request.attach(
          proxyFor: (uri) => FlClashHttpOverrides.findProxyFor(container, uri),
          userAgent: () => globalState.ua,
        );

        startupDiagnostics.installApplication(
          guardedRoot(buildAppRoot(container)),
        );
      } catch (e, s) {
        startupDiagnostics.reportInitializationFailure(e, s);
        commonPrint.log('Startup failed: $e\n$s', logLevel: LogLevel.error);
        unawaited(window?.showInitFailure(onExit: _exitAfterInitFailure));
      }
    },
    (error, stack) {
      FlutterError.presentError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'startup zone',
        ),
      );
      startupDiagnostics.reportZoneFailure(error, stack);
      commonPrint.log(
        'Unhandled startup-zone error: $error\n$stack',
        logLevel: LogLevel.error,
      );
    },
  );
}

@visibleForTesting
Widget guardedRoot(Widget app) => HeldEscapeGuard(child: app);

@visibleForTesting
Widget buildAppRoot(ProviderContainer container) {
  if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    final dispatcher = WidgetsBinding.instance.platformDispatcher;
    final view = dispatcher.implicitView ?? dispatcher.views.firstOrNull;
    if (view != null &&
        view.devicePixelRatio > 0 &&
        !view.physicalSize.isEmpty) {
      container.read(viewSizeProvider.notifier).value =
          view.physicalSize / view.devicePixelRatio;
    }
  }
  return UncontrolledProviderScope(
    container: container,
    child: const Application(),
  );
}

@visibleForTesting
Widget initFailureApp(Object error, StackTrace stack) {
  commonPrint.log('Startup failed: $error\n$stack', logLevel: LogLevel.error);
  return InitErrorApp(
    error: error,
    stack: stack,
    onClearData: clearAppData,
    onExit: _exitAfterInitFailure,
  );
}

Future<void> _exitAfterInitFailure() async {
  await system.exit();
  window?.forceExit();
}
