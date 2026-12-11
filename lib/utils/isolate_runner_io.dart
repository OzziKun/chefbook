import 'dart:isolate';

Future<R> runOffMainThreadImpl<R>(R Function() computation) {
  return Isolate.run(computation);
}
