// Lint for the browser app: TypeScript's recommended rules, React's hook rules, and two of its own: no
// HTML strings into the page, since TEI text and snippets reach the DOM as text nodes only; and no request
// made past api/base.ts, which says the space each is made in (PLAN's S39a).
import js from '@eslint/js';
import reactHooks from 'eslint-plugin-react-hooks';
import globals from 'globals';
import tseslint from 'typescript-eslint';

const noHTML = [
  {
    selector: "JSXAttribute[name.name='dangerouslySetInnerHTML']",
    message: 'The app puts text into the page, never HTML.',
  },
  {
    selector: "AssignmentExpression[left.property.name=/^(innerHTML|outerHTML)$/]",
    message: 'The app puts text into the page, never HTML.',
  },
];
const noBareFetch = {
  selector: "CallExpression:matches([callee.name='fetch'], [callee.property.name='fetch'][callee.object.name=/^(window|globalThis|self)$/])",
  message: 'Ask the server through request of api/base.ts, which says the space the page stands in.',
};

export default tseslint.config(
  { ignores: ['dist', 'playwright-report', 'test-results', 'node_modules'] },
  js.configs.recommended,
  ...tseslint.configs.recommended,
  {
    files: ['src/**/*.{ts,tsx}'],
    languageOptions: { globals: globals.browser },
    plugins: { 'react-hooks': reactHooks },
    rules: {
      ...reactHooks.configs.recommended.rules,
      'no-restricted-syntax': ['error', ...noHTML, noBareFetch],
    },
  },
  {
    files: ['src/api/base.ts'],
    rules: { 'no-restricted-syntax': ['error', ...noHTML] },
  },
  {
    files: ['e2e/**/*.ts', '*.config.{ts,js}'],
    languageOptions: { globals: globals.node },
  },
  {
    // The app's announcer says some of a page's own lines again (src/shell/announce.ts), so a spec looks for text with
    // fixtures.ts's `textIn`, which leaves it out. A frame has no announcer: its text is looked for by getByText, the frame
    // named as here.
    files: ['e2e/**/*.ts'],
    ignores: ['e2e/fixtures.ts'],
    rules: {
      'no-restricted-syntax': [
        'error',
        {
          selector:
            "CallExpression[callee.property.name='getByText']:not([callee.object.callee.property.name='frameLocator']):not([callee.object.name=/^(frame|preview|reader)$/])",
          message: 'Look for text with textIn(page, …) of fixtures.ts, which leaves out what the announcer says again.',
        },
      ],
    },
  },
);
