import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../config/app_config.dart';

/// What a share link points at (`/share/{type}/:id` on the API host renders
/// a preview page that opens the item on the web).
enum ShareType { post, community, job, business, event, reel }

/// `https://host/share/{type}/{id}` — the same links the web share modal builds.
String shareUrl(String apiBaseUrl, ShareType type, String id) {
  final origin = apiBaseUrl.endsWith('/api') ? apiBaseUrl.substring(0, apiBaseUrl.length - 4) : apiBaseUrl;
  return '$origin/share/${type.name}/${Uri.encodeComponent(id)}';
}

/// Opens the system share sheet (WhatsApp, Telegram, copy link, …).
Future<void> shareItem(BuildContext context, ShareType type, String id, {String? title}) async {
  final config = ProviderScope.containerOf(context).read(appConfigProvider);
  final url = shareUrl(config.apiBaseUrl, type, id);
  final box = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(ShareParams(
    text: title == null ? url : '$title\n$url',
    subject: title,
    sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
  ));
}
