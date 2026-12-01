import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:managergame/features/players/domain/face/face_renderer.dart';

void main() {
  test('Dart yüz portu Python referansıyla piksel piksel aynı', () {
    final seedJson =
        json.decode(File('assets/data/players_seed.json').readAsStringSync())
            as List<dynamic>;

    final byUid = <int, Map<String, dynamic>>{
      for (final raw in seedJson)
        (raw as Map<String, dynamic>)['uid'] as int: raw,
    };

    final fixtures =
        Directory('test/fixtures/faces')
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.rgba'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    expect(fixtures, isNotEmpty, reason: 'Referans yüz dosyası bulunamadı');

    for (final file in fixtures) {
      final uid = int.parse(file.uri.pathSegments.last.replaceAll('.rgba', ''));
      final record = byUid[uid];
      expect(record, isNotNull, reason: 'UID $uid seed JSON içinde yok');

      final traits = FaceTraits(
        uid: uid.toString(),
        age: record!['age'] as int,
        skinTone: record['skinTone'] as String,
        faceType: record['faceType'] as String,
        chinType: record['chinType'] as String,
        faceBuild: record['faceBuild'] as String,
        eyeShape: record['eyeShape'] as String,
        eyeSpacing: record['eyeSpacing'] as String,
        eyebrowType: record['eyebrowType'] as String,
        noseType: record['noseType'] as String,
        mouthType: record['mouthType'] as String,
        earType: record['earType'] as String,
        hairStyle: record['hairStyle'] as String,
        hairColor: record['hairColor'] as String,
        beardType: record['beardType'] as String,
        beardColor: record['beardColor'] as String,
        bodyBuild: record['bodyBuild'] as String,
        freckles: record['freckles'] as String,
        eyeColor: record['eyeColor'] as String,
        mole: record['mole'] as String?,
        scar: record['scar'] as String?,
      );

      final actual = renderFacePixels(traits);
      final expected = file.readAsBytesSync();

      expect(actual.length, expected.length, reason: 'UID $uid boyut');

      for (var i = 0; i < expected.length; i++) {
        if (actual[i] != expected[i]) {
          final pixel = i ~/ 4;
          fail(
            'UID $uid farklı: piksel ($pixel) kanal ${i % 4}, '
            'beklenen ${expected[i]}, bulunan ${actual[i]} '
            '(x=${pixel % faceGrid}, y=${pixel ~/ faceGrid})',
          );
        }
      }
    }
  });
}
