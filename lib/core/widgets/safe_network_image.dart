import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Network image provider that checks the bytes before the platform decoder
/// sees them.
///
/// The KikiDrop catalogue mixes AVIF and other files under several
/// extensions, and some URLs return an error page instead of an image. When
/// such bytes reach the Android image decoder, the engine logs a
/// `Failed to decode image` error and the URL is retried forever. This
/// provider downloads the bytes first, accepts only common formats the engine
/// can decode (JPEG, PNG, GIF, WebP, BMP), and throws for anything else so
/// [Image.errorBuilder] shows the app's own fallback.
@immutable
class SafeNetworkImageProvider
    extends ImageProvider<SafeNetworkImageProvider> {
  const SafeNetworkImageProvider(this.url, {this.scale = 1.0});

  final String url;
  final double scale;

  @override
  Future<SafeNetworkImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<SafeNetworkImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    SafeNetworkImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: key.scale,
      debugLabel: key.url,
      informationCollector: () => <DiagnosticsNode>[
        ErrorDescription('URL: ${key.url}'),
      ],
    );
  }

  Future<ui.Codec> _loadAsync(
    SafeNetworkImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    final response = await http
        .get(Uri.parse(key.url))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      debugPrint(
        '[SafeNetworkImage] HTTP ${response.statusCode}: ${key.url}',
      );
      throw Exception(
        'Image request failed (${response.statusCode}): ${key.url}',
      );
    }
    final bytes = response.bodyBytes;
    final reason = unsupportedImageReason(bytes);
    if (reason != null) {
      debugPrint('[SafeNetworkImage] skipped ($reason): ${key.url}');
      throw Exception('Skipped image ($reason): ${key.url}');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      return await decode(buffer);
    } catch (error) {
      // Bytes passed the format check but the platform decoder still refused
      // them (truncated or corrupt file). Log the URL so the bad row can be
      // fixed in the catalogue; [Image.errorBuilder] shows the fallback.
      debugPrint('[SafeNetworkImage] decode failed: ${key.url} ($error)');
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) {
    return other is SafeNetworkImageProvider &&
        other.url == url &&
        other.scale == scale;
  }

  @override
  int get hashCode => Object.hash(url, scale);

  @override
  String toString() => 'SafeNetworkImageProvider("$url", scale: $scale)';
}

/// Returns null when [bytes] start like an image the platform decoder can
/// handle, or a short reason when they do not.
@visibleForTesting
String? unsupportedImageReason(Uint8List bytes) {
  if (bytes.length < 12) return 'too small';
  bool startsWith(List<int> magic) {
    for (var i = 0; i < magic.length; i++) {
      if (bytes[i] != magic[i]) return false;
    }
    return true;
  }

  // AVIF / HEIC share the ISO-BMFF `ftyp` box. Android cannot decode AVIF on
  // many devices, so reject the whole family before decoding.
  if (bytes[4] == 0x66 &&
      bytes[5] == 0x74 &&
      bytes[6] == 0x79 &&
      bytes[7] == 0x70) {
    return 'AVIF/HEIC format';
  }
  if (startsWith(const [0xFF, 0xD8, 0xFF])) return null; // JPEG
  if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return null; // PNG
  }
  if (startsWith(const [0x47, 0x49, 0x46, 0x38])) return null; // GIF
  if (startsWith(const [0x52, 0x49, 0x46, 0x46]) &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return null; // WebP
  }
  if (startsWith(const [0x42, 0x4D])) return null; // BMP
  return 'unrecognised format';
}

/// Drop-in replacement for [Image.network] that uses
/// [SafeNetworkImageProvider]. Takes the same layout arguments and an
/// optional [errorBuilder], which also covers bytes the provider rejects.
class SafeNetworkImage extends StatelessWidget {
  const SafeNetworkImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.errorBuilder,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final AlignmentGeometry alignment;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  Widget build(BuildContext context) {
    return Image(
      image: SafeNetworkImageProvider(url),
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      errorBuilder: errorBuilder,
    );
  }
}
