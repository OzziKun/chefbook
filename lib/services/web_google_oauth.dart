import 'web_google_oauth_stub.dart'
    if (dart.library.js_interop) 'web_google_oauth_web.dart';

/// Consumes `#access_token=...` returned from Google OAuth 2.0 redirect on Web/PWA
/// and cleans the URL fragment. Returns null on non-web or if absent.
String? consumeWebOAuthRedirectToken() => consumeWebOAuthRedirectTokenImpl();

/// Returns a non-expired cached access token from sessionStorage on Web/PWA.
String? getCachedWebOAuthToken() => getCachedWebOAuthTokenImpl();

/// Clears cached Web OAuth token from sessionStorage.
void clearCachedWebOAuthToken() => clearCachedWebOAuthTokenImpl();

/// Starts a full-page Google OAuth 2.0 redirect (works reliably in iOS Safari & PWA).
bool startWebOAuthRedirect({
  required String clientId,
  required String scope,
}) =>
    startWebOAuthRedirectImpl(clientId: clientId, scope: scope);
