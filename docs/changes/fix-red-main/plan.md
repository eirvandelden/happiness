# Plan: Make CI on main green again

Author: Claude, for Etienne van Delden de la Haije. Status: accepted (2026-12-20). Type: chore. Delivery: autonomous. Codex: no.

## Problem

The CI workflow on `main` is red. Its newest run, 48045231911 on commit 53291ea (2026-12-08), fails in two jobs of the reusable workflow `eirvandelden/appkit/.github/workflows/rails-ci.yml@main`:

- `ci / scan_ruby`: `bin/brakeman --no-pager` exits 5 with "Brakeman 8.1.0 is not the latest version 8.1.1". `bin/brakeman` passes `--ensure-latest`, so an outdated Brakeman fails the job. Brakeman finds no warnings. The job stops there, so `bin/bundler-audit` never runs in CI. Run locally, `bin/bundler-audit` fails too: eight locked gems have known vulnerabilities (action_text-trix 2.1.19, addressable 2.9.2, crass 1.0.8, net-ssh 7.3.9, puma 8.0.2, rack 3.2.8, websocket-driver 0.8.2, websocket-extensions 0.1.5).
- `ci / system-test`: 6 of 9 system tests error in teardown with `Selenium::WebDriver::Error::InvalidArgumentError: invalid argument: * is not a valid URL`. Capybara 3.40.0 ends `Capybara::Selenium::Driver::ChromeDriver#reset!` with `Storage.clearDataForOrigin` and `origin: '*'`. Chrome 158 and later reject that origin. CI runs Chrome 158; the same errors reproduce locally on Chrome 159 (`bin/rails test test/system/authentication_test.rb`: 3 errors). Capybara 3.40.0 is the newest release. Upstream fixed it on master in PR teamcapybara/capybara#2868 (merge commit 2171fc39b8, 2026-12-02; issue #2865) but has not released the fix.

The jobs `lint`, `test`, `scan_js` and `i18n normalized` pass in CI and locally (`bin/rubocop`, `bin/rails db:test:prepare test` with 94 runs and 0 failures, `bin/importmap audit`, `npm test`).

While CI on `main` is red, no change can show that it keeps the app working, and Dependabot's auto-merge cannot merge anything.

## Proposed outcome

Every job of the CI workflow passes on the pull request of this change, and on `main` after the merge. The system tests run on current Chrome and still start each test with no cookies and no local storage left by an earlier test.

## Affected users and systems

- Etienne and every agent that relies on a green CI to merge.
- Dependabot auto-merge (PR #176), which needs green checks.
- The test suite only. App users see no change in behaviour. Production gets patched versions of puma, rack, websocket-driver, websocket-extensions, addressable, crass, action_text-trix; Kamal's deploy tooling gets net-ssh 7.3.10.

## Constraints

- Scope is the CI workflow (`.github/workflows/ci.yml` and the reusable workflow it calls). Dependabot Updates, Ruby EOL Check and other non-CI workflows stay out of scope, even when red.
- Fix the cause in the code or the dependencies. Never skip a test, disable a linter cop, edit a linter config or weaken the workflow.
- Adding, removing or major-upgrading a dependency needs Etienne's approval. This plan does none of these. Every gem update below keeps its major version.
- Permissions approved for autonomous delivery: none needed. No dependency is added or removed, no migration, no deploy file and no system tool changes. Updating locked gem versions within their major uses `bundle lock --update <gem> --conservative`, never `bundle update` for all gems and never `bundle install`.
- Personal repository: gem source is `gem.coop`; Minitest with fixtures.

## In scope

1. Update Brakeman from 8.1.0 to 8.1.1, the latest release, so `bin/brakeman --no-pager` exits 0.
2. Update the eight vulnerable gems, and `jwt` (advisory GHSA-gp6v-qjfx-hrxc, published after this plan: 3.3.0 to 3.3.2, needs `>= 3.3.1`), to their first safe versions within their current major, so `bin/bundler-audit` reports no vulnerabilities.
3. Make Capybara's browser reset work on Chrome 158 and later with a small, test-only patch in `test/application_system_test_case.rb`, next to the existing Capybara patch, until Capybara releases its fix.
4. A system test that proves the reset still clears cookies and local storage.
5. Update Ruby from 4.0.9 to 4.0.10 in `.ruby-version` and `ARG RUBY_VERSION` in the `Dockerfile`, in its own commit. Brakeman 8.1.1 warns that Ruby 4.0.9 has a critical remote code execution vulnerability (CVE-2026-132825), found during implementation.

## Out of scope

- The reusable workflow in `eirvandelden/appkit` and `.github/workflows/ci.yml`: no edits.
- Pinning Chrome or chromedriver in CI.
- Moving Capybara to a git source (see Alternatives).
- Dropping `--ensure-latest` from `bin/brakeman`.
- `.github/dependabot.yml` (for example the 7-day cooldown).
- Other open Dependabot PRs and gem updates that bundler-audit does not require (selenium-webdriver, bootsnap, thruster, i18n-tasks and so on), and the npm PRs.
- Non-CI workflows: Dependabot Updates, Ruby EOL Check.

## Acceptance criteria

- On the pull request of this change, every job of the CI workflow passes: `ci / scan_ruby`, `ci / scan_js`, `ci / lint`, `ci / test`, `ci / system-test` and `i18n normalized`.
- The security scan passes: Brakeman reports it is the latest version and finds no warnings, and bundler-audit reports "No vulnerabilities found".
- A signed-in user in one system test is signed out after the browser reset: the next visit to the preferences page lands on the sign-in page.
- A value a page put in local storage is gone after the browser reset.
- The six system tests that errored in teardown pass on Chrome 158 and later, with no test skipped.

## Flagged concerns

- websocket-driver goes from 0.8.2 to 0.9.2 and websocket-extensions from 0.1.5 to 0.3.0, which skips 0.2. Under semantic versioning a 0.x minor bump may break the API. websocket-driver 0.9.2 needs only `websocket-extensions >= 0.2.0`, but Bundler picks the newest allowed version, and only a Gemfile constraint could hold it at 0.2.0. Chosen side: treat these as non-major updates, as the playbook's major-version rule reads, because both gems are only used through Action Cable, which allows them (`websocket-driver >= 0.6.1`). Dependabot PR #175 proposes websocket-driver 0.9.2; PR #171 proposes websocket-extensions 0.2.0, not 0.3.0. The full test suite and system tests cover Action Cable's load path.


## Decisions

- This is a chore: make the CI workflow on main green again; change type chore, slug and branch fix-red-main — agreed with the coordinator before this plan.
- Scope is the CI workflow only; non-CI workflow failures stay out of scope even when red — agreed with the coordinator before this plan.
- Delivery is autonomous, Codex no: a fresh Claude critic reads the plan — agreed with the coordinator before this plan.
- Find the cause from the newest failed CI run on main and a local run of the same checks; fix it in the code or the dependencies, never by skipping a test, disabling a linter cop or weakening the workflow — agreed with the coordinator before this plan.
- Adding, removing or major-upgrading a dependency still needs Etienne's approval — agreed with the coordinator before this plan.
- Ruby goes from 4.0.9 to 4.0.10 in `.ruby-version` and the `Dockerfile`, in its own commit, using the rv Ruby 4.0.10 already installed — Etienne approved it through the campaign coordinator on 2026-12-20 (rule 13 approval for the `Dockerfile`), after Brakeman 8.1.1 flagged CVE-2026-132825 in Ruby 4.0.9.

## Open questions

None.

## Design

### Domain terms

Not affected: the change touches test support and gem versions, not the mood-tracking domain. The repository has no glossary. Test-support terms used in this plan:

- Browser reset: what Capybara does after every system test (`Capybara.reset_sessions!` calls `ChromeDriver#reset!`): close extra windows, go to `about:blank`, clear cookies and storage.
- Wildcard clear: the DevTools call `Storage.clearDataForOrigin` with `origin: '*'`. Chrome 158 and later reject it.

### Diagrams

Before:

```mermaid
classDiagram
  class ApplicationSystemTestCase { driven_by selenium headless_chrome }
  class `Capybara::Selenium::Driver` { +reset!() -invalid_element_errors() -clear_storage() }
  class `Capybara::Selenium::Driver::ChromeDriver` { +reset!() ends with wildcard clear -uniform_storage_clear?() -execute_cdp() }
  class InvalidElementErrorsPatch { <<prepended Module>> -invalid_element_errors() }
  `Capybara::Selenium::Driver` <|-- `Capybara::Selenium::Driver::ChromeDriver` : extended at specialize_driver
  InvalidElementErrorsPatch --> `Capybara::Selenium::Driver` : prepended into
  ApplicationSystemTestCase ..> `Capybara::Selenium::Driver::ChromeDriver` : teardown calls reset_sessions!
```

After:

```mermaid
classDiagram
  class ApplicationSystemTestCase { driven_by selenium headless_chrome }
  class `Capybara::Selenium::Driver::ChromeDriver` { +reset!() unchanged -uniform_storage_clear?() -execute_cdp() }
  class InvalidElementErrorsPatch { <<prepended Module>> -invalid_element_errors() }
  class WildcardClearPatch { <<prepended Module>> -uniform_storage_clear?() false -execute_cdp() falls back on wildcard rejection }
  class BrowserResetTest { reset signs the user out; reset clears local storage }
  WildcardClearPatch --> `Capybara::Selenium::Driver::ChromeDriver` : prepended into
  InvalidElementErrorsPatch --> `Capybara::Selenium::Driver` : prepended into
  BrowserResetTest --|> ApplicationSystemTestCase
```

Sequence of a browser reset with the patch, on Chrome 158 and later:

```mermaid
sequenceDiagram
  participant T as Test teardown
  participant D as ChromeDriver (patched)
  participant C as Chrome
  T->>D: reset!
  D->>C: JS clear sessionStorage and localStorage of the open page (clear_storage)
  D->>C: navigate to about:blank
  D->>C: Storage.clearDataForOrigin origin '*'
  C-->>D: InvalidArgumentError
  D->>C: Network.clearBrowserCookies
```

### Signatures

`Capybara::Selenium::Driver::ChromeDriver`, extended by a second anonymous module prepended in `test/application_system_test_case.rb`, under the existing patch. Its comment names Chrome 158, the upstream fix PR teamcapybara/capybara#2868 and "delete once a Capybara release after 3.40.0 ships". It lets the browser reset work on Chrome 158 and later. It overrides two private hooks, declared `private` inside the module so they stay private on the driver, and leaves the public `reset!` untouched:

```ruby
private

#: () -> bool
def uniform_storage_clear? = false
# Always clear the open page's storage with JavaScript before about:blank, as Capybara
# already does when the storage options differ. Capybara's own options still apply.

#: (String cmd, ?Hash[Symbol, untyped] params) -> untyped
def execute_cdp(cmd, params = {})
  super
rescue Selenium::WebDriver::Error::InvalidArgumentError
  raise unless params[:origin] == "*"

  super("Network.clearBrowserCookies")
end
```

`BrowserResetTest < ApplicationSystemTestCase`, new in `test/system/browser_reset_test.rb`: proves the browser reset keeps tests isolated.

- `test "reset signs the user out"`
- `test "reset clears local storage"`

Not checked: happiness has no Steep or rbs_rails setup.

### Complexity

No queries. Per browser reset on Chrome 158 and later: one JavaScript call to clear storage, one rejected DevTools call, one `Network.clearBrowserCookies` call. A few milliseconds per system test. On every Chrome version the JavaScript storage clear now runs before `about:blank`, because `uniform_storage_clear?` returns false; on Chrome before 158 the wildcard call then succeeds and the cookie fallback never runs. CI and local runs use Chrome 158 and later.

### Invariants

- A browser reset never raises for the wildcard clear. Enforced by the `execute_cdp` rescue. Proven by `BrowserResetTest` and by the six teardown errors going away.
- After a browser reset, no cookie of any origin remains. Enforced by `Network.clearBrowserCookies`. Proven by `BrowserResetTest` "reset signs the user out" (the session cookie is httpOnly, so being sent to sign-in is the observable proof).
- After a browser reset, the open page's local storage is empty, unless a driver sets `clear_local_storage: false`. Enforced by forcing Capybara's own `clear_storage` through `uniform_storage_clear?`. Proven by `BrowserResetTest` "reset clears local storage".
- Any other DevTools failure still raises. Enforced by `raise unless params[:origin] == "*"`.
- The browser reset never starts a browser. Capybara's `reset!` returns before either hook when `@browser` is nil; the patch adds no call before that guard.

### Alternatives

1. Chosen: a test-only patch of two private Capybara hooks, prepended in `test/application_system_test_case.rb` (architect goal: no dependency change, follow the existing patch pattern). It changes no dependency, so it needs no approval. It follows the existing `invalid_element_errors` patch. Cost: it depends on two private Capybara 3.40 methods; if a later Capybara renames them, the patch goes quiet. `BrowserResetTest` then still proves isolation, and the comment makes removal one findable edit.
2. Rejected: point the Gemfile at Capybara on GitHub, pinned to the upstream fix commit (architect goal: least code owned). It owns no Ruby, but it pulls in about 85 unreleased Capybara commits (drag-and-drop changes, a new minimum Ruby and others), moves a third-party gem off `gem.coop`, makes Dependabot track master SHAs instead of releases, and needs Etienne's approval as a dependency change, now and again to undo it.
3. Rejected: copy upstream's fixed `reset!` (about 15 lines) into a prepended module. Same dependency benefit as option 1 but owns more copied code that can drift from Capybara's own `reset!`.
4. Rejected (raised by the critic): patch only `execute_cdp`, and on rejection clear local storage with `Storage.clearDataForOrigin` for `Capybara.current_session.server.base_url`. One hook instead of two, and Chrome before 158 keeps its current path. But a driver does not own a session: during `Capybara.reset_sessions!` the current session need not be the one being reset (`using_session`), and the origin comes from global state instead of the page being reset. The chosen design stays inside Capybara's own `clear_storage` path, which already runs whenever the two storage options differ.
5. Rejected without an architect: pin Chrome in CI. It edits the reusable workflow in another repository and weakens the check against current browsers.

## Design decisions

- The Capybara fix is a test-only patch, not a git-sourced Capybara, so the change needs no dependency approval and keeps released gems.
- The patch lives inline in `test/application_system_test_case.rb`, not in `test/helpers/`: `test_helper.rb` loads `test/helpers/*.rb` into every test, unit tests included, and only system tests need the patch. There is no `test/support/` folder.
- `net-ssh` and `puma` update with `--patch --strict`: net-ssh to 7.3.10, puma to 8.0.5, which meets every puma advisory (`~> 8.0.4`, `>= 8.0.3`) without the 8.1 and 8.2 minor releases. For net-ssh a plain conservative update picks 8.3.0, a major upgrade that also moves Kamal from 2.12.0 to 2.13.0; for puma it picks 8.2.0. Verified in a scratch copy: with `--patch --strict` only the nine named gems move and Kamal stays at 2.12.0.
- The gems update with `bundle lock --update <gems> --conservative`, which leaves their dependencies alone. Verified in a scratch copy of the lockfile: bundler-audit then reports "No vulnerabilities found". Resulting versions: action_text-trix 2.1.21, addressable 2.10.0, brakeman 8.1.1, crass 1.0.10, jwt 3.3.2 (`--patch --strict`), net-ssh 7.3.10, puma 8.0.5, rack 3.2.9, websocket-driver 0.9.2, websocket-extensions 0.3.0.
- `Gemfile.lock` gains the platform `arm64-darwin-24`: the local rv build of Ruby 4.0.10 is `arm64-darwin24`, and Bundler adds the local platform on every run, as `arm64-darwin-23` was added for Ruby 4.0.9.
- Three commits, one logical change each: the Brakeman update, the security updates, the Capybara patch with its test.

## Integration points

- The reusable workflow `eirvandelden/appkit/.github/workflows/rails-ci.yml@main` runs the checks. It is read, not changed.
- Capybara 3.40.0 private methods `ChromeDriver#uniform_storage_clear?`, `ChromeDriver#execute_cdp` and `Driver#clear_storage`.
- Open Dependabot PRs #160 (puma), #171 (websocket-extensions), #172 (addressable), #174 (rack), #175 (websocket-driver) cover the same gems. Dependabot closes or rebases them by itself once `main` has the versions; this change does not touch them.

## Files that change

- `Gemfile.lock` — brakeman 8.1.1; action_text-trix, addressable, crass, net-ssh, puma, rack, websocket-driver, websocket-extensions to the versions above. No `Gemfile` change.
- `test/application_system_test_case.rb` — second prepended module for Chrome 158 and later, with a comment that says when to delete it.
- `test/system/browser_reset_test.rb` — new system test for browser reset isolation.
- `.ruby-version`, `Dockerfile` — Ruby 4.0.10.

## Order of work

1. Write `test/system/browser_reset_test.rb`. Run `bin/rails test test/system/browser_reset_test.rb`. Watch both tests error with `InvalidArgumentError: invalid argument: * is not a valid URL`.
2. Add the patch to `test/application_system_test_case.rb`. Run the new test file; it passes. Run `bin/rails test:system`; 0 errors. Commit (`Clear Chrome 158 browser storage without the wildcard origin` or similar).
3. Run `bundle lock --update brakeman --conservative`. Run `bin/brakeman --no-pager`; exit 0. Commit.
4. Run `bundle lock --update action_text-trix addressable crass rack websocket-driver websocket-extensions --conservative`, then `bundle lock --update net-ssh puma jwt --patch --strict --conservative`. Check that `git diff Gemfile.lock` moves only the ten gems (and Bundler's own checksum line if local Bundler writes it); Kamal must stay 2.12.0. Run `bin/bundler-audit`; "No vulnerabilities found". Run `bi` if the local gems are missing. Commit.
5. Run every CI check locally: `bin/rubocop`, `bin/importmap audit`, `bin/rails db:test:prepare test`, `npm test`, `bin/rails test:system`, `bin/brakeman --no-pager`, `bin/bundler-audit`, `bundle exec ruby ./bin/check_i18n_normalized`.
6. Push the branch and confirm every CI job passes on the pull request.

## Risks

- `bin/brakeman --ensure-latest` turns CI red again the next time Brakeman releases, until the update lands. Dependabot's 7-day cooldown makes that gap at least a week. This plan fixes today's cause only; changing the cooldown or the flag is out of scope.
- The patch relies on private Capybara methods. A Capybara release can rename them; `BrowserResetTest` then shows storage leaking or the error coming back.
- `Network.clearBrowserCookies` clears all cookies, but local storage is cleared only for the page open at teardown. The app runs on one origin in tests, so isolation holds. Upstream's fallback makes the same choice.
- puma 8.0.5, websocket-driver 0.9.2 and websocket-extensions 0.3.0 reach production. The full unit and system suites run against them; a regression outside their coverage would show only in production.
- Local Bundler 4.0.24 adds a `bundler (4.0.24)` checksum line to `Gemfile.lock` on any lockfile write. Keep it only if Bundler writes it during the required update; do not hand-edit the lockfile.

## Proof

- Every job of the CI workflow passes on the pull request → check: `gh pr checks <pr>` shows `ci / scan_ruby`, `ci / scan_js`, `ci / lint`, `ci / test`, `ci / system-test` and `i18n normalized` as pass.
- The security scan passes → check: `bin/brakeman --no-pager` exits 0 and `bin/bundler-audit` prints "No vulnerabilities found".
- A signed-in user is signed out after the browser reset → `test/system/browser_reset_test.rb` `test "reset signs the user out"`.
- A value in local storage is gone after the browser reset → `test/system/browser_reset_test.rb` `test "reset clears local storage"`.
- The six system tests that errored in teardown pass → check: `bin/rails test:system` reports 11 runs, 0 errors, 0 skips.
- Invariant: a browser reset never raises for the wildcard clear, enforced by the `execute_cdp` rescue in `test/application_system_test_case.rb` → `test/system/browser_reset_test.rb` both tests (each calls `Capybara.reset_sessions!` mid-test).

Per changed file, the unit tests expected:

- `test/application_system_test_case.rb`: covered by `BrowserResetTest` "reset signs the user out" and "reset clears local storage"; the patch is test support with no public method of its own.
- `Gemfile.lock`: no tests; the checks above prove it.

Test setup: the `users(:user)` fixture and `system_sign_in_as` from `test/helpers/session_test_helper.rb`. "reset signs the user out" signs in, calls `Capybara.reset_sessions!`, visits `edit_preferences_path` and asserts `new_session_path`. "reset clears local storage" visits `new_session_path`, sets `localStorage.setItem("probe", "1")` with `execute_script`, calls `Capybara.reset_sessions!`, visits `new_session_path` again and asserts `evaluate_script("localStorage.getItem('probe')")` is nil. Chrome must be 158 or later for step 1 to fail; local Chrome is 159 and CI runs 158.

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
