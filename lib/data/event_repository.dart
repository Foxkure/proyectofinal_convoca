import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/announcement.dart';
import '../models/event.dart';
import '../models/rsvp.dart';
import 'firebase_providers.dart';

class EventRepository {
  EventRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _events =>
      _db.collection('events');

  CollectionReference<Map<String, dynamic>> _rsvps(String eventId) =>
      _events.doc(eventId).collection('rsvps');

  CollectionReference<Map<String, dynamic>> _announcements(String eventId) =>
      _events.doc(eventId).collection('announcements');

  /// Eventos de un grupo en tiempo real (snapshots()).
  /// Se ordena en el cliente para no requerir un índice compuesto.
  Stream<List<GroupEvent>> watchGroupEvents(String groupId) {
    return _events.where('groupId', isEqualTo: groupId).snapshots().map((snap) {
      final events = snap.docs.map(GroupEvent.fromDoc).toList();
      events.sort((a, b) => a.startsAt.compareTo(b.startsAt));
      return events;
    });
  }

  Stream<GroupEvent?> watchEvent(String eventId) => _events
      .doc(eventId)
      .snapshots()
      .map((snap) => snap.exists ? GroupEvent.fromDoc(snap) : null);

  /// Crea un evento (las reglas verifican que el usuario sea admin del grupo).
  Future<String> createEvent({
    required String groupId,
    required String uid,
    required String title,
    required String description,
    required String location,
    required DateTime startsAt,
  }) async {
    final ref = await _events.add({
      'groupId': groupId,
      'title': title.trim(),
      'description': description.trim(),
      'location': location.trim(),
      'startsAt': Timestamp.fromDate(startsAt),
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> updateEvent({
    required String eventId,
    required String title,
    required String description,
    required String location,
    required DateTime startsAt,
  }) {
    return _events.doc(eventId).update({
      'title': title.trim(),
      'description': description.trim(),
      'location': location.trim(),
      'startsAt': Timestamp.fromDate(startsAt),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------- RSVPs ----------

  Stream<RsvpSummary> watchRsvps(String eventId) {
    return _rsvps(eventId).snapshots().map(
      (snap) => RsvpSummary(snap.docs.map(Rsvp.fromDoc).nonNulls.toList()),
    );
  }

  /// Un documento por usuario (id = uid): responder de nuevo sobrescribe.
  Future<void> setRsvp({
    required String eventId,
    required String uid,
    required String name,
    required RsvpStatus status,
  }) {
    return _rsvps(eventId).doc(uid).set({
      'status': status.name,
      'name': name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> clearRsvp({required String eventId, required String uid}) =>
      _rsvps(eventId).doc(uid).delete();

  // ---------- Anuncios ----------

  Stream<List<Announcement>> watchAnnouncements(String eventId) {
    return _announcements(eventId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(Announcement.fromDoc).toList());
  }

  Future<void> postAnnouncement({
    required String eventId,
    required String uid,
    required String authorName,
    required String text,
  }) {
    return _announcements(eventId).add({
      'text': text.trim(),
      'authorId': uid,
      'authorName': authorName,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteAnnouncement({
    required String eventId,
    required String announcementId,
  }) => _announcements(eventId).doc(announcementId).delete();
}

final eventRepositoryProvider = Provider<EventRepository>(
  (ref) => EventRepository(ref.watch(firestoreProvider)),
);

final groupEventsProvider = StreamProvider.autoDispose
    .family<List<GroupEvent>, String>(
      (ref, groupId) =>
          ref.watch(eventRepositoryProvider).watchGroupEvents(groupId),
    );

final eventProvider = StreamProvider.autoDispose.family<GroupEvent?, String>(
  (ref, eventId) => ref.watch(eventRepositoryProvider).watchEvent(eventId),
);

final rsvpsProvider = StreamProvider.autoDispose.family<RsvpSummary, String>(
  (ref, eventId) => ref.watch(eventRepositoryProvider).watchRsvps(eventId),
);

final announcementsProvider = StreamProvider.autoDispose
    .family<List<Announcement>, String>(
      (ref, eventId) =>
          ref.watch(eventRepositoryProvider).watchAnnouncements(eventId),
    );
