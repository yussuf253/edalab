import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:edalab/core/localization/app_localizations.dart';
import 'package:edalab/features/pharmacy/widgets/pharmacy_nearby_card.dart';

void main() {
  final l10n = AppLocalizations(const Locale('en'));

  /// The nearby pharmacy rail as the screen builds it: a horizontal scroll of
  /// intrinsic-height cards, so the rail is exactly as tall as the cards need.
  Widget rail(double textScale) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < 2; index++)
                    PharmacyNearbyCard(
                      name: 'PHARMACIE LA NATION',
                      address: 'Rue de Rome, Djibouti-ville',
                      distanceLabel: '1.4 km',
                      rating: 4.6,
                      reviewCount: 128,
                      productCount: 96,
                      l10n: l10n,
                      onTap: () {},
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  for (final scale in <double>[1.0, 1.5, 2.0, 2.5]) {
    testWidgets('nearby pharmacy rail has no overflow at ${scale}x text', (
      tester,
    ) async {
      await tester.pumpWidget(rail(scale));

      expect(tester.takeException(), isNull);
      expect(find.text('PHARMACIE LA NATION'), findsNWidgets(2));
      expect(find.text('1.4 km'), findsNWidgets(2));
    });
  }

  testWidgets('the rail grows with the text scale', (tester) async {
    await tester.pumpWidget(rail(1.0));
    final normalHeight = tester.getSize(find.byType(IntrinsicHeight)).height;

    await tester.pumpWidget(rail(2.0));
    final largeHeight = tester.getSize(find.byType(IntrinsicHeight)).height;

    expect(largeHeight, greaterThan(normalHeight));
  });
}
