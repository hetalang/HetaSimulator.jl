# Change Log

## Unreleased

- Remove event-name scope from results and measurements. Legacy `scope` columns and `save_scope` options now raise migration errors.
- Use pre-event values for result time lookups and event-time measurements.
- Correct event-time lookups for event-modified parameters and dependent outputs using SciMLBase 3.63.10 or later.
- Require HetaImporter 0.3.4 for simultaneous events with different saving settings. Preserve `(true,true)` for direct scenario defaults and `(false,false)` for unspecified event-saving overrides.

## 0.8.10

- Fix for Warning: Verbosity toggle: dt_epsilon. Initial timestep too small

## 0.8.9

- Fix ForwardDiff gradients and Hessians through `sim` when parameter overrides mix `Dual` values with ordinary constants.
- Unify parameter type promotion for simulation and estimation, preserving derivatives in states, parameters, and saved outputs.
- Add an `estimate` mask to `fit`, `estimator`, and `generate_optimization_problem` to keep selected parameters fixed at their nominal values.
- Fix handling of additional fixed `parameters` alongside `parameters_fitted`, including DataFrame inputs.
- Validate parameter names, estimate masks, and bounds/scale vector lengths. Reject duplicate parameter names and conflicting bounds/scale keywords with DataFrame inputs.
- Update parameter-table documentation and GitHub Actions workflows.

## 0.8.8

- HetaImporter compat changed to 0.3
- heta-compiler updated to v0.12.3
- re-export SpecialFunctions for model expressions
- change DEvent handling to trigger on false-to-true transitions using ContinuousCallback with root finding disabled
- fixes annoying "sigma not found" message

## 0.8.7

- HetaImporter compat changed to 0.2
- heta-compiler updated to v0.12.2

## 0.8.6

- Update Installation section of the docs
- Add `states` field to `Model` struct

## 0.8.5

- Add `HetaImporter` as a dependency and reexport it from `HetaSimulator`.
- Delegate Heta model compilation to `HetaImporter.build_julia_file`.

## 0.8.4

- Heta compiler updated to 0.12.0
- `atStart` option added to events
- `VectorContinuousCallback` used to support simultaneous `CEvent` execution
- `SciMLBase` updated to v3
- `OrdinaryDiffEq` updated to v7
- `OrdinaryDiffEq` dep replaced with certain solvers (docs updated)
- `Sundials` dep removed

## 0.8.3

- Heta compiler updated to 0.11.1

## 0.8.2

- Fix bug in fitting when sigma is unknown
- Fix warnings with Julia 1.12
- Add support for weights in measurement points
- Update documentation and README

## 0.8.1

- `Julia 1.12` support added
- Model format changed (`__platfrom__` removed)
- added `invokelatest` to `saving_func` calls
- Fixed AD in `TimeEvent`
- Heta-compiler v0.10.0

## 0.8.0

### Breaking changes
- `OptimizationProblem` interface added
- fit arguments changed, docs updated
- `generate_optimization_problem` func added to export
### Other changes
- heta-compiler v0.9.8
- Julia 1.9 removed from tests
- Fixed empty simulation results vector
- Solver choice docs updated

## 0.7.8

- imports `copyat_or_push!`
- uses `AbstractODEIntegrator`
- fixes `coveralls` bug

## 0.7.7

- In-place init function version
- heta-compiler updated to 0.9.6
- Julia 1.9 removed from CI
- Reduction and output function docs added

## 0.7.6

- DEvents added
- heta-compiler updated to 0.9.5

## 0.7.5

- scenario_parameters added to loss func
- heta-compiler updated to 0.9.4
- docs fixes

## 0.7.4

- safetycopy added to `mc`
- teams release added
- Documenter workflow updated

## 0.7.3

- heta-compiler updated to 0.9.3
- _julia tmpdir rm fix
- plots tutorial added

## 0.7.2

- heta-compiler updated to 0.9.2
- lts added to ci

## 0.7.1

- `spaceFilter` fixed
- docker qsp-platforms-builder after TagBot

## 0.7.0

- heta-compiler updated to 0.9.0
- changes in `load_platform`: add `spaceFilter`
- docker qsp-platforms-builder added to github/actions
- GSA Tutorial added to docs

## 0.6.2

- added aarch64 macos support
- error if arch/os is not supported by heta-compiler

## 0.6.1

- heta-compiler updated to 0.8.7

## 0.6.0

- NodeJS dep removed. heta exe depoyed as artifact without node intallation
- fitting issue with additional parameters fixed

## 0.5.2

- heta-compiler updated to v0.8.4

## 0.5.1

- statics and constants usage in events fix 
- ArrayPartition introduced to access statics and constants  

## 0.5.0

- heta-compiler updated to v0.8.1
- saving function optimized to solve StackOverflow problem and reduce saving time
- DiffEqBase and RecursiveArrayTools dependencies replaced with SciMLBase
- Julia support limited to 1.9-latest
- support latest CSV.jl version
- support latest Sundials.jl version
- piecewise function support added
- order of constants and statics changed

## 0.4.15

- update heta-compiler for v0.7.4
- autoremove whitespaces in table headers: `scenario`, `measurements`, `parameters`
- extend heta cli connector: `heta`, `heta_help`, `heta_init`, `heta`
- Int parameters support in Scenario
- mass_matrix support in Model type
- allow additional parameters not present in Model

## 0.4.14

- support for heta-compiler v0.7.1
- Sundials ver restricted <= 4.19.3
- Float64 for tspan and saveat
- saveat ranges support in Scenario tables
- constants, records and switchers renaming
- Documenter v1 support

## 0.4.13

- support for Julia 1.9
- support for heta-compiler v0.6.16
- safetycopy for remake(prob)
- unite df with different observables
- ci_types added to EnsembleSummary
- promote_type u0

## 0.4.12

- support of Julia 1.8
- support heta-compiler v0.6.15
- fix compatibility of dependences
- selection of Ensemble summary
- new format of `__p__` vector

## 0.4.11

- constant id check in `mc`
- `mc!` method to racalculate MCResults
- move back `saveat` into `Scenario`

## 0.4.10

- fix EMPTY_PROBLEM bug

## 0.4.9

- fix memory issues for `mc`
- support `plot` for `EnsembleSummary` pairs
- fix `EnsembleSummary` for `MCResults`
- `add_parameters` in DataFrame method
- experimental: `tags[]` and `group` property in `Scenario` for combining Simulation results

## 0.4.8

- `estimator` method to return estimator function
- `fit` progress display
- `:lin` and `:direct` are synonyms
- fix `NaNMath` problem 2

## 0.4.7

- fix `NaNMath` bug
- heta-compiler v0.6.11

## 0.4.5 - deprecated

- add support for `mc(..., params::DataFrame, ...)` where the first argument is vector or platform
- use `NaNMath` functions inside model
- main version of compiler is fixed to __0.6.10__
- `output` and `reduce` func added to `mc`
- fix Results to `DataFrame` conversion
- move `saveat` from `Scenario` to `sim` and `mc`

## 0.4.4

- remove manifest file
- units checking support

## 0.4.3 - skipped

## 0.4.2

- add global sensitivity for `MCResult`: `gsa`
- add `save_as_heta` method
- rename `Results` to `Result`
- fix bug to allow params in loss func
- remove fake run inside `load_platform`
- update `show` method for many types
- remove `sim(m::Model)` support
- `vars` argument in `DataFrame` method for `SimResults`
- `add_scenarios!` method for `Vector{Pair{Symbol, Scenario}}` 
- `OrderedDict` in `Platform`
- update `plot` style
- fix bug with single `saveat`
- fix bugs in saving callback

## 0.4.1

- Rename `Condition` => `Scenario`
- minor fixes to rewrite saved values in SimResults
- plot layout changes
- distribution type :lognormal
- `read_parameters` method
- `save_optim` method

## 0.4.0

- autotests added
- API refs and quick start
- progress bar in `mc` method
- fix "task modification" bug 
- rename `Cond` to `Condition`
- reset_dt! fixed for event at zero

## 0.3.0 - first public

- `sim`, `fit`, `mc` methods
- reading Heta platforms
- importing conditions and measurements tables from xlsx/csv
- parallel MonteCarlo simulations
