import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/database_provider.dart';
import '../../domain/services/managed_player_action_service.dart';
import '../../../transfers/providers/transfer_provider.dart';

final managedPlayerActionServiceProvider = Provider<ManagedPlayerActionService>(
  (ref) {
    return ManagedPlayerActionService(
      ref.watch(appDatabaseProvider),
      transferEngine: ref.watch(transferEngineProvider),
    );
  },
);
