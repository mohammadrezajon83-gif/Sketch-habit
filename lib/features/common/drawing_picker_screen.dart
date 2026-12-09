import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../domain/models/drawing.dart';
import '../../state/drawings_controller.dart';
import '../sketchbook/widgets/drawing_image.dart';

/// Lets the user tick one or more drawings. Returns the chosen ids
/// (or null when the user leaves without pressing Done).
class DrawingPickerScreen extends StatefulWidget {
  const DrawingPickerScreen({
    super.key,
    required this.title,
    required this.initialSelected,
    this.onlyDate,
    this.single = false,
    this.loader,
  });

  final String title;
  final Set<String> initialSelected;

  /// Show only drawings of this date ("YYYY-MM-DD"), or all when null.
  final String? onlyDate;

  /// true: tapping one drawing chooses it right away.
  final bool single;

  /// Where the drawings come from. Default: the newest drawings.
  final Future<List<Drawing>> Function()? loader;

  @override
  State<DrawingPickerScreen> createState() => _DrawingPickerScreenState();
}

class _DrawingPickerScreenState extends State<DrawingPickerScreen> {
  late final Set<String> _selected;
  Future<List<Drawing>>? _future;

  @override
  void initState() {
    super.initState();
    _selected = <String>{...widget.initialSelected};
    final Future<List<Drawing>> Function()? loader = widget.loader;
    _future = loader != null
        ? loader()
        : context.read<DrawingsController>().repository.getPage(
              filter: DrawingFilter(activityDate: widget.onlyDate),
              limit: 300,
              offset: 0,
            );
  }

  void _toggle(String id) {
    if (widget.single) {
      Navigator.of(context).pop(<String>[id]);
      return;
    }
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: widget.single
            ? null
            : [
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pop(_selected.toList()),
                  child: Text('${AppStrings.pickerDone} (${_selected.length})'),
                ),
              ],
      ),
      body: FutureBuilder<List<Drawing>>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<List<Drawing>> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('${snapshot.error}'));
          }
          final List<Drawing> drawings = snapshot.data ?? const <Drawing>[];
          if (drawings.isEmpty) {
            return const ComingSoonView(
              icon: Icons.photo_library_outlined,
              title: AppStrings.pickerEmpty,
              message: '',
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(AppSpacing.m),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 130,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: drawings.length,
            itemBuilder: (BuildContext context, int index) {
              final Drawing drawing = drawings[index];
              final bool selected = _selected.contains(drawing.id);
              return Semantics(
                button: true,
                selected: selected,
                label: drawing.title.isEmpty ? AppStrings.untitled : drawing.title,
                child: GestureDetector(
                  onTap: () => _toggle(drawing.id),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DrawingImage(
                          relativePath: drawing.thumbnailPath ?? drawing.imagePath,
                          cacheWidth: 300,
                        ),
                        if (selected)
                          Container(color: scheme.primary.withAlpha(90)),
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Icon(
                            selected
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            color: selected ? scheme.onPrimary : Colors.white,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
