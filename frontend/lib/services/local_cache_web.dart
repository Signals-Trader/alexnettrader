// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

String? readLocalCache(String key) {
  try {
    return html.window.localStorage[key];
  } catch (_) {
    return null;
  }
}

void writeLocalCache(String key, String value) {
  try {
    html.window.localStorage[key] = value;
  } catch (_) {
    // Ignore storage quota errors
  }
}
