// SPDX-License-Identifier: AGPL-3.0

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('platform builds only run for releases', () {
    final workflow = File('.github/workflows/build.yml').readAsStringSync();

    expect(workflow, contains('        default: false\n      create_release:'));
    expect(
      workflow,
      contains(
        r'elif [[ "${{ github.ref }}" =~ ^refs/tags/v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then',
      ),
    );
    expect(
      workflow,
      contains(
        "if: (github.event_name == 'workflow_dispatch' && (inputs.build_all == true || inputs.build_all == 'true' || inputs.create_release == true || inputs.create_release == 'true')) || (github.event_name == 'push' && startsWith(github.ref, 'refs/tags/v'))",
      ),
    );
    expect(workflow, contains("if: needs.setup.outputs.build_all == 'true'"));
    expect(workflow, isNot(contains('schedule:')));
    expect(workflow, isNot(contains('cron:')));
    expect(workflow, isNot(contains('nightly')));
    expect(workflow, contains('FLUTTER_VERSION: "3.47.7"'));
  });

  test('merge requests only trigger verification', () {
    final gitlab = File('.gitlab-ci.yml').readAsStringSync();
    final trigger = File('scripts/trigger-github-build.sh').readAsStringSync();

    expect(gitlab, contains('github-mr-verify:'));
    expect(
      gitlab,
      contains(
        r'bash scripts/trigger-github-build.sh "$CI_MERGE_REQUEST_SOURCE_BRANCH_NAME" false false "$CI_COMMIT_SHA"',
      ),
    );
    expect(trigger, contains(r'BUILD_ALL="${2:-false}"'));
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
