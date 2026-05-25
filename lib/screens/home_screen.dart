import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/reminder.dart';
import '../services/notification_service.dart';
import '../services/reminder_repository.dart';
import 'add_reminder_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static final _dateTimeFmt = DateFormat('dd.MM.yyyy HH:mm');
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ReminderRepository.instance.addListener(_onRepo);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkNotifications());
    // Статус «предстоящее» завязан на DateTime.now() — обновить раз в секунду.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    ReminderRepository.instance.removeListener(_onRepo);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
    }
  }

  void _onRepo() => setState(() {});

  Future<void> _checkNotifications() async {
    final enabled = await NotificationService.areNotificationsEnabled();
    if (!enabled && mounted) {
      ScaffoldMessenger.of(context).showMaterialBanner(
        MaterialBanner(
          content: const Text(
            'Уведомления отключены. Включите их в настройках приложения, '
            'чтобы получать напоминания в нужное время.',
          ),
          leading: const Icon(Icons.notifications_off_outlined),
          actions: [
            TextButton(
              onPressed: () async {
                ScaffoldMessenger.of(context).hideCurrentMaterialBanner();
                await NotificationService.requestAndroidPermissions();
                await _checkNotifications();
              },
              child: const Text('Запросить'),
            ),
            TextButton(
              onPressed: () =>
                  ScaffoldMessenger.of(context).hideCurrentMaterialBanner(),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _confirmDelete(Reminder r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить напоминание?'),
        content: Text('«${r.title}» будет удалено, уведомление отменено.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await NotificationService.cancel(r.id);
    await ReminderRepository.instance.delete(r.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Напоминание удалено')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ReminderRepository.instance;
    final items = repo.reminders;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Напоминания'),
        actions: [
          IconButton(
            tooltip: 'Проверить разрешения',
            onPressed: () async {
              await NotificationService.requestAndroidPermissions();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).hideCurrentMaterialBanner();
              await _checkNotifications();
            },
            icon: const Icon(Icons.notifications_active_outlined),
          ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Text(
                'Пока нет напоминаний.\nНажмите «+», чтобы создать.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final r = items[i];
                return _ReminderTile(
                  reminder: r,
                  dateTimeLabel: _dateTimeFmt.format(r.scheduledAt),
                  onDelete: () => _confirmDelete(r),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final added = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const AddReminderScreen()),
          );
          if (!context.mounted) return;
          if (added == true) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Напоминание добавлено')),
            );
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({
    required this.reminder,
    required this.dateTimeLabel,
    required this.onDelete,
  });

  final Reminder reminder;
  final String dateTimeLabel;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final future = !reminder.isPast;
    final colorScheme = Theme.of(context).colorScheme;

    final borderColor = future ? colorScheme.primary : colorScheme.outline;
    final bg = future
        ? colorScheme.primaryContainer.withValues(alpha: 0.35)
        : colorScheme.surfaceContainerHighest.withValues(alpha: 0.6);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor, width: future ? 1.5 : 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  future ? Icons.schedule : Icons.history,
                  size: 22,
                  color: future ? colorScheme.primary : colorScheme.outline,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reminder.title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      if (reminder.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          reminder.description,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        dateTimeLabel,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        future ? 'Предстоящее' : 'Прошедшее',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: future
                                  ? colorScheme.primary
                                  : colorScheme.outline,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Удалить',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
