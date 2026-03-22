import 'dart:typed_data';
import 'dart:math';

class BenchmarkResult {
  final double average;
  final int min;
  final int max;
  final double stdDev;

  BenchmarkResult({
    required this.average,
    required this.min,
    required this.max,
    required this.stdDev,
  });

  @override
  String toString() =>
      "Avg: ${average.toStringAsFixed(2)} μs, Min: $min, Max: $max, StdDev: ${stdDev.toStringAsFixed(2)}";
}

Future<BenchmarkResult> benchmark(
  Future<Uint8List> Function(Uint8List) fn,
  Uint8List data, {
  int warmup = 10,
  int iterations = 100,
}) async {
  // Warmup
  for (int i = 0; i < warmup; i++) {
    await fn(data);
  }

  final times = <int>[];
  final stopwatch = Stopwatch();

  for (int i = 0; i < iterations; i++) {
    stopwatch.reset();
    stopwatch.start();
    await fn(data);
    stopwatch.stop();
    times.add(stopwatch.elapsedMicroseconds);
  }

  return _calculateStats(times);
}

Future<BenchmarkResult> benchmarkHmac(
  Future<Uint8List> Function(Uint8List, Uint8List) fn,
  Uint8List key,
  Uint8List data, {
  int warmup = 10,
  int iterations = 100,
}) async {
  // Warmup
  for (int i = 0; i < warmup; i++) {
    await fn(key, data);
  }

  final times = <int>[];
  final stopwatch = Stopwatch();

  for (int i = 0; i < iterations; i++) {
    stopwatch.reset();
    stopwatch.start();
    await fn(key, data);
    stopwatch.stop();
    times.add(stopwatch.elapsedMicroseconds);
  }

  return _calculateStats(times);
}

Future<BenchmarkResult> benchmarkKeyGen(
  Future<Uint8List> Function(int) fn,
  int bits, {
  int warmup = 10,
  int iterations = 100,
}) async {
  // Warmup
  for (int i = 0; i < warmup; i++) {
    await fn(bits);
  }

  final times = <int>[];
  final stopwatch = Stopwatch();

  for (int i = 0; i < iterations; i++) {
    stopwatch.reset();
    stopwatch.start();
    await fn(bits);
    stopwatch.stop();
    times.add(stopwatch.elapsedMicroseconds);
  }

  return _calculateStats(times);
}

BenchmarkResult _calculateStats(List<int> times) {
  final avg = times.reduce((a, b) => a + b) / times.length;
  final minVal = times.reduce(min);
  final maxVal = times.reduce(max);
  final variance =
      times.map((x) => pow(x - avg, 2)).reduce((a, b) => a + b) / times.length;
  final stdDev = sqrt(variance);

  return BenchmarkResult(
    average: avg,
    min: minVal,
    max: maxVal,
    stdDev: stdDev,
  );
}



bool compare(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
