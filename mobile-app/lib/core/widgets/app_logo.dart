import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The Tamilya badge (mobile copy of the web app's `public/logo.svg`).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Tamilya logo',
      image: true,
      child: SvgPicture.asset('assets/images/logo.svg', width: size, height: size),
    );
  }
}
