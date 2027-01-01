#!/usr/bin/env bash
# Vercel's build for both websites: the SITE variable of each project says which.
set -euo pipefail
: "${SITE:?set SITE to app or team in the Vercel project}"

git clone -q --depth 1 -b 3.50.4 https://github.com/flutter/flutter /tmp/flutter
export PATH=/tmp/flutter/bin:$PATH
flutter config --no-analytics >/dev/null
flutter pub get --enforce-lockfile
dart run tool/build_site.dart "$SITE" live

# Vercel's Build Output API, so the security headers come from build_site.dart.
mkdir -p .vercel/output
cp -r "build/site/$SITE" .vercel/output/static
rm .vercel/output/static/_headers .vercel/output/static/vercel.json
cat tool/vercel_analytics.js >> .vercel/output/static/loading.js
node -e '
const { headers } = JSON.parse(require("fs").readFileSync(process.argv[1]));
const routes = headers.map((rule) => ({
  src: rule.source,
  headers: Object.fromEntries(rule.headers.map((h) => [h.key, h.value])),
  continue: true,
}));
require("fs").writeFileSync(".vercel/output/config.json", JSON.stringify({ version: 3, routes }));
' "build/site/$SITE/vercel.json"
