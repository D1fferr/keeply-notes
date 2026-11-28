import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../folders/domain/folder_entity.dart';
import '../../../folders/presentation/cubit/folder_cubit.dart';
import '../../../folders/presentation/cubit/folder_state.dart';
import '../../domain/note_entity.dart';
import '../cubit/notes_cubit.dart';

/// Shows a dialog allowing the user to move a note to any folder or root.
Future<void> showMoveNoteDialog({
  required BuildContext context,
  required NoteEntity note,
  required FolderCubit folderCubit,
  required NotesCubit notesCubit,
}) async {
  final folderState = folderCubit.state;
  List<FolderEntity> folders = [];
  if (folderState is FolderLoaded) {
    folders = folderState.folders;
  }

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.drive_file_move_rounded, color: AppColors.primaryWarmDark),
            SizedBox(width: 8),
            Text('Move Note'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Select a destination folder for "${note.title.isEmpty ? 'Untitled Note' : note.title}":',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.home_outlined, color: AppColors.primaryWarm),
                      title: const Text('Main (No Folder)'),
                      trailing: note.folderId == null
                          ? const Icon(Icons.check, color: AppColors.primaryWarm)
                          : null,
                      onTap: () {
                        notesCubit.moveNote(note.id, null);
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Note moved to Main folder'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                    ...folders.map(
                      (f) => ListTile(
                        leading: Icon(
                          f.isProtected ? Icons.lock_outline_rounded : Icons.folder_outlined,
                          color: AppColors.primaryWarmDark,
                        ),
                        title: Text(f.name),
                        trailing: note.folderId == f.id
                            ? const Icon(Icons.check, color: AppColors.primaryWarm)
                            : null,
                        onTap: () {
                          notesCubit.moveNote(note.id, f.id);
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Note moved to "${f.name}"'),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ],
      );
    },
  );
}
