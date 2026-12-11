Future<R> runOffMainThreadImpl<R>(R Function() computation) async {
  return computation();
}
