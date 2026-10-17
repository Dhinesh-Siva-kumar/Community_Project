import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/network_image_box.dart';
import '../../../community/domain/entities/community.dart';
import '../../../community/presentation/screens/create_post_screen.dart';
import '../../data/listings_repository_impl.dart';
import '../../domain/listing.dart';

/// Shared submit flow for the listing forms: saves, pops `true`, or returns
/// the error to show.
Future<String?> submitListing(
  BuildContext context,
  WidgetRef ref, {
  required ListingKind kind,
  required Map<String, Object?> fields,
  String? id,
  Map<String, List<PickedImage>> files = const {},
}) async {
  try {
    await ref.read(listingsRepositoryProvider).save(kind, fields, id: id, files: files);
    if (context.mounted) context.pop(true);
    return null;
  } on ApiException catch (e) {
    return e.fieldErrors.isEmpty ? e.message : e.fieldErrors.entries.map((f) => '${f.key}: ${f.value}').join('\n');
  }
}

/// Picks one image (logo / event image) and shows the current or new one.
class SingleImagePicker extends ConsumerWidget {
  const SingleImagePicker({
    super.key,
    required this.label,
    required this.existingPath,
    required this.picked,
    required this.onPicked,
    this.icon = Icons.add_photo_alternate_outlined,
  });

  final String label;
  final String? existingPath;
  final PickedImage? picked;
  final ValueChanged<PickedImage> onPicked;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> pick() async {
      final f = await ref.read(imagePickerProvider).pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (f != null) onPicked(PickedImage(name: f.name, bytes: await f.readAsBytes()));
    }

    return Row(
      children: [
        InkWell(
          onTap: pick,
          borderRadius: BorderRadius.circular(12),
          child: picked != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(picked!.bytes, width: 72, height: 72, fit: BoxFit.cover),
                )
              : NetworkImageBox(
                  path: existingPath,
                  width: 72,
                  height: 72,
                  borderRadius: BorderRadius.circular(12),
                  fallbackIcon: icon,
                ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
        TextButton(onPressed: pick, child: Text(picked == null && existingPath == null ? 'Choose' : 'Change')),
      ],
    );
  }
}

/// Existing gallery paths (removable) plus newly picked images.
class GalleryPicker extends ConsumerWidget {
  const GalleryPicker({
    super.key,
    required this.kept,
    required this.added,
    required this.onChanged,
    this.max = 10,
  });

  final List<String> kept;
  final List<PickedImage> added;
  final void Function(List<String> kept, List<PickedImage> added) onChanged;
  final int max;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remaining = max - kept.length - added.length;
    Future<void> pick() async {
      final files = await ref.read(imagePickerProvider).pickMultiImage(imageQuality: 85, limit: remaining > 1 ? remaining : null);
      final more = [for (final f in files.take(remaining)) PickedImage(name: f.name, bytes: await f.readAsBytes())];
      if (more.isNotEmpty) onChanged(kept, [...added, ...more]);
    }

    Widget thumb(Widget image, VoidCallback remove) => Stack(children: [
          image,
          Positioned(
            top: 0,
            right: 0,
            child: IconButton.filledTonal(
              tooltip: tr('Remove photo'),
              visualDensity: VisualDensity.compact,
              iconSize: 14,
              onPressed: remove,
              icon: const Icon(Icons.close),
            ),
          ),
        ]);

    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final p in kept)
        thumb(
          NetworkImageBox(path: p, width: 76, height: 76, borderRadius: BorderRadius.circular(10)),
          () => onChanged([...kept]..remove(p), added),
        ),
      for (final img in added)
        thumb(
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(img.bytes, width: 76, height: 76, fit: BoxFit.cover),
          ),
          () => onChanged(kept, [...added]..remove(img)),
        ),
      if (remaining > 0)
        SizedBox(
          width: 76,
          height: 76,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(76, 76)),
            onPressed: pick,
            child: const Icon(Icons.add_photo_alternate_outlined),
          ),
        ),
    ]);
  }
}

/// Single-select chip row.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({super.key, required this.options, required this.value, required this.onChanged, this.label});

  final List<(T, String)> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(tr(label!))),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final (v, l) in options)
              ChoiceChip(label: Text(tr(l)), selected: v == value, onSelected: (_) => onChanged(v)),
          ]),
        ],
      );
}

/// Date field opening the platform picker.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.required = false, this.firstDate});

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool required;
  final DateTime? firstDate;

  @override
  Widget build(BuildContext context) => FormField<DateTime>(
        validator: required ? (_) => value == null ? requiredText(null, label) : null : null,
        builder: (state) => InkWell(
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(
              context: context,
              initialDate: value ?? now,
              firstDate: firstDate ?? DateTime(now.year - 1),
              lastDate: DateTime(now.year + 5),
            );
            if (d != null) onChanged(d);
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: required ? '${tr(label)} *' : tr(label),
              errorText: state.errorText,
              suffixIcon: value != null && !required
                  ? IconButton(tooltip: tr('Clear'), icon: const Icon(Icons.close), onPressed: () => onChanged(null))
                  : const Icon(Icons.calendar_today_outlined),
            ),
            isEmpty: value == null,
            child: Text(value == null ? '' : DateFormat('EEE, d MMM y').format(value!)),
          ),
        ),
      );
}

/// HH:mm time field opening the platform picker.
class TimeField extends StatelessWidget {
  const TimeField({super.key, required this.label, required this.value, required this.onChanged, this.required = false});

  final String label;

  /// `HH:mm`.
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool required;

  @override
  Widget build(BuildContext context) => FormField<String>(
        validator: required ? (_) => value == null ? requiredText(null, label) : null : null,
        builder: (state) => InkWell(
          onTap: () async {
            final parts = value?.split(':');
            final t = await showTimePicker(
              context: context,
              initialTime: parts == null
                  ? const TimeOfDay(hour: 18, minute: 0)
                  : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
            );
            if (t != null) {
              onChanged('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: required ? '${tr(label)} *' : tr(label),
              errorText: state.errorText,
              suffixIcon: value != null && !required
                  ? IconButton(tooltip: tr('Clear'), icon: const Icon(Icons.close), onPressed: () => onChanged(null))
                  : const Icon(Icons.schedule),
            ),
            isEmpty: value == null,
            child: Text(value ?? ''),
          ),
        ),
      );
}

String? requiredText(String? v, String label, {int min = 1}) {
  final t = (v ?? '').trim();
  final ta = currentLanguage == AppLanguage.ta;
  if (t.isEmpty) return ta ? '${tr(label)} தேவை' : '$label is required';
  if (t.length < min) return ta ? 'குறைந்தது $min எழுத்துகள்' : 'At least $min characters';
  return null;
}

String? optionalUrl(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return null;
  final u = Uri.tryParse(t.startsWith('http') ? t : 'https://$t');
  return u == null || u.host.isEmpty ? 'Enter a valid link' : null;
}

String? optionalEmail(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return null;
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t) ? null : 'Enter a valid email';
}

/// `https://` added for bare domains, like the web forms do.
String? normaliseUrl(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  return t.startsWith('http://') || t.startsWith('https://') ? t : 'https://$t';
}
