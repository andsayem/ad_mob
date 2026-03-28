import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'ads_service.dart';

// Ads service provider (singleton)
final adsServiceProvider = Provider<AdsService>((ref) => AdsService());
