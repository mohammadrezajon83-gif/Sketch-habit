import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../domain/drawing_options.dart';
import '../../domain/models/drawing.dart';
import '../../state/drawings_controller.dart';
import 'add_edit_drawing_screen.dart';
import 'drawing_detail_screen.dart';
import 'widgets/drawing_image.dart';

class SketchbookScreen extends StatefulWidget {
  const SketchbookScreen({super.key});

  @override
  State<SketchbookScreen> createState() => _SketchbookScreenState();
}

class _SketchbookScreenState extends State<SketchbookScreen> {
  static const String _clearValue = '__clear__';

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String text) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      context.read<DrawingsController>().setSearch(text);
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _debounce?.cancel();
    setState(() {});
    context.read<DrawingsController>().setSearch('');
  }

  void _openAdd() {
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => const AddEditDrawingScreen(),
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

  Future<String?> _showPicker({
    required String title,
    required Map<String, String> options,
    required String? selected,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    title,
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                ),
                ListTile(
                  leading: Icon(
                    selected == null
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: const Text(AppStrings.filterAll),
                  onTap: () => Navigator.of(sheetContext).pop(_clearValue),
                ),
                for (final MapEntry<String, String> entry in options.entries)
                  ListTile(
                    leading: Icon(
                      selected == entry.key
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                    ),
                    title: Text(entry.value),
                    onTap: () => Navigator.of(sheetContext).pop(entry.key),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickCategory() async {
    final DrawingsController controller = context.read<DrawingsController>();
    final String? picked = await _showPicker(
      title: AppStrings.filterCategory,
      options: <String, String>{
        for (final String id in drawingCategoryIds)
          id: AppStrings.categoryLabel(id),
      },
      selected: controller.filter.category,
    );
    if (picked == null) return;
    controller.setCategory(picked == _clearValue ? null : picked);
  }

  Future<void> _pickTag() async {
    final DrawingsController controller = context.read<DrawingsController>();
    if (controller.tags.isEmpty && controller.filter.tag == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.noTagsYet)),
      );
      return;
    }
    final String? picked = await _showPicker(
      title: AppStrings.filterTag,
      options: <String, String>{
        for (final String tag in controller.tags) tag: tag,
      },
      selected: controller.filter.tag,
    );
    if (picked == null) return;
    controller.setTag(picked == _clearValue ? null : picked);
  }

  void _maybeLoadMore(DrawingsController controller, int index, int length) {
    if (index >= length - 12 && controller.hasMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.loadMore();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final DrawingsController controller = context.watch<DrawingsController>();
    final DrawingFilter filter = controller.filter;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.navSketchbook),
        actions: [
          IconButton(
            tooltip:
                controller.isGridView ? AppStrings.viewList : AppStrings.viewGrid,
            icon: Icon(
              controller.isGridView
                  ? Icons.view_list_outlined
                  : Icons.grid_view_outlined,
            ),
            onPressed: controller.toggleView,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAdd,
        icon: const Icon(Icons.add),
        label: const Text(AppStrings.addDrawing),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.m,
              AppSpacing.xs,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: AppStrings.searchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: AppStrings.cancel,
                        icon: const Icon(Icons.close),
                        onPressed: _clearSearch,
                      ),
                filled: true,
                fillColor: scheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.button),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.m,
                vertical: AppSpacing.xs,
              ),
              children: [
                FilterChip(
                  label: const Text(AppStrings.filterFavorites),
                  avatar: const Icon(Icons.favorite_border, size: 18),
                  selected: filter.favoritesOnly,
                  onSelected: (bool value) =>
                      controller.setFavoritesOnly(value),
                ),
                const SizedBox(width: AppSpacing.s),
                ActionChip(
                  avatar: const Icon(Icons.swap_vert, size: 18),
                  label: Text(
                    filter.newestFirst
                        ? AppStrings.sortNewest
                        : AppStrings.sortOldest,
                  ),
                  onPressed: controller.toggleSort,
                ),
                const SizedBox(width: AppSpacing.s),
                FilterChip(
                  label: Text(
                    filter.category == null
                        ? AppStrings.filterCategory
                        : AppStrings.categoryLabel(filter.category!),
                  ),
                  selected: filter.category != null,
                  onSelected: (bool _) => _pickCategory(),
                ),
                const SizedBox(width: AppSpacing.s),
                FilterChip(
                  label: Text(
                    filter.tag == null
                        ? AppStrings.filterTag
                        : '#${filter.tag}',
                  ),
                  selected: filter.tag != null,
                  onSelected: (bool _) => _pickTag(),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody(controller)),
        ],
      ),
    );
  }

  Widget _buildBody(DrawingsController controller) {
    final List<Drawing> items = controller.items;

    if (controller.loading && items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (controller.error != null && items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${AppStrings.loadError}\n${controller.error}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.m),
              FilledButton(
                onPressed: controller.reload,
                child: const Text(AppStrings.retry),
              ),
            ],
          ),
        ),
      );
    }
    if (items.isEmpty) {
      if (controller.filter.isActive) {
        return const ComingSoonView(
          icon: Icons.search_off,
          title: AppStrings.sketchbookNothingTitle,
          message: AppStrings.sketchbookNothingMessage,
        );
      }
      return const ComingSoonView(
        icon: Icons.photo_library,
        title: AppStrings.sketchbookEmptyTitle,
        message: AppStrings.sketchbookEmptyMessage,
      );
    }
    return controller.isGridView
        ? _buildGrid(controller, items)
        : _buildList(controller, items);
  }

  Widget _buildGrid(DrawingsController controller, List<Drawing> items) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.m,
        AppSpacing.s,
        AppSpacing.m,
        96,
      ),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 160,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: items.length,
      itemBuilder: (BuildContext context, int index) {
        _maybeLoadMore(controller, index, items.length);
        final Drawing drawing = items[index];
        return _GridTile(drawing: drawing, onTap: () => _openDetail(drawing));
      },
    );
  }

  Widget _buildList(DrawingsController controller, List<Drawing> items) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.m,
        AppSpacing.s,
        AppSpacing.m,
        96,
      ),
      itemCount: items.length,
      separatorBuilder: (BuildContext context, int index) =>
          const SizedBox(height: AppSpacing.s),
      itemBuilder: (BuildContext context, int index) {
        _maybeLoadMore(controller, index, items.length);
        final Drawing drawing = items[index];
        return _ListRow(drawing: drawing, onTap: () => _openDetail(drawing));
      },
    );
  }
}

String _titleOf(Drawing drawing) =>
    drawing.title.isEmpty ? AppStrings.untitled : drawing.title;

class _GridTile extends StatelessWidget {
  const _GridTile({required this.drawing, required this.onTap});

  final Drawing drawing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${_titleOf(drawing)}, ${formatDateKey(drawing.activityDate)}',
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            fit: StackFit.expand,
            children: [
              DrawingImage(
                relativePath: drawing.thumbnailPath ?? drawing.imagePath,
                cacheWidth: 360,
              ),
              if (drawing.isFavorite)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.black45,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.favorite,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({required this.drawing, required this.onTap});

  final Drawing drawing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final List<String> details = <String>[
      formatDateKey(drawing.activityDate),
      if (drawing.category != null) AppStrings.categoryLabel(drawing.category!),
      if (drawing.durationMinutes > 0)
        AppStrings.minutesLabel(drawing.durationMinutes),
    ];

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.s),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: DrawingImage(
                relativePath: drawing.thumbnailPath ?? drawing.imagePath,
                cacheWidth: 200,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _titleOf(drawing),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  details.join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (drawing.isFavorite)
            Icon(Icons.favorite, size: 18, color: scheme.primary),
        ],
      ),
    );
  }
}
