import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets.dart';
import '../../data/auth_repository.dart';
import '../../data/group_repository.dart';
import '../../models/group.dart';
import 'group_forms.dart';

/// "Mis grupos": lista en tiempo real + crear grupo + unirse por código.
class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key});

  Future<void> _openCreate(BuildContext context) async {
    final groupId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const CreateGroupSheet(),
    );
    if (groupId != null && context.mounted) {
      showSnack(context, 'Grupo creado. ¡Comparte el código de invitación!');
    }
  }

  Future<void> _openJoin(BuildContext context) async {
    final groupId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const JoinGroupSheet(),
    );
    if (groupId != null && context.mounted) {
      showSnack(context, 'Te uniste al grupo.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(myGroupsProvider);
    final uid = ref.watch(currentUidProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis grupos'),
        actions: [
          IconButton(
            tooltip: 'Unirse con código',
            icon: const Icon(Icons.vpn_key_outlined),
            onPressed: () => _openJoin(context),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreate(context),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo grupo'),
      ),
      body: groups.when(
        loading: () => loadingView,
        error: (e, _) => ErrorView(error: e),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.group_outlined,
              title: 'Aún no perteneces a ningún grupo',
              message: 'Crea uno nuevo o únete con un código de invitación.',
              action: OutlinedButton.icon(
                onPressed: () => _openJoin(context),
                icon: const Icon(Icons.vpn_key_outlined),
                label: const Text('Unirme con código'),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) => GroupCard(
              group: list[i],
              uid: uid,
              onTap: () => context.push('/groups/${list[i].id}'),
            ),
          );
        },
      ),
    );
  }
}

class GroupCard extends StatelessWidget {
  const GroupCard({
    super.key,
    required this.group,
    required this.uid,
    this.onTap,
  });

  final Group group;
  final String? uid;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAdmin = group.isAdmin(uid);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          foregroundColor: theme.colorScheme.onPrimaryContainer,
          child: Text(
            group.name.isEmpty
                ? '?'
                : group.name.characters.first.toUpperCase(),
          ),
        ),
        title: Text(group.name, style: theme.textTheme.titleMedium),
        subtitle: Text(
          [
            '${group.memberCount} ${group.memberCount == 1 ? 'miembro' : 'miembros'}',
            if (isAdmin) 'Administrador',
          ].join(' · '),
        ),
        trailing: ActionChip(
          avatar: const Icon(Icons.copy, size: 16),
          label: Text(group.inviteCode),
          tooltip: 'Copiar código de invitación',
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: group.inviteCode));
            if (context.mounted) showSnack(context, 'Código copiado');
          },
        ),
      ),
    );
  }
}
