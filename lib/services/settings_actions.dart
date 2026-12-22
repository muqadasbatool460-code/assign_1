// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

abstract class SettingsActions {
  Future<void> shareShopEase(Rect? origin);
  Future<bool> contactSupport();
}

class NativeSettingsActions implements SettingsActions {
  const NativeSettingsActions();
  static const shareMessage = 'I shop on ShopEase. Try it!';
  // The manual's address is fictional. Override for real email testing.
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL',
    defaultValue: 'support@shopease.pk');
  static const supportSubject = 'ShopEase help';

  static Uri supportUri({String email = supportEmail}) => Uri(
    scheme: 'mailto', path: email,
    query: 'subject=${Uri.encodeComponent(supportSubject)}',
  );

  @override
  Future<void> shareShopEase(Rect? origin) async {
    await SharePlus.instance.share(ShareParams(text: shareMessage, title: 'Share via',
      sharePositionOrigin: origin));
  }

  @override
  Future<bool> contactSupport() => launchUrl(supportUri(),
    mode: LaunchMode.externalApplication);
}
