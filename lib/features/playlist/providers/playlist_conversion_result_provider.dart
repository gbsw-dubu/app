import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/playlist_conversion_result.dart';

// The conversion service can provide a completed result for the active video.
final playlistConversionResultProvider = FutureProvider.autoDispose
    .family<PlaylistConversionResult?, Uri>((ref, videoUrl) => null);
