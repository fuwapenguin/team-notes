import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/domain/constants/backend_functions.dart';

part 'firebase_functions_provider.g.dart';

// The default instance targets us-central1; every callable lives in BackendFunctions.region.
@Riverpod(keepAlive: true)
FirebaseFunctions firebaseFunctions(Ref ref) {
  return FirebaseFunctions.instanceFor(region: BackendFunctions.region);
}
