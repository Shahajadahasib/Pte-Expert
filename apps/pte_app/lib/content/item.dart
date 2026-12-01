import 'package:pte_core/pte_core.dart';

/// A question-bank item as delivered to the client.
///
/// In Exam Mode the server will omit [answerKey], [modelAnswer] and
/// [explanation] (see docs/06-api-design.md). That is why they are optional
/// here, and why widgets must never depend on them.
class Item {
  const Item({
    required this.id,
    required this.type,
    required this.version,
    required this.topic,
    required this.content,
    this.answerKey,
    this.modelAnswer,
    this.explanation,
    this.licence,
    this.reviewStatus,
    this.difficulty,
  });

  final String id;
  final TaskType type;
  final int version;
  final String topic;
  final Map<String, Object?> content;
  final Map<String, Object?>? answerKey;
  final String? modelAnswer;
  final Map<String, Object?>? explanation;
  final String? licence;
  final String? reviewStatus;

  /// Author's difficulty estimate (0-1), not a calibrated measure.
  final double? difficulty;

  TaskSpec get spec => taskSpecs[type]!;

  factory Item.fromJson(Map<String, Object?> j) => Item(
    id: j['id'] as String,
    type: TaskType.values.byName(j['type'] as String),
    version: j['version'] as int,
    topic: j['topic'] as String? ?? '',
    content: (j['content'] as Map).cast<String, Object?>(),
    answerKey: (j['answer_key'] as Map?)?.cast<String, Object?>(),
    modelAnswer: j['model_answer'] as String?,
    explanation: (j['explanation'] as Map?)?.cast<String, Object?>(),
    licence: j['licence'] as String?,
    reviewStatus: j['review_status'] as String?,
    difficulty: (j['difficulty_authored'] as num?)?.toDouble(),
  );

  /// A copy without anything that would help a candidate during an exam.
  Item forExam() => Item(
    id: id,
    type: type,
    version: version,
    topic: topic,
    content: content,
  );

  // Typed accessors for content fields used by the widgets.
  String get passage => content['passage'] as String? ?? '';
  String get question => content['question'] as String? ?? '';
  String get prompt => content['prompt'] as String? ?? '';
  Map<String, String> get options =>
      (content['options'] as Map? ?? const {}).cast<String, String>();
  Map<String, String> get paragraphs =>
      (content['paragraphs'] as Map? ?? const {}).cast<String, String>();
  List<String> get shuffled =>
      (content['shuffled'] as List? ?? const []).cast<String>();
  List<String> get segments =>
      (content['segments'] as List? ?? const []).cast<String>();
  List<String> get wordBank =>
      (content['word_bank'] as List? ?? const []).cast<String>();
  List<List<String>> get blankOptions => [
    for (final o in content['options'] as List? ?? const [])
      (o as List).cast<String>(),
  ];
  int get blankCount => segments.isEmpty ? 0 : segments.length - 1;
}
