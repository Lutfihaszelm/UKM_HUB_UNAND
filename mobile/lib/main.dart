import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/app.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/firebase_options.dart';

void main() async {
  // Wajib dipanggil sebelum kode async di main()
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi StorageService agar shared_preferences siap dipakai
  await StorageService.instance.init();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const ProviderScope(child: UkmHubApp()));
}
