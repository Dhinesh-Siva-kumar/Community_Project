import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/core/utils/media_url.dart';

void main() {
  const base = 'http://10.0.2.2:3000/api';

  test('relative upload paths are served from the API origin', () {
    expect(resolveMediaUrl(base, '/uploads/a.png'), 'http://10.0.2.2:3000/uploads/a.png');
    expect(resolveMediaUrl(base, 'uploads/a.png'), 'http://10.0.2.2:3000/uploads/a.png');
  });

  test('absolute, protocol-relative and data URLs pass through', () {
    expect(resolveMediaUrl(base, 'https://cdn.x/a.png'), 'https://cdn.x/a.png');
    expect(resolveMediaUrl(base, '//cdn.x/a.png'), '//cdn.x/a.png');
    expect(resolveMediaUrl(base, 'data:image/png;base64,AA'), 'data:image/png;base64,AA');
  });

  test('empty values give null', () {
    expect(resolveMediaUrl(base, null), isNull);
    expect(resolveMediaUrl(base, '  '), isNull);
  });

  test('a base without /api is used as-is', () {
    expect(resolveMediaUrl('https://tamilya.app', '/uploads/a.png'), 'https://tamilya.app/uploads/a.png');
  });
}
