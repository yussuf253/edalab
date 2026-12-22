import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// Live location channel names shared by the customer app and the Pro app.
String rideTrackingChannel(String rideId) => 'edalab-ride-tracking:$rideId';
String deliveryTrackingChannel(String orderId) =>
    'edalab-delivery-tracking:$orderId';

const String kLocationEvent = 'location';
const String kLocationRequestEvent = 'location-request';

double? _readDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

/// One GPS position sent by the rider/driver over the tracking channel.
class LiveLocationFix {
  const LiveLocationFix({
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
    this.heading,
    this.speed,
    this.status,
  });

  final double latitude;
  final double longitude;
  final double? heading;
  final double? speed;
  final DateTime updatedAt;
  final String? status;

  factory LiveLocationFix.fromBroadcast(Map<String, dynamic> payload) {
    final lat = _readDouble(payload['lat'] ?? payload['latitude']);
    final lng = _readDouble(payload['lng'] ?? payload['longitude']);
    if (lat == null || lng == null) {
      throw const FormatException('Location payload has no coordinates.');
    }
    final rawUpdatedAt = payload['updatedAt'];
    final updatedAt = rawUpdatedAt is num
        ? DateTime.fromMillisecondsSinceEpoch(rawUpdatedAt.toInt())
        : DateTime.tryParse(rawUpdatedAt?.toString() ?? '') ?? DateTime.now();
    return LiveLocationFix(
      latitude: lat,
      longitude: lng,
      heading: _readDouble(payload['heading']),
      speed: _readDouble(payload['speed']),
      updatedAt: updatedAt,
      status: payload['status']?.toString(),
    );
  }

  Map<String, dynamic> toBroadcast() => <String, dynamic>{
    'lat': latitude,
    'lng': longitude,
    if (heading != null) 'heading': heading,
    if (speed != null) 'speed': speed,
    if (status != null && status!.isNotEmpty) 'status': status,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };
}

/// Listens to a rider/driver location broadcast channel.
class LiveTrackingSubscription {
  LiveTrackingSubscription._(this._client, this._channel);

  final SupabaseClient _client;
  final RealtimeChannel _channel;
  bool _disposed = false;

  /// Ask the rider to send its current position right away. Use this when the
  /// screen opens so the first marker does not wait for the next GPS update.
  Future<void> requestLocation() async {
    if (_disposed) return;
    try {
      await _channel.sendBroadcastMessage(
        event: kLocationRequestEvent,
        payload: const <String, dynamic>{},
      );
    } catch (_) {}
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      await _client.removeChannel(_channel);
    } catch (_) {}
  }

  /// Subscribes to [channelName]. Returns null when Supabase is not ready.
  static Future<LiveTrackingSubscription?> subscribe({
    required String channelName,
    required void Function(LiveLocationFix fix) onLocation,
  }) async {
    final client = SupabaseService.client;
    if (client == null) return null;
    final channel = client.channel(channelName);
    channel.onBroadcast(
      event: kLocationEvent,
      callback: (payload) {
        try {
          onLocation(LiveLocationFix.fromBroadcast(payload));
        } catch (_) {}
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
    return LiveTrackingSubscription._(client, channel);
  }
}
