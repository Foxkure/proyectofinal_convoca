import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/formatters.dart';
import '../../core/widgets.dart';
import '../../data/auth_repository.dart';
import '../../data/event_repository.dart';
import '../../data/group_repository.dart';
import '../../models/event.dart';
import '../../models/group.dart';

/// "Eventos del grupo": lista en tiempo real de los eventos de un grupo.
class GroupEventsScreen extends ConsumerWidget {
  const GroupEventsScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupAsync = ref.watch(groupProvider(groupId));
    final uid = ref.watch(currentUidProvider);
    final group = groupAsync.value;
    final isAdmin = group?.isAdmin(uid) ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(group?.name ?? 'Eventos')),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/groups/$groupId/events/new'),
              icon: const Icon(Icons.event),
              label: const Text('Nuevo evento'),
            )
          : null,
      body: groupAsync.when(
        loading: () => loadingView,
        error: (e, _) => ErrorView(error: e),
        data: (group) {
          if (group == null) {
            return const EmptyState(
              icon: Icons.search_off,
              title: 'El grupo no existe',
            );
          }
          return _EventsBody(group: group, isAdmin: isAdmin);
        },
      ),
    );
  }
}

class _EventsBody extends ConsumerWidget {
  const _EventsBody({required this.group, required this.isAdmin});

  final Group group;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(groupEventsProvider(group.id));

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _GroupHeader(group: group)),
        ...eventsAsync.when(
          loading: () => [const SliverFillRemaining(child: loadingView)],
          error: (e, _) => [SliverFillRemaining(child: ErrorView(error: e))],
          data: (events) {
            if (events.isEmpty) {
              return [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.event_busy,
                    title: 'No hay eventos todavía',
                    message: isAdmin
                        ? 'Crea el primero con el botón "Nuevo evento".'
                        : 'Cuando un administrador cree un evento aparecerá aquí.',
                  ),
                ),
              ];
            }
            final upcoming = events.where((e) => !e.isPast).toList();
            final past = events
                .where((e) => e.isPast)
                .toList()
                .reversed
                .toList();
            return [
              if (upcoming.isNotEmpty) ...[
                const _SectionTitle('Próximos'),
                _EventSliverList(events: upcoming),
              ],
              if (past.isNotEmpty) ...[
                const _SectionTitle('Pasados'),
                _EventSliverList(events: past, dimmed: true),
              ],
              const SliverPadding(padding: EdgeInsets.only(bottom: 96)),
            ];
          },
        ),
      ],
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group});
  final Group group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (group.description.isNotEmpty) ...[
              Text(group.description, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                const Icon(Icons.people_outline, size: 20),
                const SizedBox(width: 8),
                Text(
                  '${group.memberCount} '
                  '${group.memberCount == 1 ? 'miembro' : 'miembros'}',
                ),
                const Spacer(),
                ActionChip(
                  avatar: const Icon(Icons.copy, size: 16),
                  label: Text('Código: ${group.inviteCode}'),
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: group.inviteCode),
                    );
                    if (context.mounted) showSnack(context, 'Código copiado');
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _EventSliverList extends StatelessWidget {
  const _EventSliverList({required this.events, this.dimmed = false});

  final List<GroupEvent> events;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.builder(
        itemCount: events.length,
        itemBuilder: (_, i) => Opacity(
          opacity: dimmed ? 0.6 : 1,
          child: EventTile(event: events[i]),
        ),
      ),
    );
  }
}

class EventTile extends StatelessWidget {
  const EventTile({super.key, required this.event});
  final GroupEvent event;

  static const _months = [
    'ENE',
    'FEB',
    'MAR',
    'ABR',
    'MAY',
    'JUN',
    'JUL',
    'AGO',
    'SEP',
    'OCT',
    'NOV',
    'DIC',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: () =>
            context.push('/groups/${event.groupId}/events/${event.id}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: Container(
          width: 52,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${event.startsAt.day}',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  height: 1,
                ),
              ),
              Text(
                _months[event.startsAt.month - 1],
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ],
          ),
        ),
        title: Text(event.title, style: theme.textTheme.titleMedium),
        subtitle: Text(
          [
            formatTime(context, event.startsAt),
            if (event.location.isNotEmpty) event.location,
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
