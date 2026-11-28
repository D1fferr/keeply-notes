import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../constants/app_constants.dart';
import '../utils/logger.dart';

/// Service managing local notifications, timezone initialization, native notification
/// channels for Android, and permission handling for iOS and Android.
class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final StreamController<String?> _notificationTapController =
      StreamController<String?>.broadcast();

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  /// Stream of notification payloads emitted when a notification is tapped.
  Stream<String?> get onNotificationTap => _notificationTapController.stream;

  /// Underlying plugin instance (useful for advanced extensions).
  FlutterLocalNotificationsPlugin get plugin => _plugin;

  // ─── Channels ─────────────────────────────────────────────────────────────

  static const AndroidNotificationChannel primaryReminderChannel =
      AndroidNotificationChannel(
    AppConstants.primaryReminderChannelId,
    AppConstants.primaryReminderChannelName,
    description: AppConstants.primaryReminderChannelDesc,
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
    enableLights: true,
  );

  static const AndroidNotificationChannel subReminderChannel =
      AndroidNotificationChannel(
    AppConstants.subReminderChannelId,
    AppConstants.subReminderChannelName,
    description: AppConstants.subReminderChannelDesc,
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
    enableLights: true,
  );

  // ─── Initialization ───────────────────────────────────────────────────────

  /// Initializes timezone database, detects device timezone, and configures
  /// platform-specific notification plugins and channels.
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      AppLogger.info('Initializing NotificationService & Timezones...');

      // 1. Initialize timezones with device-specific timezone
      await _initTimeZone();

      // 2. Platform initialization settings
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      // 3. Initialize plugin
      final initialized = await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          AppLogger.debug(
              'Notification tapped with payload: ${response.payload}');
          _notificationTapController.add(response.payload);
        },
      );

      AppLogger.debug('FlutterLocalNotifications initialized: $initialized');

      // 4. Create Android Notification Channels natively with highest importance
      final androidImplementation = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      if (androidImplementation != null) {
        // Delete legacy channels so Android uses fresh high-importance channels
        try {
          await androidImplementation
              .deleteNotificationChannel('keeply_reminders_channel');
          await androidImplementation
              .deleteNotificationChannel('keeply_sub_reminders_channel');
          await androidImplementation
              .deleteNotificationChannel('keeply_reminders_channel_v2');
          await androidImplementation
              .deleteNotificationChannel('keeply_sub_reminders_channel_v2');
        } catch (_) {}

        await androidImplementation
            .createNotificationChannel(primaryReminderChannel);
        await androidImplementation
            .createNotificationChannel(subReminderChannel);
        AppLogger.info('Native Android notification channels created successfully.');
      }

      _isInitialized = true;
      AppLogger.info('NotificationService initialized successfully.');
    } catch (e, st) {
      AppLogger.error('Failed to initialize NotificationService', e, st);
      rethrow;
    }
  }

  Future<void> _initTimeZone() async {
    tz.initializeTimeZones();
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      final currentTimeZone = tzInfo.identifier;
      if (tz.timeZoneDatabase.locations.containsKey(currentTimeZone)) {
        tz.setLocalLocation(tz.getLocation(currentTimeZone));
        AppLogger.info('NotificationService local timezone set to: $currentTimeZone');
        return;
      }
    } catch (e) {
      AppLogger.warning('FlutterTimezone.getLocalTimezone error: $e');
    }

    // Fallback: match by current device offset
    try {
      final offset = DateTime.now().timeZoneOffset;
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.currentTimeZone.offset == offset.inMilliseconds) {
          tz.setLocalLocation(loc);
          AppLogger.info('Fallback timezone set by offset to: ${loc.name}');
          return;
        }
      }
    } catch (e) {
      AppLogger.warning('Offset timezone fallback error: $e');
    }
  }

  // ─── Permissions ──────────────────────────────────────────────────────────

  /// Requests notification permissions for Android (13+) and iOS.
  ///
  /// Returns `true` if permissions were granted or already enabled.
  Future<bool> requestPermissions() async {
    try {
      // iOS permissions
      final iosImplementation = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();

      if (iosImplementation != null) {
        final granted = await iosImplementation.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        AppLogger.info('iOS notification permissions granted: $granted');
        return granted ?? false;
      }

      // Android permissions (Android 13+ POST_NOTIFICATIONS & exact alarms)
      final androidImplementation = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      if (androidImplementation != null) {
        final notificationGranted =
            await androidImplementation.requestNotificationsPermission();

        final canExact =
            await androidImplementation.canScheduleExactNotifications();
        AppLogger.info(
            'Android notification permission: $notificationGranted, exact alarm permission: $canExact');

        if (canExact == false) {
          await androidImplementation.requestExactAlarmsPermission();
        }

        return notificationGranted ?? true;
      }

      return true;
    } catch (e, st) {
      AppLogger.error('Failed to request notification permissions', e, st);
      return false;
    }
  }

  // ─── Timezone conversion helper ───────────────────────────────────────────

  /// Converts a standard [DateTime] to a timezone-aware [tz.TZDateTime]
  /// using the device's local timezone. Clamps any time in the past to
  /// 5 seconds in the future so native alarms never fail.
  tz.TZDateTime toZonedTime(DateTime dateTime) {
    var local = dateTime.toLocal();
    final now = DateTime.now();
    if (local.isBefore(now.add(const Duration(seconds: 5)))) {
      local = now.add(const Duration(seconds: 5));
    }
    return tz.TZDateTime(
      tz.local,
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
    );
  }

  // ─── Scheduling & Presentation ────────────────────────────────────────────

  /// Builds [AndroidNotificationDetails] with maximum reliability settings.
  AndroidNotificationDetails _buildAndroidDetails({
    required AndroidNotificationChannel channel,
    required int notificationId,
  }) {
    return AndroidNotificationDetails(
      channel.id,
      channel.name,
      channelDescription: channel.description,
      importance: Importance.max,
      priority: Priority.max,
      playSound: channel.playSound,
      enableVibration: channel.enableVibration,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      // Each notification must be independent — do not group them.
      // Grouping causes Android to suppress delivery after a few messages.
      groupKey: 'mindcue_${notificationId}_group',
      autoCancel: true,
      ongoing: false,
      // Ensure notification is shown on lock screen
      ticker: 'Mindcue Notes reminder',
    );
  }

  /// Shows an immediate notification.
  Future<void> showImmediateNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    bool isSubReminder = false,
  }) async {
    final channel = isSubReminder ? subReminderChannel : primaryReminderChannel;

    final androidDetails = _buildAndroidDetails(
      channel: channel,
      notificationId: id,
    );

    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );

    await _plugin.show(
      id,
      title,
      body,
      details,
      payload: payload,
    );
  }

  /// Schedules a notification using [AndroidScheduleMode.alarmClock] for
  /// maximum reliability — fires even in Doze mode and when screen is locked.
  ///
  /// Falls back to [exactAllowWhileIdle] → [inexactAllowWhileIdle] if the
  /// device does not grant exact alarm permission.
  Future<void> scheduleZonedNotification({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    String? payload,
    bool isSubReminder = false,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    final channel = isSubReminder ? subReminderChannel : primaryReminderChannel;

    final androidDetails = _buildAndroidDetails(
      channel: channel,
      notificationId: id,
    );

    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );

    AppLogger.info(
      'Scheduling notification id=$id at $scheduledDate '
      '(tz: ${scheduledDate.location.name}) title="$title"',
    );

    // 1. Best: alarmClock — shown in system clock, bypasses Doze completely.
    //    Requires SCHEDULE_EXACT_ALARM (user-granted) or USE_EXACT_ALARM (auto on API 33+).
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.alarmClock,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: matchDateTimeComponents,
        payload: payload,
      );
      AppLogger.info('Scheduled notification $id via alarmClock for $scheduledDate');
      return;
    } catch (e) {
      AppLogger.warning('alarmClock mode failed, trying exactAllowWhileIdle: $e');
    }

    // 2. Fallback: exactAllowWhileIdle — fires at exact time even in Doze/standby.
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: matchDateTimeComponents,
        payload: payload,
      );
      AppLogger.info('Scheduled notification $id via exactAllowWhileIdle for $scheduledDate');
      return;
    } catch (e) {
      AppLogger.warning('exactAllowWhileIdle failed, trying inexact: $e');
    }

    // 3. Last resort: inexact — OS can delay by minutes/hours.
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: matchDateTimeComponents,
        payload: payload,
      );
      AppLogger.info('Scheduled notification $id via inexactAllowWhileIdle for $scheduledDate');
    } catch (e, st) {
      AppLogger.error('Failed to schedule notification $id via all modes', e, st);
    }
  }

  /// Cancels a scheduled or active notification by [id].
  Future<void> cancelNotification(int id) async {
    await _plugin.cancel(id);
    AppLogger.debug('Cancelled notification $id');
  }

  /// Cancels all scheduled and active notifications.
  Future<void> cancelAllNotifications() async {
    await _plugin.cancelAll();
    AppLogger.info('Cancelled all notifications.');
  }

  /// Returns all currently scheduled pending notification requests.
  Future<List<PendingNotificationRequest>> getPendingNotificationRequests() {
    return _plugin.pendingNotificationRequests();
  }

  void dispose() {
    _notificationTapController.close();
  }
}
