# Review: fix-red-main

## Round 1 — 2026-12-20T10:07:26Z — a19a2dd (claude)

No findings.

Checks run by the reviewer (all green): `bin/rails test:system` 11 runs, 0 failures, 0 errors, 0 skips; `bin/rails db:test:prepare test` 94 runs, 0 failures; `bin/rubocop` no offenses in 97 files; `bin/brakeman` no warnings; `bin/bundler-audit` no vulnerabilities.

Compliance: "reset signs the user out" and "reset clears local storage" cover the two browser-reset criteria; the six teardown errors are gone; the CI-on-PR criterion waits for the PR. Design: the patch matches `### Signatures`, both hooks stay private with inline RBS. Lockfile: only the ten planned gems move; Kamal stays 2.12.0.

## Round 2 — 2026-12-27T09:06:33Z — 321f19f (claude)

- [ ] Nit: Law of Demeter chain in the new dialog test: `wait_for_dialog` reaches through the session into the driver, the Selenium browser and its target locator (`page.driver.browser.switch_to.alert`). It is the usual Selenium idiom and test-only, so a dismissal with that reason is valid; the backport's own chains (`@browser.navigate.to`) are upstream's text, copied as the plan requires, and are not reported — `test/system/browser_reset_test.rb:39` → dismissed: usual Selenium idiom to answer a dialog, test-only, no wrapper earns its place

Checks run by the reviewer at 321f19f, Ruby 4.0.10, Chrome 159 (all green): `bin/rails db:test:prepare test` 94 runs, 0 failures; `bin/rails test:system` 12 runs, 0 failures, 0 errors, 0 skips; `bin/rubocop` no offenses in 97 files; `bin/brakeman --no-pager` no warnings; `bin/bundler-audit` no vulnerabilities; `bin/importmap audit` clean; `npx eslint .` and `npm run stylelint` pass; `npm test` passes; `npm audit` 0 vulnerabilities; `bin/check_i18n_normalized` normalized. CI run 52084566230 at 321f19f: every job passes.

Bugs: none found. The backport matches clocky's module line for line (one extra blank line). The origin is read inside the alert retry; `about:` and `data:` URLs give no origin; the fallback rescues only `InvalidArgumentError` on the wildcard call.

Security: none found. Test-only code plus dependency bumps; both audits are clean. appkit (auth) moves to `518ff9d`; the unit and system suites pass on it.

Compliance:

- Every CI job passes on the PR → CI run 52084566230 (one run at 321f19f).
- Security scan passes → `bin/brakeman`, `bin/bundler-audit` above.
- Reset signs the user out → `BrowserResetTest` "reset signs the user out".
- Reset clears local storage → `BrowserResetTest` "reset clears local storage".
- The six teardown errors are gone, no skip → `bin/rails test:system` 12 runs, 0 errors, 0 skips.
- Reset with a dialog open signs the user out → `BrowserResetTest` "reset with a dialog open still signs the user out".
- `BrowserResetTest` fails without the patch → verified with a scratch preload that suppresses the prepend, no repository file changed: 3 errors, all `invalid argument: * is not a valid URL`.
- `test_user_can_sign_out`, no recurrence in three CI runs → pending: one green `ci / system-test` run at 321f19f so far. The review commit moves the head, so the count runs at the final head (plan step 11).
- Dependabot bumps at the named version or newer → lockfiles: puma 8.2.1, thruster 0.1.30, i18n-tasks 1.3.0, image_processing 2.3.4, appkit `518ff9d`, selenium-webdriver 4.55.0, bootsnap 1.27.1, postcss-selector-parser 7.2.1, cross-spawn 7.1.2, brace-expansion 5.1.6, minimatch 11.0.28 (one copy), eslint 10.17.0. The PR body still describes revision 1; `deliver` rewrites it.
- `npx eslint .` passes after #178 → above.
- Five new advisories fixed, importmap audit passes → above.
- No existing test is weakened, skipped or deleted.

Design: `reset!` is the only public method added and has its inline RBS signature; the helpers are private. No queries. No glossary. The plan's `### Signatures` comment lists the window close before the `chromedriver_version < 73` guard; clocky's copy checks the version first. Behaviour is the same on every supported chromedriver, because `super` closes the windows itself; noted here, not a finding.

Orthogonal, not a finding: `test/helpers/charts_helper_test.rb` runs with every `bin/rails test <file>` call, because `test_helper.rb` loads `test/helpers/*.rb`.
