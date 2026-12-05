import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/streak_repository.dart';
import '../../domain/models/drawing.dart';
import '../../domain/streak/day_status.dart';
import '../../state/drawings_controller.dart';
import '../../state/streak_controller.dart';
import '../sketchbook/add_edit_drawing_screen.dart';
import '../sketchbook/drawing_detail_screen.dart';
import '../sketchbook/widgets/drawing_image.dart';
import 'widgets/activity_calendar.dart';

/// All drawings of one calendar day (opened from the activity calendar).
class DayDrawingsScreen extends StatefulWidget {
  const DayDrawingsScreen({super.key, required this.date});

  final String date;

  @override
  State<DayDrawingsScreen> createState() => _DayDrawingsScreenState();
}

class _DayDrawingsScreenState extends State<DayDrawingsScreen> {
  Future<List<Drawing>>? _future;
  int _revision = -1;

  void _openAdd() {
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) =>
            AddEditDrawingScreen(initialDate: widget.date),
      ),
    );
  }

  void _openDetail(Drawing drawing) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            DrawingDetailScreen(drawingId: drawing.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DrawingsController controller = context.watch<DrawingsController>();
    final StreakSummary? summary = context.watch<StreakController>().summary;
    final TextTheme textTheme = Theme.of(context).textTheme;

    // Load again whenever the drawings changed anywhere in the app.
    if (_future == null || _revision != controller.revision) {
      _revision = controller.revision;
      _future = controller.repository.getByDate(widget.date);
    }

    String statusText = '';
    if (summary != null) {
      statusText = statusDescription(statusOfDay(summary, widget.date));
    }

    return Scaffold(
      appBar: AppBar(title: Text(formatDateKey(widget.date))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAdd,
        icon: const Icon(Icons.add),
        label: const Text(AppStrings.addDrawing),
      ),
      body: FutureBuilder<List<Drawing>>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<List<Drawing>> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.l),
                child: Text(
                  '${AppStrings.loadError}\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final List<Drawing> drawings = snapshot.data ?? const <Drawing>[];

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.m,
              96,
            ),
            children: [
              if (statusText.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.m),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(label: Text(statusText)),
                  ),
                ),
              if (drawings.isEmpty)
                const ComingSoonView(
                  icon: Icons.brush_outlined,
                  title: AppStrings.dayEmpty,
                  message: AppStrings.dayAddForDate,
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate:
                      const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 160,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: drawings.length,
                  itemBuilder: (BuildContext context, int index) {
                    final Drawing drawing = drawings[index];
                    final String title = drawing.title.isEmpty
                        ? AppStrings.untitled
                        : drawing.title;
                    return Semantics(
                      button: true,
                      label: title,
                      child: GestureDetector(
                        onTap: () => _openDetail(drawing),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: DrawingImage(
                            relativePath:
                                drawing.thumbnailPath ?? drawing.imagePath,
                            cacheWidth: 360,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              if (drawings.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.m),
                  child: Text(
                    '${drawings.length}',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
