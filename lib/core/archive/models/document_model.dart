/// A company policy, or a letter HR sent to this person.
class DocumentModel {
  final String id;
  final String name;
  final String category;
  final String description;
  final DateTime? date;
  final bool needsAcknowledgement;

  const DocumentModel({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.date,
    required this.needsAcknowledgement,
  });

  static const policies = 'Policies';
  static const received = 'Received';

  /// From `GET /documents/me`, newest first.
  static List<DocumentModel> listFrom(Map<String, dynamic> response) {
    List<DocumentModel> read(String key, String category, String dateField) {
      final raw = response[key];
      if (raw is! List) return [];
      return raw.whereType<Map>().map((d) {
        return DocumentModel(
          id: '${d['id']}',
          name: d['title']?.toString() ?? 'Document',
          category: category,
          description: (d['description'] ?? d['message'] ?? '').toString(),
          date: DateTime.tryParse('${d[dateField]}')?.toLocal(),
          needsAcknowledgement:
              d['requireAcknowledgement'] == true &&
              d['acknowledgedAt'] == null,
        );
      }).toList();
    }

    final oldest = DateTime.fromMillisecondsSinceEpoch(0);
    return [
      ...read('policies', policies, 'publishedAt'),
      ...read('received', received, 'sentAt'),
    ]..sort((a, b) => (b.date ?? oldest).compareTo(a.date ?? oldest));
  }
}
