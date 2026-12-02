import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../../core/validators.dart';
import '../../data/auth_repository.dart';
import '../../data/group_repository.dart';

/// Contenedor común de los formularios en bottom sheet.
class _SheetScaffold extends StatelessWidget {
  const _SheetScaffold({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }
}

Widget _errorText(BuildContext context, String? error) {
  if (error == null) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      error,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

Widget _submitButton({
  required bool loading,
  required VoidCallback onPressed,
  required String label,
}) {
  return Padding(
    padding: const EdgeInsets.only(top: 16),
    child: FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      child: loading
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    ),
  );
}

class CreateGroupSheet extends ConsumerStatefulWidget {
  const CreateGroupSheet({super.key});

  @override
  ConsumerState<CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends ConsumerState<CreateGroupSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final id = await ref
          .read(groupRepositoryProvider)
          .createGroup(
            uid: uid,
            name: _name.text,
            description: _description.text,
          );
      if (mounted) Navigator.of(context).pop(id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: _SheetScaffold(
        title: 'Nuevo grupo',
        children: [
          TextFormField(
            controller: _name,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nombre del grupo'),
            textCapitalization: TextCapitalization.sentences,
            validator: Validators.requiredText('El nombre', max: 60),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _description,
            decoration: const InputDecoration(
              labelText: 'Descripción (opcional)',
            ),
            textCapitalization: TextCapitalization.sentences,
            maxLines: 3,
            validator: Validators.optionalText(max: 300),
          ),
          _errorText(context, _error),
          _submitButton(
            loading: _loading,
            onPressed: _submit,
            label: 'Crear grupo',
          ),
        ],
      ),
    );
  }
}

class JoinGroupSheet extends ConsumerStatefulWidget {
  const JoinGroupSheet({super.key});

  @override
  ConsumerState<JoinGroupSheet> createState() => _JoinGroupSheetState();
}

class _JoinGroupSheetState extends ConsumerState<JoinGroupSheet> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final id = await ref
          .read(groupRepositoryProvider)
          .joinByCode(uid: uid, code: _code.text);
      if (mounted) Navigator.of(context).pop(id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: _SheetScaffold(
        title: 'Unirse a un grupo',
        children: [
          TextFormField(
            controller: _code,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Código de invitación',
              hintText: 'Ej. K7QX2M',
              prefixIcon: Icon(Icons.vpn_key_outlined),
            ),
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            maxLength: 6,
            validator: Validators.inviteCode,
            onFieldSubmitted: (_) => _submit(),
          ),
          _errorText(context, _error),
          _submitButton(loading: _loading, onPressed: _submit, label: 'Unirme'),
        ],
      ),
    );
  }
}
