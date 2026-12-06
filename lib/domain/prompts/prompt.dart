/// The state of a prompt for the user.
class PromptStatus {
  PromptStatus._();

  static const String fresh = 'new';
  static const String saved = 'saved';
  static const String skipped = 'skipped';
  static const String completed = 'completed';

  static const List<String> all = <String>[fresh, saved, skipped, completed];
}

class Prompt {
  const Prompt({
    required this.id,
    required this.text,
    required this.category,
    required this.notes,
    required this.isCustom,
    required this.status,
    required this.createdAt,
    this.shownDate,
    this.completedAt,
  });

  final String id;
  final String text;
  final String category;
  final String notes;
  final bool isCustom;
  final String status;
  final String createdAt;
  final String? shownDate;
  final String? completedAt;

  bool get isCompleted => status == PromptStatus.completed;
  bool get isSaved => status == PromptStatus.saved;

  factory Prompt.fromRow(Map<String, Object?> row) {
    return Prompt(
      id: row['id'] as String,
      text: row['text'] as String,
      category: row['category'] as String,
      notes: (row['notes'] as String?) ?? '',
      isCustom: ((row['is_custom'] as int?) ?? 0) == 1,
      status: (row['status'] as String?) ?? PromptStatus.fresh,
      createdAt: row['created_at'] as String,
      shownDate: row['shown_date'] as String?,
      completedAt: row['completed_at'] as String?,
    );
  }
}

/// Which candidate is today's prompt. Same date + same salt = same answer,
/// so the prompt of the day does not change when the app restarts.
int pickPromptIndex(String today, int salt, int count) {
  assert(count > 0);
  final int dateNumber = int.parse(today.replaceAll('-', ''));
  return (dateNumber + salt * 31) % count;
}
