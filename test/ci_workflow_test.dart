// SPDX-License-Identifier: AGPL-3.0

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('platform builds only run for version tag releases', () {
    final workflow = File('.github/workflows/build.yml').readAsStringSync();

    expect(workflow, contains('  workflow_dispatch:\n\npermissions:'));
    expect(
      workflow,
      contains(
        "if: github.event_name == 'push' && startsWith(github.ref, 'refs/tags/v')",
      ),
    );
    expect(workflow, contains("if: needs.setup.result == 'success'"));
    expect(workflow, isNot(contains('build_all')));
    expect(workflow, isNot(contains('inputs.build_all')));
    expect(workflow, isNot(contains('inputs.create_release')));
    expect(workflow, isNot(contains('Create version tag')));
    expect(workflow, isNot(contains('schedule:')));
    expect(workflow, isNot(contains('cron:')));
    expect(workflow, isNot(contains('nightly')));
    expect(workflow, contains('FLUTTER_VERSION: "3.47.7"'));
    expect(workflow, contains('RANGE="origin/main..HEAD"'));
    expect(workflow, contains('Run landing page tests'));
    expect(workflow, contains('working-directory: website'));
    expect(
      workflow.indexOf('Run landing page tests'),
      greaterThan(workflow.indexOf('Run tests with coverage')),
    );
    expect(
      workflow.indexOf('Build web'),
      greaterThan(workflow.indexOf('Run landing page tests')),
    );
    expect(workflow, contains('bash scripts/build-web.sh /klit/app/'));
    expect(workflow, isNot(contains('origin/main...HEAD')));
  });

  test('ios releases avoid the constrained macOS arm64 runner pool', () {
    final workflow = File('.github/workflows/build.yml').readAsStringSync();

    expect(
      workflow,
      contains(
        '{"target":"macos","os":"macos-latest","artifact":"kilt-macos"}',
      ),
    );
    expect(
      workflow,
      contains(
        '{"target":"ios","os":"macos-26-intel","artifact":"kilt-ios"}',
      ),
    );
  });

  test('release tags must match the pubspec version', () {
    final workflow = File('.github/workflows/build.yml').readAsStringSync();

    expect(workflow, contains('does not match pubspec version'));
    expect(
      workflow,
      contains(
        r'echo "release_tag=${{ github.ref_name }}" >> "$GITHUB_OUTPUT"',
      ),
    );
  });

  test('altstore source generation is part of release assets', () {
    final workflow = File('.github/workflows/build.yml').readAsStringSync();
    final altstore = workflow.indexOf('Build AltStore source');
    final checksums = workflow.indexOf('Generate SHA256 checksums');

    expect(altstore, greaterThan(0));
    expect(checksums, greaterThan(altstore));
    expect(workflow, contains('scripts/build-altstore-source.py'));
    expect(workflow, contains('release-assets/altstore.json'));
  });

  test('merge requests and main only trigger verification', () {
    final gitlab = File('.gitlab-ci.yml').readAsStringSync();
    final trigger = File('scripts/trigger-github-build.sh').readAsStringSync();

    expect(gitlab, contains('  - verify\n'));
    expect(gitlab, contains('github-main-verify:'));
    expect(gitlab, contains('github-tag-verify:'));
    expect(gitlab, contains('github-mr-verify:'));
    expect(gitlab, contains('stage: verify'));
    expect(
      gitlab,
      contains('sh scripts/setup-ssh-key.sh GITHUB_SSH_PRIVATE_KEY github.com'),
    );
    expect(gitlab, contains('needs: [github-main-verify]'));
    expect(gitlab, isNot(contains('github-dispatch:')));
    expect(gitlab, isNot(contains('build_all')));
    expect(gitlab, isNot(contains('create_release')));
    expect(
      gitlab,
      contains(
        r'bash scripts/trigger-github-build.sh "$CI_MERGE_REQUEST_SOURCE_BRANCH_NAME" "$CI_COMMIT_SHA"',
      ),
    );
    expect(trigger, isNot(contains('BUILD_ALL')));
    expect(trigger, isNot(contains('CREATE_RELEASE')));
    expect(trigger, isNot(contains('-F build_all')));
    expect(trigger, isNot(contains('-F create_release')));
  });

  test(
    'gitlab pages deploys the landing site and web app after main verification',
    () {
      final gitlab = File('.gitlab-ci.yml').readAsStringSync();

      expect(gitlab, contains('  - deploy\n'));
      expect(gitlab, contains('\npages:\n'));
      expect(gitlab, contains('  stage: deploy'));
      expect(gitlab, contains('  needs: [github-main-verify]'));
      expect(
        gitlab,
        contains(
          r'    - if: $CI_PIPELINE_SOURCE == "push" && '
          r'$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH',
        ),
      );
      expect(gitlab, contains('    - cp -r website/. public/'));
      expect(gitlab, contains('  artifacts:\n    paths:\n      - public'));
      expect(gitlab, contains('image: gmeligio/flutter-web:3.47.7'));
      expect(gitlab, contains('bash scripts/build-web.sh /klit/app/'));
      expect(gitlab, contains('cp -r build/web/. public/app/'));
    },
  );

  test('web build script uses wasm and supports deployment configuration', () {
    final script = File('scripts/build-web.sh').readAsStringSync();

    expect(script, contains('flutter build'));
    expect(script, contains('--wasm'));
    expect(script, contains('--base-href'));
    expect(script, contains('KILT_WEB_PROXY'));
  });

  test('drift web assets match the locked drift version', () {
    const assetDriftVersion = '2.34.3';
    final lines = File('pubspec.lock').readAsLinesSync();
    final driftIndex = lines.indexOf('  drift:');
    final versionIndex = lines.indexWhere(
      (line) => line.startsWith('    version: '),
      driftIndex,
    );

    expect(driftIndex, greaterThan(0));
    expect(lines[versionIndex], '    version: "$assetDriftVersion"');
    expect(File('web/sqlite3.wasm').lengthSync(), greaterThan(100000));
    expect(File('web/drift_worker.js').lengthSync(), greaterThan(100000));
  });

  test('android uses the Flutter template toolchain versions', () {
    final wrapper = File(
      'android/gradle/wrapper/gradle-wrapper.properties',
    ).readAsStringSync();
    final settings = File('android/settings.gradle.kts').readAsStringSync();
    final root = File('android/build.gradle.kts').readAsStringSync();

    expect(wrapper, contains('gradle-9.3.1-all.zip'));
    expect(settings, contains('com.android.application'));
    expect(settings, contains('version "9.1.0"'));
    expect(settings, contains('org.jetbrains.kotlin.android'));
    expect(settings, contains('version "2.4.0"'));
    expect(root, contains('camera_android_camerax'));
    expect(root, contains('androidx.concurrent:concurrent-futures'));
    expect(root, contains('file_picker'));
    expect(root, contains('KotlinAndroidProjectExtension'));
  });

  test('cocogitto owns version bumps and changelogs', () {
    final cog = File('cog.toml').readAsStringSync();
    final autoRelease = File('scripts/auto-release.sh').readAsStringSync();
    final changelog = File('CHANGELOG.md').readAsStringSync();

    expect(cog, contains('tag_prefix = "v"'));
    expect(cog, contains('branch_whitelist = ["main"]'));
    expect(cog, contains('./scripts/bump-version.sh {{version}}'));
    expect(
      cog,
      contains('feat = { changelog_title = "Features", bump_minor = true }'),
    );
    expect(
      cog,
      contains('fix = { changelog_title = "Bug Fixes", bump_patch = true }'),
    );
    expect(autoRelease, contains('cog bump --auto --hook-profile ci'));
    expect(autoRelease, contains('git push -o ci.skip origin HEAD:main'));
    expect(changelog, contains('\n- - -\n'));
  });

  test('gitlab releases keep the github release notes', () {
    final sync = File('scripts/sync-from-github.sh').readAsStringSync();

    expect(sync, contains('--json body -q .body'));
    expect(sync, contains(r'--notes "$RELEASE_BODY"'));
    expect(sync, contains(r'if [ "$file" = "SHA256SUMS.txt" ]; then'));
  });

  test('retired services and nightly automation are absent', () {
    final files = [
      '.github/workflows/build.yml',
      '.gitlab-ci.yml',
      'README.md',
      'lib/app/data/initialize.dart',
      'lib/settings/data/client.dart',
    ];

    for (final file in files) {
      final contents = File(file).readAsStringSync();
      expect(contents, isNot(contains('openlyst.ink')), reason: file);
      expect(contents, isNot(contains('Self21')), reason: file);
      expect(contents, isNot(contains('self21')), reason: file);
    }
  });

  test(
    'bump script writes the release version and increments the build number',
    () async {
      if (Platform.isWindows) {
        return;
      }

      final temp = Directory.systemTemp.createTempSync('kilt-bump-test-');
      try {
        File(
          '${temp.path}/pubspec.yaml',
        ).writeAsStringSync('name: kilt\nversion: 13.0.0\n');
        final script = File('scripts/bump-version.sh').absolute.path;

        var result = await Process.run('bash', [
          script,
          '13.1.0',
        ], workingDirectory: temp.path);
        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        expect(
          File('${temp.path}/pubspec.yaml').readAsStringSync(),
          contains('version: 13.1.0+1'),
        );

        result = await Process.run('bash', [
          script,
          '13.1.1',
        ], workingDirectory: temp.path);
        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        expect(
          File('${temp.path}/pubspec.yaml').readAsStringSync(),
          contains('version: 13.1.1+2'),
        );
      } finally {
        temp.deleteSync(recursive: true);
      }
    },
  );
}
