import 'package:cloud_firestore/cloud_firestore.dart';

/// Structured record persisted in Cloud Firestore (`geo_logs` collection)
/// for Lab Task 2 Option B (Cloud Firestore CRUD).
class CloudGeoRecord {
  final String id;
  final String uid;
  final String authorEmail;
  final String authorName;
  final String title;
  final String category;
  final String note;
  final String locationLabel;
  final double? latitude;
  final double? longitude;
  final String localImageRef;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CloudGeoRecord({
    required this.id,
    required this.uid,
    required this.authorEmail,
    required this.authorName,
    required this.title,
    required this.category,
    this.note = '',
    this.locationLabel = '',
    this.latitude,
    this.longitude,
    this.localImageRef = '',
    this.createdAt,
    this.updatedAt,
  });

  static const List<String> categories = [
    'GeoPhoto',
    'Campus',
    'Budget',
    'Field Note',
  ];

  /// Deserializes a Firestore document snapshot into a typed [CloudGeoRecord].
  factory CloudGeoRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return CloudGeoRecord(
      id: doc.id,
      uid: (data['uid'] as String?) ?? '',
      authorEmail: (data['authorEmail'] as String?) ?? '',
      authorName: (data['authorName'] as String?) ?? '',
      title: (data['title'] as String?) ?? 'Untitled Record',
      category: (data['category'] as String?) ?? 'Field Note',
      note: (data['note'] as String?) ?? '',
      locationLabel: (data['locationLabel'] as String?) ?? '',
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      localImageRef: (data['localImageRef'] as String?) ?? '',
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
    );
  }

  /// Creates the Firestore payload for a brand-new document.
  Map<String, dynamic> toCreateMap() {
    return {
      'uid': uid,
      'authorEmail': authorEmail,
      'authorName': authorName,
      'title': title,
      'category': category,
      'note': note,
      'locationLabel': locationLabel,
      'latitude': latitude,
      'longitude': longitude,
      'localImageRef': localImageRef,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Creates the Firestore payload when editing an existing document.
  Map<String, dynamic> toUpdateMap() {
    return {
      'title': title,
      'category': category,
      'note': note,
      'locationLabel': locationLabel,
      'latitude': latitude,
      'longitude': longitude,
      'localImageRef': localImageRef,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static DateTime? _parseTimestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  String get formattedUpdatedAt {
    final dt = (updatedAt ?? createdAt)?.toLocal();
    if (dt == null) return 'Syncing...';
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm:$ss';
  }
}
