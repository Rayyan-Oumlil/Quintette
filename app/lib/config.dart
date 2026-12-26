/// The trademark check is still to be done, so the name lives only here and in the native
/// project files (see docs/how-it-works.md).
const appName = 'Quintette';

/// Passed with --dart-define or --dart-define-from-file. Only the public key
/// belongs in the app. Without a URL, the app runs as a demo with invented people.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

/// Opens the phone app from the link in a sign-in email. The first part is also in
/// the native project files, and the whole of it in Supabase's redirect addresses.
const appLink = 'ca.campusmeetups://login';

/// Typed instead of a university address, it opens the demo in the phone app. The
/// stores' reviewers need a way in, and this one has only invented people: it never
/// reaches the server. No one can own an address that ends in .example.
const reviewEmail = 'review@quintette.example';

/// Where the privacy policy is published. `{lang}` becomes fr or en.
const privacyUrl = String.fromEnvironment('PRIVACY_URL');

/// Version of the consent texts the person agreed to.
const consentVersion = 'draft-2026-12';
