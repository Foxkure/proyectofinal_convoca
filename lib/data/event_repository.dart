import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/event.dart';
import 'firebase_providers.dart';

class EventRepository {
  EventRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _events =>
      _db.collection('events');

  /// Eventos de un grupo en tiempo real (snapshots()).
  /// Se ordena en el cliente para no requerir un índice compuesto.
  Stream<List<GroupEvent>> watchGroupEvents(String groupId) {
    return _events.where('groupId', isEqualTo: groupId).snapshots().map((snap) {
      final events = snap.docs.map(GroupEvent.fromDoc).toList();
      events.sort((a, b) => a.startsAt.compareTo(b.startsAt));
      return events;
    });
  }
}

final eventRepositoryProvider = Provider<EventRepository>(
  (ref) => EventRepository(ref.watch(firestoreProvider)),
);

final groupEventsProvider = StreamProvider.autoDispose
    .family<List<GroupEvent>, String>(
      (ref, groupId) =>
          ref.watch(eventRepositoryProvider).watchGroupEvents(groupId),
    );
