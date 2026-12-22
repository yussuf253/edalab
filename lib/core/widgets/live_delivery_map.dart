import 'dart:async';

import 'package:flutter/material.dart';

import '../../features/ride/widgets/ride_route_preview.dart';
import '../localization/app_localizations.dart';
import '../services/live_tracking.dart';

/// Live map of the assigned courier, fed by the Pro app over Supabase
/// Realtime. It shows nothing until the first GPS fix arrives.
class LiveDeliveryMap extends StatefulWidget {
  const LiveDeliveryMap({
    super.key,
    required this.orderId,
    required this.courierLabel,
    required this.color,
    required this.icon,
    this.height = 200,
  });

  final String orderId;
  final String courierLabel;
  final Color color;
  final IconData icon;
  final double height;

  @override
  State<LiveDeliveryMap> createState() => _LiveDeliveryMapState();
}

class _LiveDeliveryMapState extends State<LiveDeliveryMap> {
  LiveLocationFix? _fix;
  LiveTrackingSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  Future<void> _subscribe() async {
    final sub = await LiveTrackingSubscription.subscribe(
      channelName: deliveryTrackingChannel(widget.orderId),
      onLocation: (fix) {
        if (!mounted) return;
        setState(() => _fix = fix);
      },
    );
    if (!mounted) {
      await sub?.dispose();
      return;
    }
    _sub = sub;
    await sub?.requestLocation();
  }

  @override
  void dispose() {
    unawaited(_sub?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fix = _fix;
    if (fix == null) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: RideRoutePreview(
        title: context.l10n.t('tracking.live_map'),
        driver: RideMapPoint(
          label: widget.courierLabel,
          latitude: fix.latitude,
          longitude: fix.longitude,
          color: widget.color,
          icon: widget.icon,
        ),
        height: widget.height,
        showMyLocation: false,
      ),
    );
  }
}

