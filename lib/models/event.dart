import 'package:cloud_firestore/cloud_firestore.dart';

/// Documento `events/{eventId}` (colección raíz, enlazado por `groupId`).
class GroupEvent {
  const GroupEvent({
    required this.id,
    required this.groupId,
    required this.title,
    required this.description,
    required this.location,
    required this.startsAt,
    required this.createdBy,
  });

  final String id;
  final String groupId;
  final String title;
  final String description;
  final String location;
  final DateTime startsAt;
  final String createdBy;

  bool get isPast => startsAt.isBefore(DateTime.now());

  factory GroupEvent.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return GroupEvent(
      id: doc.id,
      groupId: (data['groupId'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      location: (data['location'] as String?) ?? '',
      startsAt: (data['startsAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: (data['createdBy'] as String?) ?? '',
    );
  }
}
