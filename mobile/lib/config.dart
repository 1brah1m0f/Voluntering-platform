/// Settings given at build time with --dart-define-from-file. They have the same names as in the
/// site's .env, and the same public values: the key only allows what the database rules allow.
const supabaseUrl = String.fromEnvironment('VITE_SUPABASE_URL');
const supabaseKey = String.fromEnvironment('VITE_SUPABASE_ANON_KEY');

/// Needs [loginLink] in Supabase → Authentication → URL Configuration → Redirect URLs.
const googleSignIn = bool.fromEnvironment('GOOGLE_SIGN_IN');

/// Where the browser comes back to after signing in with Google (see AndroidManifest.xml).
const loginLink = 'com.openlyapply.app://login';

const siteUrl = 'https://www.openlyapply.com';
