import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

Future<bool> openInvitationEmail(Uri uri) async {
  web.window.location.href = uri.toString();
  return true;
}

Future<bool> shareInvitationText(String subject, String text) async {
  if (!web.window.navigator.has('share')) return false;
  try {
    final data = {'title': subject, 'text': text}.jsify();
    await web.window.navigator
        .callMethod<JSPromise<JSAny?>>('share'.toJS, data)
        .toDart;
    return true;
  } catch (_) {
    return false;
  }
}
