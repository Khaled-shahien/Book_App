import 'package:book_app/core/utils/app_logger.dart';
import 'package:book_app/core/widgets/messages.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [url] in the browser, or says that it could not.
Future<void> openWebPage(BuildContext context, Uri url) async {
  final messenger = ScaffoldMessenger.of(context);
  var isOpen = false;
  try {
    isOpen = await launchUrl(url, mode: LaunchMode.externalApplication);
  } catch (e, st) {
    AppLogger.reportError(e, st, reason: 'web page not opened');
  }
  if (!isOpen) messenger.say('No app on this phone can open ${url.host}.');
}
