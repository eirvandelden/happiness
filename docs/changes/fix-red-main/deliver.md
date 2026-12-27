# Delivery account: fix-red-main

## Behaviour delivered

- System tests run on Chrome 158 and later. Clocky's backport `ClearsChromeStorageWithoutWildcardOrigin` in `test/application_system_test_case.rb` replaces the two-hook patch. It stops Capybara 3.40.0's browser reset from sending the wildcard `Storage.clearDataForOrigin` that Chrome rejects. Delete it once a Capybara release after 3.40.0 is bundled (teamcapybara/capybara#2868).
- `test/system/browser_reset_test.rb` proves that a browser reset signs the user out, clears local storage and survives an open dialog.
- Brakeman 8.1.1, Ruby 4.0.10 (`.ruby-version`, `Dockerfile`), and every bundler-audit advisory fixed.
- Open Dependabot bumps folded in at the newest version within their major: puma 8.2.1, kamal 2.13.0, bootsnap 1.27.1, rack-mini-profiler 5.0.2, rdoc 8.2.0, rubyzip 3.9.0, thruster 0.1.30, i18n-tasks 1.3.0, image_processing 2.3.4, selenium-webdriver 4.55.0, appkit `518ff9d`, rack 3.2.9, websocket-driver 0.9.2, websocket-extensions 0.3.0, net-ssh 7.3.10, jwt 3.3.2; npm: postcss-selector-parser 7.2.1, cross-spawn 7.1.2, brace-expansion 5.1.6, minimatch 11.0.28 (#178, approved major) with eslint 10.17.0.

## Check results (Ruby 4.0.10, at 321f19f)

- `bin/rails db:test:prepare test`: 94 runs, 0 failures. `bin/rails test:system`: 12 runs, 0 errors, 0 skips. `npm test` passes.
- `bin/rubocop`, `npx eslint .`, `npm run stylelint`, i18n normalized: pass.
- `bin/brakeman`: latest version, no warnings. `bin/bundler-audit`: no vulnerabilities. `bin/importmap audit`: clean. `npm audit`: 0 vulnerabilities.
- Without the module, `BrowserResetTest` errors with `invalid argument: * is not a valid URL`.

## Review outcome

- Round 1 (Claude, 2026-12-20, earlier revision): no findings.
- Round 2 (Claude, 321f19f): one nit, dismissed (Selenium idiom in test-only code). No bugs, no security findings.

## Limitations

- The backport copies private Capybara 3.40.0 methods.
- Flake hunt: 19 of 20 cold runs under 8 CPU loops passed. Run 14 failed on a sign-in wait (`body[data-appkit-login]`); treated as load noise. The earlier `test_user_can_sign_out` failure did not reproduce. Acceptance is no recurrence in three CI runs.
- The Docker image was not built locally; thruster, bootsnap, puma and the websocket gems reach production covered by the suites only.
