# Delivery account: fix-red-main

## Behaviour delivered

- System tests run on Chrome 158 and later. A test-only patch in `test/application_system_test_case.rb` stops Capybara 3.40.0's browser reset from sending the wildcard `Storage.clearDataForOrigin` that Chrome rejects. It clears the open page's storage with JavaScript and falls back on `Network.clearBrowserCookies`. Delete it once a Capybara release after 3.40.0 ships (teamcapybara/capybara#2868).
- `test/system/browser_reset_test.rb` proves that a browser reset signs the user out and clears local storage.
- Brakeman 8.1.1, the latest release.
- Patched gems within their major: action_text-trix 2.1.21, addressable 2.10.0, crass 1.0.10, jwt 3.3.2, net-ssh 7.3.10, puma 8.0.5, rack 3.2.9, websocket-driver 0.9.2, websocket-extensions 0.3.0. Kamal stays 2.12.0.
- Ruby 4.0.10 in `.ruby-version` and the `Dockerfile`, in its own commit. Brakeman 8.1.1 flags CVE-2026-132825 in Ruby 4.0.9. Etienne approved the bump, including the `Dockerfile` change (rule 13), through the campaign coordinator on 2026-12-20.

## Evidence

- `lockfile-scope`: only the ten named gems move; Kamal stays 2.12.0; Bundler adds the platform `arm64-darwin-24` (the local Ruby 4.0.10 build) and the `bundler (4.0.24)` checksum line.
- `ruby-version`: Ruby 4.0.10 resolves from `.ruby-version`; the `Dockerfile` names 4.0.10; Brakeman reports no Ruby warning. The Docker image was not built locally.

## Check results (Ruby 4.0.10, at a19a2dd)

- `bin/rails test`: 94 runs, 353 assertions, 0 failures, 0 errors, 0 skips.
- `bin/rails test:system`: 11 runs, 29 assertions, 0 failures, 0 errors, 0 skips (6 teardown errors before).
- `bin/rubocop`: 97 files, no offenses.
- `bin/brakeman --no-pager`: latest version, 0 security warnings.
- `bin/bundler-audit`: No vulnerabilities found.
- `bin/importmap audit`: No vulnerable packages found.
- `bundle exec ruby ./bin/check_i18n_normalized`: locale files normalized.
- `npx eslint .` and `npm run stylelint`: pass (not recorded as evidence).
- `bundle exec herb lint`: 10 pre-existing offenses in 5 `.erb` files this change does not touch; herb is not in CI. Follow-up.

## Review outcome

- Round 1 (Claude, read-only CLI reviewer, Codex: no): no findings. Committed as `docs: review with no findings for fix-red-main`.

## Limitations

- The Capybara patch overrides two private Capybara methods.
- `bin/brakeman --ensure-latest` turns CI red on each new Brakeman release until the update lands.
- puma 8.0.5, websocket-driver 0.9.2 and websocket-extensions 0.3.0 reach production, covered by the unit and system suites only.
- GitHub reports 30 Dependabot alerts on `main`, mostly outside this change.
