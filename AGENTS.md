# Agent Guardrails

Guidance for developers and automated agents working on GenApp generator and
runtime code. These rules are maintained on the `php7designer` branch; they do
not imply authority over other branches or upstream development.

If a task concerns SASSIE, Zazzie, the Zazzie3 deployment, or SASSIE-driven use
of GenApp, read the branch-specific SASSIE-web addendum at the end of this file
before planning, recommending architecture, or changing code.

## SASSIE Instance Configuration Records

For SASSIE/Zazzie machine architecture, installed SASSIE/SASmol builds, and
existing installation quirks, consult the private
[madscatt/sassie-instances](https://github.com/madscatt/sassie-instances) repository.
Start with its `AGENTS.md`, `BUILD_STATUS.md`, and matching `instances/` profile.
Copies are at `~/git_working_copies/sassie-instances`; Onsager uses
`/onsager_home_2/sassie_cluster/sassie-instances`. These are dated reference
records, not authorization to upgrade or otherwise change an installation.
The secure `sassie.nist.gov` installation is excluded.

## Authority And Communication

- Use plain language first. State what changed, what was verified, remaining
  uncertainty, and the next concrete steps.
- For multi-step work, include an approximate count of remaining steps, even
  when the immediate request is complete.
- `madscatt` and Joseph Curtis identify the lead developer. For his requests,
  stay on the current branch: do not create or switch branches, and do not ask
  whether to use one, unless he explicitly requests a branch in the current
  task. Suggest a branch only when it is clearly and unusually advisable; keep
  the suggestion non-blocking and continue on the current branch unless he
  accepts it.
- Other developers normally use a task branch and pull request for substantive
  changes, subject to the repository owner's direction.
- Preserve unrelated dirty files and another contributor's work. Do not stage,
  commit, deploy, or rewrite shared history unless requested or included in the
  agreed workflow.
- ROA/rao means inspect and report without changing local or remote state.
- ROAPTG/roaptg means read-only audit/adapt planning for Terra guardrails:
  inspect applicable repositories and instructions, identify adaptations, and
  report a concrete plan without changing files or remote state.
- gacp means scope-check, stage, commit, and push only intended changes.
- `dc3a` means "deployed, `codex3` approved." It confirms that the requested
  changes are deployed and grants fresh, task-specific authorization to use
  administrator account `codex3` for the exact UI2 acceptance operations Codex
  most recently described, including logout. It does not authorize another
  account, legacy HTML5, broader operations, or a later task. If no pending
  acceptance block was described, ask for its scope.
- `tell_susan`: comment on the GitHub issue established by the current task
  context and ask `@skrueger111` to evaluate. Also add `skrueger111` as an
  assignee and remove `madscatt` as an assignee if assigned; preserve all other
  assignees. If the request specifies an issue such as `gh #XXX`, use that
  issue; if no issue can be determined, ask rather than guessing.
- `tell_susan_plus` means "plan and manifest approved, gacp, approved to deploy
  if needed, codex3 approved, if passed tell_susan." It approves the most
  recently presented exact plan and file manifest for the current task,
  requests guarded gacp, and authorizes the established deployment workflow
  when needed to validate those changes. It grants fresh authorization to use
  administrator account `codex3` only for the most recently described UI2
  acceptance operations, including logout. Execute `tell_susan` only after
  all required validation and acceptance checks pass. If the plan, manifest,
  deployment target, or acceptance scope is missing, ask for that scope; do
  not infer approval for unrelated work or container maintenance. The separate
  **Publish YAML** and **Recompile UI2** gates still require their own approval.
- Do not use the phrase "smoke test" in communications, chat, Markdown, or documentation.

### Generated HTML5 artifact policy

`languages/html5/add/js/ga.min.js` is a tracked artifact of the GenApp HTML5
assembly. During GenApp generation, `gacp`, `gacpu`, or deployment work, do not
stop or request confirmation solely because this file has a diff. Record whether
it was already dirty before generation: preserve and do not stage a pre-existing
diff unless it is in scope. If a clean file is regenerated from intended HTML5
source changes, include it in that same GenApp commit. If generation creates
artifact-only drift unrelated to the intended commit, restore it automatically.
Do not add it to `.gitignore` or mark it assume-unchanged.

## UI2 Test Account Access

- The live Zazzie3/UI2 test accounts are `codex`, `codex2`, and `codex3`. They
  are maintained as administrator accounts and follow the same usage rules.
- Permanent administrator status is not standing permission for Codex to use an
  account. Before using an authenticated session, logging in, or submitting
  work, obtain explicit permission from the requesting user for the current
  task. The permission must name the account and the administrator purpose and
  scope.
- An existing authenticated session, saved credential, or open administrator
  page does not grant permission. Authorization applies only to the named task,
  account, purpose, and operations; it does not carry to later tasks, another
  account, or unrelated administrator actions.
- Perform only the approved administrator operations. Do not change an
  account's administrator status unless separately directed. Normal authorized
  use does not require de-elevating the account afterward.
- Keep the password in the user's browser password manager or another approved
  credential channel. Never ask the user to paste it into chat; never store it
  in a repository, environment file, note, command, or log. During authorized
  browser use, do not read password-field values or take broad DOM snapshots
  while an autofilled password field is present.
- At the end of authorized browser work, log out. Future use requires fresh,
  explicit permission even though the account remains an administrator.

### Dedicated UI2 acceptance browser (madscatt Mac mini)

- A machine-local, isolated Chrome profile for command-line UI2 acceptance runs
  is available at
  `/Users/curtisj/Library/Application Support/Codex/Zazzie UI2 CDP Profile`.
  This path is present only on madscatt's Mac mini; do not treat it as a
  portable repository dependency.
- Launch it as a separate Chrome instance with its debugging endpoint bound to
  loopback only:

  ```bash
  open -na 'Google Chrome' --args \
    --user-data-dir='/Users/curtisj/Library/Application Support/Codex/Zazzie UI2 CDP Profile' \
    --remote-debugging-address=127.0.0.1 \
    --remote-debugging-port=9222 \
    --no-first-run --no-default-browser-check \
    'https://zazzie3.genapp.rocks/sassie3/ui2/'
  ```

- The standalone browser-acceptance runner connects to
  `http://127.0.0.1:9222`. Verify that the listener remains bound to
  `127.0.0.1`; never expose the debugging port on a network interface. If port
  9222 is occupied, identify its owner and do not kill an unrelated browser.
- The profile keeps the `codex3` credential in Chrome's password manager and
  is normally logged out. The saved credential and an open profile do not grant
  permission: obtain fresh, task-specific authorization naming `codex3` and
  the administrator operations before logging in or attaching to an
  authenticated session.
- Use the saved login only through the visible UI2 login flow. Never read the
  password field, copy the profile, export cookies or storage state, or pass
  credentials to the repository runner. Complete only the authorized UI2
  operations, automate documented browser dialogs through the normal browser
  controls, and log out when the authorized browser-testing block ends.

## Live Zazzie3 HTML5 Testing

- Use `https://zazzie3.genapp.rocks/sassie3/ui2/` for all live browser
  validation. Do not open, log into, or submit jobs through the legacy HTML5
  interface at `/sassie3/` unless the user explicitly requests HTML5
  validation for the current task.
- If Codex identifies a concrete need for live HTML5 validation, stop, explain
  why build checks and UI2 are insufficient, name the account and exact
  operations, and obtain task-specific permission before access.
- HTML5 may continue to be generated and checked through noninteractive build
  and artifact tests. UI2 requests to shared root-level AJAX, PHP, results,
  documentation, and static-resource paths are not legacy-interface testing.

## Documentation Source Of Truth

The GitHub wiki is the current source of truth for GenApp documentation. Prefer
the local sibling checkout at `../genapp.wiki` for efficient reads.

- Refresh it with `tools/refresh_github_wiki.sh` before relying on
  freshness-sensitive documentation.
- Current entry points include `Home.md`, `Start-Here.md`,
  `Developer-Guide.md`, `Reference.md`, `Wrap-an-Application.md`, and
  `Tutorial-Demo-App.md`.
- Many promoted pages were mechanically imported from Trac. Use them for
  concepts and schema details, but treat old paths, SVN URLs, hosts, OS versions,
  and deployment commands as historical until verified.
- Checked-in `doc/` policies govern repository architecture and support
  boundaries when they explicitly identify themselves as normative.
- Before planning a shared change, search the affected target and application
  for current `*POLICY*`, `*CONTRACT*`, README, schema, and maintained test
  documentation. Do not treat an old design plan or audit as adopted policy.

## GenApp Working Model

GenApp generates science-gateway and application interfaces from application
JSON plus executable wrappers. For generator/runtime architecture, new widgets,
new usage patterns, target behavior, or substantial runtime changes, read
`doc/GenApp-Architecture-Audit.md`. Keep detailed call graphs and open questions
there rather than expanding this guardrail file.

Application layout:

- `directives.json`: global generation and application directives.
- `menu.json`: menu hierarchy, module grouping, startup/autorun behavior, and
  optional restrictions.
- `modules/*.json`: module inputs, outputs, resources, submit policy, help,
  notification, and related behavior.
- `bin/`: executable wrappers or programs invoked by modules.
- `add/`: optional static files copied into generated output.
- `<language>/`: target-specific overrides. Target `directives.json` augments or
  replaces settings, `menu.json` replaces the base menu, matching module JSON
  replaces the base module, and target `add/` content overwrites base copies.
- `output/<language>/`: generated application output.

Executable wrappers must write valid JSON to stdout. Put diagnostics on stderr
or in files unless the declared application contract explicitly includes them
in JSON output.

## Repository Map

This repository is the GenApp generator/runtime source, not an application
instance and not the live wiki.

- `bin/`: entry points including `genapp`, `genapp.pl`, `genapp_run.pl`,
  `genapp_check.pl`, and `check_json.pl`.
- `languages/`: target definitions and generation templates.
- `modules/`: built-in and system module definitions.
- `etc/`: Perl utilities, configuration samples, tests, templates, and support
  files.
- `sbin/`: installer and application-management scripts.
- `dockerfiles/`: container build material.
- `tools/`: maintenance helpers, including wiki refresh tooling.
- `projects/`, `tmp/`, and `supplementary/`: examples, experiments, migrated
  assets, or support material; inspect freshness before relying on them.

The `genapp` and `genapp.pl` entry points require `GENAPP` to identify this
repository and dispatch to `bin/genapp_run.pl`. The runner validates the
application directory, reads target definitions, and assembles generated files
from templates and overrides.

## UI2 Core Extension Gate

Read `doc/UI2-Core-Extension-Policy.md` before planning or changing UI2 runtime,
React workbench core, generated UI2 core assets, or their tests for an
application module.

- Begin at the application view, schema, wrapper, or application-owned helper.
- Change GenApp core only after a neutral shared-gap reproduction, a generic
  schema/contract, opted-in and non-opted-in tests, and explicit user approval.
- Core behavior must not depend on application module ids, output ids, or
  application-specific scientific meaning.
- Use documented generic presentation and capability tokens. Keep application
  role mapping and display defaults in application-owned metadata.
- Do not add permanent exception lists, per-application core branches, or
  migration-status registries to bypass this gate.
- A screenshot from one application is not proof of a shared core defect.

## Legacy Target Prime Directive

The generated `html5` application is production legacy behavior. New target
work such as `ui2` must not silently change HTML5 output, deployment directives,
system modules, login/splash behavior, themes, Job Manager columns, or generated
runtime assets.

The authoritative lifecycle and compatibility decision is
`doc/UI2-Support-Policy.md`: UI2 with React workbenches is the primary web
surface, native UI2 is the fallback/reference renderer, and HTML5 is in legacy
maintenance mode. Preserving HTML5 does not require new UI2 widgets, workflows,
layouts, or presentation features to be backported.

- Prefer target-filtered generation such as `genapp --language ui2` during UI2
  work.
- Regenerate HTML5 only when the task explicitly calls for legacy change or
  verification.
- Treat ignored runtime files such as application `directives.json` as deployed
  state. Refresh them only from the tracked source intended for that app.
- Keep tracked deployment directives and their guardrail checks aligned.
- Shared UI2 changes require tests proving target filtering and legacy
  generation remain intact.
- Keep transport, fields, submission, polling, output rendering, and reattachment
  in generic UI2 core/runtime. React workbenches consume those facilities through
  the existing bridge; `ui2-react` is not a separate target language.

## Cross-Repository Work

Before planning or changing release versions, tags, publication dates, or an
application's web-visible component-version list, read
`doc/Release-Version-Policy.md` and the paired application and SASSIE policies.
Each repository owns its independent version; unpublished versions must not be
assigned a release date, tag, or release URL.

Before planning, editing, testing, deploying, or drawing runtime conclusions
about another repository, read and follow its applicable `AGENTS.md`. The target
repository controls its interpreter, branch, deployment, testing, ownership,
and scientific rules. Do not assume GenApp conventions control an application
repository or scientific backend.

For requests to make application B behave like application A, inspect both
current implementations, maintained tests and policies, and recent relevant
commits before presenting a plan. Report which generic GenApp contracts are
reused and demonstrate any proposed shared-core gap.

## GitHub Workflow

For this repository, do not use the Codex GitHub connector unless the user
explicitly requests it. Use:

- local `git` for status, branches, history, and diffs;
- authenticated `gh` CLI for GitHub issues, pull requests, comments, labels,
  reviews, and API operations.

Do not probe the connector and then fall back to `gh`. Treat the local checkout
plus `gh` as the normal GitHub workflow for this branch.

## Common Workflows

When changing GenApp itself:

1. Read the relevant current wiki page and corresponding source or template.
2. Prefer existing generator patterns in `bin/`, `etc/perl/`, and `languages/`.
3. Prefer Perl for repository maintenance code, tests, and harnesses when it
   fits existing architecture. Use another language when the target runtime or
   established local tooling clearly requires it.
4. Use specific validation language such as `basic validation`, `generation
   check`, or `workflow check`; do not use the prohibited informal two-word
   validation phrase in documentation, comments, issues, commits, or user-facing
   summaries.
5. Keep generated-output changes separate from generator/template changes unless
   the task requires generated artifacts.
6. Treat `languages/html5/add/js/ga.min.js` as generated from the HTML5 assembly;
   generator runs may replace it.
7. Validate JSON with `bin/check_json.pl` where applicable.
8. Validate application directories with `bin/genapp_check.pl` or the normal
   `genapp` workflow when an application fixture is available.
9. Put new automated tests under the Perl-native `t/` tree unless a documented
   target-specific reason requires another harness.
10. For JavaScript helpers, prefer a minimal repository-local Node LTS setup and
    drive it from the Perl harness unless the coverage need requires more.
11. Treat Linux CI or a Linux container as authoritative for JavaScript runtime
    results. Mac checks are useful local evidence, not production authority.

When wrapping or debugging an application:

- Confirm the application base contains `directives.json`, `menu.json`, and
  `modules/`.
- Confirm directives identify the expected target languages and application.
- Confirm every active menu module has a matching module JSON after target
  overrides.
- Confirm module executables exist, have required permissions, and emit valid
  JSON stdout.
- Use `safefile` for text fields representing user paths. Do not weaken path
  validation or allow traversal outside the job tree.

## Runtime And Jobs

Before planning or changing UI2 job-event envelopes, capability negotiation,
bounded journals, replay behavior, or runtime delivery, read
`doc/UI2-Job-Event-Protocol.md`. Application drivers may define target-neutral
scientific topics, but a bounded event journal is delivery/display state, not
authoritative completed output.

A structured terminal `failed` or `cancelled` lifecycle event remains
authoritative when the outer application command later reports legacy
`_status: complete`. Legacy-only drivers continue to use `_status` unchanged.

For HTML/PHP-style generated applications, `appconfig.json` controls mail, host
identity, messaging ports, compute resources, restricted groups, submit policy,
job limits, submit blocks, and MOTD.

- Treat `appconfig.json` as environment-sensitive. Do not invent mail, OAuth,
  host, port, credential, or resource settings.
- Module `resource` and `submitpolicy` may override global defaults.
- Job limits apply only to modules defining `jobweight`.
- Preserve input/output ids where possible; schema changes can break completed
  job reattachment.
- Project locks and stale jobs may indicate executable failure. Do not clear
  locks without explicit user direction and an understood target project.
- Password-reset credential lifecycle is governed by
  `doc/Authentication-Password-Reset-Contract.md`; do not let a mail-delivery
  failure invalidate a user's current password. Named SSH operator enrollment, mailbox
  verification and recovery audit are governed by `doc/SSH-Account-Recovery.md`.
- External identity eligibility remains application-owned. Generated handlers
  may call an explicitly opted-in, provider-neutral session-policy hook, but
  GenApp must not interpret provider identities or application block records.

Before adding or changing the optional administrator scenario catalog, read
`doc/Test-Scenario-Architecture.md`. For SASSIE-web catalogs, also read
`../sassie/docs/source/test_scenario_harness.rst`. Test scenarios hydrate and
verify an application-owned workflow; they do not replace scientific tests,
bypass PHP session authorization, or become public UI2 assets.

## Wiki Updates

To update current GenApp documentation:

1. Edit the sibling checkout at `../genapp.wiki`.
2. Commit and push from that checkout when requested.
3. Return here and run `tools/refresh_github_wiki.sh` so the sync marker records
   the pushed wiki commit.

Do not use old Trac mirrors or `wiki_trac/` material to override the current
GitHub wiki. Archive pages are historical unless the current wiki explicitly
points to them.

## Trac And SVN

Trac and SVN are legacy systems. Do not use them as normal authority or plan
current work around them.

Use them only when the user explicitly requests read-only archaeology or server
inventory. Never commit to SVN, edit Trac pages/databases, change legacy access
files, or modify old server/container state without a separately approved plan.
Do not assume repository files are the live Trac wiki; verify any historical
inventory at the source before relying on it.

## Security And Scientific Computing

- Do not commit passwords, cookies, OAuth or SMTP secrets, access files, private
  keys, database dumps, or server tokens. Be especially careful with
  `appconfig.json`, deployment notes, and imported archive content.
- Verify backups before risky server-side work; do not assume backup status.
- Do not introduce parameter reductions, approximations, or workflow
  simplifications solely to save time in scientific applications.
- Propose optimizations separately with expected impact and obtain approval for
  scientific tradeoffs.
- Prefer correctness, reproducibility, and scientific validity over runtime
  reduction.
- Long-running applications should provide a heartbeat with elapsed time and
  useful progress when available.
- State assumptions and never silently substitute a simpler workflow.

## php7designer SASSIE-Web Addendum

This addendum applies only when work concerns SASSIE, Zazzie, the Zazzie3
deployment, or SASSIE-driven use of GenApp. Do not apply SASSIE-specific module,
science, deployment, or presentation requirements to unrelated GenApp
applications.

For the SASSIE-web support inventory, `complex_monte_carlo` (CMC),
`energy_minimization`, and `monomer_monte_carlo` (MMC) are no longer supported.
Do not expose them in an active or Retired application menu or use them as
supported implementation references. Historical code, tests, and documentation
may remain as explicitly labeled reference material unless revival is
separately approved.

### SASSIE and SASmol repositories

Use the current GitHub names and checkout paths for new work.

- SASSIE (formerly `zazzie`) lives in `madscatt/sassie` at `~/git_working_copies/sassie`.
- SASmol (formerly `zazmol`) lives in `madscatt/sasmol` at `~/git_working_copies/sasmol`.

Both projects develop on `dev`. Check `git remote -v` in older checkouts.
The former directory names have no forwarding links. Keep paths in past
run records intact. Existing access restrictions still apply.

The GenApp application remains `ehb54/zazzie` in `genapp_zazzie`.
Keep `ssh zazzie`, Zazzie3 URLs and existing build identifiers unchanged.

### Required cross-repository preflight

Before planning, recommending architecture for, or changing SASSIE-web behavior:

1. Read the applicable `AGENTS.md` in this repository,
   `../genapp_zazzie`, and `../sassie`.
2. Report their three guardrail Git blob hashes, the governing issue, whether
   SASSIE changes are required, and whether a shared GenApp core or driver/helper
   gap has actually been demonstrated.
3. Inspect the current SASSIE output/stream, application driver, module JSON,
   view, tests, and applicable policy before proposing a new abstraction.
4. Search the affected SASSIE and application packages for current policy,
   contract, README, schema, and maintained test documentation.

Detailed driver, interpolation, simulation, viewer, and module rules belong in
the paired SASSIE repositories. This addendum supplies only the GenApp boundary.
When a shared boundary changes, update its governing policy and the short
routing blocks in every affected repository in the same coordinated change.

SASSIE-web driver, server, and deployment validation uses the complete SASSIE
package installed under ``~/anaconda3``.  Do not treat ``PYTHONPATH=src`` as
runtime evidence for native extensions, and do not repair imports by copying
source or compiled package files.  The detailed rule is
``../sassie/docs/source/python_environment_and_build_policy.rst``.

### SASSIE-web plotting boundary

The rejected experiment in `ehb54/zazzie#193` is not an implementation guide.
Do not introduce a GenApp `semantic_plot` type, SASSIE scientific-dataset
recorders, plot replay stores, `.scientific_datasets.json`, live file polling,
a second plotting transport, or a migration registry.

The governing issue is `ehb54/zazzie#184`; read
`doc/Plotting-Architecture.md`, consult
`doc/Plotting-Acceptance-Matrix.md` for recorded deployed evidence, and read the
current wiki page `Reference-Plotly`.

- SASSIE owns calculations, units, canonical outputs, and GUI-neutral scientific
  values. The application driver/helper prepares bounded web-facing series.
  GenApp supplies generic output and rendering mechanisms.
- Use stable declared `plotly` output ids, ordered bounded `SASSIE_STREAM`
  updates through the established application driver runtime, and authoritative
  final stdout JSON for completion and reattachment.
- Producers provide scientific identity and relationships, not fixed geometry,
  colors, fonts, line/marker styling, legend policy, modebar, or browser
  lifecycle state.
- A producer may give an annotation an opaque stable `name`; an application
  view may map that name through `plotPresentation.annotationPlacement` to
  `above_plot`. UI2 owns the measured top lane and responsive margin and must
  not infer scientific meaning from the annotation name or text.
- Stop when required scientific values are absent; do not reconstruct missing
  science in GenApp core or teach the renderer module-specific meaning.
- Do not migrate another SASSIE module group until the current reference work
  passes deployed normal, expanded/restore, completion, and fresh-window
  reattachment checks.

### Shared simulation-data reporting boundary

Before changing shared SASSIE simulation observations, read
`../sassie/docs/source/simulation_observables_policy.rst`.

Simulation and analysis producers own unit-labelled energies, temperatures,
pressures, densities, cell geometry, scattering values, uncertainties, and
other scientific observations. Application drivers carry those records and may
prepare bounded display series. GenApp core renders declared generic fields and
plots without learning simulation-module ids, scientific role names, ensemble
semantics, accepted/trial meanings, or physical derivation rules.

New generic transport or renderer work requires a neutral reproduction usable
by opted-in non-SASSIE applications. Missing or inconsistent SASSIE observations
are application/backend gaps, not by themselves GenApp core gaps.

### Plot presentation

Artist-facing SASSIE-web plot presentation is application-owned. Before
changing it, read `../genapp_zazzie/docs/plot_presentation.md` and rollout issue
`ehb54/zazzie#203`.

- Artists edit `../genapp_zazzie/plot_presentations/*.yaml`.
- SASSIE-web views map stable scientific identities to named presentation
  styles; drivers do not emit visual styling.
- Repeated families retain one scientific `series_role` and may add an opaque,
  deterministic `series_group`; views may select a generic group palette.
  UI2 and the Lab use the same evaluator and fail open to ordinary Plotly
  rendering when grouping metadata is unavailable.
- Optional `light_surface` and `dark_surface` palette variants are partial
  overlays selected only after UI2 resolves the final plotting surface. UI2
  and the Lab use the same shared resolver; an unavailable classification
  falls back to the base palette.
- Responsive geometry is owned by generic UI2 and the application view, not
  presentation YAML.
- The application compiler generates
  `../genapp_zazzie/ui2/add/js/plot-presentations.js`; authored YAML and the
  generated application asset are committed together when requested.
- GenApp core must remain application-neutral; do not add SASSIE profiles,
  palette names, or scientific roles to core.

#### Plot Presentation Lab approval gate

Codex must stop and obtain explicit, task-specific user permission immediately
before pressing **Publish YAML**, and must stop and obtain explicit permission
again before pressing **Recompile UI2**. Permission to access the Lab, use an
administrator account, edit or save drafts, validate presentation work, or
perform a broader deployment task does not authorize either action. The Lab's
browser confirmation dialog does not replace the user's approval. Codex must
not bypass this gate in text mode by calling the Lab API or worker directly,
running the underlying build or publication commands, or using any other route
with equivalent effects. Approval applies only to the named action in the
current task and does not carry forward.

### Other SASSIE policy routing

- Apply SASSIE output filename preferences prospectively to new non-canonical,
  human-readable files. Prefer `.txt` for narrative or otherwise generic text.
  Avoid new `.csv` and generic `.dat` outputs; use `.tsv` when a rectangular
  text table is materially useful and `.json` only when structured metadata or
  integration requires it. Do not rename or reformat established outputs
  solely for consistency; migrations require explicit module-specific review
  across SASSIE producers, application consumers, tests, fixtures, and public
  contracts. Canonical or descriptive scientific formats such as PDB, PSF,
  DCD, HDF5, FASTA, CIF, and mmCIF are unaffected. This preference is
  SASSIE-specific and does not constrain unrelated GenApp applications.
- External-authentication presentation and generated-handler opt-in are governed
  by `doc/UI2-Core-Extension-Policy.md`; provider protocol, identity linking,
  account creation, and deployment settings remain application-owned.
- One-job diagnostic logging and optional selected-job feedback artifacts are governed by `doc/Next-Job-Environment-Settings.md`,
  `doc/Feedback-Job-Attachments.md`,
  `../genapp_zazzie/docs/next_job_diagnostic_logging.md`, and
  `../sassie/docs/source/logging_policy.rst`. The browser may only arm the
  fixed application declaration; it must not provide arbitrary environment
  variables, values, or command fragments.
- Runtime-event work is governed by `doc/UI2-Job-Event-Protocol.md` and
  `../genapp_zazzie/docs/runtime_event_contract.md`. Their bounded journal is a
  delivery/display cache; normal final outputs own completed-job reattachment.
- SAS interpolation is governed by
  `../sassie/docs/source/sas_interpolation_policy.rst` and its SASSIE
  implementation. Do not reproduce that policy in GenApp core. Cleanup of
  current-submission `lrfile` uploads explicitly rejected by an applicable
  application file filter is
  governed by `doc/Rejected-Experimental-Lrfile-Cleanup.md`; it must never
  delete a server-selected file or trust a driver-supplied path.
  File-backed defaults hooks record authenticated local text reception through
  the existing opt-in logger; see `doc/File-Transfer-Audit-Contract.md`. Hook
  success/error text is not a file-filter rejection or cleanup authorization.
- SasCalc HDF5 writing, derived files, and downstream consumers are governed by
  `../sassie/docs/source/sascalc_hdf5_policy.rst`. GenApp must not define or
  reinterpret the scientific schema.
- Molecular viewer and NGL payload rules belong to `genapp_zazzie` and the
  generic contract in `doc/NGL-Viewer-Widget.md`; also read
  `../genapp_zazzie/docs/ngl_layered_viewer_contract.md` and the current wiki
  page `Reference-NGL`. GenApp renderers must not interpret SASSIE trials,
  acceptance, milestones, or molecular science.
- UI2 application defects begin in the SASSIE-web view/schema/driver boundary.
  Core changes require the generic shared-gap gate above.

### Zazzie3 operations

- Follow the repository-wide UI2 test-account access rules above whenever using
  the Zazzie3 `codex`, `codex2`, or `codex3` account.
- gacpu for `ehb54/genapp` means a successful requested gacp followed only by
  `tools/zazzie3_update_genapp_core.sh` with an explicit generation target.
  A failure is a hard stop: report it and do not infer permission to repair
  networking, change branches, stash files, or perform Docker lifecycle work.
  `--stash-dirty`, `--allow-branch-switch`, `--generate-all`, and
  `--allow-nonstandard-target` require explicit task-specific approval.
- Routine gacpu never authorizes stopping, restarting, renaming, recreating,
  committing, replacing, or deleting a container, changing volumes or mounts,
  pruning Docker state, or rebooting the host. Container maintenance is a
  separate named workflow with separate approval.
- Do not deploy unreviewed core changes or use Zazzie3 regeneration as a
  substitute for local generic and application-specific validation.

### Hover significant-figure reporting route (#335)

The generic `ui2_plotly_hover_number_format` opt-in is governed by GenApp's
`doc/UI2-Core-Extension-Policy.md` and `doc/Plotting-Architecture.md`.
SASSIE-web selects `uncertainty-2`; scientific reporting and unresolved
precision rules belong to `genapp_zazzie/docs/plot_presentation.md` in the
paired checkout. UI2 and the Lab share one helper. Preserve scientific arrays
and saved outputs. Supplied uncertainty determines eligible coordinate hover
precision, including supported 3D; legacy D3 selections retain their prior
explicit-format precedence. Do not add scientific-name core branches or YAML
formatting keys.

### Hover-label identity route

GenApp's `doc/Plotting-Architecture.md` and `doc/UI2-Core-Extension-Policy.md`
govern hover colors. Ordinary UI2 and the Lab preserve native trace/point colors
and explicit hover styling without changing scientific data or saved outputs.
Do not add module color workarounds. Application guidance and the documented
native orange contrast limitation are in the paired
`genapp_zazzie/docs/plot_presentation.md` (`ehb54/zazzie#299`).

### Numeric tick notation route

Generic per-axis display tick formatting is governed by GenApp's
`doc/Plotting-Architecture.md` and `doc/UI2-Core-Extension-Policy.md` through
`plotPresentation.axisTickFormats`. Application views opt in; ordinary UI2
and the Lab share `prepareNumericTickFormat`. Preserve explicit producer tick
formats, scientific values, axis scales, hover precision, and saved outputs.
Do not put tick styling in SASSIE, drivers, or presentation YAML. Application
selection is documented in `genapp_zazzie/docs/plot_presentation.md` (#302).

### Compact legend route

Generic repeated-family legend display is governed by GenApp's
`doc/Plotting-Architecture.md` and `doc/UI2-Core-Extension-Policy.md` through
the view's `plotPresentation.traceRoles` legend opt-in. Ordinary UI2 and the
Lab use the same collection-level evaluator. Preserve trace names, metadata,
scientific arrays, source payloads, completion, and reattachment. Application
selection belongs in `genapp_zazzie/docs/plot_presentation.md` (#304); do not
put legend policy in SASSIE or add module-specific core branches.

### Full hover-name presentation route

GenApp's `doc/Plotting-Architecture.md` and `doc/UI2-Core-Extension-Policy.md`
govern the generic `plotPresentation.hoverNameDisplay: "full"` selection.
Ordinary UI2 and the Lab share `prepareHoverNameDisplay` and preserve explicit
layout, trace, and template name lengths. Keep scientific names and saved
outputs unchanged; do not add SASSIE or driver name-length workarounds.
The Extract Utilities opt-in is documented in the paired
`genapp_zazzie/docs/plot_presentation.md` (#305).

### Unambiguous compact-legend route (#304)

GenApp owns the opt-in compact-family contract in
`doc/Plotting-Architecture.md` and `doc/UI2-Core-Extension-Policy.md`
(in the paired GenApp checkout). Up to four members retain individual legend
entries; larger groups use one generic, sample-free display key. Real trace
names, values, hover identities, and saved outputs remain unchanged. Application
selection and acceptance route to `genapp_zazzie/docs/plot_presentation.md`;
SASSIE supplies no legend keys or browser presentation state.

## Administrator tool contract routing

Native operational tools may opt into the shared `layout: "tool"` contract.
Use ordinary submission, transport and cancellation; no module-id branches or
second runner. Automatic submission is limited to tools without visible inputs;
repair controls always require explicit submission. False integrity-checkbox
forms must never authorize repairs. Read the GenApp shared-gap report and core
extension policy before changing this boundary.
The owner documents are `doc/UI2-Admin-Tools-Shared-Gap-Report.md` and
`doc/UI2-Core-Extension-Policy.md`.

## UI2 deployment menu visibility

The optional `ui2_hidden_menu_items` directive is navigation-only; it must not
change backend generation, module access, or authentication. Its owner contract
is `doc/UI2-Core-Extension-Policy.md` and shared-gap report
`doc/UI2-Menu-Visibility-Shared-Gap-Report.md` (#312). Omitted/empty settings
preserve behavior; deployment opt-ins require their own approved scope.

## 3D scene contrast route (#318)

Generic scene/axis-plane contrast belongs to GenApp's shared final-surface
resolver, reused by UI2 and the Lab and carried through the displayed-layout
Chart Editor handoff. Preserve scientific values, names, units, camera,
ranges, templates, and saved outputs; do not add module-specific axis colors.
Owner contracts: `doc/Plotting-Architecture.md`,
`doc/UI2-Core-Extension-Policy.md`, and
`doc/UI2-3D-Scene-Contrast-Shared-Gap-Report.md`.

## Installed Version Tracking

Installed versions come from build receipts carried with verified artifacts,
not from the current checkout HEAD. Preserve independent release identities;
unknown installations stay unrecorded and partial differing builds stay mixed.
Git hooks must not publish installed revisions. Read `doc/Release-Version-Policy.md` and the
paired application/framework policies before changing this boundary. Deployment
and live legacy-hook cleanup require their own task scope; local build checks
do not establish deployed acceptance.

Normal supported installs update a configured instance automatically after
owner verification. The one-time binding belongs to the selected Python
environment at `etc/sassie/version-stack.json`; standalone environments need
no website. Preserve the existing verified web-deployment publisher. An update
failure must fail the command and identify the completed install separately.
The binding schema and operator workflow are owned by
`genapp_zazzie/docs/source_revision_metadata.md` in the paired checkout.
Live binding setup and deployment require their own approved scope.

## Independent subplot spacing route (#321)

View-selected `plotPresentation.subplotSpacing: "avoid-overlap"` is owned by
GenApp's `doc/Plotting-Architecture.md`, `doc/UI2-Core-Extension-Policy.md`, and
`doc/UI2-Subplot-Spacing-Shared-Gap-Report.md` in the paired GenApp checkout.
UI2 and the Lab share one measured inter-panel lane helper. Preserve source
figures, scientific arrays, uncertainty, identities, ranges and reattachment;
no SASSIE calculation or producer spacing workaround belongs here.

## Global UI2 workspace route

Optional application-wide workspaces are discovered only through the generic
same-origin `ui2_global_workspaces_url` manifest. Keep shared UI2 independent of
application and workspace ids. Bounded context handoffs use one-use browser
session storage and do not convey credentials or server authorization. A
workspace may opt into the generic `companion_window` presentation; UI2 then
uses its existing authenticated new-window session handoff, keeps one companion
per workspace and project, and sends later bounded context snapshots through a
random-channel same-origin message. The destination owns validation and durable
context revisions. Read
`doc/UI2-Global-Workspace-Shared-Gap-Report.md` and
`doc/UI2-Core-Extension-Policy.md` before changing this boundary.

## Automatic tick-label collision routing (#334)

- Mandatory acceptance: every new or updated SASSIE-web plot must pass rendered
  checks showing no overlapping x- or y-axis labels, including subplots and
  secondary axes. Any overlap blocks acceptance and handoff. Check supported
  sizes, normal/expanded/restore, zoom/pan/reset, resize, applicable updates,
  completion, fresh-window reattachment, PNG and initial editor handoff; record
  evidence and explicitly identify inapplicable states. See the mandatory
  acceptance check in the paired GenApp `doc/Plotting-Architecture.md`.

- All Cartesian x/y axes use shared display-only collision fitting by default.
  Retained text, native tick/grid positions, scientific values and saved payloads
  remain unchanged; explicit labels may be suppressed when they collide.
  UI2 and the Lab share one helper. Existing `axisTickDensity` selections remain
  compatible but are unnecessary. Route implementation and acceptance to the
  paired GenApp `doc/Plotting-Architecture.md` and
  `doc/UI2-Tick-Density-Shared-Gap-Report.md`.

## Rejected LR upload routing

Follow `doc/Rejected-Experimental-Lrfile-Cleanup.md` and
`doc/File-Transfer-Audit-Contract.md`: explicit existing-filter coordinates,
current browser receipt, short common writer lock, rejection before deletion
and independent actual outcome. Preserve server/sibling/valid files and pending
evidence. Local emission is not SDL acceptance. No global error interceptor or
new storage/transport framework is authorized by this contract.

## Application-wide hover-name suppression (#336)

GenApp owns `ui2_plotly_hover_name_display: "none"` and the shared display-only
`prepare_hover_name_suppression` helper, used by UI2 and the Plot Presentation Lab.
The application directive supersedes older full-name selections, including
explicit name lengths and template name boxes, for existing saved and future
plots. Preserve trace names/legends, point details, scientific arrays, numeric
precision and saved outputs. No scientific or driver workaround belongs here.
Owner contracts: paired GenApp `doc/Plotting-Architecture.md` and
`doc/UI2-Core-Extension-Policy.md`; application selection:
`genapp_zazzie/docs/plot_presentation.md`.

### Native UI2 optional-output availability

Native fallback and React consume the existing `results.groups[].visibility:
"available"` contract. Preserve current-context availability, default placeholders,
and dynamic-output clearing; never branch on module or scientific output IDs.
See `doc/UI2-Core-Extension-Policy.md` and
`doc/UI2-Native-Output-Availability-Shared-Gap-Report.md` before changing this boundary.

## Responsive figure-title routing (#333)

GenApp owns the opt-in `plotPresentation.figureTitleOverflow: "wrap"` contract,
shared by ordinary UI2 and the Plot Presentation Lab. Source titles and saved
figures remain authoritative; wrapping, toolbar separation and measured top
lanes belong to UI2. Preserve YAML, hover policy and scientific outputs.
See the paired GenApp `doc/Plotting-Architecture.md`,
`doc/UI2-Core-Extension-Policy.md`, and
`doc/UI2-Figure-Title-Overflow-Shared-Gap-Report.md`.

## Native plot geometry routing (#333)

Native output geometry consumes the existing view selections by declared output
id, including dynamic parents, through the shared UI2 resolver. Hover, profiles
and trace styling retain their existing paths. Do not add driver/YAML geometry
or module-specific core branches. Read GenApp's
`doc/UI2-Native-Plot-Geometry-Shared-Gap-Report.md` and
`doc/UI2-Core-Extension-Policy.md` before changing this boundary.

## Axis-title clearance route (#333)

Cartesian title/tick clearance uses the shared GenApp tick-fitting lifecycle,
including short titles and scaled displays. Preserve source figures, explicit
axis automargin settings, YAML and hover behavior. UI2 and the Lab share the
helper and export settlement. Owner contracts: GenApp `doc/Plotting-Architecture.md`,
`doc/UI2-Core-Extension-Policy.md`, and
`doc/UI2-Native-Plot-Geometry-Shared-Gap-Report.md` (paired checkout for the app).

## Native plot resize lifecycle route (#333)

Native and pane Plotly outputs reuse the existing allocation observer and full
geometry pipeline. Cancel observation and queued callbacks on clear/removal or
module replacement. Tests must trigger actual container/browser resize events;
manual fit calls after resizing do not establish lifecycle acceptance. Preserve
YAML and hover behavior. Owner contracts are GenApp `doc/Plotting-Architecture.md`
and `doc/UI2-Native-Plot-Geometry-Shared-Gap-Report.md` (paired checkout for the app).


## Closest-hover selection route (#349)

The opt-in `plotPresentation.hover_trace_selection: "lines-markers"` adds shared
All/Lines/Markers hover controls while retaining closest mode and visible data.
Preserve authored hover policy, precision, name suppression, colors, grouped
legends and saved scientific figures. Other modules remain opted out. Owner
contracts: GenApp `doc/Plotting-Architecture.md`, `doc/UI2-Core-Extension-Policy.md`
and `doc/UI2-Hover-Interaction-Shared-Gap-Report.md` (paired checkout for the app).


## Complete narrow legend routing (#351)

GenApp owns measured complete-content legend allocation and scale-2 export
through the shared `plotly-layout.js` fitter, reused by ordinary UI2 and the Lab.
Preserve scientific payloads, names/order, groups, styles and saved-job behavior.
Owner contracts: GenApp `doc/Plotting-Architecture.md`,
`doc/UI2-Core-Extension-Policy.md` and
`doc/UI2-Legend-Overflow-Shared-Gap-Report.md` (paired checkout for the app).
Keep acceptance focused on the reported MCA Guinier case; other-module visual
review remains with the developers' Lab/output cycle.

## Panel arrangement and legacy display labels (#352)

View-selected panel arrangement, compact legend columns and exact legacy-title
aliases are governed by GenApp's doc/Plotting-Architecture.md and
doc/UI2-Panel-Arrangement-Shared-Gap-Report.md. UI2 and the Lab share display
helpers; preserve scientific values, units, identities, stored outputs and
streaming transport/event handling. No per-module core branches or producer
pixel geometry. Application opt-in and approved label meanings belong in
genapp_zazzie/docs/plot_presentation.md.

## Scientific Communication

Speak to me as a fellow scientist who uses software to do research. Use
natural, matter-of-fact language and familiar words. Assume scientific
expertise, but explain software engineering terms when necessary. Discuss
scientific methods and results in the language of the science. Do not recast
them as software engineering concepts, objects, or metaphors. Give the answer
first, then the reasoning needed to assess it. Use one consistent name for
each thing; avoid repeatedly renaming or restating the same idea. When
reporting software work, explain what changed, why it matters, and whether it
worked. Keep technical depth when it helps; keep the language plain. Be
personable without flattery or canned enthusiasm.


## Responsive panel-heading route (#364)

View-selected `plotPresentation.panelHeadings` associates explicit annotation
selectors with opaque Cartesian panel ids. UI2 owns measured heading wrapping,
centering and clearance; UI2 and the Lab reuse the same shared fitter. Preserve
source annotations, scientific values, units, identities, ranges and saved
outputs. Existing unselected and `above_plot` annotations retain their behavior.
Owner contracts: GenApp `doc/Plotting-Architecture.md`,
`doc/UI2-Core-Extension-Policy.md`, and
`doc/UI2-Panel-Headings-Shared-Gap-Report.md` in the paired checkout. Application
selection belongs in `genapp_zazzie/docs/plot_presentation.md`. Do not add
scientific or producer positioning workarounds.


## Chart Editor fitted-canvas preservation (#363)

The optional editor handoff `editor_viewport: {width, height}` is shell-only
metadata governed by `doc/UI2-Chart-Editor-Canvas-Shared-Gap-Report.md`. UI2
and the Lab capture the settled dimensions; the editor retains that canvas
with collapsible controls and scrolling instead of compressing fitted plots.
Both finite numeric dimensions must validate (width 240–8192, height
160–8192); absent/invalid hints retain legacy allocation. Explicit user-edited
layout dimensions remain authoritative. The hint is excluded from downloaded
figure JSON/CSV. No scientific values, identities, existing presentation
helpers, dependency versions or saved outputs are changed.

Release requires before/after checks of all active Tools-through-Simulate
fixtures in React/native UI2, Lab, editor transfer, exports and resize/restore.
Preserve deliberate edited layouts and downloaded scientific arrays, units,
uncertainties, identities and ordering. Record sizes, states and differences;
regressions or untested required states block release and handoff. The paired
application `AGENTS.md` owns the application regression gate.

## Category tick labels at the figure edge (#371)

GenApp's existing tick fitting owns horizontal category labels that extend past
the figure edge. UI2 and the Plot Presentation Lab use the same display-only
word wrapping and settle it before export. Preserve scientific category text,
counts, order, output IDs and saved results. The paired GenApp
`doc/Plotting-Architecture.md` and `doc/UI2-Tick-Density-Shared-Gap-Report.md`
govern the fitter and its regression checks.
