// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

Future<String> getPhoneNotificationStatus() async {
  if (!html.Notification.supported) return 'unsupported';
  return html.Notification.permission ?? 'default';
}

Future<bool> requestPhoneNotificationPermission() async {
  if (!html.Notification.supported) return false;
  final current = html.Notification.permission;
  if (current == 'granted') return true;
  final result = await html.Notification.requestPermission();
  return result == 'granted';
}

Future<bool> sendPhoneNotification(String title, String body) async {
  if (!html.Notification.supported) return false;
  if (html.Notification.permission != 'granted') return false;
  html.Notification(
    title,
    body: body,
    tag: 'nexus-gold-15m-signal',
  );
  return true;
}
