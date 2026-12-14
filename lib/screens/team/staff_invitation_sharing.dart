import 'package:flutter/services.dart';

const _channel = MethodChannel('velora/invitation_sharing');

Future<bool> openInvitationEmail(Uri uri) async {
  return await _channel.invokeMethod<bool>('email', {'uri': uri.toString()}) ??
      false;
}

Future<bool> shareInvitationText(String subject, String text) async {
  return await _channel.invokeMethod<bool>('share', {
        'subject': subject,
        'text': text,
      }) ??
      false;
}
