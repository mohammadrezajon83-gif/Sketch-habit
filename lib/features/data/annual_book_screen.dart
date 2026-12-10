import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/annual_repository.dart';
import '../../domain/memories/memory_models.dart';
import '../../domain/models/drawing.dart';
import '../../services/annual_book_builder.dart';
import '../common/drawing_picker_screen.dart';
import '../memories/recaps_screen.dart';
import '../sketchbook/widgets/drawing_image.dart';
import 'data_screen.dart';
import 'package:path_provider/path_provider.dart';

/// Review the favorites and monthly highlights, then create the PDF.
/// Nothing is final until the user presses "Create".
class AnnualBookScreen extends StatefulWidget {
  const AnnualBookScreen({super.key});

  @override
  State<AnnualBookScreen> createState() => _AnnualBookScreenState();
}

class _AnnualBookScreenState extends State<AnnualBookScreen> {
  List<int>? _years;
  int? _year;
  AnnualData? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final AnnualRepository repo = context.read<AnnualRepository>();
    try {
      final List<int> years = await repo.years();
      if (!mounted) return;
      setState(() {
        _years = years;
        _year = years.isEmpty ? null : years.first;
      });
      if (years.isNotEmpty) await _load();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _load() async {
    final int? year = _year;
    if (year == null) return;
    final AnnualRepository repo = context.read<AnnualRepository>();
    try {
      final AnnualData data = await repo.load(year);
      if (mounted) setState(() => _data = data);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _chooseFavorites() async {
    final AnnualRepository repo = context.read<AnnualRepository>();
    final int year = _year!;
    final List<Drawing> current = await repo.favorites(year);
    if (!mounted) return;
    final List<String>? chosen = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute<List<String>>(
        builder: (BuildContext context) => DrawingPickerScreen(
          title: AppStrings.bookFavoritesPickTitle,
          initialSelected: current.map((Drawing d) => d.id).toSet(),
          loader: () => repo.yearDrawings(year),
        ),
      ),
    );
    if (chosen == null) return;
    await repo.saveFavorites(year, chosen);
    if (mounted) await _load();
  }

  Future<void> _create() async {
    final AnnualData? data = _data;
    if (data == null) return;
    final AnnualBookBuilder builder = context.read<AnnualBookBuilder>();
    final Directory temp = await getTemporaryDirectory();
    if (!mounted) return;
    try {
      final File? file = await runWithProgress<File>(
        context,
        AppStrings.bookWorking,
        () => builder.buildAnnualBook(data, temp),
      );
      if (file != null) await shareFile(file, subject: AppStrings.bookTitle);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.saveError('$e'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AnnualData? data = _data;

    Widget body;
    if (_error != null) {
      body = Center(child: Text(_error!));
    } else if (_years == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_years!.isEmpty) {
      body = const ComingSoonView(
        icon: Icons.menu_book_outlined,
        title: AppStrings.bookTitle,
        message: AppStrings.bookNoYears,
      );
    } else if (data == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          DropdownButtonFormField<int>(
            value: _year,
            decoration: const InputDecoration(
              labelText: AppStrings.bookYear,
              border: OutlineInputBorder(),
            ),
            items: [
              for (final int y in _years!)
                DropdownMenuItem<int>(value: y, child: Text('$y')),
            ],
            onChanged: (int? y) async {
              setState(() {
                _year = y;
                _data = null;
              });
              await _load();
            },
          ),
          const SizedBox(height: AppSpacing.m),
          Text(
            AppStrings.bookReview,
            style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.l),
          Text(AppStrings.bookFavorites, style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          if (data.favorites.isNotEmpty)
            SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: data.favorites.length,
                separatorBuilder: (BuildContext context, int i) =>
                    const SizedBox(width: AppSpacing.s),
                itemBuilder: (BuildContext context, int i) => ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 84,
                    height: 84,
                    child: DrawingImage(
                      relativePath:
                          data.favorites[i].thumbnailPath ?? data.favorites[i].imagePath,
                      cacheWidth: 200,
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.s),
          FilledButton.tonalIcon(
            onPressed: _chooseFavorites,
            icon: const Icon(Icons.favorite_border),
            label: const Text(AppStrings.bookChooseFavorites),
          ),
          const SizedBox(height: AppSpacing.l),
          Text(AppStrings.bookMonths, style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          for (final MonthRecap m in data.months)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s),
              child: AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(monthLabelOf(m.monthKey), style: textTheme.titleSmall),
                          Text(
                            '${m.highlights.length} highlights, '
                            '${m.isFinal ? AppStrings.recapFinal : AppStrings.recapDraft}',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (BuildContext context) =>
                                RecapDetailScreen(monthKey: m.monthKey),
                          ),
                        );
                        if (mounted) await _load();
                      },
                      child: const Text(AppStrings.bookReviewMonth),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.m),
          Text(
            AppStrings.dataPdfNote,
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.s),
          FilledButton.icon(
            onPressed: _create,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text(AppStrings.bookCreate),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.bookTitle)),
      body: body,
    );
  }
}
