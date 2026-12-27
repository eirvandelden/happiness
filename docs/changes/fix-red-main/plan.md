# Plan: Make CI on main green again

Author: Claude, for Etienne van Delden de la Haije. Status: accepted (2026-12-27). Type: chore. Delivery: autonomous. Codex: no.

Revision 3 (2026-12-24) of the plan accepted on 2026-12-20 for PR #179. It keeps the earlier decisions and the closed critique rounds as history. Revision 2 added the Dependabot bumps and two new CI findings. Revision 3 records Etienne's four answers of 2026-12-24: it adds #178, accepts the sign-out flake as intermittent, and replaces the two-hook Capybara patch with clocky's backport.

## Problem

The CI workflow on `main` is red. Its newest run, 48045231911 on commit 53291ea (2026-12-08), fails in two jobs of the reusable workflow `eirvandelden/appkit/.github/workflows/rails-ci.yml@main`:

- `ci / scan_ruby`: `bin/brakeman --no-pager` exits 5 with "Brakeman 8.1.0 is not the latest version 8.1.1". `bin/brakeman` passes `--ensure-latest`, so an outdated Brakeman fails the job. Brakeman finds no warnings. The job stops there, so `bin/bundler-audit` never runs in CI. Run locally, `bin/bundler-audit` fails too: eight locked gems have known vulnerabilities (action_text-trix 2.1.19, addressable 2.9.2, crass 1.0.8, net-ssh 7.3.9, puma 8.0.2, rack 3.2.8, websocket-driver 0.8.2, websocket-extensions 0.1.5).
- `ci / system-test`: 6 of 9 system tests error in teardown with `Selenium::WebDriver::Error::InvalidArgumentError: invalid argument: * is not a valid URL`. Capybara 3.40.0 ends `Capybara::Selenium::Driver::ChromeDriver#reset!` with `Storage.clearDataForOrigin` and `origin: '*'`. Chrome 158 and later reject that origin. CI runs Chrome 158; the same errors reproduce locally on Chrome 159 (`bin/rails test test/system/authentication_test.rb`: 3 errors). Capybara 3.40.0 is the newest release. Upstream fixed it on master in PR teamcapybara/capybara#2868 (merge commit 2171fc39b8, 2026-12-02; issue #2865) but has not released the fix.

The jobs `lint`, `test`, `scan_js` and `i18n normalized` pass in CI and locally (`bin/rubocop`, `bin/rails db:test:prepare test` with 94 runs and 0 failures, `bin/importmap audit`, `npm test`).

Revision 2 findings, checked on 2026-12-24:

- Run 50611465035 (2026-12-20, same code as now): `ci / system-test` failed once, `AuthenticationTest#test_user_can_sign_out` (`test/system/authentication_test.rb:23`): expected "/" to equal "/session/new". It was the first test of the process (seed 46735); the other ten tests passed. Locally the test passes 3 of 3 alone, 6 of 6 in its file, 6 of 6 under 8 busy CPU loops, and the whole system suite passes with `--seed 46735`. The newest run, 51565056394 on the same code, passes `ci / system-test`. The cause is not found: the page stayed on "/" for the 5-second wait, so either the sign-out request never ran or its redirect chain did not finish on a cold first test. It is not the Capybara patch: the failure is an assertion, not a teardown error, and the patch does not touch navigation.
- Run 51565056394 (2026-12-24): `ci / scan_ruby` fails again, in `bin/bundler-audit`. New advisories: bootsnap 1.26.1 (fixed in >= 1.27.1), kamal 2.12.0 (>= 2.13.0), rack-mini-profiler 5.0.0 (>= 5.0.2), rdoc 8.1.0 (>= 8.2.0), rubyzip 3.7.0 (>= 3.9.0). `bin/rubocop`, `ci / test`, `ci / scan_js` and `i18n normalized` pass.
- `npm audit` reports 5 vulnerabilities in `package-lock.json` (cross-spawn, minimatch, postcss-selector-parser). CI does not run `npm audit`.
- 19 Dependabot PRs are open (list under In scope). Etienne decided on 2026-12-23 to fold them into this branch so one PR and one CI run replace them. On 2026-12-24 he added #178, the one major bump.

While CI on `main` is red, no change can show that it keeps the app working, and Dependabot's auto-merge cannot merge anything.

## Proposed outcome

Every job of the CI workflow passes on the pull request of this change, and on `main` after the merge. The system tests run on current Chrome and still start each test with no cookies and no local storage left by an earlier test.

## Affected users and systems

- Etienne and every agent that relies on a green CI to merge.
- Dependabot auto-merge (PR #176), which needs green checks.
- The test suite only. App users see no change in behaviour. Production gets patched versions of puma, rack, websocket-driver, websocket-extensions, addressable, crass, action_text-trix; Kamal's deploy tooling gets net-ssh 7.3.10.

## Constraints

- Scope is the CI workflow (`.github/workflows/ci.yml` and the reusable workflow it calls), widened on 2026-12-23 to every open Dependabot bump of this repository. Dependabot Updates, Ruby EOL Check and other non-CI workflows stay out of scope, even when red.
- Fix the cause in the code or the dependencies. Never skip a test, disable a linter cop, edit a linter config or weaken the workflow.
- Adding, removing or major-upgrading a dependency needs Etienne's approval. This plan adds and removes none. Every gem and npm update keeps its major version, except minimatch 10 to 11 (#178), which Etienne approved on 2026-12-24 (Decisions). It is a transitive dev dependency of eslint.
- Permissions approved for autonomous delivery: none needed. No dependency is added to or removed from the `Gemfile` or `package.json` (the one-line `eslint` floor change of #178 is a range edit, not an addition), no migration, no deploy file and no system tool changes. Updating locked versions within their major uses `bundle lock --update <gem> --conservative` and `npm update <package>`, never `bundle update` for all gems and never `bundle install` (`bi` installs).
- Kamal 2.13.0 (advisory fix, the same major 2) and i18n-tasks 1.3.0 (which drops terminal-table) change the lockfile's transitive gems. Both are lockfile effects of required updates, not `Gemfile` changes. net-scp and net-sftp are already locked through sshkit.
- Personal repository: gem source is `gem.coop`; Minitest with fixtures.

## In scope

1. Update Brakeman from 8.1.0 to 8.1.1, the latest release, so `bin/brakeman --no-pager` exits 0.
2. Update the eight vulnerable gems, and `jwt` (advisory GHSA-gp6v-qjfx-hrxc, published after this plan: 3.3.0 to 3.3.2, needs `>= 3.3.1`), to their first safe versions within their current major, so `bin/bundler-audit` reports no vulnerabilities.
3. Make Capybara's browser reset work on Chrome 158 and later with clocky's backport of upstream's fix, the module `ClearsChromeStorageWithoutWildcardOrigin`, in `test/application_system_test_case.rb`, until Capybara releases its fix. It replaces the delivered two-hook patch (`uniform_storage_clear?`, `execute_cdp`) in its own commit. Source: `git -C /Users/etienne.vandelden/Developer/clocky show origin/main:test/application_system_test_case.rb`, lines 16-76: comment, module and prepend (merged on clocky's main).
4. System tests that prove the reset still clears cookies and local storage, and survives an open dialog. `BrowserResetTest` stays green, and must still fail without the patch. A dialog-open case is added, because happiness has none.
5. Update Ruby from 4.0.9 to 4.0.10 in `.ruby-version` and `ARG RUBY_VERSION` in the `Dockerfile`, in its own commit. Brakeman 8.1.1 warns that Ruby 4.0.9 has a critical remote code execution vulnerability (CVE-2026-132825), found during implementation.
6. Fold every open Dependabot bump into the branch (Etienne, 2026-12-23). Apply each with `bundle lock --update <gem> --conservative`, which resolves to the newest version within the major; the PR's named version is a floor. Small commits. Re-read the list with `gh pr list -R eirvandelden/happiness --author app/dependabot` before the work. Open on 2026-12-24 (named version in brackets; the lockfile may already hold it):
   - Done by the earlier commits or already in `Gemfile.lock`: #172 addressable 2.10.0, #174 rack 3.2.9, #175 websocket-driver 0.9.2, #171 websocket-extensions (0.3.0 held, PR names 0.2.0), #133 sqlite3 (2.10.2 held, PR names 2.10.0, conflicting), #166 mvpa-css `5be8a4d`, #167 exception_notification-campfire-once `4ed1b58`, #170 rubocop-eirvandelden (`66bb976` held, PR names `363df06`).
   - To apply, Ruby: #160 puma (8.1.2 or newer within 8; the earlier commits hold 8.0.5), #161 thruster (0.1.28; 0.1.30 resolves), #162 i18n-tasks (1.2.1; 1.3.0 resolves), #164 image_processing (2.2.2; 2.3.1 resolves), #165 appkit (`15ab138`; branch head is `518ff9d`), #168 selenium-webdriver (4.54.0; 4.55.0 resolves), #169 bootsnap (1.26.2; 1.27.1 resolves, as the advisory requires).
   - To apply, npm (`package-lock.json` only): #180 postcss-selector-parser 7.2.1, #177 cross-spawn 7.1.2, #122 brace-expansion 5.0.12.
   - Apply, in its own commit, major included: #178 minimatch 10.2.6 to 11.0.11 (transitive through eslint) with eslint 10.14.0 to 10.16.0 and brace-expansion 5.1.4. Etienne approved it on 2026-12-24. Dependabot's diff also raises the `eslint` range in `package.json` (one line: `^10.8.1` now); keep that one-line floor change, because eslint 10.15 and later need minimatch 11. Run `npx eslint .` and the full CI check set after it. Take the newest version within each major, not the named one; list the actual versions in the PR body.
   Etienne closes the replaced PRs himself, #178 after the merge; agents never close or comment on them.
7. Fix the five new bundler-audit advisories: bootsnap >= 1.27.1, kamal 2.13.0, rack-mini-profiler 5.0.2 (`--patch --strict`; 6.0.0 is a major), rdoc 8.2.0, rubyzip 3.9.0. Verified in a scratch copy of the lockfile that these versions resolve.
8. Treat the `test_user_can_sign_out` failure as intermittent (Etienne, 2026-12-24): try to reproduce it, and otherwise accept no recurrence in three CI runs (Order of work, step 10).

## Out of scope

- The reusable workflow in `eirvandelden/appkit` and `.github/workflows/ci.yml`: no edits.
- Pinning Chrome or chromedriver in CI.
- Moving Capybara to a git source, and keeping the two-hook patch (see Alternatives).
- Dropping `--ensure-latest` from `bin/brakeman`.
- `.github/dependabot.yml` (for example the 7-day cooldown).
- Dependabot PRs that are not dependency bumps, and the other 15 repositories with open Dependabot PRs.
- Major bumps without Etienne's approval: rack-mini-profiler 6.0.0. (minimatch 11 is approved and in scope.)
- Weakening or skipping `test_user_can_sign_out`, or raising its wait to hide the failure.
- Non-CI workflows: Dependabot Updates, Ruby EOL Check.

## Acceptance criteria

- On the pull request of this change, every job of the CI workflow passes: `ci / scan_ruby`, `ci / scan_js`, `ci / lint`, `ci / test`, `ci / system-test` and `i18n normalized`.
- The security scan passes: Brakeman reports it is the latest version and finds no warnings, and bundler-audit reports "No vulnerabilities found".
- A signed-in user in one system test is signed out after the browser reset: the next visit to the preferences page lands on the sign-in page.
- A value a page put in local storage is gone after the browser reset.
- The six system tests that errored in teardown pass on Chrome 158 and later, with no test skipped.
- A reset while a browser dialog is open does not raise, and the visitor is signed out: the next visit to the preferences page lands on the sign-in page.
- `BrowserResetTest` fails on Chrome 158 or later without the Capybara patch (the unpatched Capybara raises `invalid argument: * is not a valid URL`).
- `test_user_can_sign_out` passes: no recurrence in three consecutive `ci / system-test` runs on this branch, and no test is skipped or loosened. Three runs show no recurrence; they do not prove a cause.
- Every open Dependabot bump in scope sits in `Gemfile.lock` or `package-lock.json` at its named version or newer within its major (#178: minimatch 11), and the pull request body lists each replaced PR with the actual versions.
- After the #178 commit, `npx eslint .` passes.
- `bin/bundler-audit` prints "No vulnerabilities found" with the five new advisories fixed, and `bin/importmap audit` still passes.

## Flagged concerns

- websocket-driver goes from 0.8.2 to 0.9.2 and websocket-extensions from 0.1.5 to 0.3.0, which skips 0.2. Under semantic versioning a 0.x minor bump may break the API. websocket-driver 0.9.2 needs only `websocket-extensions >= 0.2.0`, but Bundler picks the newest allowed version, and only a Gemfile constraint could hold it at 0.2.0. Chosen side: treat these as non-major updates, as the playbook's major-version rule reads, because both gems are only used through Action Cable, which allows them (`websocket-driver >= 0.6.1`). Dependabot PR #175 proposes websocket-driver 0.9.2; PR #171 proposes websocket-extensions 0.2.0, not 0.3.0. The full test suite and system tests cover Action Cable's load path.
- minimatch 10 to 11 (#178) is a major bump of a transitive dev dependency, and it raises the `eslint` floor in `package.json`. Chosen side: apply it, as Etienne decided on 2026-12-24. It runs only in linting, never in the app or the CI test jobs. `npx eslint .` and the full CI set run after its commit.

## Decisions

- This is a chore: make the CI workflow on main green again; change type chore, slug and branch fix-red-main — agreed with the coordinator before this plan.
- Scope is the CI workflow only; non-CI workflow failures stay out of scope even when red — agreed with the coordinator before this plan.
- Delivery is autonomous, Codex no: a fresh Claude critic reads the plan — agreed with the coordinator before this plan.
- Find the cause from the newest failed CI run on main and a local run of the same checks; fix it in the code or the dependencies, never by skipping a test, disabling a linter cop or weakening the workflow — agreed with the coordinator before this plan.
- Adding, removing or major-upgrading a dependency still needs Etienne's approval — agreed with the coordinator before this plan.
- Ruby goes from 4.0.9 to 4.0.10 in `.ruby-version` and the `Dockerfile`, in its own commit, using the rv Ruby 4.0.10 already installed — Etienne approved it through the campaign coordinator on 2026-12-20 (rule 13 approval for the `Dockerfile`), after Brakeman 8.1.1 flagged CVE-2026-132825 in Ruby 4.0.9.

- Revision 2: fold every open Dependabot bump into this branch and list each replaced PR; Etienne closes them — Etienne, 2026-12-23: "bump dependencies to get them mergable".
- Revision 3, agreed with Etienne on 2026-12-24: include Dependabot #178 (minimatch 10 to 11, a major, via eslint) in this branch, in its own commit; run eslint and the full CI check set after it; Etienne closes #178 after the merge — he approved the major bump. This replaces the revision 2 decision to leave #178 unapplied.
- Revision 3, agreed with Etienne on 2026-12-24: accept the `AuthenticationTest#test_user_can_sign_out` failure as intermittent — keep the 20-run cold, loaded reproduction; a reproduced failure becomes the regression test; otherwise acceptance is no recurrence in three CI runs.
- Revision 3, agreed with Etienne on 2026-12-24: rewrite the Capybara patch to clocky's backport `ClearsChromeStorageWithoutWildcardOrigin`, in its own commit on top of the delivered history, replacing the two-hook patch (`uniform_storage_clear?`, `execute_cdp`) — one backport across clocky, sticker-app and happiness. This replaces the revision 2 decision to keep the two-hook patch.
- Revision 3, agreed with Etienne on 2026-12-24: take the newest version within each major, not Dependabot's named version, and list the actual versions in the PR body — Bundler cannot hold an older minor.
- Revision 3: the rewrite is a new commit on top of the delivered commits (`07b144c` and later); never rewrite pushed history beyond `deliver`'s own restore.
- Revision 2: never skip or weaken `test_user_can_sign_out` — Etienne, brainstorm of 2026-12-24.

## Open questions

None.

## Design

### Domain terms

Not affected: the change touches test support and gem versions, not the mood-tracking domain. The repository has no glossary. Test-support terms used in this plan:

- Browser reset: what Capybara does after every system test (`Capybara.reset_sessions!` calls `ChromeDriver#reset!`): close extra windows, go to `about:blank`, clear cookies and storage.
- Wildcard clear: the DevTools call `Storage.clearDataForOrigin` with `origin: '*'`. Chrome 158 and later reject it.

### Diagrams

Before (delivered two-hook patch):

```mermaid
classDiagram
  class ApplicationSystemTestCase { driven_by selenium headless_chrome }
  class `Capybara::Selenium::Driver::ChromeDriver` { +reset!() ends with wildcard clear -uniform_storage_clear?() -execute_cdp() }
  class InvalidElementErrorsPatch { <<prepended Module>> -invalid_element_errors() }
  class TwoHookPatch { <<prepended Module>> -uniform_storage_clear?() false -execute_cdp() falls back on wildcard rejection }
  class BrowserResetTest { reset signs the user out; reset clears local storage }
  TwoHookPatch --> `Capybara::Selenium::Driver::ChromeDriver` : prepended into
  InvalidElementErrorsPatch --> `Capybara::Selenium::Driver` : prepended into
  BrowserResetTest --|> ApplicationSystemTestCase
```

After:

```mermaid
classDiagram
  class ApplicationSystemTestCase { driven_by selenium headless_chrome }
  class `Capybara::Selenium::Driver::ChromeDriver` { +reset!() shadowed -uniform_storage_clear?() -execute_cdp() -clear_storage() }
  class InvalidElementErrorsPatch { <<prepended Module>> -invalid_element_errors() }
  class ClearsChromeStorageWithoutWildcardOrigin { <<prepended Module>> +reset!() -close_extra_windows() -navigate_to_blank_page() -clear_browser_data(origin) -current_origin() }
  class BrowserResetTest { reset signs the user out; reset clears local storage; reset with a dialog open signs the user out }
  ClearsChromeStorageWithoutWildcardOrigin --> `Capybara::Selenium::Driver::ChromeDriver` : prepended into
  InvalidElementErrorsPatch --> `Capybara::Selenium::Driver` : prepended into
  BrowserResetTest --|> ApplicationSystemTestCase
```

Sequence of a browser reset with the backport, on Chrome 158 and later:

```mermaid
sequenceDiagram
  participant T as Test teardown
  participant P as ClearsChromeStorageWithoutWildcardOrigin#reset!
  participant C as Chrome
  T->>P: reset!
  P->>C: switch to the first window, close the others
  P->>C: read the origin of the open page (inside the alert retry)
  P->>C: navigate to about:blank (a dialog raises, is accepted, retry)
  P->>C: Storage.clearDataForOrigin origin '*'
  C-->>P: InvalidArgumentError
  P->>C: Network.clearBrowserCookies
  P->>C: Storage.clearDataForOrigin origin saved, local_storage
```

### Signatures

`ClearsChromeStorageWithoutWildcardOrigin`, a module prepended to `Capybara::Selenium::Driver::ChromeDriver` in `test/application_system_test_case.rb`, above `ApplicationSystemTestCase`, after the existing `invalid_element_errors` patch. It backports teamcapybara/capybara#2868 (commit `0a1a87bbce`) into Capybara 3.40.0's Chrome browser reset, and replaces the two anonymous prepended hooks. The source is clocky's module, copied as is (clocky `origin/main`, `test/application_system_test_case.rb`, lines 16-76: comment, module and prepend). Its comment names Chrome 158, the upstream PR and "delete once a Capybara release after 3.40.0 is bundled". The implementer adapts only the repository's RuboCop style where clocky's text fails it; the order of calls is fixed.

```ruby
#: () -> void
def reset!
# returns when @browser is nil; closes extra windows; `return super if chromedriver_version < 73`;
# navigates to about:blank inside the alert retry after reading the origin; then clear_browser_data(origin)
```

Private helpers, declared `private` inside the module so they stay private on the driver:

- `close_extra_windows` (`#: () -> void`).
- `navigate_to_blank_page` (`#: () -> String?`): reads the origin inside the alert retry, clears storage unless `uniform_storage_clear?`, goes to `about:blank`, retries after `accept_unhandled_reset_alert`.
- `clear_browser_data` (`#: (String?) -> void`): the wildcard clear; on `Selenium::WebDriver::Error::InvalidArgumentError` it runs `Network.clearBrowserCookies` and then clears the saved origin's local storage when there is one and `clear_all_storage?`.
- `current_origin` (`#: () -> String?`): `Addressable::URI.parse(current_url)&.origin`, kept when it starts with `http`.

`BrowserResetTest < ApplicationSystemTestCase`, in `test/system/browser_reset_test.rb`, proves the browser reset keeps tests isolated:

- `test "reset signs the user out"` (exists)
- `test "reset clears local storage"` (exists)
- `test "reset with a dialog open still signs the user out"` (new)

Not checked: happiness has no Steep or rbs_rails setup.

### Complexity

No queries. On Chrome 158 and later a browser reset sends one `current_url` call, three DevTools calls in place of one (the refused wildcard clear, the cookie clear, the origin clear) and the JavaScript storage clear only when the storage options differ. A few milliseconds per system test. On Chrome before 158 the wildcard call succeeds and the fallback never runs.

### Invariants

- A browser reset never raises for the wildcard clear. Enforced by `clear_browser_data`'s rescue of `InvalidArgumentError` on that one call. Proven by `BrowserResetTest` (all three tests reset mid-test) and by the six teardown errors going away.
- After a browser reset, no cookie of any origin remains. Enforced by `Network.clearBrowserCookies`. Proven by "reset signs the user out" (the session cookie is httpOnly, so the redirect to sign-in is the observable proof).
- After a browser reset, the local storage of the page that was open is empty. Enforced by the origin-scoped clear in `clear_browser_data`. Proven by "reset clears local storage".
- A dialog left open does not break the reset, a regression guard for the backport's origin read (Capybara's own `reset!` already retried on dialogs). Enforced by reading the origin inside Capybara's alert retry. Proven by "reset with a dialog open still signs the user out".
- Any other DevTools failure still raises. Enforced by rescuing only around the wildcard call.
- The browser reset never starts a browser. `reset!` returns before any call when `@browser` is nil, as 3.40.0 does. Not tested: Capybara resets only touched sessions, so a test rarely reaches the guard; it is copied from upstream and checked by comparing the diff with commit `0a1a87bbce`.

### Alternatives

1. Chosen (Etienne, 2026-12-24): clocky's backport of upstream's `reset!` in a prepended module. One backport across clocky, sticker-app and happiness. It mirrors upstream, so deletion is an easy diff. Cost: about 55 lines of copied code that can drift from Capybara's own `reset!`; the comment says when to delete it.
2. Rejected by Etienne: keep happiness's two-hook patch (`uniform_storage_clear?` false, `execute_cdp` rescue). Smaller, but it depends on two private hooks, changes the reset on every Chrome version, and diverges from the other two repositories.
3. Rejected: point the Gemfile at Capybara on GitHub, pinned to the upstream fix commit. It pulls in about 85 unreleased commits, moves a gem off `gem.coop`, makes Dependabot track SHAs, and needs approval as a dependency change.
4. Rejected: patch only `execute_cdp` and clear local storage for `Capybara.current_session.server.base_url`. The origin comes from global state, not the driver being reset (`using_session`).
5. Rejected: pin Chrome in CI. It edits the reusable workflow in another repository and weakens the check against current browsers.

## Design decisions

- The Capybara fix is a test-only patch, not a git-sourced Capybara, so the change needs no dependency approval and keeps released gems.
- The patch lives inline in `test/application_system_test_case.rb`, not in `test/helpers/`: `test_helper.rb` loads `test/helpers/*.rb` into every test, unit tests included, and only system tests need the patch. There is no `test/support/` folder.
- `net-ssh` and `puma` update with `--patch --strict`: net-ssh to 7.3.10, puma to 8.0.5, which meets every puma advisory (`~> 8.0.4`, `>= 8.0.3`) without the 8.1 and 8.2 minor releases. For net-ssh a plain conservative update picks 8.3.0, a major upgrade that also moves Kamal from 2.12.0 to 2.13.0; for puma it picks 8.2.0. Verified in a scratch copy: with `--patch --strict` only the nine named gems move and Kamal stays at 2.12.0.
- The gems update with `bundle lock --update <gems> --conservative`, which leaves their dependencies alone. Verified in a scratch copy of the lockfile: bundler-audit then reports "No vulnerabilities found". Resulting versions: action_text-trix 2.1.21, addressable 2.10.0, brakeman 8.1.1, crass 1.0.10, jwt 3.3.2 (`--patch --strict`), net-ssh 7.3.10, puma 8.0.5, rack 3.2.9, websocket-driver 0.9.2, websocket-extensions 0.3.0.
- `Gemfile.lock` gains the platform `arm64-darwin-24`: the local rv build of Ruby 4.0.10 is `arm64-darwin24`, and Bundler adds the local platform on every run, as `arm64-darwin-23` was added for Ruby 4.0.9.
- Revision 2 supersedes two earlier targets: puma goes to the newest version within major 8 (the 8.0.5 hold is dropped, because #160 is folded in), and Kamal goes to 2.13.0 ("Kamal stays 2.12.0" is dropped, because the Kamal advisory needs 2.13.0). net-ssh stays 7.3.10.
- #178 (minimatch 11) is applied, in its own commit after the other npm bumps. After it, `npm audit` should report no minimatch advisory; record what `npm audit` still reports, if anything.
- appkit moves to the branch head resolved at implementation time (`518ff9d` on 2026-12-24, newer than #165's `15ab138`). If the new appkit breaks sign-in or sign-out in a way the host app cannot fix, stop and report a `Decision needed:` line; never edit the test.
- Three commits, one logical change each: the Brakeman update, the security updates, the Capybara patch with its test.
- Revision 2 adds commits, one logical change each: the five new advisories, the Ruby gem bumps, the git-sourced appkit bump, the npm bumps.
- Revision 3 adds two commits: the backport rewrite with the dialog test, and the minimatch 11 and eslint bump (#178).
- Gems resolve to the newest version within their major, not Dependabot's named version, because `bundle lock --update <gem> --conservative` cannot hold an older minor. The named version is a floor. Dependabot's 7-day cooldown does not apply to this manual bump.
- rack-mini-profiler updates with `--patch --strict` to stay on major 5.
- `test_user_can_sign_out` stays as it is. Raising its wait or adding a retry would weaken it. A fix lands only when the cause is reproduced.

## Integration points

- The reusable workflow `eirvandelden/appkit/.github/workflows/rails-ci.yml@main` runs the checks. It is read, not changed.
- Capybara 3.40.0 private methods the backport calls: see Risks for the list.
- Open Dependabot PRs #160 (puma), #171 (websocket-extensions), #172 (addressable), #174 (rack), #175 (websocket-driver) cover the same gems. Dependabot closes or rebases them by itself once `main` has the versions; this change does not touch them.

## Files that change

- `package-lock.json` — postcss-selector-parser 7.2.1, cross-spawn 7.1.2, brace-expansion 5.0.12 (revision 2); minimatch 11, eslint 10.16.0 or newer within 10 (revision 3).
- `package.json` — the `eslint` range floor, one line, as #178's diff does (revision 3).
- `Gemfile.lock` — also, in revision 2: bootsnap, kamal, rack-mini-profiler, rdoc, rubyzip, puma, thruster, i18n-tasks, image_processing, selenium-webdriver, appkit. Earlier: brakeman 8.1.1; action_text-trix, addressable, crass, net-ssh, puma, rack, websocket-driver, websocket-extensions to the versions above. No `Gemfile` change.
- `test/application_system_test_case.rb` — the prepended module for Chrome 158 and later, with a comment that says when to delete it. Revision 3 replaces the two-hook module with clocky's `ClearsChromeStorageWithoutWildcardOrigin`.
- `test/system/browser_reset_test.rb` — system tests for browser reset isolation. Revision 3 adds the dialog-open test.
- `.ruby-version`, `Dockerfile` — Ruby 4.0.10.

## Order of work

1. Write `test/system/browser_reset_test.rb`. Run `bin/rails test test/system/browser_reset_test.rb`. Watch both tests error with `InvalidArgumentError: invalid argument: * is not a valid URL`.
2. Add the patch to `test/application_system_test_case.rb`. Run the new test file; it passes. Run `bin/rails test:system`; 0 errors. Commit (`Clear Chrome 158 browser storage without the wildcard origin` or similar).
3. Run `bundle lock --update brakeman --conservative`. Run `bin/brakeman --no-pager`; exit 0. Commit.
4. Run `bundle lock --update action_text-trix addressable crass rack websocket-driver websocket-extensions --conservative`, then `bundle lock --update net-ssh puma jwt --patch --strict --conservative`. Check that `git diff Gemfile.lock` moves only the ten gems (and Bundler's own checksum line if local Bundler writes it); Kamal must stay 2.12.0. Run `bin/bundler-audit`; "No vulnerabilities found". Run `bi` if the local gems are missing. Commit.
5. Run every CI check locally: `bin/rubocop`, `bin/importmap audit`, `bin/rails db:test:prepare test`, `npm test`, `bin/rails test:system`, `bin/brakeman --no-pager`, `bin/bundler-audit`, `bundle exec ruby ./bin/check_i18n_normalized`.
6. Push the branch and confirm every CI job passes on the pull request.
7. Revision 2, bumps. Re-read the Dependabot list. Run `bundle lock --update bootsnap kamal rdoc rubyzip image_processing selenium-webdriver thruster i18n-tasks puma --conservative`, `bundle lock --update rack-mini-profiler --patch --strict` and `bundle lock --update appkit`, then `bi`. Run `npm update postcss-selector-parser cross-spawn brace-expansion`. Commit in the groups under Design decisions, and run `bin/rails test` plus `bin/rails test:system` after each group, so a red run names its commit. After the selenium-webdriver commit confirm `BrowserResetTest` still passes: the patch rescues `Selenium::WebDriver::Error::InvalidArgumentError`. Run `npm audit fix --dry-run` and record what it would change. Check `git diff` moves only the named gems and no major. Run every CI check locally again, plus `npx eslint .` and `npm run stylelint`. A new rubocop-eirvandelden or appkit revision may add offenses or change sign-in: fix the code, never a cop or a test.
8. Revision 2 (unchanged by revision 3), flake. Reproduce `test_user_can_sign_out` first: run `bin/rails test test/system --seed 46735` 20 times, each time in a fresh process with `rm -rf tmp/cache` first and 8 busy CPU loops running. If it fails, find the cause and fix it; the reproduced failure becomes the regression test, written first and watched fail. If it never fails, record that in the pull request body as an unreproduced intermittent failure; Etienne accepted it as intermittent on 2026-12-24, so the criterion is no recurrence in three CI runs: push, and rerun `ci / system-test` twice with `gh run rerun`, or push fresh commits where the work allows. A recurrence resets the count and becomes a `Decision needed:` line, never a raised wait or a retry. Any commit after the review moves the head and resets the count. Steps 7 and 8 run against the two-hook patch; step 9 swaps it, and its full system run covers the swapped bumps.
9. Revision 3, Capybara backport. Read clocky's module (`git -C /Users/etienne.vandelden/Developer/clocky show origin/main:test/application_system_test_case.rb`, lines 16-76) and compare clocky's reset test and sticker-app's plan (`/Users/etienne.vandelden/Developer/sticker-app/.worktrees/fix-red-main/docs/changes/fix-red-main/plan.md`) with `test/system/browser_reset_test.rb`. First add the dialog-open test and run it with the two-hook patch in place; it probably passes, because Capybara's own `reset!` already retries on an open dialog. The test guards the backport's origin read against regression; the reason for the rewrite is alignment with clocky and sticker-app, not a proven gap. Then replace the two-hook module with `ClearsChromeStorageWithoutWildcardOrigin` in one commit on top of the existing history. Run `bin/rails test test/system/browser_reset_test.rb`; all three tests pass. Remove the module temporarily (not committed) and confirm `BrowserResetTest` fails with `invalid argument: * is not a valid URL`. Run `bin/rails test:system` and `bin/rubocop`.
10. Revision 3, #178. After the other npm bumps, run `npm update minimatch eslint @eslint/config-array`, then edit the `eslint` range in `package.json` to the floor Dependabot's diff names (`gh pr diff 178 -R eirvandelden/happiness`), because `npm update` never edits `package.json`. Require `npm ls minimatch` to show one copy only, at 11.0.8 or newer (11.0.5 to 11.0.7 are still vulnerable), and eslint the newest 10.x. Check `git diff package.json package-lock.json` moves only those packages, brace-expansion and the eslint floor. Run `npx eslint .`, `npm run stylelint`, `npm test`, `npm audit`, then every CI check locally. Commit.
11. Push and confirm every CI job passes, three consecutive green `ci / system-test` runs at the final head (fresh pushes or reruns, as step 8 says). List each replaced Dependabot PR in the pull request body, with the actual versions. Etienne closes #178 after the merge.

## Risks

- `bin/brakeman --ensure-latest` turns CI red again the next time Brakeman releases, until the update lands. Dependabot's 7-day cooldown makes that gap at least a week. This plan fixes today's cause only; changing the cooldown or the flag is out of scope.
- The backport relies on private Capybara 3.40 methods (`clear_storage`, `uniform_storage_clear?`, `execute_cdp`, `storage_types_to_clear`, `clear_all_storage?`, `unhandled_alert_errors`, `accept_unhandled_reset_alert`, `wait_for_empty_page`, `chromedriver_version`). A Capybara release can rename them; the Gemfile.lock pin on 3.40.0 holds until then, and `BrowserResetTest` shows storage leaking or the error coming back.
- Revision 3: minimatch 11 changes its API (no `makeRe`, no `AST`); only eslint uses it. A lint failure after the bump is a code or version problem to fix, never a cop or config change.
- `Network.clearBrowserCookies` clears all cookies, but local storage is cleared only for the page open at teardown. The app runs on one origin in tests, so isolation holds. Upstream's fallback makes the same choice.
- Revision 2: about a dozen more gems move, appkit included. A newer appkit can change sign-in or sign-out, the flow `test_user_can_sign_out` covers. The full suites run against them; a regression outside their coverage shows only in production.
- Revision 2: the `Dockerfile` build is not covered by CI; thruster and bootsnap changes reach the image unbuilt.
- Revision 2: reruns of one commit are one commit tested several times, not independent cold starts. Push fresh commits where possible.
- Revision 2: the sign-out failure is not reproduced. Three green CI runs make a recurrence unlikely, not impossible; a recurrence is a new failure to investigate.
- Dependabot PRs that stay open after the merge close or rebase by themselves; Etienne closes them.
- puma 8.0.5 (revision 2: newer), websocket-driver 0.9.2 and websocket-extensions 0.3.0 reach production. The full unit and system suites run against them; a regression outside their coverage would show only in production.
- Local Bundler 4.0.24 adds a `bundler (4.0.24)` checksum line to `Gemfile.lock` on any lockfile write. Keep it only if Bundler writes it during the required update; do not hand-edit the lockfile.

## Proof

- Every job of the CI workflow passes on the pull request → check: `gh pr checks <pr>` shows `ci / scan_ruby`, `ci / scan_js`, `ci / lint`, `ci / test`, `ci / system-test` and `i18n normalized` as pass.
- The security scan passes → check: `bin/brakeman --no-pager` exits 0 and `bin/bundler-audit` prints "No vulnerabilities found".
- A signed-in user is signed out after the browser reset → `test/system/browser_reset_test.rb` `test "reset signs the user out"`.
- A value in local storage is gone after the browser reset → `test/system/browser_reset_test.rb` `test "reset clears local storage"`.
- `test_user_can_sign_out` passes in three consecutive CI runs → check: `gh run list -R eirvandelden/happiness --branch fix-red-main` shows three consecutive `CI` successes at the final head, with `ci / system-test` green in each.
- The five new advisories are fixed → check: `bin/bundler-audit` prints "No vulnerabilities found".
- Every in-scope Dependabot bump is applied, #178 included → check: `git diff origin/main -- Gemfile.lock package-lock.json package.json` shows each gem and package of In scope item 6 at its named version or newer, and `npx eslint .` exits 0; the pull request body lists each replaced PR.
- The six system tests that errored in teardown pass → check: `bin/rails test:system` reports 12 runs, 0 errors, 0 skips.
- A reset while a dialog is open signs the user out → `test/system/browser_reset_test.rb` `test "reset with a dialog open still signs the user out"`.
- `BrowserResetTest` fails without the patch → check: with the module removed and uncommitted, `bin/rails test test/system/browser_reset_test.rb` errors with `invalid argument: * is not a valid URL`; restore the module.
- Invariant: a browser reset never raises for the wildcard clear, enforced by the `clear_browser_data` rescue in `test/application_system_test_case.rb` → `test/system/browser_reset_test.rb` all three tests (each resets mid-test).

Per changed file, the unit tests expected:

- `test/application_system_test_case.rb`: covered by the three `BrowserResetTest` tests; the module is test support whose only public method is `reset!`, exercised by every reset.
- `Gemfile.lock`: no tests; the checks above prove it.

Test setup: the `users(:user)` fixture and `system_sign_in_as` from `test/helpers/session_test_helper.rb`. "reset signs the user out" signs in, calls `Capybara.reset_sessions!`, visits `edit_preferences_path` and asserts `new_session_path`. "reset clears local storage" visits `new_session_path`, sets `localStorage.setItem("probe", "1")` with `execute_script`, calls `Capybara.reset_sessions!`, visits `new_session_path` again and asserts `evaluate_script("localStorage.getItem('probe')")` is nil. "reset with a dialog open still signs the user out" signs in, opens a confirm dialog with `execute_script("setTimeout(() => confirm('probe'), 0)")`, waits until `page.driver.browser.switch_to.alert` answers (a `Selenium::WebDriver::Wait` ignoring `NoSuchAlertError`), calls `Capybara.reset_sessions!` like the other two tests (sticker-app calls `page.driver.reset!`; the session path also runs Capybara's own checks), visits `edit_preferences_path` and asserts `new_session_path`. Chrome must be 158 or later for step 1 to fail; local Chrome is 159 and CI runs 158.

---
Domain skills applied: dependencies, ruby-style (method size, rescue naming), testing rules from the playbook.

## Critique

### Round 1 (Claude, claude -p --model opus --permission-mode plan)

- puma does not need a minor update: 8.0.5 meets every puma advisory, and the claim that bundler-audit requires 8.1.2 is wrong; update puma with `--patch --strict` like net-ssh → fixed (puma now updates with `--patch --strict` to 8.0.5, verified in a scratch lockfile with bundler-audit clean; the puma flagged concern is removed and Design decisions, Order of work and Risks name 8.0.5)
- The websocket-extensions evidence is wrong: Dependabot PR #171 proposes 0.2.0, not 0.3.0, and 0.1.5 to 0.3.0 skips 0.2 → fixed (Flagged concerns now states PR #171 proposes 0.2.0, that the update skips 0.2, and that only a Gemfile constraint could hold 0.2.0)
- The upstream reference is wrong: #2865 is the issue, the merged fix is PR #2868 (merge commit 2171fc39b8) → fixed (Problem and Signatures cite PR #2868 and the merge commit; the issue is named for context only)
- Methods defined in `Module.new do ... end` are public, so the two overrides would make private Capybara hooks public → fixed (Signatures declare `private` inside the prepended module)
- The fix is weaker than upstream's: `uniform_storage_clear? = false` changes the reset on every Chrome version, the JavaScript clear fails silently, and patching only `execute_cdp` with `Capybara.current_session.server.base_url` as the origin would need one hook → dismissed: the one-hook option takes the origin from global session state that need not belong to the driver being reset; the JavaScript clear is Capybara's own path for differing storage options and BrowserResetTest "reset clears local storage" fails if it stops clearing; CI and local runs use Chrome 158 and later
  - The half-true Complexity sentence is corrected: it now says the JavaScript clear runs on every Chrome version.
  - The option is recorded as alternative 4 under Alternatives, with the reason it is rejected.

### Round 2 (Claude, claude -p --model sonnet --permission-mode plan)

- The Constraints line points to `Decision needed:` lines in a report that does not exist yet, and Open questions says None → fixed (the line now states the effect only; the #178 decision is recorded under Decisions with its default)
- The net-scp and net-sftp claim is wrong: both are already locked through sshkit (`Gemfile.lock:273` and `:275`) → fixed (Constraints now says they are already locked)
- The puma and Kamal policy contradicts the earlier Design decisions ("puma 8.0.5", "Kamal stays 2.12.0") → fixed (Design decisions name puma newest within 8 and Kamal 2.13.0 as superseding)
- "As Dependabot would" contradicts "newest within the major" and bypasses the 7-day cooldown → fixed (In scope item 6 says the PR's version is a floor; the cooldown bypass stays recorded in Design decisions)
- Hold Dependabot-only bumps at the named version → dismissed: `bundle lock --update <gem>@<version>` does not exist, and only a `Gemfile` constraint can hold a minor
- Many bumps land together, so a red run is hard to bisect → fixed (Order of work step 7 runs the unit and system suites after each commit group)
- The appkit target is ambiguous and has no stop condition → fixed (Design decisions pin the branch head at implementation time and say to report a `Decision needed:` line if sign-out breaks, never editing the test)
- The selenium-webdriver bump could change the error class the patch rescues → fixed (step 7 confirms `BrowserResetTest` after that commit)
- The flake diagnosis is weak and the repro loop is not cold or loaded → fixed (step 8 runs 20 fresh-process runs with `tmp/cache` cleared under 8 busy CPU loops; the reproduced failure becomes the regression test)
- Read appkit's session destroy path → fixed (Problem: it only resets authentication and redirects to `root_url`, so the plan treats the failure as unexplained, not as an appkit suspect)
- Three green CI runs do not prove the flake fixed → fixed (the acceptance criterion now reads "no recurrence in three runs" and says it proves no cause)
- Rerunning one commit is not three independent cold starts → fixed (Risks say so and ask for fresh pushes where possible)
- #178 is half in and half out, and `npm audit` stays non-zero → fixed (Design decisions and Decisions leave #178 unapplied, name the non-zero audit, and step 7 records an `npm audit fix --dry-run`)
- The acceptance check for "named version or newer" is not mechanical → dismissed: the Proof line compares `git diff origin/main -- Gemfile.lock package-lock.json` against the item 6 list, and a script for about twenty names adds no safety
- Replace the private-hook patch with the public `clear_local_storage` option → dismissed: those options only choose which storage Capybara clears; the wildcard CDP call runs whenever both are equal (the default), so no public option avoids it
- The Clocky alignment decision rests on an unread module → dismissed: the module is merged on clocky's main (`test/application_system_test_case.rb`, PR #197) and the coordinator read it; it backports upstream's whole `reset!`, while happiness's reviewed two-hook patch reaches the same result on Chrome 158, so the choice stands and Etienne decides at acceptance
- The `params[:origin]` call shape is unverified → dismissed: Capybara 3.40.0 calls `execute_cdp('Storage.clearDataForOrigin', origin: '*', ...)` and defines `execute_cdp(cmd, params = {})`, so the keywords arrive as one hash
- The `Dockerfile` build is not checked after the new bumps → fixed (Risks state CI does not cover the image build)
- Add a Docker build step → dismissed: it is outside the CI workflow this change fixes
- Test-first order is inconsistent with the delivered history → dismissed: steps 1 and 2 record the order of the delivered first revision; step 8 says what the new regression test is if the flake reproduces

### Round 3 (Claude, claude -p --model sonnet --permission-mode plan)

- The #178 steps do not guarantee one minimatch copy at 11.0.8 or newer, and `@eslint/config-array` may stay on minimatch 10 → fixed (step 10 updates `@eslint/config-array` too and requires `npm ls minimatch` to show one copy at 11.0.8 or newer)
- `npm update` never edits `package.json`, so the eslint floor change has no step → fixed (step 10 edits the range to the floor Dependabot's diff names)
- Constraints say no dependency is added to or removed from `package.json`, yet the file changes → fixed (Constraints now call the floor edit a range edit)
- The dialog test cannot show the rewrite is needed, because Capybara's own `reset!` already retries on a dialog → fixed (step 9 and the invariant say it is a regression guard and that the rewrite is alignment with clocky and sticker-app)
- The dialog test calls `page.driver.reset!` while the others call `Capybara.reset_sessions!` → fixed (the test setup uses `Capybara.reset_sessions!` and says why it differs from sticker-app)
- Stale revision 2 text: the Proof invariant names the `execute_cdp` rescue, and Integration points list three private methods → fixed (Proof names `clear_browser_data`; Integration points point to the Risks list)
- The cited clocky range 22-76 omits the comment and includes the prepend → fixed (the range is 16-76 everywhere)
- The flake rule mixes reruns and fresh pushes and has no recurrence action → fixed (step 8 says a recurrence resets the count and becomes a `Decision needed:` line; a later commit resets the count; step 11 names the rule)
- Steps 7 and 8 run against the old patch before step 9 swaps it → fixed (step 8 says so; step 9's full system run covers the swapped bumps)
