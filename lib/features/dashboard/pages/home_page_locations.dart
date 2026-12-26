import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

/// Explains why location is needed before the system asks for it. Closes with
/// `true` when attendance can go on.
class LocationPermissionSheet extends StatefulWidget {
  const LocationPermissionSheet({super.key});

  @override
  State<LocationPermissionSheet> createState() =>
      _LocationPermissionSheetState();
}

class _LocationPermissionSheetState extends State<LocationPermissionSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _ask() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!mounted) return;
      if (permission == LocationPermission.denied) {
        setState(
          () => _error = 'Attendance cannot be marked without location.',
        );
        return;
      }
      // The next page finds the position. It also explains what to do when
      // location is switched off or blocked in the settings.
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Location permission failed: $e');
      if (mounted) {
        setState(
          () => _error = 'Could not ask for location. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppSheet(
    title: 'Location is needed',
    subtitle: 'It confirms where you check in and check out.',
    children: [
      if (_error != null) ...[InlineNote(_error!), Gap.m],
      AppButton('Allow location', busy: _busy, onPressed: _ask),
    ],
  );
}
