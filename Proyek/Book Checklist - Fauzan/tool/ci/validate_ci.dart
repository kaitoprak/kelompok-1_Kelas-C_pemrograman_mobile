// Validates .github/workflows/myshelf-ci.yml without network access.
//
// Run from the project folder (CI does the same):
//   dart run tool/ci/validate_ci.dart
//
// Checks that the file is valid YAML and that the pipeline keeps its safety
// guarantees: read-only permissions, no secrets, no deployment, emulators on
// a demo- project only, and every required check present. Prints PASS/FAIL
// per check and exits non-zero on any failure.
import 'dart:io';

import 'package:yaml/yaml.dart';

const workflowPath = '../../.github/workflows/myshelf-ci.yml';

var _failures = 0;

void _check(bool ok, String description) {
  stdout.writeln('${ok ? 'PASS' : 'FAIL'}  $description');
  if (!ok) _failures++;
}

/// All `run:` commands of [job], joined.
String _runs(YamlMap job) => [
  for (final step in (job['steps'] as YamlList? ?? YamlList()))
    if (step is YamlMap && step['run'] is String) step['run'] as String,
].join('\n');

void main() {
  final file = File(workflowPath);
  if (!file.existsSync()) {
    stdout.writeln('FAIL  $workflowPath not found');
    exit(1);
  }
  final text = file.readAsStringSync();

  final Object? document;
  try {
    document = loadYaml(text);
  } on YamlException catch (error) {
    stdout.writeln('FAIL  workflow is not valid YAML: ${error.message}');
    exit(1);
  }
  _check(document is YamlMap, 'workflow is valid YAML');
  if (document is! YamlMap) exit(1);

  final triggers = document['on'];
  _check(
    triggers is YamlMap &&
        triggers.containsKey('push') &&
        triggers.containsKey('pull_request'),
    'runs on push and pull_request',
  );

  final permissions = document['permissions'];
  _check(
    permissions is YamlMap &&
        permissions.length == 1 &&
        permissions['contents'] == 'read',
    'token permissions are read-only (contents: read)',
  );

  _check(!text.contains('secrets.'), 'uses no repository secrets');
  _check(
    !RegExp(r'firebase(-tools[@\d.]*)?\s+deploy|firebase\s+deploy')
        .hasMatch(text),
    'never runs firebase deploy',
  );
  _check(
    !RegExp(r'key\.properties|\.jks|MYSHELF_UPLOAD_').hasMatch(text),
    'needs no signing keystore',
  );

  final workingDirectory =
      ((document['defaults'] as YamlMap?)?['run']
              as YamlMap?)?['working-directory']
          as String?;
  _check(
    workingDirectory != null &&
        Directory('../../$workingDirectory').existsSync() &&
        File('../../$workingDirectory/pubspec.yaml').existsSync(),
    'working-directory points at this project',
  );

  final jobs = document['jobs'];
  if (jobs is! YamlMap) {
    _check(false, 'jobs are defined');
    exit(1);
  }

  final flutter = jobs['flutter'];
  final flutterRuns = flutter is YamlMap ? _runs(flutter) : '';
  for (final (command, description) in [
    ('tool/ci/check_config.sh', 'configuration and secret checks'),
    ('tool/ci/validate_ci.dart', 'CI configuration validation'),
    ('flutter pub get --enforce-lockfile', 'dependencies match pubspec.lock'),
    ('dart format --output=none --set-exit-if-changed', 'formatting check'),
    ('flutter analyze', 'static analysis'),
    ('flutter test', 'unit and widget tests'),
  ]) {
    _check(flutterRuns.contains(command), 'flutter job: $description');
  }

  final rules = jobs['rules'];
  final rulesRuns = rules is YamlMap ? _runs(rules) : '';
  _check(rulesRuns.contains('npm ci'), 'rules job: installs locked deps');
  final emulator = RegExp(
    r'emulators:exec\s+--project\s+(\S+)\s+--only\s+(\S+)',
  ).firstMatch(rulesRuns);
  _check(emulator != null, 'rules job: runs tests on the emulators');
  _check(
    emulator?.group(1)?.startsWith('demo-') ?? false,
    'rules job: emulator project is a demo- project (never production)',
  );
  final services = (emulator?.group(2) ?? '').split(',');
  _check(
    services.contains('firestore') && services.contains('storage'),
    'rules job: Firestore and Storage rules are both tested',
  );
  _check(
    rulesRuns.contains('npm test --prefix firestore-tests'),
    'rules job: runs every rules test file',
  );

  stdout.writeln();
  if (_failures > 0) {
    stdout.writeln('CI configuration: FAIL ($_failures)');
    exit(1);
  }
  stdout.writeln('CI configuration: PASS');
}
