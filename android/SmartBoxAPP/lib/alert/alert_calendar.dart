import 'package:device_calendar/device_calendar.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/timezone.dart' as tz;

class CalendarAlert {
  final DeviceCalendarPlugin _deviceCalendarPlugin = DeviceCalendarPlugin();

  Future<bool> requestPermission() async {
    final status = await Permission.calendarFullAccess.status;
    if (!status.isGranted) {
      final result = await Permission.calendarFullAccess.request();
      return result.isGranted;
    }
    return true;
  }

  Future<void> scheduleReminders({
    required List<DateTime> dates,
    required String title,
    required String description,
    required int advanceMinutes,
  }) async {
    final calendarsResult = await _deviceCalendarPlugin.retrieveCalendars();
    final calendars = calendarsResult.data;
    String? calendarId;

    // 查找或创建药品提醒日历
    if (calendars != null) {
      final medCalendar = calendars.firstWhere(
        (cal) => cal.name == '用药提醒',
        orElse: () => Calendar(
          id: null,
          name: '用药提醒',
          isReadOnly: false,
        ),
      );
      calendarId = medCalendar.id;
    }

    if (calendarId == null) {
      // 创建新的日历
      final createResult = await _deviceCalendarPlugin.createCalendar(
        '用药提醒',
        calendarColor: Colors.blue,
        localAccountName: '用药提醒',
      );
      calendarId = createResult.data;
    }

    if (calendarId != null) {
      for (final date in dates) {
        // 使用本地时区创建事件时间，并应用提前提醒时间
        final eventTime = tz.TZDateTime.from(date, tz.local).subtract(Duration(minutes: advanceMinutes));
        final endTime = tz.TZDateTime.from(date, tz.local);
        
        final result = await _deviceCalendarPlugin.createOrUpdateEvent(
          Event(
            calendarId,
            title: title,
            description: description,
            start: eventTime,
            end: endTime,
            allDay: false,
            reminders: [
              Reminder(minutes: advanceMinutes),
            ],
          ),
        );

        if (result?.isSuccess != true) {
          throw Exception('创建日历事件失败');
        }
      }
    } else {
      throw Exception('无法创建或获取日历');
    }
  }
} 