/// Settings given at build time with --dart-define-from-file. They have the same names as in the
/// site's .env, and the same public values: the key only allows what the database rules allow.
const supabaseUrl = String.fromEnvironment('VITE_SUPABASE_URL');
const supabaseKey = String.fromEnvironment('VITE_SUPABASE_ANON_KEY');

const siteUrl = 'https://www.openlyapply.com';

/// Where the browser comes back to after signing in with Google. Supabase returns only to the site's
/// own addresses, so this page (public/app-login.html) opens com.openlyapply.app://login, which
/// AndroidManifest.xml gives to the app.
const loginPage = '$siteUrl/app-login';

const contactEmail = 'info@openlyapply.com';
