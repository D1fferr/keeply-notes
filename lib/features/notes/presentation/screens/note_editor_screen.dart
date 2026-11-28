import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/session_manager.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/attachment_entity.dart';
import '../../domain/note_entity.dart';
import '../../domain/usecases/attachment_usecases.dart';
import '../../domain/usecases/note_crud_usecases.dart';
import 'package:mindcue_notes/features/reminders/domain/reminder_entity.dart';
import 'package:mindcue_notes/features/reminders/domain/usecases/reminder_usecases.dart';
import 'package:mindcue_notes/features/reminders/presentation/widgets/reminder_picker_sheet.dart';
import '../utils/quill_delta_helper.dart';
import '../widgets/attachment_preview_bar.dart';
import '../widgets/note_formatting_toolbar.dart';

/// Full-screen rich text note editor with AES-256 encrypted media attachments.
///
/// Features:
/// - Title editing with large modern typography
/// - WYSIWYG Delta-based rich text editing via `flutter_quill`
/// - Custom minimalist formatting toolbar with image attachment action
/// - AES-256 encrypted image attachments (camera & gallery)
/// - In-memory decrypted image preview rendering
/// - Fullscreen zoomable image viewer with deletion
/// - Pin/unpin toggle
/// - Primary reminder scheduling and recurrence configuration
/// - Automatic save on exit if modified
/// - Explicit save checkmark with feedback
/// - Delete note action from context menu
class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({
    super.key,
    this.note,
    this.folderId,
    this.folderName,
    required this.createNote,
    required this.updateNote,
    required this.deleteNote,
    required this.saveAttachment,
    required this.getDecryptedAttachmentBytes,
    required this.watchNoteAttachments,
    required this.deleteAttachment,
    this.watchReminderForNote,
    this.setReminder,
    this.deleteReminder,
    this.getSubReminders,
    this.setSubReminders,
    this.sessionManager,
    this.onNoteSaved,
  });

  /// Existing note to edit, or `null` to create a new note.
  final NoteEntity? note;

  /// Folder where the note is placed (defaults to existing note's folder if null).
  final String? folderId;

  /// Human-readable folder name for display in the app bar.
  final String? folderName;

  final CreateNoteUseCase createNote;
  final UpdateNoteUseCase updateNote;
  final DeleteNoteUseCase deleteNote;

  final SaveAttachmentUseCase saveAttachment;
  final GetDecryptedAttachmentBytesUseCase getDecryptedAttachmentBytes;
  final WatchNoteAttachmentsUseCase watchNoteAttachments;
  final DeleteAttachmentUseCase deleteAttachment;

  final WatchReminderForNoteUseCase? watchReminderForNote;
  final SetReminderUseCase? setReminder;
  final DeleteReminderUseCase? deleteReminder;
  final GetSubRemindersUseCase? getSubReminders;
  final SetSubRemindersUseCase? setSubReminders;
  final SessionManager? sessionManager;

  /// Optional callback invoked after a successful save.
  final void Function(NoteEntity savedNote)? onNoteSaved;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen>
    with WidgetsBindingObserver {
  late final TextEditingController _titleController;
  late final QuillController _quillController;
  late final FocusNode _titleFocusNode;
  late final FocusNode _editorFocusNode;
  late final ScrollController _scrollController;
  final ImagePicker _imagePicker = ImagePicker();

  NoteEntity? _currentNote;
  late bool _isPinned;
  late bool _isProtected;
  bool _isSaving = false;
  bool _isDirty = false;

  List<AttachmentEntity> _attachments = [];
  StreamSubscription<List<AttachmentEntity>>? _attachmentsSub;

  ReminderEntity? _currentReminder;
  StreamSubscription<ReminderEntity?>? _reminderSub;
  Timer? _reminderExpiryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentNote = widget.note;
    _isPinned = widget.note?.isPinned ?? false;
    _isProtected = widget.note?.isProtected ?? false;

    _titleController = TextEditingController(text: widget.note?.title ?? '');
    _titleFocusNode = FocusNode();
    _editorFocusNode = FocusNode();
    _scrollController = ScrollController();

    // Initialize QuillController with note Delta JSON or blank doc
    final doc = QuillDeltaHelper.parseDocument(widget.note?.contentJson);
    _quillController = QuillController(
      document: doc,
      selection: const TextSelection.collapsed(offset: 0),
    );

    _titleController.addListener(_onContentChanged);
    _quillController.addListener(_onContentChanged);

    if (_currentNote != null) {
      _subscribeToAttachments(_currentNote!.id);
      _subscribeToReminder(_currentNote!.id);
    }

    // Auto-focus title if creating a new note
    if (widget.note == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _titleFocusNode.requestFocus();
      });
    }
  }

  void _subscribeToAttachments(String noteId) {
    _attachmentsSub?.cancel();
    _attachmentsSub = widget.watchNoteAttachments(noteId).listen((items) {
      if (mounted) {
        setState(() {
          _attachments = items;
        });
      }
    });
  }

  void _subscribeToReminder(String noteId) {
    if (widget.watchReminderForNote == null) return;
    _reminderSub?.cancel();
    _reminderSub = widget.watchReminderForNote!(noteId).listen((rem) {
      if (mounted) {
        setState(() {
          _currentReminder = rem;
        });
        _scheduleReminderExpiryCheck();
      }
    });
  }

  void _scheduleReminderExpiryCheck() {
    _reminderExpiryTimer?.cancel();
    final rem = _currentReminder;
    if (rem == null || !rem.isEnabled || rem.repeatType != RepeatType.none) {
      return;
    }
    final remaining = rem.startDateTime.difference(DateTime.now());
    if (remaining > Duration.zero) {
      _reminderExpiryTimer = Timer(remaining + const Duration(milliseconds: 500), () {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted) setState(() {});
      _scheduleReminderExpiryCheck();
    }
  }

  void _onContentChanged() {
    if (!_isDirty) {
      setState(() => _isDirty = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reminderExpiryTimer?.cancel();
    _attachmentsSub?.cancel();
    _reminderSub?.cancel();
    _titleController.removeListener(_onContentChanged);
    _quillController.removeListener(_onContentChanged);
    _titleController.dispose();
    _quillController.dispose();
    _titleFocusNode.dispose();
    _editorFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ─── Save logic ───────────────────────────────────────────────────────────

  Future<bool> _saveNote() async {
    final title = _titleController.text.trim();
    final isContentEmpty =
        QuillDeltaHelper.isDocumentEmpty(_quillController.document);

    // If both title and content are empty and no attachments, do not persist a blank note
    if (title.isEmpty && isContentEmpty && _attachments.isEmpty) {
      return true;
    }

    // Default title if user only entered body or attached media
    final finalTitle = title.isEmpty ? 'Untitled Note' : title;
    final contentJson =
        QuillDeltaHelper.documentToJson(_quillController.document);

    setState(() => _isSaving = true);

    try {
      if (_currentNote == null) {
        // Create new note
        final targetFolderId = widget.folderId;
        final created = await widget.createNote(
          folderId: targetFolderId,
          title: finalTitle,
          contentJson: contentJson,
          isPinned: _isPinned,
          isProtected: _isProtected,
        );
        _currentNote = created;
        _subscribeToAttachments(created.id);
        _subscribeToReminder(created.id);
        AppLogger.info('NoteEditorScreen: created note ${created.id}');
        widget.onNoteSaved?.call(created);
      } else {
        // Update existing note
        final updated = await widget.updateNote(
          id: _currentNote!.id,
          folderId: _currentNote!.folderId,
          title: finalTitle,
          contentJson: contentJson,
          isPinned: _isPinned,
          isProtected: _isProtected,
        );
        _currentNote = updated;
        AppLogger.info('NoteEditorScreen: updated note ${updated.id}');
        widget.onNoteSaved?.call(updated);
      }

      // If this note has an active reminder, reschedule it to sync title/protection status
      if (_currentReminder != null && _currentReminder!.isEnabled && widget.setReminder != null) {
        final bodyText = _isProtected
            ? 'Protected note'
            : QuillDeltaHelper.extractPlainText(contentJson, maxLength: 100);
        try {
          await widget.setReminder!(
            noteId: _currentNote!.id,
            startDateTime: _currentReminder!.startDateTime,
            repeatType: _currentReminder!.repeatType,
            customDaysInterval: _currentReminder!.customDaysInterval,
            isEnabled: true,
            noteTitle: finalTitle,
            noteBody: bodyText,
          );
        } catch (e) {
          AppLogger.warning('Could not refresh reminder after note save: $e');
        }
      }

      _isDirty = false;
      if (mounted) {
        setState(() => _isSaving = false);
      }
      return true;
    } catch (e, st) {
      AppLogger.error('NoteEditorScreen: save failed', e, st);
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save note: ${e.toString()}')),
        );
      }
      return false;
    }
  }

  // ─── Image Picking & Encryption ───────────────────────────────────────────

  void _showImageSourcePicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppColors.primaryWarmDark),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickAndAttachImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primaryWarmDark),
                title: const Text('Take a Photo'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickAndAttachImage(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndAttachImage(ImageSource source) async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
      );

      if (pickedFile == null) return;

      // Ensure note exists in database before linking attachment
      if (_currentNote == null) {
        final success = await _saveNote();
        if (!success || _currentNote == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Please enter a note title before attaching images.')),
            );
          }
          return;
        }
      }

      final rawBytes = await pickedFile.readAsBytes();
      final ext = p.extension(pickedFile.path).replaceAll('.', '');

      await widget.saveAttachment(
        noteId: _currentNote!.id,
        rawBytes: rawBytes,
        fileExtension: ext.isEmpty ? 'jpg' : ext,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image encrypted and attached'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e, st) {
      AppLogger.error('NoteEditorScreen: failed to pick/attach image', e, st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not attach image: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _deleteAttachment(AttachmentEntity attachment) async {
    try {
      await widget.deleteAttachment(attachment.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Attachment deleted'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } catch (e, st) {
      AppLogger.error('NoteEditorScreen: delete attachment failed', e, st);
    }
  }

  // ─── Pin toggle ───────────────────────────────────────────────────────────

  void _togglePin() {
    setState(() {
      _isPinned = !_isPinned;
      _isDirty = true;
    });
  }

  // ─── Delete note ──────────────────────────────────────────────────────────

  Future<void> _confirmDelete() async {
    if (_currentNote == null) {
      Navigator.of(context).pop();
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Note'),
        content: const Text(
          'Are you sure you want to delete this note and its attachments? It will be moved to trash.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        if (_currentReminder != null && widget.deleteReminder != null) {
          await widget.deleteReminder!(_currentReminder!.id);
        }
        await widget.deleteNote(_currentNote!.id);
        if (mounted) {
          Navigator.of(context).pop();
        }
      } catch (e, st) {
        AppLogger.error('NoteEditorScreen: delete failed', e, st);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete note: ${e.toString()}')),
          );
        }
      }
    }
  }

  // ─── Biometric lock & tap helpers ──────────────────────────────────────────

  Future<void> _handleToggleProtection() async {
    final willProtect = !_isProtected;
    final session = widget.sessionManager;

    if (session != null && !session.isUnlocked) {
      final success = await session.authenticateAndUnlock(
        localizedReason: willProtect
            ? 'Підтвердіть особу для захисту нотатки'
            : 'Підтвердіть особу для зняття захисту з нотатки',
      );
      if (!success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Автентифікація не пройдена'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }
    }

    setState(() {
      _isProtected = willProtect;
      _isDirty = true;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isProtected
                ? 'Нотатку позначено як захищену (збережіть для застосування)'
                : 'Захист з нотатки знято (збережіть для застосування)',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _focusEditorToEnd() {
    _titleFocusNode.unfocus();
    _editorFocusNode.requestFocus();
    final docLength = _quillController.document.length;
    _quillController.updateSelection(
      TextSelection.collapsed(offset: (docLength - 1).clamp(0, docLength)),
      ChangeSource.local,
    );
  }

  // ─── Reminder Picker ───────────────────────────────────────────────────────

  Future<void> _openReminderPicker() async {
    if (widget.setReminder == null) return;

    if (_currentNote == null) {
      final saved = await _saveNote();
      if (!saved || _currentNote == null) return;
    }
    if (!mounted) return;

    List<SubReminderEntity> existingSubs = [];
    if (_currentReminder != null && widget.getSubReminders != null) {
      try {
        existingSubs = await widget.getSubReminders!(_currentReminder!.id);
      } catch (e) {
        AppLogger.error('Failed to load sub-reminders', e);
      }
    }

    if (!mounted) return;

    await ReminderPickerSheet.show(
      context: context,
      existingReminder: _currentReminder,
      existingSubReminders: existingSubs,
      onSave: ({
        required DateTime startDateTime,
        required RepeatType repeatType,
        int? customDaysInterval,
        required bool isEnabled,
        required List<SubReminderEntity> subReminders,
      }) async {
        try {
          final savedReminder = await widget.setReminder!(
            noteId: _currentNote!.id,
            startDateTime: startDateTime,
            repeatType: repeatType,
            customDaysInterval: customDaysInterval,
            isEnabled: isEnabled,
            noteTitle: _titleController.text.trim().isNotEmpty
                ? _titleController.text.trim()
                : 'Note Reminder',
            noteBody: _isProtected
                ? 'Protected note'
                : QuillDeltaHelper.extractPlainText(
                    QuillDeltaHelper.documentToJson(_quillController.document),
                    maxLength: 100,
                  ),
          );

          if (widget.setSubReminders != null) {
            await widget.setSubReminders!(
              reminderId: savedReminder.id,
              subReminders: subReminders,
              noteTitle: _titleController.text.trim().isNotEmpty
                  ? _titleController.text.trim()
                  : 'Note Reminder',
              noteBody: _isProtected
                  ? 'Protected note'
                  : QuillDeltaHelper.extractPlainText(
                      QuillDeltaHelper.documentToJson(_quillController.document),
                      maxLength: 100,
                    ),
            );
          }

          if (mounted) {
            setState(() {
              _currentReminder = savedReminder;
            });
            _scheduleReminderExpiryCheck();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Нагадування збережено'),
                duration: Duration(seconds: 2),
              ),
            );
          }
        } catch (e, st) {
          AppLogger.error('Failed to set reminder', e, st);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Помилка збереження нагадування: $e'),
                duration: const Duration(seconds: 3),
              ),
            );
          }
        }
      },
      onDelete: (_currentReminder != null || _currentNote != null) &&
              widget.deleteReminder != null
          ? () async {
              try {
                if (_currentReminder != null) {
                  await widget.deleteReminder!(_currentReminder!.id);
                }
                if (mounted) {
                  setState(() {
                    _currentReminder = null;
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Нагадування видалено'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              } catch (e, st) {
                AppLogger.error('Failed to delete reminder', e, st);
              }
            }
          : null,
    );
  }

  // ─── Navigation back interceptor ──────────────────────────────────────────

  Future<void> _onBackPressed() async {
    if (_isDirty) {
      await _saveNote();
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (!didPop) _onBackPressed();
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: _buildAppBar(context),
        body: Column(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _focusEditorToEnd,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Note Title Input
                      TextField(
                        controller: _titleController,
                        focusNode: _titleFocusNode,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurface,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Title',
                          hintStyle: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant.withOpacity(0.6),
                            fontWeight: FontWeight.w600,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.only(bottom: 12),
                        ),
                        maxLines: null,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) => _focusEditorToEnd(),
                      ),
                      const SizedBox(height: 8),

                      // Attachments preview bar (if any)
                      if (_attachments.isNotEmpty) ...[
                        AttachmentPreviewBar(
                          attachments: _attachments,
                          getDecryptedAttachmentBytes: widget.getDecryptedAttachmentBytes,
                          onDeleteAttachment: _deleteAttachment,
                          onAddAttachment: _showImageSourcePicker,
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Rich Text Editor
                      QuillEditor.basic(
                        controller: _quillController,
                        config: const QuillEditorConfig(
                          placeholder: 'Start writing your note...',
                          padding: EdgeInsets.zero,
                          expands: false,
                          autoFocus: false,
                        ),
                        focusNode: _editorFocusNode,
                      ),

                      // Tappable canvas area extending below the editor to open keyboard
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _focusEditorToEnd,
                        child: SizedBox(
                          height: MediaQuery.of(context).size.height * 0.6,
                          width: double.infinity,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Rich Text Formatting Toolbar with Attach Image action
            SafeArea(
              top: false,
              child: NoteFormattingToolbar(
                controller: _quillController,
                onAddImage: _showImageSourcePicker,
              ),
            ),
          ],
        ),
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final secondaryText = theme.colorScheme.onSurfaceVariant;
    final folderLabel = widget.folderName;

    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: _onBackPressed,
        tooltip: 'Back',
      ),
      title: folderLabel != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.folder_outlined,
                  size: 16,
                  color: secondaryText,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    folderLabel,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: secondaryText,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            )
          : null,
      actions: [
        IconButton(
          icon: const Icon(Icons.add_photo_alternate_outlined),
          tooltip: 'Attach Image',
          onPressed: _showImageSourcePicker,
        ),
        if (widget.setReminder != null)
          IconButton(
            icon: Icon(
              _currentReminder != null && _currentReminder!.isEnabled
                  ? (_currentReminder!.isPassed
                      ? Icons.notifications_none_rounded
                      : Icons.notifications_active_rounded)
                  : (_currentReminder != null
                      ? Icons.notifications_off_outlined
                      : Icons.notifications_none_rounded),
              color: _currentReminder != null && _currentReminder!.isEnabled
                  ? (_currentReminder!.isPassed
                      ? AppColors.reminderExpired
                      : AppColors.reminderActive)
                  : (_currentReminder != null
                      ? Colors.orangeAccent
                      : secondaryText),
            ),
            tooltip: _currentReminder != null ? 'Edit reminder' : 'Set reminder',
            onPressed: _openReminderPicker,
          ),
        IconButton(
          icon: Icon(
            _isProtected
                ? Icons.lock_rounded
                : Icons.lock_outline_rounded,
            color: _isProtected
                ? (isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark)
                : secondaryText,
          ),
          onPressed: _handleToggleProtection,
          tooltip: _isProtected ? 'Захищена нотатка' : 'Захистити нотатку',
        ),
        IconButton(
          icon: Icon(
            _isPinned
                ? Icons.push_pin_rounded
                : Icons.push_pin_outlined,
            color: _isPinned
                ? (isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark)
                : secondaryText,
          ),
          onPressed: _togglePin,
          tooltip: _isPinned ? 'Unpin note' : 'Pin note',
        ),
        if (_isSaving)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else
          IconButton(
            icon: Icon(
              Icons.check_rounded,
              color: _isDirty
                  ? (isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark)
                  : theme.disabledColor,
            ),
            onPressed: () async {
              final success = await _saveNote();
              if (success && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Note saved'),
                    duration: Duration(seconds: 1),
                  ),
                );
                Navigator.of(context).pop();
              }
            },
            tooltip: 'Save note',
          ),
        if (_currentNote != null)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (value) {
              if (value == 'delete') {
                _confirmDelete();
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      color: Theme.of(ctx).colorScheme.error,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Delete note',
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}
