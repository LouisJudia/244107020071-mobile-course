import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/monitoring/telemetry_providers.dart';
import '../../../../core/monitoring/telemetry_service.dart';

/// Diagnostics & verification screen for Week 14 Deployment & Monitoring.
/// Demonstrates Crashlytics-style error capture, non-sensitive Analytics
/// events (`beta_feedback_sent`), and automatic PII redaction for safe AI triage.
class TelemetryMonitorPage extends ConsumerWidget {
  const TelemetryMonitorPage({super.key});

  void _showMaskedAiLogDialog(BuildContext context, TelemetryService service) {
    final maskedLog = service.exportMaskedLogsForAi();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.security, color: Colors.green),
            SizedBox(width: 8),
            Expanded(child: Text('Log Tersamarkan untuk Triage AI')),
          ],
        ),
        content: SingleChildScrollView(
          child: SelectableText(
            maskedLog,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: maskedLog));
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Log tersamarkan disalin ke clipboard.'),
                ),
              );
            },
            child: const Text('Salin'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _confirmFatalTestCrash(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Uji Crash Fatal'),
        content: const Text(
          'Pengujian crash fatal hanya boleh dilakukan pada build/perangkat uji internal, '
          'bukan pada rilis produksi. Lanjutkan simulasi pencatatan error fatal ke telemetry?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('telemetry_confirm_fatal_btn'),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              ref
                  .read(telemetrySnapshotProvider.notifier)
                  .recordFatalTestError();
            },
            child: const Text('Catat Uji Fatal'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(telemetrySnapshotProvider);
    final service = ref.read(telemetryServiceProvider);
    final notifier = ref.read(telemetrySnapshotProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beta Monitoring & Telemetry'),
        actions: [
          IconButton(
            key: const Key('telemetry_clear_btn'),
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Bersihkan Log Uji',
            onPressed: notifier.clearLogs,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Release Candidate Metadata Banner
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.rocket_launch_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Release Candidate v${snapshot.fullVersion}',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('Track Distribusi: ${snapshot.releaseTrack}'),
                  const Text(
                    'Proteksi Privasi: Redaksi PII Otomatis (Token, Email, NIK, No. HP)',
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Summary Telemetry Counters
          Row(
            children: [
              _MetricTile(
                label: 'Fatal',
                count: snapshot.fatalCount,
                color: Colors.red,
              ),
              const SizedBox(width: 8),
              _MetricTile(
                label: 'Non-Fatal',
                count: snapshot.nonFatalCount,
                color: Colors.orange,
              ),
              const SizedBox(width: 8),
              _MetricTile(
                label: 'Analytics',
                count: snapshot.analyticsEvents.length,
                color: Colors.blue,
              ),
            ],
          ),

          const SizedBox(height: 16),
          Text(
            'Aksi Verifikasi Telemetry (Step 4 & 5)',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('telemetry_send_feedback_btn'),
                onPressed: () async {
                  await notifier.logBetaFeedbackSent(
                    screenName: 'telemetry_monitor',
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Event Analytics "beta_feedback_sent" tercatat tanpa PII.',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.feedback_outlined),
                label: const Text('Kirim Beta Feedback'),
              ),
              FilledButton.tonalIcon(
                key: const Key('telemetry_non_fatal_btn'),
                onPressed: notifier.recordNonFatalTestError,
                icon: const Icon(Icons.warning_amber_rounded),
                label: const Text('Uji Non-Fatal Error'),
              ),
              OutlinedButton.icon(
                key: const Key('telemetry_pii_test_btn'),
                onPressed: notifier.testPiiRedaction,
                icon: const Icon(Icons.privacy_tip_outlined),
                label: const Text('Uji Redaksi PII'),
              ),
              OutlinedButton.icon(
                key: const Key('telemetry_fatal_btn'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                onPressed: () => _confirmFatalTestCrash(context, ref),
                icon: const Icon(Icons.bug_report_outlined),
                label: const Text('Uji Crash Fatal'),
              ),
              OutlinedButton.icon(
                key: const Key('telemetry_export_ai_btn'),
                onPressed: () => _showMaskedAiLogDialog(context, service),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Ekspor Log Aman AI'),
              ),
            ],
          ),

          const SizedBox(height: 20),
          Text(
            'Event Analytics Terkini (${snapshot.analyticsEvents.length})',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          if (snapshot.analyticsEvents.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('Belum ada event Analytics tercatat.'),
              ),
            )
          else
            ...snapshot.analyticsEvents.map(
              (event) => Card(
                child: ListTile(
                  leading: const Icon(Icons.analytics, color: Colors.blue),
                  title: Text(
                    event.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Params: ${event.parameters}\nVersion: ${event.appVersion}',
                  ),
                ),
              ),
            ),

          const SizedBox(height: 16),
          Text(
            'Laporan Crash & Error (${snapshot.crashReports.length})',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          if (snapshot.crashReports.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('Crash-free session (belum ada error tercatat).'),
              ),
            )
          else
            ...snapshot.crashReports.map(
              (crash) => Card(
                child: ListTile(
                  leading: Icon(
                    crash.fatal ? Icons.dangerous : Icons.report_problem,
                    color: crash.fatal ? Colors.red : Colors.orange,
                  ),
                  title: Text(
                    '[${crash.fatal ? "FATAL" : "NON-FATAL"}] ${crash.reason}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${crash.message}\nBuild: ${crash.appVersion}',
                  ),
                ),
              ),
            ),

          const SizedBox(height: 16),
          Text(
            'Breadcrumbs Tersamarkan (${snapshot.breadcrumbs.length})',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          if (snapshot.breadcrumbs.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('Belum ada breadcrumb log.'),
              ),
            )
          else
            ...snapshot.breadcrumbs.map(
              (crumb) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $crumb',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _MetricTile({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
