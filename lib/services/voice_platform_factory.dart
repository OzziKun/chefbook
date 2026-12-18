import 'voice_platform_adapter.dart';
import 'voice_platform_stub.dart'
    if (dart.library.io) 'voice_platform_io.dart'
    if (dart.library.js_interop) 'voice_platform_web.dart';

VoicePlatformAdapter createVoicePlatformAdapter() =>
    createVoicePlatformAdapterImpl();
