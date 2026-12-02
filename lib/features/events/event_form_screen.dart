import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../core/validators.dart';
import '../../core/widgets.dart';
import '../../data/auth_repository.dart';
import '../../data/event_repository.dart';
import '../../data/group_repository.dart';
import '../../models/event.dart';

/// "Crear evento" (y editar si se pasa [eventId]). Solo para admins del grupo:
/// la UI lo comprueba aquí y las reglas de Firestore lo garantizan.
class EventFormScreen extends ConsumerWidget {
  const EventFormScreen({super.key, required this.groupId, this.eventId});

  final String groupId;
  final String? eventId;

  bool get isEditing => eventId != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider);
    final groupAsync = ref.watch(groupProvider(groupId));
    final title = isEditing ? 'Editar evento' : 'Crear evento';

    Widget body = groupAsync.when(
      loading: () => loadingView,
      error: (e, _) => ErrorView(error: e),
      data: (group) {
        if (group == null || !group.isAdmin(uid)) {
          return const EmptyState(
            icon: Icons.lock_outline,
            title:
                'Solo los administradores del grupo pueden crear o '
                'editar eventos',
          );
        }
        if (!isEditing) return _EventForm(groupId: groupId);

        final eventAsync = ref.watch(eventProvider(eventId!));
        return eventAsync.when(
          loading: () => loadingView,
          error: (e, _) => ErrorView(error: e),
          data: (event) => event == null
              ? const EmptyState(
                  icon: Icons.event_busy,
                  title: 'Este evento ya no existe',
                )
              : _EventForm(groupId: groupId, initial: event),
        );
      },
    );

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: body,
    );
  }
}

class _EventForm extends ConsumerStatefulWidget {
  const _EventForm({required this.groupId, this.initial});

  final String groupId;
  final GroupEvent? initial;

  @override
  ConsumerState<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends ConsumerState<_EventForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _location;
  DateTime? _date;
  TimeOfDay? _time;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    _title = TextEditingController(text: e?.title);
    _description = TextEditingController(text: e?.description);
    _location = TextEditingController(text: e?.location);
    if (e != null) {
      _date = DateUtils.dateOnly(e.startsAt);
      _time = TimeOfDay.fromDateTime(e.startsAt);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    super.dispose();
  }

  DateTime? get _startsAt {
    if (_date == null || _time == null) return null;
    return DateTime(
      _date!.year,
      _date!.month,
      _date!.day,
      _time!.hour,
      _time!.minute,
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    // Al editar un evento pasado se permite conservar su fecha original.
    final first = _date != null && _date!.isBefore(today) ? _date! : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: first,
      lastDate: DateTime(now.year + 2, 12, 31),
      helpText: 'Fecha del evento',
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 19, minute: 0),
      helpText: 'Hora del evento',
    );
    if (picked != null) setState(() => _time = picked);
  }

  String? _validateSchedule() {
    final startsAt = _startsAt;
    if (startsAt == null) return 'Elige la fecha y la hora del evento';
    final changed = widget.initial?.startsAt != startsAt;
    if (changed && startsAt.isBefore(DateTime.now())) {
      return 'La fecha y hora deben ser futuras';
    }
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final formOk = _formKey.currentState!.validate();
    final scheduleError = _validateSchedule();
    setState(() => _error = scheduleError);
    if (!formOk || scheduleError != null) return;

    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    setState(() => _saving = true);
    final repo = ref.read(eventRepositoryProvider);
    try {
      if (_isEditing) {
        await repo.updateEvent(
          eventId: widget.initial!.id,
          title: _title.text,
          description: _description.text,
          location: _location.text,
          startsAt: _startsAt!,
        );
        if (!mounted) return;
        showSnack(context, 'Evento actualizado');
        context.pop();
      } else {
        final id = await repo.createEvent(
          groupId: widget.groupId,
          uid: uid,
          title: _title.text,
          description: _description.text,
          location: _location.text,
          startsAt: _startsAt!,
        );
        if (!mounted) return;
        showSnack(context, 'Evento creado');
        context.pushReplacement('/groups/${widget.groupId}/events/$id');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(
              labelText: 'Título',
              prefixIcon: Icon(Icons.title),
            ),
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            validator: Validators.requiredText('El título'),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _PickerField(
                  label: 'Fecha',
                  icon: Icons.calendar_today,
                  value: _date == null ? null : formatDate(context, _date!),
                  onTap: _saving ? null : _pickDate,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _PickerField(
                  label: 'Hora',
                  icon: Icons.access_time,
                  value: _time == null
                      ? null
                      : MaterialLocalizations.of(
                          context,
                        ).formatTimeOfDay(_time!),
                  onTap: _saving ? null : _pickTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _location,
            decoration: const InputDecoration(
              labelText: 'Lugar (opcional)',
              prefixIcon: Icon(Icons.place_outlined),
            ),
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            validator: Validators.optionalText(max: 150),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _description,
            decoration: const InputDecoration(
              labelText: 'Descripción (opcional)',
              alignLabelWithHint: true,
            ),
            textCapitalization: TextCapitalization.sentences,
            minLines: 3,
            maxLines: 6,
            validator: Validators.optionalText(max: 1000),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: _saving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: Text(_isEditing ? 'Guardar cambios' : 'Crear evento'),
          ),
        ],
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.icon,
    required this.value,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        isEmpty: value == null,
        child: Text(value ?? ''),
      ),
    );
  }
}
