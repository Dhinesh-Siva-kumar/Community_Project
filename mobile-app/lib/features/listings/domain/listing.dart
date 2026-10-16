import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/utils/date_utils.dart';

/// The three directory modules that share list / saved / mine / detail.
enum ListingKind {
  jobs('jobs', 'Jobs', 'job'),
  business('business', 'Businesses', 'business'),
  events('events', 'Events', 'event');

  const ListingKind(this.api, this.label, this.singular);

  /// URL segment: `/api/jobs`, `/api/business`, `/api/events`.
  final String api;
  final String label;
  final String singular;
}

/// Which list: everything visible, the user's saved items, or their own
/// submissions (any moderation status).
enum ListingScope {
  all('All'),
  saved('Saved'),
  mine('Mine');

  const ListingScope(this.label);
  final String label;
}

/// Moderation status shown on "Mine" items.
String statusLabel(String status) => tr(switch (status) {
      'PENDING' => 'Pending approval',
      'NEEDS_INFO' => 'Needs more info',
      'REJECTED' => 'Rejected',
      _ => 'Approved',
    });

/// Common to jobs, businesses and events.
abstract class Listing {
  const Listing({
    required this.id,
    required this.isSaved,
    required this.status,
    this.rejectionReason,
    this.ownerId,
    this.countryId,
    this.stateId,
    this.cityId,
    this.visibilityType,
  });

  final String id;
  final bool isSaved;

  /// The user who posted it (shows Edit / Delete to them).
  final String? ownerId;
  final int? countryId, stateId, cityId;

  /// `COUNTRY` or `WORLDWIDE`.
  final String? visibilityType;

  /// `PENDING`, `APPROVED`, `REJECTED` or `NEEDS_INFO`.
  final String status;
  final String? rejectionReason;

  Listing withSaved(bool saved);
}

String? _join(Iterable<String?> parts, [String sep = ', ']) {
  final p = parts.whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  return p.isEmpty ? null : p.join(sep);
}

class Job extends Listing {
  const Job({
    required super.id,
    required this.title,
    super.isSaved = false,
    super.status = 'APPROVED',
    super.rejectionReason,
    super.ownerId,
    super.countryId,
    super.stateId,
    super.cityId,
    super.visibilityType,
    this.isInterested = false,
    this.companyName,
    this.companyLogo,
    this.companyWebsite,
    this.jobType,
    this.workMode,
    this.shiftType,
    this.education,
    this.city,
    this.state,
    this.country,
    this.fullAddress,
    this.salaryMin,
    this.salaryMax,
    this.salaryCurrency,
    this.salaryType,
    this.salaryHidden = false,
    this.expMin,
    this.expMax,
    this.openings,
    this.description,
    this.responsibilities,
    this.qualifications,
    this.requirements,
    this.benefits,
    this.skills = const [],
    this.workingDays = const [],
    this.workStartTime,
    this.workEndTime,
    this.contactPerson,
    this.contactEmail,
    this.contactPhone,
    this.applicationUrl,
    this.applicationDeadline,
    this.isExpired = false,
    this.isClosingSoon = false,
    this.visaSponsorship,
    this.postedBy,
    this.createdAt,
  });

  final String title;
  final bool isInterested;
  final String? companyName, companyLogo, companyWebsite;
  final String? jobType, workMode, shiftType, education;
  final String? city, state, country, fullAddress;
  final int? salaryMin, salaryMax;
  final String? salaryCurrency, salaryType;
  final bool salaryHidden;
  final int? expMin, expMax, openings;
  final String? description, responsibilities, qualifications, requirements, benefits;
  final List<String> skills, workingDays;
  final String? workStartTime, workEndTime;
  final String? contactPerson, contactEmail, contactPhone, applicationUrl;
  final DateTime? applicationDeadline;
  final bool isExpired, isClosingSoon;
  final String? visaSponsorship;
  final String? postedBy;
  final DateTime? createdAt;

  String? get locationText => _join([city, state, country]);

  /// "50,000 – 80,000 INR / Monthly", or null when hidden / not given.
  String? get salaryText {
    if (salaryHidden || (salaryMin == null && salaryMax == null)) return null;
    final f = NumberFormat.decimalPattern();
    final range = [salaryMin, salaryMax].whereType<int>().map(f.format).join(' – ');
    final type = salaryType == null || salaryType == 'Fixed' ? null : '/ $salaryType';
    return _join([range, salaryCurrency, type], ' ');
  }

  /// Calendar days until [applicationDeadline] (null when there is none or
  /// the job has already expired).
  int? daysLeft({DateTime? now}) {
    if (applicationDeadline == null || isExpired) return null;
    final d = daysUntil(applicationDeadline!, now: now);
    return d < 0 ? null : d;
  }

  String? get experienceText {
    if (expMin == null && expMax == null) return null;
    if (expMax == null) return '$expMin+ yrs';
    return '${expMin ?? 0}–$expMax yrs';
  }

  Job copyWith({bool? isSaved, bool? isInterested}) => Job(
        id: id,
        title: title,
        isSaved: isSaved ?? this.isSaved,
        status: status,
        rejectionReason: rejectionReason,
        ownerId: ownerId,
        countryId: countryId,
        stateId: stateId,
        cityId: cityId,
        visibilityType: visibilityType,
        isInterested: isInterested ?? this.isInterested,
        companyName: companyName,
        companyLogo: companyLogo,
        companyWebsite: companyWebsite,
        jobType: jobType,
        workMode: workMode,
        shiftType: shiftType,
        education: education,
        city: city,
        state: state,
        country: country,
        fullAddress: fullAddress,
        salaryMin: salaryMin,
        salaryMax: salaryMax,
        salaryCurrency: salaryCurrency,
        salaryType: salaryType,
        salaryHidden: salaryHidden,
        expMin: expMin,
        expMax: expMax,
        openings: openings,
        description: description,
        responsibilities: responsibilities,
        qualifications: qualifications,
        requirements: requirements,
        benefits: benefits,
        skills: skills,
        workingDays: workingDays,
        workStartTime: workStartTime,
        workEndTime: workEndTime,
        contactPerson: contactPerson,
        contactEmail: contactEmail,
        contactPhone: contactPhone,
        applicationUrl: applicationUrl,
        applicationDeadline: applicationDeadline,
        isExpired: isExpired,
        isClosingSoon: isClosingSoon,
        visaSponsorship: visaSponsorship,
        postedBy: postedBy,
        createdAt: createdAt,
      );

  @override
  Job withSaved(bool saved) => copyWith(isSaved: saved);
}

/// Opening hours for one weekday (`openingHoursJson.days.MON` etc.).
enum OpenStatus { open, closed, unknown }

class DayHours {
  const DayHours({this.open, this.close, this.is24h = false});

  final String? open, close;
  final bool is24h;

  String get text => is24h ? 'Open 24 hours' : '${open ?? '?'} – ${close ?? '?'}';
}

class Business extends Listing {
  const Business({
    required super.id,
    required this.name,
    super.isSaved = false,
    super.status = 'APPROVED',
    super.rejectionReason,
    super.ownerId,
    super.countryId,
    super.stateId,
    super.cityId,
    super.visibilityType,
    this.description,
    this.logo,
    this.categoryId,
    this.categoryName,
    this.address,
    this.city,
    this.state,
    this.country,
    this.pincode,
    this.phone,
    this.email,
    this.website,
    this.whatsapp,
    this.mapsLink,
    this.latitude,
    this.longitude,
    this.images = const [],
    this.menuImages = const [],
    this.hours = const {},
    this.openingHoursText,
    this.openingDaysText,
    this.postedBy,
    this.createdAt,
  });

  final String name;
  final String? description, logo, categoryId, categoryName;
  final String? address, city, state, country, pincode;
  final String? phone, email, website, whatsapp, mapsLink;
  final double? latitude, longitude;
  final List<String> images, menuImages;

  /// `MON`..`SUN` → hours, from `openingHoursJson` (empty when not set).
  final Map<String, DayHours> hours;

  /// Legacy free-text hours, used when [hours] is empty.
  final String? openingHoursText, openingDaysText;
  final String? postedBy;
  final DateTime? createdAt;

  static const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

  String? get locationText => _join([city, state, country]);

  /// Whether it is open at [now] from the per-day [hours]; [OpenStatus.unknown]
  /// when only the legacy free-text hours exist. Handles closing after
  /// midnight (e.g. 18:00 – 02:00), including yesterday's late hours.
  OpenStatus openStatus(DateTime now) {
    if (hours.isEmpty) return OpenStatus.unknown;
    final minute = now.hour * 60 + now.minute;
    final today = hours[weekdays[now.weekday - 1]];
    final yesterday = hours[weekdays[(now.weekday + 5) % 7]];

    final (yOpen, yClose) = _span(yesterday);
    if (yOpen != null && yClose != null && yClose <= yOpen && minute < yClose) return OpenStatus.open;

    if (today == null) return OpenStatus.closed;
    if (today.is24h) return OpenStatus.open;
    final (open, close) = _span(today);
    if (open == null || close == null) return OpenStatus.unknown;
    final isOpen = close > open ? minute >= open && minute < close : minute >= open;
    return isOpen ? OpenStatus.open : OpenStatus.closed;
  }

  static (int?, int?) _span(DayHours? h) =>
      h == null || h.is24h ? (null, null) : (_minutes(h.open), _minutes(h.close));

  /// "09:30" → 570.
  static int? _minutes(String? hhmm) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(hhmm?.trim() ?? '');
    return m == null ? null : int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }

  String? get fullAddress => _join([address, city, state, pincode, country]);

  @override
  Business withSaved(bool saved) => Business(
        id: id,
        name: name,
        isSaved: saved,
        status: status,
        rejectionReason: rejectionReason,
        ownerId: ownerId,
        countryId: countryId,
        stateId: stateId,
        cityId: cityId,
        visibilityType: visibilityType,
        description: description,
        logo: logo,
        categoryId: categoryId,
        categoryName: categoryName,
        address: address,
        city: city,
        state: state,
        country: country,
        pincode: pincode,
        phone: phone,
        email: email,
        website: website,
        whatsapp: whatsapp,
        mapsLink: mapsLink,
        latitude: latitude,
        longitude: longitude,
        images: images,
        menuImages: menuImages,
        hours: hours,
        openingHoursText: openingHoursText,
        openingDaysText: openingDaysText,
        postedBy: postedBy,
        createdAt: createdAt,
      );
}

class Event extends Listing {
  const Event({
    required super.id,
    required this.title,
    super.isSaved = false,
    super.status = 'APPROVED',
    super.rejectionReason,
    super.ownerId,
    super.countryId,
    super.stateId,
    super.cityId,
    super.visibilityType,
    this.description,
    this.images = const [],
    this.eventDate,
    this.eventTime,
    this.eventEndTime,
    this.timezone,
    this.category,
    this.mode,
    this.locationLink,
    this.bookingUrl,
    this.address,
    this.venue,
    this.pincode,
    this.country,
    this.postedBy,
  });

  final String title;
  final String? description;
  final List<String> images;
  final DateTime? eventDate;
  final String? eventTime, eventEndTime, timezone;
  final String? category, mode;
  final String? locationLink, bookingUrl;
  final String? address, venue, pincode, country;
  final String? postedBy;

  bool get isOnline => mode == 'Online';

  /// Calendar days until the event (negative once it has passed).
  int? daysUntilEvent({DateTime? now}) => eventDate == null ? null : daysUntil(eventDate!, now: now);

  String get placeText =>
      isOnline ? 'Online' : _join([venue, address]) ?? 'Location to be announced';

  /// "Sat, 12 Oct 2026 · 18:00 – 21:00".
  String? get whenText {
    if (eventDate == null) return null;
    final day = DateFormat('EEE, d MMM y').format(eventDate!);
    final time = _join([eventTime, eventEndTime], ' – ');
    return _join([day, time], ' · ');
  }

  @override
  Event withSaved(bool saved) => Event(
        id: id,
        title: title,
        isSaved: saved,
        status: status,
        rejectionReason: rejectionReason,
        ownerId: ownerId,
        countryId: countryId,
        stateId: stateId,
        cityId: cityId,
        visibilityType: visibilityType,
        description: description,
        images: images,
        eventDate: eventDate,
        eventTime: eventTime,
        eventEndTime: eventEndTime,
        timezone: timezone,
        category: category,
        mode: mode,
        locationLink: locationLink,
        bookingUrl: bookingUrl,
        address: address,
        venue: venue,
        pincode: pincode,
        country: country,
        postedBy: postedBy,
      );
}

/// A business / event category (filter chips).
class ListingCategory {
  const ListingCategory({
    required this.id,
    required this.name,
    this.count = 0,
    this.description,
    this.isActive = true,
    this.displayOrder = 0,
    this.isCritical = false,
  });

  final String id;
  final String name;
  final int count;
  final String? description;

  /// Disabled categories are hidden from pickers but keep existing items.
  final bool isActive;
  final int displayOrder;

  /// Business only: critical services are reviewed first.
  final bool isCritical;
}
