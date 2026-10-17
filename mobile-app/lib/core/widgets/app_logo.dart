import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:tamilya/core/i18n/i18n.dart';

/// The Tamilya badge (mobile copy of the web app's `public/logo.svg`).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr('Tamilya logo'),
      image: true,
      child: SvgPicture.asset('assets/images/logo.svg', width: size, height: size),
    );
  }
}
