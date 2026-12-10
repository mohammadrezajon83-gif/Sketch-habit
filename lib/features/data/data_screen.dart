import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/memories_repository.dart';
import '../../services/app_reloader.dart';
import '../../services/backup_service.dart';
import '../../services/export_service.dart';
import '../common/drawing_picker_screen.dart';
import 'annual_book_screen.dart';

/// Shows a spinner while [work] runs.
Future<T?> runWithProgress<T>(
  BuildContext context,
  String label,
  Future<T> Function() work,
) async {
  final NavigatorState navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) {
      return PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: AppSpacing.m),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      );
    },
  );
  try {
    return await work();
  } finally {
    navigator.pop();
  }
}

Future<void> shareFile(File file, {String? subject}) async {
  await Share.shareXFiles(<XFile>[XFile(file.path)], subject: subject);
}

class DataScreen extends StatelessWidget {
  const DataScreen({super.key});

  void _toast(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _safely(BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) _toast(context, e is BackupException ? e.message : AppStrings.saveError('$e'));
    }
  }

  Future<void> _backup(BuildContext context) async {
    final BackupService service = context.read<BackupService>();
    final File? file = await runWithProgress<File>(
      context,
      AppStrings.dataWorkingBackup,
      service.createBackup,
    );
    if (file == null || !context.mounted) return;
    _toast(context, AppStrings.dataBackupCreated(AppStrings.sizeLabel(await file.length())));
    await shareFile(file, subject: 'Sketch Habit backup');
  }

  Future<void> _restore(BuildContext context) async {
    final BackupService service = context.read<BackupService>();
    final AppReloader reloader = context.read<AppReloader>();

    final FilePickerResult? picked = await FilePicker.platform.pickFiles(type: FileType.any);
    final String? path = picked?.files.single.path;
    if (path == null || !context.mounted) return;
    final File zip = File(path);

    // 1. Look inside the backup first. Nothing is changed yet.
    final BackupInfo info = await service.inspect(zip);
    if (!context.mounted) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final String date =
            info.createdAt.length >= 10 ? formatDateKey(info.createdAt.substring(0, 10)) : '-';
        return AlertDialog(
          title: const Text(AppStrings.dataRestoreTitle),
          content: Text(
            '${AppStrings.dataBackupInfoLine(date, info.drawings, info.totalRows)}\n\n'
            '${info.missingFiles > 0 ? '${AppStrings.dataMissingFiles(info.missingFiles)}\n\n' : ''}'
            '${AppStrings.dataRestoreWarning}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(AppStrings.dataRestoreConfirm),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) return;

    // 2. Restore, then load everything again.
    final RestoreReport? report = await runWithProgress<RestoreReport>(
      context,
      AppStrings.dataWorkingRestore,
      () async {
        final RestoreReport r = await service.restore(zip);
        await reloader.reload();
        return r;
      },
    );
    if (report == null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text(AppStrings.dataRestoreDone),
        content: Text(
          AppStrings.dataReport(
            report.rows,
            report.files,
            report.missingFiles,
            report.duplicatesSkipped,
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.achContinue),
          ),
        ],
      ),
    );
  }

  Future<void> _exportAll(BuildContext context) async {
    final ExportService service = context.read<ExportService>();
    final File? file = await runWithProgress<File>(
      context,
      AppStrings.dataWorkingExport,
      () => service.exportDrawings(),
    );
    if (file != null) await shareFile(file);
  }

  Future<void> _exportSelected(BuildContext context) async {
    final ExportService service = context.read<ExportService>();
    final MemoriesRepository memories = context.read<MemoriesRepository>();
    final List<String>? ids = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute<List<String>>(
        builder: (BuildContext context) => DrawingPickerScreen(
          title: AppStrings.dataPickDrawings,
          initialSelected: const <String>{},
          loader: () => memories.newestDrawings(limit: 600),
        ),
      ),
    );
    if (ids == null || !context.mounted) return;
    if (ids.isEmpty) {
      _toast(context, AppStrings.dataNothingChosen);
      return;
    }
    final File? file = await runWithProgress<File>(
      context,
      AppStrings.dataWorkingExport,
      () => service.exportDrawings(drawingIds: ids),
    );
    if (file != null) await shareFile(file);
  }

  Future<void> _exportStats(BuildContext context) async {
    final ExportService service = context.read<ExportService>();
    final File? file = await runWithProgress<File>(
      context,
      AppStrings.dataWorkingExport,
      service.exportStatistics,
    );
    if (file != null) await shareFile(file);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    Widget button(IconData icon, String label, Future<void> Function() action) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.tonalIcon(
            onPressed: () => _safely(context, action),
            icon: Icon(icon),
            label: Text(label),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.dataTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.dataBackupTitle, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  AppStrings.dataBackupInfo,
                  style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.m),
                button(Icons.backup_outlined, AppStrings.dataBackupButton,
                    () => _backup(context)),
                button(Icons.restore, AppStrings.dataRestoreButton,
                    () => _restore(context)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.dataExportTitle, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.m),
                button(Icons.folder_zip_outlined, AppStrings.dataExportSketchbook,
                    () => _exportAll(context)),
                button(Icons.checklist, AppStrings.dataExportSelected,
                    () => _exportSelected(context)),
                button(Icons.table_chart_outlined, AppStrings.dataExportStats,
                    () => _exportStats(context)),
                button(Icons.menu_book_outlined, AppStrings.dataExportBook, () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const AnnualBookScreen(),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
