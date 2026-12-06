import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/drawing_options.dart';
import '../../domain/models/drawing.dart';
import '../../state/drawings_controller.dart';
import 'widgets/drawing_image.dart';

/// Used for both a NEW drawing and for editing the details of an existing one.
/// When editing, the image itself is never changed.
class AddEditDrawingScreen extends StatefulWidget {
  const AddEditDrawingScreen({
    super.key,
    this.existing,
    this.initialDate,
    this.sessionId,
    this.promptId,
  });

  final Drawing? existing;
  final String? initialDate;

  /// A new drawing can be linked to a timer session or to a prompt.
  final String? sessionId;
  final String? promptId;

  @override
  State<AddEditDrawingScreen> createState() => _AddEditDrawingScreenState();
}

class _AddEditDrawingScreenState extends State<AddEditDrawingScreen> {
  final ImagePicker _picker = ImagePicker();

  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late final TextEditingController _tagsController;
  late final TextEditingController _durationController;

  String? _pickedPath;
  int _rotation = 0;
  bool _compress = false;
  String? _category;
  late Set<String> _skills;
  late String _date;
  bool _favorite = false;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final Drawing? existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _notesController = TextEditingController(text: existing?.notes ?? '');
    _tagsController = TextEditingController(
      text: existing == null ? '' : existing.tags.join(', '),
    );
    _durationController = TextEditingController(
      text: (existing == null || existing.durationMinutes == 0)
          ? ''
          : '${existing.durationMinutes}',
    );
    _category = existing?.category;
    _skills = <String>{...?existing?.skills};
    _date = existing?.activityDate ?? widget.initialDate ?? todayKey();
    _favorite = existing?.isFavorite ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _tagsController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(source: source);
      if (file == null || !mounted) return;
      setState(() {
        _pickedPath = file.path;
        _rotation = 0;
      });
    } catch (e) {
      if (!mounted) return;
      _showMessage(AppStrings.pickError(e.toString()));
    }
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime current = dateFromKey(_date);
    final DateTime latest = current.isAfter(now) ? current : now;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(latest.year, latest.month, latest.day),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = dateKeyFromDate(picked));
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_isEdit && _pickedPath == null) {
      _showMessage(AppStrings.photoRequired);
      return;
    }

    final DrawingsController controller = context.read<DrawingsController>();
    int minutes = int.tryParse(_durationController.text.trim()) ?? 0;
    if (minutes < 0) minutes = 0;
    if (minutes > 1440) minutes = 1440;

    setState(() => _saving = true);
    try {
      if (_isEdit) {
        final Drawing updated = widget.existing!.copyWith(
          title: _titleController.text.trim(),
          notes: _notesController.text.trim(),
          category: _category,
          clearCategory: _category == null,
          durationMinutes: minutes,
          activityDate: _date,
          isFavorite: _favorite,
          tags: normalizeTags(_tagsController.text),
          skills: _skills.toList(),
        );
        await controller.updateDrawing(updated);
      } else {
        await controller.addDrawing(
          sourcePath: _pickedPath!,
          draft: DrawingDraft(
            activityDate: _date,
            title: _titleController.text.trim(),
            notes: _notesController.text.trim(),
            category: _category,
            tags: normalizeTags(_tagsController.text),
            skills: _skills.toList(),
            durationMinutes: minutes,
            isFavorite: _favorite,
            sessionId: widget.sessionId,
            promptId: widget.promptId,
          ),
          rotationQuarterTurns: _rotation,
          compress: _compress,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage(AppStrings.saveError(e.toString()));
    }
  }

  Widget _buildImageArea(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    Widget content;
    if (_isEdit) {
      content = DrawingImage(
        relativePath: widget.existing!.imagePath,
        fit: BoxFit.contain,
        cacheWidth: 1200,
      );
    } else if (_pickedPath != null) {
      content = RotatedBox(
        quarterTurns: _rotation,
        child: Image.file(
          File(_pickedPath!),
          fit: BoxFit.contain,
          cacheWidth: 1200,
          errorBuilder: (BuildContext c, Object e, StackTrace? s) =>
              const Icon(Icons.broken_image_outlined, size: 48),
        ),
      );
    } else {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            size: 48,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.s),
          Text(
            AppStrings.noPhotoYet,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      );
    }

    return Container(
      height: 260,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEdit ? AppStrings.editDrawingTitle : AppStrings.addDrawingTitle,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          _buildImageArea(context),
          if (!_isEdit) ...[
            const SizedBox(height: AppSpacing.s),
            Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.s,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text(AppStrings.takePhoto),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text(AppStrings.chooseGallery),
                ),
                if (_pickedPath != null)
                  FilledButton.tonalIcon(
                    onPressed: () =>
                        setState(() => _rotation = (_rotation + 1) % 4),
                    icon: const Icon(Icons.rotate_right),
                    label: const Text(AppStrings.rotate),
                  ),
              ],
            ),
            if (_pickedPath != null && _rotation != 0)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  AppStrings.rotateExplain,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(AppStrings.compressTitle),
              subtitle: const Text(AppStrings.compressExplain),
              value: _compress,
              onChanged: (bool value) => setState(() => _compress = value),
            ),
          ],
          const SizedBox(height: AppSpacing.s),
          TextField(
            controller: _titleController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: AppStrings.fieldTitle,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          TextField(
            controller: _notesController,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: AppStrings.fieldNotes,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          DropdownButtonFormField<String?>(
            value: _category,
            decoration: const InputDecoration(
              labelText: AppStrings.fieldCategory,
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text(AppStrings.categoryNone),
              ),
              for (final String id in drawingCategoryIds)
                DropdownMenuItem<String?>(
                  value: id,
                  child: Text(AppStrings.categoryLabel(id)),
                ),
            ],
            onChanged: (String? value) => setState(() => _category = value),
          ),
          const SizedBox(height: AppSpacing.m),
          TextField(
            controller: _tagsController,
            decoration: const InputDecoration(
              labelText: AppStrings.fieldTags,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          TextField(
            controller: _durationController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: AppStrings.fieldDuration,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today_outlined),
            title: const Text(AppStrings.fieldDate),
            subtitle: Text(formatDateKey(_date)),
            onTap: _pickDate,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(AppStrings.fieldFavorite),
            value: _favorite,
            onChanged: (bool value) => setState(() => _favorite = value),
          ),
          const SizedBox(height: AppSpacing.s),
          Text(AppStrings.fieldSkills, style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.xs,
            children: [
              for (final String id in skillIds)
                FilterChip(
                  label: Text(AppStrings.skillLabel(id)),
                  selected: _skills.contains(id),
                  onSelected: (bool selected) {
                    setState(() {
                      if (selected) {
                        _skills.add(id);
                      } else {
                        _skills.remove(id);
                      }
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? AppStrings.saving : AppStrings.save),
          ),
          const SizedBox(height: AppSpacing.l),
        ],
      ),
    );
  }
}
