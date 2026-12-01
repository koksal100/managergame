import 'package:equatable/equatable.dart';

/// Oyuncunun piksel-art yüzü için fiziksel özellikler.
/// `assets/drawFaces.py` içindeki enum değerleriyle aynı string'leri taşır.
class PlayerFace extends Equatable {
  final int id;
  final int playerId;
  final String skinTone;
  final String faceType;
  final String chinType;
  final String faceBuild;
  final String eyeShape;
  final String eyeSpacing;
  final String eyebrowType;
  final String noseType;
  final String mouthType;
  final String earType;
  final String hairStyle;
  final String hairColor;
  final String beardType;
  final String beardColor;
  final String bodyBuild;
  final String freckles;
  final String eyeColor;
  final String? mole;
  final String? scar;

  const PlayerFace({
    required this.id,
    required this.playerId,
    required this.skinTone,
    required this.faceType,
    required this.chinType,
    required this.faceBuild,
    required this.eyeShape,
    required this.eyeSpacing,
    required this.eyebrowType,
    required this.noseType,
    required this.mouthType,
    required this.earType,
    required this.hairStyle,
    required this.hairColor,
    required this.beardType,
    required this.beardColor,
    required this.bodyBuild,
    required this.freckles,
    required this.eyeColor,
    this.mole,
    this.scar,
  });

  @override
  List<Object?> get props => [
    id,
    playerId,
    skinTone,
    faceType,
    chinType,
    faceBuild,
    eyeShape,
    eyeSpacing,
    eyebrowType,
    noseType,
    mouthType,
    earType,
    hairStyle,
    hairColor,
    beardType,
    beardColor,
    bodyBuild,
    freckles,
    eyeColor,
    mole,
    scar,
  ];
}
