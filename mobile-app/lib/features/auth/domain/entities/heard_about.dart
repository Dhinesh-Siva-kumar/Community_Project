/// Answers to "How did you hear about Tamilya". Codes match the backend's
/// `common/dto/heard-about.ts` and the web's `shared/constants/heard-about.ts`:
/// keep the three in sync.
class HeardAboutOption {
  const HeardAboutOption(this.code, this.label);
  final String code;

  /// English label; show it through `tr()`.
  final String label;
}

const heardAboutOptions = <HeardAboutOption>[
  HeardAboutOption('namakkal_to_london', 'Namakkal to London'),
  HeardAboutOption('instagram', 'Instagram'),
  HeardAboutOption('facebook', 'Facebook'),
  HeardAboutOption('youtube', 'YouTube'),
  HeardAboutOption('whatsapp', 'WhatsApp'),
  HeardAboutOption('friend_family', 'Friend / Family'),
  HeardAboutOption('influencer', 'Influencer / Content Creator'),
  HeardAboutOption('other', 'Other'),
];

/// English label for a stored code, or the code itself when unknown.
/// `null`/empty means the member never answered (older accounts, Google and
/// mobile sign-ups before this field existed).
String heardAboutLabel(String? code) {
  if (code == null || code.isEmpty) return '';
  for (final o in heardAboutOptions) {
    if (o.code == code) return o.label;
  }
  return code;
}
