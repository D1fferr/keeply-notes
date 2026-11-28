import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/note_entity.dart';
import 'package:mindcue_notes/features/reminders/domain/reminder_entity.dart';
import '../utils/quill_delta_helper.dart';/// Card component rendering a single note item in list and grid views.
///
/// Displays:
/// - Note title (bold)
/// - Plain text snippet extracted from Delta JSON
/// - Pinned status indicator
/// - Active reminder indicator & scheduled time
/// - Last modified timestamp
/// - Context menu for pin, move, and delete actions
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    this.reminder,
    this.reminderStream,
    required this.onTap,
    required this.onTogglePin,
    required this.onDelete,
    this.onMove,
    this.onToggleProtection,
    this.isSessionUnlocked = false,
  });

  final NoteEntity note;
  final ReminderEntity? reminder;
  final Stream<ReminderEntity?>? reminderStream;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onDelete;
  final VoidCallback? onMove;
  final VoidCallback? onToggleProtection;
  final bool isSessionUnlocked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isContentHidden = note.isProtected && !isSessionUnlocked;
    final snippet = isContentHidden
        ? ''
        : QuillDeltaHelper.extractPlainText(note.contentJson);
    final dateFormat = DateFormat('MMM d, y • HH:mm');
    final formattedDate = dateFormat.format(note.updatedAt.toLocal());

    // Theme-aware colours
    final textPrimary = colorScheme.onSurface;
    final textSecondary = colorScheme.onSurfaceVariant;
    final textHint = isDark ? AppColors.textHintDark : AppColors.textHintLight;
    final pinBorderColor = AppColors.primaryWarm.withOpacity(0.5);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: note.isPinned
              ? pinBorderColor
              : Colors.transparent,
          width: note.isPinned ? 1.5 : 0,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: () => _showContextMenu(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row: Title + Pin indicator + More menu
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      note.title.isEmpty ? 'Untitled Note' : note.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (note.isProtected) ...[
                    const SizedBox(width: 6),
                    Icon(
                      isSessionUnlocked
                          ? Icons.lock_open_rounded
                          : Icons.lock_rounded,
                      size: 16,
                      color: AppColors.primaryWarmDark,
                    ),
                  ],
                  if (note.isPinned) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.push_pin_rounded,
                      size: 16,
                      color: AppColors.primaryWarmDark,
                    ),
                  ],
                  if (reminderStream != null || reminder != null)
                    _LiveReminderBuilder(
                      reminderStream: reminderStream,
                      reminder: reminder,
                      builder: (context, rem, isPassed) {
                        if (rem == null || !rem.isEnabled) {
                          return const SizedBox.shrink();
                        }
                        final reminderColor = isPassed
                            ? AppColors.reminderExpired
                            : AppColors.reminderActive;
                        return Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Icon(
                            isPassed
                                ? Icons.notifications_none_rounded
                                : Icons.notifications_active_rounded,
                            size: 16,
                            color: reminderColor,
                          ),
                        );
                      },
                    ),
                  const SizedBox(width: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _showContextMenu(context),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.more_vert_rounded,
                        size: 18,
                        color: textSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              // Content snippet or protected placeholder
              if (isContentHidden) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 14,
                      color: textHint,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Protected note • Verify identity to unlock',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: textHint,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ] else if (snippet.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  snippet,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: textSecondary,
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],

              const SizedBox(height: 10),

              // Footer: Date & Reminder indicator
              Row(
                children: [
                  Text(
                    formattedDate,
                    style: TextStyle(
                      fontSize: 11,
                      color: textHint,
                    ),
                  ),
                  if (reminderStream != null || reminder != null)
                    _LiveReminderBuilder(
                      reminderStream: reminderStream,
                      reminder: reminder,
                      builder: (context, rem, isPassed) {
                        if (rem == null || !rem.isEnabled) {
                          return const SizedBox.shrink();
                        }
                        final remFormatted = DateFormat('MMM d, HH:mm')
                            .format(rem.startDateTime.toLocal());
                        final reminderColor = isPassed
                            ? AppColors.reminderExpired
                            : AppColors.reminderActive;
                        return Padding(
                          padding: const EdgeInsets.only(left: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isPassed
                                    ? Icons.alarm_off_rounded
                                    : Icons.alarm_rounded,
                                size: 12,
                                color: reminderColor,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                remFormatted,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: reminderColor,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showContextMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 8, bottom: 4),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: [
                  const Icon(Icons.description_outlined,
                      color: AppColors.primaryWarmDark),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      note.title.isEmpty ? 'Untitled Note' : note.title,
                      style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(
                note.isPinned
                    ? Icons.push_pin_outlined
                    : Icons.push_pin_rounded,
                color: Theme.of(ctx).colorScheme.onSurface,
                size: 22,
              ),
              title: Text(note.isPinned ? 'Unpin note' : 'Pin note'),
              onTap: () {
                Navigator.of(ctx).pop();
                onTogglePin();
              },
            ),
            if (onToggleProtection != null)
              ListTile(
                leading: Icon(
                  note.isProtected
                      ? Icons.lock_open_rounded
                      : Icons.lock_outline_rounded,
                  color: Theme.of(ctx).colorScheme.onSurface,
                  size: 22,
                ),
                title: Text(note.isProtected ? 'Remove protection' : 'Lock note'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onToggleProtection?.call();
                },
              ),
            if (onMove != null)
              ListTile(
                leading: Icon(
                  Icons.drive_file_move_outlined,
                  color: Theme.of(ctx).colorScheme.onSurface,
                  size: 22,
                ),
                title: const Text('Move note'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onMove?.call();
                },
              ),
            ListTile(
              leading: Icon(
                Icons.delete_outline_rounded,
                color: Theme.of(ctx).colorScheme.error,
                size: 22,
              ),
              title: Text(
                'Delete note',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                onDelete();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// A reactive reminder widget that listens to both DB stream updates and clock ticks,
/// ensuring the icon/color changes to expired (yellow) the instant the scheduled time arrives
/// or when the user returns to the app from the background.
class _LiveReminderBuilder extends StatefulWidget {
  const _LiveReminderBuilder({
    this.reminder,
    this.reminderStream,
    required this.builder,
  });

  final ReminderEntity? reminder;
  final Stream<ReminderEntity?>? reminderStream;
  final Widget Function(BuildContext context, ReminderEntity? reminder, bool isPassed) builder;

  @override
  State<_LiveReminderBuilder> createState() => _LiveReminderBuilderState();
}

class _LiveReminderBuilderState extends State<_LiveReminderBuilder>
    with WidgetsBindingObserver {
  ReminderEntity? _currentReminder;
  StreamSubscription<ReminderEntity?>? _subscription;
  Timer? _expiryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentReminder = widget.reminder;
    _subscribe();
    _scheduleExpiryCheck();
  }

  @override
  void didUpdateWidget(_LiveReminderBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reminder != widget.reminder) {
      _currentReminder = widget.reminder;
    }
    if (oldWidget.reminderStream != widget.reminderStream) {
      _subscribe();
    }
    _scheduleExpiryCheck();
  }

  void _subscribe() {
    _subscription?.cancel();
    if (widget.reminderStream != null) {
      _subscription = widget.reminderStream!.listen((rem) {
        if (mounted) {
          setState(() {
            _currentReminder = rem;
          });
          _scheduleExpiryCheck();
        }
      });
    }
  }

  void _scheduleExpiryCheck() {
    _expiryTimer?.cancel();
    final rem = _currentReminder;
    if (rem == null || !rem.isEnabled || rem.repeatType != RepeatType.none) {
      return;
    }
    final remaining = rem.startDateTime.difference(DateTime.now());
    if (remaining > Duration.zero) {
      _expiryTimer = Timer(remaining + const Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() {});
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted) {
        setState(() {});
      }
      _scheduleExpiryCheck();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    _expiryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rem = _currentReminder;
    final isPassed = rem?.isPassed ?? false;
    return widget.builder(context, rem, isPassed);
  }
}
