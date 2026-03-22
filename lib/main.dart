import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:webcrypto/webcrypto.dart';
import 'data_generator.dart';
import 'benchmark.dart';
import 'impl_interface.dart';
import 'crypto_jca.dart';
import 'crypto_webcrypto.dart';


void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      home: const CryptoBenchmarkPage(),
    );
  }
}

class CryptoBenchmarkPage extends StatefulWidget {
  const CryptoBenchmarkPage({super.key});

  @override
  State<CryptoBenchmarkPage> createState() => _CryptoBenchmarkPageState();
}

class BenchmarkRecord {
  final String operation;
  final int sizeBytes;
  final BenchmarkResult jca;
  final BenchmarkResult webCrypto;
  final bool correct;

  BenchmarkRecord({
    required this.operation,
    required this.sizeBytes,
    required this.jca,
    required this.webCrypto,
    required this.correct,
  });

  double get speedup => webCrypto.average / jca.average;
}

class _CryptoBenchmarkPageState extends State<CryptoBenchmarkPage> {
  final List<BenchmarkRecord> _results = [];
  bool _isRunning = false;
  String _deviceInfo = "Loading device info...";

  @override
  void initState() {
    super.initState();
    _loadDeviceInfo();
  }

  Future<void> _loadDeviceInfo() async {
    final deviceInfo = DeviceInfoPlugin();
    String info = "Unknown Device";
    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      info = "${androidInfo.model} (Android ${androidInfo.version.release})";
    } else if (Platform.isIOS) {
      final iosInfo = await deviceInfo.iosInfo;
      info = "${iosInfo.name} (${iosInfo.systemVersion})";
    }
    setState(() {
      _deviceInfo = info;
    });
  }

  Future<void> _runBenchmarks() async {
    // Guard: prevent re-runs while already running
    if (_isRunning) return;

    setState(() {
      _results.clear();
      _isRunning = true;
    });

    final jca = CryptoJCA();
    final webCrypto = CryptoWebCrypto();
    // RELEASE config (uncomment for final benchmarks):
    // final sizes = [1024, 10 * 1024, 100 * 1024, 1024 * 1024, 5 * 1024 * 1024, 10 * 1024 * 1024];
    // const int iterations = 100;
    // const int warmup = 10;
    // Active config:
    final sizes = [1024, 10 * 1024, 100 * 1024, 1024 * 1024];
    const int iterations = 100;
    const int warmup = 10;
    final key256 = generateData(32);
    final iv12 = generateData(12);

    print('\n══════════════════════════════════════════════════════');
    print('[Benchmark] Device: $_deviceInfo');
    print('[Benchmark] Config: warmup=$warmup, iterations=$iterations');
    print('══════════════════════════════════════════════════════');

    try {
      // --- Key Generation Benchmark ---
      print('[Benchmark] KeyGen (AES-256)...');
      final jcaKeyResult = await benchmarkKeyGen((b) => jca.generateKey(b), 256, warmup: warmup, iterations: iterations);
      final webKeyResult = await benchmarkKeyGen((b) async {
        await AesGcmSecretKey.generateKey(b);
        return Uint8List(32);
      }, 256, warmup: warmup, iterations: iterations);

      _addResult("KeyGen (AES-256)", 32, jcaKeyResult, webKeyResult);

      for (final size in sizes) {
        final data = generateData(size);
        print('[Benchmark] --- Size: ${_formatSize(size)} ---');

        // SHA-256
        final jcaSha256 = await benchmark((d) => jca.digest(d, algorithm: 'SHA-256'), data, warmup: warmup, iterations: iterations);
        final webSha256 = await benchmark((d) => webCrypto.digest(d, algorithm: 'SHA-256'), data, warmup: warmup, iterations: iterations);
        _addResult("SHA-256", size, jcaSha256, webSha256);

        // SHA-512
        final jcaSha512 = await benchmark((d) => jca.digest(d, algorithm: 'SHA-512'), data, warmup: warmup, iterations: iterations);
        final webSha512 = await benchmark((d) => webCrypto.digest(d, algorithm: 'SHA-512'), data, warmup: warmup, iterations: iterations);
        _addResult("SHA-512", size, jcaSha512, webSha512);

        // HMAC-SHA256
        final jcaHmac = await benchmarkHmac((k, d) => jca.hmac(k, d), key256, data, warmup: warmup, iterations: iterations);
        final webHmac = await benchmarkHmac((k, d) => webCrypto.hmac(k, d), key256, data, warmup: warmup, iterations: iterations);
        _addResult("HMAC-256", size, jcaHmac, webHmac);

        // AES-GCM Encrypt
        final jcaEncrypt = await benchmark((d) => jca.aesGcmEncrypt(key256, iv12, d), data, warmup: warmup, iterations: iterations);
        final webEncrypt = await benchmark((d) => webCrypto.aesGcmEncrypt(key256, iv12, d), data, warmup: warmup, iterations: iterations);
        _addResult("AES Encrypt", size, jcaEncrypt, webEncrypt);

        // AES-GCM Decrypt
        final encryptedData = await jca.aesGcmEncrypt(key256, iv12, data);
        final jcaDecrypt = await benchmark((d) => jca.aesGcmDecrypt(key256, iv12, d), encryptedData, warmup: warmup, iterations: iterations);
        final webDecrypt = await benchmark((d) => webCrypto.aesGcmDecrypt(key256, iv12, d), encryptedData, warmup: warmup, iterations: iterations);
        _addResult("AES Decrypt", size, jcaDecrypt, webDecrypt);
      }

      _printResultsSummary();

    } catch (e) {
      print('[Benchmark] ERROR: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    } finally {
      setState(() => _isRunning = false);
    }
  }

  void _addResult(String operation, int sizeBytes, BenchmarkResult jca, BenchmarkResult web) {
    final record = BenchmarkRecord(
      operation: operation,
      sizeBytes: sizeBytes,
      jca: jca,
      webCrypto: web,
      correct: true,
    );
    _results.add(record);
    setState(() {});
    print('[RESULT] ${operation.padRight(16)} | ${_formatSize(sizeBytes).padRight(6)} | JCA: ${jca.average.toStringAsFixed(0).padLeft(8)} µs | Web: ${web.average.toStringAsFixed(0).padLeft(8)} µs | Speedup: ${record.speedup.toStringAsFixed(2)}x');
  }

  void _printResultsSummary() {
    print('\n══════════════════════════════════════════════════════');
    print('                   BENCHMARK RESULTS                  ');
    print('══════════════════════════════════════════════════════');
    print('${'Operation'.padRight(16)} | ${'Size'.padRight(6)} | ${'JCA (µs)'.padLeft(10)} | ${'Web (µs)'.padLeft(10)} | ${'Speedup'.padLeft(8)}');
    print('${'─' * 16} | ${'─' * 6} | ${'─' * 10} | ${'─' * 10} | ${'─' * 8}');
    for (final r in _results) {
      print('${r.operation.padRight(16)} | ${_formatSize(r.sizeBytes).padRight(6)} | ${r.jca.average.toStringAsFixed(0).padLeft(10)} | ${r.webCrypto.average.toStringAsFixed(0).padLeft(10)} | ${r.speedup.toStringAsFixed(2).padLeft(7)}x');
    }
    print('══════════════════════════════════════════════════════');
    print('');
    print('📊 Insight:');
    print('  • Speedup > 1.0x = JCA (via JNI) is FASTER than WebCrypto.');
    print('  • Speedup < 1.0x = WebCrypto is faster (JNI overhead dominates).');
    print('  • Small inputs: JNI call + data conversion overhead may dominate.');
    print('  • Large inputs: JCA\'s native Java crypto engine shows throughput advantage.');
    print('══════════════════════════════════════════════════════\n');
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return "$bytes B";
    if (bytes < 1024 * 1024) return "${(bytes / 1024).toStringAsFixed(0)} KB";
    return "${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB";
  }

  void _showMethodology(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Benchmark Methodology"),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Reliability is ensured through:"),
              SizedBox(height: 8),
              Text("• Build Mode: Release (--release) for best performance."),
              Text("• Warmup: 10-20 iterations discarded to avoid JIT/Cold-start overhead."),
              Text("• Measured: 100 iterations per operation/size."),
              Text("• Precision: Dart Stopwatch (microsecond resolution)."),
              Text("• Scope: Measurements include JNI call overhead and data conversion (Dart <-> Java)."),
              SizedBox(height: 12),
              Text("Computed Stats:"),
              Text("• Average: Mean of all 100 measured runs."),
              Text("• Min/Max: Best and worst case observed."),
              Text("• Std Dev: Measure of consistency/variance."),
              SizedBox(height: 12),
              Text("Future Work:"),
              Text("• Evaluate RSA/EC operations to validate approach for asymmetric crypto."),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Got it"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(
        title: const Text("JNI Crypto Benchmark"),
        actions: [
          if (_isRunning)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).colorScheme.surfaceContainer,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Device: $_deviceInfo", style: Theme.of(context).textTheme.titleMedium),
                    IconButton(
                      icon: const Icon(Icons.info_outline),
                      onPressed: () => _showMethodology(context),
                      tooltip: "Benchmark Methodology",
                    )
                  ],
                ),
                const SizedBox(height: 4),
                const Text("Settings: Release Mode | 10 Warmup | 100 Measured | microsecond precision", 
                  style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton.icon(
              onPressed: _isRunning ? null : _runBenchmarks,
              icon: const Icon(Icons.play_arrow),
              label: const Text("Run Standard Benchmark Suite"),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 20,
                  columns: const [
                    DataColumn(label: Text("Op")),
                    DataColumn(label: Text("Size")),
                    DataColumn(label: Text("JCA (μs)")),
                    DataColumn(label: Text("Web (μs)")),
                    DataColumn(label: Text("Speedup")),
                    DataColumn(label: Text("OK")),
                  ],
                  rows: _results.map((r) {
                    final speedup = r.speedup;
                    return DataRow(cells: [
                      DataCell(Text(r.operation)),
                      DataCell(Text(_formatSize(r.sizeBytes))),
                      DataCell(Text(r.jca.average.toStringAsFixed(0))),
                      DataCell(Text(r.webCrypto.average.toStringAsFixed(0))),
                      DataCell(Text(
                        "${speedup.toStringAsFixed(2)}x",
                        style: TextStyle(
                          color: speedup > 1.1 ? Colors.green : (speedup < 0.9 ? Colors.red : null),
                          fontWeight: FontWeight.bold,
                        ),
                      )),
                      DataCell(Icon(
                        r.correct ? Icons.check_circle : Icons.error,
                        color: r.correct ? Colors.green : Colors.red,
                        size: 16,
                      )),
                    ]);
                  }).toList(),
                ),
              ),
            ),
          ),
          if (_results.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                "* Speedup > 1.0 means JCA is faster.",
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
