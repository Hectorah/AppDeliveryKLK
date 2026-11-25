abstract class PushService {
  Future<void> init();
  Future<String?> getToken();
  Stream<Map<String, dynamic>> get foregroundMessages;
}

class NoopPushService implements PushService {
  @override
  Future<void> init() async {
    // TODO: integrar firebase_messaging cuando se configure Firebase del proyecto.
  }

  @override
  Future<String?> getToken() async => null;

  @override
  Stream<Map<String, dynamic>> get foregroundMessages => const Stream.empty();
}
