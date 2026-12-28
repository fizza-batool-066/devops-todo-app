const js = require('@eslint/js');
const globals = require('globals');

module.exports = [
  js.configs.recommended,
  { files: ['app.js'], languageOptions: { sourceType: 'script', globals: globals.browser } },
  { files: ['test/**', 'eslint.config.js'], languageOptions: { sourceType: 'commonjs', globals: globals.node } },
];
