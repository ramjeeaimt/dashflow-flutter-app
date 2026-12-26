import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:dashflow/core/api/api_provider.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/shared/ui/app_ui.dart';

/// Confirms check-in or check-out at the phone's real position. There is
/// deliberately no way to pick another place: attendance depends on where the
/// person actually is.
class LocationConfirmPage extends ConsumerStatefulWidget {
  final bool isCheckIn;
  final String? employeeId;
  final String? attendanceId;
  const LocationConfirmPage({
    super.key,
    required this.isCheckIn,
    this.employeeId,
    this.attendanceId,
  });

  @override
  ConsumerState<LocationConfirmPage> createState() =>
      _LocationConfirmPageState();
}

class _LocationConfirmPageState extends ConsumerState<LocationConfirmPage>
    with WidgetsBindingObserver {
  /// Metres up to which the position is shown as a good one.
  static const _goodAccuracy = 50;

  GoogleMapController? mapController;
  LatLng? currentPosition;
  String address = "Fetching address...";
  double accuracy = 0.0;

  bool _locating = false;
  String? _locationError;
  Future<bool> Function()? _openSettings;
  bool _openedSettings = false;

  /// pending, approved or rejected; null when nothing was asked for today.
  String? _wfhStatus;
  bool _askingWfh = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _determinePosition();
    if (widget.isCheckIn) _loadWfhStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    mapController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the settings screen this page opened.
    if (state == AppLifecycleState.resumed && _openedSettings) {
      _openedSettings = false;
      _determinePosition();
    }
  }

  Future<void> _determinePosition() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationError = null;
      _openSettings = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _failLocation(
          'Location is turned off. Please turn it on to continue.',
          openSettings: Geolocator.openLocationSettings,
        );
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        _failLocation('Location permission is needed to mark attendance.');
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        _failLocation(
          'Location permission is blocked. Please allow it in the app settings.',
          openSettings: Geolocator.openAppSettings,
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 25),
        ),
      );
      if (!mounted) return;
      final target = LatLng(position.latitude, position.longitude);
      setState(() {
        currentPosition = target;
        accuracy = position.accuracy;
        address = "Fetching address...";
      });
      mapController?.animateCamera(CameraUpdate.newLatLngZoom(target, 16));
      unawaited(_loadAddress(position));
    } on TimeoutException {
      _failLocation(
        'Your location could not be found. Move near a window or go outside, then try again.',
      );
    } catch (e) {
      debugPrint('Location failed: $e');
      _failLocation('Your location could not be found. Please try again.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _failLocation(String message, {Future<bool> Function()? openSettings}) {
    if (!mounted) return;
    setState(() {
      // An old position must not be used for attendance after a failed refresh.
      currentPosition = null;
      _locationError = message;
      _openSettings = openSettings;
    });
  }

  Future<void> _loadAddress(Position position) async {
    String result;
    try {
      final places = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      ).timeout(const Duration(seconds: 10));
      final place = places.first;
      result = [
        place.street,
        place.subLocality,
        place.locality,
        place.administrativeArea,
        place.postalCode,
      ].where((part) => part != null && part.trim().isNotEmpty).join(', ');
    } catch (_) {
      result = '';
    }
    if (!mounted) return;
    setState(() {
      address = result.isEmpty
          ? '${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}'
          : result;
    });
  }

  String get _today => DateFormat('yyyy-MM-dd').format(DateTime.now());

  Future<void> _loadWfhStatus() async {
    final userId = widget.employeeId;
    if (userId == null) return;
    try {
      final requests = await ApiService.getWorkFromHomeRequests(userId);
      final today = _today;
      final statuses = requests
          .whereType<Map>()
          .where((r) {
            final start = '${r['startDate']}'.split('T').first;
            final end = '${r['endDate']}'.split('T').first;
            return start.compareTo(today) <= 0 && end.compareTo(today) >= 0;
          })
          .map((r) => '${r['status']}'.toLowerCase())
          .toList();
      if (!mounted || statuses.isEmpty) return;
      setState(() {
        _wfhStatus = statuses.contains('approved')
            ? 'approved'
            : statuses.contains('pending')
            ? 'pending'
            : statuses.first;
      });
    } catch (e) {
      debugPrint('Work from home status unavailable: $e');
    }
  }

  Future<void> _askWorkFromHome() async {
    final userId = widget.employeeId;
    if (userId == null) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _WfhReasonDialog(),
    );
    if (reason == null || !mounted) return;
    setState(() => _askingWfh = true);
    try {
      await ApiService.requestWorkFromHome(
        employeeId: userId,
        startDate: _today,
        endDate: _today,
        reason: reason,
      );
      if (!mounted) return;
      setState(() => _wfhStatus = 'pending');
      showMessage(
        context,
        'Request sent. You can check in from home once HR approves it.',
      );
    } catch (e) {
      if (mounted) _showErrorDialog('Request not sent', e.toString());
    } finally {
      if (mounted) setState(() => _askingWfh = false);
    }
  }

  Future<void> _confirmLocation() async {
    final position = currentPosition;
    if (position == null) return;
    final notifier = ref.read(locationActionProvider.notifier);

    if (widget.isCheckIn) {
      if (widget.employeeId == null) {
        _showErrorDialog('Check-in failed', 'Your profile is not loaded yet.');
        return;
      }
      await notifier.checkIn(
        widget.employeeId!,
        position.latitude,
        position.longitude,
        address,
        "",
      );
    } else {
      if (widget.attendanceId == null) {
        _showErrorDialog(
          'Check-out failed',
          "Today's check-in was not found. Please go back and refresh.",
        );
        return;
      }
      await notifier.checkOut(
        widget.attendanceId!,
        position.latitude,
        position.longitude,
        "",
      );
    }
  }

  void _onActionState(ApiState? previous, ApiState next) {
    if (next.status == ApiStatus.success) {
      showMessage(context, next.message ?? 'Saved.');
      Navigator.pop(context, true);
    } else if (next.status == ApiStatus.error) {
      final message = next.message ?? "Something went wrong.";
      final lower = message.toLowerCase();
      if (lower.contains("already checked in") ||
          lower.contains("already checked out")) {
        showMessage(context, message);
        Navigator.pop(context, true);
      } else {
        _showErrorDialog(
          widget.isCheckIn ? 'Check-in failed' : 'Check-out failed',
          message,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ApiState>(locationActionProvider, _onActionState);
    final isSaving =
        ref.watch(locationActionProvider).status == ApiStatus.loading;

    return Scaffold(
      appBar: AppBar(title: Text(widget.isCheckIn ? 'Check in' : 'Check out')),
      body: Column(
        children: [
          Expanded(child: _buildMapArea(isSaving)),
          _buildPanel(isSaving),
        ],
      ),
    );
  }

  /// The map with its own button, and the round top of the panel laid over it.
  Widget _buildMapArea(bool isSaving) => Stack(
    fit: StackFit.expand,
    children: [
      _buildMap(),
      if (currentPosition != null)
        Positioned(
          right: AppSpace.l,
          bottom: AppSpace.xxl + AppSpace.l,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: AppRadius.m,
              boxShadow: AppShadow.card,
            ),
            child: AppIconButton(
              Icons.my_location_rounded,
              tooltip: 'Find my location again',
              onPressed: isSaving || _locating ? null : _determinePosition,
            ),
          ),
        ),
      const Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: AppSpace.xxl,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: AppRadius.sheet,
            boxShadow: AppShadow.raised,
          ),
        ),
      ),
    ],
  );

  Widget _buildMap() {
    final error = _locationError;
    if (error != null) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.location_off_outlined,
            title: error,
            actionLabel: 'Open settings',
            onAction: _openSettings == null
                ? null
                : () {
                    _openedSettings = true;
                    _openSettings?.call();
                  },
          ),
        ),
      );
    }
    final position = currentPosition;
    if (position == null) {
      return const Center(child: AppLoader(text: 'Finding your location...'));
    }
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: position, zoom: 16),
      padding: const EdgeInsets.only(bottom: AppSpace.xxl),
      myLocationEnabled: true,
      // The page has its own button, and two fingers zoom the map.
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      circles: {
        Circle(
          circleId: const CircleId('accuracy'),
          center: position,
          radius: accuracy,
          strokeWidth: 1,
          strokeColor: AppColors.primaryLight,
          fillColor: AppColors.soft(AppColors.primaryLight),
        ),
      },
      onMapCreated: (controller) => mapController = controller,
    );
  }

  Widget _buildPanel(bool isSaving) {
    final ready = currentPosition != null;
    return ColoredBox(
      color: AppColors.card,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(
            left: AppSpace.l,
            right: AppSpace.l,
            bottom: AppSpace.l,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (ready) ...[_buildPlace(), Gap.l],
              if (widget.isCheckIn) ...[_buildWfhRow(), Gap.l],
              if (ready)
                AppButton(
                  widget.isCheckIn ? 'Check in here' : 'Check out here',
                  busy: isSaving,
                  onPressed: _locating ? null : _confirmLocation,
                )
              else
                AppButton(
                  'Find my location again',
                  icon: Icons.my_location_rounded,
                  busy: _locating,
                  onPressed: _determinePosition,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlace() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const IconTile(Icons.place_rounded, round: true),
      Gap.m,
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('You are here', style: AppText.caption),
                ),
                Pill(
                  'Accurate to ${accuracy.toStringAsFixed(0)} m',
                  accuracy <= _goodAccuracy
                      ? AppColors.success
                      : AppColors.warning,
                ),
              ],
            ),
            Gap.xs,
            Text(
              address,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.strong,
            ),
          ],
        ),
      ),
    ],
  );

  Widget _buildWfhRow() {
    final (String text, Color color) = switch (_wfhStatus) {
      'approved' => (
        'Work from home is approved for today.',
        AppColors.success,
      ),
      'pending' => (
        'Your work from home request is waiting for approval.',
        AppColors.warning,
      ),
      'rejected' => (
        'Your work from home request was not approved.',
        AppColors.error,
      ),
      _ => ('Working from home today?', AppColors.mutedForeground),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.m,
        vertical: AppSpace.s,
      ),
      constraints: const BoxConstraints(minHeight: AppSize.control),
      decoration: BoxDecoration(
        color: _wfhStatus == null ? AppColors.mutedSoft : AppColors.soft(color),
        borderRadius: AppRadius.m,
      ),
      child: Row(
        children: [
          Icon(Icons.home_work_rounded, color: color, size: AppSize.icon),
          Gap.s,
          Expanded(child: Text(text, style: AppText.label.tint(color))),
          if (_wfhStatus == null)
            AppButton(
              'Ask approval',
              kind: AppButtonKind.soft,
              small: true,
              busy: _askingWfh,
              onPressed: _askWorkFromHome,
            ),
        ],
      ),
    );
  }

  void _showErrorDialog(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          AppButton(
            'OK',
            small: true,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }
}

class _WfhReasonDialog extends StatefulWidget {
  const _WfhReasonDialog();

  @override
  State<_WfhReasonDialog> createState() => _WfhReasonDialogState();
}

class _WfhReasonDialogState extends State<_WfhReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reason = _controller.text.trim();
    return AlertDialog(
      title: const Text('Work from home today'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 3,
        maxLength: 300,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(hintText: 'Reason'),
      ),
      actions: [
        AppButton(
          'Cancel',
          kind: AppButtonKind.outline,
          small: true,
          onPressed: () => Navigator.pop(context),
        ),
        AppButton(
          'Send request',
          small: true,
          onPressed: reason.isEmpty
              ? null
              : () => Navigator.pop(context, reason),
        ),
      ],
    );
  }
}
