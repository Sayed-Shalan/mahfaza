import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/auth_repository.dart';
import 'local_auth_biometric_gateway.dart';
import 'secure_auth_repository.dart';

final biometricGatewayProvider = Provider<BiometricGateway>((ref) {
  return LocalAuthBiometricGateway();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return SecureAuthRepository(biometrics: ref.watch(biometricGatewayProvider));
});
