import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/firestore_public_profile_repository.dart';
import '../../domain/models/public_profile.dart';
import '../../domain/repositories/public_profile_repository.dart';
import '../auth/auth_providers.dart';

/// Repository for the world-readable [PublicProfile] projection.
final publicProfileRepositoryProvider = Provider<PublicProfileRepository>(
  (ref) => FirestorePublicProfileRepository(ref.watch(firestoreProvider)),
);

/// Streams one [PublicProfile] by uid.
///
/// The only way to resolve another person's name, avatar or phone-verified
/// flag: `users/{uid}` is readable by its owner alone, since it holds the phone
/// number and the email.
///
/// autoDispose: a reviews list instantiates one provider per distinct uid, which
/// would otherwise accumulate Firestore listeners for the app's lifetime.
final publicProfileByIdProvider = StreamProvider.autoDispose
    .family<PublicProfile?, String>((ref, uid) {
      return ref.watch(publicProfileRepositoryProvider).watchById(uid);
    });
