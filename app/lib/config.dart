/// The trademark check is still to be done, so the name lives only here and in the native
/// project files (see README).
const appName = 'Quintette';

/// Passed with --dart-define or --dart-define-from-file. Only the public key
/// belongs in the app. Without a URL, the app runs as a demo with invented people.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

/// Where the privacy policy is published. `{lang}` becomes fr or en.
const privacyUrl = String.fromEnvironment('PRIVACY_URL');

/// Version of the consent texts the person agreed to.
const consentVersion = 'draft-2026-12';
