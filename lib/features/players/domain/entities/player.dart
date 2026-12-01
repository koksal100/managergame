import 'package:equatable/equatable.dart';

class Player extends Equatable {
  final int id;
  final String name;
  final int age;
  final int? clubId;
  final int? agentId;
  final String position;
  final double ca; // Current Ability
  final int pa; // Potential Ability
  final int reputation;
  final int marketValue;

  // Seed/source identity and extra player data.
  final int? uid;
  final int? nationalityId;
  final String? nationality;
  final String? positionsDesc;
  final double? attack;
  final double? defense;
  final double? physical;
  final double? goalkeeping;

  const Player({
    required this.id,
    required this.name,
    required this.age,
    this.clubId,
    this.agentId,
    required this.position,
    required this.ca,
    required this.pa,
    required this.reputation,
    required this.marketValue,
    this.uid,
    this.nationalityId,
    this.nationality,
    this.positionsDesc,
    this.attack,
    this.defense,
    this.physical,
    this.goalkeeping,
  });

  @override
  List<Object?> get props => [
    id,
    name,
    age,
    clubId,
    agentId,
    position,
    ca,
    pa,
    reputation,
    marketValue,
    uid,
    nationalityId,
    nationality,
    positionsDesc,
    attack,
    defense,
    physical,
    goalkeeping,
  ];
}
