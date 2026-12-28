export default {
  extends: ['@commitlint/config-conventional'],
  rules: {
    'type-enum': [2, 'always', ['feat', 'fix', 'perf', 'refactor', 'docs', 'test', 'ci', 'chore']],
    'scope-enum': [
      2,
      'always',
      ['cli', 'upgrade', 'repair', 'compare', 'install', 'release', 'site', 'docs', 'deps', 'ci'],
    ],
    'scope-empty': [2, 'never'],
    // Subjects are sentence case: `feat(repair): Add missing match arms`.
    'subject-case': [2, 'always', 'sentence-case'],
  },
};
