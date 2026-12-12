import 'package:web/web.dart' as web;

const String _kTokenKey = 'chefbook_gdrive_access_token';
const String _kTokenExpKey = 'chefbook_gdrive_access_token_exp';

String? consumeWebOAuthRedirectTokenImpl() {
  try {
    final hash = web.window.location.hash;
    if (hash.isEmpty || !hash.contains('access_token=')) {
      return null;
    }
    final query = hash.startsWith('#') ? hash.substring(1) : hash;
    final params = Uri.splitQueryString(query);
    final token = params['access_token']?.trim();
    if (token == null || token.isEmpty) return null;

    final expiresInSec = int.tryParse(params['expires_in'] ?? '') ?? 3500;
    final expiresAtMs =
        DateTime.now().millisecondsSinceEpoch + (expiresInSec * 1000);

    try {
      web.window.sessionStorage.setItem(_kTokenKey, token);
      web.window.sessionStorage.setItem(_kTokenExpKey, expiresAtMs.toString());
    } catch (_) {}

    // Remove token fragment from address bar cleanly
    try {
      final cleanUrl =
          '${web.window.location.origin}${web.window.location.pathname}${web.window.location.search}';
      web.window.history.replaceState(null, '', cleanUrl);
    } catch (_) {}

    return token;
  } catch (_) {
    return null;
  }
}

String? getCachedWebOAuthTokenImpl() {
  try {
    final token = web.window.sessionStorage.getItem(_kTokenKey);
    final expStr = web.window.sessionStorage.getItem(_kTokenExpKey);
    if (token == null || token.isEmpty) return null;
    final expMs = int.tryParse(expStr ?? '') ?? 0;
    // Require at least 60s remaining validity
    if (expMs > DateTime.now().millisecondsSinceEpoch + 60000) {
      return token;
    }
    clearCachedWebOAuthTokenImpl();
    return null;
  } catch (_) {
    return null;
  }
}

void clearCachedWebOAuthTokenImpl() {
  try {
    web.window.sessionStorage.removeItem(_kTokenKey);
    web.window.sessionStorage.removeItem(_kTokenExpKey);
  } catch (_) {}
}

bool startWebOAuthRedirectImpl({
  required String clientId,
  required String scope,
}) {
  try {
    final origin = web.window.location.origin;
    var pathname = web.window.location.pathname;
    if (pathname.isEmpty) pathname = '/';
    final redirectUri = '$origin$pathname';

    final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'response_type': 'token',
      'scope': '$scope email',
      'include_granted_scopes': 'true',
      'prompt': 'select_account',
    });

    web.window.location.assign(authUri.toString());
    return true;
  } catch (_) {
    return false;
  }
}
