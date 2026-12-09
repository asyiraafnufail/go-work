String friendlyErrorMessage(Object error) {
  final raw = error.toString().replaceFirst('Exception: ', '');
  final lower = raw.toLowerCase();
  if (lower.contains('socketexception') ||
      lower.contains('clientexception') ||
      lower.contains('failed host lookup') ||
      lower.contains('network is unreachable') ||
      lower.contains('connection refused')) {
    return 'No internet connection. Please reconnect or contact HR for a manual correction.';
  }
  return raw;
}
