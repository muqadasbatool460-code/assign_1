/// Run a finite list of independent reads in small batches, preserving input
/// order. Check the caller's session before scheduling each batch. If a
/// batch fails, no additional requests are scheduled; started reads may finish.
Future<List<R>> mapInBatches<T, R>(List<T> values, {
  required int maxConcurrent,
  required void Function() beforeBatch,
  required Future<R> Function(T) convert,
}) async {
  if (maxConcurrent < 1) throw ArgumentError('Concurrency must be positive.');
  final results = <R>[];
  for (var start = 0; start < values.length; start += maxConcurrent) {
    beforeBatch();
    final end = (start + maxConcurrent < values.length)
        ? start + maxConcurrent : values.length;
    results.addAll(await Future.wait([
      for (var index = start; index < end; index++)
        Future<R>.sync(() => convert(values[index])),
    ]));
  }
  return results;
}
