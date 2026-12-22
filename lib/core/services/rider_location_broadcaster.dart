import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'live_tracking.dart';
import 'supabase_service.dart';

/// Streams the rider's GPS position to customers over a Supabase Realtime
/// broadcast channel while a ride or delivery is active.
///
/// The channel is shared by the customer app and the Pro app. The rider sends
/// a `location` message on every meaningful GPS move and also replies to a
/// `location-request` message, so a tracking screen that opens late gets the
/// current position at once.
class RiderLocationBroadcaster {
  RiderLocationBroadcaster({required this.channelName, this.statusProvider});

  final String channelName;
  final String? Function()? statusProvider;

  RealtimeChannel? _channel;
  StreamSubscription<Position>? _positionSub;
  LiveLocationFix? _lastFix;
  bool _started = false;
  bool _disposed = false;

  LiveLocationFix? get lastFix => _lastFix;

  Future<void> start() async {
    if (_started || _disposed) return;
    final client = SupabaseService.client;
    if (client == null) return;
    _started = true;

    final channel = client.channel(channelName);
    channel.onBroadcast(
      event: kLocationRequestEvent,
      callback: (_) {
        unawaited(_sendLastFix());
      },
    );
    final joined = Completer<void>();
    channel.subscribe((status, _) {
      if (status == RealtimeSubscribeStatus.subscribed &&
          !joined.isCompleted) {
        joined.complete();
      }
    });
    await joined.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () {},
    );
    if (_disposed) {
      await client.removeChannel(channel);
      return;
    }
    _channel = channel;

    if (!await _ensurePermission()) return;
    if (_disposed) return;

    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null && !_disposed) _emitPosition(last);
    } catch (_) {}

    try {
      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 8,
        ),
      ).listen(
        (position) {
          if (!_disposed) _emitPosition(position);
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  Future<bool> _ensurePermission() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  void _emitPosition(Position position) {
    _lastFix = LiveLocationFix(
      latitude: position.latitude,
      longitude: position.longitude,
      heading: position.heading,
      speed: position.speed,
      status: statusProvider?.call(),
      updatedAt: DateTime.now(),
    );
    unawaited(_sendLastFix());
  }

  Future<void> _sendLastFix() async {
    final channel = _channel;
    final fix = _lastFix;
    if (_disposed || channel == null || fix == null) return;
    try {
      await channel.sendBroadcastMessage(
        event: kLocationEvent,
        payload: fix.toBroadcast(),
      );
    } catch (_) {}
  }

  Future<void> stop() async {
    if (_disposed) return;
    _disposed = true;
    await _positionSub?.cancel();
    _positionSub = null;
    final channel = _channel;
    _channel = null;
    final client = SupabaseService.client;
    if (channel != null && client != null) {
      try {
        await client.removeChannel(channel);
      } catch (_) {}
    }
  }
}
