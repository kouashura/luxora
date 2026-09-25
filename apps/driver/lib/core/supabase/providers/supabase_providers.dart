import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_storage_service.dart';

/// Client Supabase global.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

/// Service Supabase Storage.
final supabaseStorageServiceProvider =
    Provider<SupabaseStorageService>((ref) {
  return SupabaseStorageService(ref.watch(supabaseClientProvider));
});
