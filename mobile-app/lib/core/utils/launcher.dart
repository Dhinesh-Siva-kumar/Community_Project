import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:url_launcher/url_launcher.dart';

import 'extensions.dart';

/// Opens [uri] outside the app (browser, dialer, mail, maps). Shows a snack
/// when nothing can handle it.
Future<void> openExternal(BuildContext context, Uri uri) async {
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Exception {
    ok = false;
  }
  if (!ok && context.mounted) context.showSnack(tr("Couldn't open ${uri.scheme == 'tel' ? 'the dialer' : 'the link'}."), error: true);
}

/// `https://` is added when a website was stored without a scheme.
Uri webUri(String url) {
  final u = url.trim();
  return Uri.parse(u.startsWith('http://') || u.startsWith('https://') ? u : 'https://$u');
}

Uri telUri(String phone) => Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^\d+]'), ''));

Uri mailUri(String email, {String? subject}) =>
    Uri(scheme: 'mailto', path: email.trim(), query: subject == null ? null : 'subject=${Uri.encodeComponent(subject)}');

/// WhatsApp chat link (digits only, international format).
Uri whatsappUri(String phone) => Uri.parse('https://wa.me/${phone.replaceAll(RegExp(r'\D'), '')}');

/// Google Maps search for an address (or the stored maps link when present).
Uri mapsUri({String? mapsLink, String? address, double? lat, double? lng}) {
  if (mapsLink != null && mapsLink.trim().isNotEmpty) return webUri(mapsLink);
  final q = lat != null && lng != null ? '$lat,$lng' : (address ?? '');
  return Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q)}');
}
