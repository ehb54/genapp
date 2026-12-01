# Plotting Acceptance Matrix

This matrix records browser acceptance for the initial SASSIE-web plotting
port governed by `ehb54/zazzie#184`.  It is a progressive functional check,
not a demand to complete all scientific or visual review before the common
driver/runtime port is accepted.

## Rules

- Record one row per active menu module that currently declares Plotly or image
  output.
- Check normal view, expanded view, restore-to-normal, completion, and a
  fresh-window reattach against a scientifically valid run.
- Record a separate defect when a plot is empty, clipped, loses data, or
  changes scientific values.  Do not use a module defect to redesign the
  shared runtime without evidence of a real shared gap.
- Image outputs are checked for display and reattach, not as Plotly figures.
- The SASSIE scientific output remains authoritative.  This matrix does not
  authorize changes to science, sampling, units, or output tables.

Status values are `not_recorded`, `passed`, `failed`, or `not_applicable`.

## Active module inventory

| Group | Module | Output kind | Normal | Expanded / restore | Completion | Reattach | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Tools | data_interpolation | Plotly | passed | passed | passed | passed | `madscatt/zazzie#507` records 2026-10-02 deployed codex3 acceptance of normal, expanded/restore, completion, same-window and fresh-window reattachment, plus Plot Presentation Lab preview; diagnostic annotation has no arrow and q² remains data-driven |
| Tools | extract_utilities | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Build | prepare_solvated_system | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Contrast | contrast_calculator | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Contrast | multi_component_analysis | Plotly | passed | passed | passed | passed | `ehb54/zazzie#291` records deployed Match Point success, expanded/restore, completion, refresh, and fresh-window reattachment; controlled automatic-fit failure preserved its report and omitted the plot and successful completion state |
| Contrast | contrast_variation_analysis | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Contrast | rg_center_of_mass_distance_calculator | Plotly | passed | passed | passed | passed | `madscatt/zazzie#208` records deployed single-frame PDB and multi-frame DCD acceptance on 2026-09-29; both completed with the Rg/COM plot and summary, passed same-window and fresh-window reattachment, and the multi-frame plot passed expanded/restore inspection |
| Simulate | torsion_angle_monte_carlo | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Simulate | tamd | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | Native live stream integrated; deployed check pending |
| Simulate | sas_assembly | Plotly and images | not_recorded | not_recorded | not_recorded | not_recorded | Density images remain ordinary outputs |
| Calculate | sascalc | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Calculate | sld_mol | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Calculate | em_to_sas | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Calculate | asaxs | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Calculate | capriqorn | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Analyze | chi_square_filter | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Analyze | hullradsas | Plotly and NGL | not_recorded | not_recorded | not_recorded | not_recorded | |
| Analyze | bayesian_ensemble_estimator | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Analyze | eros | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |
| Analyze | altens | Plotly | not_recorded | not_recorded | not_recorded | not_recorded | |

## Tracking boundaries

- MMC was removed from this active inventory when support was withdrawn. The
  failed browser evidence in `ehb54/zazzie#249` remains historical context and
  does not define pending acceptance work or a revival plan.
- The shared driver/runtime migration is complete when the module has the
  normal driver final-output and reattachment path.  Detailed browser results
  are recorded above as they are obtained.
- `madscatt/zazzie#434` tracks the broader TAMD structure and SAS/P(r) stream
  work.  Native progress and Rg events are now consumed without driver-side
  file polling.
- `madscatt/zazzie#435` covers retirement of SAS Assembly presentation
  artifacts that are not needed by the web driver.
- The rejected `ehb54/zazzie#193` design must not be revived.

## Data Interpolation annotation recovery — 2026-10-02

- Issue: `madscatt/zazzie#507`; authorized administrator account: `codex3`.
- Deployed runtime: GenApp `f5dea869972915eec81dc7758c6746377064e6c4`
  (annotation fix `795e269a`); application `a13679b142f80d06b26009a3e122548c171d8e2b`.
- Scenario: `data_interpolation_documented_automatic_31`; completed job
  `f36c4f78-b1d5-4a88-b806-2cddd488cf09`; scientific scenario verification passed.
- Normal, expanded/restore, completed, same-window reattach and the normal
  Job Manager **Attach in new window** path passed. Direct browser inspection
  showed the q² ticks at 0 through 0.0025, visible data and fit, above-plot
  diagnostic text, and no annotation arrow. The ordinary profile also rendered.
- The deployed Plot Presentation Lab Guinier fixture passed with the same
  placement helper and data-driven q² range. No YAML was published or edited.
- Local evidence: 792 UI2/HTML5 checks, five Lab parity tests and 15 real-Plotly
  fixture checks passed, including autorange, source immutability, explicit
  ranges, multiple annotations, and zoom across react/resizing.
- Both authorized browser sessions were logged out after acceptance.


## General x/y tick-label fitting — #334

October 27, 2026: passed on Zazzie3 UI2 with authorized administrator
account codex3. Deployed GenApp `bb7e6750`, application `5df5b6e`, and SASSIE
routing-only commit `2805a7e6a`.

- Data Interpolation scenario `data_interpolation_documented_automatic_31`:
  job `96622176-39d5-4582-934e-349995254ff3`; scientific verification passed.
- MCA scenario `multi_component_analysis_decomposition_exp_4_no_refine`:
  job `1e8269da-772d-45c8-87d3-f5b5ff8996d8`; scientific verification passed.
- Both passed normal, expanded/restore, zoom/pan/reset, completion,
  same-window and fresh-window reattachment, PNG and Chart Editor handoff.
  Independent rendered-label rectangle checks passed, including fresh-window
  plots. Source scientific values were unchanged.
- Additional live geometry/export checks passed: 15 Data Interpolation and
  14 MCA checks. The deployed Lab passed 111 checks across nine fixtures,
  light/dark themes and matched/contrasting canvases, with zoom/reset,
  PNG and Chart Editor scientific-series parity.
- Local and Linux validation is recorded in
  `UI2-Tick-Density-Shared-Gap-Report.md`. The canonical UI2 deployment wrapper
  passed readiness, generation, syntax/metadata and public-endpoint checks.
- codex3 was logged out after acceptance and the Lab was closed. No YAML was
  published and no Lab Recompile UI2 action was used.

## Issue 335 — uncertainty-aware reporting

The shared `uncertainty-2` capability passed the deployed reference checks below.
Unknown scientific precision retains its existing format by explicit owner
direction; no all-quantity scientific precision certification is claimed.

## Deployed acceptance — October 27, 2026

Deployed application commit `4142e88fd94238504e6d42627388c64f51838064` and
GenApp core `677b225d047d52b21ff35dec963b15d3c4b74bca` through the canonical
`tools/zazzie3_gacpu_genapp.sh --generate-language ui2` workflow. Readiness,
container-identity preservation, UI2 generation, 144 generated PHP handlers,
55 runtime module metadata files, public endpoint verification and verified
installed-version publication passed. The only configuration change was the
separately approved hover selection in Zazzie3's deployment directives.

Authorized administrator `codex3` used the isolated acceptance Chrome profile
with its listener verified at `127.0.0.1:9222`. The documented acceptance runner
passed `data_interpolation_documented_automatic_31` in project
`issue335_hover_20261027`, job `53ba443b-30e6-43e7-b657-84230473edcc`.
Completion and both same-window and new-window reattachment passed. A separate
fresh-window native hover check also displayed `x: 0.227000` and
`y: 0.00079 ± 0.00034`, reconstructed from the normal saved final output.

Native browser checks passed normal, expanded and restored layouts, resize,
zoom, pan/reset and closest/compare hovers. DOM measurements found zero
same-axis tick-label overlaps: 1920×963 viewport, 723.5-pixel expanded plots
(16/11 ticks on profile/Guinier), 880.2-pixel restored profile (17 ticks),
1280×813 viewport with 496.2-pixel profile (9 ticks; 12 after zoom/pan), and
1511-pixel fresh-window profile (24 ticks). Scientific coordinate, uncertainty,
metadata and customdata arrays matched the unmodified source figures.
Axis titles and legends were also visually inspected at these sizes.

PNG export at the narrow displayed size passed visual inspection. The initial
Chart Editor handoff retained the source values `0.0007922` and `0.000338`,
its prepared `0.00079 ± 0.00034` template and zero measured tick overlaps
(19 labels). The Lab's production Data Interpolation fixture showed that same
hover in both light (`#ffffff`) and dark (`#1a201f`) surfaces; each retained
scientific arrays with zero measured tick overlaps (21 labels). No YAML was
edited, saved or published, and no Lab Recompile UI2 action was used.

Data Interpolation publishes these scientific plots at completion, so a live
streaming-plot state is inapplicable to this deployed reference run. Ordered
append/replacement/empty/repopulation behavior and supported 3D preparation were
covered by the neutral local fixture; no additional deployed 3D or live-module
acceptance is claimed. The owner-approved unresolved precision cases remain
recorded separately; this validates the uncertainty-aware capability, not
scientific precision for every quantity or historical producer format.

All temporary acceptance/editor/Lab tabs were closed. `codex3` logout was
confirmed in UI2. Existing unrelated local files and staged work were preserved.

## All-plot hover-name suppression — #336

October 27, 2026: passed on Zazzie3 UI2 with authorized administrator `codex3`.
Deployed GenApp `3b0c3231`, application `e0799f5`; SASSIE routing-only
`efaf1fce6` is pushed. Existing saved plots and all future ordinary Plotly outputs
inherit the application directive without producer or saved-result migration.

- Data Interpolation job `bd016cd1-76aa-45d1-9d30-f9e5c9be361b` and MCA job
  `831cd987-f1ff-4d97-bdef-934558184f44` passed scientific scenario verification,
  completion, same-window and fresh-window reattachment.
- 46 UI2 checks passed across plot result tabs: normal/resized (1100/1600),
  expanded/restore, zoom/reset, rendered hover values with no curve names,
  unchanged arrays/uncertainty/names, no tick collisions, PNG and initial editor.
  Additional closest/x/y/unified hover and pointer pan/reset checks passed.
- Old saved job `53ba443b-30e6-43e7-b657-84230473edcc` passed normal Job Manager
  fresh-window attachment with unchanged source science and hidden hover names.
- Lab: 64 cases across 16 fixtures and four theme/surface combinations passed.
  Actual 3D and heatmap pointer hovers passed eight further surface cases,
  retaining point details. Lab PNG and initial editor handoff passed.
- Local Chrome fixture: 109 checks. Lab parity: 21 tests, including immutable
  preservation of all 102 captured fixtures. Final Linux focused suites: 10
  harness assertions passed. Seven passing local suites: 812 assertions.
- The broader runtime suite has a pre-existing object-identity assertion failure,
  reproduced with unmodified `677b225d` sources. It was not changed or claimed
  as passing. Detailed reproduction and applicability limits are in
  `UI2-Hover-Name-Suppression-Shared-Gap-Report.md`.

The initial submission refusal in an existing locked project was handled by
creating a fresh acceptance project through normal controls; no lock was cleared.
Live appends are neutral-fixture coverage; the two new deployed cases plot at
completion. No scientific/driver/YAML changes or Lab rebuild actions occurred.
The canonical UI2 deployment and Lab static-asset publication passed. Temporary
windows were closed and `codex3` logout confirmed. Unrelated local work and
staged entries were preserved.

## MCA figure-title extension (#333, October 31, 2026)

Owner-approved shared-core implementation: generic `figureTitleOverflow: "wrap"`
with MCA view/Lab opt-in. Local validation: the 799-check core suite passed
(two optional hover-browser checks skipped), including target filtering/HTML5
isolation and axis/tick/hover regressions;
React no-emit type checking passed. Application checks passed 127 tests, with
three pre-existing Data Interpolation parity failures reproduced before this
extension. The broader `ui2_runtime_logic.t` stops at an existing reference-
identity assertion in the hover display path; the identical failure was reproduced
using HEAD copies of all four runtime helpers in a temporary baseline tree.
This suite therefore does not establish full runtime regression acceptance.
The generated Lab catalog is current; fixture coverage is 113.
The neutral browser fixture passed 66 checks at 320/488/900 CSS pixels in
light/dark, including toolbar/annotation/tick separation, restore, zoom/reset,
empty/fresh replacement, unchanged science/source and a 976-by-960 scale-2 PNG.
The fixture checks initial editor layout transfer; deployed editor acceptance
remains pending. No deployment acceptance is claimed by this entry. The previous deployed application e5a501c
on core e80ce452 completed an eight-figure signed job but failed normal-gallery
figure-title bounds (9.09375 CSS pixels right overflow). Expanded view fit.

Pending acceptance: corrected title bounds and annotation/tick/legend separation,
normal/expanded/restore and resize, signed/positive cases, Lab surface matrix,
PNG/editor, native fallback, completion and same/fresh/historical reattachment,
other MCA modes. The previous browser block ended with confirmed codex3 logout.
Detailed scope and neutral fixtures: `UI2-Figure-Title-Overflow-Shared-Gap-Report.md`.

## MCA native geometry follow-up (#333, October 31, 2026)

Native fallback failed at app ea7ba8a / core e685a644: three positive-data log
plots clipped decimal tick labels and overlapped their y-axis titles at 613.57
CSS pixels. Job: 0a8fb308-91bc-4f53-8608-8c383306fce1. React and export
checks passed, but full #333 acceptance remains blocked. The ten-file scoped
geometry-routing fix is documented in UI2-Native-Plot-Geometry-Shared-Gap-Report.md.
Deployed acceptance of the correction remains pending.

Local UI2 generation, language filtering, HTML5 overrides and HTML5 assembly
passed together: four files, 836 harness assertions. Deployed correction remains
pending; the existing native failure is not yet marked resolved.

## MCA #333 remaining native axis-title clearance — October 31, 2026

At core eaeb8839 / app 1822990, positive job
0a8fb308-91bc-4f53-8608-8c383306fce1 still failed native Guinier title/tick
clearance at 613.57 by 480 CSS pixels. The native log-tick routing correction
passed. Signed eight-plot geometry passed the recorded narrow check. Codex3
logged out; Susan was not notified.

The approved follow-up adds measured shared title clearance. Local neutral
browser regression: 4,752 checks passed, including production legend/layout
functions, 38 size/surface/scale cases, interactions, reconstruction, export and
source/hover parity. The committed baseline fails its reduced-scale stress case.
This does not establish deployed acceptance. Positive/signed native and React,
historical combined results, other MCA modes, Lab themes/surfaces, completion,
same/fresh-window reattachment, PNG and initial editor checks remain required.
See `UI2-Native-Plot-Geometry-Shared-Gap-Report.md` for local failures/limitations.

## MCA #333 native resize follow-up — October 31, 2026

Core 8f3ec863 / app 12dc553 corrected native Guinier axis-title clearance, but
wide-to-narrow resizing clipped the first two positive figure titles at 487.57
CSS pixels. Fresh reattachment corrected them; Reset axes did not. Codex3 was
logged out and browser settings restored; no Susan handoff occurred.

The approved observer-wiring correction reuses the full geometry pipeline.
The committed baseline fails actual browser-window narrowing; the correction
passes six viewport transitions and 4,418 event-driven fixture checks. Detailed
local evidence and known unrelated failures are in
`UI2-Native-Plot-Geometry-Shared-Gap-Report.md`. These are local results only.
The existing native/React, positive/signed/historical/other-mode, Lab surface,
interaction, export and reattachment acceptance scope remains pending deployment.


## Closest-hover coordinates at collision-hidden ticks (#348, November 3, 2026)

Local implementation only, on baseline core `f003eee7`; not deployed. The
shared fitter prepares coordinate templates for its own masked numeric ticks
without changing scientific data, tick/grid positions, #335 precision or #336
name policy. Native/React UI2 and the Lab retain their existing shared-helper
callers. Owner evidence: `UI2-Hover-Interaction-Shared-Gap-Report.md`.

The real-pointer neutral browser harness passed 325 control/source checks;
#348 is required success and #349 remains a separate failing TODO. The original
committed helper fails the same required coordinate assertion. Focused core
regressions passed 25 assertions (six optional older browser checks skipped),
and application styling/Lab parity passed 33 tests. The browser actually covered
511/620/855 widths, formats/authored labels, native errors, uncertainty refresh,
name policy, supported 2D trace types, fitted label bounds, zoom/reset,
reconstruction, clear/repopulate, PNG and initial editor transfer.

Deployed acceptance is **not recorded** for this correction: MCA signed/positive
profiles and Guinier, native/React UI2, Lab themes/surfaces, normal/expanded/
restore, actual container/browser resize, completion, same/fresh-window
reattachment, PNG and initial Chart Editor handoff remain pending. No module's
existing deployed status is upgraded by these local results.


## Useful logarithmic tick-label retention (#347, November 3, 2026)

Local correction on core baseline `cc4e647a`; not deployed. The unchanged
neutral case at 620 pixels selected eight labels geometrically but displayed
only `0.3`. The shared helper now preserves tick correspondence across numeric
round trips, without rounding original tick positions or changing collision
selection. Owner evidence: `UI2-Tick-Density-Shared-Gap-Report.md`.

Passed: 421 neutral rendered checks; 325 #348 real-pointer checks (#349 remains
an independently failing TODO); nine core suites reporting 27 assertions with
eight optional browser assertions skipped; and 33 application styling/Lab parity
tests. The neutral retention fixture covers 511/620/855 widths, repeated fitting,
zoom/pan/reset, resize/restore, exact grid values, source reconstruction and PNG/
initial editor transfer. The same 18 read-only MCA profile renderings now retain
7/9/10 x labels at the respective widths. The scale-2 PNG was visually reviewed.

Deployed acceptance is **not recorded** for #347: native/React UI2 and Lab
surfaces, signed/positive/Guinier cases, normal/expanded/restore, actual browser
resize, completion, same/fresh-window reattachment, PNG and initial editor
handoff remain pending. Scientific arrays, ranges, units, axis types and saved
fixtures are unchanged. No existing module's deployed status is upgraded here.


## Closest-hover trace-kind inspection (#349)

Local implementation on November 3, 2026, core baseline `df231cb5`: 1,161
real-pointer checks and 35 application/Lab tests passed. MCA alone opts into
All/Lines/Markers hover eligibility controls, retaining closest mode and all
visible traces. Scientific payloads, #331 colors/grouping, #335 precision,
#336 name policy, #347 tick retention and #348 coordinate repair remain in scope.
Owner evidence and the historical runtime-suite baseline failure are recorded in
`UI2-Hover-Interaction-Shared-Gap-Report.md`. Local checks do not establish deployed
acceptance; no existing module status is upgraded by these local results.


## Compare-hover nearby coordinates (#350)

November 5, 2026: targeted correction under verification. The neutral real-pointer
regression must display a nearby selected point's own x, distinct from shared x,
on linear/log axes and marker/line traces, while preserving uncertainty, names,
source data, tick collision fitting and #349 controls. Deployed acceptance is
limited to the reported signed Experimental/Rescaled figure and its
Rescaled/Calculated control, closest/compare transitions and reconstruction.
Other plotting modules are outside this task's audit and acceptance scope.
Owner evidence: `UI2-Hover-Interaction-Shared-Gap-Report.md`.

Local neutral acceptance passed six assertions and 1,257 real-pointer/source
checks, including same-q controls and reconstruction. Numeric-hover/tick-fitting
checks and syntax passed; the new nearby-coordinate regression fails on baseline
source. This is local evidence only; deployed #350 acceptance remains pending.


Deployed targeted acceptance passed November 5, 2026, core `4ccb2549`, app
`279237f`: signed Lab reported case (shared q=0.075, purple actual q=0.08), its
Rescaled/Calculated control (shared q=0.045, calculated q=0.05), closest/compare,
Lines/Markers controls, and UI2 reconstruction of existing completed job
`db41e135-248c-4632-8ae4-ecfd29b80a23`. Names, uncertainty and visible tick
separation were retained. A cache-bypassing reload was required for the cached
Lab helper. codex3 logout was verified. No broader module audit, fresh scientific
run or separate-window reattachment was performed; detailed scope/results are
in `UI2-Hover-Interaction-Shared-Gap-Report.md`.

## ProDy log-minor-tick hover coordinates (#369, November 23, 2026)

On the original core 792acfc7, isolated Chrome selected y = 0.4 at q = 0.04
in both unchanged ProDy SAS Lab figures. Tick fitting made closest and
x-compare show the log tick's mantissa `4`. The correction renders
`0.400000` in both modes with fitting active and leaves the axis tick as
`4`. The comparison retains the measured `0.380 ± 0.020` label. TAMD and TAMC
prediction and comparison figures passed the same local pointer controls.
The shared browser regression passed 1,303 pointer, formatting, and source
checks. All 50 application Lab parity and figure-fidelity checks passed. These
are local checks. Deployed Lab, ordinary UI2 completion, and fresh-window
reattachment acceptance require separate execution.

## Category tick labels at the figure edge (#371)

Local Chrome checks used a neutral categorical plot and the maintained Lab
figure set. Comparison covered 115 figures in all 25 active Plotly modules at
380 and 724 CSS px. Only the three affected LACES renders changed. Advanced
MD's two categorical controls matched baseline.

On November 23, 2026, deployed GenApp `4f75eece` and application
`ee6e10c` passed 16 Lab combinations and 25 ordinary UI2 checks. In both
surfaces, the full category and the neighboring exhausted-route label
remained readable at 550 and 1240 CSS px viewports in light and dark themes
and on matched and contrasting plot surfaces. The Lab and ordinary UI2 each
passed four scale-2 exports. The ordinary UI2 checks included expansion and
restore at both widths and fresh-window attachment of the two completed jobs
behind the Lab captures. Their stored category wording, outcome counts, and
route geometry were verified.

The fresh run in `issue371_laces_20261123`, job
`9bbdff4b-1b9e-4227-b352-0bc8f1efd178`, showed streaming bars, passed
scenario verification, and reattached in a fresh window with the same 11
exhausted routes, one released route, 11 failed attempts and one accepted
attempt. The originally reported job `cfe612b6-93d7-48ac-b2af-419c461f87a0`
was absent from the authorized account's Job Manager with filters cleared.
That exact historical reattachment is unverified. The authorized account
was logged out after testing.

### Follow-up on the released Lab preview

The November 24 review reproduced the overlap of the last wrapped word with
the bottom legend in the 550 CSS px released Lab preview and its PNG. The
reviewer confirmed ordinary UI2, its PNG, expand and restore, and fresh-window
reattachment. The bounded Lab fixture and wide released preview passed. The
November 23 results above are the original checks.

Against pinned GenApp `490eaeca`, local Chrome reproduced the released Lab
overlap at a 550 by 900 CSS px viewport. The plot's 484 by 522 CSS px canvas
showed an 8.8 px overlap. The candidate leaves 4.2 px of clearance and a
279 px data area. Both scale-2 PNGs were 968 by 1044 pixels. Visual comparison
confirmed that the baseline legend obscured part of the last word and the
candidate PNG shows the entire label. The grouped-bar browser fixture failed
on the baseline with 19 px of overlap. The candidate passed the fixture's
rendering, reconstruction and PNG size checks.

The November 27 local release gate compared separately pinned helpers on the
same scientific fixtures. All 237 comparisons passed across Lab, React UI2,
and native UI2, including PNGs, initial Chart Editor layouts, deliberate edits,
and JSON and CSV downloads. The native TAMC experimental comparison reported
one initial axis-layout mismatch and passed the exact case in a fresh Chrome
session with the same inputs and strict comparisons. The 115-figure sweep
matched all 230 baseline snapshots at 380 and 724 CSS px plot widths. The
bounded Lab PNG at a 550 CSS px viewport was byte-for-byte identical. UI2
generation and HTML5 assembly passed 777 assertions.

On November 27, 2026, Zazzie3 UI2 generated with GenApp `0fa3b6dd`. The
served fitter matched the tested file byte for byte. Both Lab fixtures passed
at 550 and 1240 CSS px viewports in both themes on matched and contrasting
surfaces. All four narrow released Lab combinations left about 4.2 CSS px
between the full wrapped label and the legend.

The released job `778a0418-41d0-459d-9c01-4a89ab8809aa` and the bounded
job `e12c4ece-ed7d-4fb8-b530-2e4831ca43ec` reattached through Job Manager in
fresh UI2 windows. Both passed normal, expanded and restored displays at the
same widths, themes and surfaces. The saved categories, order and scientific
counts were verified. In total, 64 display checks and 32 scale-2 PNG exports
passed, including visual review of the exported label and legend. The
authorized account was logged out after validation.

## Category retention after edge wrapping (#379)

The deployed `0fa3b6dd` baseline showed `released` in Plotly's native ticks
and in the wrapped axis at a 550 CSS px viewport. The collision pass hid the
label when it overlapped the preceding category. At a 1240 CSS px viewport
all four categories remained visible.

The neutral grouped-bar fixture failed with the pinned baseline and passed
with the new fitter. Its rendered checks covered the second category row,
hover text, explicit ticks, narrow/wide resize, and reconstructed export.
In the local Lab at 550 CSS px, the released fixture retained all four
labels and 4.2 CSS px of clearance between the failure label and the
legend. The bounded control retained its labels and clearance at both
widths. Category positions and counts were preserved in both fixtures.

All 230 geometry snapshots across 115 plots matched at the independent 380
and 724 CSS px plot widths. The neutral browser, UI2 generation, and HTML5
assembly checks passed 781 assertions. The neutral fixture reported 449
rendered checks.

The pinned before/after browser gate passed all 237 comparisons, with 79
fixtures each in the Lab, React UI2 and native UI2. It covered 760 and 1440
CSS px viewports and return to 760, scale-2 PNGs, initial Chart Editor
transfer, deliberate edits, and JSON and CSV downloads. The LACES outcome
controls additionally verified all expected labels and the legend clearance
at 550 and 1240 CSS px viewports in each renderer. The React split pane
could retain a narrow plot at 1240 CSS px, and the candidate kept every
category in that pane. Deployed acceptance is tracked in
[#379](https://github.com/ehb54/zazzie/issues/379).

## Left log-axis tick in the Fit overview PNG (#382)

December 1, 2026. The local baseline was GenApp `1babd60c48b9` with
application `cfc10636f148`. The 79 catalog fixtures in the Lab, React UI2
and native UI2 completed 1,185 trigger checks at viewport widths 550, 760,
1440, 2000 and 760 CSS pixels. None triggered. The separate completed
Thaumatin job `27cdc7c1-b9a8-410c-9020-2d2971ff64e4` triggered in all
five baseline React measurements.

On the saved job, baseline scale-2 downloads clipped the leading zero of
`0.00100000` at column 0. Candidate downloads showed the complete label
with 53 pixels of clearance at both 550 and 2000 CSS pixel viewport widths,
on light and slate surfaces. All five legend identities, tick strings and
scientific series passed comparison. The neutral inset-SVG browser case,
explicit margin controls, UI2 generation and HTML5 assembly checks passed.

The native TAMC experimental-comparison fixture exhibited the resize
variation previously recorded for #371. After returning from a 1028 px
canvas to 668 px, both the pinned baseline and the candidate could retain
the wide x-axis domain or adopt the narrow domain. No log-axis automargin
was applied. Both PNGs matched byte for byte at each width, and a separate
run passed all original layout, editor, and download comparisons.

Across the 79 catalog fixtures, all 237 Lab, React UI2 and native UI2
comparisons passed, including the isolated native case above. At both
tested widths, every catalog PNG matched its pinned baseline byte for byte.
Chart Editor handoff, deliberate edits and JSON and CSV downloads passed.

Zazzie3 UI2 generated and verified with GenApp `7940e808`. In the
completed Thaumatin job, the light and slate scale-2 PNGs measured
922 × 1160 at the narrow viewport and 2240 × 1160 at the wide viewport.
The intensity tick began at pixel 53 in all four downloads. Both panels,
axis titles, tick labels and all five legend entries were visible.
Expanding, restoring and attaching in a fresh Job Manager window retained
the full label. Residual hover returned the saved point in both windows.
Chart Editor preserved the names and x/y data of all five traces.
