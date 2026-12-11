import 'isolate_runner_io.dart'
    if (dart.library.js_interop) 'isolate_runner_web.dart';

/// Запускает тяжёлые вычисления (например, парсинг HTML/DOM) в отдельном Isolate на Android/iOS/Desktop
/// и напрямую без ошибок компиляции на Flutter Web.
Future<R> runOffMainThread<R>(R Function() computation) {
  return runOffMainThreadImpl(computation);
}
