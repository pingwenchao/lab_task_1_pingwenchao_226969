import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../main.dart';
import '../models/cloud_record.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../theme/apple_palette.dart';
import 'cloud_feed_page.dart';

/// Authenticated workspace shell connecting Lab Task 2 (Cloud Firestore CRUD Feed)
/// and Lab Task 1 (GeoPhoto Camera + GPS + Offline Cache).
class AuthenticatedShell extends StatefulWidget {
  final User user;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final AuthService? authService;
  final FirestoreService? firestoreService;

  const AuthenticatedShell({
    super.key,
    required this.user,
    required this.isDarkMode,
    required this.onToggleTheme,
    this.authService,
    this.firestoreService,
  });

  @override
  State<AuthenticatedShell> createState() => _AuthenticatedShellState();
}

class _AuthenticatedShellState extends State<AuthenticatedShell> {
  int _currentTab = 0;

  FirestoreService get _firestoreService =>
      widget.firestoreService ?? FirestoreService();

  /// Syncs a locally captured Lab 1 GeoPhoto record directly into Cloud Firestore.
  Future<void> _syncGeoPhotoToFirestore(GeoPhotoRecord localRecord) async {
    final fileName = localRecord.imagePath.split(RegExp(r'[/\\]')).last;
    final cloudRecord = CloudGeoRecord(
      id: '',
      uid: widget.user.uid,
      authorEmail: widget.user.email ?? '',
      authorName: widget.user.displayName?.trim().isNotEmpty == true
          ? widget.user.displayName!.trim()
          : (widget.user.email ?? 'Student'),
      title: localRecord.note.isNotEmpty
          ? localRecord.note
          : 'GeoPhoto (${localRecord.timestamp})',
      category: 'GeoPhoto',
      note: 'Status: ${localRecord.locationStatus}',
      locationLabel: localRecord.timestamp,
      latitude: localRecord.latitude,
      longitude: localRecord.longitude,
      localImageRef: fileName,
    );
    await _firestoreService.createRecord(cloudRecord);
  }

  @override
  Widget build(BuildContext context) {
    final palette = ApplePalette(widget.isDarkMode);

    return Scaffold(
      backgroundColor: palette.groupedBackground,
      body: IndexedStack(
        index: _currentTab,
        children: [
          CloudFeedPage(
            user: widget.user,
            isDarkMode: widget.isDarkMode,
            onToggleTheme: widget.onToggleTheme,
            authService: widget.authService,
            firestoreService: _firestoreService,
          ),
          GeoPhotoHomePage(
            isDarkMode: widget.isDarkMode,
            onToggleTheme: widget.onToggleTheme,
            onSyncToCloud: _syncGeoPhotoToFirestore,
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: palette.cardSurface,
          border: Border(
            top: BorderSide(color: palette.separator, width: 0.5),
          ),
        ),
        child: NavigationBar(
          height: 64,
          selectedIndex: _currentTab,
          backgroundColor: palette.cardSurface,
          indicatorColor: palette.accentBlue.withValues(alpha: 0.14),
          onDestinationSelected: (index) {
            HapticFeedback.selectionClick();
            setState(() => _currentTab = index);
          },
          destinations: [
            NavigationDestination(
              icon: Icon(
                CupertinoIcons.cloud,
                color: palette.secondaryText,
              ),
              selectedIcon: Icon(
                CupertinoIcons.cloud_fill,
                color: palette.accentBlue,
              ),
              label: 'Cloud Feed',
            ),
            NavigationDestination(
              icon: Icon(
                CupertinoIcons.camera,
                color: palette.secondaryText,
              ),
              selectedIcon: Icon(
                CupertinoIcons.camera_fill,
                color: palette.accentBlue,
              ),
              label: 'GeoPhoto',
            ),
          ],
        ),
      ),
    );
  }
}
