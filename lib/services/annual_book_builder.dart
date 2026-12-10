import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/strings/app_strings.dart';
import '../core/utils/date_utils.dart';
import '../data/repositories/annual_repository.dart';
import '../domain/memories/memory_models.dart';
import '../domain/models/drawing.dart';
import 'image_storage_service.dart';

class PdfImageRequest {
  const PdfImageRequest(this.path, this.maxSide);

  final String path;
  final int maxSide;
}

/// A smaller copy of a photo for the PDF, so the book stays a sensible size.
/// Runs in the background. The original file is never changed.
Uint8List? loadForPdf(PdfImageRequest r) {
  try {
    final File f = File(r.path);
    if (!f.existsSync()) return null;
    img.Image? image = img.decodeImage(f.readAsBytesSync());
    if (image == null) return null;
    image = img.bakeOrientation(image);
    if (image.width >= image.height && image.width > r.maxSide) {
      image = img.copyResize(image, width: r.maxSide);
    } else if (image.height > image.width && image.height > r.maxSide) {
      image = img.copyResize(image, height: r.maxSide);
    }
    return Uint8List.fromList(img.encodeJpg(image, quality: 82));
  } catch (_) {
    return null;
  }
}

/// The standard PDF fonts only know Latin letters, so other letters become "?".
String latin(String text) {
  return String.fromCharCodes(
    text.runes.map((int r) => (r >= 32 && r < 127) || (r >= 160 && r < 256) ? r : 63),
  );
}

/// Makes the printable "My Art Journey" book and the monthly recap PDF.
class AnnualBookBuilder {
  AnnualBookBuilder({required this.storage, this.useIsolate = true});

  final ImageStorageService storage;
  final bool useIsolate;

  static final PdfColor _accent = PdfColor.fromInt(0xFFF28C1B);
  static final PdfColor _ink = PdfColor.fromInt(0xFF2B2B2B);
  static final PdfColor _muted = PdfColor.fromInt(0xFF6F675D);

  Future<pw.MemoryImage?> _image(Drawing? d, int maxSide) async {
    if (d == null) return null;
    final String root = await storage.rootDirectoryPath();
    final PdfImageRequest request = PdfImageRequest(p.join(root, d.imagePath), maxSide);
    final Uint8List? bytes =
        useIsolate ? await compute(loadForPdf, request) : loadForPdf(request);
    return bytes == null ? null : pw.MemoryImage(bytes);
  }

  pw.Widget _cell(pw.MemoryImage? image, double size) {
    return pw.Container(
      width: size,
      height: size,
      color: PdfColors.grey200,
      child: image == null
          ? pw.Center(child: pw.Text('Image missing', style: pw.TextStyle(fontSize: 8)))
          : pw.Image(image, fit: pw.BoxFit.cover, width: size, height: size),
    );
  }

  pw.Widget _title(String text) => pw.Text(
        latin(text),
        style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: _ink),
      );

  pw.Widget _small(String text) =>
      pw.Text(latin(text), style: pw.TextStyle(fontSize: 11, color: _muted));

  pw.Widget _body(String text) =>
      pw.Text(latin(text), style: pw.TextStyle(fontSize: 13, color: _ink));

  String _caption(Drawing d) =>
      '${d.title.isEmpty ? AppStrings.untitled : d.title}, ${formatDateKey(d.activityDate)}';

  Future<File> buildAnnualBook(AnnualData data, Directory outDir) async {
    final pw.Document doc = pw.Document(
      title: 'My Art Journey ${data.year}',
      author: 'Sketch Habit',
    );
    const double margin = 44;
    final PdfPageFormat format = PdfPageFormat.a4;

    // Cover
    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(margin),
        build: (pw.Context c) => pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'My Art Journey',
              style: pw.TextStyle(fontSize: 44, fontWeight: pw.FontWeight.bold, color: _ink),
            ),
            pw.Text('${data.year}', style: pw.TextStyle(fontSize: 64, color: _accent)),
            pw.SizedBox(height: 36),
            _body('${data.drawings} drawings'),
            _body('${data.drawingDays} drawing days'),
            _body(AppStrings.durationLabel(data.hours * 60)),
            _body('Longest streak this year: ${data.longestStreak} days'),
          ],
        ),
      ),
    );

    // A good start
    final pw.MemoryImage? firstImage = await _image(data.firstDrawing, 1400);
    if (data.firstDrawing != null) {
      doc.addPage(
        pw.Page(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(margin),
          build: (pw.Context c) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _title('The first drawing of the year'),
              pw.SizedBox(height: 14),
              pw.Expanded(
                child: pw.Center(
                  child: firstImage == null
                      ? _small('Image missing')
                      : pw.Image(firstImage, fit: pw.BoxFit.contain),
                ),
              ),
              pw.SizedBox(height: 10),
              _small(_caption(data.firstDrawing!)),
            ],
          ),
        ),
      );
    }

    // Favorites
    if (data.favorites.isNotEmpty) {
      final List<pw.MemoryImage?> images = <pw.MemoryImage?>[
        for (final Drawing d in data.favorites) await _image(d, 700),
      ];
      doc.addPage(
        pw.Page(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(margin),
          build: (pw.Context c) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _title('Favorites'),
              pw.SizedBox(height: 14),
              pw.Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final pw.MemoryImage? i in images) _cell(i, 156)],
              ),
            ],
          ),
        ),
      );
    }

    // One page per month
    for (final MonthRecap m in data.months) {
      final List<pw.MemoryImage?> images = <pw.MemoryImage?>[
        for (final Drawing d in m.highlights) await _image(d, 700),
      ];
      doc.addPage(
        pw.Page(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(margin),
          build: (pw.Context c) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _title(monthLabelOf(m.monthKey)),
              pw.SizedBox(height: 4),
              _small(
                '${m.totalDrawings} drawings on ${m.activeDays} days, '
                '${AppStrings.durationLabel(m.hours * 60)}, '
                'longest streak ${m.longestStreak}',
              ),
              pw.SizedBox(height: 16),
              pw.Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final pw.MemoryImage? i in images) _cell(i, 156)],
              ),
              pw.SizedBox(height: 16),
              if (m.topCategories.isNotEmpty)
                _body(
                  'Most practised: ${m.topCategories.map((CategoryTotal t) => AppStrings.categoryLabel(t.category)).join(', ')}',
                ),
              for (final MilestoneItem item in m.milestones)
                _small('Milestone: ${AppStrings.achievementTitle(item.achievementId)}'),
            ],
          ),
        ),
      );
    }

    // By the numbers
    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(margin),
        build: (pw.Context c) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _title('The year in numbers'),
            pw.SizedBox(height: 16),
            _body('Drawings: ${data.drawings}'),
            _body('Drawing days: ${data.drawingDays}'),
            _body('Practice time: ${AppStrings.durationLabel(data.hours * 60)}'),
            _body('Longest streak: ${data.longestStreak} days'),
            pw.SizedBox(height: 16),
            if (data.milestones.isNotEmpty) _title('Milestones'),
            pw.SizedBox(height: 8),
            for (final MilestoneItem item in data.milestones)
              _body(
                '${AppStrings.achievementTitle(item.achievementId)} '
                '(${formatDateKey(item.unlockedAt.substring(0, 10))})',
              ),
          ],
        ),
      ),
    );

    // Then and now
    if (data.pairFirst != null && data.pairLatest != null) {
      final pw.MemoryImage? a = await _image(data.pairFirst, 900);
      final pw.MemoryImage? b = await _image(data.pairLatest, 900);
      doc.addPage(
        pw.Page(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(margin),
          build: (pw.Context c) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _title('Then and now'),
              pw.SizedBox(height: 16),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _cell(a, 240),
                        pw.SizedBox(height: 6),
                        _small(_caption(data.pairFirst!)),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _cell(b, 240),
                        pw.SizedBox(height: 6),
                        _small(_caption(data.pairLatest!)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return _save(doc, outDir, 'my_art_journey_${data.year}.pdf');
  }

  /// A one page recap of a single month.
  Future<File> buildRecap(MonthRecap m, Directory outDir) async {
    final pw.Document doc = pw.Document(
      title: 'Recap ${monthLabelOf(m.monthKey)}',
      author: 'Sketch Habit',
    );
    final List<pw.MemoryImage?> images = <pw.MemoryImage?>[
      for (final Drawing d in m.highlights) await _image(d, 700),
    ];
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(44),
        build: (pw.Context c) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _title(monthLabelOf(m.monthKey)),
            pw.SizedBox(height: 6),
            _body('${m.totalDrawings} drawings on ${m.activeDays} days'),
            _body(AppStrings.durationLabel(m.hours * 60)),
            _body('Longest streak this month: ${m.longestStreak}'),
            pw.SizedBox(height: 16),
            pw.Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final pw.MemoryImage? i in images) _cell(i, 156)],
            ),
            pw.SizedBox(height: 16),
            if (m.topCategories.isNotEmpty)
              _body(
                'Most practised: ${m.topCategories.map((CategoryTotal t) => AppStrings.categoryLabel(t.category)).join(', ')}',
              ),
            for (final MilestoneItem item in m.milestones)
              _small('Milestone: ${AppStrings.achievementTitle(item.achievementId)}'),
          ],
        ),
      ),
    );
    return _save(doc, outDir, 'recap_${m.monthKey}.pdf');
  }

  Future<File> _save(pw.Document doc, Directory outDir, String name) async {
    await outDir.create(recursive: true);
    final File out = File(p.join(outDir.path, name));
    await out.writeAsBytes(await doc.save(), flush: true);
    return out;
  }
}
