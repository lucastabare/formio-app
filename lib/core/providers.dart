import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/data/auth_repository_impl.dart';
import '../features/auth/domain/auth_repository.dart';
import 'network/api_client.dart';
import 'network/dio_factory.dart';
import 'storage/token_storage.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

/// Callback que el interceptor invoca cuando la sesión venció. `main()` lo
/// cablea hacia el SessionController (evita un ciclo de providers).
final sessionExpiredCallbackProvider = Provider<void Function()>((ref) => () {});

/// Cliente HTTP autenticado (X-Api-Key + Bearer + refresh).
final dioProvider = Provider<Dio>((ref) => createAuthedDio(
      storage: ref.watch(tokenStorageProvider),
      onSessionExpired: () => ref.read(sessionExpiredCallbackProvider)(),
    ));

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(ref.watch(dioProvider)));

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepositoryImpl(
      publicDio: createPublicDio(),
      api: ref.watch(apiClientProvider),
      storage: ref.watch(tokenStorageProvider),
    ));
