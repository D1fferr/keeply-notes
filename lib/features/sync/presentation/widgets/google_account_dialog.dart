import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/google_user_entity.dart';
import '../cubit/google_auth_cubit.dart';
import '../cubit/google_auth_state.dart';

/// Modal dialog displaying Google account connection status, cloud sync details,
/// and interactive Sign In / Sign Out actions.
class GoogleAccountDialog extends StatefulWidget {
  const GoogleAccountDialog({
    super.key,
    required this.authCubit,
  });

  final GoogleAuthCubit authCubit;

  static Future<void> show(BuildContext context, GoogleAuthCubit authCubit) {
    return showDialog(
      context: context,
      builder: (ctx) => GoogleAccountDialog(authCubit: authCubit),
    );
  }

  @override
  State<GoogleAccountDialog> createState() => _GoogleAccountDialogState();
}

class _GoogleAccountDialogState extends State<GoogleAccountDialog> {
  @override
  void initState() {
    super.initState();
    widget.authCubit.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    widget.authCubit.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.authCubit.state;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: theme.colorScheme.surface,
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkContainer : AppColors.primaryWarmLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.cloud_sync_rounded,
              color: isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Google Drive Sync',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ),
        ],
      ),
      content: _buildContent(context, state),
      actions: _buildActions(context, state),
    );
  }

  Widget _buildContent(BuildContext context, GoogleAuthState state) {
    final theme = Theme.of(context);
    final secondaryText = theme.colorScheme.onSurfaceVariant;

    if (state is GoogleAuthLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              state.message ?? 'Connecting to Google...',
              style: TextStyle(color: secondaryText),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (state is GoogleAuthAuthenticated) {
      return _buildAuthenticatedView(context, state.user);
    }

    if (state is GoogleAuthError) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded,
              color: theme.colorScheme.error, size: 40),
          const SizedBox(height: 12),
          Text(
            state.message,
            style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          _buildUnauthenticatedView(context),
        ],
      );
    }

    return _buildUnauthenticatedView(context);
  }

  Widget _buildAuthenticatedView(BuildContext context, GoogleUserEntity user) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final secondaryText = theme.colorScheme.onSurfaceVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCardBackground : AppColors.lightCardBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? AppColors.dividerDark : AppColors.divider.withOpacity(0.5),
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark,
                backgroundImage:
                    user.photoUrl != null ? NetworkImage(user.photoUrl!) : null,
                child: user.photoUrl == null
                    ? Text(
                        (user.displayName?.isNotEmpty == true
                                ? user.displayName![0]
                                : user.email[0])
                            .toUpperCase(),
                        style: TextStyle(
                          color: isDark ? Colors.black : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (user.displayName != null && user.displayName!.isNotEmpty)
                      Text(
                        user.displayName!,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    Text(
                      user.email,
                      style: TextStyle(
                        color: secondaryText,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Icon(Icons.check_circle_rounded,
                color: AppColors.reminderActive, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Connected to Google Drive appDataFolder',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: secondaryText,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _showHowItWorksDialog(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark,
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '?',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'How does this work?',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 8),
        // Sync metrics and instant trigger
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.authCubit.isSyncing
                        ? 'Synchronizing...'
                        : widget.authCubit.lastSyncResult != null
                            ? widget.authCubit.lastSyncResult!.success
                                ? widget.authCubit.lastSyncResult!.totalChanges > 0
                                    ? 'Synced: ↑${widget.authCubit.lastSyncResult!.totalUploaded} ↓${widget.authCubit.lastSyncResult!.totalDownloaded}'
                                    : 'All items are up to date'
                                : 'Sync error: ${widget.authCubit.lastSyncResult!.errorMessage}'
                            : 'Ready to sync',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: widget.authCubit.lastSyncResult?.success == false
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                  if (widget.authCubit.lastSyncResult != null)
                    Text(
                      'Last: ${widget.authCubit.lastSyncResult!.syncedAt.toLocal().toString().substring(11, 16)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: secondaryText,
                      ),
                    ),
                ],
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark,
                foregroundColor: isDark ? Colors.black : Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: widget.authCubit.isSyncing
                  ? null
                  : () async {
                      await widget.authCubit.syncNow();
                    },
              icon: widget.authCubit.isSyncing
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: isDark ? Colors.black : Colors.white,
                      ),
                    )
                  : const Icon(Icons.sync_rounded, size: 16),
              label: Text(widget.authCubit.isSyncing ? 'Syncing' : 'Sync Now'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUnauthenticatedView(BuildContext context) {
    final theme = Theme.of(context);
    final secondaryText = theme.colorScheme.onSurfaceVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Connect your Google Account to back up and sync notes, folders, and attachments securely across devices.',
          style: TextStyle(
            fontSize: 13.5,
            color: secondaryText,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        _buildFeatureRow(
          context: context,
          icon: Icons.shield_outlined,
          title: 'Zero-knowledge E2E encryption',
        ),
        const SizedBox(height: 8),
        _buildFeatureRow(
          context: context,
          icon: Icons.folder_special_outlined,
          title: 'Hidden Google Drive AppData storage',
        ),
        const SizedBox(height: 8),
        _buildFeatureRow(
          context: context,
          icon: Icons.sync_rounded,
          title: 'Keeps your most recent changes across all devices',
        ),
      ],
    );
  }

  Widget _buildFeatureRow({
    required BuildContext context,
    required IconData icon,
    required String title,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Icon(
          icon,
          size: 16,
          color: isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  void _showHowItWorksDialog(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: theme.colorScheme.surface,
        title: Row(
          children: [
            Icon(
              Icons.lock_outline_rounded,
              color: isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark,
              size: 22,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'How does sync work?',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow(
              context: ctx,
              icon: Icons.lock_rounded,
              text:
                  'Your notes, folders, and attachments are encrypted on your device before being sent anywhere. Only you can read them.',
            ),
            const SizedBox(height: 12),
            _buildInfoRow(
              context: ctx,
              icon: Icons.folder_special_outlined,
              text:
                  'The data is stored in a hidden area of your personal Google Drive (AppData folder) that is invisible to other apps and people.',
            ),
            const SizedBox(height: 12),
            _buildInfoRow(
              context: ctx,
              icon: Icons.person_off_outlined,
              text:
                  'Even the app developer cannot access your data. It is never stored on any external server — it goes directly to your Google Drive and nowhere else.',
            ),
            const SizedBox(height: 12),
            _buildInfoRow(
              context: ctx,
              icon: Icons.devices_rounded,
              text:
                  'Sync keeps your notes consistent across all your devices automatically whenever you tap "Sync Now".',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required BuildContext context,
    required IconData icon,
    required String text,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            icon,
            size: 16,
            color: isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildActions(BuildContext context, GoogleAuthState state) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (state is GoogleAuthLoading) {
      return [];
    }

    if (state is GoogleAuthAuthenticated) {
      return [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        TextButton(
          onPressed: () async {
            await widget.authCubit.signOut();
          },
          child: Text(
            'Sign Out',
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ),
      ];
    }

    return [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Later'),
      ),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: isDark ? AppColors.primaryWarm : AppColors.primaryWarmDark,
          foregroundColor: isDark ? Colors.black : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        icon: const Icon(Icons.login_rounded, size: 18),
        label: const Text('Sign In with Google'),
        onPressed: () async {
          final success = await widget.authCubit.signIn();
          if (success && mounted) {
            // keep dialog open showing authenticated status
          }
        },
      ),
    ];
  }
}
