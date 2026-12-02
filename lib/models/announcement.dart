import 'package:cloud_firestore/cloud_firestore.dart';

/// Documento `events/{eventId}/announcements/{id}`.
class Announcement {
  const Announcement({
    required this.id,
    required this.text,
    required this.authorId,
    required this.authorName,
    required this.createdAt,
  });

  final String id;
  final String text;
  final String authorId;
  final String authorName;

  /// null mientras el servidor asigna la marca de tiempo (escritura pendiente).
  final DateTime? createdAt;

  factory Announcement.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return Announcement(
      id: doc.id,
      text: (data['text'] as String?) ?? '',
      authorId: (data['authorId'] as String?) ?? '',
      authorName: (data['authorName'] as String?) ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
