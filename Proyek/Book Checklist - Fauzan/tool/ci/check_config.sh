#!/usr/bin/env bash
# Configuration and secret-hygiene checks for MyShelf.
#
# Run from the project folder (CI does the same):
#   bash tool/ci/check_config.sh
#
# Prints PASS/FAIL per check, never the content of any file it inspects,
# and exits non-zero when any check fails.
set -uo pipefail

failures=0
pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; failures=$((failures + 1)); }

# --- JSON files parse -------------------------------------------------------
for file in firebase.json firestore.indexes.json env.example.json \
  android/app/google-services.json firestore-tests/package.json; do
  if node -e "JSON.parse(require('fs').readFileSync(process.argv[1], 'utf8'))" \
    "$file" 2>/dev/null; then
    pass "$file is valid JSON"
  else
    fail "$file is missing or not valid JSON"
  fi
done

# --- firebase.json points at the rules files that exist ---------------------
for rules in firestore.rules storage.rules; do
  if [ -f "$rules" ] && grep -q "\"$rules\"" firebase.json; then
    pass "$rules exists and is referenced in firebase.json"
  else
    fail "$rules is missing or not referenced in firebase.json"
  fi
done

# --- Android identity matches the Firebase Android app ----------------------
app_id=$(sed -n 's/^[[:space:]]*applicationId = "\(.*\)"/\1/p' android/app/build.gradle.kts)
if [ -n "$app_id" ] && grep -q "\"package_name\": \"$app_id\"" android/app/google-services.json; then
  pass "applicationId ($app_id) matches google-services.json"
else
  fail "applicationId does not match package_name in google-services.json"
fi

# --- Release builds are never signed with the debug key ---------------------
if grep -q 'signingConfigs.getByName("debug")' android/app/build.gradle.kts; then
  fail "android/app/build.gradle.kts signs a build type with the debug key"
else
  pass "no build type is signed with the debug key"
fi

# --- Android release configuration -----------------------------------------
gradle=android/app/build.gradle.kts
if grep -q 'MYSHELF_UPLOAD_STORE_FILE' "$gradle" && grep -q 'releaseSigningProblem != null' "$gradle"; then
  pass "release signing reads key.properties or MYSHELF_UPLOAD_* and fails clearly when missing"
else
  fail "release signing guard or environment-variable support is missing"
fi
if grep -qE 'isMinifyEnabled[[:space:]]*=[[:space:]]*false|isShrinkResources[[:space:]]*=[[:space:]]*false' "$gradle"; then
  fail "R8 minification/resource shrinking is disabled for a build type"
else
  pass "R8 minification is left on for release (Flutter default)"
fi
if grep -rqs 'myshelf.allowUnsignedRelease' android/gradle.properties android/local.properties 2>/dev/null; then
  fail "myshelf.allowUnsignedRelease is set in a properties file (verification only)"
else
  pass "unsigned-release verification flag is not enabled permanently"
fi

# --- iOS configuration --------------------------------------------------------
plist=ios/Runner/Info.plist
if grep -q '<key>NSCameraUsageDescription</key>' "$plist"; then
  pass "Info.plist explains camera use (ISBN scanner)"
else
  fail "Info.plist lacks NSCameraUsageDescription (the scanner would crash on iOS)"
fi
modes=$(sed -n '/<key>UIBackgroundModes<\/key>/,/<\/array>/p' "$plist" | grep -o '<string>[^<]*</string>' | sed 's/<[^>]*>//g' | tr '\n' ' ')
if [ "$(echo "$modes" | xargs)" = "remote-notification" ]; then
  pass "only the remote-notification background mode is enabled"
else
  fail "unexpected UIBackgroundModes: '$modes' (expected only remote-notification)"
fi
if [ -f ios/Runner/Runner.entitlements ] &&
  grep -q '<key>aps-environment</key>' ios/Runner/Runner.entitlements &&
  [ "$(grep -c 'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;' ios/Runner.xcodeproj/project.pbxproj)" = 3 ]; then
  pass "push entitlement is set for Debug, Release and Profile"
else
  fail "Runner.entitlements (aps-environment) is missing or not used by all Runner configurations"
fi

# --- No secrets in git --------------------------------------------------------
tracked=$(git ls-files -- . 2>/dev/null)
if [ -z "$tracked" ]; then
  fail "git ls-files returned nothing (run inside the repository)"
fi

secret_files=$(printf '%s\n' "$tracked" | grep -E '(^|/)(key\.properties|env\.json)$|\.(jks|keystore|p12|pem)$' || true)
if [ -n "$secret_files" ]; then
  fail "secret files are tracked by git: $(printf '%s' "$secret_files" | tr '\n' ' ')"
else
  pass "no keystore, key.properties, env.json or key files are tracked"
fi

# Service-account keys and private keys must never be committed. Only file
# names are printed.
private_keys=$(printf '%s\n' "$tracked" | grep -vE '(^|/)tool/ci/check_config\.sh$' |
  while IFS= read -r file; do
    [ -f "$file" ] && grep -lE '"private_key"[[:space:]]*:|-----BEGIN ([A-Z]+ )?PRIVATE KEY-----' "$file" 2>/dev/null
  done || true)
if [ -n "$private_keys" ]; then
  fail "files containing private keys are tracked: $(printf '%s' "$private_keys" | tr '\n' ' ')"
else
  pass "no tracked file contains a private key"
fi

# Signing passwords must never be written into tracked files: a literal
# value (key.properties style, or a quoted string in a build script).
signing_values=$(printf '%s\n' "$tracked" | grep -vE '(^|/)tool/ci/' |
  while IFS= read -r file; do
    [ -f "$file" ] && grep -lE '(storePassword|keyPassword)[[:space:]]*=[[:space:]]*("[^"]+"|[^"<[:space:]]+[[:space:]]*$)' "$file" 2>/dev/null
  done || true)
if [ -n "$signing_values" ]; then
  fail "tracked files contain signing passwords: $(printf '%s' "$signing_values" | tr '\n' ' ')"
else
  pass "no signing password in tracked files"
fi

# env.example.json must stay a template without a real value.
if node -e "const e=JSON.parse(require('fs').readFileSync('env.example.json','utf8'));process.exit(Object.values(e).every(v=>v==='')?0:1)" 2>/dev/null; then
  pass "env.example.json contains no values"
else
  fail "env.example.json contains a value; keep real keys in env.json"
fi

# App Check debug tokens belong in the Firebase Console, not in the code.
if grep -rnE 'debugToken[[:space:]]*:' lib >/dev/null 2>&1; then
  fail "lib/ sets an App Check debug token in code"
else
  pass "no App Check debug token in lib/"
fi

# --- Limits that must agree between the app and storage.rules ---------------
if grep -q 'maxBytes = 2 \* 1024 \* 1024' lib/data/cover_storage.dart &&
  grep -q 'request.resource.size <= 2 \* 1024 \* 1024' storage.rules; then
  pass "cover size limit matches between cover_storage.dart and storage.rules"
else
  fail "cover size limit differs between cover_storage.dart and storage.rules"
fi

echo
if [ "$failures" -gt 0 ]; then
  echo "Configuration checks: FAIL ($failures)"
  exit 1
fi
echo "Configuration checks: PASS"
