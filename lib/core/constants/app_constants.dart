class AppConstants {
  AppConstants._();

  static const String appName = 'Mindcue Notes';
  static const String appVersion = '1.0.0';

  // Security & Encryption
  static const String dbKeySecureStorageKey = 'mindcue_notes_db_encryption_key';
  static const String attachmentKeySecureStorageKey = 'mindcue_notes_attachment_encryption_key';
  static const String syncSalt = 'mindcue_notes_e2ee_salt_v1';

  // Attachments
  static const String attachmentsDirectoryName = 'attachments';

  // Sub-reminders Limits
  static const int maxSubReminders = 10;

  // Folder Constants
  static const String rootFolderId = 'root';

  // Notification Channels & Settings
  static const String primaryReminderChannelId = 'mindcue_reminders_channel_v1';
  static const String primaryReminderChannelName = 'Mindcue Reminders';
  static const String primaryReminderChannelDesc =
      'Notifications for primary note reminders and scheduled tasks';

  static const String subReminderChannelId = 'mindcue_sub_reminders_channel_v1';
  static const String subReminderChannelName = 'Mindcue Secondary Reminders';
  static const String subReminderChannelDesc =
      'Notifications for follow-up reminders and snooze alerts';
}
