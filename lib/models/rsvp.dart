import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Respuesta a un evento. Se guarda como 'yes' | 'no' | 'maybe'.
enum RsvpStatus {
  yes('Voy', Icons.check_circle_outline),
  maybe('Tal vez', Icons.help_outline),
  no('No voy', Icons.cancel_outlined);

  const RsvpStatus(this.label, this.icon);

  final String label;
  final IconData icon;

  static RsvpStatus? fromName(String? value) {
    for (final s in values) {
      if (s.name == value) return s;
    }
    return null;
  }
}

/// Documento `events/{eventId}/rsvps/{uid}` (un documento por usuario).
class Rsvp {
  const Rsvp({required this.uid, required this.name, required this.status});

  final String uid;
  final String name;
  final RsvpStatus status;

  static Rsvp? fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    final status = RsvpStatus.fromName(data['status'] as String?);
    if (status == null) return null;
    return Rsvp(
      uid: doc.id,
      name: (data['name'] as String?) ?? '',
      status: status,
    );
  }
}

/// Conteo de respuestas calculado en el cliente a partir del stream de rsvps.
class RsvpSummary {
  RsvpSummary(this.rsvps);

  final List<Rsvp> rsvps;

  int count(RsvpStatus s) => rsvps.where((r) => r.status == s).length;

  List<Rsvp> byStatus(RsvpStatus s) =>
      rsvps.where((r) => r.status == s).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  RsvpStatus? statusOf(String? uid) {
    for (final r in rsvps) {
      if (r.uid == uid) return r.status;
    }
    return null;
  }
}
