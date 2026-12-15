import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/cloud_record.dart';

/// Encapsulates Cloud Firestore real-time streams and CRUD operations
/// on the `geo_logs` collection (100% Free Spark Plan — Option B).
class FirestoreService {
  static const String collectionName = 'geo_logs';

  final FirebaseFirestore _firestore;

  FirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(collectionName);

  /// Streams all records owned by [uid] in real time, sorted newest-first
  /// on the client so no manual Firestore composite index is required.
  Stream<List<CloudGeoRecord>> watchUserRecords(String uid) {
    return _collection
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      final items = snapshot.docs
          .map((doc) => CloudGeoRecord.fromFirestore(doc))
          .toList();
      items.sort((a, b) {
        final aTime =
            a.updatedAt ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime =
            b.updatedAt ?? b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return items;
    });
  }

  /// Creates a new Firestore document and returns its generated document ID.
  Future<String> createRecord(CloudGeoRecord record) async {
    final docRef = await _collection.add(record.toCreateMap());
    return docRef.id;
  }

  /// Updates an existing Firestore document by its [CloudGeoRecord.id].
  Future<void> updateRecord(CloudGeoRecord record) async {
    await _collection.doc(record.id).update(record.toUpdateMap());
  }

  /// Permanently deletes a Firestore document by its [docId].
  Future<void> deleteRecord(String docId) async {
    await _collection.doc(docId).delete();
  }

  /// Translates [FirebaseException] codes into user-friendly messages.
  static String friendlyFirestoreError(Object error) {
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Firestore permission denied. Check your Firestore Security Rules in Firebase Console.';
        case 'unavailable':
          return 'Cloud Firestore is temporarily unavailable. Check your internet connection.';
        case 'deadline-exceeded':
          return 'Network request timed out. Please try again.';
        case 'not-found':
          return 'This record no longer exists in Cloud Firestore.';
        default:
          return error.message ?? 'Firestore error (${error.code}).';
      }
    }
    return 'Unable to reach Cloud Firestore: $error';
  }
}
