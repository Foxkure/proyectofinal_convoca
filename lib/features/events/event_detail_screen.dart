import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../core/widgets.dart';
import '../../data/auth_repository.dart';
import '../../data/event_repository.dart';
import '../../data/group_repository.dart';
import '../../data/user_repository.dart';
import '../../models/announcement.dart';
import '../../models/event.dart';
import '../../models/rsvp.dart';

/// "Detalle de evento": información, RSVP con conteos en vivo y anuncios.
class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen({
    super.key,
    required this.groupId,
    required this.eventId,
  });

  final String groupId;
  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventAsync = ref.watch(eventProvider(eventId));
    final uid = ref.watch(currentUidProvider);
    final isAdmin =
        ref.watch(groupProvider(groupId)).value?.isAdmin(uid) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle del evento'),
        actions: [
          if (isAdmin && eventAsync.value != null)
            IconButton(
              tooltip: 'Editar evento',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () =>
                  context.push('/groups/$groupId/events/$eventId/edit'),
            ),
        ],
      ),
      body: eventAsync.when(
        loading: () => loadingView,
        error: (e, _) => ErrorView(error: e),
        data: (event) {
          if (event == null) {
            return const EmptyState(
              icon: Icons.event_busy,
              title: 'Este evento ya no existe',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _EventInfoCard(event: event),
              const SizedBox(height: 16),
              _RsvpSection(eventId: eventId),
              const SizedBox(height: 24),
              _AnnouncementsSection(eventId: eventId, isAdmin: isAdmin),
            ],
          );
        },
      ),
    );
  }
}

class _EventInfoCard extends StatelessWidget {
  const _EventInfoCard({required this.event});
  final GroupEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(event.title, style: theme.textTheme.headlineSmall),
            if (event.isPast)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Este evento ya pasó',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            _InfoRow(
              icon: Icons.schedule,
              text: formatDateTimeLong(context, event.startsAt),
            ),
            if (event.location.isNotEmpty)
              _InfoRow(icon: Icons.place_outlined, text: event.location),
            if (event.description.isNotEmpty) ...[
              const Divider(height: 24),
              Text(event.description, style: theme.textTheme.bodyLarge),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- RSVP

class _RsvpSection extends ConsumerStatefulWidget {
  const _RsvpSection({required this.eventId});
  final String eventId;

  @override
  ConsumerState<_RsvpSection> createState() => _RsvpSectionState();
}

class _RsvpSectionState extends ConsumerState<_RsvpSection> {
  bool _saving = false;

  Future<void> _answer(RsvpStatus? status) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final repo = ref.read(eventRepositoryProvider);
    setState(() => _saving = true);
    try {
      if (status == null) {
        await repo.clearRsvp(eventId: widget.eventId, uid: uid);
      } else {
        await repo.setRsvp(
          eventId: widget.eventId,
          uid: uid,
          name: ref.read(currentDisplayNameProvider),
          status: status,
        );
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uid = ref.watch(currentUidProvider);
    final summaryAsync = ref.watch(rsvpsProvider(widget.eventId));
    final summary = summaryAsync.value;
    final myStatus = summary?.statusOf(uid);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('¿Asistirás?', style: theme.textTheme.titleMedium),
            const SizedBox(width: 12),
            if (_saving)
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SegmentedButton<RsvpStatus>(
          emptySelectionAllowed: true,
          showSelectedIcon: false,
          segments: [
            for (final s in RsvpStatus.values)
              ButtonSegment(value: s, label: Text(s.label), icon: Icon(s.icon)),
          ],
          selected: {?myStatus},
          onSelectionChanged: _saving || summary == null
              ? null
              : (sel) => _answer(sel.isEmpty ? null : sel.first),
        ),
        const SizedBox(height: 16),
        summaryAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text(friendlyError(e)),
          data: (s) => _RsvpCounts(summary: s),
        ),
      ],
    );
  }
}

class _RsvpCounts extends StatelessWidget {
  const _RsvpCounts({required this.summary});
  final RsvpSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = {
      RsvpStatus.yes: theme.colorScheme.primaryContainer,
      RsvpStatus.maybe: theme.colorScheme.tertiaryContainer,
      RsvpStatus.no: theme.colorScheme.surfaceContainerHighest,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final s in RsvpStatus.values)
              Expanded(
                child: Card(
                  color: colors[s],
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          transitionBuilder: (child, anim) =>
                              ScaleTransition(scale: anim, child: child),
                          child: Text(
                            '${summary.count(s)}',
                            key: ValueKey('${s.name}-${summary.count(s)}'),
                            style: theme.textTheme.headlineMedium,
                          ),
                        ),
                        Text(s.label, style: theme.textTheme.labelLarge),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (summary.rsvps.isNotEmpty)
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            title: const Text('Ver quién respondió'),
            children: [
              for (final s in RsvpStatus.values)
                for (final r in summary.byStatus(s))
                  ListTile(
                    dense: true,
                    leading: Icon(s.icon),
                    title: Text(r.name.isEmpty ? 'Sin nombre' : r.name),
                    trailing: Text(s.label),
                  ),
            ],
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Anuncios

class _AnnouncementsSection extends ConsumerWidget {
  const _AnnouncementsSection({required this.eventId, required this.isAdmin});

  final String eventId;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final announcementsAsync = ref.watch(announcementsProvider(eventId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.campaign_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Text('Anuncios', style: theme.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        if (isAdmin) ...[
          _AnnouncementComposer(eventId: eventId),
          const SizedBox(height: 8),
        ],
        announcementsAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text(friendlyError(e)),
          data: (list) {
            if (list.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Sin anuncios por ahora.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return Column(
              children: [
                for (final a in list)
                  _AnnouncementCard(
                    eventId: eventId,
                    announcement: a,
                    canDelete: isAdmin,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AnnouncementComposer extends ConsumerStatefulWidget {
  const _AnnouncementComposer({required this.eventId});
  final String eventId;

  @override
  ConsumerState<_AnnouncementComposer> createState() =>
      _AnnouncementComposerState();
}

class _AnnouncementComposerState extends ConsumerState<_AnnouncementComposer> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    final uid = ref.read(currentUidProvider);
    if (text.isEmpty || uid == null) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(eventRepositoryProvider)
          .postAnnouncement(
            eventId: widget.eventId,
            uid: uid,
            authorName: ref.read(currentDisplayNameProvider),
            text: text,
          );
      _controller.clear();
      if (mounted) FocusScope.of(context).unfocus();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      enabled: !_sending,
      maxLength: 500,
      minLines: 1,
      maxLines: 4,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        hintText: 'Escribe un anuncio para el grupo…',
        suffixIcon: _sending
            ? const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : IconButton(
                tooltip: 'Publicar',
                icon: const Icon(Icons.send),
                onPressed: _send,
              ),
      ),
    );
  }
}

class _AnnouncementCard extends ConsumerWidget {
  const _AnnouncementCard({
    required this.eventId,
    required this.announcement,
    required this.canDelete,
  });

  final String eventId;
  final Announcement announcement;
  final bool canDelete;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar anuncio?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(eventRepositoryProvider)
          .deleteAnnouncement(
            eventId: eventId,
            announcementId: announcement.id,
          );
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final created = announcement.createdAt;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(announcement.text, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 6),
                  Text(
                    '${announcement.authorName} · '
                    '${created == null ? 'Enviando…' : formatDateTimeShort(context, created)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (canDelete)
              IconButton(
                tooltip: 'Eliminar',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, ref),
              ),
          ],
        ),
      ),
    );
  }
}
