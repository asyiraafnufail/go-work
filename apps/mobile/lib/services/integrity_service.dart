/// Interface for future Play Integrity (Android) and App Attest (iOS) integration.
abstract class AppIntegrityService {
  Future<String?> requestAttestationToken();
}

class StubAppIntegrityService implements AppIntegrityService {
  @override
  Future<String?> requestAttestationToken() async => null;
}
